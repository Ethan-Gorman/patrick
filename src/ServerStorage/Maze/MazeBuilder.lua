--[[
	MazeBuilder
	Builds the whole level from MazeLayout. It's an editor tool, not a game script:
	run it from the Studio command bar whenever you change MazeLayout or the style below.

	    require(game.ServerStorage.Maze.MazeBuilder:Clone()).Build()

	(:Clone() makes Studio load your latest edits instead of a cached copy.)

	It wipes and rebuilds: Workspace.Map.Maze, Workspace.Lettuce, Workspace.Waypoints.
	It also moves the SpawnLocation and Patrick, and sets the Lighting mood.
]]

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Lighting = game:GetService("Lighting")
local ServerStorage = game:GetService("ServerStorage")

-- Cloned so edits are always picked up (Studio caches required modules)
local Layout = require(ServerStorage:WaitForChild("Maze"):WaitForChild("MazeLayout"):Clone())
local PropFactory = require(ServerStorage.Maze:WaitForChild("PropFactory"):Clone())

---------------------------------------------------------------------------
-- Dimensions & style
---------------------------------------------------------------------------

local CELL = Layout.CellSize or 12 -- studs per maze cell (corridors are CELL - WALL_T wide)
local WALL_T = 1
local WALL_H = 12
local ROOM_DEPTH = 24 -- start/exit rooms
local ROOM_HALF_WIDTH = 18

local COLS, ROWS = Layout.Cols, Layout.Rows
local MAZE_W, MAZE_D = COLS * CELL, ROWS * CELL
-- Top-left corner of the maze. Column 8 (the entrance) ends up centred on x = 0.
local ORIGIN = Vector3.new(-MAZE_W / 2, 0, 0)

local COLORS = {
	Wall = Color3.fromRGB(50, 45, 60), -- dark foam-panel walls
	Floor = Color3.fromRGB(40, 36, 46),
	Ceiling = Color3.fromRGB(214, 204, 160), -- backrooms yellow-white tiles
	CeilingGrid = Color3.fromRGB(160, 150, 112),
	Panel = Color3.fromRGB(255, 250, 232),
	PanelDead = Color3.fromRGB(110, 106, 92),
	PanelLight = Color3.fromRGB(255, 243, 212),
	Safe = Color3.fromRGB(70, 255, 120),
	Door = Color3.fromRGB(90, 24, 30),
	Beanbag = Color3.fromRGB(75, 40, 120),
}

-- RGB LED colours (the client script slowly cycles these anyway)
local LED_COLORS = {
	Color3.fromRGB(170, 60, 255),
	Color3.fromRGB(40, 120, 255),
	Color3.fromRGB(255, 50, 170),
	Color3.fromRGB(255, 40, 60),
	Color3.fromRGB(0, 220, 255),
}

-- Graffiti on the walls
local GRAFFITI = {
	"PATRICK!", "patrick??", "he can hear u", "LETTUCE = FREEDOM", "RUN",
	"4 \u{1F96C} = \u{1F6AA}", "not a normal bunny", "W", "hare today\ngone tomorrow",
	"who keeps calling him??", "lettuce pray", "rabbit or hare?", "don't look behind you",
	"green rooms = safe", "he's faster than u",
}

-- Decoration density (chance per maze cell)
local PROP_CHANCE = 0.28 -- furniture against a wall
local FLOATING_CHANCE = 0.05 -- a chair hanging in mid-air
local BLOOD_CHANCE = 0.15
local GLASS_CHANCE = 0.1
local SMEAR_CHANCE = 0.03 -- per wall face

-- Furniture mix: { weight, builder }
local PROP_TABLE = {
	{ 8, function(b, r) return PropFactory.Chair(b, r, "upright") end },
	{ 10, function(b, r) return PropFactory.Chair(b, r, "tipped") end },
	{ 10, function(b, r) return PropFactory.Chair(b, r, "broken") end },
	{ 6, function(b, r) return PropFactory.Desk(b, r, false) end },
	{ 8, function(b, r) return PropFactory.Desk(b, r, true) end },
	{ 8, PropFactory.Couch },
	{ 5, function(b, r) return PropFactory.FilingCabinet(b, r, false) end },
	{ 6, function(b, r) return PropFactory.FilingCabinet(b, r, true) end },
	{ 7, PropFactory.TV },
	{ 5, PropFactory.Lamp },
	-- paradox props
	{ 6, PropFactory.CeilingChair },
	{ 4, PropFactory.ChairTower },
	{ 5, PropFactory.DeskInWall },
	{ 7, PropFactory.DoorToNowhere },
}

-- Shortcut hole sizes
local CRAWL_W, CRAWL_H = 4.5, 3.4 -- crawl vent at floor level
local CLIMB_W, CLIMB_BOTTOM, CLIMB_TOP = 4.2, 2.6, 6.8 -- smashed gap you climb through

local LIGHT_DEAD_CHANCE = 0.4 -- lots of dead panels = long dark stretches
local LIGHT_FLICKER_CHANCE = 0.3

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local UP = Vector3.yAxis
local DECOR = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
local rng: Random

