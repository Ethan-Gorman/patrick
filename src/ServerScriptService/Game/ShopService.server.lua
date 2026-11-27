--[[
	ShopService
	Handles Robux purchases (items are listed in ReplicatedStorage.Config.ShopConfig).

	  Game passes  SpeedCoil, Flashlight, BunnyEars. Ownership is checked when you join (and when
	               you buy one mid-game) and stored as the player attribute Owns_<Key>.
	               Tools/cosmetics are handed out every time your character spawns.
	  Products     PatrickScare, CarrotBait, EnergyDrink, LettuceRadar, LuckyCarrot. Granted in
	               MarketplaceService.ProcessReceipt.

	Studio testing: while an item's Id is 0, Remotes.ShopTestGrant gives it for free - but only
	inside Studio, so it can never be abused in the live game.
]]

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage.Config.ShopConfig)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Announce = Remotes:WaitForChild("Announce")
local Jumpscare = Remotes:WaitForChild("Jumpscare")
local ShopTestGrant = Remotes:WaitForChild("ShopTestGrant")

local itemsByKey, productById, passById = {}, {}, {}
for _, item in Config.Items do
	itemsByKey[item.Key] = item
	if item.Id ~= 0 then
		if item.Kind == "Product" then
			productById[item.Id] = item
		else
			passById[item.Id] = item
		end
	end
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function announceAll(text: string, color: Color3?)
	Announce:FireAllClients(text, color)
end

local function livePatricks()
	local list = {}
	for _, model in CollectionService:GetTagged("Patrick") do
		if model:IsA("Model") and model:IsDescendantOf(workspace) then
			table.insert(list, model)
		end
	end
	return list
end

---------------------------------------------------------------------------
-- Game pass items: tools and cosmetics
---------------------------------------------------------------------------

local function makeSpeedCoil(player: Player): Tool
	local tool = Instance.new("Tool")
	tool.Name = "Speed Coil"
	tool.ToolTip = "Run 25% faster while held"
	tool.CanBeDropped = false
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.9, 1.4, 0.9)
	handle.Color = Color3.fromRGB(40, 200, 255)
	handle.Material = Enum.Material.Neon
	handle.CanCollide = false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Cylinder
	mesh.Parent = handle
	handle.Parent = tool
	for k = 0, 3 do
		local ring = Instance.new("Part")
		ring.Name = "Ring"
		ring.Size = Vector3.new(0.12, 1.1, 1.1)
		ring.Color = Color3.fromRGB(230, 230, 240)
		ring.Material = Enum.Material.Metal
		ring.Shape = Enum.PartType.Cylinder
		ring.CanCollide = false
		ring.Massless = true
		ring.CFrame = handle.CFrame * CFrame.new(0, -0.5 + k * 0.33, 0) * CFrame.Angles(0, 0, math.rad(90))
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = ring
		weld.Parent = ring
		ring.Parent = tool
	end
	tool.Equipped:Connect(function()
		player:SetAttribute("SpeedMultiplier", Config.SpeedCoilMultiplier) -- read by the Sprint script
	end)
	tool.Unequipped:Connect(function()
		player:SetAttribute("SpeedMultiplier", 1)
	end)
	return tool
end

local function makeFlashlight(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "Flashlight"
	tool.ToolTip = "Light the way"
	tool.CanBeDropped = false
	-- hold it pointing forward
	tool.Grip = CFrame.new(0, 0, -0.4) * CFrame.Angles(math.rad(-90), 0, 0)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 1.4, 0.4)
	handle.Color = Color3.fromRGB(25, 25, 28)
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.Parent = tool
	local beam = Instance.new("SpotLight")
	beam.Name = "Beam"
	beam.Face = Enum.NormalId.Bottom -- with this Grip, the handle's bottom end points forward
	beam.Range = 45
	beam.Angle = 50
	beam.Brightness = 3
	beam.Color = Color3.fromRGB(255, 244, 220)
	beam.Shadows = true
	beam.Parent = handle
	return tool
end

