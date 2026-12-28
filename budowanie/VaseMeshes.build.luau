-- Run by hand in Edit: makes ReplicatedStorage.VaseMeshes, both vases, whole and broken, and their pieces. Every one is a single
-- solid with its colours inside, made of parts, nothing is uploaded. SSS.Vases puts copies of the whole ones on the map,
-- StarterPlayerScripts.VasesView draws the rest. Safe to run again: it takes away only what it has made itself.
local RS = game:GetService("ReplicatedStorage")

-- the vases are drawn 3.9 and 3.3 studs high, in the game they are 1.8 and 1.5 (Tomek: at least two times smaller);
-- VasesView reads it too (attribute Scale), so that the pieces fly a shorter way
local SCALE = 0.45
local NAME, MARK = "VaseMeshes", "budowanie/VaseMeshes.build"
local PLACE = Vector3.new(1150, 60, 480) -- the work is done here, outside the map

local CLAY, DARK_CLAY, CREAM = Color3.fromRGB(196, 104, 60), Color3.fromRGB(74, 36, 26), Color3.fromRGB(236, 216, 170)
local STONE, ROCK, CRACK = Color3.fromRGB(158, 148, 122), Color3.fromRGB(108, 101, 86), Color3.fromRGB(48, 46, 44)
local MOSS, DARK_MOSS = Color3.fromRGB(112, 158, 48), Color3.fromRGB(74, 116, 34)
local INSIDE = Color3.fromRGB(28, 19, 15)

type Ring = { r0: number, y0: number, r1: number, y1: number, color: Color3 }

local old = RS:FindFirstChild(NAME)
assert(not old or old:GetAttribute("MadeBy") == MARK, `ReplicatedStorage has another {NAME}, nothing was changed`)
local random = Random.new(7)
local work = Instance.new("Folder")
work.Name, work.Archivable = "_VaseWork", false
work.Parent = workspace

local function shade(color: Color3, amount: number): Color3
	local k = 1 + random:NextNumber(-amount, amount)
	return Color3.new(math.min(color.R * k, 1), math.min(color.G * k, 1), math.min(color.B * k, 1))
end

local function block(size: Vector3, frame: CFrame, color: Color3): BasePart
	local part = Instance.new("Part")
	part.Anchored, part.Material, part.Color = true, Enum.Material.SmoothPlastic, color
	part.Size, part.CFrame = size, frame + PLACE
	part.Parent = work
	return part
end

local function join(first: BasePart, rest: { BasePart }, take: boolean?): BasePart
	local a: any = first
	local solid = if take
		then a:SubtractAsync(rest, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise)
		else a:UnionAsync(rest, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise)
	solid.UsePartColor, solid.SmoothingAngle = false, 0
	solid.Parent = work
	first:Destroy()
	for _, part in rest do
		part:Destroy()
	end
	return solid
end

-- the middle of wall j between two heights: X to the side, Y up along the wall, Z out of the vase; and its length and width
local function wall(ring: Ring, j: number, sides: number): (CFrame, number, number)
	local flat = math.cos(math.pi / sides)
	local a = (j + 0.5) / sides * 2 * math.pi
	local out = Vector3.new(math.cos(a), 0, math.sin(a))
	local low, high = out * (ring.r0 * flat) + Vector3.yAxis * ring.y0, out * (ring.r1 * flat) + Vector3.yAxis * ring.y1
	local up = (high - low).Unit
	local right = up:Cross(out).Unit
	return CFrame.fromMatrix((low + high) / 2, right, up, right:Cross(up)), (high - low).Magnitude, (ring.r0 + ring.r1) * math.sin(math.pi / sides)
end

-- one ring with flat walls: a block without what is outside of the walls, every wall has its own shade
local function solidRing(ring: Ring, sides: number, amount: number): BasePart
	local r = math.max(ring.r0, ring.r1) * 2.2
	local cutters = {}
	for j = 0, sides - 1 do
		local frame = wall(ring, j, sides)
		table.insert(cutters, block(Vector3.new(8, 8, 3), frame * CFrame.new(0, 0, 1.5), shade(ring.color, amount)))
	end
	local body = block(Vector3.new(r, ring.y1 - ring.y0, r), CFrame.new(0, (ring.y0 + ring.y1) / 2, 0), shade(ring.color, amount))
	return join(body, cutters, true)
end

local function solidRings(rings: { Ring }, sides: number, amount: number, more: { BasePart }): BasePart
	local parts = table.clone(more)
	for _, ring in rings do
		table.insert(parts, solidRing(ring, sides, amount))
	end
	return join(table.remove(parts) :: BasePart, parts)
end

