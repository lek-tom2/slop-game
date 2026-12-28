--!strict
-- StarterPlayerScripts.GolemView.Spikes: spikes that shoot out of the ground, and the red marks before them.
-- STONE SPIKES: three zigzags from the fist (RS.GolemSpikes says where, for SSS.GolemBrain too).
-- SPIKE SLAMS: SSS.GolemBrain sends the places of the circles before every slam.
local RS = game:GetService("ReplicatedStorage")
local Ground = require(script.Parent:WaitForChild("Ground")) :: any
local Effects = require(script.Parent.Parent:WaitForChild("WeaponsView"):WaitForChild("Effects")) :: any
local GolemSpikes = require(RS:WaitForChild("GolemSpikes")) :: any
local C = require(RS:WaitForChild("GolemConfig")) :: any
local template = RS:WaitForChild("GolemSpike") :: BasePart -- made by budowanie/GolemSpike.build.luau

local OUT, STAY, IN = 0.09, 0.8, 0.4 -- seconds: shoots out, stands, sinks
local BIG = 1.15 -- size of the spikes in SPIKE SLAMS
local WIDE = 5.6 -- studs, the red zigzag

type Spike = { part: BasePart, at: CFrame, high: number, age: number }
type Mark = { parts: { Part }, age: number, ends: number } -- a red zigzag
type Slam = { circles: { any }, places: { Vector3 }, ups: { Vector3 } }

local Spikes = {}
Spikes.__index = Spikes

function Spikes.new(folder: Instance, attack: any)
	return setmetatable({
		folder = folder, attack = attack,
		started = 0, -- volleys
		waiting = {} :: { { x: number, z: number, level: number, wait: number, size: number } },
		spikes = {} :: { Spike },
		marks = {} :: { Mark },
		slams = {} :: { [number]: Slam },
	}, Spikes)
end

export type Spikes = typeof(Spikes.new(nil :: any, nil))

local function shoot(self: Spikes, x: number, z: number, level: number, size: number, age: number)
	local y, up = Ground.at(x, level + C.LEVEL, z, 2 * C.LEVEL)
	if not y then
		return -- no floor there
	end
	local part = template:Clone()
	part.Size *= size
	local at = CFrame.new(x, y, z) * CFrame.fromRotationBetweenVectors(Vector3.yAxis, up:Lerp(Vector3.yAxis, 0.6).Unit)
	at *= CFrame.Angles((math.random() - 0.5) * 0.25, math.random() * 6.28, (math.random() - 0.5) * 0.25)
	table.insert(self.spikes, { part = part, at = at, high = part.Size.Y, age = age })
	part.CFrame = at * CFrame.new(0, -part.Size.Y, 0)
	part.Parent = self.folder
	local place = CFrame.new(x, y + 0.5, z)
	Effects.emit("Dirt", place, 7 * size, Vector3.new(3 * size, 0.4, 3 * size))
	Effects.emit("Dust", place, 4 * size, Vector3.new(4 * size, 0.4, 4 * size))
end

local function startVolley(self: Spikes, volley: any, ground: CFrame, age: number)
	local a = self.attack
	local look = ground.LookVector * Vector3.new(1, 0, 1)
	local level = ground.Position.Y
	for _, lane in GolemSpikes.lanes(a, volley, ground.Position.X, ground.Position.Z, look.Unit) do
		local last = 0
		for _, s in lane.spikes do
			table.insert(self.waiting, { x = s.x, z = s.z, level = level, wait = s.after - age, size = s.size })
			last = math.max(last, s.after)
		end
		local corners = {}
		for i, p in lane.corners do
			corners[i] = Vector3.new(p.X, (Ground.at(p.X, level + C.LEVEL, p.Z, 2 * C.LEVEL) or level) + 0.15, p.Z)
		end
		local parts = {}
		for i = 2, #corners do
			local from, to = corners[i - 1], corners[i]
			local part = Ground.part("GolemMark")
			part.Material, part.Color, part.Transparency = Enum.Material.Neon, Ground.RED, 1
			part.Size = Vector3.new(WIDE, 0.12, (to - from).Magnitude + WIDE * 0.3) -- a little longer: closes the corners
			part.CFrame = CFrame.lookAt((from + to) / 2, to) + Vector3.new(0, 0.02 * (i % 2), 0)
			part.Parent = self.folder
			table.insert(parts, part)
		end
		table.insert(self.marks, { parts = parts, age = age, ends = last })
	end
