-- ServerScriptService.GolemBrain: what a golem does: walks, slams the ground, leaps at the player, sends rings over the ground
-- (SHOCKWAVES), throws a rock (BOULDER TOSS) or makes spikes come out of the ground (STONE SPIKES, SPIKE SLAMS).
-- SSS.Moby calls step() every frame for every golem near a player (not in a pause), moves the body and sends its position.
-- A slam hurts everyone inside its circle once, at the moment the players see the fists hit the ground, so there is time
-- to run away, and a well-timed jump works too. The numbers are in ReplicatedStorage.GolemConfig.
-- GolemAttacks (enemy id, attack number, server time of the start, user id of the chosen player) starts the animation in
-- StarterPlayerScripts.GolemView. When the red circle of the rock stops, it goes once more, with the place at the end;
-- the same for the places of every slam in SPIKE SLAMS, with the number of the slam after them.
local RS = game:GetService("ReplicatedStorage")
local C = require(RS:WaitForChild("GolemConfig"))
local GolemSpikes = require(RS:WaitForChild("GolemSpikes"))

local attackStarted = RS:FindFirstChild("GolemAttacks") or Instance.new("RemoteEvent")
attackStarted.Name = "GolemAttacks"
attackStarted.Parent = RS

local FEET = 3 -- HumanoidRootPart of a standing player above the ground

local Brain = {}
-- BETA, for HITBOXES in the admin panel (SSS.Ataki): called when a slam is checked, with the middle of its circle on the ground
-- and how far from it and how high above it a HumanoidRootPart still gets hit
Brain.onStrike = nil

-- angle `from` turned towards `to` by at most `limit` radians; also how far apart they were
local function turn(from, to, limit)
	local off = (to - from + math.pi) % (2 * math.pi) - math.pi
	return from + math.clamp(off, -limit, limit), math.abs(off)
end

local function forwardOf(yaw)
	return Vector3.new(math.sin(yaw), 0, math.cos(yaw))
end

-- how far the golem can fly straight ahead: up to a wall, a ramp, a drop, the edge of the map, a tree, a rock or a ruin
local function clearWay(x, z, forward, wanted, world)
	local half = C.BODY / 2
	local level = world.ground(x, z)
	for s = 1, math.ceil(wanted + half) do
		local px, pz = x + forward.X * s, z + forward.Z * s
		if not world.onMap(px, pz, 1) or math.abs(world.ground(px, pz) - level) > C.FLAT then
			return math.clamp(s - 1 - half, 0, wanted)
		end
		local gap = s <= math.ceil(wanted) and world.gap(px, pz)
		if gap and gap < half then
			return math.min(s - 1, wanted)
		end
	end
	return wanted
end

