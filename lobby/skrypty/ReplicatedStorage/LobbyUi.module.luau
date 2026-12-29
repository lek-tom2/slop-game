--!strict
-- ReplicatedStorage.LobbyUi (place "Lobby"): the look of the windows and buttons of the lobby: a merchant's book (chosen by the owner).
-- A window says what it needs, where, and what a button means ("main", "off"...), never how it looks, so a new style changes only
-- this file. Everything is made of frames, no pictures.
local Piksele = require(script.Parent:WaitForChild("Piksele")) :: any

-- main = the thing to click, danger = leave or close, choice = can be chosen, chosen = is chosen, off = does not work now
export type Kind = "main" | "danger" | "choice" | "chosen" | "off"
export type Button = { gui: TextButton, text: TextLabel, set: (kind: Kind) -> () }
export type Ribbon = { gui: TextButton, set: (on: boolean) -> () }

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local Ui = {}
Ui.PAPER, Ui.COVER, Ui.GOLD = Color3.fromRGB(236, 220, 178), Color3.fromRGB(110, 47, 36), Color3.fromRGB(217, 164, 58)
Ui.RED, Ui.BLUE, Ui.GREEN = Color3.fromRGB(179, 50, 58), Color3.fromRGB(47, 95, 184), Color3.fromRGB(60, 138, 74)
Ui.VIOLET, Ui.GREY = Color3.fromRGB(116, 66, 158), Color3.fromRGB(112, 104, 100)
Ui.INK, Ui.SOFT, Ui.CREAM = Color3.fromRGB(59, 38, 22), Color3.fromRGB(107, 74, 44), Color3.fromRGB(255, 243, 208) -- texts: on paper, weaker, on a color
local LOOK: { [Kind]: { back: Color3, text: Color3 } } = {
	main = { back = Ui.RED, text = Ui.CREAM },
	danger = { back = Color3.fromRGB(192, 40, 50), text = Ui.CREAM },
	choice = { back = Color3.fromRGB(216, 194, 144), text = Ui.INK },
	chosen = { back = Ui.BLUE, text = Ui.CREAM },
	off = { back = Color3.fromRGB(222, 203, 158), text = Color3.fromRGB(160, 136, 98) },
}

