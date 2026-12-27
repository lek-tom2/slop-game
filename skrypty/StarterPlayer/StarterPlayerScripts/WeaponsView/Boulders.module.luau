--!strict
-- StarterPlayerScripts.WeaponsView.Boulders: the stones of one player. They come out of the ground, roll around him, tear it up
-- and fall apart at the end. When the next attack follows without a break, the same stones roll on.
-- SSS.Weapons counts the hits, and RS.WeaponMotion says for both of us how far out and how high the stones are.
local RS = game:GetService("ReplicatedStorage")
local WeaponMotion = require(RS:WaitForChild("WeaponMotion")) :: any
local Art = require(script.Parent:WaitForChild("Art")) :: any
local Effects = require(script.Parent:WaitForChild("Effects")) :: any
local part = WeaponMotion.part

local TAU = 2 * math.pi
local RADIUS = 1.75 -- studs from the ground to the middle of a stone; the model is a little bigger, so it digs in
local DEEP = 1.3 -- before it comes, a stone is so many radiuses under the ground
local SINK = 0.3 -- seconds: at the end it goes down by half of its radius and falls apart
local WAIT = 0.4 -- seconds: when the next attack should follow at once, the stones roll on for so long without it
local TOGETHER = 8 -- per second: how fast this ring gets to where SSS.Weapons has it, and how fast the stones make room for one more
local STEEP = 60 -- studs per second: over an edge a stone goes up or down at most this fast
local MOVED = 30 -- studs in one frame: the player was put in another place
local TRACK, ROUND = 0.12, 0.62 -- the torn soil: studs above the ground, and at most so much of the whole circle
local FRESH = 0.95 -- seconds, the soil stays torn
local EVERY = 0.1 -- seconds between two clouds of dust from one stone

type Stone = {
	model: any, track: any, -- the stone, and what draws the torn soil behind it
	behind: number, -- radians from the first stone
	age: number, new: boolean, -- seconds since it came; new = it has no place yet
	at: Vector3, -- its place on the ground
	rolled: CFrame,
	dust: number, shed: Vector3, -- seconds to the next cloud of dust, and where the last one was
}

local Boulders = {}
Boulders.__index = Boulders
Boulders.map = nil :: Instance? -- its children are the floor; what lies deeper in it (trees, rocks) the stones roll through

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include

-- the floor under this place, and which way is up from it
local function floorAt(x: number, from: number, z: number, depth: number): (number?, Vector3)
	for _ = 1, 4 do
		local hit = workspace:Raycast(Vector3.new(x, from, z), Vector3.new(0, -depth, 0), ground)
		if not hit then
			break
		elseif hit.Instance.Parent == Boulders.map then
			return hit.Position.Y, if hit.Normal.Y > 0.7 then hit.Normal else Vector3.yAxis
		end
		from, depth = hit.Position.Y - 0.01, depth - hit.Distance
	end
	return nil, Vector3.yAxis
end

function Boulders.new(folder: Instance)
	if not Boulders.map or not Boulders.map.Parent then -- SSS.Mapa makes a new map when the server starts
		Boulders.map = workspace:FindFirstChild("Mapa")
	end
	ground.FilterDescendantsInstances = { Boulders.map :: any }
	return setmetatable({
		folder = folder,
		stones = {} :: { Stone },
		age = nil :: number?, -- seconds since the ring came; without it nothing is seen
		sinks = 0, -- at this age it goes away
		angle = 0, late = 0, -- of the first stone, and how far it still has to catch up with SSS.Weapons
		spin = 0, orbit = 0, size = 1,
		level = 0, -- the height of the floor under the player
	}, Boulders)
end

export type Boulders = typeof(Boulders.new(nil :: any))

function Boulders.count(self: Boulders, count: number)
	for i = #self.stones + 1, count do
		local model, track = Art.model("Boulder"), Art.model("BoulderTrack")
		model.part.Parent, track.part.Parent = self.folder, self.folder
		self.stones[i] = {
			model = model, track = track, behind = (i - 1) / count * TAU, age = 0, new = true,
			at = Vector3.zero, rolled = CFrame.Angles(i, 2 * i, 0), dust = 0, shed = Vector3.zero,
		}
	end
	for i = #self.stones, count + 1, -1 do
		self.stones[i].model.part:Destroy()
		self.stones[i].track.part:Destroy()
		self.stones[i] = nil
	end
end

function Boulders.attack(self: Boulders, look: any)
	local age, step = self.age, TAU / look.count
	if look.goesOn and age and age < self.sinks then
		self.late = (look.angle - self.angle + step / 2) % step - step / 2
	else
		age = 0
		self.angle, self.late = look.angle, 0
		for i, stone in self.stones do
			stone.age, stone.new, stone.behind = 0, true, (i - 1) * step
		end
	end
	self.age = age
	self.sinks = age :: number + (if look.stays then look.time + WAIT else look.time - SINK)
	self.spin, self.orbit, self.size = look.spin, look.orbit, look.size
	self:count(look.count)
	for _, stone in self.stones do
		Art.show(stone.model, true)
		stone.track.trail.Lifetime = math.min(FRESH, ROUND * TAU / look.spin)
	end
