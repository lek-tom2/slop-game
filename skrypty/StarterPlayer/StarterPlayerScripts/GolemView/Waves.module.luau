--!strict
-- StarterPlayerScripts.GolemView.Waves: the waves of SHOCKWAVES: a ring of earth that runs away from the fists over the ground.
-- SSS.GolemBrain counts who is hit, with the same middle, speed and reach (RS.GolemConfig).
local RS = game:GetService("ReplicatedStorage")
local Ground = require(script.Parent:WaitForChild("Ground")) :: any
local Effects = require(script.Parent.Parent:WaitForChild("WeaponsView"):WaitForChild("Effects")) :: any
local C = require(RS:WaitForChild("GolemConfig")) :: any

local TAU = 2 * math.pi
local SLABS = 32 -- in one ring
local HEIGHT = 3.4 -- studs above the ground: below JUMP_OVER, so what one sees is what one has to jump over
local THICK = 2.6
local LEAN = math.rad(28) -- the slabs lean outwards
local SINK = 0.15 -- in the last part of its way the wave goes into the ground
local RESIZE = 4 -- the width of a slab is put right every so many frames
local DUST = 0.07 -- seconds between two clouds
local COLORS = { Color3.fromRGB(110, 87, 61), Color3.fromRGB(77, 58, 39), Color3.fromRGB(150, 128, 92) }

type Wave = { slabs: { Part }, base: Part, glow: CylinderHandleAdornment, middle: Vector3, age: number, speed: number, reach: number, frame: number, dust: number }

local Waves = {}
Waves.__index = Waves

function Waves.new(folder: Instance, attack: any, look: any)
	return setmetatable({ folder = folder, attack = attack, color = look.glow :: Color3, list = {} :: { Wave }, started = 0 }, Waves)
end

export type Waves = typeof(Waves.new(nil :: any, nil, nil :: any))

local function start(self: Waves, w: any, ground: CFrame, age: number)
	local a = self.attack
	local at = ground * Vector3.new(w.side, 0, -a.forward)
	local middle = Vector3.new(at.X, Ground.at(at.X, at.Y + 6, at.Z, 20) or at.Y, at.Z)
	local base = Ground.part("GolemWave")
	base.Size, base.Transparency = Vector3.one * 0.2, 1
	base.CFrame = CFrame.new(middle + Vector3.new(0, 0.3, 0))
	local slabs = {}
	for i = 1, SLABS do
		local slab = Ground.part("GolemWave")
		slab.Material = Enum.Material.Slate
		slab.Color = COLORS[(i * 7) % 3 + 1]
		slab.Size = Vector3.new(1, HEIGHT, THICK)
		slab.Parent = self.folder
		slabs[i] = slab
	end
	base.Parent = self.folder
	table.insert(self.list, {
		slabs = slabs, base = base, glow = Ground.ring(base, self.color, 0.35),
		middle = middle, age = age, speed = a.speed * w.faster, reach = a.reach, frame = 0, dust = 0,
	})
end

local function remove(wave: Wave)
	for _, slab in wave.slabs do
		slab:Destroy()
	end
	wave.base:Destroy()
end

-- time = seconds in the attack at its normal speed, stretch = how many times longer it lasts, ground = the golem on the ground, facing -Z
function Waves.update(self: Waves, dt: number, time: number, stretch: number, ground: CFrame)
	for _, wave in self.list do
		wave.age += dt
	end
	while self.started < #self.attack.waves and time >= self.attack.waves[self.started + 1].at do
		self.started += 1
		local w = self.attack.waves[self.started]
		start(self, w, ground, (time - w.at) * stretch)
	end
	for n = #self.list, 1, -1 do
		local wave = self.list[n]
		local r = C.WAVE_START + wave.age * wave.speed
		if r > wave.reach then
			remove(wave)
			table.remove(self.list, n)
			continue
		end
		local u = r / wave.reach
		local up = 1 - 0.3 * u - 0.7 * math.clamp((u - 1 + SINK) / SINK, 0, 1) -- how much of a slab is above the ground
		local wide = TAU * r / SLABS * 1.15
		local places = table.create(SLABS)
		for i, slab in wave.slabs do
			if (i + wave.frame) % RESIZE == 0 or wave.frame == 0 then
				slab.Size = Vector3.new(wide, HEIGHT, THICK)
			end
			local angle = i / SLABS * TAU
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local x, z = wave.middle.X + out.X * r, wave.middle.Z + out.Z * r
			local y = Ground.at(x, wave.middle.Y + C.LEVEL, z, 2 * C.LEVEL)
			local high = HEIGHT * (up * (0.8 + 0.2 * math.sin(i * 2.4)) - 0.5)
			places[i] = if y
				then CFrame.lookAlong(Vector3.new(x, y + high, z), out) * CFrame.Angles(-LEAN, 0, 0)
				else CFrame.new(x, -500, z) -- no floor there
		end
		workspace:BulkMoveTo(wave.slabs :: any, places, Enum.BulkMoveMode.FireCFrameChanged)
		wave.frame += 1
		wave.glow.Radius, wave.glow.InnerRadius = r + 0.6, math.max(r - 2.2, 0)
		wave.glow.Transparency = 0.35 + 0.65 * u * u
		wave.dust -= dt
		if wave.dust <= 0 then
			wave.dust = DUST
			local place = places[math.random(SLABS)]
			Effects.emit("Dirt", CFrame.new(place.Position), 5, Vector3.new(3, 0.5, 3))
			Effects.emit("Dust", CFrame.new(place.Position), 3, Vector3.new(4, 0.5, 4))
		end
	end
end

-- there is still something to draw
function Waves.busy(self: Waves): boolean
	return #self.list > 0
end

function Waves.destroy(self: Waves)
	for _, wave in self.list do
		remove(wave)
	end
	table.clear(self.list)
end

return Waves
