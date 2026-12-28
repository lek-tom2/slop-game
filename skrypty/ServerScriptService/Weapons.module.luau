--!strict
-- ServerScriptService.Weapons: what the weapons do.
--   Scythe: one fast cut towards the nearest enemy, everyone in front of the player is hit.
--   Clock: opens among the enemies, its hand goes round once and cuts, then it is gone. Enemies take no notice of it.
--   Spear: stabs from the player through everyone in a line and comes back.
--   Shuriken: flies straight and hits one enemy; with a card it jumps on to the next ones.
--   Cards: a card flies straight and stops in the first enemy; with a card for it, it goes through more of them.
--   Flask: thrown into a crowd, breaks there and leaves a puddle of acid that hurts everyone inside again and again.
--   Revolver: always one gun; it turns to one enemy after another and shoots a bullet at each, the bullets jump on to the next ones.
--   Boomerang: flies out through everyone, spins in one place for a moment and comes back to its player through everyone.
-- More projectiles = more spears, shurikens, cards, flasks, bullets or boomerangs in one attack, each one at its own enemy or crowd.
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
	-- SSS.PlayerStats: what the scrolls and items of a player and the cards of this weapon give together
	level: (owner: any, weapon: string) -> number, -- how many cards of this weapon, 0 = the player does not have it
	cooldown: (owner: any, seconds: number, weapon: string) -> number,
	size: (owner: any, weapon: string) -> number, -- how many times bigger it is
	projectiles: (owner: any, weapon: string) -> number, -- additional ones, for a weapon that counts them
	hit: (owner: any, enemy: any, damage: number, weapon: string) -> (), -- damage as in Config, everything else is added there
	card: (owner: any, weapon: string, stat: string) -> number, -- for what only the cards of a weapon give
	playerAlive: (owner: any) -> boolean, -- what goes round a player is gone when he dies
	show: (look: { [string]: any }) -> (), -- tells the players to draw an attack
}

-- one attack, already with the upgrades
type Stats = {
	damage: number, -- as in Config, SSS.PlayerStats adds the upgrades to every hit
	size: number, -- 1 = as in Config
	speed: number, -- 1 = as in Config, together with everything that shortens the cooldown
	cooldown: number,
}

local Weapons = {}
Weapons.__index = Weapons
Weapons.Config = Config

local RETRY = 0.1 -- seconds; without a target a weapon does not wait for its whole cooldown
local MIN_COOLDOWN = 0.2 -- a weapon never attacks more often, whatever the player has
local MIN_CUT, MIN_TURN, MIN_STAB, MIN_ROUND = 0.08, 0.15, 0.06, 0.3 -- faster than that nobody could see the blade or the hand
local CUT_HEIGHT = 2.9 -- studs above the ground: here the blade passes through the enemies
local MAX_TILT = math.rad(40) -- a cut leans down or up at most this much
local BODY = 0.7 -- this part of the width of an enemy counts when a blade passes it
local HAND = 0.85 -- the hand of the clock reaches this part of its radius
local THROW_FROM = 2.2 -- studs from the middle of the player, here a shuriken or a card begins to fly
local FLY_HEIGHT = 3.2 -- studs above the ground, behind the enemy it was thrown at
local STEP, CLIMB, FALL = 4, 6, 3 -- the ground counts every STEP studs; what climbs more on one step is a wall, down it goes at most FALL
local TALL = 1.5 -- studs: so far above or below an enemy something still hits it
local FAN = math.rad(10) -- between two shurikens that have nobody of their own
local CROWDS = 24 -- places a flask is compared at, taken by chance; with more of them a big crowd would cost too much
local LOOK_AGAIN = 0.1 -- seconds; so often a puddle looks for enemies that have come into it
local INTO = 0.2 -- seconds: a flask breaks so far in front of running enemies that they run into the puddle, not out of it
local DEEP = 3 -- studs: the feet of an enemy this far above or below a puddle are not in it
local COMES, GOES = 0.13, 0.15 -- seconds: stones hurt so soon after they have begun to come, and until so long before their end
local GO_ON = 0.25 -- seconds: for a shorter break than that stones do not go away
local AHEAD = 1 -- radians: the first stone comes so far in front of the nearest enemy
local MAX_SPIN = 20 -- radians per second: faster than that nobody could see a stone
local SAME = 0.1 -- seconds: stones never hit the same enemy more often, however many there are
local GUN = Vector3.new(0, 1.2, 0) -- from the middle of the player to the height the bullets leave the gun at
local TAU = 2 * math.pi

