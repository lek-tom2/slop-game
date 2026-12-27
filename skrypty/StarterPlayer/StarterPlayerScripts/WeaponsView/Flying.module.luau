--!strict
-- StarterPlayerScripts.WeaponsView.Flying: the shurikens, cards and bullets of all players that are in the air. They grow while
-- they leave their player, before that nobody sees them, and fly the way that SSS.Weapons has sent, as fast as there. Later comes
-- the news about where one has ended or at whom it jumps next.
local UserInputService = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local WeaponMotion = require(RS:WaitForChild("WeaponMotion")) :: any
local Art = require(script.Parent:WaitForChild("Art")) :: any
local Effects = require(script.Parent:WaitForChild("Effects")) :: any

local SMALL = 0.1 -- it leaves its player in this part of its size
local FADE = 5 -- studs: one that hits nobody gets small at the end of its way
local LOST = 0.4 -- seconds: it does not wait longer for news after a jump
local PIECE = 3.5 -- studs, it loses pixels every time it has flown so far
local NEAR = 7 -- studs: which one could have hit an enemy
local MOST = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 12 else 24 -- drawn at once; the others hurt too
local FLAT = Vector3.new(1, 0, 1)

type Kind = {
	model: string, scale: number,
	grow: number, -- seconds until it has its whole size
	hop: number, -- studs, so high is a jump between two enemies
	tail: number, longTail: number, -- seconds, how long its light stays: after a throw, and when it jumps, so that all its ways are seen
	spin: number, -- radians per second
	pose: (direction: Vector3, turned: number) -> CFrame,
	pixels: string?, many: number, -- what it loses on its way and how much for every stud
	pieces: string?, -- what is left of it when it stops in an enemy
}
local KINDS: { [string]: Kind } = {
	Shuriken = {
		model = "Shuriken", scale = 1, grow = 0.08, hop = 1.6, tail = 0.13, longTail = 0.22, spin = 40, pixels = "SteelBits", many = 0.6,
		pose = function(direction, turned) -- flat like a plate, a little on its side, so that it can be seen from behind
			return CFrame.lookAlong(Vector3.zero, direction) * CFrame.Angles(0.25, 0, -0.35) * CFrame.Angles(0, -turned, 0)
		end,
	},
	Cards = {
		model = "Card", scale = 1, grow = 0.08, hop = 1.6, tail = 0.13, longTail = 0.13, spin = 30, pixels = "RedBits", many = 1, pieces = "Paper",
		pose = function(direction, turned) -- on its edge, rolls like a wheel and leans, so that it can be seen from above
			local side = direction:Cross(Vector3.yAxis).Unit
			return CFrame.lookAlong(Vector3.zero, side * 0.9 + Vector3.yAxis * 0.44, direction) * CFrame.Angles(0, 0, turned)
		end,
	},
	Revolver = { -- its bullets
		model = "Bullet", scale = 1.05, grow = 0.02, hop = 0, tail = 0.2, longTail = 0.28, spin = 0, pixels = nil, many = 0,
		pose = function(direction)
			return CFrame.lookAlong(Vector3.zero, direction)
		end,
	},
}

type Flight = {
	weapon: string, id: number, model: any,
	scale: number,
	points: { Vector3 }, speed: number,
	first: number, way: Vector3, -- to the enemy it was thrown at: how many studs, and on this screen from where it is seen to him
	flown: number, length: number, -- studs of the first way that are behind it, and all of them
	struck: boolean, -- it ends in an enemy and not in the air
	jump: { from: Vector3, to: Vector3, time: number, age: number, last: boolean }?, -- on its way to the next enemy
	at: Vector3, direction: Vector3, turned: number, age: number,
	shed: Vector3, -- up to here it has already lost pixels
}

local Flying = {}
local home: Instance
local flights: { Flight } = {}
local spare: { [string]: { any } } = { Shuriken = {}, Cards = {}, Revolver = {} }

function Flying.load(folder: Instance)
	home = folder
end

