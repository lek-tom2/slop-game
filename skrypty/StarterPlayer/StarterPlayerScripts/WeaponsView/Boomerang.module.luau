--!strict
-- StarterPlayerScripts.WeaponsView.Boomerang: the moon blades of one player. A blade flies out spinning, spins in one place for a
-- moment with a ring of light on the ground under it, and comes back to where its player is now.
-- SSS.Weapons counts the hits, and RS.WeaponMotion says for both of us where a blade is.
local UserInputService = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local WeaponMotion = require(RS:WaitForChild("WeaponMotion")) :: any
local Art = require(script.Parent:WaitForChild("Art")) :: any
local Effects = require(script.Parent:WaitForChild("Effects")) :: any
local part = WeaponMotion.part

local SCALE = 0.95 -- of the model
local SPIN = 23 -- radians per second; clockwise, because its light follows the left point of the blade
local TILT = CFrame.Angles(0, 0, -0.1) * CFrame.Angles(0.16, 0, 0) -- so that it is seen better from behind the player
local SMALL, GROW, SHRINK = 0.55, 0.09, 0.07 -- it leaves the hand smaller; seconds until it has its size, and before it is caught
local RING_FROM, RING_TO = 0.36, 0.72 -- the ring of light: these parts of the flight
local ABOVE = 0.25 -- studs from the ground to the ring
local PIECE = 3.5 -- studs, it loses pixels every time it has flown so far
local MOST = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 12 else 24 -- drawn at once; the others hurt too

type Set = { blade: any, ring: any }
type Flight = {
	set: Set,
	points: { Vector3 }, length: number, -- the way out and its studs
	size: number, time: number, age: number,
	turned: number, -- radians at the start
	at: Vector3, shed: Vector3, -- where it is, and up to here it has already lost pixels
	share: number, -- of the pixels: the more blades, the fewer for each
}

local Boomerang = {}
Boomerang.__index = Boomerang
local drawn = 0 -- in the air now, of all players

local function newSet(folder: Instance): Set
	local set = { blade = Art.model("MoonBlade"), ring = Art.flat("MoonWave") }
	set.blade.part.CastShadow = false
	set.blade.part.Parent, set.ring.part.Parent = folder, folder
	return set
end

function Boomerang.new(folder: Instance)
	return setmetatable({ folder = folder, flights = {} :: { Flight }, spare = {} :: { Set } }, Boomerang)
end

export type Boomerang = typeof(Boomerang.new(nil :: any))

function Boomerang.attack(self: Boomerang, look: any)
	for i, b in look.blades do
		if drawn >= MOST then
			return
		end
		drawn += 1
		local set = table.remove(self.spare) or newSet(self.folder)
		local start = b.points[1]
		set.blade.part.CFrame = CFrame.new(start)
		set.blade.trail:Clear() -- its light must not begin where it was the last time
		Art.show(set.blade, true)
		Art.shine(set.blade, true)
		Art.scale(set.ring, look.size)
		set.ring.part.CFrame = CFrame.fromMatrix(b.ground + b.up * (ABOVE + 0.03 * i), b.up:Cross(Vector3.zAxis).Unit, b.up)
		table.insert(self.flights, {
			set = set, points = b.points, length = WeaponMotion.length(b.points),
			size = look.size, time = look.time, age = 0, turned = i,
			at = start, shed = start, share = 1 / math.sqrt(#look.blades),
		})
	end
end

function Boomerang.finish(self: Boomerang, flight: Flight)
	drawn -= 1
	Art.show(flight.set.blade, false)
	Art.shine(flight.set.blade, false)
	Art.frame(flight.set.ring, nil)
	table.insert(self.spare, flight.set)
end

function Boomerang.update(self: Boomerang, dt: number, at: Vector3, move: (BasePart, CFrame) -> ())
	for i = #self.flights, 1, -1 do
		local flight = self.flights[i]
		local set, time = flight.set, flight.time
		flight.age += dt
		local age = flight.age
		local u = math.min(1, age / time)
		flight.at = WeaponMotion.boomerang(flight.points, flight.length, at, u)
		local way = flight.at - flight.shed
		if way.Magnitude > PIECE then
			local box = Vector3.new(2.6 * flight.size, 0.8, way.Magnitude)
			Effects.emit("MoonBits", CFrame.lookAlong(flight.at - way / 2, way.Unit), way.Magnitude * flight.share, box)
			flight.shed = flight.at
		end
		if u == 1 then -- back in the hand
			Effects.emit("Steel", CFrame.new(flight.at), 10 * flight.share)
			self:finish(flight)
			table.remove(self.flights, i)
			continue
		end
		local scale = SMALL + (1 - SMALL) * math.min(part(age, 0, GROW), 1 - 0.8 * part(age, time - SHRINK, time))
		local frame = TILT * CFrame.Angles(0, -flight.turned - SPIN * age, 0) + flight.at
		move(set.blade.part, Art.place(set.blade, frame, SCALE * flight.size * scale))
		local ring = part(u, RING_FROM, RING_TO)
		Art.frame(set.ring, if ring > 0 and ring < 1 then math.floor(ring * 8) else nil)
	end
end

-- which way the nearest blade went through an enemy in this place; away = from the player to him
function Boomerang.direction(self: Boomerang, away: Vector3, enemy: Vector3): Vector3
	local back, nearest = false, math.huge
	for _, flight in self.flights do
		local distance = (flight.at - enemy).Magnitude
		if distance < nearest then
			back, nearest = flight.age / flight.time > WeaponMotion.TURNS, distance
		end
	end
	return if back then -away else away
end

function Boomerang.stop(self: Boomerang)
	for _, flight in self.flights do
		self:finish(flight)
	end
	table.clear(self.flights)
end

function Boomerang.destroy(self: Boomerang)
	self:stop()
	for _, set in self.spare do
		set.blade.part:Destroy()
		set.ring.part:Destroy()
	end
	table.clear(self.spare)
end

return Boomerang
