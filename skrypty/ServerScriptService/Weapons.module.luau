--!strict
-- ServerScriptService.Weapons: what the weapons do. In the game now: Scythe and Clock. The scythe is one fast cut towards
-- the nearest enemy, the clock opens among the enemies, its hand goes round once and cuts, then the clock is gone.
-- Enemies take no notice of the clock, they always go for the player.
-- Who has which weapon and what the upgrades give comes from SSS.PlayerStats, the numbers without upgrades are in Config
-- (child of this script). The players draw the weapons themselves (StarterPlayerScripts.WeaponsView).
-- The module requires neither Moby, Mapa nor PlayerStats, it gets their functions in Weapons.new, so it can be tested alone.
-- Time comes only from update(dt): when the game is paused it is enough not to call update and fire.
-- A new weapon needs: numbers in Config, FIRE and UPDATE here, a look in WeaponsView, a card in BalanceConfig.UPGRADES.
local RS = game:GetService("ReplicatedStorage")
local WeaponMotion = require(RS:WaitForChild("WeaponMotion")) :: any
local Config = require(script:WaitForChild("Config")) :: { [string]: any }

export type World = {
	enemiesInRadius: (position: Vector3, radius: number) -> { any }, -- Moby.wPromieniu: radius to the edge of an enemy
	groundHeight: (x: number, z: number) -> number, -- Mapa.wysokosc
	-- SSS.PlayerStats: what the cards, scrolls and items of a player give
	level: (owner: any, weapon: string) -> number, -- how many cards of this weapon, 0 = the player does not have it
	card: (owner: any, weapon: string, stat: string) -> number, -- sum of one stat from the cards of this weapon
	cooldown: (owner: any, seconds: number) -> number,
	projectiles: (owner: any) -> number, -- additional ones for every weapon that counts them
	hit: (owner: any, enemy: any, damage: number, crit: { critChance: number, critDamage: number }) -> (),
	show: (look: { [string]: any }) -> (), -- tells the players to draw an attack
}

-- one attack, already with the upgrades
type Stats = {
	damage: number,
	size: number, -- 1 = as in Config
	speed: number, -- 1 = as in Config, together with everything that shortens the cooldown
	cooldown: number,
	crit: { critChance: number, critDamage: number },
}

local Weapons = {}
Weapons.__index = Weapons
Weapons.Config = Config

local RETRY = 0.1 -- seconds; without a target a weapon does not wait for its whole cooldown
local MIN_COOLDOWN = 0.2 -- a weapon never attacks more often, whatever the player has
local MIN_CUT, MIN_TURN = 0.08, 0.15 -- faster than that nobody could see the blade or the hand
local CUT_HEIGHT = 2.9 -- studs above the ground: here the blade passes through the enemies
local MAX_TILT = math.rad(40) -- a cut leans down or up at most this much
local BODY = 0.7 -- this part of the width of an enemy counts when a blade passes it
local HAND = 0.85 -- the hand of the clock reaches this part of its radius
local TAU = 2 * math.pi

function Weapons.new(world: World)
	return setmetatable({
		world = world,
		time = 0,
		attacks = {} :: { any }, -- the ones that are cutting right now
		owners = {} :: { [any]: any }, -- [player] = { ready = { [weapon] = time of the next attack }, side = 1 or -1 }
		random = Random.new(),
	}, Weapons)
end

export type System = typeof(Weapons.new(nil :: any))

---------------------------------------------------------------- helpers
local function statsOf(self: System, owner: any, weapon: string, c: any): Stats
	local world = self.world
	local faster = math.max(0.1, 1 + world.card(owner, weapon, "attackSpeed"))
	local cooldown = math.max(MIN_COOLDOWN, world.cooldown(owner, c.cooldown / faster))
	return {
		damage = c.damage * math.max(0, 1 + world.card(owner, weapon, "damage")),
		size = math.max(0.1, 1 + world.card(owner, weapon, "size")),
		speed = c.cooldown / cooldown,
		cooldown = cooldown,
		crit = { critChance = world.card(owner, weapon, "critChance"), critDamage = world.card(owner, weapon, "critDamage") },
	}
