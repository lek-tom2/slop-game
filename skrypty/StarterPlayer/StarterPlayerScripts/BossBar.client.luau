--!strict
-- StarterPlayerScripts.BossBar: health of the bosses, in the middle of the screen under the top bar. One boss has a big bar, several
-- have smaller ones under each other. The numbers come from the server (RS.BossHealth, see SSS.BossHealth).
-- The bar falls softly and the part he has just lost stays bright for a moment.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Piksele = require(RS:WaitForChild("Piksele")) :: any
local folder = RS:WaitForChild("BossHealth")

local FILL_TIME = 0.8 -- seconds in which a new bar fills
local SOFT = 14 -- how quickly the red part follows the health
local LOST_WAIT, LOST_SPEED = 0.45, 0.6 -- the lost part waits so many seconds, then loses so much of the bar per second
local DEAD_STAYS = 1.4 -- seconds an empty bar stays
local COLUMN = 5 -- more bars than that go into a second column
local WIDEST = 560
-- StarterPlayerScripts.LoadoutHUD, top left: its width and height before scaling
local HUD_WIDTH, HUD_HEIGHT = 262, 172

local RED, LIGHT, SHADE = Color3.fromRGB(196, 34, 44), Color3.fromRGB(255, 112, 96), Color3.fromRGB(122, 16, 38)
local LOST = Color3.fromRGB(255, 226, 150)
local BACK, BONE = Color3.fromRGB(36, 18, 30), Color3.fromRGB(216, 204, 170)

local gui = Instance.new("ScreenGui")
gui.Name = "BossBar"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = -1 -- under the game windows
gui.Enabled = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.FontFace = Piksele.CZCIONKA
title.TextColor3 = Color3.new(1, 1, 1)
title.TextStrokeColor3, title.TextStrokeTransparency = Color3.new(0, 0, 0), 0
title.AnchorPoint = Vector2.new(0.5, 0)
title.Parent = gui

type Bar = {
	id: number, entry: Instance, frame: Frame, fill: Frame, lost: Frame, notches: Frame,
	health: number, red: number, bright: number, wait: number, age: number, dead: number?,
}
local bars: { Bar } = {}

