--[[
	Sfx (client)
	Small helper for sound effects. Everything goes through the "SFX" SoundGroup so the
	settings menu can turn all effects up or down at once.

	  Sfx.Play("Pickup")                  -- 2D one-shot
	  Sfx.Make("Static", part, { Looped = true })  -- a Sound you control (3D if parented to a part)
]]

local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Config.SoundConfig)

local Sfx = {}

function Sfx.Group(): SoundGroup
	local group = SoundService:FindFirstChild("SFX")
	if not group then
		group = Instance.new("SoundGroup")
		group.Name = "SFX"
		group.Volume = 1
		group.Parent = SoundService
	end
	return group
end

local function pickId(entry)
	if typeof(entry.Id) == "table" then
		return entry.Id[math.random(1, #entry.Id)]
	end
	return entry.Id
end

function Sfx.Make(name: string, parent: Instance?, props: { [string]: any }?): Sound
	local entry = Config[name]
	assert(entry, "Unknown sound: " .. name)
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = pickId(entry)
	sound.Volume = entry.Volume
	sound.SoundGroup = Sfx.Group()
	if props then
		for k, v in props do
			sound[k] = v
		end
	end
	sound.Parent = parent or Sfx.Group()
	return sound
end

function Sfx.Play(name: string, props: { [string]: any }?, parent: Instance?): Sound
	local sound = Sfx.Make(name, parent, props)
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	return sound
end

return Sfx
