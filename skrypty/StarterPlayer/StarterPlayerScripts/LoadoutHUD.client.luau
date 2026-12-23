-- StarterPlayerScripts.LoadoutHUD: 4 weapon slots, 4 upgrade slots, HP and shield (top left),
-- chest items without a limit (bottom) and a stats drawer on the right edge. The drawer opens
-- while the mouse is over its tab (tap on touch screens, D-pad up on a gamepad), without pausing.
-- Data: player attributes "Loadout" (JSON) and "Pancerz", both set by the server.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Piksele = require(RS:WaitForChild("Piksele"))
local ItemIcons = require(RS:WaitForChild("ItemIcons"))

local player = Players.LocalPlayer

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) -- we draw our own HP bar

local SLOTS = 4
local WEAPON_SIZE, WEAPON_GAP = 58, 10
local UPGRADE_SIZE, UPGRADE_GAP = 36, 11
local ITEM_WIDTH, ITEM_HEIGHT, ITEM_GAP = 40, 44, 5
local TEXT_SIZE = 18
local WIDTH = SLOTS * WEAPON_SIZE + (SLOTS - 1) * WEAPON_GAP
local MAX_ARMOR = 0.8 -- the same cap as in SSS.Moby

local GOLD = Color3.fromRGB(255, 220, 90)

-- "crystal" frames: stepped corners and gradients, stops are { position, color }
local DARK = Color3.fromRGB(11, 10, 24)
local PLATE_BACK = Color3.fromRGB(23, 20, 40)
local BAR_BACK = Color3.fromRGB(36, 28, 52)
local function rgb(a, b, c)
	return Color3.fromRGB(a, b, c)
end
local WEAPON_EDGE = { { 0, rgb(255, 226, 122) }, { 0.55, rgb(255, 122, 47) }, { 1, rgb(201, 42, 74) } }
local UPGRADE_EDGE = { { 0, rgb(168, 251, 255) }, { 0.55, rgb(74, 168, 255) }, { 1, rgb(123, 77, 255) } }
local EMPTY_EDGE = { { 0, rgb(86, 91, 128) }, { 1, rgb(48, 51, 78) } }
local SLOT_DEEP = rgb(16, 15, 34)
local WEAPON_INNER = { { 0, rgb(56, 30, 46) }, { 0.4, rgb(90, 42, 58) }, { 1, SLOT_DEEP } }
local UPGRADE_INNER = { { 0, rgb(30, 36, 78) }, { 0.4, rgb(43, 53, 112) }, { 1, SLOT_DEEP } }
local EMPTY_INNER = { { 0, rgb(22, 22, 40) }, { 0.4, rgb(28, 29, 48) }, { 1, SLOT_DEEP } }

-- own 12x12 pixel art, one entry per weapon id in SSS.Ataki
local PALETTE = {
	B = Color3.fromRGB(50, 150, 255),
	L = Color3.fromRGB(150, 220, 255),
	W = Color3.fromRGB(245, 245, 245),
	Y = Color3.fromRGB(255, 205, 50),
	G = Color3.fromRGB(130, 135, 150),
	R = Color3.fromRGB(225, 55, 75),
	P = Color3.fromRGB(255, 150, 160),
	N = Color3.fromRGB(150, 95, 55),
	D = Color3.fromRGB(95, 60, 40),
	K = Color3.fromRGB(25, 25, 35),
}
local WEAPON_ICONS = {
	Pocisk = {
		"............",
		"......BBBB..",
		".....BLLBBB.",
		"....BLWLBBBB",
		"..B.BLLBBBBB",
		".BB.BBBBBBBB",
		"..BB.BBBBBB.",
		"BBB...BBBB..",
		".BB.........",
		"B..B........",
		"..B.........",
		"............",
	},
	Aura = {
		"....YYYY....",
		"..YY....YY..",
		".Y........Y.",
		".Y...YY...Y.",
		"Y...YWWY...Y",
		"Y..YWWWWY..Y",
		"Y..YWWWWY..Y",
		"Y...YWWY...Y",
		".Y...YY...Y.",
		".Y........Y.",
		"..YY....YY..",
		"....YYYY....",
	},
	Ciecie = {
		"........WWW.",
		"......WWWWW.",
		".....WWWWG..",
		"....WWWG....",
		"...WWWG.....",
		"..WWWG......",
		"..WWG.......",
		".WWWG.......",
		".WWG........",
		".WG.........",
		".G..........",
		"............",
	},
}

