--!strict
-- StarterPlayerScripts.WeaponsView.Clock: all clocks on the ground. A clock opens with a ring of light, its long hand goes
-- round once with a golden trail behind it, then the face falls apart into pixels.
-- SSS.Weapons counts the hits, and RS.WeaponMotion says for both of us where the hand is.
-- Angles are the ones of a clock: 0 = twelve o'clock, growing clockwise when seen from above.
local RS = game:GetService("ReplicatedStorage")
local WeaponMotion = require(RS:WaitForChild("WeaponMotion")) :: any
local Art = require(script.Parent:WaitForChild("Art")) :: any
local Effects = require(script.Parent:WaitForChild("Effects")) :: any

local TAU = 2 * math.pi
local RADIUS = 11.4 -- studs, of the models
local HAND, SHORT_HAND = 2.3, 0.42 -- studs above the ground
local RING_TIME = 0.36 -- seconds, the ring of light around a clock that opens
local LINGER = 0.13 -- the trail falls apart so long after the turn
local CLOSE = 0.24 -- and so long the whole clock
local TAIL = 0.42 -- the trail shows where the hand was in this last part of the turn
local LONGEST = 3.25 -- radians, the trail in its frames 0-9; in 10-15 it falls apart
local LATE, EARLY = 0.25, 0.06 -- the news about a hit comes at most this much after the turn or before it
local EDGE = 2.5 -- studs: enemies are drawn a moment late, so one that has just been hit may still be seen outside
local MOST = 14 -- clocks drawn at once; what is above that still hurts, but nobody would see it in such a crowd

type Set = { face: any, long: any, short: any, trail: any, wave: any, fade: any }
type Open = {
	set: Set,
	place: CFrame, -- its middle on the ground: up = away from the ground, front = twelve o'clock
	radius: number, openTime: number, time: number,
	age: number,
	shed: number, -- its hand has already lost pixels up to this part of the turn
	short: number, -- angle of the short hand
	share: number, -- of the pixels: the more clocks, the fewer for each
}

local Clock = {}
local home: Instance
local spare: { Set } = {}
local open: { Open } = {}

local function part(x: number, from: number, to: number): number
	return math.clamp((x - from) / (to - from), 0, 1)
end

local function show(model: any, visible: boolean)
	local transparency = if visible then 0 else 1
	if model.part.Transparency ~= transparency then
		model.part.Transparency = transparency
	end
end

local function newSet(): Set
	local set = {
		face = Art.model("ClockFace"), long = Art.model("LongHand"), short = Art.model("ShortHand"),
		trail = Art.flat("ClockTrail"), wave = Art.flat("ClockWave"), fade = Art.flat("ClockFade"),
	}
	for _, thing in set do
		thing.part.Parent = home
	end
	for _, model in { set.face, set.long, set.short } do
		show(model, false)
		model.part.CastShadow = false
	end
	return set
end

function Clock.load(folder: Instance)
	home = folder
	table.insert(spare, newSet())
end

