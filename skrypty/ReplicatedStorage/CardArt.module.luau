--!strict
-- ReplicatedStorage.CardArt: pictures of the window that opens after a new level: the back and the face of a card, the three
-- buttons under the cards and the red cross. Like the rest of the UI they are built from frames; only the icon of a weapon or
-- a scroll is an image (RS.GameIcons). RS.CardShow moves all this around. The chest window (RS.OknoSkrzyni) has buttons and
-- the cross from here too.
-- Sizes are pixels of a 1280 x 720 screen, RS.CardShow scales the whole window to the real one.
local RS = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local Piksele = require(RS:WaitForChild("Piksele")) :: any
local GameIcons = require(RS:WaitForChild("GameIcons")) :: any

local CardArt = {}

-- a card as the server sends it (SSS.Ataki, cardForWindow)
export type Data = {
	id: string,
	typ: string, -- "bron" or "ulepszenie"
	tytul: string,
	opis: string, -- one line for every stat
	level: number, -- which time he takes it, 1 = he does not have it yet
	icon: string?,
	rarity: string?, -- a card that gives a new weapon has no quality
	color: Color3?,
}

local INNER_WIDTH, INNER_HEIGHT, OUTLINE = 200, 280, 6
CardArt.WIDTH, CardArt.HEIGHT = INNER_WIDTH + 2 * OUTLINE, INNER_HEIGHT + 2 * OUTLINE
local THICKNESS = 10 -- of a card seen from the side while it turns
local PILE = 7 -- so many edges can be seen under the top card of a pile

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local NIGHT = Color3.fromRGB(12, 12, 26)
local DEEP = Color3.fromRGB(8, 8, 18) -- shadows of pictures
local TEXT = Color3.fromRGB(226, 230, 246)
CardArt.NEW_WEAPON = Color3.fromRGB(255, 140, 60) -- a card that gives a new weapon has no quality and no color of it
local FRAME_RED = Color3.fromRGB(255, 70, 80)
CardArt.GOLD = Color3.fromRGB(255, 220, 90)
CardArt.CREAM = Color3.fromRGB(255, 226, 122)
CardArt.RED = Color3.fromRGB(255, 96, 88)
CardArt.EDGE = Color3.fromRGB(150, 166, 236) -- outline of a back

-- the better the card, the longer it holds back its face and the more light it gives (RS.CardShow)
local TIERS: { [string]: number } = { Uncommon = 1, Rare = 2, Epic = 3, Legendary = 4 }
function CardArt.tier(card: Data): number
	return TIERS[card.rarity or ""] or 1
end
function CardArt.color(card: Data): Color3
	return card.color or CardArt.NEW_WEAPON
end

---------------------------------------------------------------- pixel pictures
local INK: { [string]: Color3 } = {
	["#"] = Color3.fromRGB(20, 18, 24),
	W = Color3.fromRGB(250, 250, 250),
	C = Color3.fromRGB(150, 220, 255),
	D = Color3.fromRGB(44, 92, 190),
	S = Color3.fromRGB(196, 206, 222),
	R = Color3.fromRGB(222, 62, 48),
	Y = Color3.fromRGB(255, 205, 50),
	L = Color3.fromRGB(255, 240, 150),
	O = Color3.fromRGB(205, 135, 25),
}
-- the exp crystal, in the colors of the small ones on the map
local CRYSTAL =
	"...###...|..#WSD#..|.#WSSMD#.|#WCCCCMM#|#CMSSCSW#|#CDSSCSW#|#CDSSCMW#|#CDSSCMC#|#SDSSCMC#|#SCCCCCS#|.#DSSCC#.|..#DCW#..|...###..."
local CRYSTAL_INK: { [string]: Color3 } = {
	["#"] = Color3.fromRGB(7, 55, 93),
	D = Color3.fromRGB(4, 98, 158),
	M = Color3.fromRGB(4, 137, 212),
	S = Color3.fromRGB(0, 170, 255),
	C = Color3.fromRGB(115, 208, 255),
	W = Color3.fromRGB(230, 247, 255),
}
-- the same coin as on the bar at the top (RS.PasekHUD), and the sign of Robux
local COIN =
	"...######...|.##LLLLYY##.|.#LYYYYYYO#.|#LYYOOOOYYO#|#LYOOYYYYYO#|#LYOOYYYYYO#|#LYOOYYYYYO#|#LYOOYYYYYO#|#YYYOOOOYYO#|.#YYYYYYYO#.|.##OOOOOO##.|...######..."
local ROBUX =
	"....####....|..##WWWW##..|##WWW##WWW##|#WWW####WWW#|#WW######WW#|#WW##WW##WW#|#WW##WW##WW#|#WW######WW#|#WWW####WWW#|##WWW##WWW##|..##WWWW##..|....####...."
local CROSS =
	"RR.........RR|RRR.......RRR|.RRR.....RRR.|..RRR...RRR..|...RRR.RRR...|....RRRRR....|.....MMM.....|....MMMMM....|...MMM.MMM...|..MMM...MMM..|.MMM.....MMM.|MMM.......MMM|MM.........MM"
local CROSS_INK: { [string]: Color3 } = { R = Color3.fromRGB(255, 74, 74), M = Color3.fromRGB(214, 40, 58) }
local BACK_ARROW =
	"..............|....WW........|...WWW........|..WWWW........|.WWWWWWWWWW...|WWWWWWWWWWWW..|WWWWWWWWWWWWW.|.CCCCCCCCCCCC.|..CCCC...CCCC.|...CCC....CCC.|....CC....CCC.|.........CCCC.|...CCCCCCCCC..|...CCCCCCCC..."

