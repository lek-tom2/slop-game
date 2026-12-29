--!strict
-- StarterPlayerScripts.ChamberWindow (place "Lobby"): the window of a chamber: how many players go, who may join, START, who is here and
-- X to leave it. It only shows what SSS.Lobby sends through RS.Chamber and sends clicks back.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Ui = require(RS:WaitForChild("LobbyUi")) :: any
local remote = RS:WaitForChild("Chamber") :: RemoteEvent
local player = Players.LocalPlayer

type State = {
	chamber: number, names: { string }, host: boolean, size: number?, max: number, access: string, deadline: number?, leaving: boolean,
}

local WIDTH, HEIGHT, ALONE = 590, 276, 236 -- ALONE = the height without the line of names
local gui = Ui.screen("ChamberWindow", 11) -- over the counter of silver
gui.Enabled = false
local panel, scale = Ui.panel(gui, "Panel", WIDTH, HEIGHT)

local question = Ui.label(panel, "Question", "", 30, Ui.INK, UDim2.fromOffset(0, 22), UDim2.new(1, 0, 0, 30))
local sizes: { any } = {}
local function makeSizes(max: number)
	local GAP, SIDE = 12, math.min(84, (WIDTH - 40) // max - 12)
	local from = (WIDTH - max * SIDE - (max - 1) * GAP) // 2
	for n = #sizes + 1, max do
		sizes[n] = Ui.button(panel, "Size" .. n, tostring(n), 40, UDim2.fromOffset(from + (n - 1) * (SIDE + GAP), 66), UDim2.fromOffset(SIDE, 52), function()
			remote:FireServer("size", n)
		end)
	end
end
local access: { [string]: any } = {}
for i, name in { "Public", "Friends", "Private" } do
	access[name] = Ui.button(panel, name, string.upper(name), 24, UDim2.fromOffset(22 + (i - 1) * 140, 132), UDim2.fromOffset(128, 52), function()
		remote:FireServer("access", name)
	end)
end
local start = Ui.button(panel, "Start", "START", 30, UDim2.fromOffset(442, 132), UDim2.fromOffset(126, 52), function()
	remote:FireServer("start")
end)
local names = Ui.label(panel, "Names", "", 20, Ui.SOFT, UDim2.fromOffset(10, 190), UDim2.new(1, -20, 0, 40))
local status = Ui.label(panel, "Status", "", 24, Ui.INK, UDim2.new(0, 0, 1, -40), UDim2.new(1, 0, 0, 24))
local leave = Ui.button(panel, "Leave", "X", 34, UDim2.new(1, -36, 0, -16), UDim2.fromOffset(52, 52), function()
	remote:FireServer("leave")
end)
leave.set("danger")

-- a short text in the middle, also when the window is closed ("TIME IS UP")
local note = Ui.label(Ui.screen("ChamberNote", 12), "Note", "", 24, Ui.CREAM, UDim2.fromScale(0.05, 0.25), UDim2.new(0.9, 0, 0, 80))
note.TextWrapped = true
note.TextYAlignment = Enum.TextYAlignment.Top
note.Visible = false
local edge = Instance.new("UIStroke")
edge.Thickness = 3
edge.Color = Color3.fromRGB(12, 12, 20)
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
		GuiService.TouchControlsEnabled = s == nil -- on a phone the jump button lies over START, and nobody walks in a chamber
		if s then
			player:SetAttribute("Window", "Play") -- closes the other windows and hides the top bar, see LobbyBar
		elseif player:GetAttribute("Window") == "Play" then
			player:SetAttribute("Window", nil)
		end
	end
	look(if s then s.chamber else nil)
	if not s then
		return
	end
	makeSizes(s.max)
<<<<<<< HEAD
	title.Text = "TELEPORT " .. s.chamber
=======
>>>>>>> d21e762
	question.Text = if s.host then "HOW MANY PLAYERS?" else `{s.names[1]} IS THE HOST`
	question.TextSize = if s.host then 30 else 24 -- a name can have 20 letters
	local mine = s.host and not s.leaving
	for n, b in sizes do
		b.set(if n == s.size then "chosen" elseif mine and n >= #s.names and s.access ~= "Private" then "choice" else "off")
	end
	for name, b in access do
		b.set(if name == s.access then "chosen" elseif mine then "choice" else "off")
	end
	start.set(if mine and s.access ~= "Private" and #s.names < (s.size or math.huge) then "main" else "off") -- a full chamber leaves alone
	local others = #s.names > 1
	names.Visible = others
	names.Text = table.concat(s.names, ", ", 1, math.min(2, #s.names)) .. (if #s.names > 2 then ",\n" .. table.concat(s.names, ", ", 3) else "")
	panel.Size = UDim2.fromOffset(WIDTH, if others then HEIGHT else ALONE)
	leave.gui.Visible = not s.leaving
	seconds()
end
remote.OnClientEvent:Connect(function(new: State?, text: string?)
	state = new
	show()
	if text then
		say(text)
	end
end)

-- never bigger than the screen, and the chamber can still be seen beside it
local function fit()
	local camera = workspace.CurrentCamera
	if camera then
		local screen = camera.ViewportSize
		-- at the right side, so that the player in the middle can be seen; on an upright phone at the bottom
		local upright = screen.X < screen.Y
		panel.AnchorPoint = if upright then Vector2.new(0.5, 1) else Vector2.new(1, 0.5)
		panel.Position = if upright then UDim2.new(0.5, 0, 1, -20) else UDim2.new(1, -20, 0.5, 0)
		local free = screen.Y - GuiService:GetGuiInset().Y -- under the bar of Roblox
		scale.Scale = math.min(1, (if upright then free * 0.6 else free - 40) / HEIGHT, (if upright then screen.X - 40 else screen.X * 0.53) / WIDTH)
		note.TextSize = if math.min(screen.X, screen.Y) < 600 then 16 else 24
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