-- one entry per upgrade id in SSS.Ataki
local UPGRADE_ICONS = {
	Buty = {
		"............",
		"..NNNN......",
		"..NNNN......",
		"..NNNN......",
		"..NNNN......",
		"..NNNN......",
		"..NNNNN.....",
		"..NNNNNNN...",
		"..NNNNNNNNN.",
		"..NNNNNNNNNN",
		"..DDDDDDDDDD",
		"............",
	},
	Serce = {
		"............",
		".RRR....RRR.",
		"RPPRR..RRRRR",
		"RPRRRRRRRRRR",
		"RRRRRRRRRRRR",
		"RRRRRRRRRRRR",
		".RRRRRRRRRR.",
		"..RRRRRRRR..",
		"...RRRRRR...",
		"....RRRR....",
		".....RR.....",
		"............",
	},
	Sila = {
		".....WW.....",
		"....WWWW....",
		"....WWGW....",
		"....WWGW....",
		"....WWGW....",
		"....WWGW....",
		"....WWGW....",
		"..YYYYYYYY..",
		".....NN.....",
		".....NN.....",
		"....YYYY....",
		"............",
	},
	Zegar = {
		"....YYYY....",
		"..YYWWWWYY..",
		".YWWWKWWWWY.",
		".YWWWKWWWWY.",
		"YWWWWKWWWWWY",
		"YWWWWKWWWWWY",
		"YWWWWKKKKWWY",
		"YWWWWWWWWWWY",
		".YWWWWWWWWY.",
		".YWWWWWWWWY.",
		"..YYWWWWYY..",
		"....YYYY....",
	},
}

local gui = Instance.new("ScreenGui")
gui.Name = "LoadoutHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = -1 -- under the game windows (cards, chest)
gui.Parent = player:WaitForChild("PlayerGui")

local function box(parent, position, size, color)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color or Piksele.CIEMNY
	f.Position = position
	f.Size = size
	f.Parent = parent
	return f
end

local function label(parent, position, size, textSize, text)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = position
	t.Size = size
	t.FontFace = Piksele.CZCIONKA
	t.TextSize = textSize
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeColor3 = Color3.new(0, 0, 0)
	t.TextStrokeTransparency = 0
	t.Text = text or ""
	t.ZIndex = parent:IsA("GuiObject") and parent.ZIndex + 1 or 1
	t.Parent = parent
	return t
end

local scales = {}
local function group(name, anchor, size)
	local f = box(gui, UDim2.new(), size)
	f.Name = name
	f.AnchorPoint = anchor
	f.BackgroundTransparency = 1
	local scale = Instance.new("UIScale")
	scale.Parent = f
	table.insert(scales, scale)
	return f
end

