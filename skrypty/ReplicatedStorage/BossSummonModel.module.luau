--!strict
-- ReplicatedStorage.BossSummonModel: the look of the boss summoner, a big sword in a rock (the second look, chosen by the owner, 1.5
-- times bigger). Made of plain parts on the player's side, nothing is uploaded and nothing has to be built by hand in the place.
-- StarterPlayerScripts.BossSummonView moves and lights it. Measures here are before SCALE of BossSummonMotion.
local Motion = require(script.Parent:WaitForChild("BossSummonMotion")) :: any
local SCALE: number = Motion.SCALE

local Model = {}
Model.SHINE, Model.WHITE, Model.SIGN_OFF = Color3.fromHex("5affc8"), Color3.fromHex("eafff8"), Color3.fromHex("1f3b3a")
Model.JEWEL, Model.JEWEL_OFF = Color3.fromHex("ff3355"), Color3.fromHex("5a2632")
Model.EYE_OFF = Color3.fromHex("231f2b")

-- the texture of the stone is darker than white, so these are lighter than what one sees (as in budowanie/TotemMeshes.build)
local STONE, DARK, MOSS = Color3.fromRGB(226, 231, 246), Color3.fromRGB(158, 164, 190), Color3.fromRGB(120, 226, 92)
local BLADE, STRIPE, GOLD = Color3.fromHex("2f3550"), Color3.fromHex("343849"), Color3.fromHex("d9a52e")
local WOOD, BONE, CHAIN = Color3.fromHex("5d3d28"), Color3.fromHex("e6dcc0"), Color3.fromHex("6d7183")

export type Look = {
	all: { BasePart }, -- everything, to put it into the world and to take it away
	sword: { BasePart }, swordFrames: { CFrame }, -- what moves with the sword, seen from its lowest point at the rock
	pebbles: { BasePart },
	signs: { { BasePart } }, cracks: { { BasePart } }, eyes: { BasePart }, jewel: BasePart, pillar: BasePart,
	light: PointLight,
}

