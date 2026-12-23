-- StarterPlayerScripts.WeaponsView: draws the weapons from SSS.Weapons, the player's own and everybody else's.
-- The server only says when something appears, changes or disappears (ReplicatedStorage.WeaponEvents). The movement in
-- between is worked out here, so it is smooth and costs almost no network. Hits are counted only on the server.
-- The shapes are plain blocks for now: to give a weapon its real look, change its entry in LOOKS.
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local events = RS:WaitForChild("WeaponEvents")

-- both as in SSS.Weapons, so that weapons are seen where they hit
local HAND = 1.5
local MAX_CLIMB = 4

local folder = Instance.new("Folder")
folder.Name = "Weapons"
folder.Parent = workspace

local function block(view, size, color)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	p.Size = size
	p.Parent = folder
	table.insert(view.parts, p)
	return p
end

local function clearParts(view)
	for _, p in view.parts do
		p:Destroy()
	end
	table.clear(view.parts)
end

-- Height of the ground at p, or nil when p is inside a cliff or high above the ground. The parts of the ground lie
-- straight in workspace.Mapa; trees and ruins are in folders there, so they don't count.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
local function addGround(p)
	if p:IsA("BasePart") then
		groundParams:AddToFilter(p)
	end
end
local map = workspace:WaitForChild("Mapa")
map.ChildAdded:Connect(addGround)
for _, p in map:GetChildren() do
	addGround(p)
end
local function groundHeight(p)
	local hit = workspace:Raycast(p + Vector3.new(0, 5, 0), Vector3.new(0, -20, 0), groundParams)
	return hit and hit.Position.Y
end

-- where the owner's weapons fly from and to, and the height of the ground there
local function ownerHand(view)
	local character = view.look.owner and view.look.owner.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local p = root.Position
	local ground = groundHeight(p)
	local y = p.Y - HAND
	return Vector3.new(p.X, if ground then math.max(y, ground + HAND) else y, p.Z), ground
end

-- Every look is a function called each frame: it makes its parts the first time and puts them in place.
-- view = { look = what the server sent, parts, age = seconds since it appeared, position }
local LOOKS = {}

function LOOKS.Boomerang(view, dt)
	local look = view.look
	if #view.parts == 0 then
		block(view, Vector3.new(2, 0.4, 0.7), Color3.fromRGB(196, 132, 62))
		block(view, Vector3.new(2, 0.4, 0.7), Color3.fromRGB(196, 132, 62))
	end
	if not look.back then
		view.position += look.direction * look.speed * dt
	else
		local hand = ownerHand(view)
		local way = hand and hand - view.position
		if way and way.Magnitude > 0.01 then
			view.position += way.Unit * math.min(look.speed * dt, way.Magnitude)
		end
	end
	-- two arms of a "V" that spins flat
	local center = CFrame.new(view.position) * CFrame.Angles(0, view.age * 14, 0)
	view.parts[1].CFrame = center * CFrame.new(0.8, 0, 0)
	view.parts[2].CFrame = center * CFrame.Angles(0, math.rad(100), 0) * CFrame.new(0.8, 0.02, 0)
end

function LOOKS.Spear(view, dt)
	if #view.parts == 0 then
		block(view, Vector3.new(0.7, 0.7, 1), Color3.fromRGB(205, 210, 220)) -- tip
		block(view, Vector3.new(0.35, 0.35, 4), Color3.fromRGB(122, 84, 50)) -- shaft
	end
	view.position += view.look.direction * view.look.speed * dt
	local tip = CFrame.lookAlong(view.position, view.look.direction)
	view.parts[1].CFrame = tip
	view.parts[2].CFrame = tip * CFrame.new(0, 0, 2.5)
end

function LOOKS.OrbitStones(view, dt)
	local look = view.look
	while #view.parts < look.count do -- a higher level adds stones while they spin
		block(view, Vector3.new(1.6, 1.6, 1.6), Color3.fromRGB(126, 124, 120))
	end
	view.angle = (view.angle or 0) + look.spin * dt
	local hand, ground = ownerHand(view)
	if not hand then
		return
	end
	for i, stone in view.parts do
		local angle = view.angle + i / look.count * 2 * math.pi
		local position = hand + Vector3.new(math.cos(angle), 0, math.sin(angle)) * look.radius
		local under = ground and groundHeight(position)
		if under and math.abs(under - ground) <= MAX_CLIMB then
			position += Vector3.new(0, under - ground, 0) -- the ring lies along a ramp
		end
		stone.CFrame = CFrame.new(position) * CFrame.Angles(0, -angle, 0)
	end
end

function LOOKS.AcidFlask(view)
	local look = view.look
	if view.age < look.flightTime then
		if #view.parts == 0 then
			block(view, Vector3.new(0.9, 0.9, 0.9), Color3.fromRGB(120, 200, 70))
		end
		local u = view.age / look.flightTime
		local position = look.from:Lerp(look.position, u) + Vector3.new(0, 24 * u * (1 - u), 0) -- 6 studs up in the middle
		view.parts[1].CFrame = CFrame.new(position) * CFrame.Angles(view.age * 12, 0, 0)
	elseif not view.puddle then
		view.puddle = true
		clearParts(view)
		-- a round puddle with "pixel" steps: five strips lying flat on the ground
		local right = look.up:Cross(Vector3.zAxis).Unit
		local ground = CFrame.fromMatrix(look.position + look.up * 0.1, right, look.up)
		for i = -2, 2 do
			local width = 2 * look.radius * math.sqrt(1 - (i * 0.4) ^ 2)
			local strip = block(view, Vector3.new(width, 0.2, look.radius * 0.4), Color3.fromRGB(104, 178, 58))
			strip.Transparency = 0.25
			strip.CFrame = ground * CFrame.new(0, 0, i * 0.4 * look.radius)
		end
	end
end

---------------------------------------------------------------- what is on the map now
local views = {} -- [id] = view

events.OnClientEvent:Connect(function(id, look)
	local view = views[id]
	if not look then
		if view then
			views[id] = nil
			clearParts(view)
		end
	elseif view then
		view.look = look
	elseif LOOKS[look.weapon] then
		view = { look = look, parts = {}, age = 0, position = look.position }
		views[id] = view
		LOOKS[look.weapon](view, 0)
	end
end)

RunService.PreRender:Connect(function(dt)
	if workspace:GetAttribute("MobyPauza") == true then
		return -- somebody is picking a card or opening a chest, so the whole game stands still
	end
	for _, view in views do
		view.age += dt
		LOOKS[view.look.weapon](view, dt)
	end
end)
