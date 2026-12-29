--!strict
-- StarterPlayerScripts.WeaponsView.Halves: what happens to the body of an enemy killed by a weapon. The scythe and the clock
-- cut it at the waist: the upper half flies off, the lower one stays. A card splits it from head to foot and the halves fall
-- apart to the sides. A spear or a shuriken throws it back in one piece, a boulder into the air. In acid it melts into the
-- ground. A moment later everything falls apart into pixels.
-- An enemy with bones is torn at the waist: the bone of the trunk carries the arms and the head away. For the slime, which
-- has no waist, and for everyone that a card splits, WeaponMeshes has the halves of their meshes.
local UserInputService = game:GetService("UserInputService")
local WeaponMotion = require(game:GetService("ReplicatedStorage"):WaitForChild("WeaponMotion")) :: any
local Art = require(script.Parent:WaitForChild("Art")) :: any
local Effects = require(script.Parent:WaitForChild("Effects")) :: any

local MESHES = { Kulak = "Slime", Szkielet = "Skeleton", Mumia = "Mummy", Wojownik = "Warrior" } -- the others only burst into pixels
local WHOLE = { Spider = true, Ghost = true, FinalGhost = true, Grabber = true, Hermit = true } -- without halves in WeaponMeshes: what would cut them throws them back
local MOST = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 5 else 12 -- at once; more of them only burst
local STILL = 0.04 -- seconds: for a moment a body that was cut only flashes
local FLY, FALL, SPIN = 18, 34, 2.6 -- the upper half: studs per second up, studs it falls in the first second, radians per second
local APART, LEAN = 5.5, 1.85 -- the halves from a card: studs and radians per second to the sides
local BACK, BEND = 2.8, 0.5 -- thrown back: studs, and how far it bends over the blow
local UP, DOWN, AWAY, ROLL = 24, 39, 17, 5.5 -- into the air: studs per second up, studs it falls in the first second, studs and radians per second away
local FLAT, WIDE = 0.94, 0.55 -- in acid: how much of its height it loses, and how much wider it gets

type Move = (part: BasePart, frame: CFrame) -> ()
-- puts the body where it is after u of its time (0-1), t seconds; returns the middles of its pieces
type Pose = (t: number, u: number, move: Move) -> { Vector3 }
type Body = {
	name: string, color: Color3, -- kind of the enemy and its colour after the flash
	width: number, height: number,
	parts: { BasePart },
	pose: Pose, pieces: { Vector3 },
	age: number, still: number, time: number, flash: number, -- seconds: before it moves, until it falls apart, how long it is white
}

local Halves = {}
local home: Instance
local bodies: { Body } = {}

function Halves.load(folder: Instance)
	home = folder
end

local function burst(name: string, at: Vector3, count: number, width: number, height: number)
	Effects.emit(name, CFrame.new(at), count, Vector3.new(width, height, width))
end

-- a piece of the mesh of this body from WeaponMeshes, with the picture of the living one
local function halfOf(name: string, body: MeshPart, frame: CFrame): any
	local half = Art.model(name)
	local look = body:FindFirstChildOfClass("SurfaceAppearance")
	if look then
		look:Clone().Parent = half.part
	end
	half.part.Material = body.Material
	half.part.CFrame = Art.place(half, frame, body.Size.Y / half.part:GetAttribute("Whole"))
	half.part.Parent = home
	return half
end

-- the slime hops: its bones move, the part stays on the ground
local function frameOf(body: MeshPart): CFrame
	local sum, count = Vector3.zero, 0
	for _, bone in body:GetDescendants() do
		if bone:IsA("Bone") and bone.Name ~= "biodra" then
			sum += bone.Transform.Position * (if bone.Name == "top" then 0.18 else 0.273)
			count += 1
		end
	end
	return if count == 4 then body.CFrame + sum else body.CFrame
end

-- turned around a place
local function turned(frame: CFrame, around: Vector3, axis: Vector3, angle: number): CFrame
	return CFrame.new(around) * CFrame.fromAxisAngle(axis, angle) * (frame - around)
end

---------------------------------------------------------------- the ways to die: which parts there are now and how they move
-- mob = entry of the table in MobyWidok, direction = the way the weapon went through it, level
type Way = (mob: any, direction: Vector3) -> ({ BasePart }, Pose)

local function cut(mob: any, direction: Vector3): ({ BasePart }, Pose)
	local body, height = mob.czesc, mob.wzor.wysokosc
	local parts: { BasePart }, start: CFrame, put: (CFrame, Move) -> ()
	local hips = body:FindFirstChild("biodra")
	local trunk = hips and hips:FindFirstChild("tulow")
	if trunk then
		local from = body.CFrame * hips.CFrame * hips.Transform * trunk.CFrame
		local waist = from:Inverse()
		start = from * trunk.Transform
		body.Parent = home -- MobyAnimacje moves only what is in workspace.Moby
		parts = { body }
		put = function(frame)
			trunk.Transform = waist * frame
		end
	else
		start = frameOf(body)
		local top = halfOf("SlimeTop", body, start)
		parts = { top.part, halfOf("SlimeBottom", body, start).part }
		body:Destroy()
		put = function(frame, move)
			move(top.part, Art.place(top, frame, top.scale))
		end
	end
	local axis = Vector3.yAxis:Cross(direction)
	local legs = mob.p + Vector3.new(0, height * 0.2, 0)
	return parts, function(t, _, move)
		local frame = turned(start, start.Position, axis, SPIN * t) + direction * (11 * t) + Vector3.new(0, FLY * t - FALL * t * t, 0)
		put(frame, move)
		return { frame.Position + Vector3.new(0, height * 0.15, 0), legs }
	end