-- half = fewer cracks, for a phone. The front looks along +Z of the ground
function Model.build(ground: CFrame, half: boolean): Look
	local look = { all = {}, sword = {}, swordFrames = {}, pebbles = {}, signs = {}, cracks = { {}, {}, {}, {} }, eyes = {} } :: any
	local random = Random.new(7)
	local inSword = false

	local function add(size: Vector3, frame: CFrame, color: Color3, class: string?): BasePart
		local part = Instance.new(class or "Part") :: any
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.Material, part.Color = Enum.Material.SmoothPlastic, color
		part.Size = size * SCALE
		local scaled = frame.Rotation + frame.Position * SCALE
		part.CFrame = ground * scaled
		if inSword then
			table.insert(look.sword, part)
			table.insert(look.swordFrames, scaled)
		end
		table.insert(look.all, part)
		return part
	end
	-- a flat triangle with a right angle at `corner`; a and b = its two short sides
	local function triangle(frame: CFrame, corner: Vector3, a: Vector3, b: Vector3, thick: number, color: Color3): BasePart
		local up, back = a.Unit, -b.Unit
		return add(Vector3.new(thick, a.Magnitude, b.Magnitude), frame * CFrame.fromMatrix(corner + (a + b) / 2, up:Cross(back), up, back), color, "WedgePart")
	end
	local function stone(size: Vector3, frame: CFrame, color: Color3, shadow: boolean?)
		local part = add(size, frame, color)
		part.Material, part.MaterialVariant, part.CastShadow = Enum.Material.Rock, "SkalaPixel", shadow == true
	end
	-- a boulder: three blocks turned against each other, so that it has many walls
	local function boulder(x: number, y: number, z: number, radius: number, flat: number, color: Color3)
		for i = 1, 3 do
			local side = radius * 1.5
			local lean = CFrame.Angles(random:NextNumber(-0.14, 0.14), i * math.pi / 6 + x, random:NextNumber(-0.14, 0.14))
			stone(Vector3.new(side, radius * 2 * flat * (1.05 - i * 0.07), side), CFrame.new(x, y, z) * lean, color, i == 1)
		end
	end
	local function skull(frame: CFrame, size: number)
		add(Vector3.new(1, 0.8, 0.95) * size, frame * CFrame.new(0, 0.2 * size, 0), BONE)
		add(Vector3.new(0.66, 0.36, 0.7) * size, frame * CFrame.new(0, -0.32 * size, 0.1 * size), BONE)
		add(Vector3.new(0.14, 0.16, 0.06) * size, frame * CFrame.new(0, -0.03 * size, 0.47 * size), Model.EYE_OFF)
		for _, side in { -1, 1 } do
			table.insert(look.eyes, add(Vector3.new(0.27, 0.27, 0.08) * size, frame * CFrame.new(side * 0.24 * size, 0.2 * size, 0.46 * size), Model.SHINE))
		end
	end

	---------------------------------------------------------------- the rock
	boulder(0, 0.5, 0, 2.5, 0.62, DARK)
	boulder(-1.7, 0.5, 0.9, 1.6, 0.6, STONE)
	boulder(1.8, 0.4, 0.7, 1.5, 0.6, STONE)
	boulder(1.6, 1.1, -0.6, 1.1, 0.5, MOSS)
	for i = 1, 9 do
		local size = Vector3.new(random:NextNumber(0.4, 0.8), random:NextNumber(0.25, 0.5), random:NextNumber(0.4, 0.7))
		local around = CFrame.Angles(0, (i + random:NextNumber(-0.3, 0.3)) / 9 * 2 * math.pi, 0) * CFrame.new(0, size.Y / 2 - 0.04, 3.4)
		stone(size, around * CFrame.Angles(0, random:NextNumber(0, 3), 0), if i % 2 == 0 then DARK else STONE)
	end
	skull(CFrame.new(-2.6, 0.55, 1.9) * CFrame.Angles(0, -0.5, 0.12), 1)
	skull(CFrame.new(2.7, 0.55, 1.7) * CFrame.Angles(0, 0.6, -0.1), 0.95)

	-- the chain hangs in front of the blade
	local way = { Vector3.new(-3.4, 0.2, 1.6), Vector3.new(-1.6, 2.1, 0.7), Vector3.new(0, 2.6, 0.5), Vector3.new(1.7, 2, 0.7), Vector3.new(3.3, 0.2, 1.5) }
	local count = 0
	for i = 1, #way - 1 do
		local from, to = way[i], way[i + 1]
		local links = math.round((to - from).Magnitude / 0.42)
		for k = 0, links - 1 do
			count += 1
			local at = from:Lerp(to, (k + 0.5) / links)
			at += Vector3.new(0, 0.18 * math.sin((k + 0.5) / links * math.pi), 0) -- a bow instead of straight lines
			add(Vector3.new(0.34, 0.13, 0.54), CFrame.lookAt(at, at + (to - from)) * CFrame.Angles(0, 0, count % 2 * math.pi / 2 + 0.4), CHAIN)
		end
	end

	---------------------------------------------------------------- the sword
	inSword = true
	local here = CFrame.new()
	local blade = add(Vector3.new(1.9, 5.6, 0.42), CFrame.new(0, 3.4, 0), BLADE)
	blade.CastShadow = true
	add(Vector3.new(0.5, 5.4, 0.56), CFrame.new(0, 3.4, 0), STRIPE)
	local down = -Vector3.yAxis
	for _, side in { -1, 1 } do
		local out = Vector3.xAxis * side
		triangle(here, Vector3.new(0.95 * side, 6.2, 0), down * 5.6, out * 0.11, 0.42, BLADE) -- wider at the top
		triangle(here, Vector3.new(0, 0.6, 0), down * 1.3, out * 0.95, 0.42, BLADE) -- the point
		triangle(here, Vector3.new(1 * side, 6, 0), down * 0.6, out * 0.5, 0.4, BLADE)
		local horn = CFrame.new(2.1 * side, 6.25, 0) * CFrame.Angles(0, 0, -0.35 * side)
		for _, half in { -1, 1 } do
			triangle(horn, Vector3.zero, Vector3.yAxis * 1.5, Vector3.xAxis * 0.36 * half, 0.56, GOLD)
		end
	end
	for i, y in { 1.9, 3, 4.1, 5.2 } do
		look.signs[i] = {}
		for _, side in { -1, 1 } do
			table.insert(look.signs[i], add(Vector3.new(0.17, 0.85, 0.08), CFrame.new(0, y, 0.32 * side) * CFrame.Angles(0, 0, if i % 2 == 0 then 0.5 else -0.5), Model.SHINE))
		end
	end
	add(Vector3.new(4, 0.6, 0.8), CFrame.new(0, 6.4, 0), GOLD).CastShadow = true
	local standing = CFrame.Angles(0, 0, math.pi / 2)
	local function round(tall: number, wide: number, y: number, color: Color3)
		(add(Vector3.new(tall, wide, wide), CFrame.new(0, y, 0) * standing, color) :: Part).Shape = Enum.PartType.Cylinder
	end
	round(2.2, 0.64, 7.75, WOOD)
	for _, y in { 7, 7.7, 8.4 } do
		round(0.16, 0.8, y, GOLD)
	end
	look.jewel = add(Vector3.one, CFrame.new(0, 9.1, 0), Model.JEWEL);
	(look.jewel :: Part).Shape = Enum.PartType.Ball
	skull(CFrame.new(0, 6.42, 0.55), 0.75)
	inSword = false

	---------------------------------------------------------------- what floats and shines
	for i = 1, 8 do
		local size = Vector3.new(0.34 + i % 3 * 0.07, 0.28, 0.32)
		stone(size, Motion.pebble(i, 0, 0), if i % 2 == 0 then DARK else STONE)
		table.insert(look.pebbles, look.all[#look.all])
	end
	for i = 1, if half then 5 else 10 do
		local angle = i / (if half then 5 else 10) * 2 * math.pi + random:NextNumber(-0.12, 0.12)
		local at = Vector3.new(math.sin(angle), 0, math.cos(angle)) * 2.3
		for k = 1, 4 do
			local turned = angle + random:NextNumber(0.2, 0.45) * (if (i + k) % 2 == 0 then 1 else -1)
			local to = at + Vector3.new(math.sin(turned), 0, math.cos(turned)) * 1.05
			local middle = (at + to) / 2 + Vector3.new(0, 0.02, 0)
			table.insert(look.cracks[k], add(Vector3.new(0.2 - k * 0.025, 0.08, 1.12), CFrame.lookAt(middle, middle + to - at), Model.SHINE))
			at = to
		end
	end
	look.pillar = add(Vector3.new(9, 3, 3), CFrame.new(0, 4.5, 0) * standing, Model.SHINE);
	(look.pillar :: Part).Shape = Enum.PartType.Cylinder
	look.pillar.Material = Enum.Material.Neon
	look.light = Instance.new("PointLight")
	look.light.Color, look.light.Shadows, look.light.Brightness = Model.SHINE, false, 0
	look.light.Parent = look.pillar
	return look
end

return Model
