--[[
	ShopConfig
	Everything you can buy with Robux.

	AFTER PUBLISHING: create each item on the Creator Hub (your experience > Monetization >
	Passes / Developer Products), then paste its ID into `Id` below.
	  - Kind "GamePass" -> a Pass (bought once, kept forever)
	  - Kind "Product"  -> a Developer Product (bought again each time)
	While an Id is 0, the item can be tried for free in Studio playtests and is hidden in the
	live game, so nothing breaks before you've set the IDs up.
	`Price` is only shown until the real price loads from Roblox; set the real price on the Hub.
]]

return {
	Items = {
		-- Game passes (permanent)
		{ Key = "SpeedCoil", Kind = "GamePass", Id = 0, Price = 99, Icon = "\u{1F300}", Name = "Speed Coil",
			Description = "Equip it to move 25% faster. Yours forever." },
		{ Key = "Flashlight", Kind = "GamePass", Id = 0, Price = 79, Icon = "\u{1F526}", Name = "Flashlight",
			Description = "A real flashlight beam for the dark. Yours forever." },
		{ Key = "BunnyEars", Kind = "GamePass", Id = 0, Price = 49, Icon = "\u{1F430}", Name = "Bunny Ears",
			Description = "Wear a pair of Patrick's ears. Purely cosmetic." },

		-- Developer products (consumable)
		{ Key = "PatrickScare", Kind = "Product", Id = 0, Price = 25, Icon = "\u{1F631}", Name = "Patrick Scare",
			Description = "Jumpscare EVERYONE else in the server with Patrick's face." },
		{ Key = "CarrotBait", Kind = "Product", Id = 0, Price = 15, Icon = "\u{1F955}", Name = "Carrot Bait",
			Description = "Patrick stops to eat a carrot for 12 seconds. Can't catch anyone while eating." },
		{ Key = "EnergyDrink", Kind = "Product", Id = 0, Price = 10, Icon = "\u{26A1}", Name = "Energy Drink",
			Description = "Unlimited stamina for 45 seconds." },
		{ Key = "LettuceRadar", Kind = "Product", Id = 0, Price = 15, Icon = "\u{1F4E1}", Name = "Lettuce Radar",
			Description = "See every lettuce through the walls for 25 seconds." },
		{ Key = "LuckyCarrot", Kind = "Product", Id = 0, Price = 20, Icon = "\u{1F340}", Name = "Lucky Carrot",
			Description = "The next time Patrick catches you, you're whisked back to safety instead." },
	},

	-- Effects
	SpeedCoilMultiplier = 1.25, -- walk 16 -> 20, sprint 24 -> 30 (Patrick chases at 18)
	CarrotBaitSeconds = 12,
	EnergyDrinkSeconds = 45,
	RadarSeconds = 25,
	PatrickScareCooldown = 30, -- seconds between server-wide scares; extra purchases queue up
}