end

local function dropSlam(self: Spikes, i: number)
	local slam = self.slams[i]
	if slam then
		for _, circle in slam.circles do
			circle:destroy()
		end
		self.slams[i] = nil
	end
end

-- from the server: the red circles of this slam
function Spikes.mark(self: Spikes, i: number, places: { Vector3 })
	dropSlam(self, i)
	local slam: Slam = { circles = {}, places = {}, ups = {} }
	for n, place in places do
		local y, up = Ground.at(place.X, place.Y + 4, place.Z, 20)
		slam.places[n], slam.ups[n] = Vector3.new(place.X, y or place.Y, place.Z), up
		slam.circles[n] = Ground.circle(self.folder)
	end
	self.slams[i] = slam
end

-- time = seconds in the attack at its normal speed, stretch = how many times longer it lasts, ground = the golem on the ground, facing -Z
function Spikes.update(self: Spikes, dt: number, time: number, stretch: number, ground: CFrame)
	local a = self.attack
	for _, s in self.waiting do
		s.wait -= dt
	end
	for _, m in self.marks do
		m.age += dt
	end
	for _, s in self.spikes do
		s.age += dt
	end
	while a.volleys and self.started < #a.volleys and time >= a.volleys[self.started + 1].at do
		self.started += 1
		local volley = a.volleys[self.started]
		startVolley(self, volley, ground, (time - volley.at) * stretch)
	end
	for i, slam in self.slams do
		local left = (a.slams[i].at - time) * stretch
		if left <= 0 then
			for _, place in slam.places do
				shoot(self, place.X, place.Z, place.Y, BIG, -left)
			end
			dropSlam(self, i)
		else
			for n, circle in slam.circles do
				circle:put(slam.places[n], slam.ups[n], a.radius, 1 - left / a.warn)
			end
		end
	end
	for n = #self.waiting, 1, -1 do
		local s = self.waiting[n]
		if s.wait <= 0 then
			shoot(self, s.x, s.z, s.level, s.size, -s.wait)
			self.waiting[n] = self.waiting[#self.waiting]
			self.waiting[#self.waiting] = nil
		end
	end
	for n = #self.marks, 1, -1 do
		local m = self.marks[n]
		if m.age >= m.ends + 0.3 then
			for _, part in m.parts do
				part:Destroy()
			end
			table.remove(self.marks, n)
		else
			local seen = math.min(m.age / 0.12, 1) * math.clamp((m.ends + 0.3 - m.age) / 0.3, 0, 1)
			for _, part in m.parts do
				part.Transparency = 1 - seen * (0.3 + 0.25 * math.min(m.age / a.warn, 1))
			end
		end
	end
	for n = #self.spikes, 1, -1 do
		local s = self.spikes[n]
		if s.age >= STAY + IN then
			s.part:Destroy()
			table.remove(self.spikes, n)
		else
			-- a little too high for a moment, then it stands
			local up = if s.age < OUT
				then 1.1 * s.age / OUT
				elseif s.age < 0.2 then 1.1 - 0.1 * (s.age - OUT) / (0.2 - OUT)
				else 1 - math.clamp((s.age - STAY) / IN, 0, 1) ^ 2
			s.part.CFrame = s.at * CFrame.new(0, s.high * (up - 0.55), 0) -- its foot is under the ground
		end
	end
end

function Spikes.busy(self: Spikes): boolean
	return #self.spikes > 0 or #self.waiting > 0
end

function Spikes.destroy(self: Spikes)
	for _, s in self.spikes do
		s.part:Destroy()
	end
	for _, m in self.marks do
		for _, part in m.parts do
			part:Destroy()
		end
	end
	for i in self.slams do
		dropSlam(self, i)
	end
	table.clear(self.spikes)
	table.clear(self.marks)
	table.clear(self.waiting)
end

return Spikes
