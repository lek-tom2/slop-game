--!strict
-- ServerScriptService.BoneKingBrain: what the boss Bone King does. He pulls himself to the nearest player with his left hand, cuts
-- with the sword (a part of a circle in front of him), slams the ground (a circle under the hand) and calls skeletons. When somebody stands behind him, he
-- spins with the sword around himself. To players who stay away he sends a wave of spikes, or he goes to them under the ground.
-- He can be hit all the time, also while he comes out of the ground, but not while he goes under it (d.king.under; SSS.Moby reads it). SSS.Moby calls step() every frame for every king near a player
-- (not in a pause), moves his body and sends its position. Only the server decides who is hurt; the numbers are in
-- RS.BoneKingConfig (FIGHT). SSS.BoneKing.spawn makes one.
-- BoneKingMoves (enemy id, animation of RS.BoneKingMotion, server time of its start, how many times faster) tells the players what to
-- draw (StarterPlayerScripts.BoneKings). It goes out only when the animation changes, and once more with the place (fifth) when it is
-- known where he jumps out of the ground.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("BoneKingConfig")) :: any
local Motion = require(RS:WaitForChild("BoneKingMotion")) :: any
local C = Config.FIGHT

local moves: any = RS:FindFirstChild("BoneKingMoves") or Instance.new("RemoteEvent")
moves.Name = "BoneKingMoves"
moves.Parent = RS

local FEET = 3 -- HumanoidRootPart of a standing player above the ground
local NATURAL = Config.CRAWL_STRIDE * Config.SCALE / Config.CRAWL_CYCLE -- average speed of the animation Crawl, studs per second
local CLOSE, AWAY = 1.2, 5 -- stops this near a player, and crawls again when he is this far (from the side of the body)

local Brain = {}
-- BETA, for HITBOXES in the admin panel (SSS.Ataki), like in GolemBrain: the circle of the slam when it is checked, and the one
-- of the spin once in every turn
Brain.onStrike = nil :: any

local function turn(from: number, to: number, limit: number): (number, number)
	local off = (to - from + math.pi) % (2 * math.pi) - math.pi
	return from + math.clamp(off, -limit, limit), math.abs(off)
end

-- a new animation: he and the players start it together
local function play(g: any, id: number, clip: string, rate: number)
	g.clip, g.rate, g.time, g.began = clip, rate, 0, workspace:GetServerTimeNow()
	moves:FireAllClients(id, clip, g.began, rate)
end

-- where the circle or the part of a circle has its middle
local function middle(d: any, a: any, forward: Vector3, scale: number): (number, number)
	local ahead, side = (a.forward or 0) * scale, (a.side or 0) * scale
	return d.x + forward.X * ahead - forward.Z * side, d.z + forward.Z * ahead + forward.X * side -- his right is forward x up
end

local SPIN: any = nil
for _, a in C.ATTACKS do
	SPIN = if a.behind then a else SPIN
end
local WAVE_BACK = 2 -- studs: the wave also hurts whoever stands this far behind the newest spikes
local ROUND = 2 * math.pi
local BLADE = 0.2 -- radians: the sword hurts this far behind itself

-- somebody alive behind him, where the sword would reach
local function isBehind(d: any, r: any, forward: Vector3, players: { any }, world: any): boolean
	local level = world.ground(d.x, d.z)
	for _, target in players do
		local p = target.hrp.Position
		local way = Vector3.new(p.X - d.x, 0, p.Z - d.z)
		if way.Magnitude > 1 and way.Magnitude <= SPIN.radius * r.skala and way.Unit:Dot(forward) <= math.cos(math.rad(SPIN.behind))
			and math.abs(world.ground(p.X, p.Z) - level) <= C.LEVEL then
			return true
		end
	end
	return false
end