function Ui.screen(name: string, order: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = order
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

-- letters = TextSize; one letter is about 0.55 of it wide
function Ui.label(parent: Instance, name: string, text: string, letters: number, color: Color3, position: UDim2, box: UDim2): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.FontFace = Piksele.CZCIONKA
	t.Text = text
	t.TextSize = letters
	t.TextColor3 = color
	t.Position = position
	t.Size = box
	t.ZIndex = 3
	t.Parent = parent
	return t
end

-- a light text on a color, with a hard shadow; gives the text and the shadow
function Ui.shadowed(parent: Instance, name: string, text: string, letters: number, position: UDim2, box: UDim2): (TextLabel, TextLabel)
	local deep = math.max(2, math.round(letters / 18))
	local shadow = Ui.label(parent, name .. "Shadow", text, letters, BLACK, position + UDim2.fromOffset(deep, deep), box)
	shadow.TextTransparency = 0.5
	shadow.ZIndex = 2
	return Ui.label(parent, name, text, letters, Ui.CREAM, position, box), shadow
end

-- a rectangle with cut corners (cut = pixels), smaller than its parent by the inset on every side
local function sheet(parent: GuiObject, color: Color3, cut: number, inset: number): { Frame }
	local both = inset + cut
	return {
		Piksele.kostka(parent, color, UDim2.fromOffset(both, inset), UDim2.new(1, -2 * both, 1, -2 * inset)),
		Piksele.kostka(parent, color, UDim2.fromOffset(inset, both), UDim2.new(1, -2 * inset, 1, -2 * both)),
	}
end

-- a sheet of paper with a cover around it; the scale is for small screens
function Ui.panel(parent: Instance, name: string, width: number, height: number): (Frame, UIScale)
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.Active = true
	panel.BackgroundTransparency = 1
	panel.Size = UDim2.fromOffset(width, height)
	panel.Parent = parent
	Piksele.kostka(panel, BLACK, UDim2.new(0, 10, 1, 0), UDim2.new(1, -20, 0, 6)).BackgroundTransparency = 0.65 -- its shadow
	sheet(panel, Ui.COVER, 10, 0)
	sheet(panel, Ui.PAPER, 8, 6)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	return panel, scale
end

local function touchable(parent: Instance, name: string, position: UDim2, size: UDim2, click: () -> (), paint: (over: boolean) -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.Position = position
	b.Size = size
	b.ZIndex = 2
	b.Parent = parent
	b.Activated:Connect(function()
		paint(false) -- a click often hides the button, and then the mouse never leaves it
		click()
	end)
	b.MouseEnter:Connect(function()
		paint(true)
	end)
	b.MouseLeave:Connect(function()
		paint(false)
	end)
	return b
end

function Ui.button(parent: Instance, name: string, text: string, letters: number, position: UDim2, size: UDim2, click: () -> ()): Button
	local kind: Kind = "off"
	local works, sheets, label = false, {} :: { Frame }, nil :: TextLabel?
	local function paint(over: boolean)
		local look = LOOK[kind]
		for _, f in sheets do
			f.BackgroundColor3 = if over and works then look.back:Lerp(WHITE, 0.15) else look.back
		end
		(label :: TextLabel).TextColor3 = look.text
	end
	local b = touchable(parent, name, position, size, click, paint)
	sheets = sheet(b, WHITE, 6, 0)
	Piksele.kostka(b, WHITE, UDim2.fromOffset(6, 0), UDim2.new(1, -12, 0, 4)).BackgroundTransparency = 0.8
	Piksele.kostka(b, BLACK, UDim2.new(0, 6, 1, -5), UDim2.new(1, -12, 0, 5)).BackgroundTransparency = 0.8
	local t = Ui.label(b, "Label", text, letters, WHITE, UDim2.new(), UDim2.fromScale(1, 1))
	label = t
	local function set(new: Kind)
		kind = new
		works = new ~= "off" and new ~= "chosen"
		b.Active, b.Interactable = works, works
		b:SetAttribute("Kind", new) -- for tests
		paint(false)
	end
	set("off")
	return { gui = b, text = t, set = set }
end

-- a ribbon that hangs from the top edge of the screen; its end is cut like a V. What stands on it has to be over TAIL
Ui.TAIL = 16
function Ui.ribbon(parent: Instance, name: string, color: Color3, position: UDim2, size: Vector2, click: () -> ()): Ribbon
	local on, pieces = true, {} :: { Frame }
	local function paint(over: boolean)
		local now = if not on then color:Lerp(Ui.GREY, 0.7) elseif over then color:Lerp(WHITE, 0.15) else color
		for _, f in pieces do
			f.BackgroundColor3 = now
		end
	end
	local b = touchable(parent, name, position, UDim2.fromOffset(size.X, size.Y), click, paint)
	local body, STEP = size.Y - Ui.TAIL, 4
	pieces[1] = Piksele.kostka(b, color, UDim2.new(), UDim2.fromOffset(size.X, body))
	for y = 0, Ui.TAIL - STEP, STEP do
		local wide = math.round(size.X / 2 * (1 - (y + STEP / 2) / Ui.TAIL))
		table.insert(pieces, Piksele.kostka(b, color, UDim2.fromOffset(0, body + y), UDim2.fromOffset(wide, STEP)))
		table.insert(pieces, Piksele.kostka(b, color, UDim2.fromOffset(size.X - wide, body + y), UDim2.fromOffset(wide, STEP)))
	end
	Piksele.kostka(b, WHITE, UDim2.new(), UDim2.new(0, 6, 1, -STEP)).BackgroundTransparency = 0.82
	Piksele.kostka(b, BLACK, UDim2.new(1, -6, 0, 0), UDim2.new(0, 6, 1, -STEP)).BackgroundTransparency = 0.8
	return {
		gui = b,
		set = function(works: boolean)
			on = works
			b.Active, b.Interactable = works, works
			b:SetAttribute("Kind", if works then "main" else "off") -- for tests
			paint(false)
		end,
	}
end

return Ui
