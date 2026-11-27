--[[
	Menus (client)
	- Main menu on join: title, BETA tag, PLAY / HOW TO PLAY / SETTINGS, while the camera
	  drifts slowly down a dark corridor of the maze. Your character waits in the safe start room
	  with controls off until you press Play.
	- In-game: a "MENU" button (top-left, or press M) opens the pause menu:
	  RESUME / HOW TO PLAY / SETTINGS / MAIN MENU. (The game doesn't actually pause - it's
	  multiplayer - but you're safe to read it from a safe room.)
	- Settings: music and sound-effect volume (for this session).
	- Death screen: "PATRICK GOT YOU" after the jumpscare, until you respawn.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sfx = require(ReplicatedStorage.Shared.Sfx)
local PatrickConfig = require(ReplicatedStorage.Config.PatrickConfig)
local StartGame = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("StartGame")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- While on the menu your character is held still in the (safe) start room. (Anchoring is used
-- rather than PlayerModule:GetControls(), which newer Roblox versions no longer put in PlayerScripts.)
local function setFrozen(frozen: boolean)
	local character = player.Character
	local root = character and (character:FindFirstChild("HumanoidRootPart") or character:WaitForChild("HumanoidRootPart", 5))
	if root then
		root.Anchored = frozen
	end
end

local VERSION_TEXT = "BETA v0.1"

-- Menu camera: a slow drift down the long corridor along the bottom of the maze
local MENU_CAMERA_FROM = Vector3.new(96, 5.5, 222)
local MENU_CAMERA_TO = Vector3.new(14, 5.5, 222)
local MENU_CAMERA_TIME = 40 -- seconds for one pass

local RED = Color3.fromRGB(200, 25, 25)
local TEXT = Color3.fromRGB(230, 225, 215)
local PANEL = Color3.fromRGB(14, 12, 14)

---------------------------------------------------------------------------
-- GUI helpers
---------------------------------------------------------------------------

local function make(class: string, props: { [string]: any }, parent: Instance?)
	local inst = Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local gui = make("ScreenGui", { Name = "Menus", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)

local function button(parent: Instance, text: string, order: number, onClick: () -> ())
	local b = make("TextButton", {
		Name = text, LayoutOrder = order, Size = UDim2.fromOffset(260, 48), AutoButtonColor = false,
		BackgroundColor3 = PANEL, BackgroundTransparency = 0.2, Font = Enum.Font.GothamBlack, Text = text,
		TextColor3 = TEXT, TextSize = 22,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
	local stroke = make("UIStroke", { Color = RED, Thickness = 1.5, Transparency = 0.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	b.MouseEnter:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.12), { TextColor3 = Color3.fromRGB(255, 70, 70) }):Play()
		stroke.Transparency = 0
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.12), { TextColor3 = TEXT }):Play()
		stroke.Transparency = 0.6
	end)
	b.Activated:Connect(function()
		Sfx.Play("Click")
		onClick()
	end)
	return b
end

local function column(parent: Instance, position: UDim2)
	local frame = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = position, Size = UDim2.fromOffset(260, 280), BackgroundTransparency = 1 }, parent)
	make("UIListLayout", { Padding = UDim.new(0, 12), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, frame)
	return frame
end

local function panel(name: string, title: string)
	local p = make("Frame", {
		Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(560, 460),
		BackgroundColor3 = PANEL, BackgroundTransparency = 0.08, Visible = false, ZIndex = 20,
	}, gui)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, p)
	make("UIStroke", { Color = RED, Thickness = 2, Transparency = 0.3 }, p)
	make("TextLabel", {
		Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Font = Enum.Font.Creepster,
		Text = title, TextColor3 = RED, TextSize = 40, ZIndex = 21,
	}, p)
	return p
end

---------------------------------------------------------------------------
-- Screens
---------------------------------------------------------------------------

-- Main menu ------------------------------------------------------------------
local main = make("Frame", { Name = "MainMenu", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35 }, gui)
make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 0) }) }, main)
local title = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.12), Size = UDim2.new(0.9, 0, 0, 130), BackgroundTransparency = 1,
	Font = Enum.Font.Creepster, Text = "PATRICK", TextColor3 = RED, TextScaled = true, TextStrokeTransparency = 0.5,
}, main)
make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.12, 132), Size = UDim2.new(0.9, 0, 0, 28), BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium, Text = "find the lettuce.  escape the maze.  don't let him catch you.", TextColor3 = TEXT, TextSize = 20,
}, main)
local beta = make("TextLabel", {
	AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0.5, 150, 0.12, 6), Size = UDim2.fromOffset(74, 26), BackgroundColor3 = Color3.fromRGB(255, 190, 40),
	Font = Enum.Font.GothamBlack, Text = "BETA", TextColor3 = Color3.new(0, 0, 0), TextSize = 16, Rotation = 8,
}, main)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, beta)
make("TextLabel", {
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -12), Size = UDim2.fromOffset(300, 20), BackgroundTransparency = 1,
	Font = Enum.Font.Gotham, Text = VERSION_TEXT .. "  \u{2022}  things may break", TextColor3 = Color3.fromRGB(150, 145, 140), TextSize = 14,
	TextXAlignment = Enum.TextXAlignment.Right,
}, main)
local mainButtons = column(main, UDim2.fromScale(0.5, 0.48))

