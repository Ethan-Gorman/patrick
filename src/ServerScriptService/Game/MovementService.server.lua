--[[
	MovementService
	- Crawling: the client asks via Remotes.SetCrawl(true/false). The server shrinks the
	  character's body height (R15 scaling) so it physically fits through crawl vents, and
	  won't stand you back up if there's no headroom. Sets the player attribute "Crawling",
	  which the sprint script, music, HUD and Patrick all read.
	- Climb gaps: ProximityPrompts on parts tagged "ClimbGap" lift you through the hole.
]]

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Config.PlayerConfig)
local SetCrawl = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SetCrawl")

local STAND_CLEARANCE = 4.5 -- studs of free space needed above your root part to stand up
local CLIMB_IN_TIME = 0.3
local CLIMB_OUT_TIME = 0.35
local CLIMB_EXIT_DISTANCE = 3.2 -- how far past the wall you land

---------------------------------------------------------------------------
-- Crawling
---------------------------------------------------------------------------

local function getParts(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return character, humanoid, root
	end
	return nil
end

-- Scales body height relative to the avatar's normal height. Returns false for avatars
-- that can't be scaled (R6).
local function setHeightScale(humanoid: Humanoid, scale: number): boolean
	local value = humanoid:FindFirstChild("BodyHeightScale")
	if not value or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return false
	end
	local standing = humanoid:GetAttribute("StandingHeightScale")
	if not standing then
		standing = value.Value
		humanoid:SetAttribute("StandingHeightScale", standing)
	end
	value.Value = standing * scale
	return true
end

local function hasHeadroom(character: Model, root: BasePart): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	-- check a few points around you, not just the centre
	for _, offset in { Vector3.zero, Vector3.new(0.8, 0, 0), Vector3.new(-0.8, 0, 0), Vector3.new(0, 0, 0.8), Vector3.new(0, 0, -0.8) } do
		if workspace:Raycast(root.Position + offset, Vector3.new(0, STAND_CLEARANCE, 0), params) then
			return false
		end
	end
	return true
end

SetCrawl.OnServerEvent:Connect(function(player: Player, wantCrawl: any)
	if typeof(wantCrawl) ~= "boolean" then
		return
	end
	local character, humanoid, root = getParts(player)
	if not character or wantCrawl == (player:GetAttribute("Crawling") == true) then
		return
	end

	if wantCrawl then
		if setHeightScale(humanoid, Config.CrawlHeightScale) then
			player:SetAttribute("Crawling", true)
		end
	elseif hasHeadroom(character, root) then
		setHeightScale(humanoid, 1)
		player:SetAttribute("Crawling", false)
	else
		player:SetAttribute("CrawlBlocked", os.clock()) -- client shows "no room to stand"
	end
end)

local function onPlayerAdded(player: Player)
	player:SetAttribute("Crawling", false)
	player.CharacterAdded:Connect(function()
		player:SetAttribute("Crawling", false) -- new characters spawn standing
	end)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

---------------------------------------------------------------------------
-- Climbing through gaps
---------------------------------------------------------------------------

local climbing = {}

local function climbThrough(player: Player, point: BasePart)
	local character, _, root = getParts(player)
	if not character or climbing[player] or player:GetAttribute("Caught") then
		return
	end
	climbing[player] = true

	-- which side of the wall are we on? go to the other one
	local through = point.CFrame.LookVector
	if (root.Position - point.Position):Dot(through) > 0 then
		through = -through
	end
	local floorHeight = root.Position.Y
	local inGap = Vector3.new(point.Position.X, point.Position.Y, point.Position.Z) + through * 0.2
	local landing = Vector3.new(point.Position.X, floorHeight, point.Position.Z) + through * CLIMB_EXIT_DISTANCE

	root.Anchored = true
	local lookAt = function(pos: Vector3)
		return CFrame.lookAt(pos, pos + Vector3.new(through.X, 0, through.Z))
	end
	local tweenIn = TweenService:Create(root, TweenInfo.new(CLIMB_IN_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = lookAt(inGap) })
	tweenIn:Play()
	tweenIn.Completed:Wait()
	local tweenOut = TweenService:Create(root, TweenInfo.new(CLIMB_OUT_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = lookAt(landing) })
	tweenOut:Play()
	tweenOut.Completed:Wait()
	if root.Parent and not player:GetAttribute("Caught") then
		root.Anchored = false
	end
	climbing[player] = nil
end

local function hookClimbGap(point: Instance)
	local prompt = point:FindFirstChildOfClass("ProximityPrompt") or point:WaitForChild("ProximityPrompt", 5)
	if prompt then
		prompt.Triggered:Connect(function(player)
			climbThrough(player, point :: BasePart)
		end)
	end
end
for _, point in CollectionService:GetTagged("ClimbGap") do
	task.spawn(hookClimbGap, point)
end
CollectionService:GetInstanceAddedSignal("ClimbGap"):Connect(hookClimbGap)

Players.PlayerRemoving:Connect(function(player)
	climbing[player] = nil
end)
