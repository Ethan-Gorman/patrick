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
	FieldOfView = 220, -- total view cone in degrees (360 = sees all around)
	AwarenessRange = 10, -- within this he notices you even behind him (still needs clear line of sight)

	-- Chasing / searching
	RepathInterval = 0.5, -- how often the chase path is recomputed
	SearchLookTime = 4, -- seconds spent looking around at the last seen spot
	SearchTurnSpeed = 140, -- degrees/sec while looking around

	-- Catching
	CatchDistance = 4, -- backup distance check in case Touched misses
	CatchCooldown = 3, -- seconds he stands still after catching someone

	-- "Patrick!" call
	CallIntervalMin = 20,
	CallIntervalMax = 40,
	SpotCallCooldown = 8, -- don't spam the call if he keeps re-spotting you

	-- Pathfinding agent (keep in sync with the model's size)
	AgentRadius = 2,
	AgentHeight = 9,

	-- Cosmetic hop while moving
	HopHeight = 0.6,
	HopRate = 7, -- hops per second-ish

	-- Prints state changes to Output
	Debug = true,
}

return PatrickConfig
