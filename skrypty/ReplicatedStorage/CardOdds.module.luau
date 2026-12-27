--!strict
-- ReplicatedStorage.CardOdds: the list that opens with ODDS next to SHUFFLE: how likely every quality and every card is.
-- Uses of SHUFFLE can be bought for Robux, and Roblox wants the chances of a paid draw to be shown before it, as numbers that
-- add up to 100% (https://create.roblox.com/docs/production/monetization/paid-random-items). SSS.Loot counts them.
local RS = game:GetService("ReplicatedStorage")
local Piksele = require(RS:WaitForChild("Piksele")) :: any
local CardArt = require(RS:WaitForChild("CardArt"))

-- one quality, or the cards that give a new weapon (without a color); the chances are ready to be written
export type Group = { name: string, color: Color3?, chance: string, cards: { { name: string, chance: string, text: string? } } }

local CardOdds = {}

local WIDTH, HEIGHT = 690, 414
local MARGIN, GAP = 14, 6
local TAB_Y, TAB_HEIGHT = 40, 46
local LIST_Y, LIST_HEIGHT = 98, 248
local COLUMN = (WIDTH - 2 * MARGIN - 24) / 2
local LETTER, SMALL = 14, 10 -- how wide the letters are (RS.CardArt): names and chances, and everything under them
local LINE, SMALL_LINE = 18, 12 -- from one line of these letters to the next
local TEXT = Color3.fromRGB(226, 230, 246)
local DIM = Color3.fromRGB(160, 168, 200)
local LEFT, CENTER, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local NOTE = { -- up = how far the middle of the line is from the bottom of the panel
	{ up = 59, text = "REMOVE TAKES A CARD OUT OF THIS RUN," },
	{ up = 46, text = "SO THE OTHERS COME MORE OFTEN." },
	{ up = 29, text = "PROBABILITIES ARE ROUNDED; TOTAL OF DISPLAYED" }, -- these are the words of Roblox
	{ up = 16, text = "INDIVIDUAL PROBABILITIES MAY NOT EQUAL 100%." },
}

type Tab = { plate: Frame, color: Color3 }

local curtain: TextButton -- a click next to the panel closes it
local panel: Frame
local row: Frame -- of the tabs
local list: Frame
local header: TextLabel
local cross: TextButton
local groups: { Group } = {}
local tabs: { Tab } = {} -- one for each group

-- one line, in the middle of the height of this place
local function label(
	parent: GuiObject,
	x: number,
	y: number,
	w: number,
	h: number,
	letter: number,
	color: Color3,
	text: string,
	align: Enum.TextXAlignment
): TextLabel
	local l = CardArt.text(parent, letter, color, 0)
	l.TextXAlignment = align
	l.Text = text
	CardArt.seat(l, letter, x, y, w, h)
	return l
end

-- text cut into lines of at most this many letters
local function cut(text: string, longest: number): { string }
	local lines: { string } = {}
	for _, word in string.split(string.upper(text), " ") do
		local last = lines[#lines]
		if last and #last + 1 + #word <= longest then
			lines[#lines] = last .. " " .. word
		else
			table.insert(lines, word)
		end
	end
	return lines
end

local function button(parent: GuiObject, x: number, y: number, w: number, h: number, color: Color3, click: () -> ()): (Frame, TextButton)
	local f: Frame = Piksele.kostka(parent, color, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h))
	Piksele.wypuklosc(f, 4)
	local hit = Instance.new("TextButton")
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = f.ZIndex + 1
	hit.Activated:Connect(function()
		click()
	end)
	hit.Parent = f
	return f, hit
end

-- shows the cards of one group in two columns
local function show(number: number)
	list:ClearAllChildren()
	for i, tab in tabs do
		tab.plate.BackgroundColor3 = tab.color:Lerp(Piksele.PANEL, if i == number then 0.25 else 0.7)
	end
	local rows, height = {}, 0
	for i, card in groups[number].cards do
		local lines = if card.text then cut(card.text, COLUMN // SMALL - 1) else {}
		local tall = LINE + (if #lines > 0 then #lines * SMALL_LINE + 4 else 0)
		rows[i] = { card = card, lines = lines, height = tall }
		height += tall
	end
	local second, left = 0, 0 -- the row that begins the second column and the height of the first one: nearly a half
	for i, row in rows do
		if left + row.height / 2 > height / 2 then
			second = i
			break
		end
		left += row.height
	end
	local squeeze = math.min(1, LIST_HEIGHT / math.max(left, height - left)) -- a long list stands closer together
	local line, smallLine = LINE * squeeze, SMALL_LINE * squeeze
	local x, y = 0, 0
	for i, row in rows do
		if i == second then
			x, y = COLUMN + 24, 0
		end
		label(list, x, y, COLUMN, line, LETTER, TEXT, string.upper(row.card.name), LEFT)
		label(list, x, y, COLUMN, line, LETTER, CardArt.CREAM, row.card.chance, RIGHT)
		for n, text in row.lines do
			label(list, x, y + line + (n - 1) * smallLine, COLUMN, smallLine, SMALL, DIM, text, LEFT)
		end
		y += row.height * squeeze
	end
end

function CardOdds.isOpen(): boolean
	return curtain ~= nil and curtain.Visible
end
function CardOdds.close()
	if CardOdds.isOpen() then
		curtain.Visible = false
	end
end
-- count = how many cards are dealt
function CardOdds.open(newGroups: { Group }, count: number)
	groups = newGroups
	header.Text = if count == 1 then "CHANCES FOR THE CARD" else `CHANCES FOR EACH OF THE {count} CARDS`
	row:ClearAllChildren()
	table.clear(tabs)
	local width = (WIDTH - 2 * MARGIN - (#groups - 1) * GAP) / #groups
	local letter = LETTER
	for _, group in groups do
		letter = math.clamp((width - 12) // #group.name, 8, letter)
	end
	for i, group in groups do
		local plate = button(row, (i - 1) * (width + GAP), 0, width, TAB_HEIGHT, CardArt.GOLD, function()
			show(i)
		end)
		label(plate, 0, 6, width, 16, letter, Color3.new(1, 1, 1), string.upper(group.name), CENTER)
		label(plate, 0, 24, width, 16, letter, CardArt.CREAM, group.chance, CENTER)
		tabs[i] = { plate = plate, color = group.color or CardArt.NEW_WEAPON }
	end
	show(1)
	curtain.Visible = true
end

-- for a gamepad, which has to begin somewhere
function CardOdds.closeButton(): TextButton
	return cross
end

-- x, y = its middle
function CardOdds.place(x: number, y: number)
	panel.Position = UDim2.fromOffset(x, y)
end

function CardOdds.build(stage: GuiObject, z: number)
	curtain = Instance.new("TextButton")
	curtain.Name = "Odds"
	curtain.Text = ""
	curtain.AutoButtonColor = false
	curtain.Selectable = false
	curtain.BorderSizePixel = 0
	curtain.BackgroundColor3 = Color3.new(0, 0, 0)
	curtain.BackgroundTransparency = 0.5
	curtain.Size = UDim2.fromScale(1, 1)
	curtain.ZIndex = z
	curtain.Visible = false
	curtain.Activated:Connect(function()
		CardOdds.close()
	end)
	curtain.Parent = stage
	panel = Piksele.kostka(curtain, Piksele.PANEL, UDim2.new(), UDim2.fromOffset(WIDTH, HEIGHT))
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Active = true -- a click on the panel does not close it
	Piksele.obrys(panel, CardArt.EDGE, 4)
	Piksele.wypuklosc(panel, 4)
	header = label(panel, 0, 8, WIDTH, 28, 16, CardArt.GOLD, "", CENTER)
	local plate, hit = button(panel, WIDTH - 40, 8, 28, 28, Color3.fromRGB(205, 58, 54), CardOdds.close)
	label(plate, 0, 0, 28, 28, 16, Color3.new(1, 1, 1), "X", CENTER)
	cross = hit
	local function area(y: number, height: number): Frame
		local f = Piksele.kostka(panel, Color3.new(), UDim2.fromOffset(MARGIN, y), UDim2.fromOffset(WIDTH - 2 * MARGIN, height))
		f.BackgroundTransparency = 1
		return f
	end
	row, list = area(TAB_Y, TAB_HEIGHT), area(LIST_Y, LIST_HEIGHT)
	for _, line in NOTE do
		label(panel, 0, HEIGHT - line.up - 6, WIDTH, 12, SMALL, DIM, line.text, CENTER)
	end
end

return CardOdds
