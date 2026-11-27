--[[
	Shop (client)
	- The SHOP window (button top-left, the main menu's SHOP button, or press B): every item in
	  ReplicatedStorage.Config.ShopConfig with its real Robux price, and Buy / Owned buttons.
	  In Studio, items that don't have an ID yet can be tried for free (TEST button).
	  In the live game, items without an ID are hidden.
	- Active effects readout next to the lettuce counter (Energy Drink, Radar, Lucky Carrots).
	- Lettuce Radar: highlights every lettuce through the walls while it's active.
]]

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Config.ShopConfig)
local Sfx = require(ReplicatedStorage.Shared.Sfx)
local ShopTestGrant = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ShopTestGrant")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local IS_STUDIO = RunService:IsStudio()

local RED = Color3.fromRGB(200, 25, 25)
local TEXT = Color3.fromRGB(230, 225, 215)
local PANEL = Color3.fromRGB(14, 12, 14)
local GREEN = Color3.fromRGB(40, 140, 70)

local function make(class: string, props: { [string]: any }, parent: Instance?)
	local inst = Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local gui = make("ScreenGui", { Name = "Shop", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 60, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)

-- Open button (shown in-game, next to MENU)
local openButton = make("TextButton", {
	Name = "ShopButton", Position = UDim2.fromOffset(16, 106), Size = UDim2.fromOffset(92, 34), BackgroundColor3 = Color3.fromRGB(60, 40, 10),
	BackgroundTransparency = 0.2, Font = Enum.Font.GothamBlack, Text = "SHOP (B)", TextColor3 = Color3.fromRGB(255, 210, 90), TextSize = 15, Visible = false,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, openButton)

-- Window
local panel = make("Frame", {
	Name = "Panel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(640, 500),
	BackgroundColor3 = PANEL, BackgroundTransparency = 0.04, Visible = false,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 12) }, panel)
make("UIStroke", { Color = Color3.fromRGB(255, 190, 60), Thickness = 2, Transparency = 0.2 }, panel)
make("UISizeConstraint", { MaxSize = Vector2.new(640, 500) }, panel)
make("TextLabel", {
	Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Font = Enum.Font.Creepster,
	Text = "SHOP", TextColor3 = Color3.fromRGB(255, 190, 60), TextSize = 44,
}, panel)
local close = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Color3.fromRGB(50, 30, 30),
	Font = Enum.Font.GothamBlack, Text = "X", TextColor3 = TEXT, TextSize = 20,
}, panel)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, close)

local list = make("ScrollingFrame", {
	Position = UDim2.fromOffset(16, 66), Size = UDim2.new(1, -32, 1, IS_STUDIO and -108 or -82), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
}, panel)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)

if IS_STUDIO then
	make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -32, 0, 18), BackgroundTransparency = 1,
		Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = Color3.fromRGB(170, 165, 150),
		Text = "Studio: items without an ID are free to TEST. Add IDs in ShopConfig after publishing.",
	}, panel)
end

---------------------------------------------------------------------------
-- Item rows
---------------------------------------------------------------------------

local function isOwned(item): boolean
	return item.Kind == "GamePass" and player:GetAttribute("Owns_" .. item.Key) == true
end

local function buy(item)
	if item.Id == 0 then
		if IS_STUDIO then
			ShopTestGrant:FireServer(item.Key)
		end
	elseif item.Kind == "Product" then
		MarketplaceService:PromptProductPurchase(player, item.Id)
	else
		MarketplaceService:PromptGamePassPurchase(player, item.Id)
	end
end

