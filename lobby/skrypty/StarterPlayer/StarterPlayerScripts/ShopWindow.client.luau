--!strict
-- StarterPlayerScripts.ShopWindow (place "Lobby"): the windows SHOP (with a part for silver and a part for Robux) and EQUIPPED. They
-- show RS.ShopConfig and what SSS.Shop sends, and send clicks back; the server decides. The first click on a price in silver only asks
-- "SURE?", the second one buys; for Robux it is Roblox that asks.
-- Opening: the attribute Window of the local player (set only on this client) is the name of the open window: "Shop", "Equipped" or
-- nil. Whoever sets it (the bar at the top, the prompt at the shop) opens this window, and any other value closes it.
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Piksele = require(RS:WaitForChild("Piksele")) :: any
local GameIcons = require(RS:WaitForChild("GameIcons")) :: any
local SilverIcon = require(RS:WaitForChild("SilverIcon")) :: any
local Config = require(RS:WaitForChild("ShopConfig")) :: any
local remote = RS:WaitForChild("Shop") :: RemoteEvent
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local spot = workspace:WaitForChild("Lobby"):WaitForChild("ShopSpot") :: BasePart
local prompt = spot:WaitForChild("ShopPrompt"):WaitForChild("Prompt") :: ProximityPrompt

type State = { gems: number, weapons: { [string]: boolean }, skins: { [string]: boolean }, upgrades: { [string]: number }, equipped: { [string]: string }, off: { [string]: boolean } }

local OPEN = Config.OPEN or RunService:IsStudio()
local ROBUX = Config.ROBUX_OPEN or RunService:IsStudio()
local GOLD, GREEN, RED, BLUE = Color3.fromRGB(255, 205, 50), Color3.fromRGB(42, 150, 84), Color3.fromRGB(190, 54, 50), Color3.fromRGB(47, 110, 210)
local GREY, WHITE, SOFT = Color3.fromRGB(58, 63, 92), Color3.new(1, 1, 1), Color3.fromRGB(196, 204, 244)
local OWNED, POOR, CARD, PICTURE = Color3.fromRGB(110, 231, 150), Color3.fromRGB(255, 138, 128), Color3.fromRGB(18, 21, 44), Color3.fromRGB(38, 46, 92)
local LETTER = 0.55 -- a letter of this font takes so much of its TextSize; sizes below are the real width of a letter in pixels
local CARD_WIDTH, CARD_HEIGHT, GAP, EDGE = 176, 190, 14, 20
local ANSWER_SECONDS = 40 -- then the buttons work again also without an answer
local SURE_SECONDS = 3

local state: State? = nil
local askedAt: number? = nil -- waiting for the server
local sure: { key: string, at: number }? = nil
local noteAt = -math.huge

---------------------------------------------------------------- pieces
local function label(parent: Instance, name: string, text: string, size: number, color: Color3, position: UDim2, box: UDim2): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.FontFace = Piksele.CZCIONKA
	t.Text = text
	t.TextSize = math.round(size / LETTER)
	t.TextColor3 = color
	t.TextWrapped = true
	t.Position = position
	t.Size = box
	t.ZIndex = 3
	t.Parent = parent
	return t
