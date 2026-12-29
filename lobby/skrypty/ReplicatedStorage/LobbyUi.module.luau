--!strict
-- ReplicatedStorage.LobbyUi (place "Lobby"): the look of the windows and buttons of the lobby. A window says what it needs, where, and
-- what a button means ("main", "off"...), never how it looks, so a new style changes only this file.
local Piksele = require(script.Parent:WaitForChild("Piksele")) :: any

-- main = the thing to click, danger = leave or close, choice = can be chosen, chosen = is chosen, off = does not work now
export type Kind = "main" | "danger" | "choice" | "chosen" | "off"
export type Button = { gui: TextButton, text: TextLabel, set: (kind: Kind) -> () }

local WHITE, DARK = Color3.new(1, 1, 1), Piksele.CIEMNY
local LOOK: { [Kind]: { back: Color3, text: Color3 } } = {
	main = { back = Color3.fromRGB(62, 170, 86), text = WHITE },
	danger = { back = Color3.fromRGB(196, 62, 58), text = WHITE },
	choice = { back = Color3.fromRGB(66, 82, 160), text = WHITE },
	chosen = { back = Color3.fromRGB(255, 205, 50), text = DARK },
	off = { back = Color3.fromRGB(50, 54, 82), text = Color3.fromRGB(146, 152, 184) },
}

local Ui = {}
Ui.TITLE, Ui.TEXT, Ui.SOFT = Color3.fromRGB(255, 205, 50), WHITE, Color3.fromRGB(170, 178, 222) -- colors of texts
Ui.HEAD = 60 -- the title takes so much of the height of a panel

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

-- a window with a title; the scale is for small screens
function Ui.panel(parent: Instance, name: string, width: number, height: number): (Frame, UIScale, TextLabel)
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.Size = UDim2.fromOffset(width, height)
	panel.BorderSizePixel = 0
	panel.BackgroundColor3 = Piksele.PANEL
	panel.Parent = parent
	Piksele.obrys(panel, DARK, 4)
	Piksele.kostka(panel, Color3.fromRGB(43, 50, 98), UDim2.new(), UDim2.new(1, 0, 0, Ui.HEAD - 8))
	Piksele.kostka(panel, DARK, UDim2.fromOffset(0, Ui.HEAD - 8), UDim2.new(1, 0, 0, 4))
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	return panel, scale, Ui.label(panel, "Title", "", 32, Ui.TITLE, UDim2.new(), UDim2.new(1, 0, 0, Ui.HEAD - 8))
end

function Ui.button(parent: Instance, name: string, text: string, letters: number, position: UDim2, size: UDim2, click: () -> ()): Button
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.BorderSizePixel = 0
	b.Position = position
	b.Size = size
	b.ZIndex = 2
	b.Parent = parent
	Piksele.obrys(b, DARK, 4)
	Piksele.kostka(b, WHITE, UDim2.new(), UDim2.new(1, 0, 0, 4)).BackgroundTransparency = 0.7
	Piksele.kostka(b, DARK, UDim2.new(0, 0, 1, -6), UDim2.new(1, 0, 0, 6)).BackgroundTransparency = 0.6
	b.Activated:Connect(click)
	local label = Ui.label(b, "Label", text, letters, WHITE, UDim2.new(), UDim2.new(1, 0, 1, -4))
	return {
		gui = b, text = label,
		set = function(kind: Kind)
			local works = kind ~= "off" and kind ~= "chosen"
			b.Active, b.Interactable = works, works
			b.BackgroundColor3, label.TextColor3 = LOOK[kind].back, LOOK[kind].text
		end,
	}
end

return Ui
