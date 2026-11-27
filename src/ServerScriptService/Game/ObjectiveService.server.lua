--[[
	ObjectiveService
	- Lettuce (models tagged "Lettuce" in Workspace) is collected by walking into it.
	  (Checked by distance a few times a second - more reliable than Touched.)
	  The count is shared by everyone in the server.
	- Once every lettuce is collected, the exit door slides open.
	- Walking into the EscapeZone behind the door = escaped. For now that shows a
	  "You escaped!" screen and respawns you; proper rounds/menus come later.

	Progress is published as attributes on ReplicatedStorage.GameState so the HUD can show it:
	  LettuceCollected, LettuceTotal, ExitOpen, LastCollectedBy
	Escaped players get a player attribute: Escaped = true
]]

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local DOOR_OPEN_TIME = 2.5
local ESCAPE_SCREEN_TIME = 6 -- seconds on the "You escaped!" screen before respawning
local PICKUP_RANGE = 4 -- studs from a lettuce's centre to collect it
local CHECK_INTERVAL = 0.15

local exitRoom = workspace:WaitForChild("Map"):WaitForChild("Maze"):WaitForChild("Exit")
local door = exitRoom:WaitForChild("ExitDoor") :: BasePart
local doorLabel = door:WaitForChild("LockGui"):WaitForChild("Label") :: TextLabel
local escapeZone = exitRoom:WaitForChild("EscapeZone") :: BasePart

-- Shared game state for the HUD
local gameState = Instance.new("Configuration")
gameState.Name = "GameState"

local lettuceModels = {}
for _, model in CollectionService:GetTagged("Lettuce") do
	if model:IsDescendantOf(workspace) then
		table.insert(lettuceModels, model)
	end
end
local total = #lettuceModels

gameState:SetAttribute("LettuceCollected", 0)
gameState:SetAttribute("LettuceTotal", total)
gameState:SetAttribute("ExitOpen", false)
gameState:SetAttribute("LastCollectedBy", "")
gameState.Parent = ReplicatedStorage

-- Root part of a living player's character, if any.
local function getLiveRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return root :: BasePart
	end
	return nil
end

local function isInside(part: BasePart, position: Vector3): boolean
	local localPos = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	return math.abs(localPos.X) <= half.X and math.abs(localPos.Y) <= half.Y and math.abs(localPos.Z) <= half.Z
end

local function updateDoorLabel()
	if gameState:GetAttribute("ExitOpen") then
		doorLabel.Text = "OPEN"
		doorLabel.TextColor3 = Color3.fromRGB(90, 255, 120)
	else
		doorLabel.Text = string.format("LOCKED  %d / %d", gameState:GetAttribute("LettuceCollected"), total)
	end
end

local function openExit()
	if gameState:GetAttribute("ExitOpen") then
		return
	end
	gameState:SetAttribute("ExitOpen", true)
	updateDoorLabel()
	-- Slide the door up into the ceiling, leaving a small lip showing
	local goal = door.CFrame + Vector3.new(0, door.Size.Y - 0.6, 0)
	TweenService:Create(door, TweenInfo.new(DOOR_OPEN_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { CFrame = goal }):Play()
	print("[Objective] All lettuce collected - exit open")
end

local function collect(model: Model, player: Player)
	if model:GetAttribute("Collected") then
		return -- Touched fires several times per touch
	end
	model:SetAttribute("Collected", true)
	model:Destroy()

	local collected = gameState:GetAttribute("LettuceCollected") + 1
	gameState:SetAttribute("LastCollectedBy", player.DisplayName)
	gameState:SetAttribute("LettuceCollected", collected)
	print(string.format("[Objective] %s collected lettuce (%d/%d)", player.Name, collected, total))
	updateDoorLabel()

	if collected >= total then
		openExit()
	end
end

local function escape(player: Player)
	player:SetAttribute("Escaped", true)
	print("[Objective] " .. player.Name .. " escaped!")
	task.delay(ESCAPE_SCREEN_TIME, function()
		if player.Parent then
			-- Respawn first, then clear the flag, so the old character still standing in the
			-- escape zone can't trigger a second escape in between
			player:LoadCharacter()
			player:SetAttribute("Escaped", false)
		end
	end)
end

updateDoorLabel()

-- Main check loop: lettuce pickups and the escape zone
while true do
	for _, player in Players:GetPlayers() do
		local root = getLiveRoot(player)
		if not root then
			continue
		end

		for _, model in lettuceModels do
			local hitbox = model.Parent and (model.PrimaryPart or model:FindFirstChild("Hitbox"))
			if hitbox and (hitbox.Position - root.Position).Magnitude <= PICKUP_RANGE then
				collect(model, player)
			end
		end

		if gameState:GetAttribute("ExitOpen") and not player:GetAttribute("Escaped") and isInside(escapeZone, root.Position) then
			escape(player)
		end
	end
	task.wait(CHECK_INTERVAL)
end