end

-- no ground on the straight line from a to b
local function clearLine(self: System, a: Vector3, b: Vector3): boolean
	local n = math.ceil((b - a).Magnitude)
	for i = 1, n do
		local p = a:Lerp(b, i / n)
		if p.Y < self.world.groundHeight(p.X, p.Z) then
			return false
		end
	end
	return true
end

-- the nearest enemy that is not hidden behind the ground
local function nearestEnemy(self: System, from: Vector3, radius: number): any
	local list = {}
	for _, enemy in self.world.enemiesInRadius(from, radius) do
		table.insert(list, { enemy = enemy, distance = (enemy.Position - from).Magnitude })
	end
	table.sort(list, function(a, b)
		return a.distance < b.distance
	end)
	for _, e in list do
		if clearLine(self, from, e.enemy.Position) then
			return e.enemy
		end
	end
	return nil
end

-- half of the angle that the body of an enemy takes up when it is seen from this distance
local function halfAngle(enemy: any, distance: number): number
	local radius = math.min(enemy.Size.X, enemy.Size.Z) / 2 * BODY
	return math.asin(math.min(1, radius / math.max(distance, 0.1)))
end

-- Direction of a cut. Level on flat ground; it leans up or down a ramp, and down when the player is in the air, so that
-- far from the player the blade is where the enemies are.
local function cutDirection(self: System, from: Vector3, target: Vector3, reach: number): Vector3
	local x, z = target.X - from.X, target.Z - from.Z
	local distance = math.sqrt(x * x + z * z)
	if distance < 0.01 then
		x, z, distance = 0, 1, 1
	end
	local height = self.world.groundHeight(target.X, target.Z) + CUT_HEIGHT - from.Y
	local tilt = math.clamp(math.atan2(height, math.max(distance, reach * 0.75)), -MAX_TILT, MAX_TILT)
	return Vector3.new(x / distance * math.cos(tilt), math.sin(tilt), z / distance * math.cos(tilt))
end

-- How a flat disc has to lie on the ground around p: which way is up from it and how high its middle has to be, so that it
-- lies along a ramp and no bump covers it.
local function layOnGround(self: System, p: Vector3, radius: number): (Vector3, Vector3)
	local height = self.world.groundHeight
	local r = radius * 0.8
	local middle = height(p.X, p.Z)
	local points = {} -- on a circle, always two opposite ones together
	local slopeX, slopeZ, flat = 0, 0, true
	for i = 0, 3 do
		local x, z = math.cos(i * math.pi / 4), math.sin(i * math.pi / 4)
		local a, b = height(p.X + x * r, p.Z + z * r) - middle, height(p.X - x * r, p.Z - z * r) - middle
		if math.abs(a) > r or math.abs(b) > r then
			flat = false -- steeper than any ramp: the edge of a cliff
			break
		end
		local slope = (a - b) / (2 * r)
		slopeX += x * slope / 2
		slopeZ += z * slope / 2
		table.insert(points, { x * r, z * r, a })
		table.insert(points, { -x * r, -z * r, b })
	end
	if not flat then
		return Vector3.new(p.X, middle, p.Z), Vector3.yAxis
	end
	local lift = 0
	for _, q in points do
		lift = math.max(lift, q[3] - slopeX * q[1] - slopeZ * q[2])
	end
	return Vector3.new(p.X, middle + math.min(lift, radius * 0.3), p.Z), Vector3.new(-slopeX, 1, -slopeZ).Unit
end

local function strike(self: System, attack: any, enemy: any)
	attack.hit[enemy] = true
	self.world.hit(attack.owner, enemy, attack.stats.damage, attack.stats.crit)
end

