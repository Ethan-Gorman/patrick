--[[
	PatrickAI
	Granny-style brain for Patrick the hare. One instance per Patrick model.

	States:
	  Patrol - wanders between the parts in Workspace.Waypoints
	  Chase  - can see a player: paths toward them, recomputing every RepathInterval
	  Search - lost sight: walks to the last seen spot, looks around, then goes back to Patrol

	Touching a player kills them (they respawn as normal) and Patrick goes back to patrolling.
	All the numbers live in ReplicatedStorage.Config.PatrickConfig.
]]

local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Config.PatrickConfig)

local THINK_INTERVAL = 0.1 -- seconds between AI decisions
local WAYPOINT_REACHED = 2.5 -- horizontal studs to count a path waypoint as reached
local DIRECT_CHASE_RANGE = 12 -- inside this (with line of sight) he runs straight at you
local STUCK_TIME = 3 -- seconds without progress before giving up on a destination
local LOOK_SWITCH_TIME = 1.2 -- seconds per left/right sweep while searching

local STATE_SPEEDS = {
	Patrol = Config.PatrolSpeed,
	Chase = Config.ChaseSpeed,
	Search = Config.SearchSpeed,
}

local rng = Random.new()

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Returns the player's character parts if they're alive, otherwise nil.
local function getLiveCharacter(player: Player)
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return character, humanoid, root
	end
	return nil
end

local PatrickAI = {}
PatrickAI.__index = PatrickAI

function PatrickAI.new(model: Model)
	local self = setmetatable({}, PatrickAI)

	self.Model = model
	self.Humanoid = model:WaitForChild("Humanoid") :: Humanoid
	self.Root = model:WaitForChild("HumanoidRootPart") :: BasePart
	self.Eyes = self.Root:WaitForChild("EyeAttachment") :: Attachment
	self.Call = self.Root:WaitForChild("PatrickCall") :: Sound
	self.HopJoint = self.Root:FindFirstChild("HopJoint") :: Motor6D?

	self.Alive = false
	self.State = nil
	self.Connections = {}

	-- Chase / search memory
	self.LastSeenPosition = nil
	self.LastSpotCall = -math.huge
	self.CaughtUntil = 0 -- pause after a catch
	self.LookUntil = nil -- set while looking around during Search
	self.LookStarted = 0

	-- Navigation
	self.Path = PathfindingService:CreatePath({
		AgentRadius = Config.AgentRadius,
		AgentHeight = Config.AgentHeight,
		AgentCanJump = false,
		WaypointSpacing = 4,
	})
	self.Waypoints = nil -- list of Vector3 to walk through; nil = nowhere to go
	self.WaypointIndex = 1
	self.LastRepath = 0
	self.LastPatrolPoint = nil
	self.ProgressPosition = nil
	self.ProgressTime = 0

	-- Cosmetic hop
	self.HopPhase = 0

	-- Line-of-sight rays ignore Patrick himself
	self.RayParams = RaycastParams.new()
	self.RayParams.FilterType = Enum.RaycastFilterType.Exclude
	self.RayParams.FilterDescendantsInstances = { model }

	return self
end

function PatrickAI:Start()
	self.Alive = true

	-- The server owns Patrick's physics so he never stutters when near a player
	self.Root:SetNetworkOwner(nil)

	self:SetState("Patrol")

	-- Catch on touch (any of his parts)
	for _, part in self.Model:GetDescendants() do
		if part:IsA("BasePart") and part.CanTouch then
			table.insert(self.Connections, part.Touched:Connect(function(hit)
				self:OnTouched(hit)
			end))
		end
	end

	-- Shut down cleanly if he's removed from the world
	table.insert(self.Connections, self.Model.AncestryChanged:Connect(function()
		if not self.Model:IsDescendantOf(workspace) then
			self:Destroy()
		end
	end))

	table.insert(self.Connections, RunService.Heartbeat:Connect(function(dt)
		self:OnHeartbeat(dt)
	end))

	task.spawn(self.ThinkLoop, self)
	task.spawn(self.CallLoop, self)
end

function PatrickAI:Destroy()
	self.Alive = false
	for _, connection in self.Connections do
		connection:Disconnect()
	end
	table.clear(self.Connections)
end

function PatrickAI:Log(...)
	if Config.Debug then
		print("[Patrick]", ...)
	end
end

---------------------------------------------------------------------------
-- State machine
---------------------------------------------------------------------------

