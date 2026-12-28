-- Run by hand in Edit: makes ReplicatedStorage.TotemMeshes, the rune obelisk of the boss totems (the fifth look, chosen by the
-- owner), in separate solids because they move: Base, Segment1 to 3 with Runes1 to 3, Tip, Stone with Marks, Disc and Ring.
-- Made of parts with a texture that is already in the place, nothing is uploaded. StarterPlayerScripts.BossTotemsView puts them
-- together. Safe to run again: it takes away only what it has made itself.
local RS = game:GetService("ReplicatedStorage")

local NAME, MARK = "TotemMeshes", "budowanie/TotemMeshes.build"
local PLACE = Vector3.new(1150, 60, 480) -- the work is done here, outside the map
-- the texture is darker than white, so these are lighter than what one sees (about #7d8290, #474b59 and #4e9a3a)
local STONE, DARK, MOSS = Color3.fromRGB(196, 204, 226), Color3.fromRGB(112, 118, 142), Color3.fromRGB(120, 226, 92)

local old = RS:FindFirstChild(NAME)
assert(not old or old:GetAttribute("MadeBy") == MARK, `ReplicatedStorage has another {NAME}, nothing was changed`)
local work = Instance.new("Folder")
work.Name, work.Archivable = "_TotemWork", false
work.Parent = workspace

local function block(size: Vector3, frame: CFrame, color: Color3, shape: Enum.PartType?): BasePart
	local part = Instance.new("Part")
	part.Anchored, part.Material, part.Color, part.Shape = true, Enum.Material.SmoothPlastic, color, shape or Enum.PartType.Block
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Size, part.CFrame = size, frame + PLACE
	part.Parent = work
	return part
end

local function join(parts: { BasePart }, take: { BasePart }?): BasePart
	local first: any = table.remove(parts, 1)
	local rest = take or parts
	local solid = if take
		then first:SubtractAsync(rest, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise)
		else first:UnionAsync(rest, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise)
	solid.UsePartColor, solid.SmoothingAngle = false, 0
	solid.Parent = work
	first:Destroy()
	for _, part in rest do
		part:Destroy()
	end
	return solid
end

-- a solid with leaning flat walls: { angle, from the axis to the wall at the bottom, at the top }
local function leaning(size: Vector3, bottom: number, walls: { { number } }, color: Color3): BasePart
	local cutters = {}
	for _, wall in walls do
		local turn = CFrame.Angles(0, wall[1], 0)
		local lean = math.atan((wall[2] - wall[3]) / size.Y)
		table.insert(cutters, block(Vector3.new(12, 12, 4), turn * CFrame.new(0, bottom, wall[2]) * CFrame.Angles(-lean, 0, 0) * CFrame.new(0, 0, 2), color))
	end
	return join({ block(size, CFrame.new(0, bottom + size.Y / 2, 0), color) }, cutters)
end
local function tapered(size: Vector3, bottom: number, top: number, color: Color3): BasePart
	local walls = {}
	for i = 0, 3 do
		local half = (if i % 2 == 0 then size.Z else size.X) / 2
		table.insert(walls, { i * math.pi / 2, half, half * top })
	end
	return leaning(size, bottom, walls, color)
end
local function octagon(low: number, high: number, tall: number, bottom: number, color: Color3): BasePart
	local walls, flat = {}, math.cos(math.pi / 8)
	for i = 0, 7 do
		table.insert(walls, { i * math.pi / 4, low * flat, high * flat })
	end
	return leaning(Vector3.new(low * 2, tall, low * 2), bottom, walls, color)
end

local SEGMENTS = {
	{ size = Vector3.new(2.6, 2.9, 2.08), top = 0.9, color = STONE, runes = { -- a triangle with a dot
		{ 0.2, 1.35, -0.36, 1.5, -0.55 }, { 0.2, 1.35, 0.36, 1.5, 0.55 }, { 1.55, 0.2, 0, 0.95, 0 }, { 0.28, 0.28, 0, 1.3, 0.785 },
	} },
	{ size = Vector3.new(2.3, 2.3, 1.84), top = 0.88, color = DARK, runes = { -- a diamond with a dot
		{ 0.2, 0.85, 0.29, 1.45, 0.75 }, { 0.2, 0.85, 0.29, 0.88, -0.75 }, { 0.2, 0.85, -0.29, 1.45, -0.75 },
		{ 0.2, 0.85, -0.29, 0.88, 0.75 }, { 0.24, 0.24, 0, 1.16, 0 },
	} },
	{ size = Vector3.new(2, 2, 1.6), top = 0.86, color = STONE, runes = {
		{ 0.2, 1.2, -0.3, 1.05, 0 }, { 0.2, 0.8, 0.05, 1.3, 0.8 }, { 0.2, 0.8, 0.05, 0.85, -0.8 },
	} },
}

local function build(): Folder
	local folder = Instance.new("Folder")
	folder.Name = NAME
	folder:SetAttribute("MadeBy", MARK)
	-- Middle = the middle of the solid (a CFrame), seen from the point it is placed by: the ground for Base, the bottom for the others
	local function add(name: string, solid: BasePart, glows: boolean?)
		solid.Name = name
		solid:SetAttribute("Middle", solid.CFrame - PLACE)
		solid.CFrame = CFrame.new()
		solid.Anchored, solid.CanCollide, solid.CanQuery, solid.CanTouch = true, false, false, false
		if glows then
			solid.CastShadow = false
			solid.Material = Enum.Material.SmoothPlastic
			if solid:IsA("PartOperation") then
				solid.UsePartColor = true
			end
		else
			solid.Material, solid.MaterialVariant = Enum.Material.Rock, "SkalaPixel"
		end
		solid.Parent = folder
	end

	local base = { octagon(3, 2.7, 0.5, 0, DARK), octagon(2.4, 2.1, 0.5, 0.5, STONE) }
	table.insert(base, block(Vector3.new(1.5, 0.5, 0.6), CFrame.new(-1.4, 1.1, 1.35) * CFrame.Angles(0, -0.7, 0), MOSS))
	table.insert(base, block(Vector3.new(0.7, 0.35, 0.5), CFrame.new(-1.9, 0.6, 1.5) * CFrame.Angles(0, -0.9, 0), MOSS))
	local random = Random.new(5)
	for i = 1, 7 do
		local size = Vector3.new(random:NextNumber(0.3, 0.6), random:NextNumber(0.2, 0.4), random:NextNumber(0.3, 0.5))
		local around = CFrame.Angles(0, (i + random:NextNumber(-0.3, 0.3)) / 7 * 2 * math.pi, 0) * CFrame.new(0, size.Y / 2 - 0.03, random:NextNumber(3, 3.2))
		table.insert(base, block(size, around * CFrame.Angles(0, random:NextNumber(0, 3), 0), if i % 2 == 0 then DARK else STONE))
	end
	add("Base", join(base))

	for i, about in SEGMENTS do
		local size, half = about.size, about.size.Z / 2
		add("Segment" .. i, join({
			tapered(size, 0, about.top, about.color),
			block(Vector3.new(size.X + 0.2, 0.28, size.Z + 0.2), CFrame.new(0, 0.14, 0), DARK),
		}))
		local lean, bars = math.atan(half * (1 - about.top) / size.Y), {}
		for _, turn in { 0, math.pi } do
			for _, bar in about.runes do
				local wall = half * (1 - (1 - about.top) * bar[4] / size.Y)
				local frame = CFrame.Angles(0, turn, 0) * CFrame.new(bar[3], bar[4], wall + 0.02) * CFrame.Angles(-lean, 0, 0) * CFrame.Angles(0, 0, bar[5])
				table.insert(bars, block(Vector3.new(bar[1], bar[2], 0.12), frame, STONE))
			end
		end
		add("Runes" .. i, join(bars), true)
	end
	add("Tip", tapered(Vector3.new(1.6, 1.6, 1.6), 0, 0.03, STONE))

	-- a small stone, placed by its middle
	local stone = tapered(Vector3.new(0.95, 1.7, 0.4), -0.85, 0.7, STONE)
	add("Stone", stone)
	local marks = {}
	for _, turn in { 0, math.pi } do
		for _, y in { -0.3, 0, 0.3 } do
			local wall = 0.2 * (1 - 0.3 * (y + 0.85) / 1.7)
			table.insert(marks, block(Vector3.new(0.42, 0.12, 0.08), CFrame.Angles(0, turn, 0) * CFrame.new(0, y, wall + 0.02) * CFrame.Angles(0, 0, 0.45), STONE))
		end
	end
	add("Marks", join(marks), true)

	-- effects: the disc on the base, and a ring with the radius 4 that the script makes bigger
	add("Disc", block(Vector3.new(0.06, 3.5, 3.5), CFrame.new(0, 1.02, 0) * CFrame.Angles(0, 0, math.pi / 2), STONE, Enum.PartType.Cylinder), true)
	local lying = CFrame.Angles(0, 0, math.pi / 2)
	add("Ring", join({ block(Vector3.new(0.25, 8, 8), lying, STONE, Enum.PartType.Cylinder) }, { block(Vector3.new(1, 7, 7), lying, STONE, Enum.PartType.Cylinder) }), true)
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
	table.insert(report, `{solid.Name} {solid.ClassName} {solid.Size} middle {solid:GetAttribute("Middle")} {if solid:IsA("PartOperation") then solid.TriangleCount else "?"} triangles`)
end
return table.concat(report, "\n")
