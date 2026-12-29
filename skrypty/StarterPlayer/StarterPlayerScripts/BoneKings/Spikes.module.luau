--!strict
-- StarterPlayerScripts.BoneKings.Spikes: what the attacks of the Bone King push out of the ground: the spikes of BONE WAVE and the earth
-- over him while he goes under the ground. Only looks. The parts are used again and again.
local RS = game:GetService("ReplicatedStorage")
local Ground = require(script.Parent.Parent:WaitForChild("GolemView"):WaitForChild("Ground")) :: any
local Effects = require(script.Parent.Parent:WaitForChild("WeaponsView"):WaitForChild("Effects")) :: any
local LEVEL = (require(RS:WaitForChild("BoneKingConfig")) :: any).FIGHT.LEVEL
local spike = RS:WaitForChild("BoneKingSpike") :: BasePart -- made by budowanie/BoneKingSpike.build.luau

local ROW = 1.95 -- studs between two rows of spikes
local CLOD = 2.4 -- studs between two rows of earth
local BONE = { Color3.fromHex("efe6cb"), Color3.fromHex("d8ccaa"), Color3.fromHex("c9bb95") }
local EARTH = { Color3.fromHex("4a3a26"), Color3.fromHex("6f5b3e"), Color3.fromHex("83704f"), Color3.fromHex("4c762f") }
local AWAY = CFrame.new(0, 20000, 0) -- where the parts wait; not below the map, Roblox destroys what falls that deep
local SPARE = 120 -- of one kind, more are not kept

type Kind = { pattern: BasePart, spare: { BasePart }, out: number, stay: number, gone: number } -- seconds: is out, begins to sink, is gone
type Thing = { part: BasePart, kind: Kind, at: CFrame, high: number, age: number }
local things: { Thing } = {}
local folder: Instance

local clod = Ground.part("KingEarth") :: Part
clod.Material = Enum.Material.SmoothPlastic
local SPIKE: Kind = { pattern = spike, spare = {}, out = 0.11, stay = 1.15, gone = 1.6 }
local EARTHS: Kind = { pattern = clod, spare = {}, out = 0.12, stay = 0.7, gone = 1.3 }

local Spikes = {}

function Spikes.load(home: Instance)
	folder = home
end

local function grow(kind: Kind, x: number, z: number, level: number, turn: CFrame, size: Vector3, color: Color3): Vector3?
	local y = Ground.at(x, level + LEVEL, z, 2 * LEVEL)
	if not y then
		return nil -- no floor there
	end
	local part = table.remove(kind.spare)
	if not part then
		part = kind.pattern:Clone()
		part.Parent = folder
	end
	local one = part :: BasePart
	one.Size, one.Color, one.CFrame = size, color, AWAY
	table.insert(things, { part = one, kind = kind, at = CFrame.new(x, y, z) * turn, high = size.Y, age = 0 })
	return Vector3.new(x, y + 0.5, z)
end

