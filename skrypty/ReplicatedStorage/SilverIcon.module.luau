--!strict
-- ReplicatedStorage.SilverIcon (in the lobby and in the game): the icon of silver, the premium currency: three silver bars. Pixel art
-- out of frames, no pictures. Bars, not a coin, so that nobody takes it for the gold of a run.
-- In the code and in the saved profile silver is called gems (Profile.gems, the attribute Gems): the format is older than the name.
--   SilverIcon.draw(parent, x, y, pixel, zIndex) -- pixel = size of one pixel; the icon is WIDTH x HEIGHT of them
local SilverIcon = { WIDTH = 16, HEIGHT = 13 }

local COLORS: { [string]: Color3 } = {
	["#"] = Color3.fromRGB(20, 18, 24),
	W = Color3.fromRGB(255, 255, 255),
	L = Color3.fromRGB(217, 226, 240),
	M = Color3.fromRGB(169, 182, 204),
	D = Color3.fromRGB(116, 130, 156),
}
local PICTURE = {
	"...##########...",
	"...#WWWWWWLL#...",
	"...#WLLLLLLM#...",
	"...##########...",
	"...#LMMMMMMD#...",
	"...#MMMMMMDD#...",
	"################",
	"#WWWWLL##WWWWLL#",
	"#WLLLLM##WLLLLM#",
	"################",
	"#LMMMMD##LMMMMD#",
	"#MMMMDD##MMMMDD#",
	"################",
}

function SilverIcon.draw(parent: Instance, x: number, y: number, pixel: number, zIndex: number?): Frame
	-- the dark outline is the background of two boxes, the rest are rows of pixels of one color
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
	block("#", 3, 0, 10, 7, icon.ZIndex)
	block("#", 0, 6, 16, 7, icon.ZIndex)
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