type Rect = { letter: string, x: number, y: number, w: number, h: number }
-- one rectangle for every run of a letter in a row, and equal runs under each other make a taller one: far fewer frames than pixels
local function rectangles(rows: { string }): { Rect }
	local list: { Rect } = {}
	local above: { [string]: Rect } = {}
	for y, row in rows do
		local now: { [string]: Rect } = {}
		local x = 1
		while x <= #row do
			local letter: string, last = string.sub(row, x, x), x
			while string.sub(row, last + 1, last + 1) == letter do
				last += 1
			end
			if letter ~= "." then
				local key = letter .. x .. "-" .. last
				local rect: Rect = above[key] or { letter = letter, x = x - 1, y = y - 1, w = last - x + 1, h = 0 }
				if rect.h == 0 then
					table.insert(list, rect)
				end
				rect.h += 1
				now[key] = rect
			end
			x = last + 1
		end
		above = now
	end
	return list
end

---------------------------------------------------------------- frames
type Make = (parent: GuiObject, x: number, y: number, w: number, h: number, color: Color3?, transparency: number?) -> Frame

local function box(parent: GuiObject, x: number, y: number, w: number, h: number, color: Color3?, transparency: number?): Frame
	local f: Frame = Piksele.kostka(parent, color or WHITE, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h))
	f.BackgroundTransparency = transparency or 0
	return f
end

-- the same in parts of a card's size: everything on a card gets narrower with it when it turns around
local function partOf(width: number, height: number): Make
	return function(parent, x, y, w, h, color, transparency)
		local f: Frame =
			Piksele.kostka(parent, color or WHITE, UDim2.fromScale(x / width, y / height), UDim2.fromScale(w / width, h / height))
		f.BackgroundTransparency = transparency or 0
		return f
	end
end
local part = partOf(INNER_WIDTH, INNER_HEIGHT) -- inside the outline
local outerPart = partOf(CardArt.WIDTH, CardArt.HEIGHT)

local function holder(parent: GuiObject): Frame
	local f = box(parent, 0, 0, 0, 0, WHITE, 1)
	f.Size = UDim2.fromScale(1, 1)
	return f
end

-- draws a pixel picture; solid = all of it in one color, for shadows
local function draw(
	make: Make,
	parent: GuiObject,
	art: string,
	x: number,
	y: number,
	pixel: number,
	ink: { [string]: Color3 },
	solid: Color3?
)
	local rows = string.split(if solid then (string.gsub(art, "[^.|]", "x")) else art, "|")
	for _, r in rectangles(rows) do
		make(parent, x + r.x * pixel, y + r.y * pixel, r.w * pixel, r.h * pixel, solid or ink[r.letter])
	end
end

-- The black outline of letters is a UIStroke: it is measured in pixels of the screen, so it has to follow the size of the window.
-- Everything here that is given no Outlines belongs to the window with cards.
export type Outlines = { scale: number, strokes: { { stroke: UIStroke, width: number } } }
function CardArt.newOutlines(): Outlines
	return { scale = 1, strokes = {} }
end
local ofCards = CardArt.newOutlines()
local function thickness(width: number, scale: number): number
	return math.max(1, math.round(width * scale))
end
function CardArt.setScale(scale: number, outlines: Outlines?)
	local window = outlines or ofCards
	window.scale = scale
	for _, s in window.strokes do
		s.stroke.Thickness = thickness(s.width, scale)
	end
end

-- The size of a text is here, and in every module that uses CardArt.text, the width of one letter with the gap after it. That is
-- 8 pixels of the font, so 16, 24, 32 and 40 are the sharp sizes.
-- Roblox draws Arcade much smaller than its TextSize and low in its line, and a line is twice as high as the capitals
-- (measured in Studio). So the sizes are counted in textSize, places in seat, and a text in several lines needs a label for
-- each of them.
local function textSize(letter: number): number
	return math.floor(letter * 1.8)
end
-- puts the capitals in the middle of this place
local function seat(t: TextLabel, letter: number, x: number, y: number, w: number, h: number)
	local gap = if t.TextXAlignment == Enum.TextXAlignment.Center then letter / 16 else 0 -- the one after the last letter
	t.TextSize = textSize(letter)
	t.Position = UDim2.fromOffset(math.round(x + gap), math.round(y - letter / 8))
	t.Size = UDim2.fromOffset(w, h)
end
CardArt.seat = seat