-- the sword has come from `before` to `now` (how far he has turned around): whom it passed. Each player at most once in a turn
local function sweep(d: any, r: any, a: any, g: any, before: number, now: number, players: { any }, world: any)
	local level, radius = world.ground(d.x, d.z), a.radius * r.skala
	local turn = math.min(math.floor(now / ROUND), Config.SPIN.turns - 1)
	for _, target in players do
		local p = target.hrp.Position
		local way = Vector3.new(p.X - d.x, 0, p.Z - d.z)
		local ground = world.ground(p.X, p.Z)
		local cut = g.cuts[target.gracz]
		-- 0.75: who is hit at the end of one turn is not hit again at once at the beginning of the next
		if way.Magnitude <= radius and math.abs(ground - level) <= C.LEVEL and p.Y - FEET - ground <= a.over
			and (not cut or cut.turn < turn and now - cut.at >= 0.75 * ROUND) then
			local sword = g.yaw + Motion.SPIN_TIP + now
			local behind = (sword - math.atan2(way.X, way.Z)) % ROUND -- so far the sword is past him
			if behind <= now - before + BLADE and behind <= now + 0.001 then
				g.cuts[target.gracz] = { turn = turn, at = now }
				world.hurt(target, a.damage, Vector3.new(d.x, d.dol, d.z), true)
			end
		end
	end
	if Brain.onStrike and turn ~= g.shown then
		g.shown = turn
		Brain.onStrike(Vector3.new(d.x, level, d.z), radius, FEET + a.over)
	end
end

-- the wave has come from `before` to `now` (studs from its first spikes): who stands there. Each player at most once
local function roll(d: any, r: any, a: any, g: any, forward: Vector3, before: number, now: number, players: { any }, world: any)
	local level, start = world.ground(d.x, d.z), a.ahead * r.skala
	for _, target in players do
		local p = target.hrp.Position
		local way = Vector3.new(p.X - d.x, 0, p.Z - d.z)
		local far = way:Dot(forward)
		local ground = world.ground(p.X, p.Z)
		if not g.cuts[target.gracz] and far > start + math.max(0, before - WAVE_BACK) and far <= start + now
			and math.abs(way.X * forward.Z - way.Z * forward.X) <= a.wide * r.skala / 2
			and math.abs(ground - level) <= C.LEVEL and p.Y - FEET - ground <= a.over then
			g.cuts[target.gracz] = true
			world.hurt(target, a.damage, Vector3.new(d.x, d.dol, d.z), true)
		end
	end
end

local function minions(g: any, world: any): number
	for i = #g.minions, 1, -1 do
		if not world.alive(g.minions[i]) then
			table.remove(g.minions, i)
		end
	end
	return #g.minions
end

-- an attack for this distance, or nil when none would make sense from here
local function choose(d: any, r: any, g: any, target: any, distance: number, forward: Vector3, world: any): any
	local level = world.ground(d.x, d.z)
	if math.abs(d.dol - level) > 1 then
		return nil -- stands on a rock or a ruin
	end
	local p = target.hrp.Position
	local sameLevel = math.abs(world.ground(p.X, p.Z) - level) <= C.LEVEL
	local fits = {}
	for _, a in C.ATTACKS do
		if a.behind then
			continue -- has its own rule in step()
		end
		if distance < a.from * r.skala or distance > a.to * r.skala then
			continue
		end
		if a.kind then
			if g.calm <= 0 and a.count > 0 and minions(g, world) <= a.most then
				table.insert(fits, a)
			end
		elseif a.dive then
			if world.exit(d, p.X, p.Z) then
				table.insert(fits, a)
			end
		elseif a.long then -- the ground between him and the player
			local flat = sameLevel
			for far = a.ahead * r.skala, distance, 6 do
				flat = flat and math.abs(world.ground(d.x + forward.X * far, d.z + forward.Z * far) - level) <= C.FLAT
			end
			if flat then
				table.insert(fits, a)
			end
		elseif sameLevel then
			local x, z = middle(d, a, forward, r.skala)
			if not a.forward then -- the cut: the ground in the middle of it
				x, z = d.x + forward.X * a.radius * r.skala / 2, d.z + forward.Z * a.radius * r.skala / 2
			end
			if math.abs(world.ground(x, z) - level) <= C.FLAT then
				table.insert(fits, a)
			end
		end
	end
	local last = #fits > 1 and table.find(fits, g.last)
	if last then
		table.remove(fits, last)
	end
	return if #fits > 0 then fits[math.random(#fits)] else nil
end

