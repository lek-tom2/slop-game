--!strict
-- StarterPlayerScripts.WheelWindow (place "Lobby"): the window of the wheel of fortune, the turning of the wheel and the counter of silver.
-- SSS.Wheel draws the prize; here it is only shown. Every player sees only their own spin.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Piksele = require(RS:WaitForChild("Piksele")) :: any
local Config = require(RS:WaitForChild("WheelConfig")) :: any
local WheelMotion = require(RS:WaitForChild("WheelMotion")) :: any
local SilverIcon = require(RS:WaitForChild("SilverIcon")) :: any
local remote = RS:WaitForChild("Wheel") :: RemoteEvent
local player = Players.LocalPlayer
local wheel = workspace:WaitForChild("Wheel")
local rotor = wheel:WaitForChild("Rotor") :: Model
local hub = rotor:WaitForChild("Hub") :: BasePart
local sign = ((wheel:WaitForChild("Sign") :: any):WaitForChild("Screen") :: any):WaitForChild("Status") :: TextLabel

local GOLD, GREEN, RED = Color3.fromRGB(255, 205, 50), Color3.fromRGB(72, 168, 74), Color3.fromRGB(190, 54, 50)
local GREY, WHITE = Color3.fromRGB(58, 60, 78), Color3.new(1, 1, 1)
local WIDTH, HEIGHT = 420, 400
local COUNT = #Config.PRIZES
local LETTER = 0.55 -- a letter of this font takes so much of its TextSize; sizes below are the real width of a letter in pixels
local ANSWER_SECONDS = 40 -- then the button works again also without an answer

