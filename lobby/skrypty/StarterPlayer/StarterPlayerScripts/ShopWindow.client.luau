--!strict
-- StarterPlayerScripts.ShopWindow (place "Lobby"): the windows SHOP, UPGRADES and EQUIPPED, all of them one open book (RS.BookUi): what
-- can be chosen is on the first page, the chosen thing on the second one. They show RS.ShopConfig and what SSS.Shop sends, and send
-- clicks back; the server decides. The first click on BUY only asks "SURE?", the second one buys; for Robux it is Roblox that asks.
-- Opening: the attribute Window of the local player (set only on this client) is the name of the open window: "Shop", "Upgrades",
-- "Equipped" or nil. Whoever sets it (LobbyBar, the prompt at the shop) opens this window, and any other value closes it.
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Piksele = require(RS:WaitForChild("Piksele")) :: any
local GameIcons = require(RS:WaitForChild("GameIcons")) :: any
local SilverIcon = require(RS:WaitForChild("SilverIcon")) :: any
local Book = require(RS:WaitForChild("BookUi")) :: any
local Config = require(RS:WaitForChild("ShopConfig")) :: any
local remote = RS:WaitForChild("Shop") :: RemoteEvent
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local spot = workspace:WaitForChild("Lobby"):WaitForChild("ShopSpot") :: BasePart
local prompt = spot:WaitForChild("ShopPrompt"):WaitForChild("Prompt") :: ProximityPrompt

type State = {
	gems: number, weapons: { [string]: boolean }, skins: { [string]: boolean }, upgrades: { [string]: number },
	equipped: { [string]: string }, off: { [string]: boolean },
}
-- the button of the second page; without a color it is only a text
type Face = { text: string, color: Color3?, silver: boolean?, ink: Color3?, click: (() -> ())? }
type Thing = {
	key: string, name: string, icon: string?, coins: number?, tint: Color3?, weapon: string?, -- weapon = its page shows the skins of this weapon
	text: string?, level: (() -> number)?, values: (() -> string)?, -- text or, for an upgrade, its level and what it gives
	mark: () -> (string, Color3, boolean), -- the short text in the list, its color and whether there is a coin before it
	locked: (() -> boolean)?, visible: (() -> boolean)?, face: () -> Face,
}

local OPEN = Config.OPEN or RunService:IsStudio()
local ROBUX = Config.ROBUX_OPEN or RunService:IsStudio()
local WHITE, INK, SOFT, OWNED = Color3.new(1, 1, 1), Book.INK, Book.SOFT, Book.OWNED
local GREY = Color3.fromRGB(150, 128, 98)
local PAGE, EDGE, SPINE = 542, 22, 6 -- widths
local WIDTH = 2 * (PAGE + EDGE) + SPINE
local ABOVE = 46 -- the ribbons stick out so much
local ANSWER_SECONDS = 40 -- then the buttons work again also without an answer
local SURE_SECONDS = 3
local MOST_SKINS = 6 -- of one weapon on the page of EQUIPPED, with the classic one

local state: State? = nil
local askedAt: number? = nil -- waiting for the server
local sure: { key: string, at: number }? = nil
local message, messageAt = "", -math.huge
local show: () -> ()
local close: () -> ()

local function say(text: string)
	message, messageAt = text, os.clock()
end
local function ask(...: any)
	if not askedAt then
		askedAt = os.clock()
		remote:FireServer(...)
	end
end
local function hasWeapon(id: string): boolean
	return Config.hasWeapon(state and state.weapons, id)
end
local function hasSkin(skin: any): boolean
	return skin.price == 0 or (state ~= nil and state.skins[skin.id] == true)
end

