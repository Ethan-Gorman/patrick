--[[
	PropFactory
	Builds furniture, "paradox" props and gore out of plain parts (no assets needed).
	Used by MazeBuilder.

	Furniture builders take `base`: a CFrame on the floor, with LookVector pointing away from the
	wall the prop stands against (into the corridor). They return a Model.
	Furniture is solid for players, but Patrick physically passes through it (MakePatrickProof) so
	he never snags on a chair leg. Pathfinding still routes him around it, so keep solid props
	within ~4 studs of the wall: corridors are 11 wide and he needs about 5.
	Tags used by the client (MazeAmbience):
	  "Floating" - models that slowly drift/spin in mid-air (pivot stored in the Origin attribute)
	  "TVStatic" - TV screens that flicker with static
]]

local CollectionService = game:GetService("CollectionService")

local PropFactory = {}

local WALL_H = 12

local WOOD = Color3.fromRGB(86, 60, 42)
local DARK_WOOD = Color3.fromRGB(56, 40, 30)
local METAL = Color3.fromRGB(100, 104, 108)
local RUST = Color3.fromRGB(105, 68, 46)
local BLACK = Color3.fromRGB(26, 26, 28)
local PAPER = Color3.fromRGB(205, 200, 180)
local BLOOD = Color3.fromRGB(88, 4, 6)
local DRY_BLOOD = Color3.fromRGB(50, 8, 8)
local GLASS = Color3.fromRGB(170, 190, 200)

local COUCH_COLORS = { Color3.fromRGB(95, 40, 38), Color3.fromRGB(52, 70, 50), Color3.fromRGB(80, 70, 55) }

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function part(model, name, size, cf, color, material, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanTouch = false
	if props then
		for k, v in props do
			p[k] = v
		end
	end
	p.Parent = model
	return p
end

local DECAL_PROPS = { CanCollide = false, CanQuery = false, CastShadow = false }

local function newModel(name: string, base: CFrame): Model
	local m = Instance.new("Model")
	m.Name = name
	m.WorldPivot = base
	return m
end

-- Lowest point of any part in the model (world Y)
local function lowestY(model: Model): number
	local lowest = math.huge
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local h = p.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						lowest = math.min(lowest, (p.CFrame * Vector3.new(h.X * sx, h.Y * sy, h.Z * sz)).Y)
					end
				end
			end
		end
	end
	return lowest
end

-- Rotate a model (built upright at `base`) and drop it so it rests on the floor
local function pose(model: Model, base: CFrame, rotation: CFrame)
	model:PivotTo(base * rotation)
	model:PivotTo(model:GetPivot() + Vector3.new(0, base.Y - lowestY(model), 0))
end

local function setCollide(model: Model, collide: boolean)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = collide
			p.CanQuery = collide -- ghost props shouldn't block raycasts (e.g. the stand-up headroom check)
		end
	end
end

local function scatterPapers(model, base: CFrame, rng: Random, count: number, spread: number)
	for _ = 1, count do
		local offset = CFrame.new(rng:NextNumber(-spread, spread), 0.03, rng:NextNumber(-spread, spread))
		part(model, "Paper", Vector3.new(0.85, 0.02, 1.1), base * offset * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0), PAPER, nil, DECAL_PROPS)
	end
end

