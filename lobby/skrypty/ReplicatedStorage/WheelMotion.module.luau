--!strict
-- ReplicatedStorage.WheelMotion (place "Lobby"): the arithmetic of the wheel. Prize 1 is at the top when the angle is 0, the next
-- ones follow clockwise, and a bigger angle turns the wheel counterclockwise as seen by the player.
local WheelMotion = {}

local FULL = 2 * math.pi

-- which prize is under the pointer at the top
function WheelMotion.prizeAt(angle: number, count: number): number
	return math.floor((angle / FULL * count + 0.5) % count) + 1
end

-- where a spin from this angle has to end, so that the prize is under the pointer; offset -1..1 = from one edge of its field to the other
function WheelMotion.target(from: number, prize: number, count: number, turns: number, offset: number): number
	local field = FULL / count
	local goal = (prize - 1) * field + math.clamp(offset, -1, 1) * field * 0.42 -- never on the line between two
	return from + (goal - from) % FULL + turns * FULL
end

-- fast at first, then slower and slower; t = 0..1
function WheelMotion.angle(from: number, to: number, t: number): number
	return from + (to - from) * (1 - (1 - math.clamp(t, 0, 1)) ^ 3)
end

-- the prize for a random number 0..1
function WheelMotion.roll(prizes: { { gems: number, chance: number } }, random: number): number
	local all = 0
	for _, prize in prizes do
		all += prize.chance
	end
	local left = random * all
	for i, prize in prizes do
		left -= prize.chance
		if left < 0 then
			return i
		end
	end
	return #prizes
end

return WheelMotion
