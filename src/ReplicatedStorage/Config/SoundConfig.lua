--[[
	SoundConfig
	Every sound effect in the game. Swap any SoundId for your own upload.
	All free from the Roblox Creator Store (ProSoundEffects / APM / DistroKid where possible).
	Music lives in MusicConfig; Patrick's "Patrick!" call is on his model.
]]

return {
	-- Patrick
	Scream = { Id = "rbxassetid://109961399514238", Volume = 2.5 }, -- when he catches you
	Footstep = { Id = { "rbxassetid://75950291784893", "rbxassetid://122214711152987" }, Volume = 1.6 }, -- his hops, 3D
	Spotted = { Id = "rbxassetid://1846887425", Volume = 0.9 }, -- sting when he first sees you (APM)
	Heartbeat = { Id = "rbxassetid://6202853067", Volume = 0.9 }, -- loops, louder/faster as he nears

	-- Objective
	Pickup = { Id = "rbxassetid://85966377291898", Volume = 1.2 }, -- lettuce crunch
	Door = { Id = "rbxassetid://137843505116528", Volume = 1.6 }, -- exit door opening/closing, 3D
	Escape = { Id = "rbxassetid://92353385304048", Volume = 1 },

	-- Ambience
	Hum = { Id = "rbxassetid://9112823813", Volume = 0.12 }, -- fluorescent buzz, always on (ProSoundEffects)
	Static = { Id = "rbxassetid://133315589251772", Volume = 0.5 }, -- TV static, 3D at each TV

	-- UI
	Click = { Id = "rbxassetid://117649901456711", Volume = 0.6 },
}
