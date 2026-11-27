--[[
	RoundService
	Runs the game loop.

	  Menu     Players join on the main menu (attribute InGame = false). Pressing Play fires
	           Remotes.StartGame(true): they respawn at the start and join the round.
	  Playing  Lettuce (models tagged "Lettuce") is collected by walking into it; the count is
	           shared. When it's all collected the exit door slides open. Walking into the
	           EscapeZone behind it = escaped.
	  Ending   Once every player in the round has escaped (or nobody is playing any more),
	           the round resets after RESET_DELAY: lettuce comes back, the door closes, Patrick
	           returns to his spawn and everyone in the game respawns at the start.

	State for the HUD lives in attributes on ReplicatedStorage.GameState:
	  Round, RoundState ("Playing"/"Ending"), ResetAt (server time), LettuceCollected,
	  LettuceTotal, ExitOpen, LastCollectedBy
	and on each player: InGame, Escaped, StartedAt (server time), EscapeTime (seconds), Deaths
]]

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local StartGame = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("StartGame")

local DOOR_TIME = 2.5
local RESET_DELAY = 8 -- seconds between the last escape and the new round
local PICKUP_RANGE = 4 -- studs from a lettuce's centre to collect it
local CHECK_INTERVAL = 0.15

local exitRoom = workspace:WaitForChild("Map"):WaitForChild("Maze"):WaitForChild("Exit")
local door = exitRoom:WaitForChild("ExitDoor") :: BasePart
local doorLabel = door:WaitForChild("LockGui"):WaitForChild("Label") :: TextLabel
local escapeZone = exitRoom:WaitForChild("EscapeZone") :: BasePart
local doorClosed = door.CFrame
local doorOpen = doorClosed + Vector3.new(0, door.Size.Y - 0.6, 0)

local lettuceFolder = workspace:WaitForChild("Lettuce")
local npcFolder = workspace:WaitForChild("NPCs")
local patrickTemplate = ServerStorage:WaitForChild("NPCs"):WaitForChild("Patrick")
local livePatrick = npcFolder:WaitForChild("Patrick")
local patrickSpawn = livePatrick:GetPivot()

-- Keep pristine copies of the lettuce so every round can put them back
local lettuceTemplates = {}
for _, model in CollectionService:GetTagged("Lettuce") do
	if model:IsDescendantOf(lettuceFolder) then
		table.insert(lettuceTemplates, model:Clone())
	end
end
local total = #lettuceTemplates

local gameState = Instance.new("Configuration")
gameState.Name = "GameState"
gameState:SetAttribute("Round", 1)
gameState:SetAttribute("RoundState", "Playing")
gameState:SetAttribute("ResetAt", 0)
gameState:SetAttribute("LettuceCollected", 0)
gameState:SetAttribute("LettuceTotal", total)
gameState:SetAttribute("ExitOpen", false)
gameState:SetAttribute("LastCollectedBy", "")
gameState.Parent = ReplicatedStorage

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Root part of a living player's character, if any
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

---------------------------------------------------------------------------
-- Exit door
---------------------------------------------------------------------------

local function updateDoorLabel()
	if gameState:GetAttribute("ExitOpen") then
		doorLabel.Text = "OPEN"
		doorLabel.TextColor3 = Color3.fromRGB(90, 255, 120)
	else
		doorLabel.Text = string.format("LOCKED  %d / %d", gameState:GetAttribute("LettuceCollected"), total)
		doorLabel.TextColor3 = Color3.fromRGB(255, 90, 90)
	end
end