function Clock.attack(look: any)
	for _, c in look.clocks do
		if #open >= MOST then
			return
		end
		table.insert(open, {
			set = table.remove(spare) or newSet(),
			place = CFrame.fromMatrix(c.position, c.north:Cross(c.up), c.up, -c.north),
			radius = look.radius, openTime = look.openTime, time = look.time,
			age = 0, shed = 0, short = math.random() * TAU, share = 1 / math.sqrt(#look.clocks),
		})
	end
end

local function close(clock: Open)
	local set = clock.set
	for _, model in { set.face, set.long, set.short } do
		show(model, false)
	end
	for _, flat in { set.trail, set.wave, set.fade } do
		Art.frame(flat, nil)
	end
	table.insert(spare, set)
end

local function particles(clock: Open, before: number, scale: number, turned: number)
	local x, place, share = clock.age, clock.place, clock.share
	local rim = Vector3.new(2.1 * clock.radius, 0.4, 2.1 * clock.radius)
	if before == 0 then
		Effects.emit("RimDust", place * CFrame.new(0, 0.5, 0), 24 * share, rim)
	end
	if x < 0.2 then
		Effects.emit("RimGold", place * CFrame.new(0, 0.5, 0), 60 * share * (x - before) / 0.2, rim)
	end
	local u = part(x, clock.openTime, clock.openTime + clock.time)
	if u > clock.shed then
		local hand = place * CFrame.Angles(0, -turned, 0) * CFrame.new(0, HAND, -7.2 * scale)
		Effects.emit("Gold", hand, 80 * share * (u - clock.shed), Vector3.new(0.6, 1, 6.4 * scale))
		clock.shed = u
	end
	local over = clock.openTime + clock.time + 0.03
	if before < over and x >= over then
		Effects.emit("Gold", place * CFrame.new(0, 1.5, 0), 20 * share, Vector3.new(10 * scale, 2, 10 * scale))
	end
end

function Clock.update(dt: number, move: (BasePart, CFrame) -> ())
	for i = #open, 1, -1 do
		local clock = open[i]
		local set, place = clock.set, clock.place
		local before = clock.age
		clock.age += dt
		local x, over = clock.age, clock.openTime + clock.time
		local off = part(x, over + 0.03, over + 0.03 + CLOSE)
		if off >= 1 then
			close(clock)
			table.remove(open, i)
			continue
		end
		local full = clock.radius / RADIUS
		local on = part(x, 0, clock.openTime)
		-- it opens with a spin and gets a little too big for a moment
		local scale = math.max(0.05, 1 + 2.7 * (on - 1) ^ 3 + 1.7 * (on - 1) ^ 2) * full
		local u = part(x, clock.openTime, over)
		local turned = WeaponMotion.turn(u) * TAU
		local level = 0.02 + 0.03 * (i % 4) -- two clocks may lie on each other
		if dt > 0 then
			particles(clock, before, full, turned)
		end

		show(set.face, off == 0)
		if off == 0 then
			Art.glow(set.face, 1 + 0.7 * (1 - part(x, 0, 0.25)))
			move(set.face.part, Art.place(set.face, place * CFrame.new(0, level, 0) * CFrame.Angles(0, 1.5 * (1 - on) ^ 3, 0), scale))
			Art.frame(set.fade, nil)
		else
			Art.scale(set.fade, full)
			Art.frame(set.fade, math.min(3, math.floor(off * 4)))
			move(set.fade.part, place * CFrame.new(0, 0.35, 0))
		end

		local handScale = scale * math.max(0.05, 1 - off)
		local hand = place * CFrame.new(0, HAND, 0) * CFrame.Angles(0, -turned, 0)
		show(set.long, true)
		show(set.short, true)
		Art.glow(set.long, if u > 0 and u < 1 then 1.8 else 1)
		move(set.long.part, Art.place(set.long, hand, handScale))
		move(set.short.part, Art.place(set.short, place * CFrame.new(0, SHORT_HAND, 0) * CFrame.Angles(0, clock.short, 0), handScale))

		local trailFrame: number? = nil
		if u > 0 and x < over + LINGER then
			local length = (WeaponMotion.turn(u) - WeaponMotion.turn(u - TAIL)) * TAU
			trailFrame = if u < 1
				then math.clamp(math.ceil(length / LONGEST * 10) - 1, 0, 9)
				else 10 + math.min(5, math.floor((x - over) / LINGER * 6))
			Art.scale(set.trail, full)
			move(set.trail.part, hand + place.UpVector * 0.05)
		end
		Art.frame(set.trail, trailFrame)

		if x < RING_TIME then
			Art.scale(set.wave, full)
			Art.frame(set.wave, math.floor(x / RING_TIME * 8))
			move(set.wave.part, place * CFrame.new(0, 0.7 * full + level, 0))
		else
			Art.frame(set.wave, nil)
		end
	end
end

-- What a clock does to an enemy in this place, as in Scythe.blow; nil = no clock could have hit it.
function Clock.blow(enemy: Vector3, radius: number): any
	local best, bestAngle, bestAge = nil, 0, math.huge
	for _, clock in open do
		local over = clock.openTime + clock.time
		if clock.age >= clock.openTime - EARLY and clock.age < over + LATE then
			local place = clock.place
			local to = place:PointToObjectSpace(enemy)
			if math.sqrt(to.X * to.X + to.Z * to.Z) < clock.radius + radius + EDGE then
				local angle = math.atan2(to.X, -to.Z) % TAU
				local turned = WeaponMotion.turn((clock.age - clock.openTime) / clock.time) * TAU
				-- of two clocks it is the one whose hand has just passed here
				local age = if turned >= angle - 0.4 then turned - angle else TAU
				if age < bestAge then
					best, bestAngle, bestAge = clock, angle, age
				end
			end
		end
	end
	if not best then
		return nil
	end
	local place, c, s = best.place, math.cos(bestAngle), math.sin(bestAngle)
	local out = place.RightVector * s + place.LookVector * c
	return {
		push = (place.RightVector * c - place.LookVector * s) * 10 + Vector3.new(0, 5, 0),
		normal = (Vector3.yAxis + out * 0.22).Unit,
		sparks = "Star", pixels = "GoldUp",
	}
end

return Clock
