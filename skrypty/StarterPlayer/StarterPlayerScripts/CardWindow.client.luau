--!strict
-- StarterPlayerScripts.CardWindow: the window in which the player takes a card after a new level. The server (SSS.Ataki) sends
-- the cards and the buttons under them through RS.LevelUp, RS.CardShow draws and moves all that, and here are the screen it is
-- on, the keys 1, 2, 3, WASD and Enter, the mouse, the gamepad and what the window needs from the rest of the HUD.
-- The server decides about everything: from here it only hears what the player has clicked.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CardArt = require(RS:WaitForChild("CardArt"))
local CardShow = require(RS:WaitForChild("CardShow"))
local CardSounds = require(RS:WaitForChild("CardSounds"))

local levelUp = RS:WaitForChild("LevelUp") :: RemoteEvent
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "CardWindow"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ClipToDeviceSafeArea = false -- the shade reaches the edges of a phone with a notch
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 0 -- above the HUD (-1), below the chest window (20)
gui.Parent = playerGui
CardShow.build(gui)
task.spawn(CardSounds.preload)

local function layout()
	local size, inset = gui.AbsoluteSize, GuiService.TopbarInset
	if size.X > 0 then
		-- the bar at the top (RS.PasekHUD) is as tall as Roblox's top bar, or 58 px without it
		CardShow.resize(size.X, size.Y, if inset.Width > 0 then math.max(inset.Max.Y, 44) else 58)
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(layout)
layout()

---------------------------------------------------------------- what the window takes from the rest of the HUD
CardShow.send = function(what, more)
	levelUp:FireServer(what, more)
end

CardShow.gold = function()
	return player:GetAttribute("Zloto") :: number? or 0
end
local function goldOnBar(): Instance? -- the coin and the number (RS.PasekHUD, made by MobyHUD)
	local bar = playerGui:FindFirstChild("PasekHUD")
	return bar and bar:FindFirstChild("Zloto", true)
end
local changed = false -- the number on the bar is not as MobyHUD wrote it
CardShow.showGold = function(amount: number?, color: Color3?)
	if not amount and not color and not changed then
		return
	end
	local place = goldOnBar()
	local number = place and place:FindFirstChild("Napis")
	if number and number:IsA("TextLabel") then
		number.Text = tostring(amount or CardShow.gold())
		number.TextColor3 = color or Color3.new(1, 1, 1)
		changed = amount ~= nil or color ~= nil
	end
end
local function middleOf(object: GuiObject): Vector2
	return object.AbsolutePosition + object.AbsoluteSize / 2 - gui.AbsolutePosition
end
CardShow.purse = function()
	local place = goldOnBar()
	local coin = place and place:FindFirstChildWhichIsA("Frame")
	return if coin then middleOf(coin) else nil
end

-- the slot in which this card already is, or the first empty one (StarterPlayerScripts.LoadoutHUD)
local otherwise = CardShow.slot
CardShow.slot = function(card)
	local hud = playerGui:FindFirstChild("LoadoutHUD")
	local slots = hud and hud:FindFirstChild("Left")
	local empty: GuiObject? = nil
	for i = 1, 4 do
		local slot = slots and slots:FindFirstChild((if card.typ == "bron" then "Weapon" else "Upgrade") .. i)
		if slot and slot:IsA("GuiObject") then
			local id = slot:GetAttribute("Card")
			if id == card.id then
				return middleOf(slot), slot.AbsoluteSize.X
			end
			empty = empty or if id == nil then slot else nil
		end
	end
	if empty then
		return middleOf(empty), empty.AbsoluteSize.X
	end
	return otherwise(card)
end

---------------------------------------------------------------- keys, mouse, gamepad
local keys = Instance.new("InputContext")
keys.Name = "CardWindow"
keys.Priority = 2000
keys.Sink = true
keys.Enabled = false -- only while the window is open
for i, codes in
	{
		{ Enum.KeyCode.One, Enum.KeyCode.KeypadOne },
		{ Enum.KeyCode.Two, Enum.KeyCode.KeypadTwo },
		{ Enum.KeyCode.Three, Enum.KeyCode.KeypadThree },
	}
do
	local action = Instance.new("InputAction")
	action.Name = "Card" .. i
	action.Type = Enum.InputActionType.Bool
	for _, code in codes do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = action
	end
	action.Pressed:Connect(function()
		if not UserInputService:GetFocusedTextBox() then -- a number typed in a panel does not choose a card
			CardShow.chooseCard(i)
		end
	end)
	action.Parent = keys
end
keys.Parent = RS

local hits = CardShow.hits()
local function use(n: number)
	if n <= 3 then
		CardShow.chooseCard(n)
	else
		CardShow.useButton(hits[n].Name)
	end
end
local noFrame = Instance.new("Frame") -- a selected card or button is raised and lighter, it needs no frame around it
noFrame.BackgroundTransparency = 1
for n, hit in hits do
	hit.SelectionImageObject = noFrame
	hit.Activated:Connect(function()
		use(n)
	end)
end