local function moveDoor(goal: CFrame)
	TweenService:Create(door, TweenInfo.new(DOOR_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { CFrame = goal }):Play()
end

local function openExit()
	if gameState:GetAttribute("ExitOpen") then
		return
	end
	gameState:SetAttribute("ExitOpen", true) -- clients play the door sound on this
	updateDoorLabel()
	moveDoor(doorOpen)
	print("[Round] All lettuce collected - exit open")
end

---------------------------------------------------------------------------
-- Lettuce
---------------------------------------------------------------------------

local function collect(model: Model, player: Player)
	if model:GetAttribute("Collected") then
		return
	end
	model:SetAttribute("Collected", true)
	model:Destroy()

	local collected = gameState:GetAttribute("LettuceCollected") + 1
	gameState:SetAttribute("LastCollectedBy", player.DisplayName)
	gameState:SetAttribute("LettuceCollected", collected)
	print(string.format("[Round] %s collected lettuce (%d/%d)", player.Name, collected, total))
	updateDoorLabel()
	if collected >= total then
		openExit()
	end
end

---------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------

local function inGamePlayers()
	local list = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InGame") then
			table.insert(list, player)
		end
	end
	return list
end

local function resetPlayerState(player: Player)
	player:SetAttribute("Escaped", false)
	player:SetAttribute("EscapeTime", 0)
	player:SetAttribute("Deaths", 0)
	player:SetAttribute("StartedAt", now())
end

local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Connect(function()
		if player:GetAttribute("InGame") then
			player:SetAttribute("Deaths", (player:GetAttribute("Deaths") or 0) + 1)
		end
	end)
end

local function onPlayerAdded(player: Player)
	player:SetAttribute("InGame", false) -- starts on the main menu
	resetPlayerState(player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

-- Menu: Play (true) or back to menu (false)
StartGame.OnServerEvent:Connect(function(player: Player, play: any)
	if typeof(play) ~= "boolean" or player:GetAttribute("InGame") == play then
		return
	end
	player:SetAttribute("InGame", play)
	resetPlayerState(player)
	player:SetAttribute("Caught", false)
	player:LoadCharacter() -- fresh start in the (safe) start room either way
end)

---------------------------------------------------------------------------
-- Rounds
---------------------------------------------------------------------------

local function resetRound()
	print("[Round] Resetting")
	-- lettuce back
	lettuceFolder:ClearAllChildren()
	for _, template in lettuceTemplates do
		template:Clone().Parent = lettuceFolder
	end
	-- door shut (clients play the door sound when ExitOpen goes false)
	gameState:SetAttribute("ExitOpen", false)
	gameState:SetAttribute("LettuceCollected", 0)
	gameState:SetAttribute("LastCollectedBy", "")
	updateDoorLabel()
	moveDoor(doorClosed)
	-- a fresh Patrick back at his spawn (PatrickController gives him a new brain)
	for _, old in npcFolder:GetChildren() do
		if CollectionService:HasTag(old, "Patrick") then
			old:Destroy()
		end
	end
	local patrick = patrickTemplate:Clone()
	patrick:PivotTo(patrickSpawn)
	patrick.Parent = npcFolder
	-- everyone in the game starts again
	for _, player in inGamePlayers() do
		resetPlayerState(player)
		player:SetAttribute("Caught", false)
		player:LoadCharacter()
	end
	gameState:SetAttribute("Round", gameState:GetAttribute("Round") + 1)
	gameState:SetAttribute("RoundState", "Playing")
end

local function beginEnding()
	gameState:SetAttribute("RoundState", "Ending")
	gameState:SetAttribute("ResetAt", now() + RESET_DELAY)
	task.delay(RESET_DELAY, resetRound)
end

local function escape(player: Player)
	player:SetAttribute("Escaped", true)
	player:SetAttribute("EscapeTime", now() - (player:GetAttribute("StartedAt") or now()))
	print("[Round] " .. player.Name .. " escaped!")
end

updateDoorLabel()

-- Main loop: pickups, escapes, and checking whether the round is over
while true do
	local playing = inGamePlayers()

	for _, player in playing do
		local root = getLiveRoot(player)
		if not root then
			continue
		end
		for _, model in lettuceFolder:GetChildren() do
			local hitbox = model:IsA("Model") and (model.PrimaryPart or model:FindFirstChild("Hitbox"))
			if hitbox and (hitbox.Position - root.Position).Magnitude <= PICKUP_RANGE then
				collect(model, player)
			end
		end
		if gameState:GetAttribute("ExitOpen") and not player:GetAttribute("Escaped") and isInside(escapeZone, root.Position) then
			escape(player)
		end
	end

	if gameState:GetAttribute("RoundState") == "Playing" then
		local everyoneOut = #playing > 0
		for _, player in playing do
			if not player:GetAttribute("Escaped") then
				everyoneOut = false
			end
		end
		-- reset when everyone playing has escaped, or when the last player leaves mid-round
		local abandoned = #playing == 0 and gameState:GetAttribute("LettuceCollected") > 0
		if everyoneOut or abandoned then
			beginEnding()
		end
	end

	task.wait(CHECK_INTERVAL)
end
