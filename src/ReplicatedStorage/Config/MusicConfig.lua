--[[
	MusicConfig
	Three looping music layers that crossfade based on how close Patrick is.
	Swap any SoundId for your own uploads - keep them loopable and roughly the same mood.
	Tracks are free Roblox-licensed music (APM / DistroKid) from the Creator Store.
]]

local MusicConfig = {
	Layers = {
		-- Far away: low unsettling drone
		Calm = { SoundId = "rbxassetid://1843721367", Volume = 0.45 }, -- "Low Drone 19" (APM)
		-- Getting close: creeping dread
		Tension = { SoundId = "rbxassetid://1837172508", Volume = 0.6 }, -- "The Fear Within" (APM)
		-- Right on you, or chasing you
		Chase = { SoundId = "rbxassetid://80586845389169", Volume = 0.75 }, -- "Horror Chase"
	},

	-- Distances to Patrick (studs) where each layer fades in.
	-- Tension: starts fading in at TensionFar, fully in by TensionNear.
	TensionFar = 90,
	TensionNear = 40,
	-- Chase: starts fading in at ChaseFar, fully in by ChaseNear
	-- (and always full while Patrick is actually chasing you).
	ChaseFar = 35,
	ChaseNear = 15,

	-- Crossfade speeds (higher = faster)
	FadeInSpeed = 2.5, -- music swelling up
	FadeOutSpeed = 0.6, -- music calming down slowly after he's gone

	MasterVolume = 1,
}

return MusicConfig
