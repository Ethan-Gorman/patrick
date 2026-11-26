--[[
	PlayerConfig
	Movement and stamina numbers for the player.
	Compare with PatrickConfig: Patrick patrols at 13 and chases at 18.
]]

local PlayerConfig = {
	-- Speeds (studs/sec)
	WalkSpeed = 16, -- normal walking (Roblox default)
	SprintSpeed = 24, -- holding sprint - outruns Patrick's chase (18) while stamina lasts
	ExhaustedSpeed = 12, -- after running out of stamina - slower than Patrick even when he's patrolling!

	-- Stamina
	MaxStamina = 100,
	StaminaDrain = 20, -- per second while sprinting (100 / 20 = 5 seconds of sprint)
	StaminaRegen = 12, -- per second while not sprinting
	StaminaRegenDelay = 1, -- seconds after you stop sprinting before regen starts
	ExhaustedRecoverAt = 30, -- once empty, you can't sprint again until stamina reaches this

	-- Camera
	NormalFov = 70,
	SprintFov = 80, -- slight zoom-out while sprinting for a sense of speed
}

return PlayerConfig
