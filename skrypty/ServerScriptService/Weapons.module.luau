--!strict
-- ServerScriptService.Weapons: what the new weapons do. Ataki decides who has which weapon and when it fires.
-- In the game now: Spear, Boomerang, OrbitStones and AcidFlask (WEAPONS_IN_GAME in Ataki). The other six only have
-- their logic here: before one goes into the game, it needs a look in StarterPlayerScripts.WeaponsView.
-- The module does not require Moby or Mapa, it gets their functions in Weapons.new. Time comes only from update(dt),
-- so when the game is paused it is enough not to call update.
local Config = require(script:WaitForChild("Config")) :: { [string]: any }

export type World = {
	enemiesInRadius: (position: Vector3, radius: number) -> { any }, -- Moby.wPromieniu
	damage: (enemy: any, amount: number, owner: any) -> any, -- Moby.obrazenia
	groundHeight: (x: number, z: number) -> number, -- Mapa.wysokosc
	-- drawing on the players' side: show = object id appears or changes, look = what WeaponsView needs to draw it
	show: (id: number, look: { [string]: any }) -> (),
	hide: (id: number) -> (),
}

local Weapons = {}
Weapons.__index = Weapons
Weapons.Config = Config

local HAND = 1.5 -- weapons start this much below HumanoidRootPart, same as Bolt, and at least this high above the ground
local MAX_STEP = 1 -- studs between two hit checks, so fast shots don't skip enemies or thin ground
local MAX_CLIMB = 4 -- spinning stones go up and down a ramp by at most this; a bigger step is a cliff (as in WeaponsView)

-- objects = everything that lives longer than one frame: shots, stones, mines, puddles, meteors, turrets
function Weapons.new(world: World)
	return setmetatable({ world = world, objects = {} :: { any }, lastId = 0 }, Weapons)
end

export type System = typeof(Weapons.new(nil :: any))