local function strike(d: any, r: any, a: any, forward: Vector3, players: { any }, world: any)
	local x, z = middle(d, a, forward, r.skala)
	local level, radius = world.ground(d.x, d.z), a.radius * r.skala
	for _, target in players do
		local p = target.hrp.Position
		local way = Vector3.new(p.X - x, 0, p.Z - z)
		local ground = world.ground(p.X, p.Z)
		local inside = way.Magnitude <= radius and math.abs(ground - level) <= C.LEVEL and p.Y - FEET - ground <= a.over
		if inside and a.angle and way.Magnitude > 1 then
			inside = way.Unit:Dot(forward) >= math.cos(math.rad(math.min(a.angle, 360) / 2))
		end
		if inside then
			world.hurt(target, a.damage, Vector3.new(d.x, d.dol, d.z), true)
		end
	end
	if Brain.onStrike and not a.angle then
		Brain.onStrike(Vector3.new(x, level, z), radius, FEET + a.over)
	end
end

local function summon(d: any, r: any, a: any, g: any, forward: Vector3, world: any)
	local start = math.atan2(forward.Z, forward.X)
	for i = 1, a.count do
		-- a few places next to the right one, when there is a tree or a wall
		for _, try in { { 0, 1 }, { 0.3, 1 }, { -0.3, 1 }, { 0, 1.35 }, { 0.3, 1.35 }, { -0.3, 1.35 } } do
			local angle, far = start + (i - 0.5) / a.count * 2 * math.pi + try[1], a.radius * r.skala * try[2]
			local one = world.summon(a.kind, d.x + math.cos(angle) * far, d.z + math.sin(angle) * far)
			if one then
				table.insert(g.minions, one)
				break
			end
		end
	end
	g.calm = a.pause
end

-- under the ground: to the player, and from a.lock on to the place where he jumps out. t = second of the animation
local function dig(d: any, r: any, a: any, g: any, id: number, t: number, target: any, dt: number, world: any): (Vector3, number)
	if t >= a.lock and not g.out then
		local p = target.hrp.Position
		g.out = world.exit(d, p.X, p.Z) or g.spare
		moves:FireAllClients(id, a.clip, g.began, g.rate, g.out)
	end
	local was = g.under
	g.under = t >= a.dive and t < a.rise
	if not g.under then
		return Vector3.zero, 0
	end
	if not was then
		g.level = d.dol
	end
	local goal = g.out or target.hrp.Position
	local way = Vector3.new(goal.X - d.x, 0, goal.Z - d.z)
	local part = math.clamp(dt * g.rate / math.max(a.arrive - t, 1e-3), 0, 1) -- of what is left
	g.level += (world.ground(goal.X, goal.Z) - g.level) * part
	if way.Magnitude < 1e-3 or dt <= 0 then
		return Vector3.zero, 0
	end
	return way.Unit, way.Magnitude * part / dt
end

