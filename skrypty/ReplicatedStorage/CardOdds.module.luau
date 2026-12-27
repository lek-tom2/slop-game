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
local LIST_Y, LIST_HEIGHT = 98, 270
local NAME_SIZE, TEXT_SIZE = 14, 10
local COLUMN = (WIDTH - 2 * MARGIN - 24) / 2
local TEXT = Color3.fromRGB(226, 230, 246)
local DIM = Color3.fromRGB(160, 168, 200)
local NOTE = "PROBABILITIES ARE ROUNDED; TOTAL OF DISPLAYED\nINDIVIDUAL PROBABILITIES MAY NOT EQUAL 100%."

type Tab = { plate: Frame, color: Color3 }

local curtain: TextButton -- a click next to the panel closes it
local panel: Frame
local row: Frame -- of the tabs
local list: Frame
local header: TextLabel
local cross: TextButton
local groups: { Group } = {}
local tabs: { Tab } = {} -- one for each group

local function label(parent: GuiObject, x: number, y: number, w: number, h: number, size: number, color: Color3, text: string): TextLabel
	local l = CardArt.text(parent, size, color, 0)
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, h)
	l.Text = text
	return l
end

-- text cut into lines of at most this many letters
local function lines(text: string, longest: number): string
	local result: { string } = {}
	local line = ""
	for _, word in string.split(string.upper(text), " ") do
		if line ~= "" and #line + 1 + #word > longest then
			table.insert(result, line)
			line = word
		else
			line = if line == "" then word else line .. " " .. word
		end
	end
	table.insert(result, line)
	return table.concat(result, "\n")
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
		local text = if card.text then lines(card.text, COLUMN // TEXT_SIZE) else nil
		local tall = 18 + (if text then select(2, string.gsub(text, "\n", "")) * 12 + 14 else 0)
		rows[i] = { card = card, text = text, height = tall }
		height += tall
	end
	local squeeze = math.min(1, 2 * LIST_HEIGHT / (height + 40)) -- more cards than ever before
	local x, y = 0, 0
	for _, row in rows do
		if x == 0 and y > 0 and y + row.height * squeeze / 2 > height * squeeze / 2 then
			x, y = COLUMN + 24, 0
		end
		label(list, x, y, COLUMN, 18, NAME_SIZE, TEXT, string.upper(row.card.name)).TextXAlignment = Enum.TextXAlignment.Left
		label(list, x, y, COLUMN, 18, NAME_SIZE, CardArt.CREAM, row.card.chance).TextXAlignment = Enum.TextXAlignment.Right
		if row.text then
			local text = label(list, x, y + 18, COLUMN, row.height - 20, TEXT_SIZE, DIM, row.text)
			text.TextXAlignment = Enum.TextXAlignment.Left
			text.TextYAlignment = Enum.TextYAlignment.Top
			text.LineHeight = 1.2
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
	for i, group in groups do
		local plate = button(row, (i - 1) * (width + GAP), 0, width, TAB_HEIGHT, CardArt.GOLD, function()
			show(i)
		end)
		local name = string.upper(group.name)
		label(plate, 0, 6, width, 16, math.clamp(width // #name, 8, NAME_SIZE), Color3.new(1, 1, 1), name)
		label(plate, 0, 24, width, 16, NAME_SIZE, CardArt.CREAM, group.chance)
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
	header = label(panel, 0, 8, WIDTH, 28, 16, CardArt.GOLD, "")
	local plate, hit = button(panel, WIDTH - 40, 8, 28, 28, Color3.fromRGB(205, 58, 54), CardOdds.close)
	label(plate, 1, 0, 28, 28, 16, Color3.new(1, 1, 1), "X")
	cross = hit
	local function area(y: number, height: number): Frame
		local f = Piksele.kostka(panel, Color3.new(), UDim2.fromOffset(MARGIN, y), UDim2.fromOffset(WIDTH - 2 * MARGIN, height))
		f.BackgroundTransparency = 1
		return f
	end
	row, list = area(TAB_Y, TAB_HEIGHT), area(LIST_Y, LIST_HEIGHT)
	label(panel, 0, HEIGHT - 40, WIDTH, 30, TEXT_SIZE, DIM, NOTE).LineHeight = 1.3
end

return CardOdds
