-- Checks how the rune obelisk moves (RS.TotemMotion): no jumps, nothing sinks into the ground, the end is still for who comes later.
local Motion = require("TotemMotion")
local STEP = 1 / 120
local worst, low = 0, math.huge
for i = 1, 4 do
	local before, stone = Motion.segment(i, nil), Motion.stone(i, nil)
	for t = 0, 12, STEP do
		local now, stoneNow = Motion.segment(i, t), Motion.stone(i, t)
		worst = math.max(worst, (now.Position - before.Position).Magnitude, (stoneNow.Position - stone.Position).Magnitude)
		low = math.min(low, now.Y - Motion.LEVELS[i], stoneNow.Y - 0.9)
		before, stone = now, stoneNow
	end
	assert(before.Y > Motion.LEVELS[i] + 0.3, "segment " .. i .. " does not float")
end
assert(worst < 0.5, "a jump of " .. worst .. " studs")
assert(low > -0.5, "something goes down by " .. low)
for i = 1, 3 do -- from the blast on a segment never goes into the one below it, except what is left of the squeeze
	local tall = Motion.LEVELS[i + 1] - Motion.LEVELS[i]
	for t = Motion.BLAST, 12, STEP do
		assert(Motion.segment(i + 1, t).Y - Motion.segment(i, t).Y > tall - 0.1, "segments " .. i .. " and the next one meet at " .. t)
	end
end
assert(not Motion.light(0.35, nil) and not Motion.light(0.35, 0.3) and Motion.light(0.35, 0.4), "runes")
assert(select(2, Motion.light(0.35, 100)) == 0 and Motion.pillar(100) == nil and Motion.ring(1, 100) == nil, "an effect never ends")
assert(Motion.pillar(Motion.CALM) == nil and Motion.ring(1, Motion.CALM) == nil and Motion.ring(2, Motion.CALM) == nil, "CALM is too early")
return "TotemMotion ok, the biggest step " .. worst