end

local function split(mob: any, direction: Vector3): ({ BasePart }, Pose)
	local body, mesh = mob.czesc, MESHES[mob.wzor.nazwa]
	local start = frameOf(body)
	local halves = { halfOf(mesh .. "Left", body, start), halfOf(mesh .. "Right", body, start) }
	body:Destroy()
	local side, front = start.XVector, start.ZVector -- the face of every enemy is at +Z of its mesh, its left hand at +X
	return { halves[1].part, halves[2].part }, function(t, _, move)
		local pieces = {}
		for i, half in halves do
			local k = 3 - 2 * i
			local frame = turned(start, mob.p, front, -k * LEAN * t) + (side * (k * APART) + direction * 6) * t
			local place = Art.place(half, frame, half.scale)
			move(half.part, place)
			pieces[i] = place.Position
		end
		return pieces
	end
end

local function throw(mob: any, direction: Vector3): ({ BasePart }, Pose)
	local body = mob.czesc
	local start = body.CFrame
	local axis = Vector3.yAxis:Cross(direction)
	body.Parent = home
	return { body }, function(_, u, move)
		local frame = turned(start, start.Position, axis, BEND * ((1 - u) ^ 2 - 1)) + direction * (BACK * (1 - (1 - u) ^ 3))
		move(body, frame)
		return { frame.Position }
	end
end

local function fling(mob: any, direction: Vector3): ({ BasePart }, Pose)
	local body = mob.czesc
	local start = body.CFrame
	local axis = Vector3.yAxis:Cross(direction)
	body.Parent = home
	return { body }, function(t, _, move)
		local frame = turned(start, start.Position, axis, ROLL * t) + direction * (AWAY * t) + Vector3.new(0, UP * t - DOWN * t * t, 0)
		move(body, frame)
		return { frame.Position }
	end
end

local function melt(mob: any, _: Vector3): ({ BasePart }, Pose)
	local body = mob.czesc
	local start, size = body.CFrame, body.Size
	body.Parent = home
	return { body }, function(_, u, move)
		local tall, wide = 1 - FLAT * u ^ 1.5, 1 + WIDE * u
		body.Size = size * Vector3.new(wide, tall, wide)
		move(body, start - Vector3.new(0, (start.Position.Y - mob.p.Y) * (1 - tall), 0))
		return { mob.p + Vector3.new(0, 0.6, 0) }
	end
end

-- tint = the colour of the body after the flash, instead of its own
local WAYS: { [string]: { make: Way, still: number, time: number, flash: number, tint: Color3? } } = {
	cut = { make = cut, still = STILL, time = 0.44, flash = STILL },
	split = { make = split, still = STILL, time = 0.54, flash = STILL },
	throw = { make = throw, still = 0, time = 0.17, flash = 0.07 },
	fling = { make = fling, still = 0, time = 0.6, flash = 0.08 },
	melt = { make = melt, still = 0.05, time = 0.55, flash = 0.06, tint = Color3.fromHex("7be01e") },
}

---------------------------------------------------------------- for WeaponsView
-- True = the body is ours now, MobyWidok must not touch it any more.
function Halves.take(mob: any, way: string, direction: Vector3): boolean
	local kind = mob.wzor
	local name, width, height = kind.nazwa, kind.promien * 1.3, kind.wysokosc
	if #bodies >= MOST or mob.wychodziOd or not (MESHES[name] or WHOLE[name]) then
		burst(name, mob.p + Vector3.new(0, height * 0.5, 0), if name == "Golem" then 60 else 34, width, height * 0.8)
		return false
	end
	local how = WAYS[if WHOLE[name] and (way == "cut" or way == "split") then "throw" else way]
	local parts, pose = how.make(mob, direction)
	for _, part in parts do
		part.Color = Color3.new(1, 1, 1)
	end
	table.insert(bodies, {
		name = name, color = how.tint or kind.kolor, width = width, height = height, parts = parts,
		pose = pose, pieces = { mob.p + Vector3.new(0, height * 0.5, 0) },
		age = 0, still = how.still, time = how.time, flash = how.flash,
	})
	return true
end

function Halves.update(dt: number, move: Move)
	for i = #bodies, 1, -1 do
		local body = bodies[i]
		local before = body.age
		body.age += dt
		if before < body.flash and body.age >= body.flash then
			for _, part in body.parts do
				part.Color = body.color
			end
		end
		if body.age < body.time then
			body.pieces = body.pose(math.max(0, body.age - body.still), WeaponMotion.part(body.age, body.still, body.time), move)
			continue
		end
		for _, at in body.pieces do
			burst(body.name, at, 34 / #body.pieces, body.width, body.height * 0.4)
		end
		for _, part in body.parts do
			part:Destroy()
		end
		table.remove(bodies, i)
	end
end

return Halves