---------------------------------------------------------------- what is on the pages
-- a price in silver: grey when he has too little, "SURE?" after the first click
local function silverFace(key: string, price: number, buy: () -> ()): Face
	local s = state
	if not OPEN then
		return { text = "OPENS SOON", ink = SOFT }
	elseif not s then
		return { text = "LOADING...", ink = SOFT }
	elseif s.gems < price then
		return { text = tostring(price), silver = true, color = GREY, click = function()
			say(`YOU NEED {price - s.gems} MORE SILVER`)
		end }
	elseif sure and sure.key == key then
		return { text = "SURE?", color = Book.BLUE, click = function()
			sure = nil
			buy()
		end }
	end
	return { text = `{price} BUY`, silver = true, color = Book.RED, click = function()
		sure = { key = key, at = os.clock() }
	end }
end

-- a price in Robux; every player can have his own one, so this client asks Roblox for it
local robux: { [number]: number | false } = {} -- [id of a pass or product], false = asked
local function robuxPrice(id: number, kind: Enum.InfoType, proposal: number): string?
	if id == 0 then
		return if RunService:IsStudio() then `R$ {proposal}` else nil -- in Studio to see the design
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
	return if robux[id] then `R$ {robux[id]}` else nil
end
local function robuxFace(id: number, kind: Enum.InfoType, proposal: number): Face
	local price = robuxPrice(id, kind, proposal)
	if not OPEN or not price or not state then
		return { text = if OPEN and id ~= 0 then "LOADING..." else "SOON", ink = SOFT }
	end
	return { text = price, color = Book.GREEN, click = function()
		if id == 0 then
			say("ONLY A PROPOSAL, NOT FOR SALE YET")
		elseif kind == Enum.InfoType.GamePass then
			MarketplaceService:PromptGamePassPurchase(player, id)
		else
			MarketplaceService:PromptProductPurchase(player, id)
		end
	end }
end

local function weaponThing(w: any): Thing
	local key = "Weapon" .. w.id
	return {
		key = key, name = w.name, icon = w.id, text = w.text,
		mark = function()
			if hasWeapon(w.id) then
				return "OWNED", OWNED, false
			end
			return tostring(w.price), INK, true
		end,
		locked = function()
			return OPEN and state ~= nil and not hasWeapon(w.id)
		end,
		face = function()
			if hasWeapon(w.id) then
				return { text = "OWNED", ink = OWNED }
			end
			return silverFace(key, w.price, function()
				ask("buy", "weapon", w.id)
			end)
		end,
	}
end

local function skinThing(skin: any): Thing
	local key = "Skin" .. skin.id
	return {
		key = key, name = skin.name, icon = skin.weapon, tint = skin.tint, text = "CHANGES ONLY THE LOOK",
		mark = function()
			if hasSkin(skin) then
				return "OWNED", OWNED, false
			elseif skin.pass then
				return robuxPrice(skin.pass, Enum.InfoType.GamePass, skin.robux) or "SOON", INK, false
			end
			return tostring(skin.price), INK, true
		end,
		face = function()
			local s = state
			if s and hasSkin(skin) then
				local on = s.equipped[skin.weapon] == skin.id
				return { text = if on then "TAKE OFF" else "EQUIP", color = Book.BLUE, click = function()
					ask("equip", skin.weapon, if on then nil else skin.id)
				end }
			elseif s and OPEN and not hasWeapon(skin.weapon) then
				return { text = `UNLOCK {Config.find(Config.WEAPONS, skin.weapon).name} FIRST`, ink = SOFT }
			elseif skin.pass then
				return robuxFace(skin.pass, Enum.InfoType.GamePass, skin.robux)
			end
			return silverFace(key, skin.price, function()
				ask("buy", "skin", skin.id)
			end)
		end,
	}
end

local function packThing(pack: any): Thing
	return {
		key = pack.id, name = `{pack.silver} SILVER`, coins = table.find(Config.SILVER, pack), text = "THE WHEEL GIVES SILVER FOR FREE",
		mark = function()
			return robuxPrice(pack.product, Enum.InfoType.Product, pack.robux) or "SOON", INK, false
		end,
		face = function()
			return robuxFace(pack.product, Enum.InfoType.Product, pack.robux)
		end,
	}
