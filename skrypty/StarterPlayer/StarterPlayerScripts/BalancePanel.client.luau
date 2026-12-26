-- BETA: StarterPlayerScripts.BalancePanel: the BALANCE button and its window, where admins change the numbers of the game
-- while it runs. Press M to get the cursor.
-- The list of numbers comes from the server (SSS.Balance), which also checks every change. It does not answer players who are
-- not admins, so they never see the button.
-- White = the default, yellow = changed. When the beta is removed, delete it together with SSS.Balance.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Piksele = require(RS:WaitForChild("Piksele"))
local events = RS:WaitForChild("BalanceEvents")

local PX = 2 -- thickness of the frames, like in AdminPanel
local BUTTON = Color3.fromRGB(45, 48, 90)
local CATEGORY = Color3.fromRGB(78, 84, 140)
local ON = Color3.fromRGB(40, 140, 70)
local BLUE = Color3.fromRGB(45, 90, 190)
local LINE = Color3.fromRGB(90, 96, 150)
local WHITE = Color3.new(1, 1, 1)
local GREY = Color3.fromRGB(150, 156, 195)
local YELLOW = Color3.fromRGB(255, 220, 90)

local CHANGED = "CHANGED" -- the first page: all numbers that are not the default
local PAGES_WIDTH = 168
local PAGE_HEIGHT = 25
local INDENT = 8 -- the pages of a category are this much to the right of its name
local ROW_HEIGHT = 34
-- columns of a row: { left edge, width }
local LABEL, DEFAULT, BOX, UNIT, RESET = { 8, 280 }, { 290, 68 }, { 368, 88 }, { 464, 68 }, { 534, 52 }
local ROWS_WIDTH = 588 + 10 -- with the scroll bar
local WIDTH = 8 + PAGES_WIDTH + 8 + ROWS_WIDTH + 8

local stats = {} -- the list from the server; value = the current one
local byId = {}
local categories = {} -- in order: { name, pages = their names, open, button }
local current = CHANGED -- the page on the right
local rows = {} -- [stat] = function that shows its value
local undo = nil -- values from before the last RESET
local paused = false

---------------------------------------------------------------- numbers and texts
local function isChanged(stat)
	return stat.value ~= stat.default
end

local function show(stat, value)
	if stat.options then
		return if stat.names then stat.names[table.find(stat.options, value)] else string.upper(value)
	end
	return (string.gsub(string.format("%.4f", value * (stat.scale or 1)), "%.?0+$", ""))
end

local function read(stat, typed)
	local number = tonumber((string.gsub(string.gsub(typed, ",", "."), "[%s%%]", "")))
	return if number then number / (stat.scale or 1) else nil
end

-- what is next to the number: its unit, which part of all chances it is, or what the game really takes when ALL MONSTERS or
-- SIZE multiplies it
local function unitOf(stat)
	if stat.share then
		local sum = 0
		for _, other in stats do
			sum += if other.share == stat.share then other.value else 0
		end
		return if sum > 0 then `= {math.round(stat.value / sum * 1000) / 10}%` else "= 0%"
	end
	local inGame = stat.value
	for _, id in stat.times or {} do
		inGame *= byId[id].value
	end
	return if inGame ~= stat.value then `= {math.round(inGame * 100) / 100}` else stat.unit or ""
end

local function send(changes)
	events:FireServer("set", changes)
end

---------------------------------------------------------------- pieces
local function text(class, parent, words, color)
	local t = Instance.new(class)
	t.BorderSizePixel = 0
	t.FontFace = Piksele.CZCIONKA
	t.TextSize = 16
	t.TextColor3 = color or WHITE
	t.Text = words
	if class == "TextLabel" then
		t.BackgroundTransparency = 1
		t.TextXAlignment = Enum.TextXAlignment.Left
	elseif class == "TextButton" then
		t.AutoButtonColor = false
		t.BackgroundColor3 = BUTTON
	end
	t.Parent = parent
	return t
end

local function place(object, x, y, width, height)
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(width, height)
	return object
end

local function button(parent, words, onClick)
	local b = text("TextButton", parent, words)
	Piksele.wypuklosc(b, PX)
	Piksele.obrys(b, Piksele.CIEMNY, PX)
	b.MouseButton1Click:Connect(onClick)
	return b
end

local function scrolling(parent)
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.ScrollBarThickness = 8
	s.ScrollBarImageColor3 = LINE
	s.CanvasSize = UDim2.new()
	s.Parent = parent
	return s
end

---------------------------------------------------------------- window
local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "BalancePanel"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local function putOnTop()
	gui.DisplayOrder = if player:GetAttribute("Choosing") then -1 else 6 -- AdminPanel has 5, the cards to choose from 0