function Weapons.new(world: World)
	return setmetatable({
		world = world,
		time = 0,
		attacks = {} :: { any }, -- the ones that are cutting right now
		owners = {} :: { [any]: any }, -- [player] = { ready = { [weapon] = time of the next attack }, side = 1 or -1 }
		random = Random.new(),
		thrown = 0, -- number of everything that has been thrown: the players know it under this number
		news = { bounces = {} :: { any }, stops = {} :: { number } }, -- about what flies, sent once per frame
	}, Weapons)
end

export type System = typeof(Weapons.new(nil :: any))

---------------------------------------------------------------- helpers
local function statsOf(self: System, owner: any, weapon: string, c: any): Stats
	local cooldown = math.max(MIN_COOLDOWN, self.world.cooldown(owner, c.cooldown, weapon))
	return { damage = c.damage, size = self.world.size(owner, weapon), speed = c.cooldown / cooldown, cooldown = cooldown }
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

-- everyone in range, in random order, and where it will be after so many seconds: they run towards the player
local function placesOf(self: System, from: Vector3, c: any, seconds: number): { any }
	local places = {}
	for _, enemy in self.world.enemiesInRadius(from, c.range) do
		local x, z = enemy.Position.X - from.X, enemy.Position.Z - from.Z
		local distance = math.sqrt(x * x + z * z)
		local left = 1 - math.min(0.8, c.lead * seconds / math.max(distance, 0.1))
		table.insert(places, { enemy = enemy, distance = distance, position = Vector3.new(from.X + x * left, 0, from.Z + z * left) })
	end
	self.random:Shuffle(places)
	return places
end

local function strike(self: System, attack: any, enemy: any)
	attack.hit[enemy] = true
	self.world.hit(attack.owner, enemy, attack.stats.damage, attack.weapon)
end

-- how many spears, clocks, shurikens or cards there are in one attack
local function countOf(self: System, shot: any): number
	local count = shot.config.count + self.world.projectiles(shot.owner, shot.weapon)
	return math.clamp(math.floor(count), 1, shot.config.maxCount)
end

-- Who the projectiles of one attack go at: each at its own enemy, the nearest ones first, but at nobody who stands in the way
-- of an earlier projectile, because that one hits him anyway. There can be fewer enemies than projectiles.
-- gaps = how much room beside an enemy a line needs; the smaller number is used only when somebody is still missing.
local function ownEnemies(self: System, from: Vector3, radius: number, count: number, gaps: { number }): { any }
	local list = {}
	for _, enemy in self.world.enemiesInRadius(from, radius) do
		local x, z = enemy.Position.X - from.X, enemy.Position.Z - from.Z
		local distance = math.sqrt(x * x + z * z)
		table.insert(list, {
			enemy = enemy, distance = distance, x = x, z = z, radius = math.min(enemy.Size.X, enemy.Size.Z) / 2,
			seen = nil :: boolean?, -- not hidden behind the ground
		})
	end
	table.sort(list, function(a, b)
		return a.distance < b.distance
	end)
	local own = {}
	for _, gap in gaps do
		for _, e in list do
			if #own >= count then
				break
			end
			local free = e.seen ~= false
			for _, o in own do
				local along, beside = (e.x * o.x + e.z * o.z) / o.distance, math.abs(e.x * o.z - e.z * o.x) / o.distance
				free = free and not (e == o or along > 0 and beside < e.radius * 0.8 + gap)
			end
			if free then
				e.seen = clearLine(self, from, e.enemy.Position)
				if e.seen then
					e.distance = math.max(e.distance, 0.1)
					table.insert(own, e)
				end
			end
		end
	end
	return own
end