local function giveBunnyEars(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or character:FindFirstChild("BunnyEars") then
		return
	end
	local accessory = Instance.new("Accessory")
	accessory.Name = "BunnyEars"
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1, 0.2, 0.6)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = accessory
	local attachment = Instance.new("Attachment")
	attachment.Name = "HatAttachment"
	attachment.Position = Vector3.new(0, -0.1, 0)
	attachment.Parent = handle
	for _, side in { -1, 1 } do
		for _, inner in { false, true } do
			local ear = Instance.new("Part")
			ear.Name = inner and "InnerEar" or "Ear"
			ear.Size = inner and Vector3.new(0.22, 1.3, 0.06) or Vector3.new(0.38, 1.6, 0.22)
			ear.Color = inner and Color3.fromRGB(230, 150, 160) or Color3.fromRGB(110, 90, 75)
			ear.Material = inner and Enum.Material.SmoothPlastic or Enum.Material.Fabric
			ear.CanCollide = false
			ear.Massless = true
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = ear
			ear.CFrame = handle.CFrame * CFrame.new(side * 0.3, 0.85, inner and -0.12 or 0) * CFrame.Angles(0, 0, math.rad(-12 * side))
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = ear
			weld.Parent = ear
			ear.Parent = accessory
		end
	end
	humanoid:AddAccessory(accessory)
end

local function owns(player: Player, key: string): boolean
	return player:GetAttribute("Owns_" .. key) == true
end

-- Give pass items to the current character (safe to call repeatedly)
local function applyPasses(player: Player)
	local character = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not character or not backpack then
		return
	end
	local function hasTool(name: string)
		return backpack:FindFirstChild(name) or character:FindFirstChild(name)
	end
	if owns(player, "SpeedCoil") and not hasTool("Speed Coil") then
		makeSpeedCoil(player).Parent = backpack
	end
	if owns(player, "Flashlight") and not hasTool("Flashlight") then
		makeFlashlight().Parent = backpack
	end
	if owns(player, "BunnyEars") then
		giveBunnyEars(character)
	end
end

local function setOwned(player: Player, key: string)
	player:SetAttribute("Owns_" .. key, true)
	applyPasses(player)
end

---------------------------------------------------------------------------
-- Product effects
---------------------------------------------------------------------------

local scareQueue = {} -- players waiting for their scare (server-wide cooldown)
local nextScareAt = 0

local function runPatrickScare(buyer: Player)
	local patrick = livePatricks()[1]
	local scared = 0
	for _, victim in Players:GetPlayers() do
		if victim ~= buyer and not victim:GetAttribute("Caught") then
			Jumpscare:FireClient(victim, patrick, true) -- true = prank: scare only, no death
			scared += 1
		end
	end
	task.delay(1.5, function()
		announceAll("\u{1F631} " .. buyer.DisplayName .. " unleashed Patrick on everyone!", Color3.fromRGB(255, 90, 90))
	end)
	print(string.format("[Shop] %s's Patrick Scare hit %d player(s)", buyer.Name, scared))
end

task.spawn(function()
	while true do
		if #scareQueue > 0 and now() >= nextScareAt then
			local buyer = table.remove(scareQueue, 1)
			if buyer.Parent then
				runPatrickScare(buyer)
				nextScareAt = now() + Config.PatrickScareCooldown
			end
		end
		task.wait(0.5)
	end
end)

local function carrotBait(buyer: Player)
	local untilTime = now() + Config.CarrotBaitSeconds
	for _, patrick in livePatricks() do
		patrick:SetAttribute("DistractedUntil", untilTime) -- PatrickAI stops while this is in the future
		local root = patrick.PrimaryPart
		if root then
			-- a carrot on the floor in front of him
			local carrot = Instance.new("Part")
			carrot.Name = "Carrot"
			carrot.Anchored = true
			carrot.CanCollide = false
			carrot.CanQuery = false
			carrot.Size = Vector3.new(0.6, 2.2, 0.6)
			carrot.Color = Color3.fromRGB(255, 130, 30)
			carrot.Material = Enum.Material.SmoothPlastic
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = carrot
			local pos = root.Position + root.CFrame.LookVector * 2.5
			carrot.CFrame = CFrame.new(pos.X, 0.4, pos.Z) * CFrame.Angles(0, 0, math.rad(80))
			carrot.Parent = workspace
			Debris:AddItem(carrot, Config.CarrotBaitSeconds)
		end
	end
	announceAll("\u{1F955} " .. buyer.DisplayName .. " threw a carrot! Patrick is distracted for " .. Config.CarrotBaitSeconds .. "s", Color3.fromRGB(255, 170, 80))
