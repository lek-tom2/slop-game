-- BETA: StarterPlayerScripts.AdminHitboxes: HITBOXES in the admin panel: where enemies can be hit and where they hurt.
-- It is a test tool. When the beta is removed, delete this script together with AdminPanel, the admin block at the end of
-- SSS.Ataki, Moby.HITBOX and Brain.onStrike in SSS.GolemBrain.
-- The shapes are the numbers the server counts with, not the look of the models. SSS.Ataki sends them when the button is
-- pressed, and the circle of a golem's slam at the moment the server checks who is inside:
--   green   a weapon hits the enemy when it reaches this ball (Moby.wPromieniu)
--   yellow  the body of the enemy: its touch hurts when yellow meets white
--   red     an attack: the circle of a golem's slam or a flying rib of a skeleton, hurts when red meets white
--   white   the player
--   blue    what the player cannot walk through: he stops where his blue rings meet the ones of an enemy (RS.MobCollision)
-- An enemy that is still coming out of the ground can already be hit where it will stand, but it does not hurt anyone,
-- so it has only the green ball there.
-- The shapes sit on the copies in workspace.Moby, so they are where the player sees the enemies, 0.1 s behind the server.
-- When it is off, nothing runs and nothing exists. When it is on, only the closest enemies are drawn.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local RANGE = 60 -- studs around the player
local MOST = 80 -- enemies at once, the closest ones
local LOOK_EVERY = 0.1 -- seconds between looking for the closest enemies
local SLAM_TIME = 0.6 -- seconds in which the circle of a slam fades away (it hurts only in the first moment)
local RING = 0.15 -- how thick the blue rings are

local GREEN = Color3.fromRGB(70, 255, 120)
local YELLOW = Color3.fromRGB(255, 190, 40)
local RED = Color3.fromRGB(255, 45, 45)
local WHITE = Color3.fromRGB(255, 255, 255)
local BLUE = Color3.fromRGB(60, 150, 255)

local player = Players.LocalPlayer
local admin = RS:WaitForChild("Admin")

local shapes = nil -- the numbers from the server (hitboxShapes in SSS.Ataki), nil = off
local folder, me, legend = nil, nil, nil
local connections = {}
local sets = {} -- [copy of an enemy] = { ball, body, low, high, rising }
local places = {} -- [enemy id] = where an enemy that is coming out of the ground will stand

local function draw(class, color, transparency, parent)
	local shape = Instance.new(class)
	shape.Name = "AdminHitbox"
	shape.Color3 = color
	shape.Transparency = transparency
	shape.Shading = Enum.AdornShading.XRay -- can be seen through the enemy it belongs to
	shape.Parent = parent
	return shape
end

-- puts a cylinder upright on a part: `bottom` is the middle of its lower end, in the space of the part
local function stand(shape, part, bottom, radius, height)
	shape.CFrame = CFrame.new(bottom + Vector3.new(0, height / 2, 0)) * CFrame.Angles(math.pi / 2, 0, 0)
	shape.Radius = radius
	shape.Height = height
	shape.Adornee = part
end

local function ring(part, bottom, radius, parent)
	local shape = draw("CylinderHandleAdornment", BLUE, 0.1, parent)
	shape.InnerRadius = radius - RING
	stand(shape, part, bottom, radius, RING)
	return shape
end

---------------------------------------------------------------- the player
local below = 3.5 -- studs from the HumanoidRootPart down to the end of the white cylinder

local function showPlayer(root)
	local hum = root and root.Parent:FindFirstChildOfClass("Humanoid")
	local p = shapes.player
	if me and me.folder.Parent ~= root then
		me.folder:Destroy()
		me = nil
	end
	if not hum then
		return
	end
	if not me then
		local shapesOfPlayer = Instance.new("Folder") -- goes away together with the character
		shapesOfPlayer.Name = "AdminHitboxes"
		shapesOfPlayer.Parent = root
		me = {
			folder = shapesOfPlayer,
			legs = 0,
			body = draw("CylinderHandleAdornment", WHITE, 0.7, shapesOfPlayer),
			low = ring(root, Vector3.zero, p.solid, shapesOfPlayer),
			high = ring(root, Vector3.zero, p.solid, shapesOfPlayer),
		}
	end
	-- a slide makes the legs shorter only for this player, and the server still counts touches with the whole ones
	local legs = root.Size.Y / 2 + hum.HipHeight + (if hum.RigType == Enum.HumanoidRigType.R6 then 2 else 0)
	me.legs = math.max(me.legs, legs)
	below = me.legs + p.underFeet
	stand(me.body, root, Vector3.new(0, -below, 0), p.radius, below + p.above)
	stand(me.low, root, Vector3.new(0, -legs, 0), p.solid, RING)
	stand(me.high, root, Vector3.new(0, p.tall - legs, 0), p.solid, RING)
end

---------------------------------------------------------------- enemies
local function showEnemy(body)
	local kind = shapes.enemies[body.Name]
	local set = sets[body]
	if not set then
		set = {
			ball = draw("SphereHandleAdornment", GREEN, 0.55, body),
			body = draw("CylinderHandleAdornment", YELLOW, 0.7, body),
			rising = nil,
		}
		set.ball.Radius = kind.radius
		stand(set.body, body, kind.ground, kind.radius, kind.height)
		local solid, height = body:GetAttribute("Promien"), body:GetAttribute("WysokoscWidoku") or body.Size.Y -- like RS.MobCollision
		set.low = ring(body, kind.ground, solid, body)
		set.high = ring(body, kind.ground + Vector3.new(0, height, 0), solid, body)
		sets[body] = set
	end

	local rising = body:GetAttribute("Wychodzi") == true
	if rising then
		local place = places[body:GetAttribute("Id")]
		set.ball.Visible = place ~= nil
		if place then
			set.ball.Adornee = workspace.Terrain
			set.ball.CFrame = place * CFrame.new(-kind.ground)
		end
	elseif set.rising ~= false then
		set.ball.Visible = true
		set.ball.Adornee = body
		set.ball.CFrame = CFrame.identity
	end
	if rising ~= set.rising then
		set.rising = rising
		set.body.Visible, set.low.Visible, set.high.Visible = not rising, not rising, not rising
	end
