-- StarterPlayerScripts.WeaponsView: draws the weapons from SSS.Weapons, the player's own and everybody else's.
-- The server only says when something appears, changes or disappears (ReplicatedStorage.WeaponEvents). The movement in
-- between is worked out here, so it is smooth and costs almost no network. Hits are counted only on the server.
-- What the weapons are built of is in RS.WeaponModels, their trails and sparks are drawn by RS.WeaponPixels, and how they
-- move is in WEAPONS below. After the server has taken a weapon away it still breaks, gets caught or dries up here.
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local events = RS:WaitForChild("WeaponEvents")
local WeaponModels = require(RS:WaitForChild("WeaponModels"))
local WeaponPixels = require(RS:WaitForChild("WeaponPixels"))

-- both as in SSS.Weapons, so that weapons are seen where they hit
local HAND = 1.5
local MAX_CLIMB = 4

local folder = Instance.new("Folder")
folder.Name = "Weapons"
folder.Parent = workspace

local parts, frames = {}, {} -- what moves in this frame, for BulkMoveTo
local function move(part, frame)
	table.insert(parts, part)
	table.insert(frames, frame)
end

local function random(from, to)
	return from + (to - from) * math.random()
end

---------------------------------------------------------------- trails and sparks
local pixels = WeaponPixels.new(folder)
local rgb = Color3.fromRGB
-- All of them are darker than they look in the game: the sun there makes them lighter, and glow (= Neon) much brighter
local AIR = { shades = { rgb(142, 158, 174), rgb(116, 132, 150), rgb(92, 108, 126) }, sizes = { 3, 2, 1 }, life = 0.26 }
local GOLD = { shades = { rgb(216, 150, 52), rgb(178, 118, 36), rgb(128, 82, 24) }, sizes = { 3, 2, 1 }, life = 0.24 }
local SPARK = { shades = { rgb(220, 214, 180), rgb(200, 160, 90), rgb(140, 90, 40) }, sizes = { 2, 2, 1 }, life = 0.28, gravity = 30, glow = true }
local WOOD = { shades = { rgb(120, 80, 46), rgb(96, 62, 36), rgb(70, 44, 25) }, sizes = { 3, 2, 1 }, life = 0.45, gravity = 60 }
local DUST = { shades = { rgb(126, 110, 74), rgb(100, 86, 55), rgb(76, 64, 41) }, sizes = { 3, 2, 1 }, life = 0.4, gravity = 22 }
local GLASS = { shades = { rgb(130, 164, 155), rgb(104, 138, 130), rgb(80, 110, 104) }, sizes = { 3, 2, 1 }, life = 0.45, gravity = 60 }
local ACID = { shades = { rgb(96, 142, 60), rgb(76, 116, 52), rgb(60, 88, 46) }, sizes = { 3, 2, 1 }, life = 0.45, gravity = 55, glow = true }
local FUMES = { shades = { rgb(76, 116, 52), rgb(88, 130, 56), rgb(60, 88, 46) }, sizes = { 1, 2, 1 }, life = 0.6, gravity = -6, glow = true }

---------------------------------------------------------------- the ground and the enemies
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

-- Sparks where a weapon touches an enemy on this player's screen. Only for the eye: the server counts the hits.
-- touched = [enemy] = until when (on the clock now) there are no new sparks on it
local LOOK_AROUND = 0.1 -- seconds between two checks where the enemies are
local WEAK = { __mode = "k" } -- enemies that are gone leave the lists by themselves
local clock, checked = 0, -1
local enemies = {} -- { part, x, position, radius }
local function strike(touched, now, position, reach, style, count, again)
	if not pixels:near(position) then
		return
	end
	if clock - checked > LOOK_AROUND then
		checked = clock
		table.clear(enemies)
		local list = workspace:FindFirstChild("Moby")
		for _, part in if list then list:GetChildren() else {} do
			if part:IsA("BasePart") then
				local p = part.Position
				table.insert(enemies, { part = part, x = p.X, position = p, radius = math.max(part.Size.X, part.Size.Z) / 2 })
			end
		end
	end
	local x = position.X
	for _, enemy in enemies do
		local near = reach + enemy.radius
		local across = enemy.x - x
		if across > near or across < -near then
			continue -- most of them, so it is checked first
		end
		local way = enemy.position - position
		local distance = way.Magnitude
		if distance < near and now >= (touched[enemy.part] or 0) then
			touched[enemy.part] = now + again
			pixels:burst(style, position + way * math.min(1, reach / math.max(distance, 0.01)), count, 9, Vector3.new(0, 6, 0))
		end
	end
