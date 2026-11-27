--[[
	HUD
	Drives StarterGui.HUD from the server's game state:
	  - lettuce counter (ReplicatedStorage.GameState attributes)
	  - pop-up messages when lettuce is found / the exit opens
	  - "SAFE" indicator while you're in a safe zone
	  - "You escaped!" screen (player attribute Escaped) with your time, how many times you were
	    caught, and who you're waiting for / when the next round starts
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

-- Server announcements (shop items, Lucky Carrot, etc.)
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Announce").OnClientEvent:Connect(function(text: string, color: Color3?)
	showMessage(text, color)
end)

gameState:GetAttributeChangedSignal("ExitOpen"):Connect(function()
	if gameState:GetAttribute("ExitOpen") then
		showMessage("All the lettuce! The EXIT is open - RUN!", Color3.fromRGB(255, 220, 90))
	end
end)

-- Escape screen ----------------------------------------------------------

local subtitle = escapedScreen:WaitForChild("Subtitle") :: TextLabel
subtitle.Size = UDim2.new(0.9, 0, 0, 60)
subtitle.TextWrapped = true

local function formatTime(seconds: number): string
	return string.format("%d:%02d", math.floor(seconds / 60), math.floor(seconds % 60))
end

local function updateEscaped()
	escapedScreen.Visible = player:GetAttribute("Escaped") == true
	if not escapedScreen.Visible then
		return
	end
	local deaths = player:GetAttribute("Deaths") or 0
	local line1 = string.format("Escaped in %s  \u{2022}  caught %d time%s", formatTime(player:GetAttribute("EscapeTime") or 0), deaths, deaths == 1 and "" or "s")
	local line2
	if gameState:GetAttribute("RoundState") == "Ending" then
		line2 = string.format("New round in %d...", math.max(0, math.ceil((gameState:GetAttribute("ResetAt") or 0) - workspace:GetServerTimeNow())))
	else
		local playing, out = 0, 0
		for _, p in Players:GetPlayers() do
			if p:GetAttribute("InGame") then
				playing += 1
				if p:GetAttribute("Escaped") then
					out += 1
				end
			end
		end
		line2 = string.format("Waiting for the others... (%d/%d escaped)", out, playing)
	end
	subtitle.Text = line1 .. "\n" .. line2
end
player:GetAttributeChangedSignal("Escaped"):Connect(updateEscaped)
task.spawn(function()
	while true do
		updateEscaped()
		task.wait(0.25)
	end
end)

-- Safe indicator ---------------------------------------------------------

task.spawn(function()
	while true do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		safeIndicator.Visible = root ~= nil and SafeZones.Contains(root.Position)
		task.wait(SAFE_CHECK_INTERVAL)
	end
end)
