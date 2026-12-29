--!strict
-- ReplicatedStorage.BarIcons (place "Lobby"): the pictures of the square buttons at the top of the screen.
--   BarIcons.draw(parent, "Wheel", position, size)   -- size in pixels of the screen
-- EQUIPPED and UPGRADES take pictures of the game (GameIcons); SHOP and the wheel are pixel art out of frames, so nothing is uploaded.
local GameIcons = require(script.Parent:WaitForChild("GameIcons")) :: any

local GAME: { [string]: string } = { Equipped = "Scythe", Upgrades = "Damage" }
local COLORS: { [string]: Color3 } = {
	["#"] = Color3.fromRGB(20, 18, 24),
	r = Color3.fromRGB(196, 44, 50), R = Color3.fromRGB(232, 84, 78), b = Color3.fromRGB(47, 95, 184), B = Color3.fromRGB(92, 140, 222),
	c = Color3.fromRGB(244, 230, 192), C = Color3.fromRGB(214, 194, 148), g = Color3.fromRGB(240, 190, 56), G = Color3.fromRGB(255, 226, 120),
	o = Color3.fromRGB(198, 134, 34), w = Color3.fromRGB(134, 78, 40), W = Color3.fromRGB(170, 106, 58), d = Color3.fromRGB(86, 48, 26),
	s = Color3.fromRGB(196, 206, 222), e = Color3.fromRGB(74, 184, 92),
}
local PIXELS: { [string]: { string } } = {
	Shop = {
		"........................",
		"..####################..",
		".#RRRrcccCBBBbcccCRRRr#.",
		".#RRrrcccCBBbbcccCRRrr#.",
		"#RRRrccccCBBBbccccCRRRr#",
		"#RRrrccccCBBbbccccCRRrr#",
		"#RRrrccccCBBbbccccCRRrr#",
		"#RrrrcccCCBbbbcccCCRrrr#",
		"#RrrrcccCCBbbbcccCCRrrr#",
		"#rrrr#cCCC#bbb#cCCC#rrr#",
		".####.####.###.####.###.",
		"..#W#..............#w#..",
		"..#W#...##....###..#w#..",
		"..#W#..#ss#..#GGg#.#w#..",
		"..#W#..#ee#.#Ggggo##w#..",
		"..#W#.#eeee##Gggo#.#w#..",
		"..#W#.#eeee#.#go#..#w#..",
		".######################.",
		".#WWWWWWWWWWWWWWWWWWWw#.",
		".######################.",
		"..#WwwwwdWwwwwdWwwwwd#..",
		"..#WwwwwdWwwwwdWwwwwd#..",
		"..#WwwwwdWwwwwdWwwwwd#..",
		"..####################..",
	},
	Wheel = {
		"........#######.........",
		"........#RRrrr##........",
		"......##W#Rrr#WW##......",
		".....#WWW#Rrr#WWWW#.....",
		"....#WWWW##r###WWWW#....",
		"...#WGW#gr#r#rrc#WGW#...",
		"..#WWW#gggr#rrccc#WWW#..",
		"..#WW#ggggrrrrcccc#WW#..",
		".#WW#gggggrrrrccccc#WW#.",
		".#WW#ggggggrrcccccc#WW#.",
		".#WWbbbggg####cccbbbWW#.",
		"#WW#bbbbb#GGGG#bbbbb#WW#",
		"#WG#bbbbb#gggg#bbbbb#Gw#",
		"#WW#bbbbb#gggg#bbbbb#ww#",
		".#WWbbbccc####cccbbbww#.",
		".#WW#ccccccrrcccccc#ww#.",
		".#WW#cccccrrrrccccc#ww#.",
		"..#WW#ccccrrrrcccc#ww#..",
		"..#WWW#cccrrrrccc#www#..",
		"...#WGw#crrrrrrc#wGw#...",
		"....#Wwww######wwww#....",
		".....#wwwwwwwwwwww#.....",
		"......##wwwwGwww##......",
		"........########........",
	},
}

-- one frame for every rectangle of one color; it reaches a little into the next pixels, or thin gaps would show on some screens
local function pixels(icon: Frame, rows: { string })
	local across, down = #rows[1], #rows
	local used: { [number]: boolean } = {}
	local function color(x: number, y: number): string
		return if x < across and y < down and not used[y * across + x] then string.sub(rows[y + 1], x + 1, x + 1) else ""
	end
	for y = 0, down - 1 do
		for x = 0, across - 1 do
			local c = color(x, y)
			if c == "." or c == "" then
				continue
			end
			local wide, tall = 1, 1
			while color(x + wide, y) == c do
				wide += 1
			end
			local function same(row: number): boolean
				for i = 0, wide - 1 do
					if color(x + i, row) ~= c then
						return false
					end
				end
				return true
			end
			while same(y + tall) do
				tall += 1
			end
			for j = 0, tall - 1 do
				for i = 0, wide - 1 do
					used[(y + j) * across + x + i] = true
				end
			end
			local f = Instance.new("Frame")
			f.BorderSizePixel = 0
			f.BackgroundColor3 = COLORS[c]
			f.Position = UDim2.fromScale(x / across, y / down)
			f.Size = UDim2.fromScale((wide + 0.25) / across, (tall + 0.25) / down)
			f.ZIndex = 3
			f.Parent = icon
		end
	end
end

local BarIcons = {}
function BarIcons.draw(parent: Instance, name: string, position: UDim2, size: number): GuiObject
	local icon: GuiObject
	if GAME[name] then
		local image = Instance.new("ImageLabel")
		GameIcons.apply(image, GAME[name])
		icon = image
	else
		local frame = Instance.new("Frame")
		pixels(frame, PIXELS[name])
		icon = frame
	end
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Position = position
	icon.Size = UDim2.fromOffset(size, size)
	icon.ZIndex = 3
	icon.Parent = parent
	return icon
end

return BarIcons