end

---------------------------------------------------------------- models
local AWAY = CFrame.new(0, 5000, 0)
local spare = {} -- [name] = models that wait to be used again, so that fast weapons don't make new parts all the time

-- in whole steps, like a pixel animation; it also keeps the parts from changing in every frame
local function resize(model, scale)
	if model.scale ~= scale then
		model.scale = scale
		for i, part in model.parts do
			part.Size = model.sizes[i] * scale
		end
	end
end

local function place(model, frame)
	for i, part in model.parts do
		local offset = model.offsets[i]
		move(part, frame * (if model.scale == 1 then offset else offset.Rotation + offset.Position * model.scale))
	end
end

local function take(view, name)
	local model = spare[name] and table.remove(spare[name]) or WeaponModels.new(name, folder)
	table.insert(view.models, model)
	return model
end

local function putBack(model)
	for _, part in model.parts do
		move(part, AWAY)
	end
	resize(model, 1)
	model.pieces = nil
	spare[model.name] = spare[model.name] or {}
	table.insert(spare[model.name], model)
end

-- The parts of a model fly apart, fall down and shrink. push = velocity of all of them, floor = height where they stop.
-- Returns true when it is over.
local BREAK_TIME = 0.5
local BREAK_GRAVITY = Vector3.new(0, -70, 0)
local function breakApart(model, dt, push, floor)
	if not model.pieces then
		model.pieces, model.broken = {}, 0
		local middle = model.parts[1].Position
		for i, part in model.parts do
			model.pieces[i] = {
				from = part.CFrame,
				velocity = push + (part.Position - middle) * random(2, 4) + Vector3.new(random(-5, 5), random(5, 13), random(-5, 5)),
				spin = Vector3.new(random(-14, 14), random(-14, 14), random(-14, 14)),
			}
		end
	end
	model.broken += dt
	local t = model.broken
	if t >= BREAK_TIME then
		return true
	end
	resize(model, if t < 0.2 then 1 elseif t < 0.35 then 0.7 else 0.4)
	for i, part in model.parts do
		local piece = model.pieces[i]
		local p = piece.from.Position + piece.velocity * t + BREAK_GRAVITY * (t * t / 2)
		if floor and p.Y < floor then
			p = Vector3.new(p.X, floor, p.Z)
		end
		local spin = piece.spin * t
		move(part, CFrame.new(p) * CFrame.Angles(spin.X, spin.Y, spin.Z) * piece.from.Rotation)
	end
	return false
end

---------------------------------------------------------------- the weapons
-- start(view) makes the models, draw(view, dt) runs every frame while the server has the weapon, and after that
-- finish(view, dt) runs every frame until it returns true.
-- view = { look = what the server sent, models, age = seconds since it appeared, position, touched = for strike,
-- over = seconds since the server took it away }
local WEAPONS = { Spear = {}, Boomerang = {}, OrbitStones = {}, AcidFlask = {} }

---------------- Spear: spins around its shaft, its ribbons flutter; stays in the ground for a moment or breaks
local SPEAR_SPIN = 9
local STEEP = math.rad(35) -- it stays in the ground at least at this angle, so that it never seems to lie on a ramp

function WEAPONS.Spear.start(view)
	view.spear = take(view, "Spear")
	view.ribbons = {}
	for i = 1, 2 do
		view.ribbons[i] = { take(view, "Ribbon"), take(view, "RibbonEnd") }
	end
	view.turn = CFrame.lookAlong(Vector3.zero, view.look.direction)
	view.flown = 0
end

local function placeSpear(view, frame, now)
	frame *= CFrame.Angles(0, 0, view.age * SPEAR_SPIN)
	place(view.spear, frame)
	for i, ribbon in view.ribbons do
		local wave = now * 26 + i * 2
		local first = frame * CFrame.Angles(0, 0, i * math.pi) * CFrame.new(0, 0.2, 1.3) * CFrame.Angles(-0.35 - 0.25 * math.sin(wave), 0, 0)
		place(ribbon[1], first)
		place(ribbon[2], first * CFrame.new(0, 0, 0.58) * CFrame.Angles(0.55 * math.sin(wave - 1.3), 0, 0))
	end