local function text(parent: GuiObject, letter: number, color: Color3, outline: number, outlines: Outlines?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.FontFace = Piksele.CZCIONKA
	t.TextSize = textSize(letter)
	t.TextColor3 = color
	t.Text = ""
	t.ZIndex = parent.ZIndex
	if outline > 0 then
		local window = outlines or ofCards
		local stroke = Instance.new("UIStroke")
		stroke.Color = BLACK
		stroke.LineJoinMode = Enum.LineJoinMode.Miter -- square corners, like the letters
		stroke.Thickness = thickness(outline, window.scale)
		stroke.Parent = t
		table.insert(window.strokes, { stroke = stroke, width = outline })
	end
	t.Parent = parent
	return t
end
CardArt.text = text

local function setColor(frames: { Frame }, color: Color3)
	for _, f in frames do
		f.BackgroundColor3 = color
	end
end
local function setVisible(objects: { any }, visible: boolean)
	for _, o in objects do
		o.Visible = visible
	end
end

-- a whole card in one color, with its cut corners: for shadows, flashes and trails
export type Silhouette = { holder: Frame, frames: { Frame } }
function CardArt.silhouette(parent: GuiObject): Silhouette
	local h = holder(parent)
	h.Visible = false
	return {
		holder = h,
		frames = {
			outerPart(h, OUTLINE, 0, INNER_WIDTH, CardArt.HEIGHT),
			outerPart(h, 0, OUTLINE, OUTLINE, INNER_HEIGHT),
			outerPart(h, OUTLINE + INNER_WIDTH, OUTLINE, OUTLINE, INNER_HEIGHT),
		},
	}
end
function CardArt.tint(s: Silhouette, color: Color3, alpha: number)
	s.holder.Visible = alpha > 0
	if alpha > 0 then
		for _, f in s.frames do
			f.BackgroundColor3 = color
			f.BackgroundTransparency = 1 - alpha
		end
	end
end

---------------------------------------------------------------- the back of a card
local BACK = Color3.fromRGB(25, 29, 62)
local BACK_CHECK = Color3.fromRGB(34, 40, 84)
local BACK_LINE = Color3.fromRGB(84, 98, 176)
local BACK_CENTER = Color3.fromRGB(18, 21, 48)

local function drawBack(ground: Frame)
	local center: { Rect } = {}
	for i = 0, 8 do
		local w = 130 - math.abs(i - 4) * 20
		center[i + 1] = { letter = "", x = 100 - w / 2, y = 50 + i * 20, w = w, h = 20 }
	end
	for row = 0, 13 do
		for column = (row + 1) % 2, 9, 2 do
			local x, y = column * 20, row * 20
			local covered = true -- by the darker middle
			for _, corner in { y, y + 19 } do
				local over = center[(corner - 50) // 20 + 1]
				covered = covered and over ~= nil and over.x <= x and over.x + over.w >= x + 20
			end
			if not covered then
				part(ground, x, y, 20, 20, BACK_CHECK)
			end
		end
	end
	part(ground, 14, 14, 172, 4, BACK_LINE)
	part(ground, 14, 262, 172, 4, BACK_LINE)
	part(ground, 14, 18, 4, 244, BACK_LINE)
	part(ground, 182, 18, 4, 244, BACK_LINE)
	for _, corner in { { 14, 14 }, { 174, 14 }, { 14, 254 }, { 174, 254 } } do
		part(ground, corner[1], corner[2], 12, 12, CardArt.GOLD)
	end
	for _, r in center do
		part(ground, r.x, r.y, r.w, r.h, BACK_CENTER)
	end
	draw(part, ground, CRYSTAL, 64, 88, 8, CRYSTAL_INK)
	Piksele.wypuklosc(ground, 4)
end

---------------------------------------------------------------- the face of a card
-- a part of the card with a text; rows[n] = where n lines are: the middle of all of them and the way from one to the next
type Place = { width: number, rows: { { y: number, pitch: number } } }
local TITLE: Place = { width = 192, rows = { { y = 170, pitch = 0 }, { y = 168, pitch = 24 }, { y = 168, pitch = 16 } } }
local STATS: Place = {
	width = 188,
	rows = {
		{ y = 235, pitch = 0 },
		{ y = 236, pitch = 28 },
		{ y = 236, pitch = 23 },
		{ y = 236, pitch = 18 },
		{ y = 237, pitch = 15.4 },
		{ y = 237, pitch = 12.8 },
	},
}
type Lines = { list: { string }, letter: number }

-- The font is monospaced, so the lines can be counted without measuring. nil = some word is longer than a line
local function wrap(words: string, width: number, letter: number): { string }?
	local perLine = width // letter
	local lines: { string } = {}
	for _, word in string.split(words, " ") do
		local length = utf8.len(word) or #word
		if length > perLine then
			return nil
		end
		local last = lines[#lines]
		if last and (utf8.len(last) or #last) + 1 + length <= perLine then
			lines[#lines] = last .. " " .. word
		else
			table.insert(lines, word)
		end
	end
	return lines
end

-- Cuts the texts into lines with the first of these letters with which they fit, nil = with none of them. Each text begins a new
-- line; gap = at least so much between the capitals of two lines; whole = no text may be cut.
local function fit(place: Place, texts: { string }, letters: { number }, gap: number, whole: boolean?): Lines?
	for _, letter in letters do
		local lines: { string } = {}
		local fits = true
		for _, words in texts do
			local own = wrap(words, place.width, letter)
			if own and (#own == 1 or not whole) then
				table.move(own, 1, #own, #lines + 1, lines)
			else
				fits = false
			end
		end
		local row = place.rows[#lines]
		if fits and row and (#lines == 1 or row.pitch >= letter * 7 / 8 + gap) then
			return { list = lines, letter = letter }
		end
	end
	return nil
end

local function seatOnCard(t: TextLabel, letter: number, x: number, y: number, w: number, h: number)
	seat(t, letter, x, y, w, h)
	t.Position = UDim2.fromScale(t.Position.X.Offset / INNER_WIDTH, t.Position.Y.Offset / INNER_HEIGHT)
	t.Size = UDim2.fromScale(w / INNER_WIDTH, h / INNER_HEIGHT)
end

-- numbers = a color only for them
local function write(labels: { TextLabel }, place: Place, lines: Lines, numbers: Color3?)
	local count = math.min(#lines.list, #labels)
	local row = place.rows[count]
	for i, t in labels do
		local line = lines.list[i]
		t.Visible = line ~= nil
		if line then
			if numbers then
				local safe = string.gsub(string.gsub(string.gsub(line, "&", "&amp;"), "<", "&lt;"), ">", "&gt;")
				line = string.gsub(safe, "[%+%-]?%d[%d%.]*%%?", `<font color="#{numbers:ToHex()}">%0</font>`)
			end
			t.Text = line
			seatOnCard(t, lines.letter, 0, row.y + (i - (count + 1) / 2) * row.pitch - 12, INNER_WIDTH, 24)
		end
	end
end

-- rays behind the picture, a different number of them for each tier; the same pixel grid as everything else
local RAYS = { 0, 6, 8, 12 }
local function drawSunburst(parent: Frame, tier: number)
	local rows: { string } = {}
	for y = 0, 21 do
		local row: { string } = {}
		for x = 0, 39 do
			local dx, dy = x - 19.5, y - 10.5
			local on = ((math.atan2(dy, dx) / (2 * math.pi) + 0.5) * RAYS[tier]) % 1 < 0.5
			row[x + 1] = if on then tostring(math.round((1.05 - math.sqrt(dx * dx + dy * dy) / 22 * 0.7) * 5)) else "."
		end
		rows[y + 1] = table.concat(row)
	end
	for _, r in rectangles(rows) do
		local alpha = (0.06 + 0.1 * tier) * (tonumber(r.letter) or 0) / 5
		part(parent, 20 + r.x * 4, 54 + r.y * 4, r.w * 4, r.h * 4, WHITE, 1 - alpha)
	end
end

type Face = {
	ground: Frame,
	outline: { Frame },
	bar: Frame,
	barEdge: Frame,
	key: { GuiObject },
	keyText: TextLabel,
	quality: TextLabel,
	window: Frame,
	rays: { Frame },
	lights: { Frame },
	icon: ImageLabel,
	iconShadow: ImageLabel,
	crystal: Frame, -- in place of an icon that is not there yet
	title: { TextLabel }, -- one for each line
	line: Frame,
	stats: { TextLabel },
	corners: { Frame },
	gems: { Frame },
	red: { Frame }, -- while a card to remove is chosen
	glint: Frame, -- light that runs over the card
	texts: { TextLabel },
	color: Color3, -- of the outline
	mark: string,
}

local function buildFace(ground: Frame, outline: { Frame }): Face
	Piksele.wypuklosc(ground, 4)
	local bar = part(ground, 4, 4, 192, 40)
	local barEdge = part(ground, 4, 40, 192, 4)
	-- the key that picks this card
	local keyPlate = part(ground, 8, 8, 32, 32, Color3.fromRGB(235, 235, 240))
	Piksele.wypuklosc(keyPlate, 4)
	local keyText = text(ground, 24, Piksele.CIEMNY, 0)
	seatOnCard(keyText, 24, 8, 8, 32, 32)
	local quality = text(ground, 16, WHITE, 2)
	local texts = { keyText, quality }

	local window = part(ground, 20, 54, 160, 88)
	local rays: { Frame } = {}
	for tier in RAYS do
		rays[tier] = holder(ground)
		rays[tier].Name = "Rays"
		rays[tier].Visible = false
	end
	part(ground, 20, 54, 160, 4, BLACK, 0.65)
	part(ground, 20, 58, 4, 84, BLACK, 0.65)
	local lights = { part(ground, 24, 138, 156, 4, WHITE, 0.65), part(ground, 176, 58, 4, 80, WHITE, 0.65) }
	local crystal = holder(ground)
	draw(part, crystal, CRYSTAL, 75, 63, 6, {}, DEEP)
	draw(part, crystal, CRYSTAL, 73, 59, 6, CRYSTAL_INK)
	local function picture(x: number, y: number): ImageLabel
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Position = UDim2.fromScale(x / INNER_WIDTH, y / INNER_HEIGHT)
		image.Size = UDim2.fromScale(80 / INNER_WIDTH, 80 / INNER_HEIGHT)
		image.ZIndex = ground.ZIndex
		image.Parent = ground
		return image
	end
	local iconShadow = picture(62, 61)
	iconShadow.ImageColor3 = DEEP
	local icon = picture(60, 57)

	local title: { TextLabel }, stats: { TextLabel } = {}, {}
	for i in TITLE.rows do
		title[i] = text(ground, 32, WHITE, 2)
		table.insert(texts, title[i])
	end
	local line = part(ground, 20, 194, 160, 4)
	for i in STATS.rows do
		stats[i] = text(ground, 16, TEXT, 2)
		stats[i].RichText = true
		table.insert(texts, stats[i])
	end

	local corners: { Frame }, gems: { Frame } = {}, {}
	for i, corner in { { 0, 0 }, { 188, 0 }, { 0, 268 }, { 188, 268 } } do
		corners[i] = part(ground, corner[1], corner[2], 12, 12)
		gems[i] = part(ground, corner[1] + 4, corner[2] + 4, 4, 4)
	end
	local red = {
		part(ground, 0, 0, 200, 280, Color3.fromRGB(200, 20, 40), 0.84),
		part(ground, 0, 0, 200, 4, FRAME_RED, 0.4),
		part(ground, 0, 276, 200, 4, FRAME_RED, 0.4),
		part(ground, 0, 4, 4, 272, FRAME_RED, 0.4),
		part(ground, 196, 4, 4, 272, FRAME_RED, 0.4),
	}
	local shine = part(ground, 0, 0, INNER_WIDTH, INNER_HEIGHT, WHITE, 1)
	shine.ClipsDescendants = true
	local glint = part(shine, 0, 0, INNER_WIDTH, INNER_HEIGHT, WHITE, 1)
	glint.Visible = false
	for row = 0, 13 do
		part(glint, -8 * row, 20 * row, 28, 20, WHITE, 0.8)
		part(glint, 40 - 8 * row, 20 * row, 10, 20, WHITE, 0.8)
	end
	return {
		ground = ground,
		outline = outline,
		bar = bar,
		barEdge = barEdge,
		key = { keyPlate, keyText } :: { GuiObject },
		keyText = keyText,
		quality = quality,
		window = window,
		rays = rays,
		lights = lights,
		icon = icon,
		iconShadow = iconShadow,
		crystal = crystal,
		title = title,
		line = line,
		stats = stats,
		corners = corners,
		gems = gems,
		red = red,
		glint = glint,
		texts = texts,
		color = WHITE,
		mark = "",
	}
end

---------------------------------------------------------------- a card
export type Card = {
	root: Frame, -- moves, turns and grows
	scale: UIScale,
	shadow: Silhouette,
	flat: Frame, -- gets narrower when the card turns around
	back: Frame,
	face: Face?,
	side: Frame, -- its edge, seen while it turns
	cover: Silhouette,
	pile: { Frame }, -- edges of the cards under it, when it lies on a pile
	wide: boolean, -- texts are shown
}

local function ground(parent: Frame, color: Color3, outlineColor: Color3): (Frame, { Frame })
	local thick = OUTLINE + 2 -- a little of it is under the card, so that no gap can be seen when the card is turned
	local outline = {
		outerPart(parent, OUTLINE, 0, INNER_WIDTH, thick, outlineColor),
		outerPart(parent, OUTLINE, CardArt.HEIGHT - thick, INNER_WIDTH, thick, outlineColor),
		outerPart(parent, 0, OUTLINE, thick, INNER_HEIGHT, outlineColor),
		outerPart(parent, CardArt.WIDTH - thick, OUTLINE, thick, INNER_HEIGHT, outlineColor),
	}
	return outerPart(parent, OUTLINE, OUTLINE, INNER_WIDTH, INNER_HEIGHT, color), outline
end

-- withFace = false makes a card that never leaves the hand
function CardArt.newCard(parent: GuiObject, withFace: boolean): Card
	local root = box(parent, 0, 0, CardArt.WIDTH, CardArt.HEIGHT, WHITE, 1)
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local shadow = CardArt.silhouette(root)
	CardArt.tint(shadow, BLACK, 0.32)
	shadow.holder.AnchorPoint = Vector2.new(0.5, 0.5)
	local pile: { Frame } = {}
	for i = PILE, 1, -1 do
		pile[i] = box(root, 0, 0, 0, 0, CardArt.EDGE:Lerp(NIGHT, if i % 2 == 1 then 0.35 else 0.15))
		pile[i].AnchorPoint = Vector2.new(0.5, 1)
		pile[i].Visible = false
	end
	local side = box(root, 0, 0, THICKNESS, INNER_HEIGHT, CardArt.EDGE)
	side.AnchorPoint = Vector2.new(0.5, 0.5)
	local flat = holder(root)
	flat.AnchorPoint = Vector2.new(0.5, 0.5)
	local back = holder(flat)
	drawBack((ground(back, BACK, CardArt.EDGE)))
	local face: Face? = nil
	if withFace then
		local front = holder(flat)
		face = buildFace(ground(front, NIGHT, WHITE))
		front.Visible = false
	end
	return {
		root = root,
		scale = scale,
		shadow = shadow,
		flat = flat,
		back = back,
		face = face,
		side = side,
		cover = CardArt.silhouette(flat),
		pile = pile,
		wide = true,
	}
end

-- what is written on the card; index = its key
function CardArt.dress(card: Card, data: Data, index: number)
	local f = card.face :: Face
	local tier, color = CardArt.tier(data), CardArt.color(data)
	local dark, light = color:Lerp(NIGHT, 0.8), color:Lerp(WHITE, 0.45)
	f.color = if tier == 4 then Color3.fromRGB(255, 214, 92) else color
	f.mark = ""
	CardArt.mark(card, false, false)
	card.side.BackgroundColor3 = color:Lerp(WHITE, 0.3)
	f.ground.BackgroundColor3 = Color3.fromRGB(25, 28, 53):Lerp(color, 0.02 + 0.03 * tier)
	f.bar.BackgroundColor3 = color
	f.barEdge.BackgroundColor3 = color:Lerp(BLACK, 0.35)
	f.keyText.Text = tostring(index)
	f.quality.Text = if data.rarity then string.upper(data.rarity) else "WEAPON"

	f.window.BackgroundColor3 = dark
	setColor(f.lights, color)
	for i, rays in f.rays do
		rays.Visible = i == tier
	end
	if RAYS[tier] > 0 and #f.rays[tier]:GetChildren() == 0 then
		drawSunburst(f.rays[tier], tier)
	end
	for _, ray in f.rays[tier]:GetChildren() do
		(ray :: Frame).BackgroundColor3 = color
	end
	local hasIcon = GameIcons.apply(f.icon, data.icon)
	GameIcons.apply(f.iconShadow, data.icon)
	f.crystal.Visible = not hasIcon
	if hasIcon then -- before it is seen; the card shows only its back for a moment
		task.spawn(function()
			ContentProvider:PreloadAsync({ f.icon })
		end)
	end
	f.icon.ScaleType = Enum.ScaleType.Stretch -- gets narrower with the card
	f.iconShadow.ScaleType = Enum.ScaleType.Stretch

	local title = { string.upper(data.tytul) }
	write(f.title, TITLE, fit(TITLE, title, { 32, 24, 16, 14, 12 }, 3) or { list = title, letter = 10 })
	f.line.BackgroundColor3 = color
	local stats = string.split(string.upper(data.opis), "\n")
	write(
		f.stats,
		STATS,
		fit(STATS, stats, { 16, 14, 12, 11 }, 5, #stats > 1) -- a list is easier to read when every line is one stat
			or fit(STATS, stats, { 14, 12, 11, 10 }, 3)
			or { list = stats, letter = 10 },
		light
	)
	setVisible(f.corners, tier >= 3)
	setVisible(f.gems, tier >= 3)
	setColor(f.corners, if tier == 4 then INK.L else light)
	setColor(f.gems, color)
end

-- the number of the key is only for those who have a keyboard
function CardArt.showKey(card: Card, on: boolean)
	local f = card.face :: Face
	setVisible(f.key, on)
	seatOnCard(f.quality, 16, if on then 41 else 4, 6, if on then 156 else 192, 36)
end

-- the outline is white under the mouse and red while a card to remove is chosen
function CardArt.mark(card: Card, hot: boolean, red: boolean)
	local f = card.face :: Face
	local mark = if red then "red" elseif hot then "hot" else "plain"
	if mark ~= f.mark then
		f.mark = mark
		setColor(f.outline, if red then FRAME_RED elseif hot then WHITE else f.color)
		setVisible(f.red, red)
	end
end

-- a streak of light runs over the face, k = 0..1; only while the card lies straight, a turned frame does not cut off anything
function CardArt.glint(card: Card, k: number)
	local f = card.face :: Face
	f.glint.Visible = k > 0 and k < 1
	f.glint.Position = UDim2.fromScale((380 * k - 90) / INNER_WIDTH, 0)
end

export type Pose = {
	x: number, -- of its middle
	y: number,
	z: number, -- which cards it covers
	scale: number?,
	angle: number?, -- radians
	turn: number?, -- around its vertical axis: 0 = the face, pi = the back
	backs: boolean?, -- there is a back on both sides
	wide: number?, -- stretched
	tall: number?,
	lift: number?, -- how high above the table it is
	cover: number?, -- how much of it is covered with one color
	coverColor: Color3?,
	under: number?, -- so many cards of a pile are under it
}

-- shows the card like this; nil hides it
function CardArt.pose(card: Card, pose: Pose?)
	card.root.Visible = pose ~= nil
	if not pose then
		return
	end
	card.root.Position = UDim2.fromOffset(pose.x, pose.y)
	card.root.Rotation = math.deg(pose.angle or 0)
	card.root.ZIndex = pose.z
	card.scale.Scale = pose.scale or 1

	local turn = pose.turn or math.pi
	local c, s = math.cos(turn), math.sin(turn)
	local toFront = c > 0
	local width = math.max(math.abs(c), 0.01) * (pose.wide or 1)
	local tall = pose.tall or 1
	card.flat.Size = UDim2.fromScale(width, tall)
	card.flat.Position = UDim2.new(0.5, (if toFront then s else -s) * THICKNESS / 2, 0.5, 0)
	card.side.Visible = math.abs(s) > 0.05
	if card.side.Visible then
		card.side.Size = UDim2.fromOffset(THICKNESS * math.abs(s), INNER_HEIGHT)
		card.side.Position = UDim2.fromScale(0.5 - math.sign(s) * c / 2, 0.5)
	end
	local f = card.face
	local showsFace = f ~= nil and toFront and not pose.backs
	card.back.Visible = not showsFace
	if f then
		(f.ground.Parent :: Frame).Visible = showsFace
		f.glint.Visible = false
		-- letters cannot get narrower, so they wait until the card is nearly flat
		local wide = width > 0.85
		if showsFace and wide ~= card.wide then
			card.wide = wide
			for _, t in f.texts do
				t.TextTransparency = if wide then 0 else 1
				local stroke = t:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Enabled = wide
				end
			end
		end
	end

	local lift = pose.lift or 0
	card.shadow.holder.Visible = lift > 0.5
	if lift > 0.5 then
		card.shadow.holder.Position = UDim2.new(0.5, lift * 0.35, 0.5, lift)
		card.shadow.holder.Size = card.flat.Size
	end
	CardArt.tint(card.cover, pose.coverColor or WHITE, pose.cover or 0)
	for i, edge in card.pile do
		edge.Visible = i <= (pose.under or 0)
		if edge.Visible then -- each lies a little lower than the one before
			local aside = (if i % 2 == 1 then 1 else -1) * math.min(i, 3)
			edge.Position = UDim2.new(0.5, aside, 0.5 + tall / 2, i * 5 * tall)
			edge.Size = UDim2.fromOffset(INNER_WIDTH * width, OUTLINE)
		end
	end
end

---------------------------------------------------------------- removing: the cross and the torn card
local CROSS_PIXEL = 12
export type Cross = { root: Frame, scale: UIScale, frames: { Frame }, alpha: number }
function CardArt.newCross(parent: GuiObject): Cross
	local root = box(parent, 0, 0, 13 * CROSS_PIXEL, 13 * CROSS_PIXEL, WHITE, 1)
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local frames: { Frame } = {}
	local list = rectangles(string.split(CROSS, "|"))
	for _, r in list do -- a dark edge around it
		table.insert(
			frames,
			box(
				root,
				r.x * CROSS_PIXEL - 6,
				r.y * CROSS_PIXEL - 6,
				r.w * CROSS_PIXEL + 12,
				r.h * CROSS_PIXEL + 12,
				Color3.fromRGB(28, 6, 14)
			)
		)
	end
	for _, r in list do
		table.insert(frames, box(root, r.x * CROSS_PIXEL, r.y * CROSS_PIXEL, r.w * CROSS_PIXEL, r.h * CROSS_PIXEL, CROSS_INK[r.letter]))
	end
	return { root = root, scale = scale, frames = frames, alpha = 1 }
end
function CardArt.fadeCross(cross: Cross, alpha: number)
	cross.root.Visible = alpha > 0
	if alpha > 0 and alpha ~= cross.alpha then
		cross.alpha = alpha
		for _, f in cross.frames do
			f.BackgroundTransparency = 1 - alpha
		end
	end
end

-- The face with the cross on it, torn in two from top to bottom. Each half can lose its upper part: see wipe.
-- A CanvasGroup is the only frame that still cuts off what sticks out of it when it is turned.
local TOOTH = 10 -- height of one tooth of the torn paper
CardArt.TEETH = math.ceil(CardArt.HEIGHT / TOOTH)
-- how far from the middle of the card the tear is in this row
local JITTER = { 4, -8, 8, 0, 10, -6, 2, -10, 6, -2, -8, 8 }
local function tearAt(row: number): number
	return math.round(20 - 40 * row / CardArt.TEETH) + JITTER[row % #JITTER + 1]
end
export type Half = { root: Frame, gradient: UIGradient, teeth: { Frame } }
function CardArt.tear(card: Card, cross: Cross, parent: GuiObject): { Half }
	local halves: { Half } = {}
	cross.scale.Scale = 1
	CardArt.fadeCross(cross, 1)
	for i, side in { -1, 1 } do
		local root = box(parent, 0, 0, CardArt.WIDTH, CardArt.HEIGHT, WHITE, 1)
		root.AnchorPoint = Vector2.new(0.5, 0.5)
		local canvas = Instance.new("CanvasGroup")
		canvas.BackgroundTransparency = 1
		canvas.BorderSizePixel = 0
		canvas.Position = UDim2.fromScale(if side < 0 then 0 else 0.5, 0)
		canvas.Size = UDim2.fromScale(0.5, 1)
		local whole = box(canvas, if side < 0 then 0 else -CardArt.WIDTH / 2, 0, CardArt.WIDTH, CardArt.HEIGHT, WHITE, 1)
		local face = ((card.face :: Face).ground.Parent :: Frame):Clone()
		face.Visible = true
		for _, part in face:GetDescendants() do
			if part.Name == "Rays" and not (part :: Frame).Visible then
				part:Destroy()
			end
		end
		face.Parent = whole
		local stamp = cross.root:Clone()
		stamp.Position = UDim2.fromScale(0.5, 0.5)
		stamp.Rotation = 0
		stamp.Visible = true
		stamp.ZIndex = face.ZIndex + 1
		stamp.Parent = whole
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.499, 1),
			NumberSequenceKeypoint.new(0.501, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
		gradient.Offset = Vector2.new(0, -0.5)
		gradient.Parent = canvas
		canvas.Parent = root
		-- torn paper: a tooth of one half sticks out where the other half has only a thin edge
		local teeth: { Frame } = {}
		for row = 0, CardArt.TEETH - 1 do
			local w = math.max(tearAt(row) * -side, 4)
			local y = row * TOOTH
			local tooth = box(
				root,
				CardArt.WIDTH / 2 + (if side < 0 then 0 else -w),
				y,
				w,
				math.min(TOOTH, CardArt.HEIGHT - y),
				Color3.fromRGB(240, 236, 226)
			)
			if row % 3 == 0 then
				tooth.BackgroundColor3 = Color3.fromRGB(214, 206, 196)
			end
			teeth[row + 1] = tooth
		end
		halves[i] = { root = root, gradient = gradient, teeth = teeth }
	end
	return halves
end
CardArt.tearAt = tearAt
-- 0 = the whole half, 1 = nothing is left of it
function CardArt.wipe(half: Half, k: number)
	half.gradient.Offset = Vector2.new(0, k - 0.5)
	for i, tooth in half.teeth do
		tooth.Visible = i > k * #half.teeth
	end
end

-- more or less what is at this place of the face, for the pixels it falls apart into; chance = 0..1, different for each pixel
function CardArt.colorAt(data: Data, x: number, y: number, chance: number): Color3
	local color = CardArt.color(data)
	x -= OUTLINE
	y -= OUTLINE
	if chance < 0.16 then
		return CROSS_INK.R
	elseif x < 0 or y < 0 or x >= INNER_WIDTH or y >= INNER_HEIGHT or y < 44 then
		return color
	elseif y > 54 and y < 142 and x > 20 and x < 180 then
		return if math.abs(x - 100) < 34 and chance < 0.7 then color:Lerp(WHITE, 0.6) else color:Lerp(NIGHT, 0.6)
	elseif math.abs(x - 100) < 70 and chance < 0.5 then
		return TEXT -- letters
	end
	return Color3.fromRGB(38, 42, 74)
end

---------------------------------------------------------------- the buttons under the cards and in the chest window
CardArt.BUTTON_WIDTH, CardArt.BUTTON_HEIGHT = 208, 68
local FACE_HEIGHT = CardArt.BUTTON_HEIGHT - 8 -- the rest is its thickness
local TAB = 34 -- the darker end with the number of uses left
local BUTTON_EDGE = Color3.fromRGB(8, 14, 18)
local REMOVE_ART =
	".SSSSSSSSS....|SWWWWWWWWWS...|SWDDDDDDDWS...|SWDDDDDDDWS...|SWDDDDDDDWS...|SWDDDDDDDWS...|SWDDDDRRDWSRR.|SWDDDDRRRSRRR.|SWWWWWWRRRRR..|SWDDDDDDRRR...|SWWWWWWRRRRR..|SWDDDDRRRSRRR.|SWWWWWRRWWSRR.|.SSSSSSSSS...."
-- x = where the picture begins, letter = size of the name; without them they are as on REMOVE
local BUTTONS: { [string]: { name: string, color: Color3, art: string, x: number?, letter: number? } } = {
	remove = {
		name = "REMOVE",
		color = Color3.fromRGB(205, 58, 54),
		art = REMOVE_ART,
	},
	skip = {
		name = "SKIP",
		color = Color3.fromRGB(92, 104, 150),
		art = "..............|.WW.....WW....|.WWW....WWW...|.WWWW...WWWW..|.WWWWW..WWWWW.|.WWWWWW.WWWWWW|.WWWWWW.WWWWWW|.CCCCCC.CCCCCC|.CCCCCC.CCCCCC|.CCCCC..CCCCC.|.CCCC...CCCC..|.CCC....CCC...|.CC.....CC....|..............",
	},
	shuffle = {
		name = "SHUFFLE",
		color = Color3.fromRGB(45, 135, 235),
		art = ".........W....|.........WW...|WWW....WWWWW..|WWWW..WWWWWWW.|...WW.WW.WWW..|....WWW..WW...|.....WW..W....|....CCC..C....|...CC.CC.CC...|CCCC..CCCCCC..|CCC....CCCCCC.|.........CCC..|.........CC...|.........C....",
	},
	-- only in the chest window: he takes the item, and he buys more uses of REMOVE
	take = {
		name = "TAKE",
		color = Color3.fromRGB(45, 135, 235),
		art = "..............|............WW|...........WWW|..........WWWW|.........WWWW.|WW......WWWW..|WWW....WWWW...|WWWW..WWWW....|.CCCCCCCC.....|..CCCCCC......|...CCCC.......|....CC........|..............|..............",
		x = 31,
		letter = 24,
	},
	buy = {
		name = "BUY",
		color = Color3.fromRGB(44, 156, 84),
		art = REMOVE_ART,
	},
}

-- what can be pressed down
export type Plate = { root: Frame, base: Frame, face: Frame, width: number }
local function newPlate(parent: GuiObject, w: number): Plate
	local h = CardArt.BUTTON_HEIGHT
	local root = box(parent, 0, 0, w, h, WHITE, 1)
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Visible = false
	box(root, -4, 0, w + 8, h, BUTTON_EDGE) -- outline with cut corners
	box(root, 0, -4, w, h + 8, BUTTON_EDGE)
	return { root = root, base = box(root, 0, 0, w, h), face = box(root, 0, 0, w, FACE_HEIGHT), width = w }
end
local function paint(plate: Plate, color: Color3, pressed: boolean)
	plate.base.BackgroundColor3 = color:Lerp(BLACK, 0.5)
	plate.face.BackgroundColor3 = color
	plate.face.Position = UDim2.fromOffset(0, if pressed then 4 else 0)
end
local function picture(face: Frame, art: string, x: number, y: number, pixel: number): Frame
	local f = holder(face)
	draw(box, f, art, x + 2, y + 2, pixel, {}, Color3.fromRGB(10, 12, 26))
	draw(box, f, art, x, y, pixel, INK)
	return f
end

export type Button = {
	kind: string,
	root: Frame,
	glow: { Frame }, -- red, while a card to remove is chosen
	base: Frame,
	face: Frame,
	width: number,
	tab: Frame,
	art: Frame,
	arrow: Frame?, -- only REMOVE turns into CANCEL
	name: TextLabel,
	coin: Frame,
	robux: Frame,
	price: TextLabel,
	uses: TextLabel,
}
export type Offer = { robux: number, uses: number } -- what he can buy for Robux
export type ButtonLook = {
	cancel: boolean?, -- a card to remove is chosen now
	price: number, -- gold; 0 = nothing is written
	poor: boolean?, -- he has too little gold
	left: number?, -- uses; nil = it can be used as often as he likes
	buy: Offer?, -- all uses are gone and he can buy new ones
	hover: number, -- 0..1
	pressed: boolean,
	pop: boolean?, -- the number of uses has just changed
	pulse: boolean?, -- the red light around CANCEL is wider now
}

function CardArt.newButton(parent: GuiObject, kind: string, outlines: Outlines?): Button
	local plate = newPlate(parent, CardArt.BUTTON_WIDTH)
	local root, face, w = plate.root, plate.face, plate.width
	local glow = { box(root, 0, 0, 0, 0, FRAME_RED, 0.45), box(root, 0, 0, 0, 0, FRAME_RED, 0.45) }
	for _, f in glow do
		f.ZIndex -= 1 -- behind the rest
	end
	local tab = box(face, w - TAB, 0, TAB, FACE_HEIGHT)
	Piksele.wypuklosc(face, 4)
	local function sign(art: string): Frame
		local f = holder(face)
		draw(box, f, art, 56, 30, 2, INK)
		return f
	end
	local function buttonText(): TextLabel
		local t = text(face, 16, WHITE, 2, outlines)
		t.TextXAlignment = Enum.TextXAlignment.Left
		return t
	end
	local uses = text(face, 24, WHITE, 2, outlines)
	local price = buttonText()
	seat(price, 16, 86, 31, 116, 24)
	return {
		kind = kind,
		root = root,
		glow = glow,
		base = plate.base,
		face = face,
		width = w,
		tab = tab,
		art = picture(face, BUTTONS[kind].art, BUTTONS[kind].x or 9, 10, 3),
		arrow = if kind == "remove" then picture(face, BACK_ARROW, 9, 10, 3) else nil,
		name = buttonText(),
		coin = sign(COIN),
		robux = sign(ROBUX),
		price = price,
		uses = uses,
	}
end

function CardArt.dressButton(button: Button, look: ButtonLook)
	local info = BUTTONS[button.kind]
	local buy = if look.cancel then nil else look.buy
	local color = if look.cancel
		then Color3.fromRGB(120, 26, 40)
		elseif look.poor then info.color:Lerp(Color3.fromRGB(70, 74, 92), 0.55)
		else info.color:Lerp(WHITE, 0.14 * look.hover)
	paint(button, color, look.pressed)
	button.tab.BackgroundColor3 = color:Lerp(BLACK, 0.38)
	button.tab.Visible = not look.cancel and look.left ~= nil
	button.art.Visible = not look.cancel
	if button.arrow then
		button.arrow.Visible = look.cancel == true
	end
	local gold = not look.cancel and not buy and look.price > 0
	button.name.Text = if look.cancel then "CANCEL" else info.name
	seat(button.name, info.letter or 16, (info.x or 9) + 49, if gold or buy then 7 else 19, 116, 24)
	button.coin.Visible = gold
	button.robux.Visible = buy ~= nil
	button.price.Visible = gold or buy ~= nil
	button.price.Text = tostring(if buy then buy.robux else look.price)
	button.price.TextColor3 = if buy then WHITE elseif look.poor then CardArt.RED else CardArt.CREAM
	button.uses.Visible = not look.cancel and (buy ~= nil or (look.left or 0) > 0)
	button.uses.Text = if buy then "+" .. buy.uses else tostring(look.left)
	seat(button.uses, if buy then 16 elseif look.pop then 32 else 24, button.width - TAB, 0, TAB - 4, FACE_HEIGHT)
	button.uses.TextColor3 = if look.pop then CardArt.CREAM else WHITE
	local z = if look.pulse then 8 else 4
	setVisible(button.glow, look.cancel == true)
	button.glow[1].Position, button.glow[1].Size = UDim2.fromOffset(-4 - z, -4), UDim2.new(1, 8 + 2 * z, 1, 8)
	button.glow[2].Position, button.glow[2].Size = UDim2.fromOffset(-4, -4 - z), UDim2.new(1, 8, 1, 8 + 2 * z)
end

-- ODDS, next to SHUFFLE: opens RS.CardOdds
local ODDS_COLOR = Color3.fromRGB(62, 66, 112)
local DIE =
	"..............|.WWWWWWWWWWWW.|WWWWWWWWWWWWWS|WW##WWWWWW##WS|WW##WWWWWW##WS|WWWWWWWWWWWWWS|WWWWWW##WWWWWS|WWWWWW##WWWWWS|WWWWWWWWWWWWWS|WW##WWWWWW##WS|WW##WWWWWW##WS|WWWWWWWWWWWWWS|.WWWWWWWWWWWS.|..SSSSSSSSSS.."
function CardArt.newOddsButton(parent: GuiObject): Plate
	local plate = newPlate(parent, 84)
	Piksele.wypuklosc(plate.face, 4)
	picture(plate.face, DIE, 28, 5, 2)
	local name = text(plate.face, 16, WHITE, 2)
	name.Text = "ODDS"
	seat(name, 16, 0, 32, plate.width, 24)
	return plate
end
function CardArt.dressOddsButton(plate: Plate, hover: number, pressed: boolean)
	paint(plate, ODDS_COLOR:Lerp(WHITE, 0.14 * hover), pressed)
end

return CardArt