function PatrickAI:SetState(newState: string)
	if self.State == newState then
		return
	end
	self:Log(self.State or "(start)", "->", newState)

	self.State = newState
	self.LookUntil = nil
	self.Humanoid.AutoRotate = true
	self.Humanoid.WalkSpeed = STATE_SPEEDS[newState]

	if newState == "Patrol" then
		self.Waypoints = nil -- picks a fresh patrol point on the next think
	end
end

function PatrickAI:ThinkLoop()
	while self.Alive do
		local now = os.clock()
		if now < self.CaughtUntil then
			-- Standing still for a moment after catching someone
			self.Humanoid:MoveTo(self.Root.Position)
		else
			self:Think(now)
		end
		task.wait(THINK_INTERVAL)
	end
end

function PatrickAI:Think(now: number)
	local player, seenPosition = self:FindVisiblePlayer()

	if player then
		-- CHASE: someone is in sight
		if self.State ~= "Chase" then
			self:SetState("Chase")
			self:Log("spotted", player.Name)
			self:TrySpotCall(now)
			self.LastRepath = 0 -- path immediately
		end
		self.LastSeenPosition = seenPosition

		if (seenPosition - self.Root.Position).Magnitude <= DIRECT_CHASE_RANGE then
			-- Close and in plain view: skip pathfinding and lunge straight at them
			self:SetWaypoints({ seenPosition })
		elseif now - self.LastRepath >= Config.RepathInterval then
			self.LastRepath = now
			self:PathTo(seenPosition)
		end
	elseif self.State == "Chase" then
		-- Lost sight: head to where we last saw them
		self:SetState("Search")
		self:Log("lost sight, searching")
		self:PathTo(self.LastSeenPosition)
	elseif self.State == "Search" then
		if self.LookUntil then
			if now >= self.LookUntil then
				self:Log("gave up searching")
				self:SetState("Patrol")
			end
		elseif self:HasArrived() then
			-- At the last seen spot: stop and look around (rotation happens in OnHeartbeat)
			self.LookUntil = now + Config.SearchLookTime
			self.LookStarted = now
			self.Humanoid.AutoRotate = false
			self.Humanoid:MoveTo(self.Root.Position)
		end
	else
		-- PATROL: pick a new waypoint whenever we reach the last one
		if self:HasArrived() then
			local point = self:PickPatrolPoint()
			if point then
				self:PathTo(point)
			end
		end
	end

	self:FollowPath()
	self:CheckStuck(now)
	self:CheckCatchDistance()
end

---------------------------------------------------------------------------
-- Vision
---------------------------------------------------------------------------

-- Returns the closest player Patrick can currently see, and the position he saw them at.
function PatrickAI:FindVisiblePlayer(): (Player?, Vector3?)
	local eye = self.Eyes.WorldPosition
	local facing = self.Root.CFrame.LookVector
	local minDot = math.cos(math.rad(Config.FieldOfView / 2))

	local bestPlayer, bestPosition, bestDistance = nil, nil, math.huge
	for _, player in Players:GetPlayers() do
		local character, _, root = getLiveCharacter(player)
		if not character then
			continue
		end

		local offset = root.Position - eye
		local distance = offset.Magnitude
		if distance > Config.SightRange or distance >= bestDistance then
			continue
		end

		-- Inside the view cone, or close enough to sense behind him
		local flat = Vector3.new(offset.X, 0, offset.Z)
		local inView = distance <= Config.AwarenessRange
			or flat.Magnitude < 0.01
			or facing:Dot(flat.Unit) >= minDot
		if not inView then
			continue
		end

		-- Line of sight: cast to the torso and the head; either being visible counts
		local head = character:FindFirstChild("Head")
		for _, targetPart in { root, head } do
			if targetPart then
				local result = workspace:Raycast(eye, targetPart.Position - eye, self.RayParams)
				if not result or result.Instance:IsDescendantOf(character) then
					bestPlayer, bestPosition, bestDistance = player, root.Position, distance
					break
				end
			end
		end
	end

	return bestPlayer, bestPosition
end

---------------------------------------------------------------------------
-- Navigation
---------------------------------------------------------------------------

function PatrickAI:SetWaypoints(list)
	self.Waypoints = list
	self.WaypointIndex = 1
	self.ProgressPosition = nil -- reset stuck detection
end

-- Computes a path to goal. If pathfinding fails, falls back to walking straight there.
function PatrickAI:PathTo(goal: Vector3)
	local ok = pcall(function()
		self.Path:ComputeAsync(self.Root.Position, goal)
	end)

	local list = {}
	if ok and self.Path.Status == Enum.PathStatus.Success then
		for i, waypoint in self.Path:GetWaypoints() do
			if i > 1 then -- first waypoint is where he's standing
				table.insert(list, waypoint.Position)
			end
		end
	end
	if #list == 0 then
		list = { goal }
	end
	self:SetWaypoints(list)