-- How to play -----------------------------------------------------------------
local howTo = panel("HowToPlay", "HOW TO PLAY")
make("TextLabel", {
	Position = UDim2.fromOffset(32, 74), Size = UDim2.new(1, -64, 1, -150), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
	TextColor3 = TEXT, TextSize = 18, TextWrapped = true, RichText = true, TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 21,
	Text = table.concat({
		"<b>Goal:</b> find all 4 \u{1F96C} lettuce hidden in the maze. Then the EXIT door opens - get through it.",
		"",
		"<b>Patrick</b> hunts you. If he sees you he'll chase you, and he can hear you sprint.",
		"When the screen goes red, he can see you - break line of sight!",
		"",
		"<b>Green rooms are safe.</b> He can't see you, catch you or come in.",
		"",
		"<b>SHIFT</b> sprint (uses stamina)    <b>C</b> crawl - through vents, quieter, harder to spot",
		"<b>E</b> climb through smashed gaps in walls    <b>M</b> menu    <b>B</b> shop",
	}, "\n"),
}, howTo)

-- Settings --------------------------------------------------------------------
local settings = panel("Settings", "SETTINGS")
local function volumeRow(label: string, y: number, getGroup: () -> SoundGroup?, attribute: string)
	player:SetAttribute(attribute, player:GetAttribute(attribute) or 1)
	local row = make("Frame", { Position = UDim2.fromOffset(40, y), Size = UDim2.new(1, -80, 0, 44), BackgroundTransparency = 1, ZIndex = 21 }, settings)
	make("TextLabel", { Size = UDim2.new(0.45, 0, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = label, TextColor3 = TEXT, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21 }, row)
	local value = make("TextLabel", { Position = UDim2.new(0.62, 0, 0, 0), Size = UDim2.new(0.18, 0, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextColor3 = TEXT, TextSize = 20, ZIndex = 21 }, row)
	local function apply(delta: number)
		local v = math.clamp(math.round(((player:GetAttribute(attribute) or 1) + delta) * 10) / 10, 0, 1)
		player:SetAttribute(attribute, v)
		value.Text = math.round(v * 100) .. "%"
		local group = getGroup()
		if group then
			group.Volume = v
		end
	end
	for _, spec in { { "-", 0.48, -0.1 }, { "+", 0.82, 0.1 } } do
		local b = make("TextButton", { Position = UDim2.new(spec[2], 0, 0, 2), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Color3.fromRGB(40, 30, 30), Font = Enum.Font.GothamBlack, Text = spec[1], TextColor3 = TEXT, TextSize = 24, ZIndex = 22 }, row)
		make("UICorner", { CornerRadius = UDim.new(0, 6) }, b)
		b.Activated:Connect(function()
			Sfx.Play("Click")
			apply(spec[3])
		end)
	end
	apply(0)
end
volumeRow("Music volume", 100, function() return SoundService:FindFirstChild("Music") end, "MusicVolume")
volumeRow("Sound effects", 160, function() return Sfx.Group() end, "SfxVolume")

-- Toggle: let other players' "Patrick Scare" purchases scare you (read by the Jumpscare script)
if player:GetAttribute("AllowPrankScares") == nil then
	player:SetAttribute("AllowPrankScares", true)
end
local prankRow = make("Frame", { Position = UDim2.fromOffset(40, 220), Size = UDim2.new(1, -80, 0, 44), BackgroundTransparency = 1, ZIndex = 21 }, settings)
make("TextLabel", { Size = UDim2.new(0.6, 0, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = "Scares from other players", TextColor3 = TEXT, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21 }, prankRow)
local prankToggle = make("TextButton", { Position = UDim2.new(0.64, 0, 0, 2), Size = UDim2.fromOffset(110, 40), Font = Enum.Font.GothamBlack, TextColor3 = TEXT, TextSize = 20, ZIndex = 22 }, prankRow)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, prankToggle)
local function refreshPrankToggle()
	local on = player:GetAttribute("AllowPrankScares") ~= false
	prankToggle.Text = on and "ON" or "OFF"
	prankToggle.BackgroundColor3 = on and Color3.fromRGB(40, 120, 60) or Color3.fromRGB(60, 50, 50)
end
prankToggle.Activated:Connect(function()
	Sfx.Play("Click")
	player:SetAttribute("AllowPrankScares", player:GetAttribute("AllowPrankScares") == false)
	refreshPrankToggle()
end)
refreshPrankToggle()

-- Panels share a Back button that returns to whichever menu opened them
local returnTo: Frame? = nil
local function openPanel(p: Frame, from: Frame)
	returnTo = from
	from.Visible = false
	p.Visible = true
end
for _, p in { howTo, settings } do
	local back = button(p, "BACK", 1, function()
		p.Visible = false
		if returnTo then
			returnTo.Visible = true
		end
	end)
	back.AnchorPoint = Vector2.new(0.5, 1)
	back.Position = UDim2.new(0.5, 0, 1, -22)
	back.ZIndex = 22
end

-- Pause menu --------------------------------------------------------------------
local pause = make("Frame", { Name = "PauseMenu", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.4, Visible = false, ZIndex = 10 }, gui)
make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromOffset(500, 70), BackgroundTransparency = 1,
	Font = Enum.Font.Creepster, Text = "PAUSED?", TextColor3 = RED, TextSize = 64, ZIndex = 11,
}, pause)
make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.2, 70), Size = UDim2.fromOffset(500, 24), BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium, Text = "Patrick doesn't pause. Read this from a safe room.", TextColor3 = TEXT, TextSize = 17, ZIndex = 11,
}, pause)
local pauseButtons = column(pause, UDim2.fromScale(0.5, 0.42))

