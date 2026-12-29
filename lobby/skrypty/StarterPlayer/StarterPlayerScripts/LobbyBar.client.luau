--!strict
-- StarterPlayerScripts.LobbyBar (place "Lobby"): the ribbons at the top of the screen: EQUIPPED, UPGRADES, PLAY, SHOP and the wheel of
-- fortune. PLAY is wide and stands exactly in the middle; the others are square and have a picture.
-- PLAY asks SSS.Lobby for a free chamber. The others only set the attribute Window of the player (on this client): it is the name of the
-- open window, and the scripts of the windows listen to it. While a window is open the bar is hidden.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local BarIcons = require(RS:WaitForChild("BarIcons")) :: any
local Ui = require(RS:WaitForChild("LobbyUi")) :: any
local remote = RS:WaitForChild("Chamber") :: RemoteEvent
local player = Players.LocalPlayer

if not game:IsLoaded() then
	game.Loaded:Wait()
end
-- the windows of the shop work when it is open; ShopConfig is not in the place before that
local shop = RS:FindFirstChild("ShopConfig")
local open = shop ~= nil and ((require(shop :: ModuleScript) :: any).OPEN or RunService:IsStudio())

local SQUARE, PLAY, GAP, ICON = Vector2.new(106, 98 + Ui.TAIL), Vector2.new(320, 108 + Ui.TAIL), 12, 56
local WIDTH = 4 * SQUARE.X + PLAY.X + 4 * GAP
local gui = Ui.screen("LobbyBar", 5)
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- up to the top edge of the screen, beside the buttons of Roblox
local bar = Instance.new("Frame")
bar.Name = "Bar"
bar.BackgroundTransparency = 1
bar.AnchorPoint = Vector2.new(0.5, 0)
bar.Size = UDim2.fromOffset(WIDTH, PLAY.Y)
bar.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = bar

local left = 0
local function add(name: string, color: Color3, size: Vector2, click: () -> ()): any
	local ribbon = Ui.ribbon(bar, name, color, UDim2.fromOffset(left, 0), size, click)
	left += size.X + GAP
	return ribbon
end
local arrange: { (compact: boolean) -> () } = {}
local function addWindow(name: string, color: Color3, works: boolean)
	local ribbon = add(name, color, SQUARE, function()
		player:SetAttribute("Window", name)
	end)
	ribbon.set(works)
	local icon = BarIcons.draw(ribbon.gui, name, UDim2.new(), ICON)
	local text, shadow = Ui.shadowed(ribbon.gui, "Label", string.upper(name), 18, UDim2.fromOffset(0, 74), UDim2.new(1, 0, 0, 18))
	local tag: TextLabel? = nil
	if not works then -- a piece of paper that hangs at the end of the ribbon
		local paper = Ui.label(ribbon.gui, "Soon", "SOON", 18, Ui.INK, UDim2.new(), UDim2.new())
		paper.BackgroundColor3, paper.BackgroundTransparency, paper.BorderSizePixel, paper.ZIndex = Ui.PAPER, 0, 0, 4
		tag = paper
	end
	table.insert(arrange, function(compact) -- on a phone the name would be too small to read, so the picture takes its place
		local size = if compact then 82 else ICON
		icon.Size = UDim2.fromOffset(size, size)
		icon.Position = UDim2.fromOffset((SQUARE.X - size) / 2, if compact then 8 else 10)
		text.Visible, shadow.Visible = not compact, not compact
		if tag then
			local wide = if compact then 90 else 60
			tag.TextSize = if compact then 30 else 18
			tag.Size = UDim2.fromOffset(wide, if compact then 34 else 22)
			tag.Position = UDim2.fromOffset((SQUARE.X - wide) / 2, SQUARE.Y - Ui.TAIL + 2)
		end
	end)
end
addWindow("Equipped", Ui.BLUE, open)
addWindow("Upgrades", Ui.GREEN, open)
local play = add("Play", Ui.RED, PLAY, function()
	remote:FireServer("play")
end)
play.set(true)
Ui.shadowed(play.gui, "Label", "PLAY", 73, UDim2.fromOffset(0, 16), UDim2.new(1, 0, 0, 73))
addWindow("Shop", Ui.GOLD, open)
addWindow("Wheel", Ui.VIOLET, true)

local function fit()
	local screen = gui.AbsoluteSize
	if screen.X <= 0 or screen.Y <= 0 then
		return
	end
	local small = math.clamp(math.min(screen.X, screen.Y) / 720, 0.6, 1) -- the counter of silver in the right corner has this scale
	local middle = gui.AbsolutePosition.X + screen.X / 2
	local free = GuiService.TopbarInset -- what the buttons of Roblox leave; empty as long as they are not there
	local from, to = if free.Width > 0 then free.Min.X else middle - screen.X / 2 + 200, if free.Width > 0 then free.Max.X else middle + screen.X / 2
	local side = math.min(middle - from, to - 210 * small - middle) - 10 -- the same on both sides, or PLAY would not be in the middle
	local size = math.clamp(screen.Y / 720, 0.55, 1.25)
	local beside = math.min(size, 2 * side / WIDTH)
	if beside >= 0.36 then
		scale.Scale = beside
		bar.Position = UDim2.fromScale(0.5, 0)
	else -- a narrow screen: below the buttons of Roblox and the counter
		scale.Scale = math.min(size, (screen.X - 16) / WIDTH)
		bar.Position = UDim2.new(0.5, 0, 0, math.round(GuiService:GetGuiInset().Y + 30 + 54 * small))
	end
	for _, f in arrange do
		f(scale.Scale < 0.7)
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(fit)
fit()

local function show()
	gui.Enabled = player:GetAttribute("Window") == nil
end
player:GetAttributeChangedSignal("Window"):Connect(show)
show()
