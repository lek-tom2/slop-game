--!strict
-- ReplicatedStorage.SilverIcon (in the lobby and in the game): the icon of silver, the premium currency: the same coin as the gold
-- one in PasekHUD (moneta), only silver, as the owner wanted. Pixel art out of frames, no pictures.
-- In the code and in the saved profile silver is called gems (Profile.gems, the attribute Gems): the format is older than the name.
--   SilverIcon.draw(parent, x, y, pixel, zIndex) -- pixel = size of one pixel; the icon is WIDTH x HEIGHT of them
local SilverIcon = { WIDTH = 12, HEIGHT = 12 }

local COLORS: { [string]: Color3 } = {
	["#"] = Color3.fromRGB(20, 18, 24),
	L = Color3.fromRGB(250, 252, 255),
	Y = Color3.fromRGB(196, 206, 222),
	O = Color3.fromRGB(122, 136, 162),
}
local PICTURE = {
	"...######...",
	".##LLLLYY##.",
	".#LYYYYYYO#.",
	"#LYYOOOOYYO#",
	"#LYOOYYYYYO#",
	"#LYOOYYYYYO#",
	"#LYOOYYYYYO#",
	"#LYOOYYYYYO#",
	"#YYYOOOOYYO#",
	".#YYYYYYYO#.",
	".##OOOOOO##.",
	"...######...",
}

function SilverIcon.draw(parent: Instance, x: number, y: number, pixel: number, zIndex: number?): Frame
	-- the dark outline is the background of three boxes, the rest are rows of pixels of one color
	local icon = Instance.new("Frame")
	icon.Name = "Silver"
	icon.BackgroundTransparency = 1
	icon.BorderSizePixel = 0
	icon.Position = UDim2.fromOffset(x, y)
	icon.Size = UDim2.fromOffset(SilverIcon.WIDTH * pixel, SilverIcon.HEIGHT * pixel)
	icon.ZIndex = zIndex or 3
	icon.Parent = parent
	local function block(color: string, column: number, row: number, wide: number, tall: number, z: number)
		local f = Instance.new("Frame")
		f.Name = "Pixels"
		f.BorderSizePixel = 0
		f.BackgroundColor3 = COLORS[color]
		f.Position = UDim2.fromOffset(column * pixel, row * pixel)
		f.Size = UDim2.fromOffset(wide * pixel, tall * pixel)
		f.ZIndex = z
		f.Parent = icon
	end
	block("#", 3, 0, 6, 12, icon.ZIndex)
	block("#", 1, 1, 10, 10, icon.ZIndex)
	block("#", 0, 3, 12, 6, icon.ZIndex)
	for row, line in PICTURE do
		local from = 1
		while from <= #line do
			local color, to = string.sub(line, from, from), from
			while to < #line and string.sub(line, to + 1, to + 1) == color do
				to += 1
			end
			if color ~= "#" and color ~= "." then
				block(color, from - 1, row - 1, to - from + 1, 1, icon.ZIndex + 1)
			end
			from = to + 1
		end
	end
	return icon
end

return SilverIcon
