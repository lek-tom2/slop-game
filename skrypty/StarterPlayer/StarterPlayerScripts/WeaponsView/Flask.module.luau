--!strict
-- StarterPlayerScripts.WeaponsView.Flask: all flasks of acid in the air and their puddles on the ground. A flask flies in an arc
-- from its player to the place that SSS.Weapons has chosen and breaks there into glass and drops. The puddle bubbles as long as
-- it hurts, then it falls apart into pixels.
local UserInputService = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local WeaponMotion = require(RS:WaitForChild("WeaponMotion")) :: any
local Art = require(script.Parent:WaitForChild("Art")) :: any
local Effects = require(script.Parent:WaitForChild("Effects")) :: any
local part = WeaponMotion.part

local RADIUS = 6 -- studs, of the puddle in the picture
local HAND = Vector3.new(0, 1.2, 0) -- from the middle of the player to the place where a flask begins to fly...
local BEFORE = 1.6 -- ...and so far in front of him
local HEIGHT, HIGHER = 5.5, 0.12 -- studs: the arc, and how much higher it is for every stud of the way
local SCALE, SMALL, GROW = 1.05, 0.7, 0.1 -- of the flask; it leaves the hand smaller and has its size after so many seconds
local TURN, SPIN = 0.5, 8.5 -- radians: how it leans at the start and how far it rolls until it breaks
local SPREAD = 0.24 -- seconds, the puddle gets its size
local DISSOLVE = 0.6 -- seconds: so long it falls apart when it does not hurt any more
local WAVE = 0.3 -- seconds, the ring of light around a flask that breaks
local BUBBLES = 8 -- pictures of a bubbling puddle in one second, frames 0-7; 8-13 = it falls apart, 16-23 = the wave
local DROPS = 0.14 -- seconds between drops that jump out of a puddle
local MOST = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 12 else 24 -- drawn at once; the others hurt too

type Set = { body: any, glass: any, puddle: any, wave: any }
type Throw = {
	set: Set,
	from: Vector3, to: Vector3,
	place: CFrame, -- on the ground: up = away from it
	axis: Vector3, height: number, -- it rolls around this, and the arc
	scale: number, radius: number,
	flight: number, time: number, -- seconds in the air and on the ground
	age: number, -- 0 = it breaks, less = it is in the air or still waits for its turn
	seen: boolean, -- it has left the hand
	shed: Vector3, -- up to here it has already lost pixels
	share: number, -- of the pixels: the more flasks, the fewer for each
}

local Flask = {}
local home: Instance
local spare: { Set } = {}
local throws: { Throw } = {}
local thrown = 0

local function showFlask(set: Set, visible: boolean)
	Art.show(set.body, visible)
	Art.show(set.glass, visible)
end

local function newSet(): Set
	local set = { body = Art.model("Flask"), glass = Art.model("FlaskGlass"), puddle = Art.flat("Acid"), wave = Art.flat("Acid") }
	for _, thing in set do
		thing.part.CastShadow = false
		thing.part.Parent = home
	end
	showFlask(set, false)
	return set
end

function Flask.load(folder: Instance)
	home = folder
	table.insert(spare, newSet())
end

-- from = the middle of the player on this screen
function Flask.attack(look: any, from: Vector3)
	for _, f in look.flasks do
		if #throws >= MOST then
			return
		end
		local way = (f.position - from) * Vector3.new(1, 0, 1)
		local direction = if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis
		thrown += 1
		local level = 0.06 + 0.03 * (thrown % 6) -- puddles may lie on each other
		table.insert(throws, {
			set = table.remove(spare) or newSet(),
			from = from + HAND + direction * BEFORE, to = f.position + f.up * 0.8,
			place = CFrame.fromMatrix(f.position + f.up * level, (f.up:Cross(direction)).Unit, f.up) * CFrame.Angles(0, math.random() * 6.28, 0),
			axis = Vector3.yAxis:Cross(direction), height = HEIGHT + HIGHER * way.Magnitude,
			scale = SCALE * (1 + (look.radius / RADIUS - 1) * 0.6), radius = look.radius,
			flight = look.flightTime, time = look.time,
			age = -look.flightTime - f.delay, seen = false, shed = from, share = 1 / math.sqrt(#look.flasks),
		})
	end
end

local function finish(throw: Throw)
	local set = throw.set
	showFlask(set, false)
	Art.frame(set.puddle, nil)
	Art.frame(set.wave, nil)
	table.insert(spare, set)
end

local function fly(throw: Throw, move: (BasePart, CFrame) -> ())
	local set, u = throw.set, 1 + throw.age / throw.flight
	if u <= 0 then
		return -- it waits for its turn
	end
	local at = throw.from:Lerp(throw.to, u) + Vector3.new(0, throw.height * 4 * u * (1 - u), 0)
	if not throw.seen then
		throw.seen, throw.shed = true, at
		showFlask(set, true)
	end
	local scale = throw.scale * math.min(1, SMALL + (1 - SMALL) * u * throw.flight / GROW)
	local frame = CFrame.fromAxisAngle(throw.axis, TURN + SPIN * u) + at
	move(set.body.part, Art.place(set.body, frame, scale))
	move(set.glass.part, Art.place(set.glass, frame, scale))
	local way = at - throw.shed
	if way.Magnitude > 2.5 then
		Effects.emit("AcidBits", CFrame.lookAlong(at - way / 2, way.Unit), way.Magnitude * throw.share, Vector3.new(1.2, 1.2, way.Magnitude))
		throw.shed = at
	end
end

local function breakIt(throw: Throw)
	local set, place = throw.set, throw.place
	showFlask(set, false)
	set.puddle.part.CFrame = place
	set.wave.part.CFrame = place + place.UpVector * 0.4
	Art.scale(set.wave, throw.radius / RADIUS)
	local box = Vector3.new(throw.radius * 0.5, 0.6, throw.radius * 0.5)
	Effects.emit("Acid", place * CFrame.new(0, 0.6, 0), 60 * throw.share, box)
	Effects.emit("Glass", place * CFrame.new(0, 0.9, 0), 24 * throw.share, Vector3.new(1.6, 0.8, 1.6))
end

function Flask.update(dt: number, move: (BasePart, CFrame) -> ())
	for i = #throws, 1, -1 do
		local throw = throws[i]
		local set, before = throw.set, throw.age
		throw.age += dt
		local x = throw.age
		if x < 0 then
			fly(throw, move)
			continue
		end
		if before < 0 then
			breakIt(throw)
		end
		if x >= throw.time + DISSOLVE then
			finish(throw)
			table.remove(throws, i)
			continue
		end
		-- it spreads a little too far for a moment
		local s = part(x, 0, SPREAD) - 1
		Art.scale(set.puddle, throw.radius / RADIUS * (0.2 + 0.8 * (1 + 2.7 * s ^ 3 + 1.7 * s ^ 2)))
		local gone = part(x, throw.time, throw.time + DISSOLVE)
		Art.frame(set.puddle, if gone > 0 then 8 + math.min(5, math.floor(gone * 6)) else math.floor(x * BUBBLES) % 8)
		Art.frame(set.wave, if x < WAVE then 16 + math.floor(x / WAVE * 8) else nil)
		if x < throw.time and x // DROPS ~= math.max(0, before) // DROPS then
			local wide = throw.radius * 1.3
			Effects.emit("AcidDrop", throw.place * CFrame.new(0, 0.2, 0), 2 * throw.share, Vector3.new(wide, 0.2, wide))
		end
	end
end

return Flask
