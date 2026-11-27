--[[
	TunnelVision (client-side)
	- Dark vignette around the screen edges so you only see clearly straight ahead.
	- It closes in, darkens and pulses like a heartbeat as Patrick gets closer
	  ("danger" goes from 0 at DANGER_FAR studs to 1 at DANGER_NEAR studs).
	- A dim personal light so you can just make out a few studs around you.
	- While Patrick can see you (he's chasing you), the vignette turns pulsing red and a
	  "PATRICK CAN SEE YOU" banner appears.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer

-- Tuning
local BASE_EDGE = 0.3 -- how far the vignette reaches in from each edge (fraction of screen) when calm
local DANGER_EDGE = 0.17 -- extra reach at full danger
local DANGER_FAR = 70 -- studs: Patrick further than this = no danger
local DANGER_NEAR = 12 -- studs: closer than this = full danger
local DANGER_DIM = 0.35 -- how much the whole screen darkens at full danger
local HEARTBEAT_RATE = { 1.1, 2.6 } -- beats per second, calm -> full danger
local SEEN_COLOR = Color3.fromRGB(150, 0, 0) -- vignette colour while Patrick can see you
local SEEN_EDGE = 0.08 -- vignette closes in a little more while seen
local LIGHT_RANGE = 18
local LIGHT_BRIGHTNESS = 2

-- Vignette GUI ---------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "TunnelVision"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = -1 -- under the HUD
gui.Parent = player:WaitForChild("PlayerGui")

local dim = Instance.new("Frame")
dim.Name = "Dim"
dim.Size = UDim2.fromScale(1, 1)
dim.BackgroundColor3 = Color3.new(0, 0, 0)
dim.BackgroundTransparency = 1
dim.BorderSizePixel = 0
dim.Parent = gui

-- Four black edges that fade to clear towards the centre. Where they overlap, the corners
-- get extra dark, which gives a rounded vignette without needing an image asset.
local FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.45, 0.35),
	NumberSequenceKeypoint.new(1, 1),
})
local edges = {}
for _, spec in {
	{ name = "Top", anchor = Vector2.new(0, 0), pos = UDim2.fromScale(0, 0), rotation = 90, vertical = true },
	{ name = "Bottom", anchor = Vector2.new(0, 1), pos = UDim2.fromScale(0, 1), rotation = -90, vertical = true },
	{ name = "Left", anchor = Vector2.new(0, 0), pos = UDim2.fromScale(0, 0), rotation = 0, vertical = false },
	{ name = "Right", anchor = Vector2.new(1, 0), pos = UDim2.fromScale(1, 0), rotation = 180, vertical = false },
} do
	local frame = Instance.new("Frame")
	frame.Name = spec.name
	frame.AnchorPoint = spec.anchor
	frame.Position = spec.pos
	frame.BackgroundColor3 = Color3.new(0, 0, 0)
	frame.BorderSizePixel = 0
	frame.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = spec.rotation
	gradient.Transparency = FADE
	gradient.Parent = frame
	table.insert(edges, { frame = frame, vertical = spec.vertical })
end

local function setEdge(reach: number)
	for _, edge in edges do
		edge.frame.Size = edge.vertical and UDim2.fromScale(1, reach) or UDim2.fromScale(reach, 1)
	end
end

-- "Patrick can see you" banner ------------------------------------------------

local banner = Instance.new("TextLabel")
banner.Name = "SeenBanner"
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 120)
banner.Size = UDim2.fromOffset(420, 44)
banner.BackgroundColor3 = Color3.fromRGB(70, 0, 0)
banner.BackgroundTransparency = 1
banner.Font = Enum.Font.GothamBlack
banner.Text = "\u{1F441} PATRICK CAN SEE YOU"
banner.TextColor3 = Color3.fromRGB(255, 70, 70)
banner.TextSize = 26
banner.TextTransparency = 1
banner.TextStrokeTransparency = 1
banner.Parent = gui
local bannerCorner = Instance.new("UICorner")
bannerCorner.CornerRadius = UDim.new(0, 8)
bannerCorner.Parent = banner