local menuButton = make("TextButton", {
	Name = "MenuButton", Position = UDim2.fromOffset(16, 64), Size = UDim2.fromOffset(92, 34), BackgroundColor3 = PANEL, BackgroundTransparency = 0.3,
	Font = Enum.Font.GothamBlack, Text = "MENU (M)", TextColor3 = TEXT, TextSize = 15, Visible = false,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, menuButton)

-- Death screen ---------------------------------------------------------------------
local death = make("ScreenGui", { Name = "DeathScreen", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 110, Enabled = false }, playerGui)
local deathBg = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0 }, death)
local deathTitle = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.new(0.9, 0, 0, 110), BackgroundTransparency = 1,
	Font = Enum.Font.Creepster, Text = "PATRICK GOT YOU", TextColor3 = RED, TextScaled = true,
}, deathBg)
make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.new(0.9, 0, 0, 28), BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium, Text = "respawning at the start... the lettuce you found is still found", TextColor3 = TEXT, TextSize = 18,
}, deathBg)

---------------------------------------------------------------------------
-- Flow
---------------------------------------------------------------------------

local inMenu = true
local menuCameraConnection: RBXScriptConnection? = nil

local function setGameHud(visible: boolean)
	for _, name in { "HUD", "StaminaGui" } do
		local g = playerGui:FindFirstChild(name)
		if g then
			g.Enabled = visible
		end
	end
	menuButton.Visible = visible
