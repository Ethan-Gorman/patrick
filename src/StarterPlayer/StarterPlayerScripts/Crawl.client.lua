--[[
	Crawl (client-side)
	Press C / Left Ctrl (gamepad B, mobile "Crawl" button) to toggle crawling.
	The server does the actual shrinking (MovementService); this script handles input,
	turns off jumping while crawling, and shows hints:
	  - "Press C to crawl" near a crawl vent
	  - "No room to stand up" if you try to stand inside one
]]

local Players = game:GetService("Players")
local ContextActionService = game:GetService("ContextActionService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SetCrawl = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SetCrawl")

local player = Players.LocalPlayer
local HINT_RANGE = 9 -- studs from a crawl vent to show the hint

local function isCrawling(): boolean
	return player:GetAttribute("Crawling") == true
end

-- Input ----------------------------------------------------------------------

local function onCrawlInput(_, state: Enum.UserInputState)
	if state == Enum.UserInputState.Begin then
		SetCrawl:FireServer(not isCrawling())
	end
	return Enum.ContextActionResult.Sink
end
ContextActionService:BindAction("Crawl", onCrawlInput, true, Enum.KeyCode.C, Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonB)
ContextActionService:SetTitle("Crawl", "Crawl")

-- No jumping while crawling ---------------------------------------------------

local function applyJump()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, not isCrawling())
	end
end
player:GetAttributeChangedSignal("Crawling"):Connect(applyJump)
player.CharacterAdded:Connect(function(character)
	character:WaitForChild("Humanoid")
	applyJump()
end)

-- Hint label -------------------------------------------------------------------

local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local hint = Instance.new("TextLabel")
hint.Name = "CrawlHint"
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -84)
hint.Size = UDim2.fromOffset(320, 24)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.GothamBold
hint.TextSize = 18
hint.TextColor3 = Color3.fromRGB(230, 230, 230)
hint.TextStrokeTransparency = 0.4
hint.Visible = false
hint.Parent = hud

local function nearCrawlSpace(position: Vector3): boolean
	for _, volume in CollectionService:GetTagged("CrawlSpace") do
		if volume:IsA("BasePart") and (volume.Position - position).Magnitude <= HINT_RANGE then
			return true
		end
	end
	return false
end

task.spawn(function()
	while true do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local blockedAt = player:GetAttribute("CrawlBlocked")
		if blockedAt and os.clock() - blockedAt < 1.5 then
			hint.Text = "No room to stand up here"
			hint.Visible = true
		elseif root and not isCrawling() and nearCrawlSpace(root.Position) then
			hint.Text = "Press C to crawl through"
			hint.Visible = true
		else
			hint.Visible = false
		end
		task.wait(0.2)
	end
end)