---------------------------------------------------------------- the beginning of an attack; false = nobody to attack
-- shot = { weapon, owner, root, config, stats, memory }
local FIRE: { [string]: (self: System, shot: any) -> boolean } = {}

function FIRE.Scythe(self, shot)
	local c, stats = shot.config, shot.stats
	local from = shot.root.Position
	local reach = c.reach * stats.size
	local target = nearestEnemy(self, from, reach)
	if not target then
		return false
	end
	local direction = cutDirection(self, from, target.Position, reach)
	local time = math.max(MIN_CUT, c.cutTime / math.sqrt(stats.speed))
	local arc = math.rad(c.arc)
	shot.memory.side = -shot.memory.side
	table.insert(self.attacks, {
		weapon = shot.weapon, owner = shot.owner, root = shot.root, stats = stats, age = 0, hit = {},
		time = time, reach = reach, arc = arc, side = shot.memory.side, angle = math.atan2(direction.Z, direction.X),
	})
	self.world.show({
		weapon = shot.weapon, owner = shot.owner, cooldown = stats.cooldown,
		direction = direction, side = shot.memory.side, size = stats.size, time = time, arc = arc,
	})
	return true
end

function FIRE.Clock(self, shot)
	local c, stats = shot.config, shot.stats
	local from = shot.root.Position
	local radius = c.radius * stats.size
	local turnTime = math.max(MIN_TURN, c.turnTime / stats.speed)

	-- everyone in range, in random order, each where it will be in the middle of the turn
	local places = {}
	for _, enemy in self.world.enemiesInRadius(from, c.range) do
		local x, z = enemy.Position.X - from.X, enemy.Position.Z - from.Z
		local distance = math.sqrt(x * x + z * z)
		local left = 1 - math.min(0.8, c.lead * (c.openTime + turnTime / 2) / math.max(distance, 0.1))
		table.insert(places, {
			enemy = enemy, far = distance >= c.nearest, position = Vector3.new(from.X + x * left, 0, from.Z + z * left),
		})
	end
	self.random:Shuffle(places)

	-- The next clock opens where no other one is, if there is such a place, and rather not right next to the player.
	local chosen: { Vector3 } = {}
	local function choose(): Vector3?
		for _, apart in { 1.3, 0.65, 0 } do -- distance from the other clocks, in radiuses
			for _, far in { true, false } do
				for _, place in places do
					local fits = place.far == far
					for _, other in chosen do
						fits = fits and (place.position - other).Magnitude >= radius * apart
					end
					if fits then
						if place.hidden == nil then
							place.hidden = not clearLine(self, from, place.enemy.Position)
						end
						if not place.hidden then
							local angle, shift = self.random:NextNumber(0, TAU), if apart == 0 and #chosen > 0 then radius * 0.35 else 0
							return place.position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * shift
						end
					end
				end
			end
		end
		return nil
	end

	local clocks = {}
	local count = c.count + self.world.card(shot.owner, shot.weapon, "projectiles") + self.world.projectiles(shot.owner)
	for _ = 1, math.clamp(math.floor(count), 1, c.maxCount) do
		local place = choose()
		if not place then
			return false -- there is nobody, and then not even the first clock has a place
		end
		table.insert(chosen, place)
		local position, up = layOnGround(self, place, radius)
		-- twelve o'clock points away from the player
		local away = Vector3.new(place.X - from.X, 0, place.Z - from.Z)
		away = if away.Magnitude > 0.1 then away.Unit else -Vector3.zAxis
		local north = (away - up * away:Dot(up)).Unit
		table.insert(clocks, { position = position, up = up, north = north })
		table.insert(self.attacks, {
			weapon = shot.weapon, owner = shot.owner, root = shot.root, stats = stats, age = 0, hit = {},
			position = position, middle = position + up * CUT_HEIGHT, north = north, right = north:Cross(up),
			reach = radius * HAND, openTime = c.openTime, time = turnTime, turned = 0,
		})
	end
	self.world.show({
		weapon = shot.weapon, owner = shot.owner, cooldown = stats.cooldown,
		clocks = clocks, radius = radius, openTime = c.openTime, time = turnTime,
	})
	return true
