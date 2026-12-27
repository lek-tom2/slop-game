--!strict
-- ReplicatedStorage.CardOdds: the list of chances: every quality, every card and every item from chests. The window with cards
-- opens it with ODDS next to SHUFFLE, the chest window with a click on a REMOVE that is bought or has to be bought first.
-- Uses of SHUFFLE and REMOVE can be bought for Robux, and Roblox wants the chances of everything they change to be shown before
-- it, as numbers that add up to 100% (https://create.roblox.com/docs/production/monetization/paid-random-items). SSS.LootOdds
-- counts them.
local RS = game:GetService("ReplicatedStorage")
local Piksele = require(RS:WaitForChild("Piksele")) :: any
local CardArt = require(RS:WaitForChild("CardArt"))

type Entry = { name: string, chance: string, text: string?, color: Color3? }
-- one quality, the cards that give a new weapon (without a color) or the items from chests (without a chance of the whole
-- group); the chances are ready to be written
export type Group = { name: string, color: Color3?, chance: string?, cards: { Entry } }

export type Tool = { left: number, buy: CardArt.Offer? } -- REMOVE as the server describes it
export type List = {
	-- cards = how many are dealt, nil when there are none on the table; first = the group that is shown first; tool = what the
	-- button under the list is: REMOVE with its uses, or BUY when none are left
	open: (groups: { Group }, cards: number?, first: number?, tool: Tool?) -> (),
	close: () -> (),
	isOpen: () -> boolean,
	closeButton: () -> TextButton, -- for a gamepad, which has to begin somewhere
	place: (x: number, y: number) -> (), -- where its middle is
}

local CardOdds = {}

local WIDTH, HEIGHT = 690, 414
local MARGIN, GAP = 14, 6
local TAB_Y, TAB_HEIGHT = 40, 46
local LIST_Y, LIST_HEIGHT = 98, 248
local COLUMN = (WIDTH - 2 * MARGIN - 24) / 2
local LETTER, SMALL = 14, 10 -- how wide the letters are (RS.CardArt): names and chances, and everything under them
local LINE, SMALL_LINE = 18, 12 -- from one line of these letters to the next
local SHOP = CardArt.BUTTON_HEIGHT + 14 -- the panel with a button under the list is so much taller
CardOdds.WIDTH, CardOdds.HEIGHT = WIDTH + 8, HEIGHT + SHOP + 8 -- with its outline
local TEXT = Color3.fromRGB(226, 230, 246)
local DIM = Color3.fromRGB(160, 168, 200)
local CHESTS = Color3.fromRGB(176, 112, 52)
local LEFT, CENTER, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local NOTE = { -- y = the middle of the line
	{ y = 355, text = "REMOVE SETS THE CHANCE OF A NEW CARD OR AN ITEM TO 0%" }, -- its effect in numbers, Roblox wants this too
	{ y = 368, text = "FOR THIS RUN. THE OTHERS SHARE IT. OWNED CARDS STAY." },
	{ y = 385, text = "PROBABILITIES ARE ROUNDED; TOTAL OF DISPLAYED" }, -- these are the words of Roblox
	{ y = 398, text = "INDIVIDUAL PROBABILITIES MAY NOT EQUAL 100%." },
}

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

-- an invisible button over all of this place
local function hitArea(parent: GuiObject, click: () -> ()): TextButton
	local hit = Instance.new("TextButton")
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = parent.ZIndex + 1
	hit.Activated:Connect(function()
		click()
	end)
	hit.Parent = parent
	return hit
end
local function button(parent: GuiObject, x: number, y: number, w: number, h: number, color: Color3, click: () -> ()): (Frame, TextButton)
	local f: Frame = Piksele.kostka(parent, color, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h))
	Piksele.wypuklosc(f, 4)
	return f, hitArea(f, click)
end