-- an attack for this distance, or nil when none would make sense from here
local function chooseAttack(d, target, distance, forward, world)
	local fits = {}
	local level = world.ground(d.x, d.z)
	if math.abs(d.dol - level) > 1 then
		return nil -- stands on a rock or a ruin
	end
	local p = target.hrp.Position
	if math.abs(world.ground(p.X, p.Z) - level) > C.LEVEL then
		return nil
	end
	for number, a in C.ATTACKS do
		if distance >= a.from and distance <= a.to then
			if a.jump then
				local wanted = math.min(distance - a.forward, a.jump)
				if clearWay(d.x, d.z, forward, wanted, world) >= wanted then
					table.insert(fits, number)
				end
			elseif math.abs(world.ground(d.x + forward.X * a.forward, d.z + forward.Z * a.forward) - level) <= C.FLAT then
				table.insert(fits, number)
			end
		end
	end
	local last = #fits > 1 and table.find(fits, d.golem.last)
	if last then
		table.remove(fits, last)
	end
	return fits[math.random(math.max(#fits, 1))]
end

-- not higher over the ground than `over` (in a jump) and not much higher or lower than the attack
local function reachable(p, level, world, over)
	local ground = world.ground(p.X, p.Z)
	return math.abs(ground - level) <= C.LEVEL and p.Y - FEET - ground <= (over or C.JUMP_OVER)
end

-- hurts everyone in the circle around x, z; done = who has already been hurt and is left out
local function strike(d, a, x, z, level, players, world, done)
	for _, target in players do
		local p = target.hrp.Position
		local dx, dz = p.X - x, p.Z - z
		if dx * dx + dz * dz <= a.radius * a.radius and not (done and done[target.gracz]) and reachable(p, level, world, a.over) then
			if done then
				done[target.gracz] = true
			end
			world.hurt(target, a.damage, Vector3.new(d.x, d.dol, d.z), true)
		end
	end
	if Brain.onStrike then
		Brain.onStrike(Vector3.new(x, level, z), a.radius, FEET + (a.over or C.JUMP_OVER))
	end
end

-- SHOCKWAVES: a ring starts at every slam. It hurts a player once, in the moment when it passes under him.
local function moveRings(d, a, g, forward, players, world)
	for i, w in a.waves do
		local age = g.time - w.at * g.stretch - C.VIEW_DELAY
		if age < 0 then
			break
		end
		local ring = g.rings[i]
		if not ring then
			-- the right of the golem is forward x up
			local x, z = d.x + forward.X * a.forward - forward.Z * w.side, d.z + forward.Z * a.forward + forward.X * w.side
			ring = { x = x, z = z, level = world.ground(d.x, d.z), inside = {} }
			g.rings[i] = ring
		end
		local r = C.WAVE_START + age * a.speed * w.faster
		if r > a.reach then
			continue
		end
		for _, target in players do
			local p = target.hrp.Position
			local dx, dz = p.X - ring.x, p.Z - ring.z
			local inside = dx * dx + dz * dz <= r * r
			if inside and not ring.inside[target.gracz] then
				if reachable(p, ring.level, world) then
					world.hurt(target, a.damage, Vector3.new(ring.x, ring.level, ring.z), true)
				end
				if Brain.onStrike then
					Brain.onStrike(Vector3.new(ring.x, ring.level, ring.z), r, FEET + C.JUMP_OVER)
				end
			end
			ring.inside[target.gracz] = inside
		end
	end
end

-- STONE SPIKES: every spike hurts when it comes out, a player at most once in one volley
local function moveSpikes(d, a, g, forward, players, world)
	for i, v in a.volleys do
		local age = g.time - v.at * g.stretch - C.VIEW_DELAY
		if age < 0 then
			break
		end
		local volley = g.rings[i]
		if not volley then
			volley = { spikes = {}, done = {}, level = world.ground(d.x, d.z) }
			for _, lane in GolemSpikes.lanes(a, v, d.x, d.z, forward) do
				table.move(lane.spikes, 1, #lane.spikes, #volley.spikes + 1, volley.spikes)
			end
			table.sort(volley.spikes, function(one, other)
				return one.after < other.after
			end)
			volley.next = 1
			g.rings[i] = volley
		end
		local spike = volley.spikes[volley.next]
		while spike and spike.after <= age do
			strike(d, a, spike.x, spike.z, volley.level, players, world, volley.done)
			volley.next += 1
			spike = volley.spikes[volley.next]
		end
	end
end

-- SPIKE SLAMS: a red circle comes where every player is, and at the slam the spikes come out of it
local function moveSlams(id, d, a, g, players, world)
	for i, s in a.slams do
		local marks = g.rings[i]
		if not marks and g.time >= s.at * g.stretch - a.warn then
			marks = { places = {} }
			for _, target in players do
				local p = target.hrp.Position
				if Vector2.new(p.X - d.x, p.Z - d.z).Magnitude <= a.to + 20 then
					table.insert(marks.places, Vector3.new(p.X, world.ground(p.X, p.Z), p.Z))
				end
			end
			g.rings[i] = marks
			attackStarted:FireAllClients(id, g.last, g.start, g.chosen.UserId, marks.places, i)
		end
		if marks and not marks.struck and g.time >= s.at * g.stretch + C.VIEW_DELAY then
			marks.struck = true
			local done = {}
			for _, place in marks.places do
				strike(d, a, place.X, place.Z, place.Y, players, world, done)
			end
		end
	end
end

-- BOULDER TOSS: where the rock will fall: at the player it was meant for, or at the nearest one when he is gone
local function aim(d, a, g, target, players, world)
	for _, other in players do
		if other.gracz == g.chosen then
			target = other
		end
	end
	local p = target.hrp.Position
	local way = Vector3.new(p.X - d.x, 0, p.Z - d.z)
	if way.Magnitude > a.to + a.radius then
		way = way.Unit * (a.to + a.radius)
	end
	local x, z = d.x + way.X, d.z + way.Z
	return Vector3.new(x, world.ground(x, z), z)
end

-- d = the enemy in SSS.Moby (its own state is kept in d.golem), toPlayer = flat direction to the nearest player.
-- world = { ground(x, z), onMap(x, z, margin), gap(x, z) to the nearest obstacle or nil,
-- hurt(target, damage, from, always) }
-- Returns the direction and speed of the step and where the golem faces.
function Brain.step(d, id, target, distance, toPlayer, dt, players, world)
	local g = d.golem
	if not g then
		g = { yaw = math.atan2(toPlayer.X, toPlayer.Z), rest = C.FIRST_REST }
		d.golem = g
	end
	local wanted = if distance > 0.1 then math.atan2(toPlayer.X, toPlayer.Z) else g.yaw

	local a = g.attack
	if not a then
		local off
		g.yaw, off = turn(g.yaw, wanted, math.rad(C.TURN) * dt)
		g.rest -= dt
		local forward = forwardOf(g.yaw)
		if g.rest <= 0 and off <= math.rad(C.AIM) and d.vy == 0 and not d.wspinaSie then
			local number = chooseAttack(d, target, distance, forward, world)
			if number then
				g.attack, g.time, g.hit, g.left = C.ATTACKS[number], 0, false, nil
				g.last, g.rings, g.point = number, {}, nil
				g.chosen, g.start = target.gracz, workspace:GetServerTimeNow()
				g.stretch = C.look(id).slower / C.ATTACK_SPEED -- until the end of this attack
				attackStarted:FireAllClients(id, number, g.start, target.gracz.UserId)
				return Vector3.zero, 0, forward
			end
		end
		if distance <= C.BODY / 2 + 1.2 then
			return Vector3.zero, 0, forward -- right next to the player
		end
		return forward, C.SPEED * math.clamp(1.2 * math.cos(off), 0.4, 1), forward -- turning back it takes smaller steps
	end

	-- attack: time inside the animation is the same for every model
	g.time += dt
	local t = g.time / g.stretch
	if t < a.lock or a.again and t > a.again[1] and t < a.again[2] then
		g.yaw = turn(g.yaw, wanted, math.rad(C.TURN_ATTACK) * dt)
	end
	local forward = forwardOf(g.yaw)
	local direction, speed = Vector3.zero, 0
	if a.jump and t >= a.takeoff then
		if not g.left then
			g.left = clearWay(d.x, d.z, forward, math.clamp(distance - a.forward, 0, a.jump), world)
			g.flight = g.left / ((a.landing - a.takeoff) * g.stretch)
		end
		local step = math.min(g.left, g.flight * dt)
		if step > 0 then
			g.left -= step
			direction, speed = forward, step / dt
		end
	end
	if a.follow and not g.point and t >= a.lock then
		g.point = aim(d, a, g, target, players, world)
		attackStarted:FireAllClients(id, g.last, g.start, g.chosen.UserId, g.point)
	end
	if a.waves then
		moveRings(d, a, g, forward, players, world)
	elseif a.volleys then
		moveSpikes(d, a, g, forward, players, world)
	elseif a.slams then
		moveSlams(id, d, a, g, players, world)
	elseif not g.hit and g.time >= a.hit * g.stretch + C.VIEW_DELAY then
		g.hit = true
		if g.point then
			strike(d, a, g.point.X, g.point.Z, g.point.Y, players, world)
		else
			strike(d, a, d.x + forward.X * a.forward, d.z + forward.Z * a.forward, world.ground(d.x, d.z), players, world)
		end
	end
	if t >= a.finish then
		g.attack = nil
		g.rest = a.rest[1] + math.random() * (a.rest[2] - a.rest[1])
	end
	return direction, speed, forward
end

return Brain