end

function WEAPONS.Spear.draw(view, dt)
	local direction, step = view.look.direction, view.look.speed * dt
	view.position += direction * step
	placeSpear(view, view.turn + view.position, view.age)
	view.flown += step
	while view.flown > 0.8 do -- streaks of air behind the shaft
		view.flown -= 0.8
		pixels:add(AIR, view.position + view.turn * Vector3.new(random(-0.35, 0.35), random(-0.35, 0.35), random(4, 5.5)), direction * 12)
	end
	strike(view.touched, view.age, view.position, 1, SPARK, 6, 10)
end

function WEAPONS.Spear.finish(view, dt)
	local direction = view.look.direction
	if view.stuck == nil then
		local hit = workspace:Raycast(view.position - direction * 5, direction * 9, groundParams)
		view.stuck = hit ~= nil
		if hit then
			local into = -direction:Dot(hit.Normal) -- sine of the angle between the spear and the ground
			if into < math.sin(STEEP) then
				local along = (direction + hit.Normal * into).Unit
				direction = along * math.cos(STEEP) - hit.Normal * math.sin(STEEP)
				view.turn = CFrame.lookAlong(Vector3.zero, direction)
			end
			view.position = hit.Position - direction * 0.5
			pixels:burst(DUST, hit.Position, 8, 6, hit.Normal * 8)
		else
			pixels:burst(WOOD, view.position - direction * 2, 8, 9, direction * 14)
		end
	end
	if view.stuck and view.over < 0.55 then
		view.age -= dt -- it does not spin any more, only the shaft shakes
		local shake = 0.16 * math.exp(-6 * view.over) * math.sin(view.over * 48)
		placeSpear(view, (view.turn + view.position) * CFrame.Angles(shake, 0, 0), view.age)
		return false
	end
	local gone = true
	for _, model in view.models do
		gone = breakApart(model, dt, if view.stuck then Vector3.zero else direction * 18) and gone
	end
	return gone
end

---------------- Boomerang: spins and leans, turns over on the way back and is caught
local BOOMERANG_SPIN = 20
local BOOMERANG_LEAN = math.rad(18)
local TIPS = { Vector3.new(1.7, 0, 0.75), Vector3.new(-1.7, 0, 0.75) }

function WEAPONS.Boomerang.start(view)
	view.boomerang = take(view, "Boomerang")
	view.turn = CFrame.lookAlong(Vector3.zero, view.look.direction)
	view.lean, view.nextTrail = 1, 0
end

local function placeBoomerang(view)
	local frame = (view.turn + view.position) * CFrame.Angles(0, 0, BOOMERANG_LEAN * view.lean) * CFrame.Angles(0, -view.age * BOOMERANG_SPIN, 0)
	place(view.boomerang, frame)
	return frame
end

function WEAPONS.Boomerang.draw(view, dt)
	local look = view.look
	if not look.back then
		view.position += look.direction * look.speed * dt
	else
		if view.lean == 1 then
			table.clear(view.touched) -- the same enemies can be hit again on the way back
		end
		view.lean = math.max(view.lean - dt * 8, -1)
		local hand = ownerHand(view)
		local way = hand and hand - view.position
		if way and way.Magnitude > 0.01 then
			view.position += way.Unit * math.min(look.speed * dt, way.Magnitude)
		end
	end
	resize(view.boomerang, if view.age < 0.05 then 0.5 elseif view.age < 0.1 then 0.75 else 1)
	local frame = placeBoomerang(view)
	if view.age >= view.nextTrail then
		view.nextTrail = view.age + 0.02
		for _, tip in TIPS do
			pixels:add(GOLD, frame * tip)
		end
	end
	strike(view.touched, view.age, view.position, 1.2, SPARK, 5, 10)
end