end

local function upgradeThing(u: any): Thing
	local key = "Upgrade" .. u.id
	local sign = if u.percent then "%" else ""
	local function level(): number
		return state and state.upgrades[u.id] or 0
	end
	return {
		key = key, name = u.name, icon = u.id, level = level,
		values = function()
			local now = level()
			return if u.prices[now + 1] then `+{now * u.step}{sign} > +{(now + 1) * u.step}{sign}` else `+{now * u.step}{sign}`
		end,
		mark = function()
			local price = u.prices[level() + 1]
			return if price then tostring(price) else "MAX", if price then INK else OWNED, price ~= nil
		end,
		face = function()
			local next = level() + 1
			if not u.prices[next] then
				return { text = "MAX LEVEL", ink = OWNED }
			end
			return silverFace(key, u.prices[next], function()
				ask("buy", "upgrade", u.id, next)
			end)
		end,
	}
end

local function usedThing(w: any): Thing
	local start = w.id == Config.START
	local function off(): boolean
		return state ~= nil and state.off[w.id] == true
	end
	return {
		key = "Use" .. w.id, name = w.name, icon = w.id, weapon = w.id,
		mark = function()
			return if start then "START" elseif off() then "OFF" else "ON", if off() then Book.RED else OWNED, false
		end,
		visible = function()
			return state ~= nil and hasWeapon(w.id)
		end,
		face = function()
			if start then
				return { text = "ALWAYS WITH YOU", ink = OWNED }
			end
			return { text = if off() then "EQUIP" else "TAKE OFF", color = if off() then Book.GREEN else Book.BLUE, click = function()
				ask("weapon", w.id, off())
			end }
		end,
	}
end

---------------------------------------------------------------- the book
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
panel.Name = "Book"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.BackgroundTransparency = 1
panel.ZIndex = 2
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel
Book.cover(panel)
local listPage, sewList = Book.page(panel, "List")
local onePage, sewOne = Book.page(panel, "One")
local spine = Piksele.kostka(panel, Book.LINE, UDim2.new(), UDim2.new(), 3)

local balance = Book.ribbon("Frame", panel, "Balance", Book.COVER) :: Frame
SilverIcon.draw(balance, 16, 10, 2)
local balanceText = Book.label(balance, "Amount", "...", 18, Book.CREAM, UDim2.fromOffset(46, 0), UDim2.new(1, -60, 0, 44))
balanceText.TextXAlignment = Enum.TextXAlignment.Right
local closeBox = Book.box("TextButton", panel, "Close", Book.DARK, 6, UDim2.new(1, -36, 0, -26), UDim2.fromOffset(56, 56), 5)
Book.box("Frame", closeBox.gui, "Field", Book.RED, 6, UDim2.fromOffset(5, 5), UDim2.new(1, -10, 1, -10), 2)
Book.label(closeBox.gui, "Label", "X", 20, WHITE, UDim2.new(), UDim2.fromScale(1, 1));
(closeBox.gui :: TextButton).Activated:Connect(function()
	close()
end)

-- a picture of a thing: an icon or a few coins
local function picture(parent: Instance, thing: { icon: string?, coins: number?, tint: Color3? }, size: number, pixel: number): Frame
	local f = Instance.new("Frame")
	f.Name = "Picture"
	f.BackgroundTransparency = 1
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(size, size)
	f.ZIndex = 3
	f.Parent = parent
	if thing.icon then
		local image = Instance.new("ImageLabel")
		image.Name = "Icon"
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(1, 1)
		image.Parent = f
		GameIcons.apply(image, thing.icon)
		image.ImageColor3 = thing.tint or WHITE
	end
	local count = thing.coins or 0
	for i = 1, count do
		SilverIcon.draw(f, 0, 0, pixel, i).Position = UDim2.new(0.5, math.round((i - 1 - (count - 1) / 2) * 7 * pixel) - 6 * pixel, 0.5, -6 * pixel)
	end
	return f
