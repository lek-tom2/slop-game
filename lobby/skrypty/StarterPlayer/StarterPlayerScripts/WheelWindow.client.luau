--!strict
-- StarterPlayerScripts.WheelWindow (place "Lobby"): the window of the wheel of fortune, the turning of the wheel and the counter of silver.
-- SSS.Wheel draws the prize; here it is only shown. Every player sees only their own spin.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Piksele = require(RS:WaitForChild("Piksele")) :: any
local Ui = require(RS:WaitForChild("LobbyUi")) :: any
local Config = require(RS:WaitForChild("WheelConfig")) :: any
local WheelMotion = require(RS:WaitForChild("WheelMotion")) :: any
local SilverIcon = require(RS:WaitForChild("SilverIcon")) :: any
local remote = RS:WaitForChild("Wheel") :: RemoteEvent
local player = Players.LocalPlayer
local wheel = workspace:WaitForChild("Wheel")
local rotor = wheel:WaitForChild("Rotor") :: Model
local hub = rotor:WaitForChild("Hub") :: BasePart
local sign = ((wheel:WaitForChild("Sign") :: any):WaitForChild("Screen") :: any):WaitForChild("Status") :: TextLabel

local WOOD, DARK = Color3.fromRGB(78, 48, 30), Color3.fromRGB(44, 26, 16)
local ROW, WON = Color3.fromRGB(216, 194, 144), Color3.fromRGB(240, 186, 74)
local WIDTH, HEIGHT = 440, 404
local COUNT = #Config.PRIZES
local ANSWER_SECONDS = 40 -- then the button works again also without an answer

---------------------------------------------------------------- the counter, always on the screen
local counterGui = Ui.screen("Silver", 10)
local counter = Instance.new("Frame") -- a dark wooden plate, like the one on the windows of the shop
counter.Name = "Counter"
counter.BackgroundTransparency = 1
counter.Size = UDim2.fromOffset(190, 54) -- the top bar leaves so much for it
counter.Parent = counterGui
Piksele.kostka(counter, DARK, UDim2.fromOffset(6, 0), UDim2.new(1, -12, 1, 0))
Piksele.kostka(counter, DARK, UDim2.fromOffset(0, 6), UDim2.new(1, 0, 1, -12))
Piksele.kostka(counter, WOOD, UDim2.fromOffset(6, 6), UDim2.new(1, -12, 1, -12))
local counterScale = Instance.new("UIScale")
counterScale.Parent = counter
SilverIcon.draw(counter, 16, 9, 3, 3)
local counterText = Ui.label(counter, "Amount", "...", 44, Ui.CREAM, UDim2.fromOffset(62, 0), UDim2.new(1, -78, 1, 0))
counterText.TextXAlignment = Enum.TextXAlignment.Right

---------------------------------------------------------------- the window
local gui = Ui.screen("WheelWindow", 10)
gui.Enabled = false
local panel, scale = Ui.panel(gui, "Panel", WIDTH, HEIGHT)
Ui.label(panel, "Title", "LUCKY WHEEL", 56, Ui.INK, UDim2.fromOffset(0, 26), UDim2.new(1, 0, 0, 32))
Ui.label(panel, "Hint", "CHANCES OF ONE SPIN", 28, Ui.SOFT, UDim2.fromOffset(0, 72), UDim2.new(1, 0, 0, 16))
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
		f.BackgroundColor3 = ROW
		f.Position = UDim2.fromOffset(28 + column * 196, 104 + row * 42)
		f.Size = UDim2.fromOffset(188, 36)
		f.Parent = panel
		SilverIcon.draw(f, 8, 6, 2, 3)
		Ui.label(f, "Silver", tostring(Config.PRIZES[i].gems), 40, Ui.INK, UDim2.fromOffset(44, 0), UDim2.new(0, 72, 1, 0)).TextXAlignment = Enum.TextXAlignment.Left
		Ui.label(f, "Chance", Config.PRIZES[i].chance .. "%", 36, Color3.fromRGB(40, 104, 54), UDim2.fromOffset(112, 0), UDim2.new(1, -118, 1, 0)).TextXAlignment = Enum.TextXAlignment.Right
		rows[i] = f
	end