end

function Boulders.update(self: Boulders, dt: number, at: Vector3, move: (BasePart, CFrame) -> ())
	local age = self.age
	if not age then
		return
	end
	age += dt
	self.age = age
	local count, radius = #self.stones, RADIUS * self.size
	local share = 1 / math.sqrt(count / 2) -- of the dust: the more stones, the less for each
	if age >= self.sinks + SINK then
		local wide = Vector3.new(radius * 1.4, radius, radius * 1.4)
		for _, stone in self.stones do
			Effects.emit("Stone", CFrame.new(stone.at + Vector3.new(0, radius * 0.6, 0)), 30 * share, wide)
			Effects.emit("Dust", CFrame.new(stone.at + Vector3.new(0, 0.5, 0)), 10 * share, wide)
		end
		self:stop()
		return
	end
	local caught = 1 - math.exp(-TOGETHER * dt)
	self.angle += self.spin * dt + self.late * caught
	self.late -= self.late * caught
	-- when he jumps, the stones stay on the ground
	self.level = floorAt(at.X, at.Y, at.Z, 200) or at.Y - 3
	local gone = part(age, self.sinks, self.sinks + SINK)
	for i, stone in self.stones do
		stone.age += dt
		stone.behind += ((i - 1) / count * TAU - stone.behind) * caught
		local angle, out = self.angle + stone.behind, self.orbit * WeaponMotion.spread(stone.age)
		local x, z = at.X + math.cos(angle) * out, at.Z + math.sin(angle) * out
		local there, up = floorAt(x, self.level + self.orbit, z, 2 * self.orbit)
		local height = WeaponMotion.rolls(self.level, there or self.level, self.orbit)
		if stone.new then
			stone.new, stone.at = false, Vector3.new(x, height, z)
			stone.shed, stone.dust = stone.at, EVERY * i / count
			Effects.emit("Dust", CFrame.new(stone.at + Vector3.new(0, 0.5, 0)), 12 * share, Vector3.new(radius * 2, 0.6, radius * 2))
			Effects.emit("Dirt", CFrame.new(stone.at), 18 * share, Vector3.new(radius * 1.6, 0.2, radius * 1.6))
		end
		local before = stone.at
		local place = Vector3.new(x, before.Y + math.clamp(height - before.Y, -STEEP * dt, STEEP * dt), z)
		stone.at = place
		-- it rolls as far as it moves, also when the player runs
		local way = Vector3.new(x - before.X, 0, z - before.Z)
		local length = way.Magnitude
		way = if length > 0.01 then way / length else Vector3.new(-math.sin(angle), 0, math.cos(angle))
		if length > MOVED then
			stone.track.trail:Clear()
			stone.shed = place
		else
			stone.rolled = CFrame.fromAxisAngle(Vector3.yAxis:Cross(way), length / radius) * stone.rolled
		end
		-- it comes a little too high for a moment
		local s = part(stone.age, 0, WeaponMotion.RISE) - 1
		local middle = radius * ((1 + DEEP) * (1 + 2.7 * s ^ 3 + 1.7 * s ^ 2) - DEEP - 0.5 * gone * gone)
		move(stone.model.part, Art.place(stone.model, stone.rolled + (place + Vector3.new(0, middle, 0)), self.size))
		move(stone.track.part, Art.place(stone.track, CFrame.lookAlong(place + up * TRACK, way, up), self.size))
		Art.shine(stone.track, middle > 0 and gone < 0.5)

		stone.dust -= dt
		if stone.dust <= 0 and middle > 0 and gone == 0 then
			stone.dust = EVERY
			local since = place - stone.shed
			if since.Magnitude > 0.1 then
				local behind = CFrame.lookAlong(place - since / 2 + Vector3.new(0, 0.6, 0), since.Unit)
				local box = Vector3.new(1.4 * self.size, 0.4, since.Magnitude)
				Effects.emit("Dust", behind, 2.4 * share, box)
				Effects.emit("Dirt", behind, 2 * share, box)
			end
			stone.shed = place
		end
	end
end

-- which way a stone throws an enemy; away = from the player to him
function Boulders.direction(_: Boulders, away: Vector3): Vector3
	return (Vector3.new(-away.Z, 0, away.X) * 0.75 + away * 0.5).Unit
end

function Boulders.stop(self: Boulders)
	if self.age then
		self.age = nil
		for _, stone in self.stones do
			Art.show(stone.model, false)
			Art.shine(stone.track, false)
		end
	end
end

function Boulders.destroy(self: Boulders)
	self:count(0)
end

return Boulders