end

---------------------------------------------------------------- every frame of an attack; true = it is over
local UPDATE: { [string]: (self: System, attack: any) -> boolean } = {}

-- the blade goes with the player; an enemy is hit when it has passed the middle of its body
function UPDATE.Scythe(self, cut)
	local from = cut.root.Position
	local done = WeaponMotion.cut(cut.age / cut.time) * cut.arc
	for _, enemy in self.world.enemiesInRadius(from, cut.reach) do
		if not cut.hit[enemy] then
			local x, z = enemy.Position.X - from.X, enemy.Position.Z - from.Z
			local angle = (math.atan2(z, x) - cut.angle + math.pi) % TAU - math.pi -- 0 = in front, in the direction of the cut
			local inside = math.abs(angle) <= cut.arc / 2 + halfAngle(enemy, math.sqrt(x * x + z * z))
			local passed = cut.arc / 2 - cut.side * angle <= done or cut.age >= cut.time
			if inside and passed and clearLine(self, from, enemy.Position) then
				strike(self, cut, enemy)
			end
		end
	end
	return cut.age >= cut.time
end

function UPDATE.Clock(self, clock)
	local u = (clock.age - clock.openTime) / clock.time
	if u <= 0 then
		return false
	end
	local turned = WeaponMotion.turn(u) * TAU
	for _, enemy in self.world.enemiesInRadius(clock.middle, clock.reach) do
		if not clock.hit[enemy] then
			local to = enemy.Position - clock.position
			local x, z = to:Dot(clock.right), to:Dot(clock.north)
			local distance = math.sqrt(x * x + z * z)
			local angle, half = math.atan2(x, z) % TAU, halfAngle(enemy, distance) -- 0 = twelve o'clock
			if distance < 1.5 or (turned >= angle - half and clock.turned <= angle + half) then
				strike(self, clock, enemy)
			end
		end
	end
	clock.turned = turned
	return u >= 1
end

---------------------------------------------------------------- for SSS.Ataki
-- Starts every attack whose time has come. Call once per frame for each living player who may attack.
-- root = HumanoidRootPart of the player.
function Weapons.fire(self: System, owner: any, root: any)
	local memory = self.owners[owner]
	if not memory then
		memory = { ready = {}, side = 1 }
		self.owners[owner] = memory
	end
	for weapon, c in Config do
		if self.time >= (memory.ready[weapon] or 0) and self.world.level(owner, weapon) > 0 then
			local stats = statsOf(self, owner, weapon, c)
			local shot = { weapon = weapon, owner = owner, root = root, config = c, stats = stats, memory = memory }
			memory.ready[weapon] = self.time + (if FIRE[weapon](self, shot) then stats.cooldown else RETRY)
		end
	end
end

-- Moves everything that is cutting now. Call once per frame, but not during a pause.
function Weapons.update(self: System, dt: number)
	self.time += dt
	local attacks = self.attacks
	local count, alive = #attacks, 0
	for i = 1, count do
		local attack = attacks[i]
		attack.age += dt
		-- the character is gone when its player left the game or began a new life
		if attack.root.Parent ~= nil and not UPDATE[attack.weapon](self, attack) then
			alive += 1
			attacks[alive] = attack
		end
	end
	for i = count, alive + 1, -1 do
		attacks[i] = nil
	end
end

-- Forgets everything about a player (a new run, or the player left).
function Weapons.clear(self: System, owner: any)
	self.owners[owner] = nil
	local attacks = self.attacks
	for i = #attacks, 1, -1 do
		if attacks[i].owner == owner then
			table.remove(attacks, i)
		end
	end
end

return Weapons