-- Furniture stays solid for players and still blocks Patrick's line of sight, but he physically
-- passes through it (collision group "Props"). (A PassThrough PathfindingModifier was tried to
-- make his pathfinding ignore furniture too, but pathfinding didn't honour it.)
function PropFactory.MakePatrickProof(model: Instance)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.CanCollide then
			p.CollisionGroup = "Props"
		end
	end
end

---------------------------------------------------------------------------
-- Furniture
---------------------------------------------------------------------------

local function buildChair(model, cf: CFrame, color: Color3)
	part(model, "Seat", Vector3.new(2, 0.3, 2), cf * CFrame.new(0, 1.6, 0), color, Enum.Material.Wood)
	part(model, "Back", Vector3.new(2, 2.2, 0.3), cf * CFrame.new(0, 2.85, 0.85), color, Enum.Material.Wood)
	local legs = {}
	for _, x in { -0.8, 0.8 } do
		for _, z in { -0.8, 0.8 } do
			table.insert(legs, part(model, "Leg", Vector3.new(0.22, 1.5, 0.22), cf * CFrame.new(x, 0.75, z), color, Enum.Material.Wood))
		end
	end
	return legs
end

-- style: "upright" | "tipped" | "broken"
function PropFactory.Chair(base: CFrame, rng: Random, style: string?)
	style = style or "upright"
	base = base * CFrame.new(0, 0, -1.4) -- stand clear of the wall
	local model = newModel("Chair", base)
	local legs = buildChair(model, base, rng:NextNumber() < 0.5 and WOOD or DARK_WOOD)
	local yaw = CFrame.Angles(0, rng:NextNumber(-0.6, 0.6), 0)
	if style == "tipped" then
		pose(model, base, yaw * CFrame.Angles(math.rad(90), 0, 0))
	elseif style == "broken" then
		legs[rng:NextInteger(1, 4)]:Destroy()
		pose(model, base, yaw * CFrame.Angles(math.rad(12), 0, math.rad(rng:NextNumber(-14, 14))))
	else
		pose(model, base, yaw)
	end
	return model
end

function PropFactory.Desk(base: CFrame, rng: Random, broken: boolean?)
	local model = newModel("Desk", base)
	local cf = base * CFrame.new(0, 0, -1.3) -- desk is 2.6 deep, back edge against the wall
	part(model, "Top", Vector3.new(5, 0.3, 2.6), cf * CFrame.new(0, 2.65, 0), WOOD, Enum.Material.Wood)
	local legs = {}
	for _, x in { -2.25, 2.25 } do
		for _, z in { -1.05, 1.05 } do
			table.insert(legs, part(model, "Leg", Vector3.new(0.3, 2.5, 0.3), cf * CFrame.new(x, 1.25, z), DARK_WOOD, Enum.Material.Wood))
		end
	end
	part(model, "Drawers", Vector3.new(1.6, 1.6, 2.3), cf * CFrame.new(1.35, 1.65, 0), DARK_WOOD, Enum.Material.Wood)
	if rng:NextNumber() < 0.5 then
		-- old CRT monitor on top
		part(model, "Monitor", Vector3.new(1.6, 1.4, 1.5), cf * CFrame.new(-1, 3.5, 0.2), Color3.fromRGB(190, 185, 170))
	end
	scatterPapers(model, cf * CFrame.new(0, 2.8, 0), rng, 2, 1.5)
	if broken then
		legs[1]:Destroy() -- front-left leg gone, the desk slumps onto that corner
		pose(model, base, CFrame.Angles(math.rad(-6), 0, math.rad(-10)))
	else
		pose(model, base, CFrame.identity)
	end
	scatterPapers(model, base * CFrame.new(0, 0, -3), rng, rng:NextInteger(2, 5), 2.5)
	return model
end

function PropFactory.Couch(base: CFrame, rng: Random)
	local model = newModel("Couch", base)
	local color = COUCH_COLORS[rng:NextInteger(1, #COUCH_COLORS)]
	local cf = base * CFrame.new(0, 0, -1.4)
	part(model, "Base", Vector3.new(6, 1.1, 2.6), cf * CFrame.new(0, 0.85, 0), color, Enum.Material.Fabric)
	part(model, "Back", Vector3.new(6, 2.3, 0.7), cf * CFrame.new(0, 2.1, 1.0), color, Enum.Material.Fabric)
	for _, s in { -1, 1 } do
		part(model, "Arm", Vector3.new(0.7, 1.9, 2.6), cf * CFrame.new(s * 2.65, 1.3, 0), color, Enum.Material.Fabric)
	end
	-- one cushion in place, one torn off and lying on the floor
	part(model, "Cushion", Vector3.new(2.5, 0.5, 2), cf * CFrame.new(-1.3, 1.65, -0.2), color:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.Fabric)
	part(model, "Cushion", Vector3.new(2.5, 0.5, 2), cf * CFrame.new(1.8, 0.25, -2.4) * CFrame.Angles(0, 0.5, 0.15), color:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.Fabric, { CanCollide = false })
	-- stuffing spilling out
	for _ = 1, rng:NextInteger(4, 8) do
		part(model, "Stuffing", Vector3.new(0.6, 0.45, 0.6), cf * CFrame.new(rng:NextNumber(0, 2.4), rng:NextNumber(0.2, 1.5), rng:NextNumber(-1.8, -0.3)),
			Color3.fromRGB(225, 215, 190), Enum.Material.Fabric, { Shape = Enum.PartType.Ball, CanCollide = false })
	end
	-- slash marks
	for _ = 1, 3 do
		part(model, "Slash", Vector3.new(rng:NextNumber(1, 2.5), 0.12, 0.05), cf * CFrame.new(rng:NextNumber(-2, 2), rng:NextNumber(1.6, 2.8), 0.63) * CFrame.Angles(0, 0, rng:NextNumber(-0.5, 0.5)),
			Color3.fromRGB(20, 10, 10), nil, DECAL_PROPS)
	end
	pose(model, base, CFrame.Angles(0, rng:NextNumber(-0.15, 0.15), 0))
	return model
end

function PropFactory.FilingCabinet(base: CFrame, rng: Random, fallen: boolean?)
	local model = newModel("FilingCabinet", base)
	local color = rng:NextNumber() < 0.5 and METAL or RUST
	local cf = base * CFrame.new(0, 0, -1.1)
	part(model, "Body", Vector3.new(1.8, 4.2, 2.2), cf * CFrame.new(0, 2.1, 0), color, Enum.Material.Metal)
	for k = 0, 2 do
		part(model, "Drawer", Vector3.new(1.55, 1.1, 0.12), cf * CFrame.new(0, 0.75 + k * 1.3, -1.12), color:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Metal)
	end
	-- one drawer yanked open
	part(model, "OpenDrawer", Vector3.new(1.5, 1, 1.6), cf * CFrame.new(0, 2.05, -1.9), color:Lerp(Color3.new(0, 0, 0), 0.3), Enum.Material.Metal)
	if fallen then
		-- toppled sideways along the wall (not across the corridor)
		pose(model, base, CFrame.Angles(0, 0, math.rad(rng:NextNumber() < 0.5 and 90 or -90)))
	else
		pose(model, base, CFrame.Angles(0, 0, math.rad(rng:NextNumber(-4, 4))))
	end
	scatterPapers(model, base * CFrame.new(0, 0, -3), rng, rng:NextInteger(4, 8), 3)
	return model
end

function PropFactory.TV(base: CFrame, rng: Random)
	local model = newModel("TV", base)
	local cf = base * CFrame.new(0, 0, -1.1)
	part(model, "Stand", Vector3.new(2.8, 1.6, 2), cf * CFrame.new(0, 0.8, 0), DARK_WOOD, Enum.Material.Wood)
	part(model, "Box", Vector3.new(2.5, 2.1, 2.1), cf * CFrame.new(0, 2.65, 0.05), BLACK)
	local screen = part(model, "Screen", Vector3.new(2, 1.6, 0.05), cf * CFrame.new(0, 2.7, -1.02), Color3.fromRGB(120, 120, 120), Enum.Material.Neon, DECAL_PROPS)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Gui"
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.Parent = screen
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.Arcade
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = ""
	label.Parent = gui
	local glow = Instance.new("SurfaceLight")
	glow.Face = Enum.NormalId.Front
	glow.Range = 8
	glow.Brightness = 0.6
	glow.Color = Color3.fromRGB(190, 200, 255)
	glow.Parent = screen
	CollectionService:AddTag(screen, "TVStatic")
	pose(model, base, CFrame.Angles(0, rng:NextNumber(-0.25, 0.25), 0))
	return model
end

function PropFactory.Lamp(base: CFrame, rng: Random)
	local model = newModel("Lamp", base)
	local cf = base * CFrame.new(0, 0, -1)
	part(model, "Foot", Vector3.new(1.4, 0.2, 1.4), cf * CFrame.new(0, 0.1, 0), METAL, Enum.Material.Metal)
	part(model, "Pole", Vector3.new(0.2, 5, 0.2), cf * CFrame.new(0, 2.6, 0), METAL, Enum.Material.Metal)
	part(model, "Shade", Vector3.new(1.6, 1.2, 1.6), cf * CFrame.new(0, 5.4, 0), Color3.fromRGB(170, 150, 110), Enum.Material.Fabric)
	-- knocked over along the wall
	pose(model, base, CFrame.Angles(math.rad(-8), 0, math.rad(rng:NextNumber() < 0.5 and 80 or -80)))
	return model
end

---------------------------------------------------------------------------
-- Paradox props
---------------------------------------------------------------------------

-- A chair hanging in the air at a random angle. The client makes it drift and turn slowly.
function PropFactory.FloatingChair(base: CFrame, rng: Random)
	local model = newModel("FloatingChair", base)
	buildChair(model, base, DARK_WOOD)
	model:PivotTo(base * CFrame.new(0, rng:NextNumber(4.5, 7.5), 0)
		* CFrame.Angles(rng:NextNumber(-1, 1), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-1, 1)))
	setCollide(model, false)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("Origin", model:GetPivot())
	CollectionService:AddTag(model, "Floating")
	return model
end

-- A chair standing upside-down on the ceiling, as if gravity flipped
function PropFactory.CeilingChair(base: CFrame, rng: Random)
	local model = newModel("CeilingChair", base)
	buildChair(model, base, WOOD)
	model:PivotTo(base * CFrame.new(0, WALL_H, -1.5) * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), math.pi))
	setCollide(model, false)
	return model