end
local function button(parent: Instance, name: string, position: UDim2, size: UDim2, click: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.BorderSizePixel = 0
	b.Position = position
	b.Size = size
	b.ZIndex = 2
	b.Parent = parent
	b.Activated:Connect(click)
	return b
end
local function padlock(parent: Frame): Frame
	local box = Instance.new("Frame")
	box.Name = "Lock"
	box.BackgroundTransparency = 1
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromOffset(32, 36)
	box.ZIndex = 4
	box.Parent = parent
	local STEEL = Color3.fromRGB(223, 230, 244)
	for _, v in { { STEEL, 6, 0, 20, 4 }, { STEEL, 6, 4, 4, 10 }, { STEEL, 22, 4, 4, 10 }, { GOLD, 0, 14, 32, 22 }, { Piksele.CIEMNY, 14, 20, 4, 8 } } :: { any } do
		Piksele.kostka(box, v[1], UDim2.fromOffset(v[2], v[3]), UDim2.fromOffset(v[4], v[5]))
	end
	return box
end

---------------------------------------------------------------- the window
local gui = Instance.new("ScreenGui")
gui.Name = "ShopWindow"
gui.ResetOnSpawn = false
gui.DisplayOrder = 11
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Enabled = false
gui.Parent = playerGui

local shade = Instance.new("Frame") -- bigger than the screen, because the screen of a gui begins under the top bar
shade.Name = "Shade"
shade.Active = true
shade.BorderSizePixel = 0
shade.BackgroundColor3 = Piksele.CIEMNY
shade.BackgroundTransparency = 0.45
shade.Position = UDim2.fromOffset(-200, -200)
shade.Size = UDim2.new(1, 400, 1, 400)
shade.Parent = gui

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Active = true
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.BorderSizePixel = 0
panel.BackgroundColor3 = Piksele.PANEL
panel.ZIndex = 2
panel.Parent = gui
Piksele.obrys(panel, Color3.fromRGB(143, 156, 240), 4)
local scale = Instance.new("UIScale")
scale.Parent = panel

local title = label(panel, "Title", "SHOP", 32, GOLD, UDim2.fromOffset(EDGE, 2), UDim2.fromOffset(270, 60))
title.TextXAlignment = Enum.TextXAlignment.Left
local balance = Instance.new("Frame")
balance.Name = "Balance"
balance.AnchorPoint = Vector2.new(1, 0)
balance.BorderSizePixel = 0
balance.BackgroundColor3 = Piksele.CIEMNY
balance.Position = UDim2.new(1, -EDGE - 56, 0, 12)
balance.Size = UDim2.fromOffset(150, 40)
balance.Parent = panel
SilverIcon.draw(balance, 10, 8, 2)
local balanceText = label(balance, "Amount", "...", 20, WHITE, UDim2.fromOffset(44, 0), UDim2.new(1, -54, 1, 0))
balanceText.TextXAlignment = Enum.TextXAlignment.Right
local close: () -> ()
local closeButton = button(panel, "Close", UDim2.new(1, -EDGE - 44, 0, 10), UDim2.fromOffset(44, 44), function()
	close()
end)
closeButton.BackgroundColor3 = RED
Piksele.wypuklosc(closeButton, 4)
label(closeButton, "Label", "X", 20, WHITE, UDim2.new(), UDim2.fromScale(1, 1))
local note = label(panel, "Note", "", 12, SOFT, UDim2.new(0, EDGE, 1, -32), UDim2.new(1, -2 * EDGE, 0, 24))

---------------------------------------------------------------- cards
local show: () -> ()
local function ask(...: any)
	if not askedAt then
		askedAt = os.clock()
		remote:FireServer(...)
	end
end

type Face = { text: string, look: "price" | "poor" | "robux" | "use" | "plain", color: Color3?, small: boolean?, click: (() -> ())? }
type Card = { frame: Frame, update: () -> (), visible: (() -> boolean)? } -- visible = nil: always

local function card(parent: Instance, key: string, name: string, icon: string?, face: () -> Face, more: ((Frame) -> () -> ())?): Card
	local f = Instance.new("Frame")
	f.Name = key
	f.BorderSizePixel = 0
	f.BackgroundColor3 = CARD
	f.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
	f.Parent = parent
	Piksele.obrys(f, Color3.fromRGB(74, 86, 160), 4)
	local picture = Piksele.kostka(f, PICTURE, UDim2.new(), UDim2.new(1, 0, 0, 76)) :: Frame
	picture.Name = "Picture"
	if icon then
		local image = Instance.new("ImageLabel")
		image.Name = "Icon"
		image.BackgroundTransparency = 1
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.Size = UDim2.fromOffset(68, 68)
		image.ZIndex = 3
		image.Parent = picture
		GameIcons.apply(image, icon)
	end
	label(f, "Title", name, 14, WHITE, UDim2.fromOffset(4, 78), UDim2.new(1, -8, 0, if more then 26 else 54))
	local refresh = more and more(f)

	local now: Face
	local b = button(f, "Buy", UDim2.fromOffset(6, 148), UDim2.new(1, -12, 0, 36), function()
		if now.click and not askedAt then
			now.click()
			show()
		end
	end)
	local shine = Piksele.wypuklosc(b, 4) :: { Frame }
	local text = label(b, "Label", "", 16, WHITE, UDim2.new(), UDim2.fromScale(1, 1))
	local silver = SilverIcon.draw(b, 0, 0, 2, 3)
	local function update()
		now = face()
		local priced = now.look == "price" or now.look == "poor"
		local plain = now.look == "plain"
		b.Active, b.Interactable = not plain, not plain
		b.BackgroundTransparency = if plain then 1 else 0
		b.BackgroundColor3 = if now.look == "price" or now.look == "robux" then GREEN elseif now.look == "use" then BLUE else GREY
		for _, piece in shine do
			piece.Visible = not plain
		end
		local letter = if now.small then 10 else 16
		text.Text = now.text
		text.TextSize = math.round(letter / LETTER)
		text.TextColor3 = now.color or (if now.look == "poor" then POOR else WHITE)
		-- the icon and the number together in the middle
		silver.Visible = priced
		text.Position = UDim2.fromOffset(if priced then 14 else 0, 0)
		silver.Position = UDim2.new(0.5, -math.round(#now.text * letter / 2) - 18, 0.5, -12)
		if refresh then
			refresh()
		end
	end
	return { frame = f, update = update }
end

-- a price: grey when he has too little, "SURE?" after the first click
local function priceFace(key: string, price: number, buy: () -> ()): Face
	local s = state
	if not OPEN then
		return { text = "SOON", look = "plain", color = SOFT }
	elseif not s then
		return { text = "...", look = "plain", color = SOFT }
	elseif s.gems < price then
		return { text = tostring(price), look = "poor", click = function()
			note.Text = `YOU NEED {price - s.gems} MORE SILVER`
			noteAt = os.clock()
		end }
	elseif sure and sure.key == key then
		return { text = "SURE?", look = "use", click = function()
			sure = nil
			buy()
		end }
	end
	return { text = tostring(price), look = "price", click = function()
		sure = { key = key, at = os.clock() }
	end }
end

-- a price in Robux; every player can have his own one, so this client asks Roblox for it
local robux: { [number]: number | false } = {} -- [id of a pass or product], false = asked
local function robuxFace(id: number, kind: Enum.InfoType, proposal: number): Face
	if id == 0 and RunService:IsStudio() then -- to see the design
		return { text = `R$ {proposal}`, look = "robux", click = function()
			note.Text = "ONLY A PROPOSAL, NOT FOR SALE YET"
			noteAt = os.clock()
		end }
	elseif id == 0 or not OPEN then
		return { text = "SOON", look = "plain", color = SOFT }
	end
	if robux[id] == nil then
		robux[id] = false
		task.spawn(function()
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfoAsync(id, kind)
			end)
			if not ok then
				task.wait(5)
				robux[id] = nil
			elseif info.IsForSale and info.PriceInRobux then
				robux[id] = info.PriceInRobux
			end
		end)
	end
	local price = robux[id]
	if not price or not state then
		return { text = "...", look = "plain", color = SOFT }
	end
	return { text = `R$ {price}`, look = "robux", click = function()
		if kind == Enum.InfoType.GamePass then
			MarketplaceService:PromptGamePassPurchase(player, id)
		else
			MarketplaceService:PromptProductPurchase(player, id)
		end
	end }
end

local function weaponCard(parent: Instance, w: any): Card
	local key = "Weapon" .. w.id
	return card(parent, key, w.name, w.id, function(): Face
		if Config.hasWeapon(state and state.weapons, w.id) then
			return { text = "OWNED", look = "plain", color = OWNED }
		end
		return priceFace(key, w.price, function()
			ask("buy", "weapon", w.id)
		end)
	end, function(f)
		label(f, "Text", w.text, 10, SOFT, UDim2.fromOffset(4, 105), UDim2.new(1, -8, 0, 40))
		local picture = (f :: any).Picture
		local lock = padlock(picture)
		return function()
			local locked = OPEN and state ~= nil and not Config.hasWeapon(state.weapons, w.id)
			lock.Visible = locked
			picture.Icon.ImageColor3 = if locked then Color3.fromRGB(70, 72, 90) else WHITE
		end
	end)
end

local function upgradeCard(parent: Instance, u: any): Card
	local key = "Upgrade" .. u.id
	local function level(): number
		return state and state.upgrades[u.id] or 0
	end
	return card(parent, key, u.name, u.id, function(): Face
		local next = level() + 1
		if not u.prices[next] then
			return { text = "MAX", look = "plain", color = OWNED }
		end
		return priceFace(key, u.prices[next], function()
			ask("buy", "upgrade", u.id, next)
		end)
	end, function(f)
		local most, width = #u.prices, 20
		local bars = {}
		for i = 1, most do
			bars[i] = Piksele.kostka(f, GREY, UDim2.new(0.5, (i - 1 - most / 2) * (width + 6) + 3, 0, 108), UDim2.fromOffset(width, 8)) :: Frame
		end
		local text = label(f, "Text", "", 12, OWNED, UDim2.fromOffset(4, 119), UDim2.new(1, -8, 0, 24))
		return function()
			local now, sign = level(), if u.percent then "%" else ""
			for i, bar in bars do
				bar.BackgroundColor3 = if i <= now then GOLD else GREY
			end
			text.Text = if now >= most then `+{now * u.step}{sign}` else `+{now * u.step}{sign} > +{(now + 1) * u.step}{sign}`
		end
	end)
end

local function skinCard(parent: Instance, skin: any): Card
	local key = "Skin" .. skin.id
	local new = card(parent, key, skin.name, skin.weapon, function(): Face
		local s = state
		if s and (skin.price == 0 or s.skins[skin.id]) then
			local on = s.equipped[skin.weapon] == skin.id
			return { text = if on then "TAKE OFF" else "EQUIP", look = "use", click = function()
				ask("equip", skin.weapon, if on then nil else skin.id)
			end }
		elseif s and OPEN and not Config.hasWeapon(s.weapons, skin.weapon) then
			return { text = `UNLOCK {Config.find(Config.WEAPONS, skin.weapon).name} FIRST`, look = "plain", color = SOFT, small = true }
		elseif skin.pass then
			return robuxFace(skin.pass, Enum.InfoType.GamePass, skin.robux)
		end
		return priceFace(key, skin.price, function()
			ask("buy", "skin", skin.id)
		end)
	end);
	(new.frame :: any).Picture.Icon.ImageColor3 = skin.tint
	return new
end

local function packCard(parent: Instance, pack: any): Card
	local new = card(parent, pack.id, `{pack.silver} SILVER`, nil, function(): Face
		return robuxFace(pack.product, Enum.InfoType.Product, pack.robux)
	end)
	local picture = (new.frame :: any).Picture
	local coins = table.find(Config.SILVER, pack) or 1
	for i = 1, coins do
		SilverIcon.draw(picture, 0, 0, 4, 3).Position = UDim2.new(0.5, (i - 1 - coins / 2) * 40 - 4, 0.5, -24)
	end
	return new
end

---------------------------------------------------------------- cards of EQUIPPED: only what he has
local function usedWeaponCard(parent: Instance, w: any): Card
	local function on(): boolean
		return not (state and state.off[w.id])
	end
	local new = card(parent, "Use" .. w.id, w.name, w.id, function(): Face
		if w.id == Config.START then
			return { text = "ALWAYS ON", look = "plain", color = OWNED }
		end
		return { text = if on() then "TAKE OFF" else "EQUIP", look = if on() then "use" else "robux", click = function()
			ask("weapon", w.id, not on())
		end }
	end, function(f)
		local text = label(f, "Text", "", 10, SOFT, UDim2.fromOffset(4, 105), UDim2.new(1, -8, 0, 40))
		return function()
			text.Text = if w.id == Config.START then "YOU START WITH IT" elseif on() then "COMES ON CARDS" else "NOT ON CARDS"
			text.TextColor3 = if on() then OWNED else SOFT;
			(f :: any).Picture.Icon.ImageColor3 = if on() then WHITE else Color3.fromRGB(70, 72, 90)
		end
	end)
	new.visible = function()
		return state ~= nil and Config.hasWeapon(state.weapons, w.id)
	end
	return new
end

-- skin without an id = the usual look of its weapon
local function usedSkinCard(parent: Instance, skin: any): Card
	local function has(one: any): boolean
		return state ~= nil and (one.price == 0 or state.skins[one.id] == true)
	end
	local new = card(parent, `Use{skin.id or skin.weapon}`, skin.name, skin.weapon, function(): Face
		if state and state.equipped[skin.weapon] == skin.id then
			return { text = "EQUIPPED", look = "plain", color = OWNED }
		end
		return { text = "EQUIP", look = "use", click = function()
			ask("equip", skin.weapon, skin.id)
		end }
	end);
	(new.frame :: any).Picture.Icon.ImageColor3 = skin.tint
	new.visible = function()
		if not state or not Config.hasWeapon(state.weapons, skin.weapon) then
			return false
		elseif skin.id then
			return has(skin)
		end
		for _, other in Config.SKINS do
			if other.weapon == skin.weapon and has(other) then
				return true
			end
		end
		return false
	end
	return new
end

---------------------------------------------------------------- tabs
type Tab = { section: string, count: number, empty: TextLabel, name: string, hint: string, list: { any }, make: (Instance, any) -> Card, button: TextButton, label: TextLabel, page: ScrollingFrame, cards: { Card } }
local tabs: { Tab } = {}
local shown: Tab? = nil
local section = "silver" -- "silver" or "robux" of the shop, or "equipped"
local upright = false
local fit: () -> ()

local function place(tab: Tab)
	local cards = {}
	for _, c in tab.cards do
		c.frame.Visible = not c.visible or c.visible()
		if c.frame.Visible then
			table.insert(cards, c)
		end
	end
	tab.count = #cards
	tab.empty.Visible = #cards == 0 and state ~= nil
	local columns = if upright then 2 elseif #cards <= 6 then 3 else 5
	local left = 4 + math.floor(((if upright then 2 else 5) - columns) * (CARD_WIDTH + GAP) / 2) -- in the middle
	for i, c in cards do
		c.frame.Position = UDim2.fromOffset(left + (i - 1) % columns * (CARD_WIDTH + GAP), 6 + (i - 1) // columns * (CARD_HEIGHT + GAP))
	end
	local rows = math.ceil(#cards / columns)
	-- as a part of its own height, so it is right in every size of the window
	tab.page.CanvasSize = UDim2.fromScale(0, (rows * (CARD_HEIGHT + GAP) + 6) / tab.page.Size.Y.Offset)
end
function show()
	balanceText.Text = if state then tostring(state.gems) else "..."
	local tab = shown
	if tab then
		local count = 0
		for _, c in tab.cards do
			c.update()
			count += if not c.visible or c.visible() then 1 else 0
		end
		if count ~= tab.count then
			place(tab)
		end
		if os.clock() - noteAt > 4 then
			note.Text = if not OPEN then "THE SHOP OPENS SOON" elseif not state then "LOADING..." else tab.hint
		end
	end
end
local function choose(tab: Tab)
	shown = tab
	sure = nil
	noteAt = -math.huge
	if #tab.cards == 0 then -- made only when somebody looks at them
		for i, thing in tab.list do
			tab.cards[i] = tab.make(tab.page, thing)
		end
		place(tab)
	end
	for _, other in tabs do
		local on = other == tab
		other.page.Visible = on
		other.button.BackgroundColor3 = if on then PICTURE else CARD
		other.label.TextColor3 = if on then GOLD else SOFT
	end
	show()
end
local silverSkins, robuxSkins, looks = {}, {}, {}
for _, w in Config.WEAPONS do
	local first = true
	for _, skin in Config.SKINS do
		if skin.weapon == w.id then
			if first then
				first = false
				table.insert(looks, { name = "CLASSIC " .. w.name, weapon = w.id, tint = WHITE })
			end
			table.insert(looks, skin)
		end
	end
end
for _, skin in Config.SKINS do
	table.insert(if skin.pass then robuxSkins else silverSkins, skin)
end
for _, v in {
	{ "WEAPONS", "NEW WEAPONS COME ON CARDS", Config.WEAPONS, weaponCard, "silver" },
	{ "UPGRADES", "UPGRADES WORK IN EVERY RUN", Config.UPGRADES, upgradeCard, "silver" },
	{ "SKINS", "SKINS CHANGE ONLY THE LOOK", silverSkins, skinCard, "silver" },
	{ "SKINS", "SKINS CHANGE ONLY THE LOOK", if ROBUX then robuxSkins else {}, skinCard, "robux" },
	{ "SILVER", "THE WHEEL GIVES IT FOR FREE", if ROBUX then Config.SILVER else {}, packCard, "robux" },
	{ "WEAPONS", `KEEP AT LEAST {Config.LEAST} WEAPONS`, Config.WEAPONS, usedWeaponCard, "equipped" },
	{ "SKINS", "ONE SKIN FOR EACH WEAPON", looks, usedSkinCard, "equipped" },
} :: { any } do
	if #v[3] > 0 then
		local tab: Tab
		local b = button(panel, `{v[5]}_{v[1]}`, UDim2.new(), UDim2.new(), function()
			choose(tab)
		end)
		Piksele.wypuklosc(b, 4)
		local page = Instance.new("ScrollingFrame")
		page.Name = `{v[5]}_{v[1]}_Page`
		page.BackgroundTransparency = 1
		page.BorderSizePixel = 0
		page.ScrollBarThickness = 8
		page.ScrollBarImageColor3 = SOFT
		page.ScrollingDirection = Enum.ScrollingDirection.Y
		page.Visible = false
		page.Parent = panel
		local empty = label(page, "Empty", "NO SKINS YET. GET THEM IN THE SHOP.", 14, SOFT, UDim2.new(), UDim2.new(1, -8, 0, 200))
		empty.Visible = false
		tab = { section = v[5], count = -1, empty = empty, name = v[1], hint = v[2], list = v[3], make = v[4], button = b, label = label(b, "Label", v[1], 14, SOFT, UDim2.new(), UDim2.fromScale(1, 1)), page = page, cards = {} }
		table.insert(tabs, tab)
	end
end

-- the two parts of the shop
local parts: { [string]: { button: TextButton, label: TextLabel } } = {}
local function enter(name: string)
	section = name
	title.Text = if name == "equipped" then "EQUIPPED" else "SHOP"
	balance.Visible = name ~= "equipped"
	for other, part in parts do
		part.button.Visible = ROBUX and name ~= "equipped"
		part.button.BackgroundColor3 = if other == name then PICTURE else CARD
		part.label.TextColor3 = if other == name then GOLD else SOFT
	end
	local first: Tab? = nil
	for _, tab in tabs do
		tab.button.Visible = tab.section == name
		first = first or (if tab.section == name then tab else nil)
	end
	fit()
	if first then
		choose(first)
	end
end
for name, text in { silver = "SILVER", robux = "ROBUX" } do
	local b = button(panel, "Part_" .. name, UDim2.new(), UDim2.new(), function()
		enter(name)
	end)
	Piksele.wypuklosc(b, 4)
	parts[name] = { button = b, label = label(b, "Label", text, 14, SOFT, UDim2.new(), UDim2.fromScale(1, 1)) }
end

---------------------------------------------------------------- size
function fit()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local screen = camera.ViewportSize
	upright = screen.X < screen.Y
	local width = 2 * EDGE + (if upright then 2 else 5) * (CARD_WIDTH + GAP) + 6
	local free = screen.Y - GuiService:GetGuiInset().Y - 24
	-- two rows of cards, but on a low phone screen rather less of them than letters too small to read
	local top = if upright and ROBUX and section ~= "equipped" then 114 else 64 -- of the tabs; on an upright phone the parts have their own row
	local tall = if upright then 780 else top + 52 + 36 + 2 * (CARD_HEIGHT + GAP) + 6
	local k = math.min(1.5, (screen.X - 24) / width, math.max(free / tall, 0.8))
	local height = math.min(tall, math.floor(free / k))
	scale.Scale = k
	panel.Size = UDim2.fromOffset(width, height)
	local now = {}
	for _, tab in tabs do
		if tab.section == section then
			table.insert(now, tab)
		end
	end
	local each = (width - 2 * EDGE + 8) / math.max(#now, 1)
	for i, tab in now do
		tab.button.Position = UDim2.fromOffset(EDGE + math.round((i - 1) * each), top)
		tab.button.Size = UDim2.fromOffset(math.round(each) - 8, 44)
		tab.page.Position = UDim2.fromOffset(EDGE, top + 52)
		tab.page.Size = UDim2.fromOffset(width - 2 * EDGE + 8, height - top - 52 - 36)
		place(tab)
	end
	local partWidth = if upright then math.round((width - 2 * EDGE + 8) / 2) else 220
	for i, name in { "silver", "robux" } do
		parts[name].button.Position = UDim2.fromOffset((if upright then EDGE else 200) + (i - 1) * partWidth, if upright then 64 else 10)
		parts[name].button.Size = UDim2.fromOffset(partWidth - 8, 44)
	end
end

local function counter(visible: boolean) -- the counter of silver from WheelWindow; this window has its own
	local other = playerGui:FindFirstChild("Silver") :: ScreenGui?
	if other then
		other.Enabled = visible
	end
end
local function shut()
	if gui.Enabled then
		gui.Enabled = false
		if player:GetAttribute("Window") == nil then -- another window that has just opened decides about them itself
			GuiService.TouchControlsEnabled = true
		end
		counter(true)
		prompt.Enabled = true
	end
end
local function open(name: string)
	gui.Enabled = true
	GuiService.TouchControlsEnabled = false -- on a phone the stick and the jump button lie over the window
	counter(false)
	prompt.Enabled = false
	enter(name)
end
local function follow()
	local window = player:GetAttribute("Window")
	if window == "Shop" then
		open("silver")
	elseif window == "Equipped" then
		open("equipped")
	else
		shut()
	end
end
function close()
	player:SetAttribute("Window", nil)
end
player:GetAttributeChangedSignal("Window"):Connect(follow)
prompt.Triggered:Connect(function()
	player:SetAttribute("Window", "Shop")
end)

remote.OnClientEvent:Connect(function(what: string, value: any)
	if what == "state" then
		state = value
	elseif what == "answer" then
		askedAt = nil
		noteAt = -math.huge
		if value then
			note.Text = value
			noteAt = os.clock()
		end
	end
	show()
end)

local size: RBXScriptConnection? = nil
local function watch()
	if size then
		size:Disconnect()
	end
	local camera = workspace.CurrentCamera
	size = if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit) else nil
	fit()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
watch()
follow() -- somebody could have clicked before this script started

local waited = 0
RunService.Heartbeat:Connect(function(dt: number)
	waited += dt
	if waited < 0.2 or not gui.Enabled then
		return
	end
	waited = 0
	if askedAt and os.clock() - askedAt > ANSWER_SECONDS then
		askedAt = nil
	end
	if sure and os.clock() - sure.at > SURE_SECONDS then
		sure = nil
	end
	show()
end)
