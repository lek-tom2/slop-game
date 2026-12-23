-- StarterPlayerScripts.LoadoutHUD: 4 weapon slots, 4 upgrade slots, HP and shield (top left),
-- chest items without a limit (bottom) and a stats panel opened with STATS (C / D-pad up).
-- The panel does not pause the game.
-- Data: player attributes "Loadout" (JSON) and "Pancerz", both set by the server.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Piksele = require(RS:WaitForChild("Piksele"))
local ItemIcons = require(RS:WaitForChild("ItemIcons"))

local player = Players.LocalPlayer

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) -- we draw our own HP bar

local SLOTS = 4
local WEAPON_SIZE, WEAPON_GAP = 58, 7
local UPGRADE_SIZE, UPGRADE_GAP = 36, 6
local ITEM_WIDTH, ITEM_HEIGHT, ITEM_GAP = 40, 44, 5
local TEXT_SIZE = 18
local WIDTH = SLOTS * WEAPON_SIZE + (SLOTS - 1) * WEAPON_GAP
local MAX_ARMOR = 0.8 -- the same cap as in SSS.Moby

local EMPTY_EDGE = Color3.fromRGB(70, 74, 86)
local SLOT_EDGE = Color3.fromRGB(201, 203, 224)
local SLOT_BACK = Color3.fromRGB(35, 40, 73)
local GOLD = Color3.fromRGB(255, 220, 90)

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

local function paint(outline, color)
	for _, side in outline do
		side.BackgroundColor3 = color
	end
end

---------------------------------------------------------------- HP and shield
local left = group("Left", Vector2.zero, UDim2.fromOffset(WIDTH, 208))