-- d = the enemy in SSS.Moby (his own state is in d.king), r = his kind in Moby.RODZAJE, toPlayer = flat direction to the nearest one.
-- world = { ground(x, z), hurt(target, damage, from, always), summon(kind, x, z) -> enemy or nil, alive(enemy),
-- exit(d, x, z) -> a free flat place on the ground for him at x, z or close to it, or nil }
-- Returns the direction and speed of the step and where he faces.
function Brain.step(d: any, r: any, id: number, target: any, distance: number, toPlayer: Vector3, dt: number, players: { any }, world: any): (Vector3, number, Vector3)
	local g = d.king
	if not g then
		g = { yaw = math.atan2(toPlayer.X, toPlayer.Z), rest = C.FIRST_REST + (d.wait or 0), calm = 0, spin = C.FIRST_REST + (d.wait or 0), behind = 0, minions = d.minions or {}, clip = "", time = 0, rate = 1 }
		d.wait, d.minions = nil, g.minions -- the skeletons are still his when he comes back from far away
		d.king = g
	end
	g.time += dt
	g.calm -= dt
	g.spin -= dt
	local wanted = if distance > 0.1 then math.atan2(toPlayer.X, toPlayer.Z) else g.yaw

	local a = g.attack
	if a then
		local t = g.time * g.rate
		if t < a.lock then
			g.yaw = turn(g.yaw, wanted, math.rad(C.TURN_ATTACK) * dt)
		end
		local forward = Vector3.new(math.sin(g.yaw), 0, math.cos(g.yaw))
		if a.behind then
			local now = Motion.spun((g.time - C.VIEW_DELAY) * g.rate) -- what the players see
			if now > g.spun then
				sweep(d, r, a, g, g.spun, now, players, world)
				g.spun = now
			end
			g.hit = now >= Config.SPIN.turns * ROUND - 1e-6
		elseif a.long then
			local now = math.min(((g.time - C.VIEW_DELAY) * g.rate - a.hit) * a.speed, a.long) * r.skala
			if now > 0 and not g.hit then
				roll(d, r, a, g, forward, g.spun, now, players, world)
				g.spun = now
				g.hit = now >= a.long * r.skala
			end
		elseif not g.hit and g.time >= a.hit / g.rate + C.VIEW_DELAY then
			g.hit = true
			if a.kind then
				summon(d, r, a, g, forward, world)
			else
				strike(d, r, a, forward, players, world)
			end
		end
		if t >= a.finish and g.hit then
			g.attack = nil
			if a.behind then
				g.spin = a.pause
			end
			g.rest = a.rest[1] + math.random() * math.max(0, a.rest[2] - a.rest[1])
		end
		if a.dive and g.attack then
			local direction, speed = dig(d, r, a, g, id, t, target, dt, world)
			return direction, speed, forward
		end
		return Vector3.zero, 0, forward
	end

	local off
	g.yaw, off = turn(g.yaw, wanted, math.rad(C.TURN) * dt)
	g.rest -= dt
	local forward = Vector3.new(math.sin(g.yaw), 0, math.cos(g.yaw))
	if SPIN and table.find(C.ATTACKS, SPIN) and g.spin <= 0 and d.vy == 0 and not d.wspinaSie and math.abs(d.dol - world.ground(d.x, d.z)) <= 1 then
		g.behind = if isBehind(d, r, forward, players, world) then g.behind + dt else 0
		if g.behind >= SPIN.stay then
			g.attack, g.last, g.hit, g.behind = SPIN, SPIN, false, 0
			g.spun, g.cuts, g.shown = 0, {}, nil
			play(g, id, SPIN.clip, C.ATTACK_SPEED)
			return Vector3.zero, 0, forward
		end
	end
	if g.rest <= 0 and off <= math.rad(C.AIM) and d.vy == 0 and not d.wspinaSie then
		a = choose(d, r, g, target, distance, forward, world)
		if a then
			g.attack, g.last, g.hit = a, a, false
			g.spun, g.cuts, g.out = 0, {}, nil
			if a.dive then
				g.spare = world.exit(d, target.hrp.Position.X, target.hrp.Position.Z) -- if there is no place later
			end
			play(g, id, a.clip, C.ATTACK_SPEED)
			return Vector3.zero, 0, forward
		end
	end
	local side = distance - r.rozmiar / 2
	if r.predkosc <= 0 or side <= (if g.clip == "Crawl" then CLOSE else AWAY) and not d.wspinaSie then
		if g.clip ~= "Idle" then
			play(g, id, "Idle", 1)
		end
		return Vector3.zero, 0, forward
	end
	local rate = r.predkosc / (NATURAL * r.skala)
	if g.clip ~= "Crawl" or math.abs(rate - g.rate) > 0.001 then
		play(g, id, "Crawl", rate)
		return forward, 0, forward
	end
	-- exactly as far as the hand in the animation pulls him
	local way = Motion.crawled(g.time * rate) - Motion.crawled(math.max(0, g.time - dt) * rate)
	return forward, if dt > 0 then way * Config.SCALE * r.skala / dt else 0, forward
end

-- FREEZE MOBS: he stands
function Brain.hold(d: any, id: number)
	local g = d.king
	if g and g.clip ~= "Idle" then
		play(g, id, "Idle", 1)
	end
end

-- too far from everybody: SSS.Moby moves him evenly, so he just crawls on
function Brain.leave(d: any, r: any, id: number)
	local g = d.king
	d.king = nil
	if g.clip ~= "Crawl" then
		play(g, id, "Crawl", r.predkosc / (NATURAL * r.skala))
	end
end

function Brain.died(id: number)
	moves:FireAllClients(id, "Death", workspace:GetServerTimeNow(), 1)
end

return Brain