local function rings(list: { { any } }): { Ring }
	local all: { Ring } = {}
	for i = 2, #list do
		if list[i][2] > list[i - 1][2] then
			table.insert(all, { r0 = list[i - 1][1], y0 = list[i - 1][2], r1 = list[i][1], y1 = list[i][2], color = list[i][3] })
		end
	end
	return all
end

-- small flat squares on a wall, x and y from 0 to 1
local function square(ring: Ring, j: number, sides: number, x0: number, x1: number, y0: number, y1: number, color: Color3, high: number): BasePart
	local frame, long, wide = wall(ring, j, sides)
	return block(
		Vector3.new((x1 - x0) * wide, (y1 - y0) * long, 0.2 + high),
		frame * CFrame.new(((x0 + x1) / 2 - 0.5) * wide, ((y0 + y1) / 2 - 0.5) * long, (high - 0.2) / 2),
		color
	)
end

-- radius, height, colour of what is under it
local CLAY_RINGS = rings({
	{ 0.66, 0 }, { 0.72, 0.18, DARK_CLAY }, { 0.5, 0.36, CLAY }, { 0.88, 0.8, CLAY }, { 1.08, 1.05, CLAY },
	{ 1.14, 1.17, CLAY }, { 1.19, 1.28, DARK_CLAY }, { 1.36, 1.63, CLAY }, { 1.42, 1.75, CREAM },
	{ 1.42, 1.85, DARK_CLAY }, { 1.42, 2.2, CREAM }, { 1.42, 2.3, DARK_CLAY },
	{ 1.33, 2.44, CREAM }, { 1.24, 2.57, CLAY }, { 1.14, 2.71, DARK_CLAY }, { 1.05, 2.85, CLAY },
	{ 0.56, 3.12, CLAY }, { 0.5, 3.55, CLAY }, { 0.84, 3.76, DARK_CLAY }, { 0.84, 3.94, CLAY },
})
local STONE_RINGS = rings({
	{ 0.95, 0 }, { 0.95, 0.34, STONE }, { 0.6, 0.46, STONE }, { 0.6, 0.72, STONE }, { 1.2, 1.15, ROCK }, { 1.42, 1.9, STONE },
	{ 1.3, 2.5, STONE }, { 0.95, 2.72, STONE }, { 0.95, 2.92, ROCK }, { 1.36, 3.02, STONE }, { 1.36, 3.32, STONE },
})

local function clayPattern(): { BasePart } -- dark steps on the bright band, one triangle over two walls
	local band: Ring = { r0 = 1.42, y0 = 1.85, r1 = 1.42, y1 = 2.2, color = CREAM }
	local parts = {}
	for j = 0, 9 do
		for step, wide in { 0.75, 0.5, 0.25 } do
			local x0, x1 = 0, wide
			if j % 2 == 1 then
				x0, x1 = 1 - wide, 1
			end
			table.insert(parts, square(band, j, 10, x0, x1, (step - 1) / 4, step / 4, DARK_CLAY, 0.03))
		end
	end
	return parts
end

local function clayHandles(): { BasePart }
	local parts = {}
	local line = { Vector3.new(0.46, 3.45, 0), Vector3.new(0.95, 3.5, 0), Vector3.new(1.3, 3.2, 0), Vector3.new(1.34, 2.75, 0), Vector3.new(1.1, 2.5, 0) }
	for _, side in { 1, -1 } do
		for i = 2, #line do
			local a, b = line[i - 1] * Vector3.new(side, 1, 1), line[i] * Vector3.new(side, 1, 1)
			table.insert(parts, block(Vector3.new(0.2, 0.2, (b - a).Magnitude + 0.12), CFrame.lookAt((a + b) / 2, b, Vector3.zAxis), shade(DARK_CLAY, 0.1)))
		end
	end
	return parts
end

-- moss hangs from the edge and from the shoulders: how much of every wall it covers, from the bottom to the top
local MOSSY = {
	{ ring = 5, rows = 3, much = { 0, 0.05, 0.3, 0, 0, 0.1, 0, 0 } },
	{ ring = 6, rows = 3, much = { 0.1, 0.65, 0.8, 0.1, 0, 0.6, 0.15, 0 } },
	{ ring = 7, rows = 1, much = { 0.4, 1, 1, 0.5, 0.2, 1, 0.5, 0.1 } },
	{ ring = 10, rows = 2, much = { 0.4, 1, 0.8, 0.2, 0.7, 1, 0.6, 0.1 } },
}
local function moss(): { BasePart }
	local parts = {}
	for _, m in MOSSY do
		local ring = STONE_RINGS[m.ring]
		for j = 0, 7 do
			for row = 1, m.rows do
				local high = m.much[j + 1] * (0.6 + 0.8 * (row - 0.5) / m.rows)
				for column = 0, 3 do
					if random:NextNumber() < high then
						local color = shade(if random:NextNumber() < 0.35 then DARK_MOSS else MOSS, 0.1)
						table.insert(parts, square(ring, j, 8, column / 4, (column + 1) / 4, (row - 1) / m.rows, row / m.rows, color, 0.05))
					end
				end
			end
		end
	end
	for _, at in { { 0.45, 0.8, 1 }, { 0.6, 0.6, 0.8 }, { 0.45, 0.4, 0.6 }, { 0.3, 0.2, 0.4 }, { 0.45, 0, 0.2 } } do -- a crack
		table.insert(parts, square(STONE_RINGS[5], 4, 8, at[1], at[1] + 0.15, at[2], at[3], CRACK, 0.02))
	end
	return parts