end

local GRANTS = {
	PatrickScare = function(player)
		table.insert(scareQueue, player)
		if now() < nextScareAt then
			Announce:FireClient(player, string.format("Patrick Scare queued - goes off in %ds", math.ceil(nextScareAt - now())))
		else
			Announce:FireClient(player, "\u{1F631} Unleashing Patrick on everyone...")
		end
	end,
	CarrotBait = carrotBait,
	EnergyDrink = function(player)
		local from = math.max(now(), player:GetAttribute("UnlimitedStaminaUntil") or 0)
		player:SetAttribute("UnlimitedStaminaUntil", from + Config.EnergyDrinkSeconds) -- read by Sprint
		Announce:FireClient(player, "\u{26A1} Unlimited stamina!", Color3.fromRGB(255, 230, 90))
	end,
	LettuceRadar = function(player)
		local from = math.max(now(), player:GetAttribute("RadarUntil") or 0)
		player:SetAttribute("RadarUntil", from + Config.RadarSeconds) -- read by the Shop client script
		Announce:FireClient(player, "\u{1F4E1} Lettuce radar on!", Color3.fromRGB(150, 255, 140))
	end,
	LuckyCarrot = function(player)
		player:SetAttribute("ExtraLives", (player:GetAttribute("ExtraLives") or 0) + 1) -- used by PatrickAI
		Announce:FireClient(player, "\u{1F340} Lucky Carrot ready - Patrick's next catch won't count", Color3.fromRGB(140, 255, 160))
	end,
}

local function grantProduct(player: Player, key: string)
	local grant = GRANTS[key]
	assert(grant, "no grant for " .. key)
	grant(player)
	print("[Shop] " .. player.Name .. " got " .. key)
end

---------------------------------------------------------------------------
-- Roblox purchase handling
---------------------------------------------------------------------------

local processed = {} -- PurchaseId -> true, so a retried receipt is never granted twice

MarketplaceService.ProcessReceipt = function(receipt)
	if processed[receipt.PurchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local item = productById[receipt.ProductId]
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not item or not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox will retry later
	end
	local ok, err = pcall(grantProduct, player, item.Key)
	if not ok then
		warn("[Shop] grant failed: " .. tostring(err))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	processed[receipt.PurchaseId] = true
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	local item = passById[passId]
	if purchased and item then
		setOwned(player, item.Key)
		Announce:FireClient(player, item.Icon .. " " .. item.Name .. " unlocked!", Color3.fromRGB(140, 255, 160))
	end
end)

-- Studio-only free test grants (never works in the live game)
ShopTestGrant.OnServerEvent:Connect(function(player: Player, key: any)
	local item = typeof(key) == "string" and itemsByKey[key]
	if not RunService:IsStudio() or not item or item.Id ~= 0 then
		return
	end
	if item.Kind == "GamePass" then
		setOwned(player, item.Key)
		Announce:FireClient(player, "[Studio test] " .. item.Name .. " unlocked")
	else
		grantProduct(player, item.Key)
	end
end)

---------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------

local function onPlayerAdded(player: Player)
	player:SetAttribute("SpeedMultiplier", 1)
	for id, item in passById do
		local ok, result = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
		if ok and result then
			player:SetAttribute("Owns_" .. item.Key, true)
		end
	end
	player.CharacterAdded:Connect(function(character)
		player:SetAttribute("SpeedMultiplier", 1)
		character:WaitForChild("Humanoid")
		task.defer(applyPasses, player)
	end)
	if player.Character then
		task.defer(applyPasses, player)
	end
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