-- from = the muzzle of the gun: SSS.Weapons does not know where exactly it is on this screen. The bullet flies from there to the
-- same enemy in the same time.
function Flying.throw(look: any, from: Vector3?)
	local kind = KINDS[look.weapon]
	for i, thrown in look.thrown do
		if #flights >= MOST then
			return
		end
		local model = table.remove(spare[look.weapon])
		if not model then
			model = Art.model(kind.model)
			model.part.CastShadow = false
			model.part.Parent = home
		end
		local points, length = thrown.points, 0
		for k = 2, #points do
			length += ((points[k] - points[k - 1]) * FLAT).Magnitude
		end
		local _, direction = WeaponMotion.along(points, 0)
		local way = points[2] - points[1]
		if from and (points[2] - from):Dot(way) > 0 then -- he is not closer than the muzzle
			way = points[2] - from
		end
		local start = points[2] - way
		model.part.CFrame = CFrame.new(start)
		model.trail:Clear() -- its light must not begin where it was the last time
		model.trail.Lifetime = kind.tail
		Art.show(model, true)
		Art.shine(model, true)
		table.insert(flights, {
			weapon = look.weapon, id = thrown.id, model = model, scale = look.size * kind.scale,
			points = points, speed = look.speed, first = ((points[2] - points[1]) * FLAT).Magnitude, way = way,
			flown = 0, length = length, struck = false, jump = nil,
			at = start, direction = direction, turned = i, age = 0, shed = start,
		})
	end
end

local function find(id: number): Flight?
	for _, flight in flights do
		if flight.id == id then
			return flight
		end
	end
	return nil
end

-- bounces = { { id, from, to, seconds } }, stops = { id, studs from the start, id, studs... }, as in SSS.Weapons
function Flying.news(look: any)
	for _, bounce in look.bounces do
		local flight = find(bounce[1])
		if flight then
			local way = bounce[3] - flight.at
			flight.jump = { from = flight.at, to = bounce[3], time = bounce[4], age = 0, last = false }
			flight.direction = if way.Magnitude > 0.1 then way.Unit else flight.direction
			flight.model.trail.Lifetime = KINDS[flight.weapon].longTail
		end
	end
	for i = 1, #look.stops, 2 do
		local flight = find(look.stops[i])
		if flight then
			flight.struck = true
			if flight.jump then
				flight.jump.last = true
			else
				flight.length = math.min(flight.length, look.stops[i + 1])
			end
		end
	end
end

-- which way the nearest one flies here
function Flying.direction(weapon: string, at: Vector3): Vector3?
	local best, nearest = nil, NEAR
	for _, flight in flights do
		local distance = (flight.at - at).Magnitude
		if flight.weapon == weapon and distance < nearest then
			best, nearest = flight.direction, distance
		end
	end
	return if best then (best * Vector3.new(1, 0, 1)).Unit else nil
end

local function finish(flight: Flight)
	local pieces = KINDS[flight.weapon].pieces
	if flight.struck and pieces then
		Effects.emit(pieces, CFrame.lookAlong(flight.at, -flight.direction), 20, Vector3.new(1.2, 2.6, 1.2))
	end
	Art.show(flight.model, false)
	Art.shine(flight.model, false)
	table.insert(spare[flight.weapon], flight.model)
end

function Flying.update(dt: number, move: (BasePart, CFrame) -> ())
	for i = #flights, 1, -1 do
		local flight = flights[i]
		local kind, jump = KINDS[flight.weapon], flight.jump
		flight.age += dt
		flight.turned += kind.spin * dt
		local scale = flight.scale * math.clamp(flight.age / kind.grow, SMALL, 1)
		local over
		if jump then
			jump.age += dt
			local u = math.min(1, jump.age / jump.time)
			flight.at = jump.from:Lerp(jump.to, u) + Vector3.new(0, math.sin(u * math.pi) * math.min(kind.hop, jump.time * 14), 0)
			over = jump.last and u == 1 or jump.age > jump.time + LOST
		else
			flight.flown = math.min(flight.length, flight.flown + flight.speed * dt)
			if flight.flown < flight.first then
				flight.at, flight.direction = flight.points[2] - flight.way * (1 - flight.flown / flight.first), flight.way.Unit
			else
				flight.at, flight.direction = WeaponMotion.along(flight.points, flight.flown)
			end
			over = flight.flown >= flight.length
			if not flight.struck then
				scale *= math.clamp((flight.length - flight.flown) / FADE, 0.05, 1)
			end
		end
		local way = flight.at - flight.shed
		if over or way.Magnitude > PIECE then
			if kind.pixels and way.Magnitude > 0.1 then
				local middle = CFrame.lookAlong(flight.at - way / 2, way.Unit)
				Effects.emit(kind.pixels, middle, way.Magnitude * kind.many, Vector3.new(1.4, 1.4, way.Magnitude))
			end
			flight.shed = flight.at
		end
		if over then
			finish(flight)
			table.remove(flights, i)
		else
			move(flight.model.part, Art.place(flight.model, kind.pose(flight.direction, flight.turned) + flight.at, scale))
		end
	end
end

return Flying