-- Personal light -------------------------------------------------------------

local function onCharacterAdded(character: Model)
	local root = character:WaitForChild("HumanoidRootPart")
	-- The light sits above and just behind you (towards the camera), so it lights your back
	-- (what the camera sees) and the floor around you.
	local attachment = Instance.new("Attachment")
	attachment.Name = "PlayerGlowAttachment"
	attachment.Position = Vector3.new(0, 2.5, 2)
	attachment.Parent = root
	local light = Instance.new("PointLight")
	light.Name = "PlayerGlow"
	light.Range = LIGHT_RANGE
	light.Brightness = LIGHT_BRIGHTNESS
	light.Color = Color3.fromRGB(255, 225, 185)
	light.Shadows = false
	light.Parent = attachment
end
player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	task.spawn(onCharacterAdded, player.Character)
end

-- Danger level from Patrick's distance --------------------------------------

-- Distance to the nearest Patrick, and whether any Patrick is chasing (i.e. can see) this player.
-- The server sets "State" and "TargetUserId" on Patrick's model.
local function patrickInfo(from: Vector3): (number, boolean)
	local best, seen = math.huge, false
	for _, model in CollectionService:GetTagged("Patrick") do
		if model:IsA("Model") and model:IsDescendantOf(workspace) and model.PrimaryPart then
			best = math.min(best, (model.PrimaryPart.Position - from).Magnitude)
			if model:GetAttribute("State") == "Chase" and model:GetAttribute("TargetUserId") == player.UserId then
				seen = true
			end
		end
	end
	return best, seen
end

local danger = 0
local seenAmount = 0 -- 0..1, fades in/out so the red doesn't snap
local beatPhase = 0

RunService.RenderStepped:Connect(function(dt)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local target, seen = 0, false
	if root and not player:GetAttribute("Caught") then
		local distance
		distance, seen = patrickInfo(root.Position)
		target = math.clamp((DANGER_FAR - distance) / (DANGER_FAR - DANGER_NEAR), 0, 1)
		if seen then
			target = math.max(target, 0.6) -- being watched is always scary
		end
	end
	danger += (target - danger) * math.min(1, dt * 3)
	seenAmount += ((seen and 1 or 0) - seenAmount) * math.min(1, dt * (seen and 8 or 2))

	-- heartbeat: a quick double-thump that gets faster and stronger with danger
	beatPhase = (beatPhase + dt * (HEARTBEAT_RATE[1] + (HEARTBEAT_RATE[2] - HEARTBEAT_RATE[1]) * danger)) % 1
	local thump = math.max(0, math.sin(beatPhase * math.pi * 2)) ^ 6 + 0.6 * math.max(0, math.sin((beatPhase - 0.18) * math.pi * 2)) ^ 6

	setEdge(BASE_EDGE + DANGER_EDGE * danger + SEEN_EDGE * seenAmount + thump * 0.04 * danger)
	dim.BackgroundTransparency = 1 - DANGER_DIM * danger * (0.75 + 0.25 * thump)

	-- red edges + banner while Patrick can see you, pulsing with the heartbeat
	local red = SEEN_COLOR:Lerp(Color3.fromRGB(230, 20, 20), thump)
	for _, edge in edges do
		edge.frame.BackgroundColor3 = Color3.new(0, 0, 0):Lerp(red, seenAmount)
	end
	banner.TextTransparency = 1 - seenAmount
	banner.TextStrokeTransparency = 1 - seenAmount * 0.6
	banner.BackgroundTransparency = 1 - seenAmount * 0.55
	banner.Rotation = seenAmount > 0.5 and math.sin(os.clock() * 30) * 0.8 or 0 -- slight shake
end)