local function screen(name: string): (ScreenGui, UIScale)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui, Instance.new("UIScale")
end
local function frame(parent: Instance, name: string, position: UDim2, size: UDim2, color: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Position = position
	f.Size = size
	f.Parent = parent
	Piksele.obrys(f, Piksele.CIEMNY, 4)
	Piksele.wypuklosc(f, 4)
	return f
end
local function label(parent: Instance, name: string, text: string, size: number, color: Color3, position: UDim2, box: UDim2): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.FontFace = Piksele.CZCIONKA
	t.Text = text
	t.TextSize = math.round(size / LETTER)
	t.TextColor3 = color
	t.Position = position
	t.Size = box
	t.ZIndex = 3
	t.Parent = parent
	return t
end

---------------------------------------------------------------- the counter, always on the screen
local counterGui, counterScale = screen("Silver")
local counter = frame(counterGui, "Counter", UDim2.new(1, -20, 0, 20), UDim2.fromOffset(190, 54), Piksele.PANEL)
counter.AnchorPoint = Vector2.new(1, 0)
counterScale.Parent = counter
SilverIcon.draw(counter, 14, 9, 3)
local counterText = label(counter, "Amount", "...", 24, WHITE, UDim2.fromOffset(66, 0), UDim2.new(1, -78, 1, 0))
counterText.TextXAlignment = Enum.TextXAlignment.Right

---------------------------------------------------------------- the window
local gui, scale = screen("WheelWindow")
gui.Enabled = false
local panel = frame(gui, "Panel", UDim2.new(), UDim2.fromOffset(WIDTH, HEIGHT), Piksele.PANEL)
scale.Parent = panel
label(panel, "Title", "LUCKY WHEEL", 32, GOLD, UDim2.fromOffset(0, 20), UDim2.new(1, 0, 0, 32))
label(panel, "Hint", "CHANCES OF ONE SPIN", 16, WHITE, UDim2.fromOffset(0, 66), UDim2.new(1, 0, 0, 16))
local rows: { [number]: Frame } = {}
do
	local order = {}
	for i in Config.PRIZES do
		order[i] = i
	end
	table.sort(order, function(a, b)
		return Config.PRIZES[a].gems < Config.PRIZES[b].gems
	end)
	local perColumn = math.ceil(COUNT / 2)
	for place, i in order do
		local column, row = (place - 1) // perColumn, (place - 1) % perColumn
		local f = Instance.new("Frame")
		f.Name = "Prize" .. i
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Piksele.CIEMNY
		f.Position = UDim2.fromOffset(20 + column * 194, 98 + row * 40)
		f.Size = UDim2.fromOffset(186, 34)
		f.Parent = panel
		SilverIcon.draw(f, 10, 5, 2)
		label(f, "Silver", tostring(Config.PRIZES[i].gems), 24, WHITE, UDim2.fromOffset(44, 0), UDim2.new(0, 72, 1, 0)).TextXAlignment = Enum.TextXAlignment.Left
		label(f, "Chance", Config.PRIZES[i].chance .. "%", 20, Color3.fromRGB(150, 235, 160), UDim2.fromOffset(112, 0), UDim2.new(1, -118, 1, 0)).TextXAlignment = Enum.TextXAlignment.Right
		rows[i] = f
	end
end
local status = label(panel, "Status", "", 20, GOLD, UDim2.fromOffset(0, HEIGHT - 124), UDim2.new(1, 0, 0, 20))
local function button(name: string, text: string, x: number, wide: number, color: Color3, click: () -> ()): (TextButton, TextLabel)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.BorderSizePixel = 0
	b.BackgroundColor3 = color
	b.Position = UDim2.fromOffset(x, HEIGHT - 84)
	b.Size = UDim2.fromOffset(wide, 60)
	b.ZIndex = 2
	b.Parent = panel
	Piksele.obrys(b, Piksele.CIEMNY, 4)
	Piksele.wypuklosc(b, 4)
	b.Activated:Connect(click)
	return b, label(b, "Label", text, 22, WHITE, UDim2.new(), UDim2.fromScale(1, 1))
end

---------------------------------------------------------------- state
local angle = 0
local rest = hub.CFrame
local spin: { from: number, to: number, at: number, prize: number }? = nil
local askedAt: number? = nil -- waiting for the server
local note: string? = nil
local won: number? = nil

local function canSpinIn(): number? -- seconds, nil = the profile is not loaded
	local at = player:GetAttribute("NextSpin")
	return if type(at) == "number" then math.max(math.ceil(at - workspace:GetServerTimeNow()), 0) else nil
end
local function clock(s: number): string
	return string.format("%d:%02d:%02d", s // 3600, s // 60 % 60, s % 60)
end

local spinButton, spinText
local function show()
	local left = canSpinIn()
	local moving = spin ~= nil or askedAt ~= nil
	local ready = left == 0 and not moving
	spinButton.Active, spinButton.Interactable = ready, ready
	spinButton.BackgroundColor3 = if ready then GREEN else GREY
	spinText.Text = if moving then "..." elseif left and left > 0 then clock(left) else "SPIN"
	spinText.TextColor3 = if ready then WHITE else Color3.fromRGB(170, 172, 190)
	status.Text = if moving then "GOOD LUCK!"
		elseif note then note
		elseif won then `YOU WON {Config.PRIZES[won].gems} SILVER!`
		elseif not left then "LOADING..."
		elseif left > 0 then "NEXT FREE SPIN"
		else "FREE EVERY 3 HOURS"
	for i, row in rows do
		row.BackgroundColor3 = if i == won and not moving then Color3.fromRGB(110, 84, 20) else Piksele.CIEMNY
	end
	sign.Text = if left == 0 then "FREE SPIN READY!" elseif left then "NEXT SPIN " .. clock(left) else "FREE SPIN EVERY 3 HOURS"
	if not moving then -- or the counter would tell the prize before the wheel stops
		local gems = player:GetAttribute("Gems")
		counterText.Text = if type(gems) == "number" then tostring(gems) else "..."
	end
end

---------------------------------------------------------------- the camera in front of the wheel, the window beside it
local function look()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local size = camera.ViewportSize
	local upright = size.X < size.Y
	panel.AnchorPoint = if upright then Vector2.new(0.5, 1) else Vector2.new(1, 0.5)
	panel.Position = if upright then UDim2.new(0.5, 0, 1, -20) else UDim2.new(1, -20, 0.5, 0)
	scale.Scale = math.min(1.25, if upright then math.min((size.X - 24) / WIDTH, size.Y * 0.5 / HEIGHT) else math.min(size.X * 0.42 / WIDTH, (size.Y - 24) / HEIGHT))
	-- beside the window, never under it
	local below = gui.Enabled and not upright
	counter.AnchorPoint = Vector2.new(if below then 0 else 1, 0)
	counter.Position = if below then UDim2.fromOffset(20, 20) else UDim2.new(1, -20, 0, 20)
	counterScale.Scale = math.clamp(math.min(size.X, size.Y) / 720, 0.6, 1)
	if gui.Enabled then
		-- the wheel has 19 studs with its frame and 22 with the coin and the sign; it fills the part of the screen that the window leaves
		local tall, wide = 2 * math.tan(math.rad(camera.FieldOfView) / 2), 0
		wide = tall * size.X / size.Y
		local far = if upright then math.max(19 / wide, 19 / (tall * 0.46)) else math.max(22 / tall, 19 / (wide * 0.52))
		-- the hub is 9.4 studs over the floor, and the camera has to stay over it too
		local aside = if upright then Vector3.new(0, math.max(-tall * far * 0.24, -8), 0) else Vector3.new(-wide * far * 0.22, 0, 0)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = rest * CFrame.new(aside + Vector3.new(0, 0, -far)) * CFrame.Angles(0, math.pi, 0)
	end
end
-- One window at a time: the attribute Window of the player (only on this client) is the name of the open one. All windows of the lobby
-- and its top bar use it.
local function close()
	if gui.Enabled then
		gui.Enabled = false
		local camera = workspace.CurrentCamera
		if camera then
			camera.CameraType = Enum.CameraType.Custom
		end
		if player:GetAttribute("Window") == "Wheel" then
			player:SetAttribute("Window", nil)
			GuiService.TouchControlsEnabled = true
		end
		look()
	end
end
local atWheel = false -- opened at the wheel, not from the top bar
local function open(here: boolean)
	if gui.Enabled then
		return
	end
	atWheel = here
	gui.Enabled = true
	player:SetAttribute("Window", "Wheel")
	GuiService.TouchControlsEnabled = false -- on a phone the jump button lies over CLOSE
	note, won = nil, nil
	look()
	show()
end

spinButton, spinText = button("Spin", "SPIN", 20, 230, GREEN, function()
	if canSpinIn() == 0 and not spin and not askedAt then
		askedAt = os.clock()
		note, won = nil, nil
		remote:FireServer("spin")
		show()
	end
end)
button("Close", "CLOSE", 266, 134, RED, close);
(hub:WaitForChild("Prompt") :: ProximityPrompt).Triggered:Connect(function()
	open(true)
end)

remote.OnClientEvent:Connect(function(prize: number?, text: string?)
	askedAt = nil
	if prize then
		local to = WheelMotion.target(angle, prize, COUNT, Config.TURNS, math.random() * 2 - 1)
		spin = { from = angle, to = to, at = os.clock(), prize = prize }
	elseif not spin then
		note = text
	end
	show()
end)
local function windowChanged()
	local window = player:GetAttribute("Window")
	if window == nil then
		GuiService.TouchControlsEnabled = not gui.Enabled
	elseif window ~= "Wheel" then
		close() -- the other window may have hidden the touch controls for itself, so they come back when it closes
	else
		open(false) -- the button of the top bar
	end
end
player:GetAttributeChangedSignal("Window"):Connect(windowChanged)
player:GetAttributeChangedSignal("Gems"):Connect(show)
player:GetAttributeChangedSignal("NextSpin"):Connect(show)

local function watch()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(look)
	end
	look()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
watch()
show()
windowChanged() -- the button could be clicked before this script was ready

local waited = 0
RunService.Heartbeat:Connect(function(dt: number)
	local s = spin
	if s then
		local t = (os.clock() - s.at) / Config.SPIN_SECONDS
		angle = WheelMotion.angle(s.from, s.to, t)
		rotor:PivotTo(rest * CFrame.Angles(0, 0, -angle))
		if t >= 1 then
			angle %= 2 * math.pi
			spin, won = nil, s.prize
			show()
		end
	end
	waited += dt
	if waited < 0.25 then
		return
	end
	waited = 0
	if askedAt and os.clock() - askedAt > ANSWER_SECONDS then
		askedAt = nil
	end
	if gui.Enabled and atWheel then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or (root.Position - rest.Position).Magnitude > Config.REACH then
			close() -- walked away or fell
		end
	end
	show()
end)
