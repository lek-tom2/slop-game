-- ServerScriptService.GolemBrain: what a golem does: walks, slams the ground or leaps at the player.
-- SSS.Moby calls step() every frame for every golem near a player (not in a pause), moves the body and sends its position.
-- A slam hurts everyone inside its circle once, at the moment the players see the fists hit the ground, so there is time
-- to run away, and a well-timed jump works too. The numbers are in ReplicatedStorage.GolemConfig.
-- GolemAttacks (enemy id, attack number, server time of the start) starts the animation in StarterPlayerScripts.GolemView.
local RS = game:GetService("ReplicatedStorage")
local C = require(RS:WaitForChild("GolemConfig"))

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

-- the attack for this distance, or nil when it would make no sense from here
local function chooseAttack(d, target, distance, forward, world)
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
					return number
				end
			elseif math.abs(world.ground(d.x + forward.X * a.forward, d.z + forward.Z * a.forward) - level) <= C.FLAT then
				return number
			end
		end
	end
	return nil
end

local function strike(d, a, forward, players, world)
	local x, z = d.x + forward.X * a.forward, d.z + forward.Z * a.forward
	local level = world.ground(d.x, d.z)
	for _, target in players do
		local p = target.hrp.Position
		local dx, dz = p.X - x, p.Z - z
		local ground = world.ground(p.X, p.Z)
		if dx * dx + dz * dz <= a.radius * a.radius and math.abs(ground - level) <= C.LEVEL and p.Y - FEET - ground <= C.JUMP_OVER then
			world.hurt(target, a.damage, Vector3.new(d.x, d.dol, d.z), true)
		end
	end
	if Brain.onStrike then
		Brain.onStrike(Vector3.new(x, level, z), a.radius, FEET + C.JUMP_OVER)
	end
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
				g.stretch = C.look(id).slower / C.ATTACK_SPEED -- until the end of this attack
				attackStarted:FireAllClients(id, number, workspace:GetServerTimeNow())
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
	if t < a.lock then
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
	if not g.hit and g.time >= a.hit * g.stretch + C.VIEW_DELAY then
		g.hit = true
		strike(d, a, forward, players, world)
	end
	if t >= a.finish then
		g.attack = nil
		g.rest = a.rest[1] + math.random() * (a.rest[2] - a.rest[1])
	end
	return direction, speed, forward
end

return Brain
