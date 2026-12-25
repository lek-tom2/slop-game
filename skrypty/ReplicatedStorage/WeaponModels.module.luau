-- ReplicatedStorage.WeaponModels: how the weapons look, used by StarterPlayerScripts.WeaponsView.
-- Every model is a list of parts with the pixel materials that the game already has (MaterialService), like the chest in
-- ModelSkrzyni. Sizes in studs, the front of a model is -Z. To change a look, change its list below.
--   local model = WeaponModels.new("Spear", folder)
--   model.parts[i], model.offsets[i] (place in the model), model.sizes[i] (at scale 1)
local WeaponModels = {}

local WOOD, METAL, ROCK, LEAVES, PLAIN = Enum.Material.Wood, Enum.Material.Metal, Enum.Material.Rock, Enum.Material.LeafyGrass, Enum.Material.SmoothPlastic
-- { material, variant with the pixel texture, shade (multiplies the texture) }
local LOOKS = {
	wood = { WOOD, "DrewnoPixel", Color3.fromRGB(255, 255, 255) },
	darkWood = { WOOD, "DrewnoPixel", Color3.fromRGB(150, 146, 148) },
	gold = { METAL, "ZlotoPixel", Color3.fromRGB(255, 255, 255) },
	rock = { ROCK, "SkalaPixel", Color3.fromRGB(255, 255, 255) },
	rock2 = { ROCK, "SkalaPixel", Color3.fromRGB(228, 226, 222) },
	moss = { LEAVES, "LisciePixel", Color3.fromRGB(230, 255, 224) },
	stud = { PLAIN, "", Color3.fromRGB(240, 205, 110) },
	steel = { PLAIN, "", Color3.fromRGB(150, 164, 186) },
	steelLight = { PLAIN, "", Color3.fromRGB(206, 216, 228) },
	steelDark = { PLAIN, "", Color3.fromRGB(104, 116, 138) },
	iron = { PLAIN, "", Color3.fromRGB(102, 107, 118) }, -- lighter than ZelazoPixel, which is almost black in the shade
	red = { PLAIN, "", Color3.fromRGB(168, 44, 40) },
	redDark = { PLAIN, "", Color3.fromRGB(122, 30, 32) },
	glass = { PLAIN, "", Color3.fromRGB(176, 210, 200) },
	shine = { PLAIN, "", Color3.fromRGB(240, 252, 240) },
	acid = { PLAIN, "", Color3.fromRGB(150, 206, 50) },
	acidLight = { PLAIN, "", Color3.fromRGB(196, 236, 88) },
	acidDark = { PLAIN, "", Color3.fromRGB(92, 146, 34) },
	acidSpot = { PLAIN, "", Color3.fromRGB(134, 190, 44) },
}

local function rotation(x, y, z)
	return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0))
end

-- a box; the wood grain runs along sx
local function box(look, sx, sy, sz, x, y, z, turn)
	return { "Part", look, Vector3.new(sx, sy, sz), CFrame.new(x, y, z) * (turn or CFrame.identity) }
end

-- a flat right triangle, thick along Y: the right angle is at (x, z), the legs go to (x + a, z) and (x, z + b)
local function triangle(look, thick, x, z, a, b)
	local up = Vector3.new(math.sign(a), 0, 0)
	local back = Vector3.new(0, 0, -math.sign(b))
	local size = Vector3.new(thick, math.abs(a), math.abs(b))
	return { "WedgePart", look, size, CFrame.fromMatrix(Vector3.new(x + a / 2, 0, z + b / 2), up:Cross(back), up, back) }
end

local function moved(place, list)
	for _, p in list do
		p[4] = place * p[4]
	end
	return list
end