---------------------------------------------------------------- helpers
local function at(value: any, level: number): number
	return if type(value) == "table" then value[math.clamp(level, 1, #value)] else value
end

local function direction(from: Vector3, to: Vector3): Vector3
	local d = to - from
	return if d.Magnitude > 0.01 then d.Unit else Vector3.new(0, 0, 1)
end

local function underground(self: System, p: Vector3): boolean
	return p.Y < self.world.groundHeight(p.X, p.Z)
end

local function onGround(self: System, p: Vector3): Vector3
	return Vector3.new(p.X, self.world.groundHeight(p.X, p.Z), p.Z)
end

-- where the weapons of a character start and come back to; the HumanoidRootPart of a small avatar is close to the ground
local function hand(self: System, root: any): Vector3
	local p = root.Position
	return Vector3.new(p.X, math.max(p.Y - HAND, self.world.groundHeight(p.X, p.Z) + HAND), p.Z)
end

local function clearShot(self: System, a: Vector3, b: Vector3): boolean
	local n = math.ceil((b - a).Magnitude)
	for i = 1, n do
		if underground(self, a:Lerp(b, i / n)) then
			return false
		end
	end
	return true
end

type Candidate = { enemy: any, distance: number }

-- up to count enemies that can be hit from start, nearest (or farthest) first; skip = enemies to leave out
local function findTargets(self: System, start: Vector3, range: number, count: number, farthest: boolean?, skip: { [any]: boolean }?): { any }
	local list: { Candidate } = {}
	for _, enemy in self.world.enemiesInRadius(start, range) do
		if not (skip and skip[enemy]) then
			table.insert(list, { enemy = enemy, distance = (enemy.Position - start).Magnitude })
		end
	end
	table.sort(list, function(a: Candidate, b: Candidate)
		if farthest then
			return a.distance > b.distance
		end
		return a.distance < b.distance
	end)
	local result = {}
	for _, e in list do
		if #result >= count then
			break
		end
		if clearShot(self, start, e.enemy.Position) then
			table.insert(result, e.enemy)
		end
	end
	return result
end

-- Direction for shots that fly on behind the first enemy. Aiming at the middle of a near, low enemy would send them
-- into the ground right behind it, so they keep their height above the ground when the enemy is hit that way too.
local function levelDirection(self: System, start: Vector3, target: Vector3, radius: number): Vector3
	local height = math.clamp(start.Y - self.world.groundHeight(start.X, start.Z), 1, 2.5)
	local level = onGround(self, target) + Vector3.new(0, height, 0)
	if math.abs(target.Y - level.Y) <= radius + 1 and clearShot(self, start, level) then
		return direction(start, level)
	end
	return direction(start, target) -- an enemy high above the ground, for example on top of others
end

local function damageArea(self: System, object: any, radius: number)
	for _, enemy in self.world.enemiesInRadius(object.position, radius) do
		self.world.damage(enemy, object.damage, object.owner)
	end
end

local function add(self: System, shot: any, object: any): any
	self.lastId += 1
	object.id = self.lastId
	object.weapon = shot.weapon
	object.owner = shot.owner
	object.root = shot.root
	object.damage = shot.damage
	object.age = 0
	table.insert(self.objects, object)
	return object
end

local function show(self: System, object: any, look: { [string]: any })
	look.weapon = object.weapon
	look.owner = object.owner
	object.shown = true
	self.world.show(object.id, look)
end

-- which way is up from the ground at p, so that a puddle lies flat on a ramp too
local function groundUp(self: System, p: Vector3): Vector3
	local h = self.world.groundHeight
	local up = Vector3.new(h(p.X - 1, p.Z) - h(p.X + 1, p.Z), 2, h(p.X, p.Z - 1) - h(p.X, p.Z + 1)).Unit
	return if up.Y > 0.75 then up else Vector3.new(0, 1, 0) -- steeper than any ramp: the edge of a cliff
end

-- makes room for one more object of this kind: the oldest one disappears
local function limitActive(self: System, owner: any, kind: string, max: number)
	local active = {}
	for _, object in self.objects do
		if object.kind == kind and object.owner == owner and not object.dead then
			table.insert(active, object)
		end
	end
	for i = 1, #active - max + 1 do
		active[i].dead = true
	end
end

local function addShot(self: System, shot: any, start: Vector3, dir: Vector3, c: any, pierce: number)
	local object = add(self, shot, {
		kind = "Shot", position = start, direction = dir, speed = c.speed, radius = c.radius,
		travelLeft = c.range, pierceLeft = pierce, hit = {},
	})
	show(self, object, { position = start, direction = dir, speed = c.speed })
end

---------------------------------------------------------------- firing: returns false when there is nothing to shoot at
-- shot = { weapon, owner, root, damage, level, start, extra }
local FIRE: { [string]: (self: System, shot: any, c: any) -> boolean } = {}

function FIRE.Boomerang(self, shot, c)
	local targets = findTargets(self, shot.start, c.range, at(c.count, shot.level) + shot.extra)
	for _, target in targets do
		local dir = levelDirection(self, shot.start, target.Position, c.radius)
		local boomerang = add(self, shot, {
			kind = "Boomerang", position = shot.start, direction = dir,
			speed = c.speed, radius = c.radius, travelLeft = c.range, returning = false, hit = {},
		})
		show(self, boomerang, { position = shot.start, direction = dir, speed = c.speed })
	end
	return #targets > 0
end

function FIRE.Spear(self, shot, c)
	local targets = findTargets(self, shot.start, c.range, 1 + shot.extra)
	for _, target in targets do
		addShot(self, shot, shot.start, levelDirection(self, shot.start, target.Position, c.radius), c, at(c.pierce, shot.level))
	end
	return #targets > 0
end

function FIRE.ScatterShot(self, shot, c)
	local target = findTargets(self, shot.start, c.range, 1)[1]
	if not target then
		return false
	end
	local d = levelDirection(self, shot.start, target.Position, c.radius)
	local count = at(c.count, shot.level)
	for i = 1, count do
		local angle = ((i - 1) / (count - 1) - 0.5) * c.spread
		local cos, sin = math.cos(angle), math.sin(angle)
		addShot(self, shot, shot.start, Vector3.new(d.X * cos - d.Z * sin, d.Y, d.X * sin + d.Z * cos), c, 1)
	end
	return true
end

function FIRE.Seeker(self, shot, c)
	local targets = findTargets(self, shot.start, c.range, at(c.count, shot.level), true)
	for _, target in targets do
		add(self, shot, {
			kind = "Seeker", position = shot.start, direction = direction(shot.start, target.Position), target = target,
			speed = c.speed, radius = c.radius, travelLeft = c.maxTravel, retargetRange = c.retargetRange,
		})
	end
	return #targets > 0
end

function FIRE.SparkChain(self, shot, c)
	local from, range, damage = shot.start, c.range, shot.damage
	local hit = {}
	for i = 1, at(c.targets, shot.level) do
		local target = findTargets(self, from, range, 1, false, hit)[1]
		if not target then
			return i > 1
		end
		hit[target] = true
		from, range = target.Position, c.jumpRange
		self.world.damage(target, damage, shot.owner)
		damage *= c.falloff
	end
	return true
end

function FIRE.OrbitStones(self, shot, c)
	local orbit: any = nil
	for _, object in self.objects do
		if object.kind == "Orbit" and object.owner == shot.owner and object.root == shot.root and not object.dead then
			orbit = object
		end
	end
	if orbit ~= nil then
		-- still spinning (short cooldown): extend it instead of adding a second ring
		for enemy, time in orbit.nextHit do
			if time <= orbit.age then
				orbit.nextHit[enemy] = nil
			end
		end
		orbit.damage = shot.damage
	else
		orbit = add(self, shot, { kind = "Orbit", angle = 0, nextHit = {}, positions = {} })
	end
	orbit.config = c
	orbit.count = at(c.count, shot.level)
	orbit.endsAt = orbit.age + c.duration
	show(self, orbit, { count = orbit.count, radius = c.orbitRadius, spin = c.spin })
	return true
end

function FIRE.SpikeMine(self, shot, c)
	limitActive(self, shot.owner, "Mine", c.maxActive)
	add(self, shot, {
		kind = "Mine", position = onGround(self, shot.root.Position), armTime = c.armTime, lifetime = c.lifetime,
		triggerRadius = c.triggerRadius, blastRadius = at(c.blastRadius, shot.level),
	})
	return true
end

function FIRE.AcidFlask(self, shot, c)
	local targets = findTargets(self, shot.start, c.range, 1 + shot.extra)
	for _, target in targets do
		local place, radius = onGround(self, target.Position), at(c.radius, shot.level)
		local acid = add(self, shot, {
			kind = "Acid", position = place, radius = radius,
			nextTick = c.flightTime, tick = c.tick, ticksLeft = math.round(c.duration / c.tick),
		})
		show(self, acid, { from = shot.start, position = place, up = groundUp(self, place), flightTime = c.flightTime, radius = radius })
	end
	return #targets > 0
end

function FIRE.Meteor(self, shot, c)
	local enemies = self.world.enemiesInRadius(shot.root.Position, c.range)
	local radius = at(c.radius, shot.level)
	local best, bestCount = nil, 0
	-- checks at most c.samples enemies spread evenly over the list, not all 250
	for i = 1, #enemies, math.max(1, math.ceil(#enemies / c.samples)) do
		local place = onGround(self, enemies[i].Position)
		local count = #self.world.enemiesInRadius(place, radius)
		if count > bestCount then
			best, bestCount = place, count
		end
	end
	if not best then
		return false
	end
	add(self, shot, { kind = "Meteor", position = best, radius = radius, fallTime = c.fallTime })
	return true
end

function FIRE.Turret(self, shot, c)
	limitActive(self, shot.owner, "Turret", c.maxActive)
	add(self, shot, {
		kind = "Turret", position = onGround(self, shot.root.Position) + Vector3.new(0, 2, 0), config = c,
		nextShot = 0, shotEvery = at(c.shotEvery, shot.level), duration = c.duration,
	})
	return true
end

---------------------------------------------------------------- what living objects do every frame
-- moves the object in small steps; onStep(object) returns true to stop. Returns true when it ran into the ground,
-- the object then stays at its last place above the ground.
local function travel(self: System, object: any, dt: number, onStep: (any) -> boolean): boolean
	local left = math.min(object.speed * dt, object.travelLeft)
	object.travelLeft -= left
	while left > 0 do
		local step = math.min(left, MAX_STEP)
		left -= step
		local position = object.position + object.direction * step
		if underground(self, position) then
			return true
		end
		object.position = position
		if onStep(object) then
			return false
		end
	end
	return false
end

local function hitNew(self: System, object: any): boolean
	for _, enemy in self.world.enemiesInRadius(object.position, object.radius) do
		if not object.hit[enemy] then
			object.hit[enemy] = true
			self.world.damage(enemy, object.damage, object.owner)
			if object.pierceLeft then
				object.pierceLeft -= 1
				if object.pierceLeft <= 0 then
					object.dead = true
					return true
				end
			end
		end
	end
	return false
end

local UPDATE: { [string]: (self: System, object: any, dt: number) -> () } = {}

function UPDATE.Shot(self, shot, dt)
	local grounded = travel(self, shot, dt, function(o)
		return hitNew(self, o)
	end)
	if grounded or shot.travelLeft <= 0 then
		shot.dead = true
	end
end

function UPDATE.Boomerang(self, b, dt)
	local home = hand(self, b.root)
	if b.returning then
		b.direction = direction(b.position, home)
	end
	local grounded = travel(self, b, dt, function(o)
		hitNew(self, o)
		if o.returning and (home - o.position).Magnitude <= 2 then
			o.dead = true
		end
		return o.dead == true
	end)
	if grounded or b.travelLeft <= 0 then
		if b.returning then
			b.dead = true
		else
			b.returning = true
			b.hit = {} -- the same enemies can be hit again on the way back
			b.travelLeft = 150 -- enough to catch a running player, but never endless
			show(self, b, { speed = b.speed, back = true })
		end
	end
end

function UPDATE.Seeker(self, s, dt)
	if s.target.Parent == nil then
		s.target = findTargets(self, s.position, s.retargetRange, 1)[1]
		if not s.target then
			s.dead = true -- nobody left to hunt
			return
		end
	end
	local target = s.target
	s.direction = direction(s.position, target.Position)
	local grounded = travel(self, s, dt, function(o)
		-- flies past other enemies, hits only its target
		if table.find(self.world.enemiesInRadius(o.position, o.radius), target) then
			self.world.damage(target, o.damage, o.owner)
			o.dead = true
		end
		return o.dead == true
	end)
	if grounded or s.travelLeft <= 0 then
		s.dead = true
	end
end

function UPDATE.Orbit(self, orbit, dt)
	if orbit.age >= orbit.endsAt then
		orbit.dead = true
		return
	end
	local c = orbit.config
	orbit.angle += c.spin * dt
	table.clear(orbit.positions)
	local center = hand(self, orbit.root)
	local ground = self.world.groundHeight(center.X, center.Z)
	for i = 1, orbit.count do
		local angle = orbit.angle + i / orbit.count * 2 * math.pi
		local position = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * c.orbitRadius
		local climb = self.world.groundHeight(position.X, position.Z) - ground
		if math.abs(climb) <= MAX_CLIMB then
			position += Vector3.new(0, climb, 0)
		end
		orbit.positions[i] = position
		if not underground(self, position) then
			for _, enemy in self.world.enemiesInRadius(position, c.stoneRadius) do
				if orbit.age >= (orbit.nextHit[enemy] or 0) then
					orbit.nextHit[enemy] = orbit.age + c.hitEvery
					self.world.damage(enemy, orbit.damage, orbit.owner)
				end
			end
		end
	end
end

function UPDATE.Mine(self, mine)
	if mine.age >= mine.lifetime then
		mine.dead = true
	elseif mine.age >= mine.armTime and #self.world.enemiesInRadius(mine.position, mine.triggerRadius) > 0 then
		mine.dead = true
		damageArea(self, mine, mine.blastRadius)
	end
end

function UPDATE.Acid(self, acid)
	while acid.ticksLeft > 0 and acid.age >= acid.nextTick do
		acid.nextTick += acid.tick
		acid.ticksLeft -= 1
		damageArea(self, acid, acid.radius)
	end
	acid.dead = acid.ticksLeft <= 0
end

function UPDATE.Meteor(self, meteor)
	if meteor.age >= meteor.fallTime then
		meteor.dead = true
		damageArea(self, meteor, meteor.radius)
	end
end

function UPDATE.Turret(self, turret)
	if turret.age >= turret.duration then
		turret.dead = true
	elseif turret.age >= turret.nextShot then
		local c = turret.config
		local target = findTargets(self, turret.position, c.range, 1)[1]
		if target then
			turret.nextShot = turret.age + turret.shotEvery
			addShot(self, turret, turret.position, direction(turret.position, target.Position), c, 1)
		else
			turret.nextShot = turret.age + 0.2 -- nobody around: look again soon, but not every frame
		end
	end
end

---------------------------------------------------------------- for other scripts
-- One attack. root = HumanoidRootPart of the owner; damage already includes level and items (statBroni in Ataki);
-- extra = additional spears, boomerangs or flasks (the Quiver item).
-- Returns false when there was no target, so the caller can try again without waiting for the whole cooldown.
function Weapons.fire(self: System, id: string, owner: any, root: any, damage: number, level: number, extra: number?): boolean
	local c = Config[id]
	assert(c, "Weapons: unknown weapon " .. tostring(id))
	return FIRE[id](self, {
		weapon = id, owner = owner, root = root, damage = damage, level = level, start = hand(self, root), extra = extra or 0,
	}, c)
end

-- Call once per frame, but not during a pause.
function Weapons.update(self: System, dt: number)
	for i = 1, #self.objects do -- shots added by turrets in this frame wait for the next one
		local object = self.objects[i]
		if not object.dead then
			if object.root.Parent == nil then
				object.dead = true -- the owner's character is gone (left the game or respawned)
			else
				object.age += dt
				UPDATE[object.kind](self, object, dt)
			end
		end
	end
	local alive = 0
	local count = #self.objects
	for i = 1, count do
		local object = self.objects[i]
		if not object.dead then
			alive += 1
			self.objects[alive] = object
		elseif object.shown then
			self.world.hide(object.id)
		end
	end
	for i = count, alive + 1, -1 do
		self.objects[i] = nil
	end
end

-- Removes everything that belongs to the player (new run).
function Weapons.clear(self: System, owner: any)
	for _, object in self.objects do
		if object.owner == owner then
			object.dead = true
		end
	end
end

return Weapons