end

-- Chairs stacked into an impossible leaning tower up to the ceiling
function PropFactory.ChairTower(base: CFrame, rng: Random)
	local model = newModel("ChairTower", base)
	local cf = base * CFrame.new(0, 0, -1.5)
	local lean = rng:NextNumber(-0.35, 0.35)
	for level = 0, 4 do
		local levelCF = cf * CFrame.new(lean * level * 1.2, level * 2.05, 0) * CFrame.Angles(0, rng:NextNumber(-0.6, 0.6), rng:NextNumber(-0.12, 0.12))
		buildChair(model, levelCF, level % 2 == 0 and WOOD or DARK_WOOD)
	end
	return model
end

-- A desk half-swallowed by the wall
function PropFactory.DeskInWall(base: CFrame, rng: Random)
	local model = PropFactory.Desk(base * CFrame.new(0, 0, 1.4), rng, false)
	model.Name = "DeskInWall"
	return model
end

-- A closed door on a wall that leads nowhere
function PropFactory.DoorToNowhere(base: CFrame, rng: Random)
	local model = newModel("DoorToNowhere", base)
	local cf = base * CFrame.new(0, 0, -0.12)
	part(model, "FrameL", Vector3.new(0.4, 8.4, 0.3), cf * CFrame.new(-2.1, 4.2, 0), DARK_WOOD, Enum.Material.Wood)
	part(model, "FrameR", Vector3.new(0.4, 8.4, 0.3), cf * CFrame.new(2.1, 4.2, 0), DARK_WOOD, Enum.Material.Wood)
	part(model, "FrameTop", Vector3.new(4.6, 0.4, 0.3), cf * CFrame.new(0, 8.4, 0), DARK_WOOD, Enum.Material.Wood)
	part(model, "Door", Vector3.new(3.8, 8.1, 0.2), cf * CFrame.new(0, 4.05, 0.02), Color3.fromRGB(70, 52, 40), Enum.Material.Wood)
	part(model, "Knob", Vector3.new(0.35, 0.35, 0.35), cf * CFrame.new(1.4, 3.8, -0.2), Color3.fromRGB(160, 140, 80), Enum.Material.Metal, { Shape = Enum.PartType.Ball })
	-- light leaking from under the door... from a room that can't exist
	part(model, "Gap", Vector3.new(3.6, 0.06, 0.1), cf * CFrame.new(0, 0.04, -0.12), Color3.fromRGB(255, 220, 160), Enum.Material.Neon, DECAL_PROPS)
	if rng:NextNumber() < 0.4 then
		PropFactory.WallSmear(model, cf * CFrame.new(rng:NextNumber(-1, 1), 0, -0.13), rng) -- bloody handprints on it
	end
	return model