end

function PatrickAI:HasArrived(): boolean
	return self.Waypoints == nil or self.WaypointIndex > #self.Waypoints
end

function PatrickAI:FollowPath()
	local list = self.Waypoints
	if not list or self.LookUntil then
		return
	end

	-- Skip any waypoints we've already reached
	local target = list[self.WaypointIndex]
	while target and flatDistance(self.Root.Position, target) < WAYPOINT_REACHED do
		self.WaypointIndex += 1
		target = list[self.WaypointIndex]
	end

	if target then
		self.Humanoid:MoveTo(target)
	end
end

-- If he hasn't moved for a while (blocked, unreachable point), give up on the current goal.
function PatrickAI:CheckStuck(now: number)
	if self:HasArrived() or self.LookUntil then
		self.ProgressPosition = nil
		return
	end

	local position = self.Root.Position
	if not self.ProgressPosition or (position - self.ProgressPosition).Magnitude > 1 then
		self.ProgressPosition = position
		self.ProgressTime = now
	elseif now - self.ProgressTime > STUCK_TIME then
		self:Log("stuck, picking a new goal")
		-- Patrol picks a new point; Search starts looking around where he is
		self:SetWaypoints(nil)
	end
end

function PatrickAI:PickPatrolPoint(): Vector3?
	local folder = workspace:FindFirstChild("Waypoints")
	if not folder then
		return nil
	end

	local options = {}
	for _, part in folder:GetChildren() do
		if part:IsA("BasePart") and part ~= self.LastPatrolPoint then
			table.insert(options, part)
		end
	end
	if #options == 0 then
		return nil
	end

	local choice = options[rng:NextInteger(1, #options)]
	self.LastPatrolPoint = choice
	return choice.Position
end

---------------------------------------------------------------------------
-- Catching
---------------------------------------------------------------------------

function PatrickAI:OnTouched(hit: BasePart)
	local character = hit:FindFirstAncestorOfClass("Model")
	local player = character and Players:GetPlayerFromCharacter(character)
	if player then
		self:Catch(player)
	end
end

-- Backup for Touched, which can miss when both are moving fast.
function PatrickAI:CheckCatchDistance()
	for _, player in Players:GetPlayers() do
		local character, _, root = getLiveCharacter(player)
		if character and (root.Position - self.Root.Position).Magnitude <= Config.CatchDistance then
			self:Catch(player)
		end
	end
end

function PatrickAI:Catch(player: Player)
	local character, humanoid = getLiveCharacter(player)
	if not character then
		return
	end

	self:Log("caught", player.Name)
	humanoid.Health = 0 -- Roblox respawns them after Players.RespawnTime

	self.CaughtUntil = os.clock() + Config.CatchCooldown
	self:SetState("Patrol")
end

---------------------------------------------------------------------------
-- "Patrick!" call
---------------------------------------------------------------------------

function PatrickAI:PlayCall(reason: string)
	self:Log("PATRICK! (" .. reason .. ")")
	if self.Call.SoundId == "" then
		return -- no audio uploaded yet
	end
	self.Call:Play()
end

function PatrickAI:TrySpotCall(now: number)
	if now - self.LastSpotCall >= Config.SpotCallCooldown then
		self.LastSpotCall = now
		self:PlayCall("spotted")
	end
end

function PatrickAI:CallLoop()
	while self.Alive do
		task.wait(rng:NextNumber(Config.CallIntervalMin, Config.CallIntervalMax))
		if self.Alive then
			self:PlayCall("random")
		end
	end
end

---------------------------------------------------------------------------
-- Per-frame cosmetics: look-around rotation and the hop
---------------------------------------------------------------------------

function PatrickAI:OnHeartbeat(dt: number)
	if self.LookUntil then
		-- Sweep left, then right, then left...
		local sweep = math.floor((os.clock() - self.LookStarted) / LOOK_SWITCH_TIME)
		local direction = (sweep % 2 == 0) and 1 or -1
		local step = math.rad(Config.SearchTurnSpeed) * dt * direction
		self.Root.CFrame *= CFrame.Angles(0, step, 0)
	end

	if self.HopJoint then
		local velocity = self.Root.AssemblyLinearVelocity
		local moving = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > 1
		if moving then
			self.HopPhase += dt * Config.HopRate * math.pi
		elseif self.HopPhase == 0 then
			return
		else
			self.HopPhase = 0
		end
		local height = math.abs(math.sin(self.HopPhase)) * Config.HopHeight
		self.HopJoint.C0 = CFrame.new(0, height, 0)
	end
end

return PatrickAI