end

local function hideEnemy(body)
	local set = sets[body]
	sets[body] = nil
	set.ball:Destroy()
	set.body:Destroy()
	set.low:Destroy()
	set.high:Destroy()
end

local function look()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	showPlayer(root)
	local middle = if root then root.Position else workspace.CurrentCamera.CFrame.Position
	local close = {}
	for _, body in workspace.Moby:GetChildren() do
		if shapes.enemies[body.Name] then
			local distance = (body.Position - middle).Magnitude
			if distance <= RANGE then
				table.insert(close, { body = body, distance = distance })
			end
		end
	end
	if #close > MOST then
		table.sort(close, function(a, b)
			return a.distance < b.distance
		end)
	end
	local seen = {}
	for i = 1, math.min(#close, MOST) do
		seen[close[i].body] = true
		showEnemy(close[i].body)
	end
	for body in sets do
		if not seen[body] then
			hideEnemy(body)
		end
	end
end

-- The copy of an enemy that is coming out of the ground is still on its way, so its place is read from the packets of SSS.Moby
-- (10 bytes per enemy, described in MobyWidok)
local function readPlaces(packet)
	for at = 8, buffer.len(packet) - 10, 10 do
		if buffer.readu8(packet, at + 2) % 128 >= 64 then
			local ground = Vector3.new(buffer.readi16(packet, at + 3), buffer.readi16(packet, at + 5), buffer.readi16(packet, at + 7)) / 32
			local yaw = buffer.readu8(packet, at + 9) / 256 * 2 * math.pi
			places[buffer.readu16(packet, at)] = CFrame.new(ground) * CFrame.Angles(0, yaw, 0)
		end
	end
end

---------------------------------------------------------------- attacks
local function showRib(rib)
	local shape = draw("SphereHandleAdornment", RED, 0.2, rib)
	shape.Radius = shapes.rib - shapes.player.radius
	shape.Adornee = rib
end

-- middle = on the ground, reach and height = how far from it and how high above it the HumanoidRootPart still gets hit
local function showSlam(middle, reach, height)
	local shape = draw("CylinderHandleAdornment", RED, 0.3, folder)
	stand(shape, workspace.Terrain, middle, reach - shapes.player.radius, height - below)
	local fade = TweenService:Create(shape, TweenInfo.new(SLAM_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 })
	fade.Completed:Once(function()
		shape:Destroy()
	end)
	fade:Play()
end

---------------------------------------------------------------- what the colors mean: over the ADMIN button, under the open panel
local function buildLegend()
	local Piksele = require(RS:WaitForChild("Piksele"))
	local lines = { { GREEN, "WEAPONS HIT HERE" }, { YELLOW, "TOUCH HURTS" }, { RED, "ATTACK HURTS" }, { WHITE, "YOU" }, { BLUE, "SOLID" } }
	local gui = Instance.new("ScreenGui")
	gui.Name = "AdminHitboxes"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4 -- AdminPanel has 5
	local frame = Piksele.kostka(gui, Piksele.PANEL, UDim2.new(0, 12, 1, -56), UDim2.fromOffset(300, 8 + #lines * 24), 1)
	frame.AnchorPoint = Vector2.new(0, 1)
	Piksele.obrys(frame, Piksele.CIEMNY, 2)
	for i, line in lines do
		local y = 8 + (i - 1) * 24
		Piksele.kostka(frame, line[1], UDim2.fromOffset(8, y), UDim2.fromOffset(16, 16))
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Position = UDim2.fromOffset(32, y)
		text.Size = UDim2.new(1, -40, 0, 16)
		text.FontFace = Piksele.CZCIONKA
		text.TextSize = 16
		text.TextColor3 = WHITE
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.Text = line[2]
		text.Parent = frame
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

---------------------------------------------------------------- on and off
local function start(fromServer)
	shapes = fromServer
	folder = Instance.new("Folder")
	folder.Name = "AdminHitboxes"
	folder.Parent = workspace
	legend = buildLegend()
	table.insert(connections, RS.MobyRuch.OnClientEvent:Connect(readPlaces))
	table.insert(connections, workspace.PociskiMobow.ChildAdded:Connect(showRib))
	for _, rib in workspace.PociskiMobow:GetChildren() do
		showRib(rib)
	end
	task.spawn(function()
		while shapes == fromServer do
			look()
			task.wait(LOOK_EVERY)
		end
	end)
end

local function stop()
	if not shapes then
		return
	end
	shapes = nil
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for body in sets do
		hideEnemy(body)
	end
	if me then
		me.folder:Destroy()
		me = nil
	end
	for _, rib in workspace.PociskiMobow:GetChildren() do
		local shape = rib:FindFirstChild("AdminHitbox")
		if shape then
			shape:Destroy()
		end
	end
	table.clear(places)
	folder:Destroy()
	legend:Destroy()
end

admin.OnClientEvent:Connect(function(what, ...)
	if what == "hitboxes" then
		stop()
		local fromServer = ...
		if fromServer then
			start(fromServer)
		end
	elseif what == "slam" and shapes then
		showSlam(...)
	end
end)
