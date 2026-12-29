--!strict
-- StarterPlayerScripts.ChamberWindow (place "Lobby"): the window of a chamber: how many players go, who is here, START NOW and LEAVE.
-- It only shows what SSS.Lobby sends through RS.Chamber and sends clicks back.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Piksele = require(RS:WaitForChild("Piksele")) :: any
local remote = RS:WaitForChild("Chamber") :: RemoteEvent

type State = { chamber: number, names: { string }, host: boolean, size: number?, max: number, deadline: number?, leaving: boolean }

local GOLD, GREEN, RED = Color3.fromRGB(255, 205, 50), Color3.fromRGB(72, 168, 74), Color3.fromRGB(190, 54, 50)
local BLUE, GREY, WHITE = Color3.fromRGB(62, 74, 140), Color3.fromRGB(58, 60, 78), Color3.new(1, 1, 1)
local WIDTH, HEIGHT = 520, 316

local gui = Instance.new("ScreenGui")
gui.Name = "ChamberWindow"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Enabled = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.fromOffset(WIDTH, HEIGHT)
panel.BorderSizePixel = 0
panel.BackgroundColor3 = Piksele.PANEL
panel.Parent = gui
Piksele.obrys(panel, Piksele.CIEMNY, 4)
Piksele.wypuklosc(panel, 4)
local scale = Instance.new("UIScale")
scale.Parent = panel

local function label(parent: Instance, name: string, size: number, color: Color3, position: UDim2, box: UDim2): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.FontFace = Piksele.CZCIONKA
	t.Text = ""
	t.TextSize = size
	t.TextColor3 = color
	t.Position = position
	t.Size = box
	t.ZIndex = 3
	t.Parent = parent
	return t
end
local function button(name: string, position: UDim2, size: UDim2, letters: number, click: () -> ()): (TextButton, TextLabel)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = true
	b.BorderSizePixel = 0
	b.Position = position
	b.Size = size
	b.ZIndex = 2
	b.Parent = panel
	Piksele.obrys(b, Piksele.CIEMNY, 4)
	Piksele.wypuklosc(b, 4)
	b.Activated:Connect(click)
	return b, label(b, "Label", letters, WHITE, UDim2.new(), UDim2.fromScale(1, 1))
end

local title = label(panel, "Title", 32, GOLD, UDim2.fromOffset(0, 14), UDim2.new(1, 0, 0, 32))
local question = label(panel, "Question", 24, WHITE, UDim2.fromOffset(0, 52), UDim2.new(1, 0, 0, 24))

local sizes: { TextButton } = {}
local GAP, SIDE = 16, 72
local function makeSizes(max: number)
	local from = (WIDTH - max * SIDE - (max - 1) * GAP) / 2
	for n = #sizes + 1, max do
		local b, text = button("Size" .. n, UDim2.fromOffset(from + (n - 1) * (SIDE + GAP), 86), UDim2.fromOffset(SIDE, SIDE), 40, function()
			remote:FireServer("size", n)
		end)
		text.Text = tostring(n)
		sizes[n] = b
	end
end
local names = label(panel, "Names", 20, WHITE, UDim2.fromOffset(10, 168), UDim2.new(1, -20, 0, 44))
local status = label(panel, "Status", 24, GOLD, UDim2.fromOffset(0, 216), UDim2.new(1, 0, 0, 24))
local leave, leaveText = button("Leave", UDim2.fromOffset(20, 248), UDim2.fromOffset(230, 52), 24, function()
	remote:FireServer("leave")
end)
local start, startText = button("Start", UDim2.fromOffset(270, 248), UDim2.fromOffset(230, 52), 24, function()
	remote:FireServer("start")
end)
leave.BackgroundColor3, start.BackgroundColor3 = RED, GREEN
leaveText.Text, startText.Text = "LEAVE", "START NOW"

-- a short text in the middle, also when the window is closed ("TIME IS UP")
local noteGui = Instance.new("ScreenGui")
noteGui.Name = "ChamberNote"
noteGui.ResetOnSpawn = false
noteGui.Parent = gui.Parent
local note = label(noteGui, "Note", 24, GOLD, UDim2.fromScale(0, 0.25), UDim2.new(1, 0, 0, 24))
note.Visible = false
local edge = Instance.new("UIStroke")
edge.Thickness = 3
edge.Color = Piksele.CIEMNY
edge.Parent = note
local notes = 0
local function say(text: string)
	notes += 1
	local mine = notes
	note.Text = text
	note.Visible = true
	task.delay(4, function()
		if notes == mine then
			note.Visible = false
		end
	end)
end

