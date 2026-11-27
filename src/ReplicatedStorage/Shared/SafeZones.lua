--[[
	SafeZones
	Shared by the server (Patrick ignores players inside) and the client ("SAFE" indicator).
	A safe zone is any BasePart tagged "SafeZone" (the invisible Volume parts MazeBuilder makes).
]]

local CollectionService = game:GetService("CollectionService")

local TAG = "SafeZone"

local SafeZones = {}

function SafeZones.Contains(position: Vector3): boolean
	for _, volume in CollectionService:GetTagged(TAG) do
		if volume:IsA("BasePart") then
			local localPos = volume.CFrame:PointToObjectSpace(position)
			local half = volume.Size / 2
			if math.abs(localPos.X) <= half.X and math.abs(localPos.Y) <= half.Y and math.abs(localPos.Z) <= half.Z then
				return true
			end
		end
	end
	return false
end

return SafeZones