end

local function whole(list: { Ring }, sides: number, more: { BasePart }, mouth: number, deep: number): BasePart
	local top = list[#list].y1
	local hole = solidRing({ r0 = mouth * 0.8, y0 = top - deep, r1 = mouth, y1 = top + 0.2, color = INSIDE }, sides, 0.1)
	return join(solidRings(list, sides, 0.09, more), { hole }, true)
end

-- the lower part with a jagged edge, dark and empty inside
local function brokenOne(list: { Ring }, sides: number, more: { BasePart }, cut: number, inner: { Ring }, edge: Color3): BasePart
	local low: { Ring } = {}
	for _, ring in list do
		if ring.y0 < cut then
			table.insert(low, ring)
		end
	end
	local away = { solidRings(inner, sides, 0.1, {}) }
	table.insert(away, block(Vector3.new(6, 3, 6), CFrame.new(0, cut + 1.5, 0), edge))
	for j = 0, sides - 1 do
		for half = 0, 1 do
			local bottom = cut * random:NextNumber(0.62, 0.97)
			local a = (j + 0.25 + half / 2) / sides * 2 * math.pi
			local wide = 1.42 * math.tan(math.pi / sides) * 1.02
			table.insert(away, block(Vector3.new(1.4, 3, wide), CFrame.Angles(0, -a, 0) * CFrame.new(1.25, bottom + 1.5, 0), shade(edge, 0.08)))
		end
	end
	return join(solidRings(low, sides, 0.09, more), away, true)
end

local function shard(color: Color3, edge: Color3): BasePart -- stands, its thickness is Z
	local corners = {}
	for i, turn in { 0.7, 2.5, 3.8, 5.6 } do
		table.insert(corners, block(Vector3.new(1, 0.6, 1), CFrame.Angles(0, 0, turn) * CFrame.new(0, 0.62 + 0.06 * (i % 3), 0), edge))
	end
	return join(block(Vector3.new(0.8, 0.8, 0.14), CFrame.new(), color), corners, true)
end

local function build(): Folder
	local folder = Instance.new("Folder")
	folder.Name = NAME
	folder:SetAttribute("MadeBy", MARK)
	folder:SetAttribute("Scale", SCALE)
	local function add(name: string, solid: BasePart, middle: Vector3?)
		solid.Name = name
		solid:SetAttribute("Middle", (middle or solid.Position - PLACE) * SCALE)
		solid.Size *= SCALE
		solid.CFrame = CFrame.new()
		solid.Anchored, solid.CanCollide, solid.CanQuery, solid.CanTouch = true, false, false, false
		solid.Material = Enum.Material.SmoothPlastic
		solid.Parent = folder
	end
	local clay = clayHandles()
	table.move(clayPattern(), 1, 30, #clay + 1, clay)
	add("ClayVase", whole(CLAY_RINGS, 10, clay, 0.62, 0.45))
	add("ClayBroken", brokenOne(CLAY_RINGS, 10, clayPattern(), 2.1, rings({ { 0.35, 0.45 }, { 1.14, 1.7, INSIDE }, { 1.2, 2.4, INSIDE } }), CLAY))
	add("ClayShard", shard(CLAY, DARK_CLAY), Vector3.zero)
	add("MossyVase", whole(STONE_RINGS, 8, moss(), 1.05, 0.5))
	add("MossyBroken", brokenOne(STONE_RINGS, 8, moss(), 2, rings({ { 0.4, 0.75 }, { 1, 1.2, INSIDE }, { 1.22, 2.3, INSIDE } }), STONE))
	add("StoneShard", shard(STONE, ROCK), Vector3.zero)
	add("MossShard", shard(MOSS, STONE), Vector3.zero)
	return folder
end

local ok, made = pcall(build)
work:Destroy()
assert(ok, made)
if old then
	old:Destroy()
end
made.Parent = RS
local report = {}
for _, solid in made:GetChildren() do
	table.insert(report, `{solid.Name} {solid.ClassName} {solid.Size} {if solid:IsA("PartOperation") then solid.TriangleCount else "?"} triangles`)
end
return table.concat(report, "\n")
