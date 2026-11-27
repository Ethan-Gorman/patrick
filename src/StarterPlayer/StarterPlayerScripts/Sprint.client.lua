--[[
	Sprint
	Hold Left Shift (gamepad: L3, mobile: on-screen "Run" button) to sprint.

	- Stamina drains while sprinting AND moving; standing still with Shift held costs nothing.
	- After you stop, stamina regenerates following a short delay.
	- Hitting 0 makes you "exhausted": slower than walking, and no sprinting until
	  stamina recovers to ExhaustedRecoverAt.
	The stamina bar (StarterGui.StaminaGui) fades out when stamina is full.
	Numbers live in ReplicatedStorage.Config.PlayerConfig.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Config.PlayerConfig)

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui"):WaitForChild("StaminaGui")
local bar = gui:WaitForChild("Bar") :: CanvasGroup
local fill = bar:WaitForChild("Fill") :: Frame

local NORMAL_COLOR = fill.BackgroundColor3
local EXHAUSTED_COLOR = Color3.fromRGB(205, 70, 60)
local SMOOTHING = 8 -- higher = snappier FOV / fade transitions

local humanoid: Humanoid? = nil
local stamina = Config.MaxStamina
local exhausted = false
local wantsSprint = false
local lastSprintTime = 0

local function onCharacterAdded(character: Model)
	humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.WalkSpeed = Config.WalkSpeed
	stamina = Config.MaxStamina
	exhausted = false
	wantsSprint = false
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	task.spawn(onCharacterAdded, player.Character)
end

-- Input: held = sprint wanted
local function handleSprintInput(_, inputState: Enum.UserInputState)
	if inputState == Enum.UserInputState.Begin then
		wantsSprint = true
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		wantsSprint = false
	end
	return Enum.ContextActionResult.Sink
end

ContextActionService:BindAction("Sprint", handleSprintInput, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
ContextActionService:SetTitle("Sprint", "Run")

-- Smoothly move a value toward a target, frame-rate independent
local function approach(current: number, target: number, dt: number): number
	return current + (target - current) * math.min(1, dt * SMOOTHING)
end

RunService.RenderStepped:Connect(function(dt)
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	local moving = humanoid.MoveDirection.Magnitude > 0.1
	local crawling = player:GetAttribute("Crawling") == true -- set by MovementService
	local sprinting = wantsSprint and moving and not exhausted and not crawling
	-- Shop items: Speed Coil (multiplier while held), Energy Drink (no stamina drain)
	local speedMultiplier = player:GetAttribute("SpeedMultiplier") or 1
	local unlimited = workspace:GetServerTimeNow() < (player:GetAttribute("UnlimitedStaminaUntil") or 0)

	if sprinting and unlimited then
		stamina = Config.MaxStamina
		lastSprintTime = os.clock()
	elseif sprinting then
		stamina = math.max(0, stamina - Config.StaminaDrain * dt)
		lastSprintTime = os.clock()
		if stamina <= 0 then
			exhausted = true
			sprinting = false
		end
	elseif os.clock() - lastSprintTime >= Config.StaminaRegenDelay then
		stamina = math.min(Config.MaxStamina, stamina + Config.StaminaRegen * dt)
		if exhausted and stamina >= Config.ExhaustedRecoverAt then
			exhausted = false
		end
	end

	-- Speed
	local baseSpeed
	if sprinting then
		baseSpeed = Config.SprintSpeed
	elseif crawling then
		baseSpeed = Config.CrawlSpeed
	elseif exhausted then
		baseSpeed = Config.ExhaustedSpeed
	else
		baseSpeed = Config.WalkSpeed
	end
	humanoid.WalkSpeed = baseSpeed * speedMultiplier

	-- Camera: zoom out a little while sprinting
	local camera = workspace.CurrentCamera
	camera.FieldOfView = approach(camera.FieldOfView, sprinting and Config.SprintFov or Config.NormalFov, dt)

	-- Stamina bar: fill amount, red while exhausted, hidden when full
	local fraction = stamina / Config.MaxStamina
	fill.Size = UDim2.fromScale(fraction, 1)
	fill.BackgroundColor3 = exhausted and EXHAUSTED_COLOR or NORMAL_COLOR
	local hidden = fraction >= 1 and not sprinting
	bar.GroupTransparency = approach(bar.GroupTransparency, hidden and 1 or 0, dt)
end)