local function layout()
	gui.Enabled = #bars > 0
	local size = gui.AbsoluteSize
	if #bars == 0 or size.X == 0 then
		return
	end
	-- the same sums as in LoadoutHUD, so that the bar never covers it
	local inset = GuiService.TopbarInset
	local top = (if inset.Width > 0 then math.max(inset.Max.Y, 44) else 58) + 8
	local factor = math.clamp(math.min(size.X / 960, size.Y / 640), 0.65, 1)
	local small = math.min(size.X, size.Y) < 560
	local width = math.min(WIDEST, size.X - 2 * (14 + HUD_WIDTH * factor + 14))
	if width < 200 then -- a phone held upright: under the weapons
		width = math.min(WIDEST, size.X - 40)
		top += HUD_HEIGHT * factor + 8
	end
	width = Piksele.siatka(width, 2)
	local text = if small then 16 else 24
	local one = #bars == 1
	local height = if one then (if small then 14 else 20) elseif small then 8 else 12
	local step = height + (if small then 7 else 9)
	local columns = math.ceil(#bars / COLUMN)
	local wide = Piksele.siatka((width - (columns - 1) * 12) / columns, 2)
	local left = math.floor((size.X - width) / 2)

	local living = 0
	for _, bar in bars do
		living += if bar.dead then 0 else 1
	end
	local name = bars[1].entry:GetAttribute("Boss") or "BOSS"
	title.Text = if living > 1 then `{name} x{living}` else name
	title.TextSize = text
	title.Size = UDim2.fromOffset(width, text)
	title.Position = UDim2.fromOffset(math.floor(size.X / 2), top)
	for i, bar in bars do
		local column, row = (i - 1) // COLUMN, (i - 1) % COLUMN
		bar.frame.Position = UDim2.fromOffset(left + column * (wide + 12), top + text + 8 + row * step)
		bar.frame.Size = UDim2.fromOffset(wide, height)
		bar.notches.Visible = one
	end
end

local function draw(bar: Bar)
	bar.fill.Size = UDim2.fromScale(bar.red, 1)
	bar.lost.Size = UDim2.fromScale(math.max(bar.bright, bar.red), 1)
end

local function remove(bar: Bar)
	local i = table.find(bars, bar)
	if i then
		table.remove(bars, i)
		bar.frame:Destroy()
		layout()
	end
end

local running: RBXScriptConnection? = nil
local function step(dt: number)
	for i = #bars, 1, -1 do
		local bar = bars[i]
		bar.age += dt
		if bar.age < FILL_TIME then -- fills when he comes
			bar.red = bar.health * bar.age / FILL_TIME
			bar.bright = bar.red
		else
			bar.red += (bar.health - bar.red) * (1 - math.exp(-SOFT * dt))
			bar.wait -= dt
			if bar.wait <= 0 then
				bar.bright = math.max(bar.red, bar.bright - LOST_SPEED * dt)
			end
		end
		draw(bar)
		if bar.dead then
			bar.dead += dt
			if bar.dead >= DEAD_STAYS then
				remove(bar)
			end
		end
	end
	if #bars == 0 and running then
		running:Disconnect()
		running = nil
	end
end

local function add(entry: Instance)
	local id = tonumber(entry.Name)
	if not id or (entry:GetAttribute("Health") :: number? or 0) <= 0 then
		return
	end
	local frame = Piksele.kostka(gui, BACK, UDim2.new(), UDim2.new(), 1) :: Frame
	frame.Name = "Bar"
	Piksele.obrys(frame, Piksele.CIEMNY, 4)
	Piksele.obrys(frame, BONE, 2)
	local lost = Piksele.kostka(frame, LOST, UDim2.new(), UDim2.new(), 2) :: Frame
	local fill = Piksele.kostka(frame, RED, UDim2.new(), UDim2.new(), 3) :: Frame
	Piksele.kostka(fill, LIGHT, UDim2.new(), UDim2.new(1, 0, 0, 2), 3)
	Piksele.kostka(fill, SHADE, UDim2.fromScale(0, 0.7), UDim2.fromScale(1, 0.3), 3)
	local notches = Piksele.kostka(frame, BACK, UDim2.new(), UDim2.fromScale(1, 1), 4) :: Frame
	notches.BackgroundTransparency = 1
	for i = 1, 9 do
		Piksele.kostka(notches, BACK, UDim2.new(i / 10, -1, 0, 0), UDim2.new(0, 2, 1, 0), 4)
	end
	local bar: Bar = {
		id = id, entry = entry, frame = frame, fill = fill, lost = lost, notches = notches,
		health = 1, red = 0, bright = 0, wait = 0, age = 0, dead = nil,
	}
	local function read()
		local now = math.clamp((entry:GetAttribute("Health") :: number) / math.max(entry:GetAttribute("MaxHealth") :: number, 1), 0, 1)
		if now < bar.health then
			bar.wait = LOST_WAIT
		end
		bar.health = now
		if now <= 0 and not bar.dead then
			bar.dead = 0
			layout() -- one less to count
		end
	end
	read()
	entry:GetAttributeChangedSignal("Health"):Connect(read)
	entry:GetAttributeChangedSignal("MaxHealth"):Connect(read)
	table.insert(bars, bar)
	table.sort(bars, function(a, b)
		return a.id < b.id
	end)
	draw(bar)
	layout()
	if not running then
		running = RunService.RenderStepped:Connect(step)
	end
end

folder.ChildAdded:Connect(add)
folder.ChildRemoved:Connect(function(entry)
	for _, bar in bars do
		if bar.entry == entry then
			remove(bar)
			break
		end
	end
end)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(layout)
for _, entry in folder:GetChildren() do
	add(entry)
end