local function sample(stops, t)
	for i = 2, #stops do
		if t <= stops[i][1] then
			local a, b = stops[i - 1], stops[i]
			return a[2]:Lerp(b[2], math.clamp((t - a[1]) / (b[1] - a[1]), 0, 1))
		end
	end
	return stops[#stops][2]
end

-- the part of a gradient between positions a and b, as a ColorSequence
local function slice(stops, a, b)
	local keys = { ColorSequenceKeypoint.new(0, sample(stops, a)) }
	for _, stop in stops do
		if stop[1] > a and stop[1] < b then
			table.insert(keys, ColorSequenceKeypoint.new((stop[1] - a) / (b - a), stop[2]))
		end
	end
	table.insert(keys, ColorSequenceKeypoint.new(1, sample(stops, b)))
	return ColorSequence.new(keys)
end

-- a rectangle with two-step corners of size c, made of three frames that fill the holder.
-- colors is a Color3 or gradient stops; horizontal turns the gradient left to right.
local function crystal(parent, position, size, c, colors, horizontal)
	local holder = box(parent, position, size)
	holder.BackgroundTransparency = 1
	local half = c // 2
	for _, inset in { { c, 0 }, { half, half }, { 0, c } } do
		local x, y = inset[1], inset[2]
		local part = box(holder, UDim2.fromOffset(x, y), UDim2.new(1, -2 * x, 1, -2 * y), Color3.new(1, 1, 1))
		if typeof(colors) == "Color3" then
			part.BackgroundColor3 = colors
		else
			local gradient = Instance.new("UIGradient")
			local edge = horizontal and 0 or y / math.max(size.Y.Offset, 1)
			gradient.Color = slice(colors, edge, 1 - edge)
			gradient.Rotation = horizontal and 0 or 90
			gradient.Parent = part
		end
	end
	return holder
end

local function pixelArt(parent, rows, position, pixel, shadow)
	local holder = box(parent, position, UDim2.fromOffset(12 * pixel, 12 * pixel))
	holder.BackgroundTransparency = 1
	for y, row in rows do
		local x = 1
		while x <= #row do
			local char = row:sub(x, x)
			local last = x
			while last < #row and row:sub(last + 1, last + 1) == char do
				last += 1
			end
			if PALETTE[char] then
				local part = box(holder, UDim2.fromOffset((x - 1) * pixel, (y - 1) * pixel), UDim2.fromOffset((last - x + 1) * pixel, pixel), shadow and Color3.new(0, 0, 0) or PALETTE[char])
				part.BackgroundTransparency = shadow and 0.45 or 0
			end
			x = last + 1
		end
	end
	return holder
end

---------------------------------------------------------------- HP and shield
local left = group("Left", Vector2.zero, UDim2.fromOffset(WIDTH, 172))

local BAR_X = 56
local function bar(y, width, height, colors)
	local size = UDim2.fromOffset(width, height)
	crystal(left, UDim2.fromOffset(BAR_X - 2, y - 2), UDim2.fromOffset(width + 4, height + 4), 6, DARK)
	local back = crystal(left, UDim2.fromOffset(BAR_X, y), size, 5, BAR_BACK)
	-- the fill keeps its full shape and is cut off at the current value
	local fill = box(back, UDim2.new(), UDim2.fromScale(0, 1))
	fill.BackgroundTransparency = 1
	fill.ClipsDescendants = true
	local full = crystal(fill, UDim2.new(), size, 5, colors, true)
	local shine = box(full, UDim2.fromOffset(5, 0), UDim2.new(1, -10, 0, 4), Color3.new(1, 1, 1))
	shine.BackgroundTransparency = 0.65
	local text = label(left, UDim2.fromOffset(BAR_X, y), size, TEXT_SIZE)
	text.ZIndex = 3
	return fill, text
end

local hpFill, hpText = bar(128, WIDTH - BAR_X, 22, { { 0, rgb(163, 18, 58) }, { 1, rgb(255, 79, 109) } })
local shieldFill, shieldText = bar(156, WIDTH - BAR_X - 40, 14, { { 0, rgb(29, 95, 208) }, { 1, rgb(111, 227, 255) } })

-- the big heart in front of the bars
local heart = box(left, UDim2.fromOffset(0, 122), UDim2.fromOffset(48, 48))
heart.BackgroundTransparency = 1
heart.ZIndex = 4
crystal(heart, UDim2.fromOffset(-2, -2), UDim2.fromOffset(52, 52), 8, DARK)
crystal(heart, UDim2.new(), UDim2.fromOffset(48, 48), 8, WEAPON_EDGE)
crystal(heart, UDim2.fromOffset(3, 3), UDim2.fromOffset(42, 42), 6, PLATE_BACK)
pixelArt(heart, UPGRADE_ICONS.Serce, UDim2.fromOffset(6, 7), 3)

local function updateShield()
	local armor = player:GetAttribute("Pancerz") or 0
	shieldFill.Size = UDim2.fromScale(math.clamp(armor / MAX_ARMOR, 0, 1), 1)
	shieldText.Text = string.format("%d%%", math.round(math.min(armor, MAX_ARMOR) * 100))
end

---------------------------------------------------------------- weapon and upgrade slots
local function slot(x, y, size, edge, inner)
	local f = box(left, UDim2.fromOffset(x, y), UDim2.fromOffset(size, size))
	f.BackgroundTransparency = 1
	return { frame = f, size = size, edge = edge, inner = inner }
end

-- draws the frame again; icon and level are nil for an empty slot
local function drawSlot(s, icon, pixel, level)
	s.frame:ClearAllChildren()
	local size = s.size
	local big = size == WEAPON_SIZE
	local c = big and 8 or 6
	local filled = icon ~= nil
	crystal(s.frame, UDim2.fromOffset(-2, -2), UDim2.fromOffset(size + 4, size + 4), c, DARK)
	crystal(s.frame, UDim2.new(), UDim2.fromOffset(size, size), c, filled and s.edge or EMPTY_EDGE)
	crystal(s.frame, UDim2.fromOffset(3, 3), UDim2.fromOffset(size - 6, size - 6), c - 2, filled and s.inner or EMPTY_INNER)
	if not filled then
		return
	end
	local offset = (size - 12 * pixel) // 2
	pixelArt(s.frame, icon, UDim2.fromOffset(offset, offset + 1), pixel, true)
	pixelArt(s.frame, icon, UDim2.fromOffset(offset, offset - 2), pixel)

	-- level plate hanging from the bottom edge
	local width, height = big and 30 or 22, big and 15 or 14
	local plate = box(s.frame, UDim2.fromOffset((size - width) // 2, size - height + 6), UDim2.fromOffset(width, height))
	plate.BackgroundTransparency = 1
	crystal(plate, UDim2.fromOffset(-2, -2), UDim2.fromOffset(width + 4, height + 4), 6, DARK)
	crystal(plate, UDim2.new(), UDim2.fromOffset(width, height), 5, s.edge)
	crystal(plate, UDim2.fromOffset(2, 2), UDim2.fromOffset(width - 4, height - 4), 4, PLATE_BACK)
	local number = label(plate, UDim2.fromOffset(1, big and -2 or -1), UDim2.fromScale(1, 1), big and TEXT_SIZE or 16, tostring(level))
	number.ZIndex = 2
end

local function cornerText(parent, text)
	local t = label(parent, UDim2.new(0, 0, 1, -18), UDim2.new(1, -3, 0, 18), TEXT_SIZE, text)
	t.TextXAlignment = Enum.TextXAlignment.Right
	return t
end

local weaponSlots, upgradeSlots = {}, {}
for i = 1, SLOTS do
	weaponSlots[i] = slot((i - 1) * (WEAPON_SIZE + WEAPON_GAP), 0, WEAPON_SIZE, WEAPON_EDGE, WEAPON_INNER)
	upgradeSlots[i] = slot((i - 1) * (UPGRADE_SIZE + UPGRADE_GAP), 74, UPGRADE_SIZE, UPGRADE_EDGE, UPGRADE_INNER)
end

---------------------------------------------------------------- items: no limit, rows grow upwards
local bottom = group("Items", Vector2.new(0.5, 1), UDim2.new())
bottom.Position = UDim2.new(0.5, 0, 1, -12)
local holder = box(bottom, UDim2.new(), UDim2.fromScale(1, 1))
holder.BackgroundTransparency = 1
local FADE = Piksele.schodki(NumberSequence.new(1, 0.2), 5)
local itemList = {}
local maxItemsWidth = 520

local function layoutItems()
	holder:ClearAllChildren()
	local step, rowStep = ITEM_WIDTH + ITEM_GAP, ITEM_HEIGHT + ITEM_GAP
	local perRow = math.max(1, math.floor((maxItemsWidth + ITEM_GAP) / step))
	local rows = math.ceil(#itemList / perRow)
	local width = math.max(math.min(#itemList, perRow) * step - ITEM_GAP, 0)
	bottom.Size = UDim2.fromOffset(width, math.max(rows * rowStep - ITEM_GAP, 0))
	for i, item in itemList do
		local row = (i - 1) // perRow
		local inRow = math.min(perRow, #itemList - row * perRow)
		local x = (width - (inRow * step - ITEM_GAP)) // 2 + ((i - 1) % perRow) * step
		local cell = box(holder, UDim2.fromOffset(x, (rows - 1 - row) * rowStep), UDim2.fromOffset(ITEM_WIDTH, ITEM_HEIGHT))
		cell.BackgroundTransparency = 1
		local back = box(cell, UDim2.new(), UDim2.fromScale(1, 1))
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = FADE
		fade.Parent = back
		local line = box(cell, UDim2.new(0, 0, 1, -4), UDim2.new(1, 0, 0, 4), Color3.fromHex(item.color))
		line.ZIndex = 2
		if item.icon and item.icon ~= "" then
			local image = Instance.new("ImageLabel")
			image.BackgroundTransparency = 1
			image.Image = item.icon
			image.Position = UDim2.fromOffset(4, 4)
			image.Size = UDim2.fromOffset(32, 32)
			image.ZIndex = 2
			image.Parent = cell
		else
			local emoji = label(cell, UDim2.fromOffset(0, 4), UDim2.new(1, 0, 0, 30), 28, ItemIcons.forItem(item.name, 1))
			emoji.TextStrokeTransparency = 1
		end
		local count = cornerText(cell, tostring(item.count))
		count.Position = UDim2.new(0, 2, 1, -18)
		count.ZIndex = 3
	end
end

---------------------------------------------------------------- stats drawer on the right edge
local PANEL_WIDTH, TAB_WIDTH, TAB_HEIGHT, TAB_Y = 280, 30, 116, 40

local drawer = group("StatsDrawer", Vector2.new(1, 0), UDim2.fromOffset(TAB_WIDTH + PANEL_WIDTH, TAB_Y + TAB_HEIGHT))

local tab = box(drawer, UDim2.fromOffset(0, TAB_Y), UDim2.fromOffset(TAB_WIDTH, TAB_HEIGHT))
tab.Name = "Tab"
tab.BackgroundTransparency = 1
tab.Active = true
tab.ZIndex = 2
crystal(tab, UDim2.fromOffset(-2, -2), UDim2.fromOffset(TAB_WIDTH + 6, TAB_HEIGHT + 4), 8, DARK)
crystal(tab, UDim2.new(), UDim2.fromOffset(TAB_WIDTH + 4, TAB_HEIGHT), 8, UPGRADE_EDGE)
crystal(tab, UDim2.fromOffset(3, 3), UDim2.fromOffset(TAB_WIDTH + 1, TAB_HEIGHT - 6), 6, PLATE_BACK)
local tabText = label(tab, UDim2.fromOffset(1, 0), UDim2.fromScale(1, 1), 16, "S\nT\nA\nT\nS")
tabText.ZIndex = 2

local panel = box(drawer, UDim2.fromOffset(TAB_WIDTH, 0), UDim2.new(0, PANEL_WIDTH, 1, 0))
panel.Name = "Stats"
panel.BackgroundTransparency = 1
panel.Visible = false
crystal(panel, UDim2.new(), UDim2.fromScale(1, 1), 8, rgb(74, 168, 255))
crystal(panel, UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6), 6, PLATE_BACK)
local list = Instance.new("ScrollingFrame") -- scrolls when the screen is too short for every row
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.Position = UDim2.fromOffset(0, 3)
list.Size = UDim2.new(1, -3, 1, -6)
list.ZIndex = 2
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.ScrollBarThickness = 6
list.CanvasSize = UDim2.new()
list.Parent = panel
local layout = Instance.new("UIListLayout")
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list
local padding = Instance.new("UIPadding")
padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
padding.Parent = list

local loadout = { weapons = {}, items = {}, upgrades = {} }
local maxHealth = 100
local contentHeight, maxPanelHeight = 0, math.huge

local open = false

local function sizePanel()
	local height = math.max(math.min(contentHeight + 6, maxPanelHeight), TAB_Y + TAB_HEIGHT)
	drawer.Size = UDim2.fromOffset(TAB_WIDTH + PANEL_WIDTH, height)
	list.CanvasSize = UDim2.fromOffset(0, contentHeight)
end

local function updatePanel()
	if not open then
		return
	end
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local order = 0
	contentHeight = 16 -- top and bottom padding
	local function line(height)
		order += 1
		contentHeight += height
		local f = box(list, UDim2.new(), UDim2.new(1, 0, 0, height))
		f.BackgroundTransparency = 1
		f.LayoutOrder = order
		return f
	end
	local function header(text)
		local t = label(line(30), UDim2.new(), UDim2.fromScale(1, 1), TEXT_SIZE, text)
		t.TextColor3 = GOLD
	end
	local function row(name, value)
		local f = line(20)
		local a = label(f, UDim2.new(), UDim2.fromScale(1, 1), TEXT_SIZE, name)
		a.TextXAlignment = Enum.TextXAlignment.Left
		local b = label(f, UDim2.new(), UDim2.fromScale(1, 1), TEXT_SIZE, tostring(value))
		b.TextXAlignment = Enum.TextXAlignment.Right
	end

	local stats = loadout.stats
	if not stats then
		return
	end
	local function times(x)
		return string.format("x%.2f", x)
	end
	header("STATS")
	row("Max HP", math.floor(maxHealth))
	row("Shield", string.format("%d%%", math.round((player:GetAttribute("Pancerz") or 0) * 100)))
	row("HP per kill", stats.hpPerKill)
	row("Damage", times(stats.damage))
	row("Attack speed", string.format("%d%%", math.round(stats.attackSpeed * 100)))
	row("Extra bolts", stats.extraBolts)
	row("Move speed", times(stats.moveSpeed))
	row("Gold bonus", times(stats.gold))
	row("Pickup range", stats.pickupRange)
	row("Chests opened", stats.chests)
	if #loadout.upgrades > 0 then
		header("UPGRADES")
		for _, u in loadout.upgrades do
			row(u.name, u.level)
		end
	end
	if #loadout.items > 0 then
		header("ITEMS")
		for _, item in loadout.items do
			row(item.name, "x" .. item.count)
		end
	end
	sizePanel()
end

local restY = 68 -- top of the drawer, set by layoutScreen
local tween

local function drawerPosition()
	-- closed: the panel is past the screen edge and only the tab shows
	return UDim2.new(1, open and 0 or PANEL_WIDTH * drawer.UIScale.Scale, 0, restY)
end

local function setOpen(value)
	if open == value then
		return
	end
	open = value
	if open then
		panel.Visible = true
		updatePanel()
	end
	if tween then
		tween:Cancel()
	end
	tween = TweenService:Create(drawer, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = drawerPosition() })
	tween.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed and not open then
			panel.Visible = false
		end
	end)
	tween:Play()
end

-- mouse: open while the pointer is over the tab, stay open while it is over the drawer
local function isOver(frame, point)
	local position = frame.AbsolutePosition - gui.AbsolutePosition
	local size = frame.AbsoluteSize
	return point.X >= position.X and point.X <= position.X + size.X and point.Y >= position.Y and point.Y <= position.Y + size.Y
end
local lastHover = 0
RunService.RenderStepped:Connect(function()
	if UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse then
		return
	end
	if isOver(open and drawer or tab, UserInputService:GetMouseLocation()) then
		lastHover = os.clock()
		setOpen(true)
	elseif os.clock() - lastHover > 0.25 then
		setOpen(false)
	end
end)

-- touch screens have no pointer, so a tap on the tab opens and closes it.
-- The tap area is wider than the tab, so a finger can hit it on a small screen.
local tapArea = box(tab, UDim2.fromOffset(-34, 0), UDim2.new(1, 34, 1, 0))
tapArea.BackgroundTransparency = 1
tapArea.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		setOpen(not open)
	end
end)

local context = Instance.new("InputContext")
context.Name = "StatsPanel"
local action = Instance.new("InputAction")
action.Name = "Toggle"
action.Type = Enum.InputActionType.Bool
local binding = Instance.new("InputBinding")
binding.KeyCode = Enum.KeyCode.DPadUp
binding.Parent = action
action.Pressed:Connect(function()
	setOpen(not open)
end)
action.Parent = context
context.Parent = RS
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	setOpen(false)
end)

---------------------------------------------------------------- data
local function updateLoadout()
	local json = player:GetAttribute("Loadout")
	if not json then
		return
	end
	loadout = HttpService:JSONDecode(json)
	for i = 1, SLOTS do
		local weapon, s = loadout.weapons[i], weaponSlots[i]
		drawSlot(s, weapon and (WEAPON_ICONS[weapon.id] or {}), 3, weapon and weapon.level)

		local upgrade, u = loadout.upgrades[i], upgradeSlots[i]
		drawSlot(u, upgrade and (UPGRADE_ICONS[upgrade.id] or {}), 2, upgrade and upgrade.level)
	end
	itemList = loadout.items
	layoutItems()
	updatePanel()
end

local function bindCharacter(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	local function updateHealth()
		maxHealth = humanoid.MaxHealth
		hpFill.Size = UDim2.fromScale(math.clamp(humanoid.Health / math.max(maxHealth, 1), 0, 1), 1)
		hpText.Text = string.format("%d/%d", math.ceil(humanoid.Health), math.floor(maxHealth))
	end
	humanoid.HealthChanged:Connect(updateHealth)
	humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(function()
		updateHealth()
		updatePanel()
	end)
	updateHealth()
end

---------------------------------------------------------------- layout
-- the top bar (ReplicatedStorage.PasekHUD) is as tall as Roblox's top bar, or 58 px without it
local function layoutScreen()
	local size = gui.AbsoluteSize
	if size.X == 0 then
		return
	end
	local inset = GuiService.TopbarInset
	local barHeight = inset.Width > 0 and math.max(inset.Max.Y, 44) or 58
	local factor = math.clamp(math.min(size.X / 960, size.Y / 640), 0.65, 1)
	for _, scale in scales do
		scale.Scale = factor
	end
	left.Position = UDim2.fromOffset(14, barHeight + 10)
	restY = barHeight + 10
	-- on touch screens the panel ends above the jump button
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local bottomMargin = touch and size.Y * 0.28 or 14
	maxPanelHeight = math.max(120, (size.Y - barHeight - 10 - bottomMargin) / factor)
	sizePanel()
	drawer.Position = drawerPosition()
	maxItemsWidth = math.min(520, size.X * 0.46 / factor) -- leaves room for the thumbstick and jump button
	layoutItems()
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutScreen)
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(layoutScreen)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layoutScreen)
layoutScreen()

player:GetAttributeChangedSignal("Loadout"):Connect(updateLoadout)
player:GetAttributeChangedSignal("Pancerz"):Connect(function()
	updateShield()
	updatePanel()
end)
player.CharacterAdded:Connect(bindCharacter)
updateShield()
updateLoadout()
if player.Character then
	task.spawn(bindCharacter, player.Character)
end
