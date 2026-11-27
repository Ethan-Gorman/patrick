--[[
	Music (client-side)
	Three looping layers - Calm, Tension, Chase - all playing at once, with their volumes
	crossfaded by how close the nearest Patrick is. If Patrick is actually chasing *you*
	(his "State"/"TargetUserId" attributes, set by the server), Chase goes to full.
	Music cuts out during the jumpscare and drops back to calm after escaping.
	Settings live in ReplicatedStorage.Config.MusicConfig.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Config.MusicConfig)

local player = Players.LocalPlayer

-- All music goes through one SoundGroup so a future settings menu can turn it down
local group = Instance.new("SoundGroup")
group.Name = "Music"
group.Volume = Config.MasterVolume
group.Parent = SoundService

local layers = {} -- name -> { sound, volume (current 0-1 weight) }
for name, settings in Config.Layers do
	local sound = Instance.new("Sound")
	sound.Name = name .. "Music"
	sound.SoundId = settings.SoundId
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = group
	sound.Parent = group
	sound:Play()
	layers[name] = { sound = sound, maxVolume = settings.Volume, weight = 0 }
end

-- 0 at `far`, 1 at `near`
local function ramp(distance: number, far: number, near: number): number
	return math.clamp((far - distance) / (far - near), 0, 1)
end

-- Nearest Patrick, and whether any Patrick is chasing this player
local function patrickInfo(from: Vector3): (number, boolean)
	local nearest, chasingMe = math.huge, false
	for _, model in CollectionService:GetTagged("Patrick") do
		if model:IsA("Model") and model:IsDescendantOf(workspace) and model.PrimaryPart then
			nearest = math.min(nearest, (model.PrimaryPart.Position - from).Magnitude)
			if model:GetAttribute("State") == "Chase" and model:GetAttribute("TargetUserId") == player.UserId then
				chasingMe = true
			end
		end
	end
	return nearest, chasingMe
end

RunService.RenderStepped:Connect(function(dt)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")

	-- Target mix
	local calm, tension, chase = 1, 0, 0
	if player:GetAttribute("Caught") then
		calm, tension, chase = 0, 0, 0 -- silence: let the jumpscare hit
	elseif root and not player:GetAttribute("Escaped") then
		local distance, chasingMe = patrickInfo(root.Position)
		chase = chasingMe and 1 or ramp(distance, Config.ChaseFar, Config.ChaseNear)
		tension = ramp(distance, Config.TensionFar, Config.TensionNear) * (1 - chase)
		calm = math.max(0, 1 - tension - chase)
	end
	local targets = { Calm = calm, Tension = tension, Chase = chase }

	for name, layer in layers do
		local target = targets[name]
		local speed = target > layer.weight and Config.FadeInSpeed or Config.FadeOutSpeed
		if player:GetAttribute("Caught") then
			speed = 10 -- cut fast
		end
		layer.weight += (target - layer.weight) * math.min(1, dt * speed)
		layer.sound.Volume = layer.maxVolume * layer.weight
	end
end)