-- the wave has come from `before` to `now` (studs from its first spikes, without the size of the king); ground = the king, facing -Z
function Spikes.wave(ground: CFrame, scale: number, a: any, before: number, now: number)
	local level = ground.Position.Y
	for row = math.ceil(before / ROW), math.floor(math.min(now, a.long) / ROW) do
		if row * ROW <= before and before > 0 then
			continue -- came out in the frame before
		end
		local far = (a.ahead + row * ROW) * scale
		for lane = -1, 1 do
			local p = ground * Vector3.new((lane * a.wide / 4 + (math.random() - 0.5) * 1.4) * scale, 0, -far + (math.random() - 0.5) * 0.6)
			local big = if lane == 0 then 1.15 else 0.8
			local wide = 3.6 * big * scale
			local high = (if lane == 0 then 9 else 4.9) * (0.75 + math.random() * 0.5) * scale
			local turn = ground.Rotation * CFrame.Angles(-0.2 - math.random() * 0.15, 0, -lane * 0.32) * CFrame.Angles(0, math.random() * 1.5, 0)
			local foot = grow(SPIKE, p.X, p.Z, level, turn, Vector3.new(wide, high * 1.2, wide), BONE[math.random(#BONE)])
			if foot and lane == 0 then
				Effects.emit("Dirt", CFrame.new(foot), 5, Vector3.new(a.wide * 0.7, 0.4, 2))
				if row % 3 == 0 then
					Effects.emit("Dust", CFrame.new(foot), 4, Vector3.new(a.wide, 0.4, 3))
				end
			end
		end
	end
end

-- he goes under the ground and is at `at` now; last = the last place where earth came up. Gives back the new last place
function Spikes.trail(at: Vector3, last: Vector3?, scale: number): Vector3
	if not last then
		return at
	end
	local way = (at - last) * Vector3.new(1, 0, 1)
	local step = CLOD * scale
	local count = math.floor(way.Magnitude / step)
	if count == 0 then
		return last
	end
	local side = Vector3.new(-way.Unit.Z, 0, way.Unit.X)
	for n = 1, count do
		local middle = last + way.Unit * step * n
		for lane = -1, 1 do
			local size = (if lane == 0 then 4.6 else 3) * (0.8 + math.random() * 0.4) * scale
			local p = middle + side * (lane * 3.6 + (math.random() - 0.5) * 1.5) * scale
			local turn = CFrame.Angles(math.random() - 0.5, math.random() * 3, math.random() - 0.5)
			local foot = grow(EARTHS, p.X, p.Z, at.Y, turn, Vector3.new(size, size * 0.9, size), EARTH[math.random(#EARTH)])
			if foot and lane == 0 then
				Effects.emit("Dirt", CFrame.new(foot), 6, Vector3.new(7 * scale, 0.4, 3))
			end
		end
	end
	return last + way.Unit * step * count
end

-- the ground breaks open around this place
function Spikes.burst(at: Vector3, radius: number)
	for i = 1, 12 do
		local angle = (i + math.random() * 0.6) / 12 * 2 * math.pi
		local size = 3 + math.random() * 2.5
		grow(EARTHS, at.X + math.cos(angle) * radius, at.Z + math.sin(angle) * radius, at.Y,
			CFrame.Angles(0, -angle, 0) * CFrame.Angles(0, 0, -0.5), Vector3.new(size * 0.8, size * 1.4, size), EARTH[math.random(#EARTH)])
	end
	Effects.emit("Dirt", CFrame.new(at + Vector3.yAxis), 40, Vector3.new(radius * 1.6, 0.5, radius * 1.6))
	Effects.emit("Dust", CFrame.new(at + Vector3.yAxis), 14, Vector3.new(radius * 2, 0.5, radius * 2))
end

local parts: { BasePart }, places: { CFrame } = {}, {}
function Spikes.update(dt: number)
	if #things == 0 then
		return
	end
	table.clear(parts)
	table.clear(places)
	for n = #things, 1, -1 do
		local s = things[n]
		local kind = s.kind
		s.age += dt
		if s.age >= kind.gone then
			s.part.CFrame = AWAY
			if #kind.spare < SPARE then
				table.insert(kind.spare, s.part)
			else
				s.part:Destroy()
			end
			things[n] = things[#things]
			things[#things] = nil
		else
			-- a little too high for a moment, then it stands, then it sinks
			local up = if s.age < kind.out
				then 1.15 * (1 - (1 - s.age / kind.out) ^ 3)
				elseif s.age < 0.2 then 1.15 - 0.15 * (s.age - kind.out) / (0.2 - kind.out)
				else 1 - math.clamp((s.age - kind.stay) / (kind.gone - kind.stay), 0, 1) ^ 2
			parts[#parts + 1] = s.part
			places[#places + 1] = s.at * CFrame.new(0, s.high * (up - 1.2 + 0.5), 0) -- its foot stays under the ground
		end
	end
	workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
end

-- how many are out now
function Spikes.count(): number
	return #things
end

return Spikes