function WEAPONS.Boomerang.finish(view, dt)
	local hand = ownerHand(view)
	if view.caught == nil then
		view.caught = hand ~= nil and view.look.back == true and (hand - view.position).Magnitude < 8
		if view.caught then
			pixels:burst(GOLD, hand, 6, 7, Vector3.new(0, 3, 0))
		else
			pixels:burst(WOOD, view.position, 8, 9, Vector3.new(0, 6, 0))
		end
	end
	if not view.caught then
		return breakApart(view.boomerang, dt, Vector3.zero)
	elseif not hand or view.over > 0.12 then
		return true
	end
	view.position = view.position:Lerp(hand, math.min(1, dt * 25))
	resize(view.boomerang, if view.over < 0.06 then 0.75 else 0.5)
	placeBoomerang(view)
	return false
end

---------------- Orbit Stones: come up from the ground, rock and turn on their way around the player, fall to pieces
local RISE_TIME = 0.3

function WEAPONS.OrbitStones.start(view)
	view.angle, view.stones = 0, {}
end

function WEAPONS.OrbitStones.draw(view, dt)
	local look = view.look
	view.angle += look.spin * dt
	local hand, ground = ownerHand(view)
	if not hand then
		return
	end
	while #view.stones < look.count do -- a higher level adds stones while they spin
		table.insert(view.stones, { model = take(view, "Stone"), age = 0, turn = random(0, 6), nextDust = 0, touched = setmetatable({}, WEAK) })
	end
	for i, stone in view.stones do
		local angle = view.angle + i / look.count * 2 * math.pi
		local position = hand + Vector3.new(math.cos(angle), 0, math.sin(angle)) * look.radius
		local under = ground and groundHeight(position)
		if under and math.abs(under - ground) <= MAX_CLIMB then
			position += Vector3.new(0, under - ground, 0) -- the ring lies along a ramp
		end
		stone.floor = under
		stone.velocity = Vector3.new(-math.sin(angle), 0, math.cos(angle)) * look.radius * look.spin
		if stone.age == 0 then
			pixels:burst(DUST, Vector3.new(position.X, under or position.Y, position.Z), 6, 5, Vector3.new(0, 9, 0), under)
		end
		stone.age += dt
		local risen = math.min(stone.age / RISE_TIME, 1)
		resize(stone.model, if risen < 0.35 then 0.4 elseif risen < 0.7 then 0.75 else 1)
		local lift = 0.14 * math.sin(view.age * 5 + i * 2.1) - 1.6 * (1 - risen) ^ 2
		local rock = stone.turn + view.age * 2.4
		place(stone.model, CFrame.new(position + Vector3.new(0, lift, 0))
			* CFrame.Angles(0.3 * math.sin(rock), 0, 0.3 * math.cos(rock)) * CFrame.Angles(0, stone.turn - angle - view.age * 1.5, 0))
		if view.age >= stone.nextDust then
			stone.nextDust = view.age + 0.09
			pixels:add(DUST, position + Vector3.new(random(-0.5, 0.5), random(-0.6, 0.2), random(-0.5, 0.5)), stone.velocity * 0.15, under)
			strike(stone.touched, view.age, position, 1.5, DUST, 5, 0.3)
		end
	end
end

function WEAPONS.OrbitStones.finish(view, dt)
	local gone = true
	for _, stone in view.stones do
		gone = breakApart(stone.model, dt, stone.velocity * 0.4, stone.floor) and gone
	end
	return gone
end

---------------- Acid Flask: tumbles through the air and drips, bursts into a puddle that bubbles and dries up
local ARC = 6 -- studs up in the middle of the way
local BUBBLE_STEPS = { 0.35, 0.6, 0.85 }
local DRY_TIME = 0.35

function WEAPONS.AcidFlask.start(view)
	local look = view.look
	view.flask = take(view, "Flask")
	view.nextDrop = 0
	local flat = (look.position - look.from) * Vector3.new(1, 0, 1)
	view.turn = if flat.Magnitude > 0.1 then CFrame.lookAlong(Vector3.zero, flat) else CFrame.identity
end

local function splash(view)
	local look = view.look
	table.clear(view.models)
	putBack(view.flask)
	view.puddle = take(view, "Puddle")
	view.ground = CFrame.fromMatrix(look.position + look.up * 0.08, look.up:Cross(Vector3.zAxis).Unit, look.up)
	view.bubbles = {}
	for i = 1, math.round(look.radius * 1.3) do
		view.bubbles[i] = { model = take(view, "Bubble"), starts = view.age + random(0.1, 0.9), lasts = 0.5, step = 0 }
	end
	pixels:burst(GLASS, look.position + look.up, 10, 14, look.up * 10, look.position.Y)
	pixels:burst(ACID, look.position + look.up, 22, 16, look.up * 16, look.position.Y)
