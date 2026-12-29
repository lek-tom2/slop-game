--!strict
-- ReplicatedStorage.BookUi (place "Lobby"): pieces of the open book in which the windows SHOP, UPGRADES and EQUIPPED are drawn (the style
-- the owner chose). Only frames, no pictures. Sizes of letters are the real width of one letter in pixels, not TextSize.
local Piksele = require(script.Parent:WaitForChild("Piksele")) :: any

local rgb = Color3.fromRGB
local Book = {
	PAPER = rgb(236, 220, 178), FIELD = rgb(226, 207, 159), CHOSEN = rgb(255, 244, 210), LINE = rgb(150, 124, 86), SHADE = rgb(200, 176, 128),
	INK = rgb(59, 38, 22), SOFT = rgb(107, 74, 44), PALE = rgb(195, 173, 122), CREAM = rgb(255, 243, 208),
	COVER = rgb(110, 47, 36), DARK = rgb(59, 18, 14), GOLD = rgb(217, 164, 58),
	RED = rgb(179, 50, 58), BLUE = rgb(47, 95, 184), GREEN = rgb(60, 138, 74), OWNED = rgb(60, 122, 52),
	LETTER = 0.55, -- a letter of this font takes so much of its TextSize
}

export type Box = { gui: GuiObject, paint: (color: Color3) -> () }

local function make(class: string, parent: Instance, name: string, position: UDim2, size: UDim2, z: number): any
	local g = Instance.new(class) :: any
	g.Name = name
	g.BorderSizePixel = 0
	g.Position = position
	g.Size = size
	g.ZIndex = z
	g.Parent = parent
	return g
end

-- a box with a square of n pixels cut out of every corner; class = "Frame" or "TextButton"
function Book.box(class: string, parent: Instance, name: string, color: Color3, n: number, position: UDim2, size: UDim2, z: number?): Box
	local gui = make(class, parent, name, position, size, z or 1)
	gui.BackgroundTransparency = 1
	if class == "TextButton" then
		gui.Text = ""
	end
	local wide = Piksele.kostka(gui, color, UDim2.fromOffset(0, n), UDim2.new(1, 0, 1, -2 * n), 1)
	local tall = Piksele.kostka(gui, color, UDim2.fromOffset(n, 0), UDim2.new(1, -2 * n, 1, 0), 1)
	return { gui = gui, paint = function(new)
		wide.BackgroundColor3, tall.BackgroundColor3 = new, new
	end }
end

function Book.label(parent: Instance, name: string, text: string, letter: number, color: Color3, position: UDim2, size: UDim2): TextLabel
	local t = make("TextLabel", parent, name, position, size, 4) :: TextLabel
	t.BackgroundTransparency = 1
	t.FontFace = Piksele.CZCIONKA
	t.Text = text
	t.TextSize = math.round(letter / Book.LETTER)
	t.TextColor3 = color
	t.TextWrapped = true
	return t
end

-- a field with an edge that can be chosen: edge.paint and inner.paint change its colors
function Book.slot(class: string, parent: Instance, name: string, position: UDim2, size: UDim2): (Box, Box)
	local edge = Book.box(class, parent, name, Book.LINE, 6, position, size, 2)
	return edge, Book.box("Frame", edge.gui, "Field", Book.FIELD, 6, UDim2.fromOffset(4, 4), UDim2.new(1, -8, 1, -8), 2)
end

-- the big button of a page; without a color only its text stays. The stripes make it stand out of the paper.
function Book.seal(parent: Instance, name: string, position: UDim2, size: UDim2): (TextButton, (Color3?) -> ())
	local seal = Book.box("TextButton", parent, name, Book.RED, 12, position, size, 3)
	local b = seal.gui :: any
	local light = Piksele.kostka(b, Color3.new(1, 1, 1), UDim2.fromOffset(12, 0), UDim2.new(1, -24, 0, 6), 2)
	light.BackgroundTransparency = 0.8
	local dark = Piksele.kostka(b, Color3.new(), UDim2.new(0, 12, 1, -8), UDim2.new(1, -24, 0, 8), 2)
	dark.BackgroundTransparency = 0.75
	return b, function(color)
		for _, piece in b:GetChildren() do
			if piece:IsA("Frame") and piece.Name == "Frame" then
				piece.Visible = color ~= nil
			end
		end
		b.Active, b.Interactable = color ~= nil, color ~= nil
		if color then
			seal.paint(color)
		end
	end