local function join(...)
	local all = {}
	for _, list in { ... } do
		table.move(list, 1, #list, #all + 1, all)
	end
	return all
end

local ALONG = rotation(0, 90, 0) -- turns a box so that its sx, and the wood grain, lie along Z
local TOP_DOWN = rotation(180, 0, 0)

-- A block with a cut top: at the bottom sx * sz, going up it narrows by left, right, front and back (0 = a straight side),
-- height h. (0, y, 0) = middle of the bottom. All sides are flat facets, like on the rocks of the map.
local function cutBlock(look, sx, h, sz, left, right, front, back, y)
	local tx, tz = sx - left - right, sz - front - back
	local mx, mz = (left - right) / 2, (front - back) / 2 -- middle of the top
	local cx, cz, up = sx / 2, sz / 2, Vector3.yAxis
	local list = { box(look, tx, h, tz, mx, h / 2, mz) }
	local function add(class, size, backward, px, pz) -- backward = where the high side is
		if size.X > 0 and size.Z > 0 then
			table.insert(list, { class, look, size, CFrame.fromMatrix(Vector3.new(px, h / 2, pz), up:Cross(backward), up, backward) })
		end
	end
	add("WedgePart", Vector3.new(tz, h, right), -Vector3.xAxis, cx - right / 2, mz)
	add("WedgePart", Vector3.new(tz, h, left), Vector3.xAxis, left / 2 - cx, mz)
	add("WedgePart", Vector3.new(tx, h, back), -Vector3.zAxis, mx, cz - back / 2)
	add("WedgePart", Vector3.new(tx, h, front), Vector3.zAxis, mx, front / 2 - cz)
	-- a corner wedge has its top over the corner (+X, -Z)
	add("CornerWedgePart", Vector3.new(left, h, back), Vector3.zAxis, left / 2 - cx, cz - back / 2)
	add("CornerWedgePart", Vector3.new(right, h, front), -Vector3.zAxis, cx - right / 2, front / 2 - cz)
	add("CornerWedgePart", Vector3.new(back, h, right), Vector3.xAxis, cx - right / 2, cz - back / 2)
	add("CornerWedgePart", Vector3.new(front, h, left), -Vector3.xAxis, left / 2 - cx, front / 2 - cz)
	return moved(CFrame.new(0, y, 0), list)
end

local MODELS = {}

-- the middle of the head is where the server counts hits
MODELS.Spear = {
	triangle("steelLight", 0.16, 0, -0.1, 0.56, -1.5), -- the blade: one side lit, one in shade, like on a pixel picture
	triangle("steel", 0.16, 0, -0.1, -0.56, -1.5),
	triangle("steel", 0.16, 0, -0.1, 0.56, 0.6),
	triangle("steelDark", 0.16, 0, -0.1, -0.56, 0.6),
	box("iron", 1.6, 0.28, 0.16, 0, 0, 0, ALONG),
	box("iron", 0.5, 0.36, 0.36, 0, 0, 0.65, ALONG),
	box("gold", 0.2, 0.5, 0.5, 0, 0, 0.95, ALONG),
	box("red", 0.36, 0.42, 0.42, 0, 0, 1.22, ALONG),
	box("wood", 3.1, 0.3, 0.3, 0, 0, 2.9, ALONG),
	box("darkWood", 0.7, 0.38, 0.38, 0, 0, 2.8, ALONG),
	box("gold", 0.24, 0.42, 0.42, 0, 0, 4.45, ALONG),
	box("iron", 0.26, 0.24, 0.24, 0, 0, 4.68, ALONG),
}
-- two of each flutter behind the head; (0, 0, 0) = where they are tied
MODELS.Ribbon = { box("red", 0.3, 0.07, 0.6, 0, 0, 0.3) }
MODELS.RibbonEnd = { box("redDark", 0.24, 0.06, 0.55, 0, 0, 0.27) }

-- One arm lies along +X from the corner of the V and bends a bit; side = where the outer, sharp edge is (-1 or 1 along Z).
local function arm(side)
	return join(
		{
			box("wood", 1.0, 0.26, 0.62, 0.55, 0, 0),
			box("steelLight", 1.05, 0.12, 0.16, 0.6, 0, 0.36 * side),
		},
		moved(CFrame.new(1.0, 0, 0.04 * side) * rotation(0, 16 * side, 0), {
			box("wood", 0.75, 0.25, 0.6, 0.3, 0, 0),
			box("steelLight", 0.8, 0.12, 0.16, 0.36, 0, 0.35 * side),
			box("red", 0.24, 0.3, 0.64, 0.24, 0, 0),
			box("gold", 0.12, 0.3, 0.64, 0.44, 0, 0),
			triangle("gold", 0.25, 0.66, -0.3 * side, 0.6, 0.72 * side),
		})
	)
end
MODELS.Boomerang = join(
	moved(CFrame.new(0, 0, -0.6) * rotation(0, -34, 0), arm(-1)),
	moved(CFrame.new(0, 0, -0.6) * rotation(0, 180 + 34, 0), arm(1)),
	{
		box("iron", 0.8, 0.34, 0.8, 0, 0, -0.55, rotation(0, 45, 0)),
		box("stud", 0.28, 0.42, 0.28, 0, 0, -0.55, rotation(0, 45, 0)),
	}
)

MODELS.Stone = join(
	cutBlock("rock", 1.65, 0.7, 1.55, 0.62, 0, 0.5, 0, -0.1),
	moved(CFrame.new(0, -0.1, 0) * TOP_DOWN, cutBlock("rock2", 1.65, 0.5, 1.55, 0, 0.5, 0.45, 0, 0)),
	{ -- moss over one edge
		box("moss", 0.55, 0.1, 0.7, 0.05, 0.6, 0.25),
		box("moss", 0.5, 0.1, 0.5, -0.4, 0.38, 0.32, rotation(0, 0, 48.5)),
	}
)

MODELS.Flask = join(
	moved(CFrame.new(0, -0.22, 0) * TOP_DOWN, cutBlock("acidDark", 1.12, 0.44, 1.12, 0.26, 0.26, 0.26, 0.26, 0)),
	{ box("acid", 1.12, 0.26, 1.12, 0, -0.09, 0) },
	cutBlock("acidLight", 1.12, 0.16, 1.12, 0.14, 0.14, 0.14, 0.14, 0.04),
	cutBlock("glass", 0.84, 0.22, 0.84, 0.23, 0.23, 0.23, 0.23, 0.2),
	{
		box("glass", 0.38, 0.34, 0.38, 0, 0.56, 0),
		box("gold", 0.52, 0.12, 0.52, 0, 0.74, 0),
		box("wood", 0.3, 0.28, 0.3, 0, 0.92, 0),
		box("shine", 0.13, 0.2, 0.04, -0.34, -0.09, -0.56),
		box("shine", 0.04, 0.2, 0.13, 0.56, -0.09, 0.34),
	}
)

MODELS.Bubble = { box("acidLight", 1, 1, 1, 0, 0, 0) }

---------------------------------------------------------------- the puddle of the Acid Flask
WeaponModels.PUDDLE_RADIUS = 7 -- of the model, WeaponsView makes it bigger or smaller; one pixel of it is 1 stud wide

-- A spot of whole pixels, n = its radius in them: a strip for every row, each a bit shorter or longer than in a circle.
local function spot(list, look, n, height, x, z)
	local last
	for row = 1 - n, n do
		local half = math.sqrt(n * n - (row - 0.5) ^ 2)
		local from, to = math.round(-half + math.random() - 0.3), math.round(half - math.random() + 0.3)
		if last and last.from == from and last.to == to then
			last.rows += 1 -- the same as the row before: one longer part
		elseif to > from then
			last = { from = from, to = to, row = row - 1, rows = 1 }
			table.insert(list, last)
			last.look, last.height, last.x, last.z = look, height, x, z
		end
	end
end

-- every puddle is a bit different
local function puddle()
	local strips = {}
	local n = WeaponModels.PUDDLE_RADIUS
	spot(strips, "acidDark", n, 0, 0, 0)
	spot(strips, "acid", n - 1, 0.04, 0, 0)
	spot(strips, "acidLight", math.round(n * 0.4), 0.08, -math.round(n * 0.3), math.round(n * 0.25))
	spot(strips, "acidLight", math.round(n * 0.2), 0.08, math.round(n * 0.4), -math.round(n * 0.4))
	local list = {}
	for _, s in strips do
		table.insert(list, box(s.look, s.to - s.from, 0.05, s.rows, s.x + (s.from + s.to) / 2, s.height, s.z + s.row + s.rows / 2))
	end
	local function pixels(look, count, side, height, from, to) -- single pixels between two distances from the middle
		for _ = 1, count do
			local angle, far = math.random() * 2 * math.pi, from + (to - from) * math.random()
			table.insert(list, box(look, side, 0.05, side, math.cos(angle) * far, height, math.sin(angle) * far))
		end
	end
	pixels("acidSpot", n, 1, 0.06, 0, n * 0.7)
	pixels("acidDark", n - 1, 0.6, 0, n + 0.4, n + 1.4) -- drops around it
	return list
end

function WeaponModels.make(class, look, size, parent)
	local l = LOOKS[look]
	local p = Instance.new(class)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size = size
	p.CFrame = CFrame.new(0, 5000, 0) -- out of sight until somebody puts it in its place
	p.Material, p.MaterialVariant, p.Color = l[1], l[2], l[3]
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function WeaponModels.new(name, parent)
	local model = { name = name, parts = {}, offsets = {}, sizes = {}, scale = 1 }
	for i, p in if name == "Puddle" then puddle() else MODELS[name] do
		model.parts[i] = WeaponModels.make(p[1], p[2], p[3], parent)
		model.sizes[i] = p[3]
		model.offsets[i] = p[4]
	end
	return model
end

return WeaponModels
