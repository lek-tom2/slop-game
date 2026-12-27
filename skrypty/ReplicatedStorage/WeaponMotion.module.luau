--!strict
-- ReplicatedStorage.WeaponMotion: how the weapons move. The server (SSS.Weapons) counts hits with it and the players
-- (StarterPlayerScripts.WeaponsView) draw with it, so an enemy is hit exactly when the blade is seen passing it.
-- cut, turn and stab take the part of the movement that is over (0-1) and return where the weapon is then.
local WeaponMotion = {}

-- which part of the time between from and to is over at x (0-1)
function WeaponMotion.part(x: number, from: number, to: number): number
	return math.clamp((x - from) / (to - from), 0, 1)
end

-- slow at the beginning and at the end
local function easeInOut(u: number): number
	return if u < 0.5 then 2 * u * u else 1 - (2 - 2 * u) ^ 2 / 2
end
WeaponMotion.easeInOut = easeInOut

-- blade of the scythe: from one end of the cut (0) to the other (1)
function WeaponMotion.cut(u: number): number
	u = math.clamp(u, 0, 1)
	return 0.3 * u + 0.7 * easeInOut(u)
end

-- hand of the clock: 1 = one whole turn
function WeaponMotion.turn(u: number): number
	u = math.clamp(u, 0, 1)
	return 0.6 * u + 0.4 * easeInOut(u)
end

-- point of the spear: 0 = in the middle of the player, 1 = at the end of its reach. It is already in front when a stab begins.
function WeaponMotion.stab(u: number): number
	u = math.clamp(u, 0, 1)
	return 0.25 + 0.75 * (0.45 * u + 0.55 * u * u)
end

-- Stones around the player come out of the ground within RISE seconds. spread: what part of the way from him to their circle is
-- behind them after x seconds.
WeaponMotion.RISE = 0.32
function WeaponMotion.spread(x: number): number
	return 1 - 0.45 * (1 - WeaponMotion.part(x, 0, WeaponMotion.RISE)) ^ 2
end

-- How high such a stone rolls. here, there = the floor under the player and under the stone, orbit = studs between them. On a
-- ramp it goes up and down; at a cliff it stays level, in the rock or in the air, because nobody near the player is up or down there.
function WeaponMotion.rolls(here: number, there: number, orbit: number): number
	return if math.abs(there - here) <= orbit * 0.9 then there else here
end

-- What flies goes along a few points (over a ramp it is not a straight line) with a steady speed. Returns the place this many
-- studs from the first point, and the direction there. The studs are counted on the ground, so a slope does not slow it down.
function WeaponMotion.along(points: { Vector3 }, distance: number): (Vector3, Vector3)
	for i = 1, #points - 1 do
		local way = points[i + 1] - points[i]
		local length = math.sqrt(way.X * way.X + way.Z * way.Z)
		if distance <= length or i == #points - 1 then
			return points[i] + way * math.min(1, distance / math.max(length, 0.01)), way.Unit
		end
		distance -= length
	end
	return points[1], -Vector3.zAxis
end

return WeaponMotion