end

---------------------------------------------------------------------------
-- Gore & debris (flat, no collision)
---------------------------------------------------------------------------

local function disc(model, name, radius: number, cf: CFrame, color: Color3)
	-- Cylinder lying flat: the cylinder axis is X, so roll it 90 degrees
	return part(model, name, Vector3.new(0.04, radius * 2, radius * 2), cf * CFrame.Angles(0, 0, math.rad(90)), color, Enum.Material.SmoothPlastic, {
		Shape = Enum.PartType.Cylinder, Reflectance = 0.12, CanCollide = false, CanQuery = false, CastShadow = false,
	})
end

-- Blood pool on the floor at `cf` (floor level). Optional trail heading along cf.LookVector.
function PropFactory.BloodPool(parent, cf: CFrame, rng: Random, trailLength: number?)
	local model = Instance.new("Model")
	model.Name = "Blood"
	for k = 1, rng:NextInteger(3, 6) do
		local offset = CFrame.new(rng:NextNumber(-1.4, 1.4), 0.03 + k * 0.004, rng:NextNumber(-1.4, 1.4))
		disc(model, "Pool", rng:NextNumber(0.5, 1.8), cf * offset, BLOOD:Lerp(DRY_BLOOD, rng:NextNumber()))
	end
	if trailLength and trailLength > 0 then
		local steps = math.floor(trailLength / 0.9)
		for s = 1, steps do
			local offset = CFrame.new(rng:NextNumber(-0.35, 0.35), 0.035, -s * 0.9)
			disc(model, "Drip", rng:NextNumber(0.12, 0.38) * (1 - s / (steps + 2)), cf * offset, BLOOD:Lerp(DRY_BLOOD, rng:NextNumber(0.3, 1)))
		end
	end
	model.Parent = parent
	return model