-- the entries of one group in two columns
local function fill(list: Frame, entries: { Entry })
	list:ClearAllChildren()
	local rows, height = {}, 0
	for i, entry in entries do
		local lines = if entry.text then cut(entry.text, COLUMN // SMALL - 1) else {}
		local tall = LINE + (if #lines > 0 then #lines * SMALL_LINE + 4 else 0)
		rows[i] = { entry = entry, lines = lines, height = tall }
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
		label(list, x, y, COLUMN, line, LETTER, row.entry.color or TEXT, string.upper(row.entry.name), LEFT)
		label(list, x, y, COLUMN, line, LETTER, CardArt.CREAM, row.entry.chance, RIGHT)
		for n, text in row.lines do
			label(list, x, y + line + (n - 1) * smallLine, COLUMN, smallLine, SMALL, DIM, text, LEFT)
		end
		y += row.height * squeeze
	end
end

-- Makes a closed list in this frame. With click it has a button under the list, which calls it; outlines are for the letters on
-- that button (CardArt.setScale).
function CardOdds.new(stage: GuiObject, z: number, click: (() -> ())?, outlines: CardArt.Outlines?): List
	local curtain = Instance.new("TextButton") -- a click next to the panel closes it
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
	local function close()
		curtain.Visible = false
	end
	curtain.Activated:Connect(close)
	curtain.Parent = stage

	local panel: Frame = Piksele.kostka(curtain, Piksele.PANEL, UDim2.new(), UDim2.fromOffset(WIDTH, HEIGHT + if click then SHOP else 0))
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Active = true -- a click on the panel does not close it
	Piksele.obrys(panel, CardArt.EDGE, 4)
	Piksele.wypuklosc(panel, 4)
	local header = label(panel, 0, 8, WIDTH, 28, 16, CardArt.GOLD, "", CENTER)
	local corner, cross = button(panel, WIDTH - 40, 8, 28, 28, Color3.fromRGB(205, 58, 54), close)
	label(corner, 0, 0, 28, 28, 16, Color3.new(1, 1, 1), "X", CENTER)
	local function area(y: number, height: number): Frame
		local f = Piksele.kostka(panel, Color3.new(), UDim2.fromOffset(MARGIN, y), UDim2.fromOffset(WIDTH - 2 * MARGIN, height))
		f.BackgroundTransparency = 1
		return f
	end
	local tabRow, list = area(TAB_Y, TAB_HEIGHT), area(LIST_Y, LIST_HEIGHT)
	for _, line in NOTE do
		label(panel, 0, line.y - 6, WIDTH, 12, SMALL, DIM, line.text, CENTER)
	end

	local shop: { CardArt.Button } = {} -- one of them is seen
	local shown: Tool? = nil
	local hover, pressed = false, false
	local function dressShop()
		for _, b in shop do
			local tool = shown
			b.root.Visible = tool ~= nil and b.kind == (if tool.buy then "buy" else "remove")
			if tool and b.root.Visible then
				CardArt.dressButton(b, { price = 0, left = tool.left, buy = tool.buy, hover = if hover then 1 else 0, pressed = pressed })
			end
		end
	end
	for _, kind in if click then { "buy", "remove" } else {} do
		local new = CardArt.newButton(panel, kind, outlines)
		new.root.Position = UDim2.fromOffset(WIDTH / 2, HEIGHT)
		table.insert(shop, new)
		local hit = hitArea(new.root, click :: () -> ())
		local function look(over: boolean, down: boolean)
			return function()
				hover, pressed = over, down
				dressShop()
			end
		end
		hit.MouseEnter:Connect(look(true, false))
		hit.MouseLeave:Connect(look(false, false))
		hit.MouseButton1Down:Connect(look(true, true))
		hit.MouseButton1Up:Connect(look(true, false))
	end

	local groups: { Group } = {}
	local tabs: { { plate: Frame, color: Color3 } } = {} -- one for each group
	local dealt: number? = nil
	local function show(number: number)
		for i, tab in tabs do
			tab.plate.BackgroundColor3 = tab.color:Lerp(Piksele.PANEL, if i == number then 0.25 else 0.7)
		end
		header.Text = if not groups[number].chance
			then "CHANCES FOR THE NEXT CHEST"
			elseif not dealt then "CHANCES FOR EACH CARD OF THE NEXT LEVEL"
			elseif dealt == 1 then "CHANCES FOR THE CARD"
			else `CHANCES FOR EACH OF THE {dealt} CARDS`
		fill(list, groups[number].cards)
	end
	local function open(newGroups: { Group }, cards: number?, first: number?, tool: Tool?)
		groups, dealt, shown = newGroups, cards, tool
		tabRow:ClearAllChildren()
		table.clear(tabs)
		local width = (WIDTH - 2 * MARGIN - (#groups - 1) * GAP) / #groups
		local letter = LETTER
		for _, group in groups do
			letter = math.clamp((width - 12) // #group.name, 8, letter)
		end
		for i, group in groups do
			local plate = button(tabRow, (i - 1) * (width + GAP), 0, width, TAB_HEIGHT, CardArt.GOLD, function()
				show(i)
			end)
			label(plate, 0, if group.chance then 6 else 15, width, 16, letter, Color3.new(1, 1, 1), string.upper(group.name), CENTER)
			if group.chance then
				label(plate, 0, 24, width, 16, letter, CardArt.CREAM, group.chance, CENTER)
			end
			tabs[i] = { plate = plate, color = group.color or if group.chance then CardArt.NEW_WEAPON else CHESTS }
		end
		show(math.clamp(first or 1, 1, #groups))
		dressShop()
		curtain.Visible = true
	end
	return {
		open = open,
		close = close,
		isOpen = function()
			return curtain.Visible
		end,
		closeButton = function()
			return cross
		end,
		place = function(x, y)
			panel.Position = UDim2.fromOffset(x, y)
		end,
	}
end

return CardOdds