end
player:GetAttributeChangedSignal("Choosing"):Connect(putOnTop)
putOnTop()

local window = Instance.new("Frame") -- on the right, so the player in the middle can still be seen
window.AnchorPoint = Vector2.new(1, 0)
window.Position = UDim2.new(1, -12, 0, 12)
window.BorderSizePixel = 0
window.BackgroundColor3 = Piksele.PANEL
window.Active = true
window.Visible = false
window.Parent = gui
Piksele.obrys(window, Piksele.CIEMNY, PX)
local windowScale = Instance.new("UIScale") -- smaller on a phone
windowScale.Parent = window
local function fit()
	local screen = gui.AbsoluteSize
	if screen.X > 0 and screen.Y > 0 then
		windowScale.Scale = math.clamp(math.min((screen.X - 24) / WIDTH, (screen.Y - 24) / 360), 0.3, 1)
		window.Size = UDim2.fromOffset(WIDTH, (screen.Y - 24) / windowScale.Scale)
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

place(text("TextLabel", window, "BALANCE", YELLOW), 12, 8, 100, 24)
local statusText = place(text("TextLabel", window, "", GREY), 120, 8, WIDTH - 180, 24)
local note = text("TextLabel", window, "", YELLOW) -- how to turn the saving on
note.TextWrapped = true
note.Visible = false

local pageList = scrolling(window)
local list = scrolling(window)
local footer = Instance.new("Frame")
footer.BackgroundTransparency = 1
footer.AnchorPoint = Vector2.new(0, 1)
footer.Position = UDim2.new(0, 0, 1, 0)
footer.Size = UDim2.new(1, 0, 0, 48)
footer.Parent = window

local NOTE_HEIGHT = 44
local columns = Instance.new("Frame") -- what the columns are, over the list
columns.BackgroundTransparency = 1
columns.Parent = window
local function layout()
	local top = 40 + (if note.Visible then NOTE_HEIGHT else 0)
	place(columns, 16 + PAGES_WIDTH, top, ROWS_WIDTH, 24)
	place(note, 12, 38, WIDTH - 24, NOTE_HEIGHT - 4)
	pageList.Position = UDim2.fromOffset(8, top)
	pageList.Size = UDim2.new(0, PAGES_WIDTH, 1, -top - 48)
	list.Position = UDim2.fromOffset(16 + PAGES_WIDTH, top + 26)
	list.Size = UDim2.new(0, ROWS_WIDTH, 1, -top - 26 - 48)
end

---------------------------------------------------------------- rows
for _, column in { { "DEFAULT", DEFAULT }, { "NOW", BOX } } do
	local words = place(text("TextLabel", columns, column[1], GREY), column[2][1], 0, column[2][2], 24)
	words.TextXAlignment = if column[1] == "NOW" then Enum.TextXAlignment.Center else Enum.TextXAlignment.Right
end

local function heading(words, y)
	local bar = place(Instance.new("Frame"), 0, y, ROWS_WIDTH - 12, 24)
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = BUTTON
	bar.Parent = list
	place(text("TextLabel", bar, words, Color3.fromRGB(150, 190, 255)), 8, 0, ROWS_WIDTH - 28, 24)
end

