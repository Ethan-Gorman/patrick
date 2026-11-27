--[[
	Jumpscare (client-side)
	When Patrick catches you, the server fires Remotes.Jumpscare with his model.
	We show a full-screen close-up of his face (a copy of him in a ViewportFrame) that
	lunges at the camera and shakes, with a red flash and a loud "PATRICK!".
	The server kills the character after PatrickConfig.JumpscareDuration.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Config.PatrickConfig)
local JumpscareEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Jumpscare")

local player = Players.LocalPlayer

local LUNGE_TIME = 0.16 -- how fast his face rushes at you
local START_DISTANCE = 9
local END_DISTANCE = 2.3
local SHAKE = 0.35 -- studs of camera shake at the start
local FADE_TO_BLACK = 0.25 -- final fade before death

local function easeOutBack(x: number): number
	local c = 1.7
	return 1 + (c + 1) * (x - 1) ^ 3 + c * (x - 1) ^ 2
end

local function playJumpscare(patrick: Model?)
	local duration = Config.JumpscareDuration

	local gui = Instance.new("ScreenGui")
	gui.Name = "JumpscareGui"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 100
	gui.ResetOnSpawn = true -- cleaned up automatically when you respawn
	gui.Parent = player:WaitForChild("PlayerGui")

	local view = Instance.new("ViewportFrame")
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundColor3 = Color3.new(0, 0, 0)
	view.BorderSizePixel = 0
	view.Ambient = Color3.fromRGB(110, 60, 55)
	view.LightColor = Color3.fromRGB(255, 210, 190)
	view.LightDirection = Vector3.new(0.2, -0.4, 1) -- from the camera onto his face
	view.Parent = gui

	local camera = Instance.new("Camera")
	camera.FieldOfView = 70
	camera.Parent = view
	view.CurrentCamera = camera

	-- Copy Patrick into the viewport, facing -Z at the origin
	local headPosition = Vector3.new(0, 5, 0)
	local soundId = Config.JumpscareSoundId
	if patrick and patrick.PrimaryPart then
		local call = patrick.PrimaryPart:FindFirstChild("PatrickCall")
		if soundId == "" and call then
			soundId = call.SoundId
		end
		local copy = patrick:Clone()
		if copy then
			for _, d in copy:GetDescendants() do
				if d:IsA("Sound") or d:IsA("Humanoid") or d:IsA("Light") then
					d:Destroy()
				end
			end
			copy:PivotTo(CFrame.identity)
			copy.Parent = view
			local head = copy:FindFirstChild("head") or copy.PrimaryPart
			headPosition = head.Position
		end
	end

	-- Red flash over the top
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.fromRGB(200, 0, 0)
	flash.BackgroundTransparency = 0.5
	flash.BorderSizePixel = 0
	flash.Parent = gui

	local black = Instance.new("Frame")
	black.Size = UDim2.fromScale(1, 1)
	black.BackgroundColor3 = Color3.new(0, 0, 0)
	black.BackgroundTransparency = 1
	black.BorderSizePixel = 0
	black.ZIndex = 5
	black.Parent = gui

	-- Scream
	if soundId ~= "" then
		local scream = Instance.new("Sound")
		scream.SoundId = soundId
		scream.Volume = 4
		scream.PlaybackSpeed = 1.12
		scream.Parent = gui
		scream:Play()
	end

	local rng = Random.new()
	local start = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		if t >= duration or not gui.Parent then
			connection:Disconnect()
			return
		end
		-- lunge: face rushes from START_DISTANCE to END_DISTANCE with a slight overshoot
		local lunge = easeOutBack(math.min(t / LUNGE_TIME, 1))
		local distance = START_DISTANCE + (END_DISTANCE - START_DISTANCE) * lunge
		local shakeAmount = SHAKE * (1 - t / duration) + 0.05
		local shake = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), 0) * shakeAmount
		local eye = headPosition + Vector3.new(0, 0.15, -distance) + shake
		camera.CFrame = CFrame.lookAt(eye, headPosition + shake * 0.3) * CFrame.Angles(0, 0, rng:NextNumber(-0.05, 0.05))

		flash.BackgroundTransparency = 0.45 + 0.45 * math.abs(math.sin(t * 28))
		black.BackgroundTransparency = math.clamp((duration - t) / FADE_TO_BLACK, 0, 1)
	end)
end

JumpscareEvent.OnClientEvent:Connect(playJumpscare)
