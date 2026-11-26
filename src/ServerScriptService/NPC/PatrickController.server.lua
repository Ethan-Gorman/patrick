--[[
	PatrickController
	Gives a PatrickAI brain to every model tagged "Patrick" that is in Workspace.

	The template in ServerStorage.NPCs.Patrick is tagged too, but is ignored until
	something clones it into Workspace - so later round logic can just do
	`ServerStorage.NPCs.Patrick:Clone().Parent = workspace.NPCs` and he'll come alive.
]]

local CollectionService = game:GetService("CollectionService")

local PatrickAI = require(script.Parent.PatrickAI)

local TAG = "Patrick"
local brains = {}

local function attach(model: Instance)
	if brains[model] or not model:IsA("Model") or not model:IsDescendantOf(workspace) then
		return
	end
	local brain = PatrickAI.new(model)
	brains[model] = brain
	brain:Start()
end

local function detach(model: Instance)
	local brain = brains[model]
	if brain then
		brain:Destroy()
		brains[model] = nil
	end
end

-- Waypoint markers are visible in Studio for editing, hidden while playing
local waypoints = workspace:FindFirstChild("Waypoints")
if waypoints then
	for _, part in waypoints:GetDescendants() do
		if part:IsA("BasePart") then
			part.Transparency = 1
		end
	end
end

for _, model in CollectionService:GetTagged(TAG) do
	task.spawn(attach, model)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(attach)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(detach)
