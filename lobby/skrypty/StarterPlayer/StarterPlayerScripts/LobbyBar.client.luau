--!strict
-- StarterPlayerScripts.LobbyBar (place "Lobby"): the buttons at the top of the screen: EQUIPPED, PLAY, SHOP, UPGRADES.
-- PLAY asks SSS.Lobby for a free chamber. The others only set the attribute Window of the player (on this client): it is the name of the
-- open window, and the scripts of the windows listen to it. While a window is open the bar is hidden.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Ui = require(RS:WaitForChild("LobbyUi")) :: any
local remote = RS:WaitForChild("Chamber") :: RemoteEvent
local player = Players.LocalPlayer

if not game:IsLoaded() then
	game.Loaded:Wait()
end
-- the windows of the shop work when it is open; ShopConfig is not in the place before that
local shop = RS:FindFirstChild("ShopConfig")
local open = shop ~= nil and ((require(shop :: ModuleScript) :: any).OPEN or RunService:IsStudio())

local HEIGHT, GAP, TOP = 64, 14, 14
local gui = Ui.screen("LobbyBar", 5)
local bar = Instance.new("Frame")
bar.Name = "Bar"
bar.BackgroundTransparency = 1
bar.AnchorPoint = Vector2.new(0.5, 0)
bar.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = bar

local width = 0
local function add(name: string, text: string, letters: number, wide: number, high: number, click: () -> ()): any
	local b = Ui.button(bar, name, text, letters, UDim2.fromOffset(width, (HEIGHT - high) / 2), UDim2.fromOffset(wide, high), click)
	width += wide + GAP
	return b
end
local function addWindow(name: string)
	local b = add(name, string.upper(name), 20, 150, 48, function()
		player:SetAttribute("Window", name)
	end)
	b.set(if open then "choice" else "off")
	if not open then
		b.text.Size = UDim2.new(1, 0, 0, 28)
		Ui.label(b.gui, "Soon", "SOON", 16, Ui.SOFT, UDim2.fromOffset(0, 24), UDim2.new(1, 0, 0, 16))
	end
end
addWindow("Equipped")
add("Play", "PLAY", 40, 200, HEIGHT, function()
	remote:FireServer("play")
end).set("main")
addWindow("Shop")
addWindow("Upgrades")
width -= GAP
bar.Size = UDim2.fromOffset(width, HEIGHT)

local function fit()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local screen = camera.ViewportSize
	-- the counter of silver stands in the right corner; on a small screen the bar goes a little to the left of the middle
	local small = math.clamp(math.min(screen.X, screen.Y) / 720, 0.6, 1)
	local upright = screen.X < screen.Y
	local right = if upright then 12 else 20 + 190 * small + 20
	scale.Scale = math.min(1, math.max(0.75, screen.Y / 720), (screen.X - right - 12) / width)
	local half = width * scale.Scale / 2
	bar.Position = UDim2.fromOffset(math.round(math.min(screen.X / 2, screen.X - right - half)), if upright then math.round(TOP + 54 * small + 20) else TOP)
end
local function watch()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	fit()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
watch()

local function show()
	gui.Enabled = player:GetAttribute("Window") == nil
end
player:GetAttributeChangedSignal("Window"):Connect(show)
show()