end

local function startMenuCamera()
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local t0 = os.clock()
	if menuCameraConnection then
		menuCameraConnection:Disconnect()
	end
	menuCameraConnection = RunService.RenderStepped:Connect(function()
		local alpha = ((os.clock() - t0) / MENU_CAMERA_TIME) % 1
		local pos = MENU_CAMERA_FROM:Lerp(MENU_CAMERA_TO, alpha) + Vector3.new(0, math.sin(os.clock() * 0.8) * 0.15, 0)
		camera.CFrame = CFrame.lookAt(pos, pos + (MENU_CAMERA_TO - MENU_CAMERA_FROM).Unit + Vector3.new(0, -0.05, 0))
	end)
end

local function stopMenuCamera()
	if menuCameraConnection then
		menuCameraConnection:Disconnect()
		menuCameraConnection = nil
	end
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
end

local function showMainMenu()
	inMenu = true
	pause.Visible = false
	howTo.Visible = false
	settings.Visible = false
	main.Visible = true
	setGameHud(false)
	setFrozen(true)
	startMenuCamera()
end

local function play()
	inMenu = false
	main.Visible = false
	StartGame:FireServer(true) -- server respawns us at the start
	local character = player.CharacterAdded:Wait()
	character:WaitForChild("Humanoid")
	stopMenuCamera()
	setFrozen(false)
	setGameHud(true)
end

local function openPause()
	if inMenu then
		return
	end
	pause.Visible = not pause.Visible
end

button(mainButtons, "PLAY", 1, function()
	task.spawn(play)
end)
button(mainButtons, "HOW TO PLAY", 2, function()
	openPanel(howTo, main)
end)
button(mainButtons, "SHOP", 3, function()
	local shop = playerGui:FindFirstChild("Shop")
	if shop then
		shop.Panel.Visible = true -- the Shop script owns this panel
	end
end)
button(mainButtons, "SETTINGS", 4, function()
	openPanel(settings, main)
end)

button(pauseButtons, "RESUME", 1, function()
	pause.Visible = false
end)
button(pauseButtons, "HOW TO PLAY", 2, function()
	openPanel(howTo, pause)
end)
button(pauseButtons, "SETTINGS", 3, function()
	openPanel(settings, pause)
end)
button(pauseButtons, "MAIN MENU", 4, function()
	StartGame:FireServer(false) -- server takes us out of the round and respawns us at the start
	showMainMenu()
end)

menuButton.Activated:Connect(function()
	Sfx.Play("Click")
	openPause()
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.M then
		openPause()
	end
end)

-- Death screen: after the jumpscare, until the new character arrives.
-- (The jumpscare plays first; the server kills the character when it ends.)
local lastCaught = -math.huge
player:GetAttributeChangedSignal("Caught"):Connect(function()
	if player:GetAttribute("Caught") then
		lastCaught = os.clock()
	end
end)

local function onCharacterAdded(character: Model)
	death.Enabled = false
	if inMenu then
		-- respawned while on the menu: keep the new character held still too
		task.spawn(setFrozen, true)
	end
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Connect(function()
		if inMenu or player:GetAttribute("Escaped") then
			return
		end
		local caught = os.clock() - lastCaught < PatrickConfig.JumpscareDuration + 2
		deathTitle.Text = caught and "PATRICK GOT YOU" or "YOU DIED"
		death.Enabled = true
	end)
end
player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	task.spawn(onCharacterAdded, player.Character)
end

-- Start on the main menu
player:WaitForChild("PlayerGui"):WaitForChild("HUD")
showMainMenu()