local function block(parent, name, size, cframe, color, material, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in props do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function folder(parent, name)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function cellCenter(cell): Vector3
	return ORIGIN + Vector3.new((cell[1] + 0.5) * CELL, 0, (cell[2] + 0.5) * CELL)
end

local function hasWall(row: string, index0: number): boolean
	return row:sub(index0 + 1, index0 + 1) == "1"
end

-- A text sign: a flat part with a SurfaceGui on its front face. Front faces `facing`.
local function sign(parent, name, size, position, facing, text, textColor, bgColor, font)
	local part = block(parent, name, size, CFrame.lookAt(position, position + facing), bgColor or Color3.new(), Enum.Material.SmoothPlastic, DECOR)
	if not bgColor then
		part.Transparency = 1
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Gui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	gui.Brightness = 1.5
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = font or Enum.Font.GothamBlack
	label.Text = text
	label.TextColor3 = textColor
	label.Parent = gui
	return part, label
end

---------------------------------------------------------------------------
-- Walls + decoration
---------------------------------------------------------------------------

-- Walls with a shortcut cut into them are left out of the runs and built by buildShortcuts
local shortcutEdges = {}
local function shortcutKey(spec): string
	local i, j, side = spec[1], spec[2], spec[3]
	if side == "E" then
		return "V" .. (i + 1) .. ":" .. j
	end
	return "H" .. (j + 1) .. ":" .. i
end
for _, list in { Layout.CrawlHoles or {}, Layout.ClimbGaps or {} } do
	for _, spec in list do
		shortcutEdges[shortcutKey(spec)] = true
	end
end
local function solidH(line: number, column: number): boolean
	return hasWall(Layout.H[line + 1], column) and not shortcutEdges["H" .. line .. ":" .. column]
end
local function solidV(line: number, row: number): boolean
	return hasWall(Layout.V[row + 1], line) and not shortcutEdges["V" .. line .. ":" .. row]
end

-- Merges neighbouring wall segments into long runs so there are far fewer parts.
local function collectWallRuns()
	local runs = {}
	for j = 0, ROWS do -- horizontal walls (run along X)
		local i = 0
		while i < COLS do
			if solidH(j, i) then
				local a = i
				while i + 1 < COLS and solidH(j, i + 1) do
					i += 1
				end
				table.insert(runs, {
					along = Vector3.xAxis,
					cells = i - a + 1,
					center = ORIGIN + Vector3.new((a + i + 1) / 2 * CELL, 0, j * CELL),
					-- outer walls only get decorated on the inside
					inward = (j == 0 and Vector3.zAxis) or (j == ROWS and -Vector3.zAxis) or nil,
				})
			end
			i += 1
		end
	end
	for i = 0, COLS do -- vertical walls (run along Z)
		local j = 0
		while j < ROWS do
			if solidV(i, j) then
				local a = j
				while j + 1 < ROWS and solidV(i, j + 1) do
					j += 1
				end
				table.insert(runs, {
					along = Vector3.zAxis,
					cells = j - a + 1,
					center = ORIGIN + Vector3.new(i * CELL, 0, (a + j + 1) / 2 * CELL),
					inward = (i == 0 and Vector3.xAxis) or (i == COLS and -Vector3.xAxis) or nil,
				})
			end
			j += 1
		end
	end
	return runs
end

local function wallPart(parent, center: Vector3, along: Vector3, length: number)
	local size = along == Vector3.xAxis and Vector3.new(length + WALL_T, WALL_H, WALL_T)
		or Vector3.new(WALL_T, WALL_H, length + WALL_T)
	return block(parent, "Wall", size, CFrame.new(center + UP * WALL_H / 2), COLORS.Wall, Enum.Material.Fabric)
end

-- CFrame on a wall face: X = along the wall, Y = up, Z = out of the face
local function faceFrame(center: Vector3, along: Vector3, normal: Vector3, height: number, offsetAlong: number, out: number)
	local pos = center + normal * (WALL_T / 2 + out) + UP * height + along * offsetAlong
	return CFrame.fromMatrix(pos, along, UP, normal)
end

local function ledStrip(parent, center, along, normal, length)
	local strip = block(parent, "LED", Vector3.new(length, 0.3, 0.12), faceFrame(center, along, normal, 0.55, 0, 0.06),
		LED_COLORS[rng:NextInteger(1, #LED_COLORS)], Enum.Material.Neon, DECOR)
	CollectionService:AddTag(strip, "RGBLight")
end

-- Zig-zag of glowing bars, like modular RGB light-bar panels
local function lightBars(parent, center, along, normal)
	local color = LED_COLORS[rng:NextInteger(1, #LED_COLORS)]
	local count = rng:NextInteger(3, 5)
	local spacing = 3.2 * math.sin(math.rad(50))
	for k = 0, count - 1 do
		local offset = (k - (count - 1) / 2) * spacing
		local angle = (k % 2 == 0) and 50 or -50
		local cf = faceFrame(center, along, normal, 7, offset, 0.06) * CFrame.Angles(0, 0, math.rad(angle))
		local bar = block(parent, "LightBar", Vector3.new(0.3, 3.2, 0.12), cf, color, Enum.Material.Neon, DECOR)
		CollectionService:AddTag(bar, "RGBLight")
	end
end

local function graffiti(parent, center, along, normal, maxWidth)
	local text = GRAFFITI[rng:NextInteger(1, #GRAFFITI)]
	local width = math.min(maxWidth, 7)
	local pos = faceFrame(center, along, normal, rng:NextNumber(4, 6.5), rng:NextNumber(-1, 1), 0.08).Position
	local _, label = sign(parent, "Graffiti", Vector3.new(width, 2.6, 0.05), pos, normal, text,
		LED_COLORS[rng:NextInteger(1, #LED_COLORS)], nil, Enum.Font.PermanentMarker)
	label.Rotation = rng:NextNumber(-8, 8)
	label.TextStrokeTransparency = 0.4
end

local function buildWalls(parent)
	local walls = folder(parent, "Walls")
	local decor = folder(parent, "WallDecor")
	local runs = collectWallRuns()
	for index, run in runs do
		local length = run.cells * CELL
		wallPart(walls, run.center, run.along, length)

		local side = run.along == Vector3.xAxis and Vector3.zAxis or Vector3.xAxis
		local faces = run.inward and { run.inward } or { side, -side }
		for _, normal in faces do
			ledStrip(decor, run.center, run.along, normal, length - 0.2)
		end

		-- Every few walls gets light bars or a graffiti tag on one face
		local face = faces[rng:NextInteger(1, #faces)]
		local roll = rng:NextNumber()
		if run.cells >= 2 and roll < 0.35 then
			lightBars(decor, run.center, run.along, face)
		elseif roll > 0.8 then
			graffiti(decor, run.center, run.along, face, length - 3)
		end

		if index % 60 == 0 then
			task.wait()
		end
	end
	return #runs
end

---------------------------------------------------------------------------
-- Shortcuts: crawl vents and climb-through gaps (players only)
---------------------------------------------------------------------------

-- Centre of a shortcut wall (floor level), the direction it runs along, and its normal
local function shortcutFrame(spec)
	local center = cellCenter({ spec[1], spec[2] })
	if spec[3] == "E" then
		return center + Vector3.xAxis * CELL / 2, Vector3.zAxis, Vector3.xAxis
	end
	return center + Vector3.zAxis * CELL / 2, Vector3.xAxis, Vector3.zAxis
end

local function wallChunk(parent, center: Vector3, along: Vector3, offsetAlong: number, length: number, yBottom: number, yTop: number)
	local size = along == Vector3.xAxis and Vector3.new(length, yTop - yBottom, WALL_T) or Vector3.new(WALL_T, yTop - yBottom, length)
	return block(parent, "Wall", size, CFrame.new(center + along * offsetAlong + UP * (yBottom + yTop) / 2), COLORS.Wall, Enum.Material.Fabric)
end

local function buildShortcut(parent, spec, kind: string, index: number)
	local center, along, normal = shortcutFrame(spec)
	local model = Instance.new("Model")
	model.Name = kind .. "Shortcut" .. index

	local holeW = kind == "Crawl" and CRAWL_W or CLIMB_W
	local holeBottom = kind == "Crawl" and 0 or CLIMB_BOTTOM
	local holeTop = kind == "Crawl" and CRAWL_H or CLIMB_TOP
	local sideLength = (CELL + WALL_T - holeW) / 2

	-- The wall, with a hole in it
	for _, s in { -1, 1 } do
		wallChunk(model, center, along, s * (holeW / 2 + sideLength / 2), sideLength, 0, WALL_H)
	end
	wallChunk(model, center, along, 0, holeW, holeTop, WALL_H)
	if holeBottom > 0 then
		wallChunk(model, center, along, 0, holeW, 0, holeBottom)
	end

	local holeCF = CFrame.fromMatrix(center + UP * (holeBottom + holeTop) / 2, along, UP) -- X along, Y up, Z through
	local holeSize = Vector3.new(holeW, holeTop - holeBottom, WALL_T)

	-- Only Patrick collides with this; pathfinding also treats it as solid
	block(model, "PatrickBlocker", holeSize + Vector3.new(0, 0, 0.4), holeCF, COLORS.Safe, nil, {
		Transparency = 1, CanQuery = false, CanTouch = false, CollisionGroup = "PatrickBlocker",
	})

	for _, s in { -1, 1 } do
		local face = holeCF * CFrame.new(0, 0, s * (WALL_T / 2 + 0.08))
		if kind == "Crawl" then
			-- metal vent frame
			local metal = Color3.fromRGB(90, 92, 96)
			local h = holeTop - holeBottom
			block(model, "VentFrame", Vector3.new(holeW + 0.6, 0.3, 0.15), face * CFrame.new(0, h / 2 + 0.15, 0), metal, Enum.Material.DiamondPlate, DECOR)
			for _, side in { -1, 1 } do
				block(model, "VentFrame", Vector3.new(0.3, h, 0.15), face * CFrame.new(side * (holeW / 2 + 0.15), 0, 0), metal, Enum.Material.DiamondPlate, DECOR)
			end
		else
			-- smashed, jagged drywall edges
			for _ = 1, 7 do
				local edge = rng:NextInteger(1, 4)
				local x = (edge <= 2) and rng:NextNumber(-holeW / 2, holeW / 2) or ((edge == 3 and -1 or 1) * holeW / 2)
				local y = (edge <= 2) and ((edge == 1 and -1 or 1) * (holeTop - holeBottom) / 2) or rng:NextNumber(-1.8, 1.8)
				block(model, "Jagged", Vector3.new(rng:NextNumber(0.4, 1.1), rng:NextNumber(0.3, 0.8), 0.2), face * CFrame.new(x, y, 0) * CFrame.Angles(0, 0, rng:NextNumber(0, math.pi)),
					COLORS.Wall:Lerp(Color3.fromRGB(150, 140, 120), 0.4), Enum.Material.Concrete, DECOR)
			end
		end
	end

	if kind == "Crawl" then
		-- ripped-off vent cover lying on one side
		block(model, "VentCover", Vector3.new(holeW, 0.1, CRAWL_H), CFrame.new(center + normal * 3 + UP * 0.1) * CFrame.fromMatrix(Vector3.zero, along, UP).Rotation * CFrame.Angles(0, 0.4, 0),
			Color3.fromRGB(110, 112, 116), Enum.Material.DiamondPlate, DECOR)
		-- volume the client uses for the "press C to crawl" hint
		local hint = block(model, "CrawlSpace", Vector3.new(holeW, holeTop, 6), holeCF, COLORS.Safe, nil, DECOR)
		hint.Transparency = 1
		CollectionService:AddTag(hint, "CrawlSpace")
	else
		-- the prompt that climbs you through
		local point = block(model, "ClimbPoint", holeSize + Vector3.new(0, 0, 0.4), holeCF, COLORS.Safe, nil, DECOR)
		point.Transparency = 1
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Climb through"
		prompt.ObjectText = "Gap"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0.3
		prompt.MaxActivationDistance = 7
		prompt.RequiresLineOfSight = false
		prompt.Parent = point
		CollectionService:AddTag(point, "ClimbGap")
		PropFactory.BrokenGlass(model, CFrame.new(center + normal * 2.5), rng)
	end

	model.Parent = parent
end

local function buildShortcuts(parent)
	local f = folder(parent, "Shortcuts")
	for index, spec in Layout.CrawlHoles or {} do
		buildShortcut(f, spec, "Crawl", index)
	end
	for index, spec in Layout.ClimbGaps or {} do
		buildShortcut(f, spec, "Climb", index)
	end
end

---------------------------------------------------------------------------
-- Furniture, paradox props, blood and glass
---------------------------------------------------------------------------

local function pickProp()
	local total = 0
	for _, entry in PROP_TABLE do
		total += entry[1]
	end
	local roll = rng:NextNumber(0, total)
	for _, entry in PROP_TABLE do
		roll -= entry[1]
		if roll <= 0 then
			return entry[2]
		end
	end
	return PROP_TABLE[1][2]
end

-- Wall faces inside a cell: { dir = outward direction from the cell centre, name = "N"/"S"/"W"/"E" }
local function wallFaces(i: number, j: number)
	local faces = {}
	if hasWall(Layout.H[j + 1], i) then table.insert(faces, { dir = -Vector3.zAxis, name = "N" }) end
	if hasWall(Layout.H[j + 2], i) then table.insert(faces, { dir = Vector3.zAxis, name = "S" }) end
	if hasWall(Layout.V[j + 1], i) then table.insert(faces, { dir = -Vector3.xAxis, name = "W" }) end
	if hasWall(Layout.V[j + 1], i + 1) then table.insert(faces, { dir = Vector3.xAxis, name = "E" }) end
	return faces
end

-- Floor-level CFrame on a wall face, looking into the cell, nudged randomly along the wall
local function faceBase(i: number, j: number, dir: Vector3, spread: number): CFrame
	local point = cellCenter({ i, j }) + dir * (CELL / 2 - WALL_T / 2)
	return CFrame.lookAt(point, point - dir) * CFrame.new(rng:NextNumber(-spread, spread), 0, 0)
end

local function buildDecor(parent)
	local decor = folder(parent, "Decor")
	local gore = folder(parent, "Gore")

	-- keep these cells clear
	local skip = {}
	for _, list in { Layout.Lettuce, Layout.SafeRooms, { Layout.Start }, { Layout.Exit } } do
		for _, c in list do
			skip[c[1] .. "," .. c[2]] = true
		end
	end
	-- and keep the wall faces with a shortcut in them clear
	local blockedFace = {}
	for _, list in { Layout.CrawlHoles or {}, Layout.ClimbGaps or {} } do
		for _, s in list do
			if s[3] == "E" then
				blockedFace[s[1] .. "," .. s[2] .. ",E"] = true
				blockedFace[(s[1] + 1) .. "," .. s[2] .. ",W"] = true
			else
				blockedFace[s[1] .. "," .. s[2] .. ",S"] = true
				blockedFace[s[1] .. "," .. (s[2] + 1) .. ",N"] = true
			end
		end
	end

	local counts = { props = 0, floating = 0, blood = 0, glass = 0, smears = 0 }
	for i = 0, COLS - 1 do
		for j = 0, ROWS - 1 do
			if skip[i .. "," .. j] then
				continue
			end
			local center = cellCenter({ i, j })
			local faces = {}
			for _, face in wallFaces(i, j) do
				if not blockedFace[i .. "," .. j .. "," .. face.name] then
					table.insert(faces, face)
				end
			end

			if #faces > 0 and rng:NextNumber() < PROP_CHANCE then
				local face = faces[rng:NextInteger(1, #faces)]
				local prop = pickProp()(faceBase(i, j, face.dir, 2.5), rng)
				PropFactory.MakePatrickProof(prop)
				prop.Parent = decor
				counts.props += 1
			end
			if rng:NextNumber() < FLOATING_CHANCE then
				local point = center + Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3))
				PropFactory.FloatingChair(CFrame.new(point), rng).Parent = decor
				counts.floating += 1
			end
			if rng:NextNumber() < BLOOD_CHANCE then
				local point = center + Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3))
				local heading = rng:NextNumber(0, math.pi * 2)
				local trail = rng:NextNumber() < 0.4 and rng:NextNumber(5, 12) or nil
				PropFactory.BloodPool(gore, CFrame.new(point) * CFrame.Angles(0, heading, 0), rng, trail)
				counts.blood += 1
			end
			if rng:NextNumber() < GLASS_CHANCE then
				PropFactory.BrokenGlass(gore, CFrame.new(center + Vector3.new(rng:NextNumber(-2.5, 2.5), 0, rng:NextNumber(-2.5, 2.5))), rng)
				counts.glass += 1
			end
			for _, face in faces do
				if rng:NextNumber() < SMEAR_CHANCE then
					PropFactory.WallSmear(gore, faceBase(i, j, face.dir, 3), rng)
					counts.smears += 1
				end
			end
		end
		task.wait()
	end
	return counts
end

---------------------------------------------------------------------------
-- Floor & backrooms ceiling
---------------------------------------------------------------------------

local function lightPanel(parent, position: Vector3, size: Vector3, forceOn: boolean?)
	local roll = rng:NextNumber()
	local dead = not forceOn and roll < LIGHT_DEAD_CHANCE
	local panel = block(parent, "LightPanel", size, CFrame.new(position), dead and COLORS.PanelDead or COLORS.Panel,
		dead and Enum.Material.SmoothPlastic or Enum.Material.Neon, DECOR)
	if dead then
		return panel
	end
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Bottom
	light.Range = 15
	light.Angle = 150
	light.Brightness = 0.7 -- dim pools of light, darkness in between
	light.Color = COLORS.PanelLight
	light.Shadows = false
	light.Parent = panel
	-- Roblox only renders a limited number of lights at once, so the client (MazeAmbience)
	-- only switches on the ceiling lights nearest the player
	CollectionService:AddTag(light, "CeilingLight")
	if not forceOn and roll < LIGHT_DEAD_CHANCE + LIGHT_FLICKER_CHANCE then
		CollectionService:AddTag(panel, "FlickerLight")
	end
	return panel
end

local function buildFloorAndCeiling(parent)
	local f = folder(parent, "FloorCeiling")
	local zMin, zMax = -ROOM_DEPTH - 1, MAZE_D + ROOM_DEPTH + 1
	block(f, "Floor", Vector3.new(MAZE_W + 2, 1, zMax - zMin), CFrame.new(0, -0.45, (zMin + zMax) / 2), COLORS.Floor, Enum.Material.Fabric)

	-- One big ceiling slab over everything (maze + both rooms)
	block(f, "Ceiling", Vector3.new(MAZE_W + 2, 1, zMax - zMin), CFrame.new(0, WALL_H + 0.5, (zMin + zMax) / 2), COLORS.Ceiling, Enum.Material.SmoothPlastic)

	-- Drop-ceiling tile grid over the maze (4-stud tiles)
	local grid = folder(f, "CeilingGrid")
	for k = 1, MAZE_W / 4 - 1 do
		block(grid, "GridX", Vector3.new(0.15, 0.08, MAZE_D), CFrame.new(ORIGIN.X + k * 4, WALL_H - 0.04, MAZE_D / 2), COLORS.CeilingGrid, nil, DECOR)
	end
	for k = 1, MAZE_D / 4 - 1 do
		block(grid, "GridZ", Vector3.new(MAZE_W, 0.08, 0.15), CFrame.new(0, WALL_H - 0.04, k * 4), COLORS.CeilingGrid, nil, DECOR)
	end
	task.wait()

	-- Fluorescent panels in a checkerboard of cells
	local lights = folder(f, "Lights")
	for i = 0, COLS - 1 do
		for j = 0, ROWS - 1 do
			if (i + j) % 2 == 0 then
				lightPanel(lights, cellCenter({ i, j }) + UP * (WALL_H - 0.1), Vector3.new(3.9, 0.15, 3.9))
			end
		end
	end
end

---------------------------------------------------------------------------
-- Safe zones
---------------------------------------------------------------------------

--[[
	A safe zone is:
	  Volume  - invisible box tagged "SafeZone": Patrick can't see or catch anyone inside it
	  Blocker - invisible wall across the doorway that only Patrick collides with
	  plus a green door frame and a SAFE sign so players can spot it.
]]
local function safeZone(parent, name, volumeCFrame, volumeSize, doorMid: Vector3, outward: Vector3, doorWidth: number, signText: (string | boolean)?)
	local zone = Instance.new("Model")
	zone.Name = name

	local volume = block(zone, "Volume", volumeSize, volumeCFrame, COLORS.Safe, nil, DECOR)
	volume.Transparency = 1
	-- No pathfinding modifier here: on pathfinding's coarse grid it spilled out of the doorway
	-- and sealed off whole corridors. The doorway blocker below already keeps Patrick out.
	CollectionService:AddTag(volume, "SafeZone")

	if doorMid then
		local doorCF = CFrame.lookAt(doorMid + UP * WALL_H / 2, doorMid + UP * WALL_H / 2 + outward)
		block(zone, "PatrickBlocker", Vector3.new(doorWidth, WALL_H, 0.6), doorCF, COLORS.Safe, nil, {
			Transparency = 1, CanQuery = false, CanTouch = false, CollisionGroup = "PatrickBlocker",
		})

		-- green glowing frame + threshold
		local across = doorCF.RightVector
		for _, s in { -1, 1 } do
			block(zone, "Frame", Vector3.new(0.35, WALL_H, 0.35), CFrame.new(doorMid + across * s * (doorWidth / 2 - 0.2) + UP * WALL_H / 2), COLORS.Safe, Enum.Material.Neon, DECOR)
		end
		block(zone, "Threshold", Vector3.new(doorWidth, 0.06, 0.5), doorCF.Rotation + doorMid + UP * 0.08, COLORS.Safe, Enum.Material.Neon, DECOR)
		if signText ~= false then
			sign(zone, "SafeSign", Vector3.new(4.5, 1.4, 0.15), doorMid + outward * 0.5 + UP * (WALL_H - 1.6), outward,
				signText or "SAFE", COLORS.Safe, Color3.fromRGB(10, 20, 12))
		end
	end

	local glow = block(zone, "Glow", Vector3.new(0.2, 0.2, 0.2), CFrame.new(volumeCFrame.Position + UP * (WALL_H / 2 - 2)), COLORS.Safe, nil, DECOR)
	glow.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = COLORS.Safe
	light.Range = 14
	light.Brightness = 0.7
	light.Parent = glow

	zone.Parent = parent
	return zone
end

local function neighbourDirection(cell): Vector3
	-- the single open side of a dead-end cell
	local i, j = cell[1], cell[2]
	if j > 0 and not hasWall(Layout.H[j + 1], i) then return -Vector3.zAxis end
	if j < ROWS - 1 and not hasWall(Layout.H[j + 2], i) then return Vector3.zAxis end
	if i > 0 and not hasWall(Layout.V[j + 1], i) then return -Vector3.xAxis end
	return Vector3.xAxis
end

local function buildSafeRooms(parent)
	local zones = folder(parent, "SafeZones")
	for index, cell in Layout.SafeRooms do
		local center = cellCenter(cell)
		local out = neighbourDirection(cell)
		local inner = CELL - WALL_T
		local zone = safeZone(zones, "SafeRoom" .. index, CFrame.new(center + UP * WALL_H / 2),
			Vector3.new(inner, WALL_H, inner), center + out * CELL / 2, out, inner)

		-- a beanbag to hide on
		local bag = block(zone, "Beanbag", Vector3.new(4, 2.6, 4), CFrame.new(center - out * 2.5 + UP * 1.3), COLORS.Beanbag, Enum.Material.Fabric)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = bag
	end
	return zones
end

---------------------------------------------------------------------------
-- Start & exit rooms
---------------------------------------------------------------------------

local function room(parent, name, zNear: number, zFar: number)
	-- zNear is the maze side (open), zFar the back wall
	local f = folder(parent, name)
	local back = math.sign(zFar - zNear)
	local midZ = (zNear + zFar) / 2
	local depth = math.abs(zFar - zNear)
	local backCenter = Vector3.new(0, 0, zFar)
	wallPart(f, backCenter, Vector3.xAxis, ROOM_HALF_WIDTH * 2)
	ledStrip(f, backCenter, Vector3.xAxis, Vector3.zAxis * -back, ROOM_HALF_WIDTH * 2 - 0.2)
	for _, s in { -1, 1 } do
		local sideCenter = Vector3.new(s * ROOM_HALF_WIDTH, 0, midZ)
		wallPart(f, sideCenter, Vector3.zAxis, depth)
		ledStrip(f, sideCenter, Vector3.zAxis, Vector3.xAxis * -s, depth - 0.2)
	end
	for _, x in { -9, 9 } do
		lightPanel(f, Vector3.new(x, WALL_H - 0.1, midZ), Vector3.new(3.9, 0.15, 7.9), true)
	end
	return f, midZ
end

local function buildStartRoom(parent)
	local f, midZ = room(parent, "StartRoom", 0, -ROOM_DEPTH)
	-- whole start room is safe; blocker across the entrance
	safeZone(f, "StartSafeZone", CFrame.new(0, WALL_H / 2, midZ), Vector3.new(ROOM_HALF_WIDTH * 2 - WALL_T, WALL_H, ROOM_DEPTH - WALL_T),
		Vector3.new(0, 0, 0), Vector3.zAxis, CELL - WALL_T, "SAFE")
	-- instructions on the back wall
	sign(f, "Instructions", Vector3.new(20, 5, 0.1), Vector3.new(0, 6.5, -ROOM_DEPTH + WALL_T / 2 + 0.08), Vector3.zAxis,
		"Find all 4 \u{1F96C} lettuce to open the EXIT.\nDon't let PATRICK catch you. Green rooms are SAFE.\nSHIFT sprint \u{2022} C crawl through vents \u{2022} E climb through gaps",
		Color3.fromRGB(255, 255, 255), nil, Enum.Font.GothamBold)

	local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
	if spawn then
		spawn.Size = Vector3.new(8, 0.2, 8)
		spawn.CFrame = CFrame.new(0, 0.1, -ROOM_DEPTH / 2 - 2)
		spawn.Color = Color3.fromRGB(60, 40, 90)
		spawn.Material = Enum.Material.Fabric
		spawn.Neutral = true
	end
end

local function buildExit(parent)
	local f, midZ = room(parent, "Exit", MAZE_D, MAZE_D + ROOM_DEPTH)
	local doorX = ORIGIN.X + (Layout.Exit[1] + 0.5) * CELL

	local door = block(f, "ExitDoor", Vector3.new(CELL - WALL_T, WALL_H, 0.8), CFrame.new(doorX, WALL_H / 2, MAZE_D), COLORS.Door, Enum.Material.DiamondPlate)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LockGui"
	gui.Face = Enum.NormalId.Front -- faces -Z, into the maze
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = door
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.45)
	label.Size = UDim2.fromScale(0.8, 0.18)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = Color3.fromRGB(255, 90, 90)
	label.Text = "LOCKED  0 / " .. #Layout.Lettuce
	label.Parent = gui

	sign(f, "ExitSign", Vector3.new(4, 1.2, 0.2), Vector3.new(doorX, WALL_H - 1.2, MAZE_D - 2), -Vector3.zAxis,
		"EXIT", Color3.fromRGB(255, 60, 60), Color3.fromRGB(15, 5, 5))

	-- the exit room counts as safe once you're through; Patrick can't follow
	safeZone(f, "ExitSafeZone", CFrame.new(0, WALL_H / 2, midZ + 0.5), Vector3.new(ROOM_HALF_WIDTH * 2 - WALL_T, WALL_H, ROOM_DEPTH - 1),
		Vector3.new(doorX, 0, MAZE_D + 0.6), -Vector3.zAxis, CELL - WALL_T, false)

	block(f, "EscapeZone", Vector3.new(ROOM_HALF_WIDTH * 2 - 4, 10, 8), CFrame.new(0, 5, MAZE_D + ROOM_DEPTH - 7), COLORS.Safe, nil, {
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = true,
	})
end

---------------------------------------------------------------------------
-- Lettuce
---------------------------------------------------------------------------

local function makeLettuce(parent, index, ground: Vector3)
	local model = Instance.new("Model")
	model.Name = "Lettuce" .. index
	local center = ground + UP * 2.8

	local hitbox = block(model, "Hitbox", Vector3.new(4.5, 5, 4.5), CFrame.new(center), Color3.new(), nil, {
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = true,
	})
	model.PrimaryPart = hitbox

	local function leaf(name, size, cf, color)
		local p = block(model, name, size, cf, color, Enum.Material.SmoothPlastic, DECOR)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	leaf("Heart", Vector3.new(1.7, 1.6, 1.7), CFrame.new(center), Color3.fromRGB(205, 240, 140))
	for k = 0, 6 do
		local a = k * math.pi * 2 / 7
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local pos = center + out * 0.8 + UP * ((k % 2) * 0.25 - 0.15)
		local cf = CFrame.lookAt(pos, pos + out) * CFrame.Angles(math.rad(25), 0, 0)
		leaf("Leaf", Vector3.new(1.6, 1.8, 0.6), cf, (k % 2 == 0) and Color3.fromRGB(110, 205, 70) or Color3.fromRGB(80, 170, 55))
	end

	local glow = block(model, "FloorGlow", Vector3.new(0.1, 4, 4), CFrame.new(ground + UP * 0.08) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(120, 255, 100), Enum.Material.Neon, DECOR)
	glow.Shape = Enum.PartType.Cylinder
	glow.Transparency = 0.8

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(140, 255, 120)
	light.Range = 12
	light.Brightness = 1.2
	light.Parent = hitbox

	CollectionService:AddTag(model, "Lettuce")
	-- Always stream the whole lettuce to every player (the Lettuce Radar shows them from anywhere),
	-- and remember where it belongs. (The client spins it; reading its position mid-stream once
	-- gave (0,0,0) and the lettuce vanished under the floor.)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model:SetAttribute("Origin", model:GetPivot())
	model.Parent = parent
end

---------------------------------------------------------------------------
-- Patrick, waypoints, lighting
---------------------------------------------------------------------------

local function setupCollisionGroups()
	for _, name in { "Patrick", "PatrickBlocker", "Props" } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	-- Blockers only stop Patrick; players and everything else walk straight through
	PhysicsService:CollisionGroupSetCollidable("PatrickBlocker", "Default", false)
	PhysicsService:CollisionGroupSetCollidable("PatrickBlocker", "PatrickBlocker", false)
	PhysicsService:CollisionGroupSetCollidable("PatrickBlocker", "Patrick", true)
	-- Furniture: solid for players, Patrick passes through it
	PhysicsService:CollisionGroupSetCollidable("Props", "Patrick", false)
end

local function setPatrickGroup(model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = "Patrick"
		end
	end
end

local function buildWaypoints()
	local f = workspace:FindFirstChild("Waypoints") or folder(workspace, "Waypoints")
	f:ClearAllChildren()
	for index, cell in Layout.Waypoints do
		block(f, "Waypoint" .. index, Vector3.new(0.4, 4, 4), CFrame.new(cellCenter(cell) + UP * 0.2) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(255, 170, 0), Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, Transparency = 0.4, CanCollide = false, CanQuery = false, CanTouch = false })
	end
end

local function setupLighting()
	pcall(function()
		Lighting.Technology = Enum.Technology.Future
	end)
	Lighting.ClockTime = 0
	Lighting.Brightness = 0
	Lighting.Ambient = Color3.fromRGB(16, 15, 19) -- very dark: shapes only, details need light
	Lighting.OutdoorAmbient = Color3.fromRGB(18, 17, 21)
	Lighting.EnvironmentDiffuseScale = 0
	Lighting.EnvironmentSpecularScale = 0.2
	local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	grade.Name = "HorrorGrade"
	grade.Brightness = -0.03
	grade.Contrast = 0.2
	grade.Saturation = -0.35
	grade.TintColor = Color3.fromRGB(235, 240, 220) -- sickly backrooms tint
	grade.Parent = Lighting
	local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if sunRays then
		sunRays.Enabled = false
	end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		-- dark haze: things fade into the gloom after a couple of cells.
		-- (0.5+ is too thick - the default camera is ~13 studs back and you lose your own character)
		atmosphere.Density = 0.3
		atmosphere.Offset = 0
		atmosphere.Haze = 1.5
		atmosphere.Glare = 0
		atmosphere.Color = Color3.fromRGB(24, 22, 16)
		atmosphere.Decay = Color3.fromRGB(12, 11, 8)
	end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Intensity = 0.7
		bloom.Size = 24
		bloom.Threshold = 1.2
	end
end

---------------------------------------------------------------------------
-- Entry point
---------------------------------------------------------------------------

local MazeBuilder = {}

function MazeBuilder.Build()
	rng = Random.new(20261126) -- fixed seed: same decoration every rebuild

	-- Clean up previous builds and the old test area
	local map = workspace:FindFirstChild("Map") or folder(workspace, "Map")
	for _, name in { "Maze", "TestArea" } do
		local old = map:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local oldLettuce = workspace:FindFirstChild("Lettuce")
	if oldLettuce then
		oldLettuce:Destroy()
	end
	for _, child in workspace:GetChildren() do
		if child:IsA("BasePart") and child.Name:match("^Waypoint%d+$") then
			child:Destroy() -- stray patrol points dragged out of the folder
		end
	end

	setupCollisionGroups()

	local maze = Instance.new("Folder")
	maze.Name = "Maze"
	maze.Parent = map

	buildFloorAndCeiling(maze)
	task.wait()
	local runCount = buildWalls(maze)
	buildShortcuts(maze)
	task.wait()
	buildSafeRooms(maze)
	buildStartRoom(maze)
	buildExit(maze)
	task.wait()
	local decor = buildDecor(maze)

	local lettuceFolder = folder(workspace, "Lettuce")
	for index, cell in Layout.Lettuce do
		makeLettuce(lettuceFolder, index, cellCenter(cell))
	end

	buildWaypoints()

	-- Patrick: collision group on the template and the live copy, and move the copy to his spawn
	local template = ServerStorage:FindFirstChild("NPCs") and ServerStorage.NPCs:FindFirstChild("Patrick")
	if template then
		setPatrickGroup(template)
	end
	local live = workspace:FindFirstChild("NPCs") and workspace.NPCs:FindFirstChild("Patrick")
	if live then
		setPatrickGroup(live)
		local height = live:GetPivot().Position.Y
		live:PivotTo(CFrame.new(cellCenter(Layout.PatrickSpawn) + UP * height))
	end

	setupLighting()

	local parts = 0
	for _, d in maze:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	return string.format("Maze built: %d wall runs, %d parts, %d lettuce, %d safe rooms, %d shortcuts | decor: %d props, %d floating, %d blood, %d glass, %d smears",
		runCount, parts, #Layout.Lettuce, #Layout.SafeRooms, #(Layout.CrawlHoles or {}) + #(Layout.ClimbGaps or {}),
		decor.props, decor.floating, decor.blood, decor.glass, decor.smears)
end

return MazeBuilder
