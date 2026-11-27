--[[
	MazeNav
	Long-distance navigation using the maze layout itself (ServerStorage.Maze.MazeLayout).

	Why: Roblox pathfinding gives up after ~100 ms of searching, and routes across this
	winding, furniture-filled maze take longer than that - so anything more than a few cells
	away came back "NoPath". Here we route cell-to-cell through the maze's open passages
	(a tiny breadth-first search over 323 cells) and walk through cell centres. Moving between
	the centres of two connected cells is always a straight, clear line.

	Safe rooms are never routed into. Shortcuts (vents/gaps) aren't passages in the layout,
	so Patrick never uses them.
]]

local ServerStorage = game:GetService("ServerStorage")

local Layout = require(ServerStorage:WaitForChild("Maze"):WaitForChild("MazeLayout"))

local COLS, ROWS = Layout.Cols, Layout.Rows
local CELL = Layout.CellSize or 12
local ORIGIN_X, ORIGIN_Z = -COLS * CELL / 2, 0

local function hasWall(row: string, index0: number): boolean
	return row:sub(index0 + 1, index0 + 1) == "1"
end

local function key(i: number, j: number): number
	return j * COLS + i
end

-- Cells Patrick must never enter
local forbidden = {}
for _, c in Layout.SafeRooms do
	forbidden[key(c[1], c[2])] = true
end

-- Precompute each cell's open neighbours
local neighbours = {}
for j = 0, ROWS - 1 do
	for i = 0, COLS - 1 do
		local list = {}
		if j > 0 and not hasWall(Layout.H[j + 1], i) then table.insert(list, { i, j - 1 }) end
		if j < ROWS - 1 and not hasWall(Layout.H[j + 2], i) then table.insert(list, { i, j + 1 }) end
		if i > 0 and not hasWall(Layout.V[j + 1], i) then table.insert(list, { i - 1, j }) end
		if i < COLS - 1 and not hasWall(Layout.V[j + 1], i + 1) then table.insert(list, { i + 1, j }) end
		neighbours[key(i, j)] = list
	end
end

local MazeNav = {}

-- Which cell a world position is in, or nil if it's outside the maze
function MazeNav.CellOf(position: Vector3): (number?, number?)
	local i = math.floor((position.X - ORIGIN_X) / CELL)
	local j = math.floor((position.Z - ORIGIN_Z) / CELL)
	if i < 0 or i >= COLS or j < 0 or j >= ROWS then
		return nil, nil
	end
	return i, j
end

function MazeNav.CellCenter(i: number, j: number, y: number): Vector3
	return Vector3.new(ORIGIN_X + (i + 0.5) * CELL, y, ORIGIN_Z + (j + 0.5) * CELL)
end

-- Route from `from` to `to` through the maze: a list of cell centres ending at `to`.
-- Returns nil if either end is outside the maze, the goal is in a safe room, or no route exists.
function MazeNav.Route(from: Vector3, to: Vector3): { Vector3 }?
	local si, sj = MazeNav.CellOf(from)
	local gi, gj = MazeNav.CellOf(to)
	if not si or not gi then
		return nil
	end
	local startKey, goalKey = key(si, sj), key(gi, gj)
	if forbidden[goalKey] then
		return nil
	end

	-- breadth-first search over cells
	local previous = { [startKey] = startKey }
	local queue, head = { { si, sj } }, 1
	while head <= #queue do
		local c = queue[head]
		head += 1
		if key(c[1], c[2]) == goalKey then
			break
		end
		for _, n in neighbours[key(c[1], c[2])] do
			local nk = key(n[1], n[2])
			if previous[nk] == nil and not forbidden[nk] then
				previous[nk] = key(c[1], c[2])
				table.insert(queue, n)
			end
		end
	end
	if previous[goalKey] == nil then
		return nil
	end

	-- walk back from the goal, collecting cell centres
	local cells = {}
	local k = goalKey
	while k ~= startKey do
		table.insert(cells, 1, k)
		k = previous[k]
	end
	local route = {}
	-- if we're not in the middle of our own cell, head to its centre first so we
	-- don't cut a corner into a wall
	local ownCenter = MazeNav.CellCenter(si, sj, from.Y)
	if #cells > 0 and (Vector3.new(from.X, 0, from.Z) - Vector3.new(ownCenter.X, 0, ownCenter.Z)).Magnitude > 2 then
		table.insert(route, ownCenter)
	end
	for index, ck in cells do
		if index < #cells then -- the goal cell's centre is replaced by the exact goal
			table.insert(route, MazeNav.CellCenter(ck % COLS, ck // COLS, from.Y))
		end
	end
	-- enter the goal cell through its centre too, then go to the exact spot
	if #cells > 0 then
		table.insert(route, MazeNav.CellCenter(gi, gj, from.Y))
	end
	table.insert(route, to)
	return route
end

return MazeNav