end

-- Bloody drips running down a wall. `cf` is on the wall face at floor level, LookVector out of the wall.
function PropFactory.WallSmear(parent, cf: CFrame, rng: Random)
	local model = Instance.new("Model")
	model.Name = "WallSmear"
	local top = rng:NextNumber(4.5, 7)
	-- the smear itself
	part(model, "Smear", Vector3.new(rng:NextNumber(1, 2.2), rng:NextNumber(0.8, 1.6), 0.04), cf * CFrame.new(0, top, -0.03) * CFrame.Angles(0, 0, rng:NextNumber(-0.6, 0.6)),
		BLOOD, Enum.Material.SmoothPlastic, { Reflectance = 0.1, CanCollide = false, CanQuery = false, CastShadow = false })
	-- drips running down from it
	for _ = 1, rng:NextInteger(3, 6) do
		local length = rng:NextNumber(0.8, top - 0.5)
		part(model, "Drip", Vector3.new(rng:NextNumber(0.08, 0.22), length, 0.04), cf * CFrame.new(rng:NextNumber(-0.9, 0.9), top - length / 2, -0.035),
			BLOOD:Lerp(DRY_BLOOD, rng:NextNumber()), Enum.Material.SmoothPlastic, { Reflectance = 0.1, CanCollide = false, CanQuery = false, CastShadow = false })
	end
	model.Parent = parent
	return model
end

-- Shards of broken glass scattered on the floor around `cf`
function PropFactory.BrokenGlass(parent, cf: CFrame, rng: Random)
	local model = Instance.new("Model")
	model.Name = "BrokenGlass"
	for _ = 1, rng:NextInteger(8, 15) do
		local shard = Instance.new("WedgePart")
		shard.Name = "Shard"
		shard.Anchored = true
		shard.CanCollide = false
		shard.CanQuery = false
		shard.CanTouch = false
		shard.CastShadow = false
		shard.Size = Vector3.new(0.05, rng:NextNumber(0.25, 1.1), rng:NextNumber(0.25, 1.1))
		shard.Material = Enum.Material.Glass
		shard.Color = GLASS
		shard.Transparency = 0.35
		shard.Reflectance = 0.35
		-- thin side down: lie flat on the floor
		shard.CFrame = cf * CFrame.new(rng:NextNumber(-2.2, 2.2), 0.05, rng:NextNumber(-2.2, 2.2)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), math.rad(90))
		shard.Parent = model
	end
	model.Parent = parent
	return model
end

return PropFactory
