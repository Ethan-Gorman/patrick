--[[
	HUD
	Drives StarterGui.HUD from the server's game state:
	  - lettuce counter (ReplicatedStorage.GameState attributes)
	  - pop-up messages when lettuce is found / the exit opens
	  - "SAFE" indicator while you're in a safe zone
	  - "You escaped!" screen (player attribute Escaped)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SafeZones = require(ReplicatedStorage.Shared.SafeZones)

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local counterLabel = gui:WaitForChild("LettuceCounter"):WaitForChild("Label") :: TextLabel
local message = gui:WaitForChild("Message") :: TextLabel
local safeIndicator = gui:WaitForChild("SafeIndicator") :: TextLabel
local escapedScreen = gui:WaitForChild("EscapedScreen") :: Frame

local gameState = ReplicatedStorage:WaitForChild("GameState")

local MESSAGE_TIME = 3
local SAFE_CHECK_INTERVAL = 0.2

-- Pop-up message ---------------------------------------------------------

local messageToken = 0
local function showMessage(text: string, color: Color3?)
	messageToken += 1
	local token = messageToken
	message.Text = text
	message.TextColor3 = color or Color3.new(1, 1, 1)
	TweenService:Create(message, TweenInfo.new(0.25), { TextTransparency = 0, TextStrokeTransparency = 0.5 }):Play()
	task.delay(MESSAGE_TIME, function()
		if token == messageToken then
			TweenService:Create(message, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

-- Lettuce counter --------------------------------------------------------

local lastCount = gameState:GetAttribute("LettuceCollected") or 0

local function updateCounter()
	local collected = gameState:GetAttribute("LettuceCollected") or 0
	local total = gameState:GetAttribute("LettuceTotal") or 0
	counterLabel.Text = string.format("\u{1F96C} %d / %d", collected, total)

	if collected > lastCount and collected < total then
		local who = gameState:GetAttribute("LastCollectedBy")
		local prefix = (who == player.DisplayName) and "You found" or (who .. " found")
		showMessage(string.format("%s a lettuce! (%d / %d)", prefix, collected, total), Color3.fromRGB(180, 255, 140))
	end
	lastCount = collected
end

gameState:GetAttributeChangedSignal("LettuceCollected"):Connect(updateCounter)
gameState:GetAttributeChangedSignal("LettuceTotal"):Connect(updateCounter)
updateCounter()

gameState:GetAttributeChangedSignal("ExitOpen"):Connect(function()
	if gameState:GetAttribute("ExitOpen") then
		showMessage("All the lettuce! The EXIT is open - RUN!", Color3.fromRGB(255, 220, 90))
	end
end)

-- Escape screen ----------------------------------------------------------

local function updateEscaped()
	escapedScreen.Visible = player:GetAttribute("Escaped") == true
end
player:GetAttributeChangedSignal("Escaped"):Connect(updateEscaped)
updateEscaped()

-- Safe indicator ---------------------------------------------------------

task.spawn(function()
	while true do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		safeIndicator.Visible = root ~= nil and SafeZones.Contains(root.Position)
		task.wait(SAFE_CHECK_INTERVAL)
	end
end)