end

-- a ribbon that sticks out of the book from behind its cover
function Book.ribbon(class: string, parent: Instance, name: string, color: Color3): GuiObject
	local r = make(class, parent, name, UDim2.new(), UDim2.new(), 1)
	r.BackgroundColor3 = color
	if class == "TextButton" then
		r.Text = ""
		r.AutoButtonColor = false
	end
	Piksele.kostka(r, Color3.new(1, 1, 1), UDim2.new(), UDim2.new(0, 6, 1, 0), 1).BackgroundTransparency = 0.85
	Piksele.kostka(r, Color3.new(), UDim2.new(1, -6, 0, 0), UDim2.new(0, 6, 1, 0), 1).BackgroundTransparency = 0.8
	return r
end

-- one page; spine = the side at which it is sewn in: "right", "left", "bottom" or "top"
function Book.page(parent: Instance, name: string): (Frame, (spine: string) -> ())
	local page = make("Frame", parent, name, UDim2.new(), UDim2.new(), 3) :: Frame
	page.BackgroundColor3 = Book.PAPER
	local near = Piksele.kostka(page, Book.SHADE, UDim2.new(), UDim2.new(), 1)
	local far = Piksele.kostka(page, Book.SHADE, UDim2.new(), UDim2.new(), 1)
	far.BackgroundTransparency = 0.5
	-- a thin line around the text
	for _, v in {
		{ UDim2.fromOffset(20, 14), UDim2.new(1, -40, 0, 3) }, { UDim2.new(0, 20, 1, -17), UDim2.new(1, -40, 0, 3) },
		{ UDim2.fromOffset(20, 14), UDim2.new(0, 3, 1, -28) }, { UDim2.new(1, -23, 0, 14), UDim2.new(0, 3, 1, -28) },
	} do
		Piksele.kostka(page, Book.PALE, v[1], v[2], 1)
	end
	return page, function(spine)
		for strip, v in { [near] = { 0, 14 }, [far] = { 14, 18 } } :: { [Frame]: { number } } do
			local from, wide = v[1], v[2]
			if spine == "right" or spine == "left" then
				strip.Position = if spine == "left" then UDim2.fromOffset(from, 0) else UDim2.new(1, -from - wide, 0, 0)
				strip.Size = UDim2.new(0, wide, 1, 0)
			else
				strip.Position = if spine == "top" then UDim2.fromOffset(0, from) else UDim2.new(0, 0, 1, -from - wide)
				strip.Size = UDim2.new(1, 0, 0, wide)
			end
		end
	end
end

-- the cover with golden corners and the edges of the other pages below; the parent is the whole book
function Book.cover(parent: Instance)
	local cover = Book.box("Frame", parent, "Cover", Book.COVER, 12, UDim2.new(), UDim2.fromScale(1, 1), 2).gui :: any
	cover.Active = true
	for _, v in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
		local corner = Book.box("Frame", cover, "Corner", Book.GOLD, 12, UDim2.fromScale(v[1], v[2]), UDim2.fromOffset(54, 54), 2).gui
		corner.AnchorPoint = Vector2.new(v[1], v[2])
	end
	for i = 0, 2 do
		Piksele.kostka(cover, if i % 2 == 0 then Book.SHADE else Book.LINE, UDim2.new(0, 22, 1, -22 + i * 4), UDim2.new(1, -44, 0, 4), 3)
	end
end

return Book