local function bar(y, height, color, textSize)
	local back = box(left, UDim2.fromOffset(0, y), UDim2.fromOffset(WIDTH, height))
	Piksele.obrys(back, Piksele.CIEMNY, 3)
	local fill = box(back, UDim2.new(), UDim2.fromScale(0, 1), color)
	fill.ZIndex = 2
	local shade = box(fill, UDim2.new(0, 0, 1, -(height // 4)), UDim2.new(1, 0, 0, height // 4), Color3.new(0, 0, 0))
	shade.BackgroundTransparency = 0.72
	shade.ZIndex = 2
	local text = label(back, UDim2.new(), UDim2.fromScale(1, 1), textSize)
	text.ZIndex = 3
	return fill, text
end

local hpFill, hpText = bar(118, 24, Color3.fromRGB(217, 48, 74), TEXT_SIZE)
local shieldFill, shieldText = bar(152, 18, Color3.fromRGB(56, 182, 255), TEXT_SIZE)

local function updateShield()
	local armor = player:GetAttribute("Pancerz") or 0
	shieldFill.Size = UDim2.fromScale(math.clamp(armor / MAX_ARMOR, 0, 1), 1)
	shieldText.Text = string.format("SHIELD %d%%", math.round(math.min(armor, MAX_ARMOR) * 100))
end

---------------------------------------------------------------- weapon and upgrade slots
local function slot(x, y, size)
	-- the dark ring is a separate frame behind all slots, so it never covers a neighbour's outline
	local ring = box(left, UDim2.fromOffset(x - 5, y - 5), UDim2.fromOffset(size + 10, size + 10))
	ring.ZIndex = 0
	local f = box(left, UDim2.fromOffset(x, y), UDim2.fromOffset(size, size))
	local outline = Piksele.obrys(f, EMPTY_EDGE, 3)
	local content = box(f, UDim2.new(), UDim2.fromScale(1, 1))
	content.BackgroundTransparency = 1
	content.ZIndex = 2
	return { frame = f, outline = outline, content = content }
end

local function fillSlot(s, filled)
	s.content:ClearAllChildren()
	s.frame.BackgroundColor3 = filled and SLOT_BACK or Piksele.CIEMNY
	s.frame.BackgroundTransparency = filled and 0 or 0.45
	paint(s.outline, filled and SLOT_EDGE or EMPTY_EDGE)
end

local function pixelArt(parent, rows, position, pixel)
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
				box(holder, UDim2.fromOffset((x - 1) * pixel, (y - 1) * pixel), UDim2.fromOffset((last - x + 1) * pixel, pixel), PALETTE[char])
			end
			x = last + 1
		end
	end
end

local function cornerText(parent, text)
	local t = label(parent, UDim2.new(0, 0, 1, -18), UDim2.new(1, -3, 0, 18), TEXT_SIZE, text)
	t.TextXAlignment = Enum.TextXAlignment.Right
	return t
end

local weaponSlots, upgradeSlots = {}, {}
for i = 1, SLOTS do
	weaponSlots[i] = slot((i - 1) * (WEAPON_SIZE + WEAPON_GAP), 0, WEAPON_SIZE)
	upgradeSlots[i] = slot((i - 1) * (UPGRADE_SIZE + UPGRADE_GAP), 70, UPGRADE_SIZE)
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

---------------------------------------------------------------- stats button and panel
local button = Instance.new("TextButton")
button.Name = "StatsButton"
button.Position = UDim2.fromOffset(0, 178)
button.Size = UDim2.fromOffset(150, 30)
button.BackgroundColor3 = Piksele.CIEMNY
button.BackgroundTransparency = 1
button.BorderSizePixel = 0
button.AutoButtonColor = false
button.Text = ""
button.Parent = left
local buttonText = label(button, UDim2.new(), UDim2.fromScale(1, 1), TEXT_SIZE)
buttonText.TextColor3 = SLOT_EDGE

local panel = group("Stats", Vector2.new(1, 0), UDim2.fromOffset(280, 0))
panel.BackgroundTransparency = 0.1
panel.Visible = false
Piksele.obrys(panel, EMPTY_EDGE, 3)
local list = Instance.new("ScrollingFrame") -- scrolls when the screen is too short for every row
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.Size = UDim2.fromScale(1, 1)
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

local function sizePanel()
	panel.Size = UDim2.fromOffset(280, math.min(contentHeight, maxPanelHeight))
	list.CanvasSize = UDim2.fromOffset(0, contentHeight)
end

local function updatePanel()
	if not panel.Visible then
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

local function toggle()
	panel.Visible = not panel.Visible
	updatePanel()
end
button.Activated:Connect(toggle)

local context = Instance.new("InputContext")
context.Name = "StatsPanel"
local action = Instance.new("InputAction")
action.Name = "Toggle"
action.Type = Enum.InputActionType.Bool
for _, keyCode in { Enum.KeyCode.C, Enum.KeyCode.DPadUp } do
	local binding = Instance.new("InputBinding")
	binding.KeyCode = keyCode
	binding.Parent = action
end
action.Pressed:Connect(toggle)
action.Parent = context
context.Parent = RS

local function updateButtonText()
	local keyboard = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	buttonText.Text = keyboard and "[C] STATS" or "STATS"
	buttonText.TextXAlignment = touch and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
	button.BackgroundTransparency = touch and 0.4 or 1
	button.Size = UDim2.fromOffset(150, touch and 40 or 30) -- a finger needs a taller button
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateButtonText)
updateButtonText()

---------------------------------------------------------------- data
local function updateLoadout()
	local json = player:GetAttribute("Loadout")
	if not json then
		return
	end
	loadout = HttpService:JSONDecode(json)
	for i = 1, SLOTS do
		local weapon, s = loadout.weapons[i], weaponSlots[i]
		fillSlot(s, weapon ~= nil)
		if weapon then
			pixelArt(s.content, WEAPON_ICONS[weapon.id] or {}, UDim2.fromOffset(11, 7), 3)
			cornerText(s.content, tostring(weapon.level))
		end

		local upgrade, u = loadout.upgrades[i], upgradeSlots[i]
		fillSlot(u, upgrade ~= nil)
		if upgrade then
			pixelArt(u.content, UPGRADE_ICONS[upgrade.id] or {}, UDim2.fromOffset(6, 4), 2)
			cornerText(u.content, tostring(upgrade.level))
		end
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
		hpText.Text = string.format("%d / %d", math.ceil(humanoid.Health), math.floor(maxHealth))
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
	panel.Position = UDim2.new(1, -14, 0, barHeight + 10)
	-- on touch screens the panel ends above the jump button
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local bottomMargin = touch and size.Y * 0.28 or 14
	maxPanelHeight = math.max(120, (size.Y - barHeight - 10 - bottomMargin) / factor)
	sizePanel()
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