local function addRow(stat, y)
	local row = place(Instance.new("Frame"), 0, y, ROWS_WIDTH - 12, ROW_HEIGHT)
	row.BackgroundTransparency = 1
	row.Parent = list
	local label = place(text("TextLabel", row, stat.label), LABEL[1], 0, LABEL[2], ROW_HEIGHT)
	label.TextTruncate = Enum.TextTruncate.AtEnd
	local left = if stat.options then LABEL[1] else DEFAULT[1] -- the name of a choice is longer than a number
	local default = place(text("TextLabel", row, show(stat, stat.default), GREY), left, 0, DEFAULT[1] + DEFAULT[2] - left, ROW_HEIGHT)
	default.TextXAlignment = Enum.TextXAlignment.Right
	local reset = place(button(row, "RESET", function()
		undo = nil
		send({ [stat.id] = stat.default })
	end), RESET[1], 5, RESET[2], ROW_HEIGHT - 10)

	local field, unit
	if stat.options then -- a click takes the next one
		field = place(button(row, "", function()
			undo = nil
			send({ [stat.id] = stat.options[table.find(stat.options, stat.value) % #stat.options + 1] })
		end), BOX[1], 4, UNIT[1] + UNIT[2] - BOX[1] - 8, ROW_HEIGHT - 8)
	else
		local box = place(Instance.new("Frame"), BOX[1], 4, BOX[2], ROW_HEIGHT - 8)
		box.BorderSizePixel = 0
		box.BackgroundColor3 = Piksele.CIEMNY
		box.Parent = row
		Piksele.obrys(box, LINE, PX)
		field = place(text("TextBox", box, ""), 0, 0, BOX[2], ROW_HEIGHT - 8)
		field.BackgroundTransparency = 1
		field.PlaceholderColor3 = GREY
		field.ClearTextOnFocus = true
		field.ClipsDescendants = true
		unit = place(text("TextLabel", row, "", GREY), UNIT[1], 0, UNIT[2], ROW_HEIGHT)
		unit.TextTruncate = Enum.TextTruncate.AtEnd
		field.FocusLost:Connect(function()
			local value = read(stat, field.Text)
			field.Text = show(stat, stat.value) -- the new one comes from the server, already checked
			if value then
				undo = nil
				send({ [stat.id] = value })
			end
		end)
	end

	rows[stat] = function()
		local color = if isChanged(stat) then YELLOW else WHITE
		label.TextColor3, field.TextColor3 = color, color
		reset.Visible = isChanged(stat)
		if stat.options or not field:IsFocused() then
			field.Text = show(stat, stat.value)
		end
		if unit then
			field.PlaceholderText = show(stat, stat.value)
			unit.Text = unitOf(stat)
		end
	end
	rows[stat]()
end

---------------------------------------------------------------- the left side: CHANGED and the categories with their pages
local pageButtons = {}
local notInGame = {} -- [page] = true: a weapon that nobody can get now

-- colors: the open page is blue (or its category, when that one is closed), yellow words = something in it is changed
local function paint()
	local count = {}
	for _, stat in stats do
		if isChanged(stat) then
			count[stat.page] = (count[stat.page] or 0) + 1
			count[CHANGED] = (count[CHANGED] or 0) + 1
		end
	end
	for page, b in pageButtons do
		b.BackgroundColor3 = if page == current then BLUE else BUTTON
		b.TextColor3 = if count[page] then YELLOW elseif notInGame[page] then GREY else WHITE
	end
	pageButtons[CHANGED].Text = `{CHANGED} ({count[CHANGED] or 0})`
	for _, category in categories do
		local changed, inside = false, false
		for _, page in category.pages do
			changed = changed or count[page] ~= nil
			inside = inside or page == current
		end
		local b = category.button
		b.Text = (if category.open then " - " else " + ") .. category.name
		b.BackgroundColor3 = if inside and not category.open then BLUE else CATEGORY
		b.TextColor3 = if changed then YELLOW else WHITE
	end
end

-- puts everything one under another; the pages of a closed category are hidden
local function arrange()
	local width, height = PAGES_WIDTH - 14, PAGE_HEIGHT - 4
	place(pageButtons[CHANGED], 2, 2, width, height)
	local y = 2 + PAGE_HEIGHT
	for _, category in categories do
		place(category.button, 2, y, width, height)
		y += PAGE_HEIGHT
		for _, page in category.pages do
			pageButtons[page].Visible = category.open
			if category.open then
				place(pageButtons[page], 2 + INDENT, y, width - INDENT, height)
				y += PAGE_HEIGHT
			end
		end
	end
	pageList.CanvasSize = UDim2.fromOffset(0, y)
end

local function openOrClose(category)
	category.open = not category.open
	arrange()
	paint()
	if category.open then -- its pages may be under the edge of the list: scrolls to them, but not past the name
		local scale = windowScale.Scale
		local top = (category.button.Position.Y.Offset - 2) * scale
		local bottom = top + (1 + #category.pages) * PAGE_HEIGHT * scale
		local y = math.max(pageList.CanvasPosition.Y, bottom - pageList.AbsoluteWindowSize.Y)
		pageList.CanvasPosition = Vector2.new(0, math.min(y, top))
	end
end

---------------------------------------------------------------- pages
local function onPage(stat, page)
	return if page == CHANGED then isChanged(stat) else stat.page == page
end

local function showPage(page)
	local sameAsBefore = page == current
	current = page
	list:ClearAllChildren()
	table.clear(rows)
	local y, last = 0, nil
	for _, stat in stats do
		if onPage(stat, page) then
			local section = if page == CHANGED then stat.page .. ": " .. stat.section else stat.section
			if section ~= last then
				last = section
				y += if y > 0 then 6 else 0
				heading(section, y)
				y += 26
			end
			addRow(stat, y)
			y += ROW_HEIGHT
		end
	end
	if y == 0 then
		local nothing = place(text("TextLabel", list, "NOTHING IS CHANGED YET. OPEN A CATEGORY ON THE LEFT, CHOOSE A PAGE, CLICK A NUMBER, TYPE A NEW ONE.", GREY), 8, 8, ROWS_WIDTH - 40, 60)
		nothing.TextWrapped = true
		nothing.TextYAlignment = Enum.TextYAlignment.Top
	end
	list.CanvasSize = UDim2.fromOffset(0, y + 8)
	if not sameAsBefore then
		list.CanvasPosition = Vector2.zero
	end
	paint()
end

local undoButton
-- after new values
local function refresh()
	paint()
	undoButton.Visible = undo ~= nil
	for _, update in rows do
		update()
	end
end

local function resetPage(page)
	local before, defaults = {}, {}
	for _, stat in stats do
		if isChanged(stat) and onPage(stat, page) then
			before[stat.id], defaults[stat.id] = stat.value, stat.default
		end
	end
	if next(before) ~= nil then
		undo = before
		send(defaults)
	end
end

local pauseButton = place(button(footer, "", function()
	events:FireServer("pause", not paused)
end), 8, 8, 112, 32)
place(button(footer, "RESET PAGE", function()
	resetPage(current)
end), 184, 8, 112, 32)
place(button(footer, "RESET ALL", function()
	resetPage(CHANGED)
end), 304, 8, 104, 32)
undoButton = place(button(footer, "UNDO", function()
	local before = undo
	undo = nil
	if before then
		send(before)
	end
end), 416, 8, 64, 32)
undoButton.BackgroundColor3 = ON
undoButton.Visible = false
local loadButton = place(button(footer, "LOAD MY NUMBERS", function()
	events:FireServer("load")
end), 488, 8, 168, 32)
loadButton.Visible = false

---------------------------------------------------------------- the BALANCE button, next to ADMIN
local listOfPlayers = nil -- was Roblox's list of players on? It covers the corner of the window
local open = button(gui, "BALANCE", function()
	window.Visible = not window.Visible
	if window.Visible then
		listOfPlayers = StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	elseif listOfPlayers then
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
	end
end)
open.AnchorPoint = Vector2.new(0, 1)
open.Position = UDim2.new(0, 120, 1, -12)
open.Size = UDim2.fromOffset(112, 32)
open.BackgroundColor3 = BLUE

---------------------------------------------------------------- messages from the server
local STATUS = {
	loading = "LOADING...",
	waiting = "SAVING...",
	saved = "SAVED FOR THE NEXT TEST",
	["no access"] = "NOT SAVED",
	failed = "NOT SAVED, TRYING AGAIN...",
	live = "LIVE SERVER: NOT SAVED",
}
local NOTE = "TO KEEP CHANGES AFTER PLAY, IN STUDIO: FILE > EXPERIENCE SETTINGS > SECURITY > ENABLE STUDIO ACCESS TO API SERVICES"

local function addPage(page)
	pageButtons[page] = button(pageList, page, function()
		showPage(page)
	end)
end

local function start(fromServer)
	stats = fromServer
	addPage(CHANGED)
	local byName = {}
	for _, stat in stats do
		byId[stat.id] = stat
		local category = byName[stat.category]
		if not category then
			category = { name = stat.category, pages = {}, open = #categories == 0 } -- at the start only the first one is open
			category.button = button(pageList, "", function()
				openOrClose(category)
			end)
			category.button.TextXAlignment = Enum.TextXAlignment.Left
			byName[stat.category] = category
			table.insert(categories, category)
		end
		if not pageButtons[stat.page] then
			addPage(stat.page)
			table.insert(category.pages, stat.page)
			notInGame[stat.page] = stat.notInGame
		end
	end
	arrange()
	layout()
	fit()
	showPage(categories[1].pages[1])
	refresh()
	gui.Parent = player:WaitForChild("PlayerGui")
	fit()
end

events.OnClientEvent:Connect(function(what, ...)
	if what == "list" and #stats == 0 then
		start(...)
	elseif what == "values" then
		local before = #stats
		local changedPage = false
		for id, value in (...) do
			local stat = byId[id]
			if stat then
				local was = isChanged(stat)
				stat.value = value
				changedPage = changedPage or was ~= isChanged(stat)
			end
		end
		if before > 0 then
			if current == CHANGED and changedPage then
				showPage(CHANGED)
			end
			refresh()
		end
	elseif what == "status" then
		local kind = ...
		statusText.Text = STATUS[kind] or ""
		statusText.TextColor3 = if kind == "no access" or kind == "failed" then YELLOW else GREY
		note.Text = NOTE
		note.Visible = kind == "no access"
		loadButton.Visible = kind == "live"
		layout()
	elseif what == "paused" then
		paused = ...
		pauseButton.Text = "PAUSE: " .. (if paused then "ON" else "OFF")
		pauseButton.BackgroundColor3 = if paused then ON else BUTTON
	end
end)
events:FireServer("hello")