-- While somebody is in a chamber the camera stands in front of it and looks in through the door: inside, the walls would
-- push it into the player. The window covers one side of the screen, so the players are shown in the middle of the rest.
local FIELD, AWAY = 45, 18
local watched: BasePart? = nil
local function aim()
	local camera, door = workspace.CurrentCamera, watched
	if not camera or not door then
		return
	end
	local screen = camera.ViewportSize
	local across = math.tan(math.rad(FIELD / 2)) * 0.45
	local turn = if screen.X < screen.Y then CFrame.Angles(-math.atan(across), 0, 0) else CFrame.Angles(0, -math.atan(across * screen.X / screen.Y), 0)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FIELD
	camera.CFrame = CFrame.lookAt((door.CFrame * CFrame.new(0, 2.5, AWAY)).Position, (door.CFrame * CFrame.new(0, -2, -7)).Position) * turn
end
local function veil(door: BasePart, hidden: number) -- the light in the doorway; the others still see it
	for _, part in (door.Parent :: Instance):GetChildren() do
		if part == door or part.Name == "Swirl" then
			(part :: BasePart).LocalTransparencyModifier = hidden
		end
	end
end
local function look(chamber: number?)
	local lobby = workspace:FindFirstChild("Lobby")
	local model = lobby and chamber and (lobby :: any).Chambers:FindFirstChild("Chamber" .. chamber)
	local door = model and model:FindFirstChild("Door") :: BasePart?
	if door == watched then
		return
	end
	if watched then
		veil(watched, 0)
	end
	watched = door
	local camera = workspace.CurrentCamera
	if door then
		veil(door, 1)
		aim()
	elseif camera then
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = 70
	end
end

local state: State? = nil
local function seconds()
	local s = state
	if not s then
		return
	end
	local left = if s.deadline then math.max(math.ceil(s.deadline - workspace:GetServerTimeNow()), 0) else 0
	status.Text = if s.leaving then "ENTERING THE GAME..."
		elseif not s.size then (if s.host then `CHOOSE IN {left}` else "THE HOST IS CHOOSING...")
		elseif #s.names >= s.size then `STARTS IN {left}`
		else `{#s.names}/{s.size} PLAYERS, WAITING {left}`
end
local function show()
	local s = state
	if gui.Enabled ~= (s ~= nil) then
		gui.Enabled = s ~= nil
		GuiService.TouchControlsEnabled = s == nil -- on a phone the jump button lies over START NOW, and nobody walks in a chamber
	end
	look(if s then s.chamber else nil)
	if not s then
		return
	end
	makeSizes(s.max)
	title.Text = "TELEPORT " .. s.chamber
	question.Text = if s.host then "HOW MANY PLAYERS?" else `{s.names[1]} IS THE HOST`
	for n, b in sizes do
		local can = s.host and not s.leaving and n >= #s.names
		b.Active, b.Interactable = can, can
		b.BackgroundColor3 = if n == s.size then GOLD elseif can then BLUE else GREY;
		(b :: any).Label.TextColor3 = if n == s.size then Piksele.CIEMNY elseif can then WHITE else Color3.fromRGB(130, 132, 150)
	end
	names.Text = table.concat(s.names, ", ", 1, math.min(2, #s.names)) .. (if #s.names > 2 then ",\n" .. table.concat(s.names, ", ", 3) else "")
	start.Visible = s.host and s.size ~= nil and #s.names < s.size and not s.leaving
	leave.Visible = not s.leaving
	leave.Position = UDim2.fromOffset(if start.Visible then 20 else (WIDTH - 230) / 2, 248)
	seconds()
end
remote.OnClientEvent:Connect(function(new: State?, text: string?)
	state = new
	show()
	if text then
		say(text)
	end
end)

-- never bigger than the screen; on a phone it takes at most 72% of the height, so the chamber can be seen
local function fit()
	local camera = workspace.CurrentCamera
	if camera then
		local screen = camera.ViewportSize
		-- at the right side, so that the player in the middle can be seen; on an upright phone at the bottom
		local upright = screen.X < screen.Y
		panel.AnchorPoint = if upright then Vector2.new(0.5, 1) else Vector2.new(1, 0.5)
		panel.Position = if upright then UDim2.new(0.5, 0, 1, -20) else UDim2.new(1, -20, 0.5, 0)
		scale.Scale = math.min(1, screen.Y * 0.72 / HEIGHT, (if upright then screen.X - 24 else screen.X * 0.5) / WIDTH)
		aim()
	end
end
local function watch()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	fit()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
watch()

local waited = 0
RunService.Heartbeat:Connect(function(dt)
	waited += dt
	if waited > 0.2 then
		waited = 0
		seconds()
	end
end)
