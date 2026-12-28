--!strict
-- ReplicatedStorage.BossSummonMotion: the sword in the rock of SSS.BossSummon: its measures and how it moves and goes out after the
-- click. Only counting: StarterPlayerScripts.BossSummonView draws it. SIZE and BUTTON are in studs; everything else is measured
-- before SCALE, seconds count from the click.
local M = {}

M.SCALE = 1.5
M.SIZE = Vector3.new(9, 9, 7) -- the invisible box that stops players; the rock with the skulls is within 6 studs of the middle
M.BUTTON = 6 -- studs from the ground to the button

M.HIT = 1.16 -- the sword is down
M.DONE = 2.9 -- it is used up, nothing moves any more
M.WAVE = 8 -- how far the wave on the ground goes

local HIGH, UP, LOW, TILT = 1.6, 1.1, 0.2, 0.13

local function part(t: number, from: number, long: number): number -- 0 before, 1 after
	return math.clamp((t - from) / long, 0, 1)
end
local function smooth(u: number): number
	return u * u * (3 - 2 * u)
end

-- how everything is t seconds after the click, nil = nobody has clicked; clock = any time in seconds, for what always moves.
-- x, y, z, tilt = the sword; sign1 (the lowest) to sign4: 0 dark, 1 shines, 2 white; crack1 (the nearest) to crack4, eye and jewel:
-- 0 to 1; pillar and light: 1 = as before the click; fall: 0 = the pebbles float, 1 = they lie; float = how they swing
function M.values(t: number?, clock: number): { [string]: number }
	local pulse = 0.85 + 0.15 * math.sin(clock * 2.2)
	local v = {
		x = 0, y = HIGH + 0.12 * math.sin(clock * 1.6), z = 0, tilt = 0, eye = pulse, jewel = 1, pillar = pulse, light = pulse, fall = 0,
		float = clock, crack1 = pulse, crack2 = pulse * 0.8, crack3 = 0, crack4 = 0,
	}
	for i = 1, 4 do
		v["sign" .. i] = 0.85 + 0.15 * math.sin(clock * 2.2 - i * 0.7)
	end
	if not t then
		return v
	end
	t = math.min(t, M.DONE) -- also for math.huge
	local rise = smooth(part(t, 0, 0.8))
	local after = t - M.HIT
	if after < 0 then
		v.y = HIGH + UP * rise
		v.y += (LOW - v.y) * part(t, 1, M.HIT - 1) ^ 2
		local shake = 0.07 * rise * (1 - part(t, 0.9, 0.1))
		v.x, v.z = shake * math.sin(t * 83), shake * math.sin(t * 97)
		v.pillar, v.light = 1 + 1.6 * rise, 1 + rise
	else
		local left = if t < M.DONE then math.exp(-after * 9) else 0
		v.y = LOW + 0.1 * left * math.cos(after * 60)
		v.x = 0.12 * left * math.sin(after * 75)
		v.tilt = TILT * smooth(part(t, 2.1, 0.79))
		v.pillar = 2.6 * (1 - part(after, 0, 0.35))
		v.light = 4 * (1 - part(after, 0, 0.4)) ^ 2 + 0.8 * (1 - part(after, 0.4, 0.9))
		v.fall = part(after, 0, 0.65)
		v.eye = 1 - part(t, 2.1, 0.79)
		v.jewel = v.eye
		for i = 1, 4 do -- the light runs outwards through the ground
			local hot = part(after, (i - 1) * 0.2, 0.06)
			local before = if i <= 2 then 1 else 0
			v["crack" .. i] = (before + (1 - before) * hot) * (1 - part(after, (i - 1) * 0.2 + 0.1, 0.4))
		end
	end
	for i = 1, 4 do -- white on the way up, then dark from the top to the bottom
		v["sign" .. i] = (1 + rise) * (1 - part(after, (4 - i) * 0.26, 0.3))
	end
	return v
end

-- the wave on the ground: radius and transparency, nil = there is none
function M.wave(t: number): (number?, number)
	local u = (t - M.HIT) / 0.6
	if u < 0 or u >= 1 then
		return nil, 1
	end
	return 1.5 + (M.WAVE - 1.5) * (1 - (1 - u) ^ 3), 0.15 + 0.85 * u * u
end

-- the flash where the sword goes in: radius and transparency
function M.flash(t: number): (number?, number)
	local u = (t - M.HIT) / 0.3
	if u < 0 or u >= 1 then
		return nil, 1
	end
	return 0.8 + 2.4 * (1 - (1 - u) ^ 2), 0.2 + 0.8 * u
end

-- the middle of a pebble, 1 to 8
function M.pebble(i: number, fall: number, float: number): CFrame
	local angle = i / 8 * 2 * math.pi + (i * 37 % 10 - 5) * 0.04
	local high = 2.6 + 0.7 * ((i * 5 % 8) / 7)
	local radius = 2.9 + (1.2 + 0.1 * (i * 3 % 5)) * fall
	local y = high + 0.12 * math.sin(float * 1.7 + i * 1.3) * (1 - math.min(fall * 8, 1)) + 2.2 * fall * (1 - fall)
	y += (0.14 - high) * fall * fall
	return CFrame.Angles(0, angle, 0) * CFrame.new(0, y, radius) * CFrame.Angles(i * 0.9 * (1 - fall) + fall * math.pi, i * 1.7, 0)
end

return M