end
local status = Ui.label(panel, "Status", "", 36, Ui.INK, UDim2.fromOffset(0, HEIGHT - 122), UDim2.new(1, 0, 0, 20))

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

local spinButton
local function show()
	local left = canSpinIn()
	local moving = spin ~= nil or askedAt ~= nil
	local ready = left == 0 and not moving
	spinButton.set(if ready then "main" else "off")
	spinButton.text.TextColor3 = if ready then Ui.CREAM else Ui.SOFT -- the time has to be easy to read
	spinButton.text.Text = if moving then "..." elseif left and left > 0 then clock(left) else "SPIN"
	status.Text = if moving then "GOOD LUCK!"
		elseif note then note
		elseif won then `YOU WON {Config.PRIZES[won].gems} SILVER!`
		elseif not left then "LOADING..."
		elseif left > 0 then "NEXT FREE SPIN"
		else "FREE EVERY 3 HOURS"
	for i, row in rows do
		row.BackgroundColor3 = if i == won and not moving then WON else ROW
	end
	sign.Text = if left == 0 then "FREE SPIN READY!" elseif left then "NEXT SPIN " .. clock(left) else "FREE SPIN EVERY 3 HOURS"
	if not moving then -- or the counter would tell the prize before the wheel stops
		local gems = player:GetAttribute("Gems")
		counterText.Text = if type(gems) == "number" then tostring(gems) else "..."
	end
end

---------------------------------------------------------------- the camera in front of the wheel, the window beside it
local before: CFrame? = nil -- the camera before the window was opened
local seat = CFrame.new() -- where the window has put it
local function look()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local size = camera.ViewportSize
	local upright = size.X < size.Y
	panel.AnchorPoint = if upright then Vector2.new(0.5, 1) else Vector2.new(1, 0.5)
	panel.Position = if upright then UDim2.new(0.5, 0, 1, -20) else UDim2.new(1, -28, 0.5, 0)
	scale.Scale = math.min(1.25, if upright then math.min((size.X - 48) / WIDTH, size.Y * 0.5 / HEIGHT) else math.min(size.X * 0.42 / WIDTH, (size.Y - 52) / HEIGHT))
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
		seat = rest * CFrame.new(aside + Vector3.new(0, 0, -far)) * CFrame.Angles(0, math.pi, 0)
		camera.CFrame = seat
	end
end
-- One window at a time: the attribute Window of the player (only on this client) is the name of the open one. All windows of the lobby
-- and its top bar use it.
local function close()
	if gui.Enabled then
		gui.Enabled = false
		local camera = workspace.CurrentCamera
		if camera and (camera.CFrame.Position - seat.Position).Magnitude < 0.1 then -- or another window has already taken the camera
			if before then
				camera.CFrame = before -- the camera of the player starts in the direction of this one
			end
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
	before = if workspace.CurrentCamera then workspace.CurrentCamera.CFrame else nil
	gui.Enabled = true
	player:SetAttribute("Window", "Wheel")
	GuiService.TouchControlsEnabled = false -- on a phone the jump button lies over CLOSE
	note, won = nil, nil
	look()
	show()
end

spinButton = Ui.button(panel, "Spin", "SPIN", 46, UDim2.fromOffset(60, HEIGHT - 88), UDim2.fromOffset(WIDTH - 120, 60), function()
	if canSpinIn() == 0 and not spin and not askedAt then
		askedAt = os.clock()
		note, won = nil, nil
		remote:FireServer("spin")
		show()
	end
end)
Ui.button(panel, "Close", "X", 34, UDim2.new(1, -36, 0, -16), UDim2.fromOffset(52, 52), close).set("danger");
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