end
-- unlocked = its colors, locked = only its shape in ink
local function silhouette(f: Frame, locked: boolean, tint: Color3?)
	local image = f:FindFirstChild("Icon") :: ImageLabel?
	if image then
		image.ImageColor3 = if locked then INK else tint or WHITE
		image.ImageTransparency = if locked then 0.3 else 0
	end
end
local function levels(parent: Instance, wide: number, tall: number, gap: number): (Frame, (number) -> ())
	local most = 0
	for _, u in Config.UPGRADES do
		most = math.max(most, #u.prices)
	end
	local f = Instance.new("Frame")
	f.Name = "Levels"
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromOffset(most * (wide + gap) - gap, tall)
	f.ZIndex = 3
	f.Parent = parent
	local bars = {}
	for i = 1, most do
		bars[i] = Piksele.kostka(f, Book.PALE, UDim2.fromOffset((i - 1) * (wide + gap), 0), UDim2.fromOffset(wide, tall), 3)
	end
	return f, function(now)
		for i, bar in bars do
			bar.BackgroundColor3 = if i <= now then Book.RED else Book.PALE
		end
	end
end
-- a coin and a number together in the middle of a box, y = the middle of the line
local function priceTag(parent: Instance, letter: number, pixel: number): (text: string, color: Color3, silver: boolean, y: UDim) -> ()
	local label = Book.label(parent, "Mark", "", letter, INK, UDim2.new(), UDim2.new(1, -4, 0, letter * 2))
	label.TextWrapped = false
	local coin = SilverIcon.draw(parent, 0, 0, pixel, 4)
	return function(text, color, silver, y)
		local side = if silver then 6 * pixel + 4 else 0
		label.Text, label.TextColor3 = text, color
		label.Position = UDim2.new(UDim.new(0, side + 2), y - UDim.new(0, letter))
		coin.Visible = silver
		coin.Position = UDim2.new(UDim.new(0.5, -math.round(#text * letter / 2) - 6 * pixel - 4), y - UDim.new(0, 6 * pixel))
	end
end

---------------------------------------------------------------- the second page: the chosen thing
local one = Instance.new("Frame") -- of a thing that can be bought
one.Name = "Thing"
one.BackgroundTransparency = 1
one.Size = UDim2.fromScale(1, 1)
one.ZIndex = 3
one.Parent = onePage
local stain = Book.box("Frame", one, "Stain", Color3.fromRGB(218, 199, 155), 40, UDim2.new(), UDim2.new(), 1).gui
local oneName = Book.label(one, "Title", "", 28, INK, UDim2.new(), UDim2.new())
local oneText = Book.label(one, "Text", "", 14, SOFT, UDim2.new(), UDim2.new())
local oneLevels, setLevels = levels(one, 46, 18, 8)
oneLevels.AnchorPoint = Vector2.new(0.5, 0)
local pictures: { [string]: Frame } = {} -- [key], made when somebody looks at them

local wear = Instance.new("Frame") -- of a weapon in EQUIPPED: its skins
wear.Name = "Skins"
wear.BackgroundTransparency = 1
wear.Size = UDim2.fromScale(1, 1)
wear.ZIndex = 3
wear.Parent = onePage
local wearTitle = Book.label(wear, "Title", "", 22, INK, UDim2.new(), UDim2.new())
type Look = { gui: GuiObject, picture: Frame, edge: any, field: any, image: ImageLabel, name: TextLabel, id: string? }
local looks: { Look } = {}
local shownWeapon: string? = nil

local note = Book.label(onePage, "Note", "", 12, Book.RED, UDim2.new(), UDim2.new())
local sealFace: Face? = nil
local seal, paintSeal = Book.seal(onePage, "Buy", UDim2.new(), UDim2.new())
local setSeal = priceTag(seal, 20, 2)
seal.Activated:Connect(function()
	if sealFace and sealFace.click and not askedAt then
		sealFace.click()
		show()
	end
end)
for i = 1, MOST_SKINS do
	local edge, field = Book.slot("TextButton", wear, "Skin" .. i, UDim2.new(), UDim2.new())
	local f = picture(edge.gui, { icon = Config.START }, 80, 1)
	looks[i] = { gui = edge.gui, picture = f, edge = edge, field = field, image = (f :: any).Icon, name = Book.label(edge.gui, "Label", "", 11, INK, UDim2.new(0, 4, 1, -34), UDim2.new(1, -8, 0, 28)) };
	(edge.gui :: TextButton).Activated:Connect(function()
		if state and shownWeapon and state.equipped[shownWeapon] ~= looks[i].id then
			ask("equip", shownWeapon, looks[i].id)
			show()
		end
	end)
end

---------------------------------------------------------------- the first page: lists
type Row = { thing: Thing, gui: GuiObject, picture: Frame, update: (chosen: boolean) -> () }
type Tab = {
	window: string, name: string, title: string, things: { Thing }, rows: { Row }, wide: boolean, -- wide = one thing in a line
	ribbon: TextButton, label: TextLabel, area: ScrollingFrame, chosen: Thing?, count: number,
}
local tabs: { Tab } = {}
local shown: Tab? = nil
local low, upright = false, false -- low = a page without much height, upright = the pages lie one under the other
local choose: (tab: Tab) -> ()

local function slotRow(tab: Tab, thing: Thing): Row
	local edge, field = Book.slot("TextButton", tab.area, thing.key, UDim2.new(), UDim2.new())
	local small = picture(edge.gui, thing, if tab.wide then 52 else 80, 3)
	small.Position = if tab.wide then UDim2.new(0, 42, 0.5, 0) else UDim2.new(0.5, 0, 0.5, -12)
	local setBars: ((number) -> ())? = nil
	local place = edge.gui
	if tab.wide then
		local name = Book.label(edge.gui, "Title", thing.name, 14, INK, UDim2.fromOffset(78, 0), UDim2.new(0, 170, 1, 0))
		name.TextXAlignment = Enum.TextXAlignment.Left
		local bars, set = levels(edge.gui, 18, 14, 4)
		bars.Position = UDim2.new(0, 256, 0.5, -7)
		setBars = set
		place = Instance.new("Frame")
		place.Name = "Price"
		place.BackgroundTransparency = 1
		place.Position = UDim2.new(1, -118, 0, 0)
		place.Size = UDim2.new(0, 110, 1, 0)
		place.ZIndex = 3
		place.Parent = edge.gui
	end
	local setMark = priceTag(place, 13, 2);
	(edge.gui :: TextButton).Activated:Connect(function()
		tab.chosen = thing
		sure = nil
		messageAt = -math.huge
		show()
	end)
	return { thing = thing, gui = edge.gui, picture = small, update = function(chosen)
		edge.paint(if chosen then Book.RED else Book.LINE)
		field.paint(if chosen then Book.CHOSEN else Book.FIELD)
		local locked = not chosen and thing.locked ~= nil and thing.locked()
		local tint = thing.tint
		if thing.weapon and state then -- in the skin he wears
			local skin = Config.find(Config.SKINS, state.equipped[thing.weapon])
			tint = if skin then skin.tint else nil
		end
		silhouette(small, locked, tint)
		if setBars and thing.level then
			setBars(thing.level())
		end
		local text, color, silver = thing.mark()
		setMark(text, color, silver, if tab.wide then UDim.new(0.5, 0) else UDim.new(1, -20))
	end }
end

-- a picture over the line of text at the bottom of a slot
local function fitPicture(f: Frame, height: number)
	local side = math.clamp(height - 44, 40, 84)
	f.Size = UDim2.fromOffset(side, side)
	f.Position = UDim2.new(0.5, 0, 0, 8 + (height - 44) // 2)
end
local function place(tab: Tab)
	local rows = {}
	for _, row in tab.rows do
		row.gui.Visible = not row.thing.visible or row.thing.visible()
		if row.gui.Visible then
			table.insert(rows, row)
		end
	end
	tab.count = #rows
	local area = tab.area.Size.Y.Offset
	local columns = if tab.wide then 1 else 3
	local gap = if low then 8 else 12
	local width = if tab.wide then 470 else (470 - 2 * gap) // 3
	-- as high as the page allows for all lines, or for three of them
	local lines = math.max(math.ceil(#rows / columns), 1)
	local height = math.floor((area - 4 + gap) / (if tab.wide then math.min(lines, 6) else 3)) - gap
	height = math.clamp(height, if tab.wide then 44 else 92, if tab.wide then 64 else 138)
	for i, row in rows do
		row.gui.Position = UDim2.fromOffset((i - 1) % columns * (width + gap), 2 + (i - 1) // columns * (height + gap))
		row.gui.Size = UDim2.fromOffset(width, height)
		if not tab.wide then
			fitPicture(row.picture, height)
		end
	end
	-- as a part of its own height, so it is right in every size of the window
	tab.area.CanvasSize = UDim2.fromScale(0, (lines * (height + gap) - gap + 4) / area)
end

local function showWear(thing: Thing, weapon: string)
	shownWeapon = weapon
	wearTitle.Text = thing.name .. " SKINS"
	local own: { any } = { { name = "CLASSIC" } }
	for _, skin in Config.SKINS do
		if skin.weapon == weapon and hasSkin(skin) and #own < MOST_SKINS then
			table.insert(own, skin)
		end
	end
	for i, look in looks do
		local skin = own[i]
		look.gui.Visible = skin ~= nil
		if skin then
			local on = state ~= nil and state.equipped[weapon] == skin.id
			look.id = skin.id
			GameIcons.apply(look.image, weapon)
			look.image.ImageColor3 = skin.tint or WHITE
			look.name.Text = string.gsub(skin.name, " " .. thing.name .. "$", "")
			look.edge.paint(if on then Book.RED else Book.LINE)
			look.field.paint(if on then Book.CHOSEN else Book.FIELD)
		end
	end
end
local function showOne(thing: Thing)
	for key, f in pictures do
		f.Visible = key == thing.key
	end
	local big = pictures[thing.key]
	if not big then
		big = picture(one, thing, 192, 8)
		pictures[thing.key] = big
	end
	big.Position = stain.Position + UDim2.fromOffset(0, stain.Size.Y.Offset // 2)
	big.Size = UDim2.fromOffset(stain.Size.Y.Offset * 5 // 6, stain.Size.Y.Offset * 5 // 6)
	oneName.Text = thing.name
	oneLevels.Visible = thing.level ~= nil
	if thing.level then
		setLevels(thing.level())
	end
	oneText.Text = if thing.values then thing.values() else thing.text or ""
	oneText.TextSize = math.round((if thing.values then 20 else 14) / Book.LETTER)
	oneText.TextColor3 = if thing.values then OWNED else SOFT
end
function show()
	balanceText.Text = if state then tostring(state.gems) else "..."
	local tab = shown
	if not tab then
		return
	end
	local count = 0
	for _, row in tab.rows do
		count += if not row.thing.visible or row.thing.visible() then 1 else 0
	end
	if count ~= tab.count then
		place(tab)
	end
	local thing = tab.chosen or tab.things[1]
	for _, row in tab.rows do
		row.update(row.thing == thing)
	end
	one.Visible = not thing.weapon
	wear.Visible = thing.weapon ~= nil and state ~= nil
	if thing.weapon then
		showWear(thing, thing.weapon)
	else
		showOne(thing)
	end
	local face: Face = if thing.weapon and not state then { text = "LOADING...", ink = SOFT } else thing.face()
	sealFace = face
	paintSeal(face.color)
	setSeal(face.text, if face.color then Book.CREAM else face.ink or INK, face.silver == true, UDim.new(0.5, 0))
	note.Text = if os.clock() - messageAt < 4 then message else ""
end

local silverSkins, robuxThings = {}, {}
for _, skin in Config.SKINS do
	table.insert(if skin.pass then robuxThings else silverSkins, skinThing(skin))
end
for _, pack in Config.SILVER do
	table.insert(robuxThings, packThing(pack))
end
local function each(list: { any }, new: (any) -> Thing): { Thing }
	local things = {}
	for i, v in list do
		things[i] = new(v)
	end
	return things
end
for _, v in {
	{ "Shop", "WEAPONS", "SHOP", each(Config.WEAPONS, weaponThing), Book.RED },
	{ "Shop", "SKINS", "SHOP", silverSkins, Book.BLUE },
	{ "Shop", "ROBUX", "SHOP", if ROBUX then robuxThings else {}, Book.GREEN },
	{ "Upgrades", "UPGRADES", "UPGRADES", each(Config.UPGRADES, upgradeThing), Book.GREEN },
	{ "Equipped", "WEAPONS", "MY WEAPONS", each(Config.WEAPONS, usedThing), Book.BLUE },
} :: { any } do
	if #v[4] > 0 then
		local name = `{v[1]}_{v[2]}`
		local ribbon = Book.ribbon("TextButton", panel, name, v[5]) :: TextButton
		local area = Instance.new("ScrollingFrame")
		area.Name = name
		area.BackgroundTransparency = 1
		area.BorderSizePixel = 0
		area.ScrollBarThickness = 8
		area.ScrollBarImageColor3 = SOFT
		area.ScrollingDirection = Enum.ScrollingDirection.Y
		area.ZIndex = 3
		area.Visible = false
		area.Parent = listPage
		local tab: Tab = {
			window = v[1], name = v[2], title = v[3], things = v[4], rows = {}, wide = v[1] == "Upgrades", ribbon = ribbon,
			label = Book.label(ribbon, "Label", v[2], 14, Book.CREAM, UDim2.new(), UDim2.new(1, 0, 0, 40)), area = area, count = -1,
		}
		ribbon.Activated:Connect(function()
			choose(tab)
		end)
		table.insert(tabs, tab)
	end
end
local heading = Book.label(listPage, "Title", "", 24, INK, UDim2.new(), UDim2.new())

---------------------------------------------------------------- size
local function fit()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local screen = camera.ViewportSize - Vector2.new(0, GuiService:GetGuiInset().Y)
	upright = screen.X < screen.Y
	local width = if upright then PAGE + 2 * EDGE else WIDTH
	local least, most = if upright then 860 else 440, if upright then 1180 else 636
	local k = math.min(1.5, (screen.X - 16) / (width + 40), (screen.Y - 12) / (least + ABOVE))
	local height = math.floor(math.min(most, (screen.Y - 12) / k - ABOVE))
	scale.Scale = k
	panel.Size = UDim2.fromOffset(width, height)
	panel.Position = UDim2.new(0.5, 0, 0.5, math.floor(ABOVE * k / 2))

	local tall = if upright then (height - 40 - SPINE) // 2 else height - 40 -- of a page
	low = tall < 540
	listPage.Position, listPage.Size = UDim2.fromOffset(EDGE, 18), UDim2.fromOffset(PAGE, tall)
	onePage.Position = if upright then UDim2.fromOffset(EDGE, 18 + tall + SPINE) else UDim2.fromOffset(EDGE + PAGE + SPINE, 18)
	onePage.Size = listPage.Size
	spine.Position = if upright then UDim2.fromOffset(EDGE, 18 + tall) else UDim2.fromOffset(EDGE + PAGE, 18)
	spine.Size = if upright then UDim2.fromOffset(PAGE, SPINE) else UDim2.fromOffset(SPINE, tall)
	sewList(if upright then "bottom" else "right")
	sewOne(if upright then "top" else "left")
	balance.Position, balance.Size = UDim2.new(1, if upright then -204 else -230, 0, -34), UDim2.fromOffset(if upright then 150 else 170, 60)

	-- the first page
	local head = if low then 58 else 84
	heading.Position, heading.Size = UDim2.fromOffset(26, if low then 14 else 28), UDim2.fromOffset(PAGE - 52, 46)
	-- the second page
	local pictureSize = math.clamp(tall - 270, 130, 230)
	local y = if low then 24 else 44
	stain.AnchorPoint = Vector2.new(0.5, 0)
	stain.Position, stain.Size = UDim2.new(0.5, 0, 0, y), UDim2.fromOffset(pictureSize + 30, pictureSize)
	y += pictureSize + (if low then 6 else 22)
	oneName.Position, oneName.Size = UDim2.fromOffset(26, y - 6), UDim2.fromOffset(PAGE - 52, 52)
	y += if low then 42 else 54
	oneLevels.Position = UDim2.new(0.5, 0, 0, y)
	local sealTop = tall - (if low then 88 else 116)
	wearTitle.Position, wearTitle.Size = heading.Position, heading.Size
	for i, look in looks do
		local box = math.min((sealTop - 34 - head) // 2 - 8, 160)
		look.gui.Position = UDim2.fromOffset(36 + (i - 1) % 3 * 160, head + (i - 1) // 3 * (box + 8))
		look.gui.Size = UDim2.fromOffset(150, box)
		fitPicture(look.picture, box)
	end
	note.Position, note.Size = UDim2.fromOffset(26, sealTop - 32), UDim2.fromOffset(PAGE - 52, 26)
	seal.Position, seal.Size = UDim2.new(0.5, -170, 0, sealTop), UDim2.fromOffset(340, if low then 62 else 72)

	local at = if upright then 26 else 70
	for _, tab in tabs do
		local on = tab == shown
		tab.ribbon.Visible = shown ~= nil and tab.window == shown.window
		if tab.ribbon.Visible then
			local wide = if upright then 104 else 176
			tab.label.TextSize = math.round((if upright then 12 else 14) / Book.LETTER)
			tab.ribbon.Position = UDim2.fromOffset(at, if on then -42 else -34)
			tab.ribbon.Size = UDim2.fromOffset(wide, 72)
			at += wide + (if upright then 6 else 12)
		end
		tab.area.Visible = on
		if on then
			tab.area.Position, tab.area.Size = UDim2.fromOffset(32, head), UDim2.fromOffset(486, tall - head - 24)
			-- the text of a thing or what an upgrade gives
			local lower = y + (if tab.wide then 26 else 0)
			oneText.Position, oneText.Size = UDim2.fromOffset(36, lower), UDim2.fromOffset(PAGE - 72, math.max(sealTop - 32 - lower, 26))
			oneText.TextYAlignment = Enum.TextYAlignment.Top
			place(tab)
		end
	end
end

function choose(tab: Tab)
	shown = tab
	sure = nil
	messageAt = -math.huge
	if #tab.rows == 0 then -- made only when somebody looks at them
		for i, thing in tab.things do
			tab.rows[i] = slotRow(tab, thing)
		end
	end
	heading.Text = tab.title
	balance.Visible = tab.window ~= "Equipped"
	fit()
	show()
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
local function follow()
	local window = player:GetAttribute("Window")
	for _, tab in tabs do
		if tab.window == window then
			gui.Enabled = true
			GuiService.TouchControlsEnabled = false -- on a phone the stick and the jump button lie over the window
			counter(false)
			prompt.Enabled = false
			choose(tab)
			return
		end
	end
	shut()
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
		messageAt = -math.huge
		if value then
			say(value)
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
	size = if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		fit()
		show()
	end) else nil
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