-- Where the projectiles start and at what they go. When there are more of them than enemies, the rest goes at the same ones
-- again, beside the first ones: sides = how far from the middle of the player the first, second... one for an enemy starts.
local function besideEachOther(own: { any }, count: number, sides: { number }): { any }
	local result = {}
	for i = 1, count do
		local e = own[(i - 1) % #own + 1]
		local side = sides[(i - 1) // #own + 1] or 0
		local offset = Vector3.new(-e.z, 0, e.x) / e.distance * side
		result[i] = { offset = offset, target = e.enemy.Position + offset * 0.35 }
	end
	return result
end

-- The way of something that is thrown: from the player to the enemy, then on along the ground until it has flown far enough or
-- a wall is in its way.
local function flight(self: System, from: Vector3, target: Vector3, length: number): ({ Vector3 }, number)
	local x, z = target.X - from.X, target.Z - from.Z
	local distance = math.sqrt(x * x + z * z)
	if distance < 0.1 then
		x, z, distance = 0, 1, 1
	end
	local direction = Vector3.new(x / distance, 0, z / distance)
	local start = from + direction * math.min(THROW_FROM, distance / 2)
	local points = { start, target }
	local flown = distance - math.min(THROW_FROM, distance / 2)
	while flown < length do
		local step = math.min(STEP, length - flown)
		local p = points[#points] + direction * step
		local height = self.world.groundHeight(p.X, p.Z) + FLY_HEIGHT
		if height - p.Y > CLIMB then
			break
		end
		flown += step
		table.insert(points, Vector3.new(p.X, math.max(height, p.Y - FALL), p.Z))
	end
	return points, flown
end

-- everyone something that flies touches between two places of its way, in the order it comes to them
local function touched(self: System, a: Vector3, b: Vector3, width: number, hit: { [any]: boolean }): { any }
	local way = b - a
	local length = way.Magnitude
	local direction = if length > 0.001 then way / length else Vector3.zAxis
	local list = {}
	for _, enemy in self.world.enemiesInRadius((a + b) / 2, length / 2 + width) do
		if not hit[enemy] then
			local to = enemy.Position - a
			local radius = math.min(enemy.Size.X, enemy.Size.Z) / 2
			local along = to:Dot(direction)
			local beside = to - direction * along
			local side = math.sqrt(beside.X * beside.X + beside.Z * beside.Z)
			if along - radius * 0.55 <= length and along + radius * 0.55 >= 0
				and side < radius * 0.8 + width and math.abs(beside.Y) < enemy.Size.Y / 2 + TALL then
				table.insert(list, { enemy = enemy, along = along })
			end
		end
	end
	table.sort(list, function(p, q)
		return p.along < q.along
	end)
	return list
end

-- is it still there
local function alive(self: System, enemy: any): boolean
	return table.find(self.world.enemiesInRadius(enemy.Position, 0), enemy) ~= nil
end

-- the nearest enemy that something can jump or be shot at: nobody it has already hit, and if possible nobody that another one
-- of the same attack goes at
local function another(self: System, from: Vector3, radius: number, hit: { [any]: boolean }, together: { [any]: boolean }): any
	local best, bestDistance = nil, math.huge
	for _, enemy in self.world.enemiesInRadius(from, radius) do
		if not hit[enemy] then
			local distance = (enemy.Position - from).Magnitude + (if together[enemy] then 1000 else 0)
			if distance < bestDistance and clearLine(self, from, enemy.Position) then
				best, bestDistance = enemy, distance
			end
		end
	end
	return best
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

	local places = placesOf(self, from, c, c.openTime + turnTime / 2) -- in the middle of the turn

	-- The next clock opens where no other one is, if there is such a place, and rather not right next to the player.
	local chosen: { Vector3 } = {}
	local function choose(): Vector3?
		for _, apart in { 1.3, 0.65, 0 } do -- distance from the other clocks, in radiuses
			for _, far in { true, false } do
				for _, place in places do
					local fits = (place.distance >= c.nearest) == far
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
	for _ = 1, countOf(self, shot) do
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

-- several spears pass beside the player, not through him
function FIRE.Spear(self, shot)
	local c, stats = shot.config, shot.stats
	local from, reach, count = shot.root.Position, c.reach * stats.size, countOf(self, shot)
	local own = ownEnemies(self, from, reach, count, { 2.4, c.width * stats.size })
	if #own == 0 then
		return false
	end
	local time = math.max(MIN_STAB, c.stabTime / math.sqrt(stats.speed))
	local spears = {}
	for i, o in besideEachOther(own, count, if count > 1 then { 1.3, -1.3, 3.3, -3.3, 5.2 } else { 0 }) do
		local direction = cutDirection(self, from + o.offset, o.target, reach)
		spears[i] = { direction = direction, offset = o.offset }
		table.insert(self.attacks, {
			weapon = shot.weapon, owner = shot.owner, root = shot.root, stats = stats, age = 0, hit = {},
			offset = o.offset, flat = Vector3.new(direction.X, 0, direction.Z).Unit, reach = reach, width = c.width * stats.size, time = time,
		})
	end
	self.world.show({
		weapon = shot.weapon, owner = shot.owner, cooldown = stats.cooldown, reach = reach, time = time, spears = spears,
	})
	return true
end

-- a shuriken, a card or a bullet in the air
local function throw(self: System, shot: any, from: Vector3, target: Vector3, more: { [string]: any }): any
	local c, stats = shot.config, shot.stats
	local points, length = flight(self, from, target, c.flight)
	self.thrown = self.thrown % 65535 + 1
	local flying = {
		weapon = shot.weapon, owner = shot.owner, root = shot.root, stats = stats, age = 0, hit = {},
		id = self.thrown, points = points, length = length, flown = 0, at = points[1], speed = c.speed, width = c.width * stats.size,
	} :: any
	for key, value in more do
		flying[key] = value
	end
	table.insert(self.attacks, flying)
	return { id = flying.id, points = points }
end

function FIRE.Shuriken(self, shot)
	local c = shot.config
	local from = shot.root.Position
	local count = countOf(self, shot)
	local own = ownEnemies(self, from, c.range, count, { 1.6, c.width * shot.stats.size })
	if #own == 0 then
		return false
	end
	local thrown, together = {}, {} -- together = who the shurikens of this throw are jumping at now
	for i = 1, count do
		local target = own[math.min(i, #own)].enemy.Position
		if i > #own then -- more shurikens than enemies: a small fan around the nearest one
			local j = i - #own - 1
			local angle = (j // 2 + 1) * (if j % 2 == 0 then 1 else -1) * FAN
			target = from + CFrame.Angles(0, angle, 0):VectorToWorldSpace(own[1].enemy.Position - from)
		end
		thrown[i] = throw(self, shot, from, target, {
			left = c.bounces + self.world.card(shot.owner, shot.weapon, "bounces"), jump = c.jump, together = together,
		})
	end
	self.world.show({
		weapon = shot.weapon, owner = shot.owner, cooldown = shot.stats.cooldown, speed = c.speed, size = shot.stats.size, thrown = thrown,
	})
	return true
end

function FIRE.Cards(self, shot)
	local c, stats = shot.config, shot.stats
	local from = shot.root.Position
	local count = countOf(self, shot)
	local own = ownEnemies(self, from, c.range, count, { 1.6, c.width * stats.size })
	if #own == 0 then
		return false
	end
	local thrown = {}
	for i, o in besideEachOther(own, count, { 0, 1.8, -1.8, 3.4, -3.4 }) do
		thrown[i] = throw(self, shot, from + o.offset, o.target, { left = c.pierce + self.world.card(shot.owner, shot.weapon, "pierce") })
	end
	self.world.show({
		weapon = shot.weapon, owner = shot.owner, cooldown = stats.cooldown, speed = c.speed, size = stats.size, thrown = thrown,
	})
	return true
end

-- each flask goes at another crowd, the biggest one first
function FIRE.Flask(self, shot)
	local c, stats = shot.config, shot.stats
	local from = shot.root.Position
	local radius = c.radius * stats.size
	local places = placesOf(self, from, c, c.flightTime + INTO)
	local crowds = {}
	for i = 1, math.min(#places, CROWDS) do
		local place, around, sum = places[i], 0, Vector3.zero
		for _, other in places do
			if (other.position - place.position).Magnitude < radius * 0.95 then
				around += 1
				sum += other.position
			end
		end
		crowds[i] = { enemy = place.enemy, position = sum / around, worth = around - place.distance * 0.04 }
	end
	table.sort(crowds, function(a, b)
		return a.worth > b.worth
	end)

	local flasks, chosen = {}, {} :: { Vector3 }
	for i = 1, countOf(self, shot) do
		local place: Vector3?
		for _, crowd in crowds do
			local free = true
			for _, other in chosen do
				free = free and (crowd.position - other).Magnitude >= radius * 1.4
			end
			if free and clearLine(self, from, crowd.enemy.Position) then
				place = crowd.position
				break
			end
		end
		if not place then
			if #chosen == 0 then
				return false
			end
			-- more flasks than crowds: beside one of the others
			local angle = self.random:NextNumber(0, TAU)
			place = chosen[(i - 1) % #chosen + 1] + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
		end
		-- not under the feet of the player
		local away = (place :: Vector3) - Vector3.new(from.X, 0, from.Z)
		if away.Magnitude < c.nearest then
			place = Vector3.new(from.X, 0, from.Z) + (if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis) * c.nearest
		end
		chosen[i] = place :: Vector3
		local position, up = layOnGround(self, place :: Vector3, radius)
		local delay = (i - 1) * c.gap
		flasks[i] = { position = position, up = up, delay = delay }
		table.insert(self.attacks, {
			weapon = shot.weapon, owner = shot.owner, root = shot.root, stats = stats, age = -delay - c.flightTime, hit = {},
			position = position, up = up, radius = radius, time = c.duration, tick = c.tick, look = 0,
		})
	end
	self.world.show({
		weapon = shot.weapon, owner = shot.owner, cooldown = stats.cooldown,
		from = from, flasks = flasks, radius = radius, flightTime = c.flightTime, time = c.duration,
	})
	return true
end

-- One ring of stones goes on as long as the next attack begins before they are gone.
function FIRE.Boulders(self, shot)
	local c, stats, memory = shot.config, shot.stats, shot.memory
	local from = shot.root.Position
	local target = nearestEnemy(self, from, c.range)
	if not target then
		return false
	end
	local ring = memory.ring
	local goesOn = ring ~= nil and ring.root == shot.root and not ring.over
	if goesOn then
		for enemy, again in ring.hit do -- most of them have been dead for a long time
			if again <= self.time then
				ring.hit[enemy] = nil
			end
		end
	else
		ring = {
			weapon = shot.weapon, owner = shot.owner, root = shot.root, age = 0, moved = 0, hit = {}, over = false,
			angle = math.atan2(target.Position.Z - from.Z, target.Position.X - from.X) - AHEAD, -- of the first stone
		}
		memory.ring = ring
		table.insert(self.attacks, ring)
	end
	ring.stats, ring.count = stats, countOf(self, shot)
	ring.spin = math.min(MAX_SPIN, c.spin * stats.speed)
	ring.radius = c.radius * stats.size
	ring.orbit = c.orbit + ring.radius - c.radius
	ring.stays = stats.cooldown < c.duration + GO_ON -- the next attack follows without a break
	local time = if ring.stays then stats.cooldown else c.duration
	ring.ends = ring.age + time
	self.world.show({
		weapon = shot.weapon, owner = shot.owner, cooldown = stats.cooldown,
		goesOn = goesOn, stays = ring.stays, time = time, angle = ring.angle, spin = ring.spin, orbit = ring.orbit,
		count = ring.count, size = stats.size,
	})
	return true
end

-- The gun turns to its enemies once around, beginning with the nearest one, and not back and forth. When there are more bullets
-- than enemies, some get two. The bullets come out in UPDATE.Revolver.
function FIRE.Revolver(self, shot)
	local c, stats = shot.config, shot.stats
	local from = shot.root.Position + GUN
	local count = countOf(self, shot)
	local own = ownEnemies(self, from, c.range, count, { 1.6, c.width * stats.size })
	if #own == 0 then
		return false
	end
	local first = math.atan2(own[1].z, own[1].x)
	local list, together = {}, {} -- together = who the bullets of this attack go at now
	for i = 1, count do
		local e = own[(i - 1) % #own + 1]
		list[i] = { enemy = e.enemy, turn = (math.atan2(e.z, e.x) - first) % TAU }
		together[e.enemy] = true
	end
	table.sort(list, function(a, b)
		return a.turn < b.turn
	end)
	local targets, directions = {}, {}
	for i, e in list do
		targets[i], directions[i] = e.enemy, (e.enemy.Position - from).Unit
	end
	local draw = math.min(c.drawTime, stats.cooldown / 4)
	local gap = math.min(c.gap, (stats.cooldown - draw) / count) -- the last bullet is out before the next attack
	table.insert(self.attacks, {
		weapon = shot.weapon, owner = shot.owner, root = shot.root, stats = stats, age = 0, hit = {},
		config = c, targets = targets, together = together, draw = draw, gap = gap, shots = 0,
	})
	self.world.show({
		weapon = shot.weapon, owner = shot.owner, cooldown = stats.cooldown, directions = directions, draw = draw, gap = gap,
	})
	return true
end

function FIRE.Boomerang(self, shot)
	local c, stats = shot.config, shot.stats
	local from = shot.root.Position
	local radius, count = c.radius * stats.size, countOf(self, shot)
	local own = ownEnemies(self, from, c.range, count, { radius * 1.3, radius * 0.55, 0.3 })
	if #own == 0 then
		return false
	end
	local time = math.max(MIN_ROUND, c.flightTime / (1 + self.world.card(shot.owner, shot.weapon, "projectileSpeed")))
	local blades = {}
	for i, o in besideEachOther(own, count, { 0, 2.4, -2.4, 4.8, -4.8 }) do
		local points, length = flight(self, from + o.offset, o.target, c.reach - THROW_FROM)
		local ground, up = layOnGround(self, points[#points], radius) -- there it turns back
		blades[i] = { points = points, ground = ground, up = up }
		table.insert(self.attacks, {
			weapon = shot.weapon, owner = shot.owner, root = shot.root, stats = stats, age = 0, hit = {},
			points = points, length = length, at = points[1], radius = radius, time = time, back = false,
		})
	end
	self.world.show({
		weapon = shot.weapon, owner = shot.owner, cooldown = stats.cooldown, size = stats.size, time = time, blades = blades,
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

-- goes with the player like the scythe; an enemy is hit when the point has reached the middle of its body
function UPDATE.Spear(self, spear)
	local from = spear.root.Position
	local u = spear.age / spear.time
	local point = spear.reach * WeaponMotion.stab(u)
	local flat = spear.flat
	for _, enemy in self.world.enemiesInRadius(from, spear.reach) do
		if not spear.hit[enemy] then
			local to = enemy.Position - from - spear.offset
			local along, beside = to.X * flat.X + to.Z * flat.Z, math.abs(to.X * flat.Z - to.Z * flat.X)
			local radius = math.min(enemy.Size.X, enemy.Size.Z) / 2
			if along > 0 and along - radius * 0.6 <= point and beside < radius * 0.75 + spear.width and clearLine(self, from, enemy.Position) then
				strike(self, spear, enemy)
			end
		end
	end
	return u >= 1
end

-- moves something that flies; everyone it has touched since the last frame
local function fly(self: System, flying: any): { any }
	local before = flying.at
	flying.flown = math.min(flying.length, flying.speed * flying.age)
	flying.at = WeaponMotion.along(flying.points, flying.flown)
	return touched(self, before, flying.at, flying.width, flying.hit)
end

-- Tells the players where it has ended: its number and how many studs from its start; AT_GOAL = where its last jump ends.
-- At the end of its whole way nobody has to be told.
local AT_GOAL = -1
local function stop(self: System, flying: any, flown: number): boolean
	table.insert(self.news.stops, flying.id)
	table.insert(self.news.stops, math.round(flown * 10) / 10)
	return true
end

function UPDATE.Cards(self, card)
	local before = card.flown
	for _, t in fly(self, card) do
		strike(self, card, t.enemy)
		card.left -= 1
		if card.left < 0 then
			return stop(self, card, math.min(before + math.max(0, t.along), card.flown))
		end
	end
	return card.flown >= card.length
end

-- to the next enemy
local function jump(self: System, star: any): boolean
	local best = another(self, star.at, star.jump, star.hit, star.together)
	if not best then
		return false
	end
	local radius = math.min(best.Size.X, best.Size.Z) / 2
	star.goal, star.together[best] = best, true
	star.age = 0
	star.time = math.max(0.03, ((best.Position - star.at).Magnitude - radius * 0.5) / star.speed)
	table.insert(self.news.bounces, { star.id, star.at, best.Position, star.time })
	return true
end

-- hits one enemy and jumps on to the next ones
function UPDATE.Shuriken(self, star)
	local goal = star.goal
	if goal then -- in a jump
		if star.age < star.time then
			return false
		end
		star.at, star.together[goal] = goal.Position, nil
		if not alive(self, goal) then -- somebody else was faster: it looks for another one, that was no bounce
			star.hit[goal] = true
			return not jump(self, star) and stop(self, star, AT_GOAL)
		end
		strike(self, star, goal)
	else -- thrown, it has not hit anybody yet
		local before = star.flown
		local first = fly(self, star)[1]
		if not first then
			return star.flown >= star.length
		end
		strike(self, star, first.enemy)
		if star.target then -- the others may go at him now, if it was not him
			star.together[star.target] = nil
		end
		star.flown = math.min(before + math.max(0, first.along), star.flown)
		star.at = WeaponMotion.along(star.points, star.flown)
	end
	if star.left >= 1 and jump(self, star) then
		star.left -= 1
		return false
	end
	return stop(self, star, if goal then AT_GOAL else star.flown)
end

-- The puddle is there from age 0 on, before that the flask flies. hit = when the acid may hurt an enemy again.
function UPDATE.Flask(self, flask)
	local now = flask.look
	if flask.age >= now and now < flask.time then
		flask.look = now + LOOK_AGAIN
		local middle, up = flask.position, flask.up
		for _, enemy in self.world.enemiesInRadius(middle + up * CUT_HEIGHT, flask.radius) do
			local x, z = enemy.Position.X - middle.X, enemy.Position.Z - middle.Z
			local feet = enemy.Position.Y - enemy.Size.Y / 2 - (middle.Y - (up.X * x + up.Z * z) / up.Y) -- above the puddle
			if now >= (flask.hit[enemy] or 0) and math.abs(feet) < DEEP and math.sqrt(x * x + z * z) < flask.radius + enemy.Size.X / 2 * 0.3 then
				strike(self, flask, enemy)
				flask.hit[enemy] = now + flask.tick - 0.01
			end
		end
	end
	return flask.age >= flask.time
end

-- The stones are in even gaps on a circle around the player. hit = when the next one may hurt an enemy again.
function UPDATE.Boulders(self, ring)
	local world = self.world
	local before = ring.moved
	local turned = ring.spin * (ring.age - before)
	ring.moved = ring.age
	ring.angle += turned
	ring.over = ring.age >= ring.ends + (if ring.stays then GO_ON else 0) or not world.playerAlive(ring.owner)
	if ring.over or ring.age < COMES or before >= ring.ends - (if ring.stays then 0 else GOES) then
		return ring.over
	end
	local from, step = ring.root.Position, TAU / ring.count
	local here = world.groundHeight(from.X, from.Z) -- when he jumps, the stones stay on the ground
	local orbit = ring.orbit * WeaponMotion.spread(ring.age)
	for _, enemy in world.enemiesInRadius(Vector3.new(from.X, here + ring.radius, from.Z), orbit + ring.radius) do
		local again = ring.hit[enemy] or 0
		if self.time >= again then
			local x, z = enemy.Position.X - from.X, enemy.Position.Z - from.Z
			local distance = math.max(0.1, math.sqrt(x * x + z * z))
			local reach = ring.radius + math.min(enemy.Size.X, enemy.Size.Z) / 2 * 0.8
			local cosine = (orbit * orbit + distance * distance - reach * reach) / (2 * orbit * distance)
			if cosine < 1 then
				local half = math.acos(math.max(-1, cosine)) -- a stone touches the enemy from so far before him to so far behind him
				local past = (ring.angle - math.atan2(z, x) + half) % step -- so far the last stone has come since it began to touch him
				if past <= turned + 2 * half then
					local out = orbit / distance
					local floor = WeaponMotion.rolls(here, world.groundHeight(from.X + x * out, from.Z + z * out), orbit)
					if math.abs(enemy.Position.Y - floor - ring.radius) < enemy.Size.Y / 2 + ring.radius * 0.8 then
						strike(self, ring, enemy)
						-- a slow frame does not make the time to the next stone longer
						local touched = if past <= turned then self.time - past / ring.spin else math.max(again, self.time - turned / ring.spin)
						ring.hit[enemy] = math.max(self.time + SAME, touched + 0.95 * step / ring.spin)
					end
				end
			end
		end
	end
	return false
end

-- the gun, and in the air every one of its bullets
function UPDATE.Revolver(self, gun)
	if gun.points then
		return UPDATE.Shuriken(self, gun)
	elseif not self.world.playerAlive(gun.owner) then
		return true
	end
	while gun.shots < #gun.targets and gun.age >= gun.draw + gun.shots * gun.gap do
		gun.shots += 1
		local c, card = gun.config, self.world.card
		local from = gun.root.Position + GUN
		local target = gun.targets[gun.shots]
		if not alive(self, target) then
			target = another(self, from, c.range, {}, gun.together)
		end
		if target then
			gun.together[target] = true
			local speed = c.speed * (1 + card(gun.owner, gun.weapon, "projectileSpeed"))
			local bullet = throw(self, gun, from, target.Position, {
				left = c.bounces + card(gun.owner, gun.weapon, "bounces"), jump = c.jump, together = gun.together, target = target, speed = speed,
			})
			self.world.show({
				weapon = gun.weapon, owner = gun.owner, shot = gun.shots, speed = speed, size = gun.stats.size, thrown = { bullet },
			})
		end
	end
	return gun.shots == #gun.targets
end

-- moves something round and hits everyone it touches on the way there
local function sweep(self: System, round: any, to: Vector3)
	local from = round.at
	local way = to - from
	local length = math.sqrt(way.X * way.X + way.Z * way.Z)
	for _, enemy in self.world.enemiesInRadius((from + to) / 2, way.Magnitude / 2 + round.radius) do
		if not round.hit[enemy] then
			local p = enemy.Position - from
			local beside = p - way * math.clamp((p.X * way.X + p.Z * way.Z) / math.max(length * length, 0.01), 0, 1) -- from the nearest place
			local touches = round.radius + math.min(enemy.Size.X, enemy.Size.Z) / 2 * 0.8
			if beside.X * beside.X + beside.Z * beside.Z < touches * touches and math.abs(beside.Y) < enemy.Size.Y / 2 + TALL then
				strike(self, round, enemy)
			end
		end
	end
	round.at = to
end

-- it comes back to where its player is then
function UPDATE.Boomerang(self, blade)
	if not self.world.playerAlive(blade.owner) then
		return true
	end
	local home, u = blade.root.Position, blade.age / blade.time
	if u >= WeaponMotion.TURNS and not blade.back then
		sweep(self, blade, WeaponMotion.boomerang(blade.points, blade.length, home, WeaponMotion.TURNS)) -- a slow frame does not make its way shorter
		blade.back, blade.hit = true, {} -- on the way back it hits everybody again
	end
	sweep(self, blade, WeaponMotion.boomerang(blade.points, blade.length, home, math.min(u, 1)))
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
	local i, alive = 0, 0
	while i < #attacks do -- a gun adds its bullets on the way
		i += 1
		local attack = attacks[i]
		attack.age += dt
		-- the character is gone when its player left the game or began a new life
		if attack.root.Parent ~= nil and not UPDATE[attack.weapon](self, attack) then
			alive += 1
			attacks[alive] = attack
		end
	end
	for k = i, alive + 1, -1 do
		attacks[k] = nil
	end
	local news = self.news
	if #news.bounces > 0 or #news.stops > 0 then
		self.world.show({ weapon = "Flying", bounces = news.bounces, stops = news.stops })
		self.news = { bounces = {}, stops = {} }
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