local mouseAt, mouseMoved = Vector2.zero, false
local onKeys: number? = nil -- which of hits WASD have reached; nil = the mouse points
-- which of hits the player points at, 0 = none
local function pointed(): number
	local input = UserInputService.PreferredInput
	if input == Enum.PreferredInput.KeyboardAndMouse then
		-- it is in the middle of the screen when the window opens, but this does not mean that he points at the middle card
		local at = UserInputService:GetMouseLocation()
		if onKeys and (at - mouseAt).Magnitude <= 3 then
			return onKeys
		elseif onKeys then
			onKeys, mouseMoved = nil, true
		end
		mouseMoved = mouseMoved or (at - mouseAt).Magnitude > 3
		return if mouseMoved then CardShow.at(at) else 0
	elseif input == Enum.PreferredInput.Gamepad then
		local selected = GuiService.SelectedObject
		if CardShow.oddsList().isOpen() then
			local button = CardShow.oddsList().closeButton()
			if not (selected and selected:IsDescendantOf(button.Parent :: Instance)) then
				GuiService.SelectedObject = button
			end
		elseif hits[1].Visible and not table.find(hits, selected :: TextButton) then
			GuiService.SelectedObject = if hits[3].Visible then hits[2] else hits[1]
		end
		return table.find(hits, GuiService.SelectedObject :: TextButton) or 0
	end
	return 0
end

-- W, A, S, D go over the cards and the buttons, Enter takes what they have reached. This context does not sink the keys: the player
-- stands anyway while he chooses (Movement), and Roblox has to hear when he lets go of W.
local walk = Instance.new("InputContext")
walk.Name = "CardWindowWalk"
walk.Priority = 2000
walk.Enabled = false
local held: { [Enum.KeyCode]: boolean } = {} -- pressed since before the window opened: he was running, not choosing
local typed = -math.huge -- when he has finished writing; Enter that sends a message does not choose a card
UserInputService.TextBoxFocusReleased:Connect(function()
	typed = os.clock()
end)
local WALK = {
	[Enum.KeyCode.W] = Vector2.new(0, -1),
	[Enum.KeyCode.A] = Vector2.new(-1, 0),
	[Enum.KeyCode.S] = Vector2.new(0, 1),
	[Enum.KeyCode.D] = Vector2.new(1, 0),
	[Enum.KeyCode.Return] = Vector2.zero,
	[Enum.KeyCode.KeypadEnter] = Vector2.zero,
}
for code, way in WALK do
	local action = Instance.new("InputAction")
	action.Name = code.Name
	action.Type = Enum.InputActionType.Bool
	local binding = Instance.new("InputBinding")
	binding.KeyCode = code
	binding.Parent = action
	action.Pressed:Connect(function()
		if held[code] or UserInputService:GetFocusedTextBox() or os.clock() - typed < 0.2 then
			return
		end
		if way ~= Vector2.zero then
			local now = CardShow.beside(pointed(), way.X, way.Y)
			if now > 0 then
				onKeys, mouseAt = now, UserInputService:GetMouseLocation()
			end
		elseif CardShow.oddsList().isOpen() then
			CardShow.oddsList().close()
		elseif onKeys then
			use(onKeys)
		end
	end)
	action.Parent = walk
end
walk.Parent = RS
local function holdKeys()
	for code in WALK do
		held[code] = UserInputService:IsKeyDown(code)
	end
end
local function letGo()
	for code in held do
		held[code] = held[code] and UserInputService:IsKeyDown(code)
	end
end

local function showKeys()
	CardShow.showKeys(UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse)
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(showKeys)
showKeys()

---------------------------------------------------------------- opening and closing
type Message = { cards: { CardArt.Data }, level: number, tools: CardShow.Tools, odds: CardShow.Odds }
local waiting: Message? = nil -- the next cards, when they come before the window has closed
local stepping: RBXScriptConnection? = nil
local forgotten = 0 -- seconds; the window is open, but the server does not wait for a choice

local function closed()
	keys.Enabled, walk.Enabled = false, false
	if stepping then
		stepping:Disconnect()
		stepping = nil
	end
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
end

local function close()
	waiting = nil
	CardShow.close()
	CardSounds.stop()
	closed()
end

local step: (number) -> ()
local function open(m: Message)
	waiting, forgotten, onKeys = nil, 0, nil
	holdKeys()
	mouseAt, mouseMoved = UserInputService:GetMouseLocation(), false
	CardShow.open(m.cards, m.level, m.tools, m.odds)
	keys.Enabled, walk.Enabled = true, true
	stepping = stepping or RunService.RenderStepped:Connect(step)
end

function step(dt: number)
	-- He has died and a new run begins: the cards of the old one must not stay on the screen
	forgotten = if player:GetAttribute("Choosing") or CardShow.isLeaving() then 0 else forgotten + dt
	if forgotten > 0.5 then
		close()
		return
	end
	letGo()
	CardShow.point(pointed())
	CardShow.step(math.min(dt, 0.05)) -- a slow frame does not skip a part of the animation
	if not CardShow.isOpen() then
		if waiting then
			open(waiting)
		else
			closed()
		end
	end
end
player.CharacterAdded:Connect(close)

-- note = why the same cards come again: "limit" or "poor" when the server did not let him use a button, "bought" or "cancelled"
-- after Roblox's window with a purchase; nil = new cards
levelUp.OnClientEvent:Connect(function(cards: { CardArt.Data }, level: number, tools: CardShow.Tools, note: string?, odds: CardShow.Odds)
	local message = { cards = cards, level = level, tools = tools, odds = odds }
	if waiting then
		waiting = message
	elseif not CardShow.isOpen() then
		if note ~= "bought" and note ~= "cancelled" then
			open(message)
		end
	elseif note then
		CardShow.update(cards, tools, note, odds)
	elseif CardShow.awaitsCards() then
		CardShow.deal(cards, tools, odds)
	elseif CardShow.isLeaving() then
		waiting = message
	else
		open(message)
	end
end)
