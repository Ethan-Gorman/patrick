--[[
	PatrickConfig
	All the tunable numbers for Patrick's AI live here.
	Default player WalkSpeed is 16, so speeds are tuned around that.
]]

local PatrickConfig = {
	-- Movement speeds (studs/sec)
	PatrolSpeed = 13, -- slower than the player while wandering
	SearchSpeed = 14, -- heading to where he last saw you
	ChaseSpeed = 18, -- faster than the player once he's seen you

	-- Vision
	SightRange = 60, -- max line-of-sight distance
	CrawlSightMultiplier = 0.6, -- crawling players are only seen within SightRange * this
	FieldOfView = 220, -- total view cone in degrees (360 = sees all around)
	AwarenessRange = 10, -- within this he notices you even behind him (still needs clear line of sight)

	-- Chasing / searching
	RepathInterval = 0.5, -- how often the chase path is recomputed
	SearchLookTime = 4, -- seconds spent looking around at the last seen spot
	SearchTurnSpeed = 140, -- degrees/sec while looking around

	-- Hunting ("director"): instead of wandering randomly, he usually heads for a spot
	-- somewhere near a player, so he keeps finding his way to people in a big maze
	HuntChance = 1, -- chance each new patrol goal is near a player (0 = pure random patrol)
	HuntOffsetMin = 4, -- he goes to a random spot this far from the player...
	HuntOffsetMax = 14, -- ...up to this far, so he doesn't know exactly where you are
	HuntRetargetTime = 5, -- seconds before he re-aims at where players are now

	-- Hearing: sprinting players make noise
	HearingRange = 60, -- studs (0 = deaf)
	HearSpeed = 20, -- players moving faster than this are heard (walk = 16, sprint = 24)

	-- Catching
	CatchDistance = 4, -- backup distance check in case Touched misses
	CatchCooldown = 3, -- seconds he stands still after catching someone
	JumpscareDuration = 1.6, -- seconds of jumpscare before the caught player dies
	JumpscareSoundId = "", -- empty = the Scream in SoundConfig; or paste another id here

	-- "Patrick!" call
	CallIntervalMin = 20,
	CallIntervalMax = 40,
	SpotCallCooldown = 8, -- don't spam the call if he keeps re-spotting you

	-- Pathfinding agent (keep in sync with the model's size)
	AgentRadius = 2.5, -- 3 made furniture-lined corridors look too narrow and cut off parts of the maze
	AgentHeight = 9,

	-- Cosmetic hop while moving
	HopHeight = 0.6,
	HopRate = 7, -- hops per second-ish

	-- Prints state changes to Output (handy while tweaking; off for release)
	Debug = false,
}

return PatrickConfig