for order, item in Config.Items do
	if item.Id == 0 and not IS_STUDIO then
		continue -- not set up on Roblox yet: hide it in the live game
	end
	local row = make("Frame", { Name = item.Key, LayoutOrder = order, Size = UDim2.new(1, -8, 0, 70), BackgroundColor3 = Color3.fromRGB(28, 24, 26) }, list)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, row)
	make("TextLabel", { Position = UDim2.fromOffset(8, 0), Size = UDim2.fromOffset(56, 70), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, Text = item.Icon, TextSize = 34, TextColor3 = TEXT }, row)
	make("TextLabel", {
		Position = UDim2.fromOffset(70, 8), Size = UDim2.new(1, -230, 0, 24), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack,
		Text = item.Name .. (item.Kind == "GamePass" and "  \u{2022} forever" or ""), TextColor3 = TEXT, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	make("TextLabel", {
		Position = UDim2.fromOffset(70, 32), Size = UDim2.new(1, -230, 0, 32), BackgroundTransparency = 1, Font = Enum.Font.Gotham,
		Text = item.Description, TextColor3 = Color3.fromRGB(180, 175, 165), TextSize = 14, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	}, row)
	local buyButton = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(140, 44), BackgroundColor3 = GREEN,
		Font = Enum.Font.GothamBlack, TextColor3 = Color3.new(1, 1, 1), TextSize = 17, AutoButtonColor = true,
	}, row)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, buyButton)

	local price = item.Price
	local function refresh()
		if isOwned(item) then
			buyButton.Text = "OWNED"
			buyButton.BackgroundColor3 = Color3.fromRGB(60, 60, 64)
			buyButton.Active = false
		elseif item.Id == 0 then
			buyButton.Text = "TEST (R$" .. price .. ")"
			buyButton.BackgroundColor3 = Color3.fromRGB(90, 70, 20)
		else
			buyButton.Text = "BUY  R$" .. price
			buyButton.BackgroundColor3 = GREEN
		end
	end
	refresh()
	player:GetAttributeChangedSignal("Owns_" .. item.Key):Connect(refresh)
	buyButton.Activated:Connect(function()
		if isOwned(item) then
			return
		end
		Sfx.Play("Click")
		buy(item)
	end)

	-- real price from Roblox once the item exists
	if item.Id ~= 0 then
		task.spawn(function()
			local infoType = item.Kind == "Product" and Enum.InfoType.Product or Enum.InfoType.GamePass
			local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, item.Id, infoType)
			if ok and info and info.PriceInRobux then
				price = info.PriceInRobux
				refresh()
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Opening / closing
---------------------------------------------------------------------------

local function setOpen(open: boolean)
	panel.Visible = open
end
openButton.Activated:Connect(function()
	Sfx.Play("Click")
	setOpen(not panel.Visible)
end)
close.Activated:Connect(function()
	Sfx.Play("Click")
	setOpen(false)
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.B then
		setOpen(not panel.Visible)
	end
end)

-- Show the SHOP button whenever the in-game HUD is showing (Menus turns the HUD on/off)
local hud = playerGui:WaitForChild("HUD")
local function syncButton()
	openButton.Visible = hud.Enabled
end
hud:GetPropertyChangedSignal("Enabled"):Connect(syncButton)
syncButton()

---------------------------------------------------------------------------
-- Active effects + Lettuce Radar
---------------------------------------------------------------------------

local effects = make("TextLabel", {
	Name = "Effects", AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0.5, 88, 0, 20), Size = UDim2.fromOffset(260, 30),
	BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextSize = 17, TextColor3 = Color3.fromRGB(255, 230, 120),
	TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.5, Text = "",
}, gui)

local highlights = {} -- lettuce model -> Highlight

while true do
	local now = workspace:GetServerTimeNow()
	local parts = {}
	local stamina = (player:GetAttribute("UnlimitedStaminaUntil") or 0) - now
	local radar = (player:GetAttribute("RadarUntil") or 0) - now
	local lives = player:GetAttribute("ExtraLives") or 0
	if stamina > 0 then
		table.insert(parts, "\u{26A1}" .. math.ceil(stamina) .. "s")
	end
	if radar > 0 then
		table.insert(parts, "\u{1F4E1}" .. math.ceil(radar) .. "s")
	end
	if lives > 0 then
		table.insert(parts, "\u{1F340}x" .. lives)
	end
	effects.Text = table.concat(parts, "   ")
	effects.Visible = hud.Enabled

	-- radar: highlight every lettuce through walls
	local lettuceFolder = workspace:FindFirstChild("Lettuce")
	if radar > 0 and lettuceFolder then
		for _, model in lettuceFolder:GetChildren() do
			if model:IsA("Model") and not highlights[model] then
				highlights[model] = make("Highlight", {
					FillColor = Color3.fromRGB(120, 255, 90), FillTransparency = 0.35, OutlineColor = Color3.new(1, 1, 1),
					DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, Adornee = model,
				}, model)
		end
		end
	else
		for model, highlight in highlights do
			highlight:Destroy()
			highlights[model] = nil
		end
	end
	for model in highlights do
		if not model.Parent then
			highlights[model] = nil -- collected
		end
	end

	task.wait(0.25)
end
