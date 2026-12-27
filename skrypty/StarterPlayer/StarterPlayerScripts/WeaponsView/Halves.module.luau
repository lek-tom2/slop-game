--!strict
-- StarterPlayerScripts.WeaponsView.Halves: an enemy killed by a blade is cut in two. The upper half flies off, the lower one
-- stays, then both fall apart into pixels.
-- An enemy with bones is torn at the waist: the bone of the trunk carries the arms and the head away, so this needs no new
-- models. The slime has no waist, for it WeaponMeshes has the two halves of its mesh.
local UserInputService = game:GetService("UserInputService")
local Art = require(script.Parent:WaitForChild("Art")) :: any
local Effects = require(script.Parent:WaitForChild("Effects")) :: any

local TIME = 0.44 -- seconds until they fall apart
local STILL = 0.04 -- for a moment it only flashes
local SPEED = 6.2 -- studs per second, away from the wound
local FALL = 34 -- studs, how far it falls in the first second
local SPIN = 2.6 -- radians per second
local MOST = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 5 else 12 -- at once; the others only burst into pixels
local SLIME = 1.7767 -- studs, height of the mesh that was cut

type Half = {
	age: number,
	name: string, -- kind of the enemy
	color: Color3, -- of its body, after the flash
	parts: { BasePart },
	trunk: Bone?, waist: CFrame, -- the bone that flies off and the inverted frame its Transform is counted from
	flying: any?, -- or the upper half of the slime
	start: CFrame, -- of what flies off, at the beginning
	velocity: Vector3, axis: Vector3,
	legs: Vector3, width: number, height: number,
}

local Halves = {}
local home: Instance
local halves: { Half } = {}

function Halves.load(folder: Instance)
	home = folder
end

local function burst(name: string, at: Vector3, count: number, width: number, height: number)
	Effects.emit(name, CFrame.new(at), count, Vector3.new(width, height, width))
end

-- the slime hops: the bones move, the part stays on the ground
local function hopOf(body: Instance): Vector3
	local sum, count = Vector3.zero, 0
	for _, bone in body:GetDescendants() do
		if bone:IsA("Bone") and bone.Name ~= "biodra" then
			sum += bone.Transform.Position * (if bone.Name == "top" then 0.18 else 0.273)
			count += 1
		end
	end
	return if count == 4 then sum else Vector3.zero
end

local function slimeHalf(name: string, body: MeshPart, frame: CFrame): any
	local half = Art.model(name)
	local look = body:FindFirstChildOfClass("SurfaceAppearance")
	if look then
		look:Clone().Parent = half.part
	end
	half.part.Material = body.Material
	half.part.CFrame = Art.place(half, frame, body.Size.Y / SLIME)
	half.part.Parent = home
	return half
end

-- mob = entry of the table in MobyWidok, blow = from Scythe.blow or Clock.blow. True = the body is ours now.
function Halves.take(mob: any, blow: any): boolean
	local body, kind = mob.czesc, mob.wzor
	local name, width, height = kind.nazwa, kind.promien * 1.3, kind.wysokosc
	local feet = mob.p
	if mob.hidden then
		return false
	end
	Effects.emit(blow.pixels, CFrame.new(feet + Vector3.new(0, height * 0.45, 0)), 14, Vector3.new(width, 1.5, width))

	local hips = body:FindFirstChild("biodra")
	local trunk = hips and hips:FindFirstChild("tulow")
	local isSlime = name == "Kulak"
	if #halves >= MOST or mob.wychodziOd or not (isSlime or trunk) then
		burst(name, feet + Vector3.new(0, height * 0.5, 0), if name == "Golem" then 60 else 34, width, height * 0.8)
		return false
	end

	local push = blow.push
	local half: Half = {
		age = 0, name = name, color = kind.kolor, parts = {}, trunk = nil, waist = CFrame.identity, flying = nil, start = CFrame.identity,
		velocity = blow.normal * SPEED + push,
		axis = Vector3.yAxis:Cross(push * Vector3.new(1, 0, 1) + Vector3.new(0.01, 0, 0.02)).Unit,
		legs = feet, width = width, height = height,
	}
	if trunk then
		local from = body.CFrame * hips.CFrame * hips.Transform * trunk.CFrame
		half.trunk, half.waist, half.start = trunk, from:Inverse(), from * trunk.Transform
		body.Parent = home -- MobyAnimacje moves only what is in workspace.Moby
		half.parts[1] = body
	else
		local frame = body.CFrame + hopOf(body)
		half.start = frame
		half.flying = slimeHalf("SlimeTop", body, frame)
		half.parts = { half.flying.part, slimeHalf("SlimeBottom", body, frame).part }
		body:Destroy()
	end
	for _, p in half.parts do
		p.Color = Color3.new(1, 1, 1)
	end
	table.insert(halves, half)
	return true
end

function Halves.update(dt: number, move: (BasePart, CFrame) -> ())
	for i = #halves, 1, -1 do
		local half = halves[i]
		if half.age < STILL and half.age + dt >= STILL then
			for _, p in half.parts do
				p.Color = half.color
			end
		end
		half.age += dt
		local t = math.max(0, half.age - STILL)
		local v, start = half.velocity, half.start
		local offset = Vector3.new(v.X * t, v.Y * 1.5 * t - FALL * t * t, v.Z * t)
		local middle = start.Position
		local frame = CFrame.new(middle + offset) * CFrame.fromAxisAngle(half.axis, SPIN * t) * (start - middle)
		if half.age >= TIME then
			-- the upper half where it has flown to, the lower one where it stands
			burst(half.name, frame.Position + Vector3.new(0, half.height * 0.15, 0), 22, half.width, half.height * 0.4)
			burst(half.name, half.legs + Vector3.new(0, half.height * 0.2, 0), 12, half.width, half.height * 0.35)
			for _, p in half.parts do
				p:Destroy()
			end
			table.remove(halves, i)
		elseif half.trunk then
			half.trunk.Transform = half.waist * frame
		else
			move(half.flying.part, Art.place(half.flying, frame, half.flying.scale))
		end
	end
end

return Halves
