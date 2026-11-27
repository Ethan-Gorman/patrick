--[[
	MazeLayout
	The maze from the design image, as data. Cells are (column, row) from the top-left, 0-based.
	H[j+1] = horizontal walls on grid line j (top edge of row j), one char per column ("1" = wall).
	V[j+1] = vertical walls in row j, one char per grid line from the left edge ("1" = wall).

	Edit the spot lists below and re-run MazeBuilder to move lettuce, safe rooms or patrol points.
]]
return {
	Cols = 17,
	Rows = 19,
	CellSize = 12, -- studs per cell; the maze's top-left corner is at x = -Cols*CellSize/2, z = 0
	H = {
		"11111111011111111",
		"01011110100000000",
		"00100001111100010",
		"00010011000010001",
		"01000100111001010",
		"00100011000010000",
		"01111110100001000",
		"10010001110000110",
		"00101100001000010",
		"00010110110101101",
		"00001101001111010",
		"11110110101010011",
		"01111000110101100",
		"00100101101010011",
		"01110000011000000",
		"11011011100000110",
		"00110100110101001",
		"01100000001110010",
		"00001111110111101",
		"11111111011111111",
	},
	V = {
		"100000010011000001",
		"110100101010111111",
		"111011100101011101",
		"111111101010101101",
		"110110110101101111",
		"101001001011101111",
		"101001010011101011",
		"111010100101111011",
		"111010011010110101",
		"111110010100101011",
		"101010010101001001",
		"100001011010010101",
		"110100110010101011",
		"110011101010111101",
		"100101010101111011",
		"101001001010110101",
		"110011110101001001",
		"101101011010001101",
		"110100000100000001",
	},
	Start = { 8, 0 }, -- entrance gap in the top wall
	Exit = { 8, 18 }, -- exit door in the bottom wall
	Lettuce = { { 1, 3 }, { 15, 7 }, { 2, 17 }, { 12, 13 } },
	SafeRooms = { { 0, 7 }, { 15, 4 }, { 10, 10 }, { 5, 16 }, { 14, 17 } }, -- must be dead ends
	Waypoints = {
		{ 2, 0 }, { 15, 18 }, { 0, 17 }, { 15, 0 }, { 10, 9 }, { 7, 16 }, { 0, 5 },
		{ 4, 12 }, { 11, 3 }, { 6, 7 }, { 11, 13 }, { 14, 10 }, { 4, 4 }, { 10, 18 },
	},
	PatrickSpawn = { 6, 7 },

	-- Shortcuts through walls that only players can use. { column, row, side }: side "E" is the
	-- wall on the cell's east (+X) side, "S" the wall on its south (+Z) side. Must be a real wall.
	CrawlHoles = { { 6, 0, "E" }, { 0, 10, "S" }, { 8, 10, "S" }, { 10, 4, "E" }, { 12, 14, "E" }, { 4, 11, "E" } }, -- crawl (C) through
	ClimbGaps = { { 9, 17, "S" }, { 14, 8, "E" }, { 4, 5, "S" }, { 4, 14, "S" }, { 10, 7, "S" } }, -- climb through (prompt)
}