end

local function onPuddle(view, height, share)
	local angle, far = random(0, 2 * math.pi), view.look.radius * share * math.sqrt(math.random())
	return view.ground * CFrame.new(math.cos(angle) * far, height, math.sin(angle) * far)
end

-- a bubble grows in three steps, pops, and comes up again somewhere else
local function drawBubble(view, bubble)
	local t = view.age - bubble.starts
	if t < 0 then
		return
	end
	local step = 1 + t / bubble.lasts * #BUBBLE_STEPS // 1
	if step > #BUBBLE_STEPS then
		pixels:burst(ACID, bubble.place.Position, 3, 5, view.look.up * 8, view.look.position.Y)
		place(bubble.model, AWAY)
		bubble.starts, bubble.lasts, bubble.step = view.age + random(0.1, 0.6), random(0.35, 0.7), 0
	elseif step ~= bubble.step then
		if bubble.step == 0 then
			bubble.place = onPuddle(view, 0.15, 0.85)
		end
		bubble.step = step
		resize(bubble.model, BUBBLE_STEPS[step])
		place(bubble.model, bubble.place)
	end
end

local function resizePuddle(view, share)
	if view.share ~= share then
		view.share = share
		resize(view.puddle, share * view.look.radius / WeaponModels.PUDDLE_RADIUS)
		place(view.puddle, view.ground)
	end
end

function WEAPONS.AcidFlask.draw(view)
	local look = view.look
	local u = view.age / look.flightTime
	if u < 1 then
		local position = look.from:Lerp(look.position, u) + Vector3.new(0, 4 * ARC * u * (1 - u), 0)
		place(view.flask, (view.turn + position) * CFrame.Angles(-view.age * 13, 0, 0.3))
		if view.age >= view.nextDrop then
			view.nextDrop = view.age + 0.03
			pixels:add(ACID, position, Vector3.new(random(-2, 2), random(0, 3), random(-2, 2)))
		end
		return
	end
	if not view.puddle then
		splash(view)
	end
	local t = view.age - look.flightTime
	resizePuddle(view, if t < 0.05 then 0.45 elseif t < 0.1 then 0.75 elseif t < 0.16 then 0.9 else 1)
	for _, bubble in view.bubbles do
		drawBubble(view, bubble)
	end
	if view.age >= view.nextDrop then
		view.nextDrop = view.age + 0.12
		pixels:add(FUMES, onPuddle(view, 0.3, 1).Position, look.up * 2)
	end
end

function WEAPONS.AcidFlask.finish(view, dt)
	if not view.puddle then
		return breakApart(view.flask, dt, Vector3.zero)
	elseif view.over >= DRY_TIME then
		return true
	end
	for _, bubble in view.bubbles do
		place(bubble.model, AWAY)
	end
	resizePuddle(view, if view.over < 0.1 then 0.85 elseif view.over < 0.2 then 0.6 else 0.3)
	return false
end

---------------------------------------------------------------- what is on the map now
local views = {} -- [id] = view

events.OnClientEvent:Connect(function(id, look)
	local view = views[id]
	if not look then
		if view then
			view.over = 0
		end
	elseif view then
		view.look = look
	elseif WEAPONS[look.weapon] and not look.back then -- back = thrown before this player joined
		view = { look = look, models = {}, age = 0, position = look.position, touched = {} }
		views[id] = view
		WEAPONS[look.weapon].start(view)
		WEAPONS[look.weapon].draw(view, 0)
	end
end)

RunService.PreRender:Connect(function(dt)
	-- in a pause (somebody is picking a card or opening a chest) the whole game stands still
	if workspace:GetAttribute("MobyPauza") ~= true then
		clock += dt
		for id, view in views do
			local weapon = WEAPONS[view.look.weapon]
			view.age += dt
			if not view.over then
				weapon.draw(view, dt)
			else
				view.over += dt
				if weapon.finish(view, dt) then
					views[id] = nil
					for _, model in view.models do
						putBack(model)
					end
				end
			end
		end
		pixels:step(dt, workspace.CurrentCamera.CFrame, parts, frames)
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(parts)
		table.clear(frames)
	end
end)
