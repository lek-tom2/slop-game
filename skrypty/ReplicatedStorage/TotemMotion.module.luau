--!strict
-- ReplicatedStorage.TotemMotion: the rune obelisk of SSS.BossTotems: its measures, its sound and how it moves after the click.
-- Only counting, nothing here touches the game: StarterPlayerScripts.BossTotemsView draws it. Seconds count from the click,
-- distances are in studs from the ground under the totem.
local M = {}

M.SOUND_ID = "" -- number of the sound that starts with the click; empty = silence (the owner has not chosen yet)
M.VOLUME = 0.5

M.SIZE = Vector3.new(2.8, 10, 2.3) -- the invisible box that stops players; it does not move with the stones
M.BASE = 2.7 -- radius of the round base, 1 stud high, that players stand on
M.BUTTON = 5 -- studs from the ground to the button

M.LEVELS = { 1, 4, 6.35, 8.35 } -- the ground of the three segments and of the tip
M.LIGHTS = { 0.35, 0.65, 0.95 } -- the runes of the segments light up
M.STONE_LIGHTS = { 0.05, 0.13, 0.21, 0.29 } -- and those of the small stones
M.BLAST = 1.35
M.DONE = 2.1 -- from here it only floats
M.CALM = 3.2 -- and here the last effect is over

local LIFTS = { 0.45, 0.9, 1.5, 2.15 }
local TWISTS = { 0, 0.18, -0.2, 0 } -- how the segments stay turned, radians
local STONE_RADIUS, STONE_LOW, STONE_HIGH = 2.75, 0.9, 4.6

local function part(t: number, from: number, long: number): number -- 0 before, 1 after
	return math.clamp((t - from) / long, 0, 1)
end
local function out(u: number): number
	return 1 - (1 - u) ^ 3
end
local function backOut(u: number): number -- goes a little too far and comes back
	local c = 1.70158
	return 1 + (c + 1) * (u - 1) ^ 3 + c * (u - 1) ^ 2
end

-- segment 1 to 3 or 4 = the tip: its place, seen from the ground under the totem. nil = nobody has clicked
function M.segment(i: number, t: number?): CFrame
	if not t then
		return CFrame.new(0, M.LEVELS[i], 0)
	end
	local up, turn, x, z = 0, 0, 0, 0
	if t < M.BLAST then
		up = -0.05 * i * math.sin(math.pi * part(t, 0, 0.16)) - 0.09 * i * out(part(t, 1.12, M.BLAST - 1.12))
		local shake = 0.015 + (0.09 - 0.015) * t / M.BLAST
		x, z = shake * math.sin(t * 83 + i * 2.1), shake * math.sin(t * 97 + i * 1.3)
		if M.LIGHTS[i] and t >= M.LIGHTS[i] then
			turn = 0.16 * (1 - out(part(t, M.LIGHTS[i], 0.28))) * (if i == 2 then -1 else 1)
		end
	else
		local u = backOut(part(t, M.BLAST + 0.05 * (4 - i), 0.6)) -- the tip goes first, otherwise they would fly into each other
		up = -0.09 * i + (LIFTS[i] + 0.09 * i) * u
		up += 0.1 * math.sin((t - M.BLAST) * 1.6 + i * 0.9) * part(t, M.DONE - 0.3, 0.8)
		turn = TWISTS[i] * u
		if i == 4 then
			turn = 2 * math.pi * out(part(t, M.BLAST, 1.3))
		end
	end
	return CFrame.new(x, M.LEVELS[i] + up, z) * CFrame.Angles(0, turn, 0)
end

-- the middle of a small stone, 1 to 4, facing away from the obelisk
function M.stone(i: number, t: number?): CFrame
	local angle, y = 0.6 + (i - 1) * math.pi / 2, STONE_LOW
	local after = (t or 0) - M.BLAST
	if after > 0 then
		angle += 0.75 * after + 2.6 * (1 - math.exp(-2.4 * after))
		y += (STONE_HIGH - STONE_LOW) * out(part(after, 0, 0.55))
		y += 0.28 * math.sin(after * 1.9 + i * 1.7) * part(after, 0.55, 0.8)
	end
	return CFrame.Angles(0, angle, 0) * CFrame.new(0, y, STONE_RADIUS)
end

-- runes that light up at this second: do they shine, and how much of the flash is left (1 to 0)
function M.light(at: number, t: number?): (boolean, number)
	if not t or t < at then
		return false, 0
	end
	local flash = 1 - part(t, at, 0.3)
	if t >= M.BLAST then
		flash = 1 - part(t, M.BLAST, 0.5)
	end
	return true, flash
end

-- the light around the obelisk: how strong and how far
function M.glow(t: number?): (number, number)
	if not t or t < M.LIGHTS[1] then
		return 0, 0
	elseif t < M.BLAST then
		return 2.5 * part(t, M.LIGHTS[1], 0.8), 16 - 9 * part(t, 1.12, M.BLAST - 1.12)
	end
	local flash = 1 - part(t, M.BLAST, 0.5)
	return 1.6 + 8 * flash, 14 + 22 * flash
end

-- the pillar of light: radius and transparency, nil = there is none
function M.pillar(t: number): (number?, number)
	local after = t - M.BLAST
	if after < 0 or after >= 1.25 then
		return nil, 1
	elseif after < 0.09 then
		return 0.3 + 1.2 * after / 0.09, 0.15
	end
	local u = (after - 0.09) / 1.16
	return 1.5 * (1 - u) ^ 1.5 + 0.02, 0.15 + 0.85 * u
end

-- the two rings on the ground
function M.ring(i: number, t: number): (number?, number)
	local from, to, start, long = 2, 17, M.BLAST, 0.75
	if i == 2 then
		from, to, start, long = 1, 11, M.BLAST + 0.1, 0.85
	end
	local u = (t - start) / long
	if u < 0 or u >= 1 then
		return nil, 1
	end
	return from + (to - from) * out(u), 0.1 + 0.9 * u * u
end

return M
