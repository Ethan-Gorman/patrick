--[[
	SoundEffects (client)
	All the gameplay sound effects, driven by what this client can see:
	  - fluorescent hum, always on, quietly
	  - heartbeat that gets louder/faster as Patrick gets closer
	  - Patrick's footsteps: 3D thuds from his body, faster when he's chasing
	  - static from every TV
	  - a sting the moment Patrick spots you
	  - crunch when lettuce is collected, the exit door opening/closing, escape jingle
	The scream on getting caught is in the Jumpscare script. Sounds are set in SoundConfig.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sfx = require(ReplicatedStorage.Shared.Sfx)
local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local gameState = ReplicatedStorage:WaitForChild("GameState")

local player = Players.LocalPlayer

local HEARTBEAT_FAR, HEARTBEAT_NEAR = 60, 12 -- studs: silent beyond FAR, loudest at NEAR
local STEP_INTERVAL = { Patrol = 0.48, Search = 0.42, Chase = 0.3 } -- seconds between his footsteps

-- Ambient hum ---------------------------------------------------------------

Sfx.Make("Hum", nil, { Looped = true }):Play()

-- Heartbeat ------------------------------------------------------------------

local heartbeatVolume = SoundConfig.Heartbeat.Volume
local heartbeat = Sfx.Make("Heartbeat", nil, { Looped = true, Volume = 0 })
heartbeat:Play()

-- Patrick: footsteps + spotted sting ------------------------------------------

local stepTimers = {} -- model -> seconds until next step
local wasSeen = false

local function rootOf(model: Instance): BasePart?
	return model:IsA("Model") and model:IsDescendantOf(workspace) and model.PrimaryPart or nil
end

RunService.Heartbeat:Connect(function(dt)
	local character = player.Character
	local myRoot = character and character:FindFirstChild("HumanoidRootPart")
	local nearest, seen = math.huge, false

	for _, model in CollectionService:GetTagged("Patrick") do
		local root = rootOf(model)
		if not root then
			continue
		end
		if myRoot then
			nearest = math.min(nearest, (root.Position - myRoot.Position).Magnitude)
		end
		local state = model:GetAttribute("State")
		if state == "Chase" and model:GetAttribute("TargetUserId") == player.UserId then
			seen = true
		end

		-- footsteps while he's moving
		local velocity = root.AssemblyLinearVelocity
		if Vector3.new(velocity.X, 0, velocity.Z).Magnitude > 1.5 then
			stepTimers[model] = (stepTimers[model] or 0) - dt
			if stepTimers[model] <= 0 then
				stepTimers[model] = STEP_INTERVAL[state] or 0.45
				Sfx.Play("Footstep", {
					PlaybackSpeed = math.random(70, 85) / 100, -- low and heavy
					RollOffMode = Enum.RollOffMode.InverseTapered,
					RollOffMinDistance = 8,
					RollOffMaxDistance = 90,
				}, root)
			end
		else
			stepTimers[model] = 0
		end
	end

	-- heartbeat: silent when he's far, pounding when he's close (or watching you)
	local danger = math.clamp((HEARTBEAT_FAR - nearest) / (HEARTBEAT_FAR - HEARTBEAT_NEAR), 0, 1)
	if seen then
		danger = math.max(danger, 0.7)
	end
	if player:GetAttribute("Caught") or player:GetAttribute("Escaped") then
		danger = 0
	end
	heartbeat.Volume += (heartbeatVolume * danger - heartbeat.Volume) * math.min(1, dt * 3)
	heartbeat.PlaybackSpeed = 0.9 + 0.6 * danger

	-- sting the moment he spots you
	if seen and not wasSeen then
		Sfx.Play("Spotted")
	end
	wasSeen = seen
end)

-- TV static ------------------------------------------------------------------

local function addStatic(screen: Instance)
	if screen:IsA("BasePart") and not screen:FindFirstChild("Static") then
		local sound = Sfx.Make("Static", screen, {
			Looped = true,
			RollOffMode = Enum.RollOffMode.InverseTapered,
			RollOffMinDistance = 4,
			RollOffMaxDistance = 30,
			TimePosition = math.random() * 100, -- so TVs aren't in sync
		})
		sound:Play()
	end
end
for _, screen in CollectionService:GetTagged("TVStatic") do
	addStatic(screen)
end
CollectionService:GetInstanceAddedSignal("TVStatic"):Connect(addStatic)

-- Objective sounds -------------------------------------------------------------

local lastCount = gameState:GetAttribute("LettuceCollected") or 0
gameState:GetAttributeChangedSignal("LettuceCollected"):Connect(function()
	local count = gameState:GetAttribute("LettuceCollected") or 0
	if count > lastCount then
		Sfx.Play("Pickup")
	end
	lastCount = count
end)

gameState:GetAttributeChangedSignal("ExitOpen"):Connect(function()
	local door = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Maze")
		and workspace.Map.Maze:FindFirstChild("Exit") and workspace.Map.Maze.Exit:FindFirstChild("ExitDoor")
	-- 3D at the door, plus a quieter 2D copy so everyone in the maze hears that it opened
	if door then
		Sfx.Play("Door", { RollOffMaxDistance = 120 }, door)
	end
	if gameState:GetAttribute("ExitOpen") then
		Sfx.Play("Door", { Volume = 0.5 })
	end
end)

player:GetAttributeChangedSignal("Escaped"):Connect(function()
	if player:GetAttribute("Escaped") then
		Sfx.Play("Escape")
	end
end)
