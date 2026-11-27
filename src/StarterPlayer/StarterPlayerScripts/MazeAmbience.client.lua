--[[
	MazeAmbience (client-side visuals only - nothing here affects gameplay)
	  - RGB LED strips / light bars (tag "RGBLight") slowly cycle colour in a wave across the maze
	  - some ceiling panels (tag "FlickerLight") flicker now and then
	  - lettuce (tag "Lettuce") spins and bobs; floating chairs (tag "Floating") drift and turn.
	    Both use the "Origin" attribute the builder saved, never their streamed-in position.
	  - TV screens (tag "TVStatic") flicker with static and sometimes show a message
	  - only the ceiling lights (tag "CeilingLight") nearest you are switched on. Roblox only
	    renders a limited number of lights at once; with all ~100 on, your own light (and
	    therefore your character) could get dropped and vanish into the dark.
	Uses CollectionService signals so it also works with StreamingEnabled.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local RGB_UPDATE_INTERVAL = 0.1
local RGB_CYCLE_SPEED = 0.04 -- full colour cycles per second
local RGB_WAVE_LENGTH = 250 -- studs per colour wave across the maze
local RGB_BRIGHTNESS = 0.5 -- 0-1; kept low so the LEDs glow without lighting up the maze
local MAX_CEILING_LIGHTS = 12 -- nearest ceiling lights kept on around the camera
local LIGHT_CULL_INTERVAL = 0.4

-- Keeps a live set of instances with a tag
local function trackTag(tag: string, onAdded: ((Instance) -> ())?)
	local set = {}
	local function add(inst)
		set[inst] = true
		if onAdded then
			task.spawn(onAdded, inst)
		end
	end
	for _, inst in CollectionService:GetTagged(tag) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
		set[inst] = nil
	end)
	return set
end

-- RGB lights ---------------------------------------------------------------

local rgbLights = trackTag("RGBLight")

task.spawn(function()
	while true do
		local t = os.clock() * RGB_CYCLE_SPEED
		for part in rgbLights do
			local pos = part.Position
			local hue = (t + (pos.X + pos.Z) / RGB_WAVE_LENGTH) % 1
			part.Color = Color3.fromHSV(hue, 0.9, RGB_BRIGHTNESS)
		end
		task.wait(RGB_UPDATE_INTERVAL)
	end
end)

-- Flickering ceiling panels ------------------------------------------------

local function flickerLoop(panel: BasePart)
	local light = panel:FindFirstChildOfClass("SurfaceLight")
	local baseBrightness = light and light.Brightness or 0
	local onColor = panel.Color
	local offColor = onColor:Lerp(Color3.new(0, 0, 0), 0.6)
	local rng = Random.new()
	local function set(on: boolean)
		panel.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
		panel.Color = on and onColor or offColor
		if light then
			-- dim rather than disable: Enabled belongs to the light culling below
			light.Brightness = on and baseBrightness or 0
		end
	end
	while panel.Parent do
		task.wait(rng:NextNumber(2, 9))
		for _ = 1, rng:NextInteger(2, 6) do
			set(false)
			task.wait(rng:NextNumber(0.03, 0.15))
			set(true)
			task.wait(rng:NextNumber(0.03, 0.2))
		end
	end
end

trackTag("FlickerLight", flickerLoop)

-- Ceiling light culling ----------------------------------------------------

local ceilingLights = trackTag("CeilingLight")

task.spawn(function()
	while true do
		local from = workspace.CurrentCamera.CFrame.Position
		local sorted = {}
		for light in ceilingLights do
			local part = light.Parent
			if part and part:IsA("BasePart") then
				table.insert(sorted, { light = light, distance = (part.Position - from).Magnitude })
			end
		end
		table.sort(sorted, function(a, b)
			return a.distance < b.distance
		end)
		for index, entry in sorted do
			local shouldBeOn = index <= MAX_CEILING_LIGHTS
			if entry.light.Enabled ~= shouldBeOn then
				entry.light.Enabled = shouldBeOn
			end
		end
		task.wait(LIGHT_CULL_INTERVAL)
	end
end)

-- Spinning lettuce ---------------------------------------------------------

local lettuce = trackTag("Lettuce")
local floating = trackTag("Floating")

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for model in lettuce do
		local origin = model:GetAttribute("Origin")
		if origin and model.Parent then
			model:PivotTo(origin * CFrame.new(0, math.sin(t * 2) * 0.35, 0) * CFrame.Angles(0, t * 1.2, 0))
		end
	end
	for model in floating do
		local origin = model:GetAttribute("Origin")
		if origin and model.Parent then
			-- each chair gets its own phase so they don't move in sync
			local phase = (origin.Position.X + origin.Position.Z) * 0.37
			model:PivotTo(origin * CFrame.new(0, math.sin(t * 0.7 + phase) * 0.5, 0) * CFrame.Angles(0, t * 0.15 + phase, math.sin(t * 0.4 + phase) * 0.1))
		end
	end
end)

-- TV static ---------------------------------------------------------------

local TV_MESSAGES = { "PATRICK", "\u{1F96C}", "BEHIND YOU", "RUN", "HE HEARS YOU", "NO SIGNAL" }
local tvs = trackTag("TVStatic")

task.spawn(function()
	local rng = Random.new()
	while true do
		for screen in tvs do
			if screen.Parent then
				local grey = rng:NextNumber(0.25, 0.75)
				screen.Color = Color3.new(grey, grey, grey * 1.05)
				local label = screen:FindFirstChild("Gui") and screen.Gui:FindFirstChild("Label")
				if label then
					if label.Text == "" and rng:NextNumber() < 0.004 then
						label.Text = TV_MESSAGES[rng:NextInteger(1, #TV_MESSAGES)]
						label.TextColor3 = rng:NextNumber() < 0.5 and Color3.new(1, 1, 1) or Color3.fromRGB(255, 40, 40)
					elseif label.Text ~= "" and rng:NextNumber() < 0.05 then
						label.Text = ""
					end
				end
			end
		end
		task.wait(0.07)
	end
end)
