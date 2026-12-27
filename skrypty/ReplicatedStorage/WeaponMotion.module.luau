--!strict
-- ReplicatedStorage.WeaponMotion: how the weapons move. The server (SSS.Weapons) counts hits with it and the players
-- (StarterPlayerScripts.WeaponsView) draw with it, so an enemy is hit exactly when the blade is seen passing it.
-- Every function takes the part of the movement that is over (0-1) and returns the part of the way that is done (0-1).
local WeaponMotion = {}

local function easeInOut(u: number): number
	return if u < 0.5 then 2 * u * u else 1 - (2 - 2 * u) ^ 2 / 2
end

-- blade of the scythe: from one end of the cut to the other
function WeaponMotion.cut(u: number): number
	u = math.clamp(u, 0, 1)
	return 0.3 * u + 0.7 * easeInOut(u)
end

-- hand of the clock: one whole turn
function WeaponMotion.turn(u: number): number
	u = math.clamp(u, 0, 1)
	return 0.6 * u + 0.4 * easeInOut(u)
end

return WeaponMotion
