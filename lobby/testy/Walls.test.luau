-- Can a player get out of the lobby? Fills the square from the start with points one stud apart, also in the air, so jumps and
-- climbing on roofs count too, and looks how far they get:   lune run lobby/testy/Walls.test.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local R = require("@lune/roblox")
local root = luau.load(fs.readFile("lobby/budowanie/LobbyMap.luau"), { debugName = "LobbyMap" })()(R)

local HALF, TOP = 135, 60 -- studs; above the roofs the wall is the same up to its top
local LIMIT = 114 -- behind the wall
local BODY = 0.6 -- the parts are this much thicker: a player is 1 stud thick, so does not fit in narrower holes
local W = 2 * HALF + 1
local solid = buffer.create(W * W * (TOP + 1))
local function index(x, y, z)
	return (y * W + z + HALF) * W + x + HALF
end
for _, p in root:GetDescendants() do
	if not (p:IsA("BasePart") and p.CanCollide) then
		continue
	end
	local f, half = p.CFrame, p.Size / 2
	local c, r, u, b = f.Position, f.RightVector, f.UpVector, f.LookVector
	local hx, hy, hz = half.X + BODY, half.Y + BODY, half.Z + BODY
	local ex = math.abs(r.X) * hx + math.abs(u.X) * hy + math.abs(b.X) * hz
	local ey = math.abs(r.Y) * hx + math.abs(u.Y) * hy + math.abs(b.Y) * hz
	local ez = math.abs(r.Z) * hx + math.abs(u.Z) * hy + math.abs(b.Z) * hz
	local wedge = p.ClassName == "WedgePart"
	local rx, ry, rz, ux, uy, uz, bx, by, bz = r.X, r.Y, r.Z, u.X, u.Y, u.Z, b.X, b.Y, b.Z
	for y = math.max(0, math.ceil(c.Y - ey)), math.min(TOP, math.floor(c.Y + ey)) do
		for z = math.max(-HALF, math.ceil(c.Z - ez)), math.min(HALF, math.floor(c.Z + ez)) do
			for x = math.max(-HALF, math.ceil(c.X - ex)), math.min(HALF, math.floor(c.X + ex)) do
				local dx, dy, dz = x - c.X, y - c.Y, z - c.Z
				local lx, ly, lz = dx * rx + dy * ry + dz * rz, dx * ux + dy * uy + dz * uz, -(dx * bx + dy * by + dz * bz)
				if math.abs(lx) <= hx and math.abs(ly) <= hy and math.abs(lz) <= hz and (not wedge or ly / hy <= lz / hz) then
					buffer.writeu8(solid, index(x, y, z), 1)
				end
			end
		end
	end
end

local start = root:FindFirstChild("Start", true).CFrame.Position
local queue = { index(math.round(start.X), math.round(start.Y) + 4, math.round(start.Z)) }
assert(buffer.readu8(solid, queue[1]) == 0, "the start is inside a part")
buffer.writeu8(solid, queue[1], 2)
local farthest, where = 0, ""
local head = 1
while head <= #queue do
	local i = queue[head]
	head += 1
	local x, z, y = i % W - HALF, i // W % W - HALF, i // (W * W)
	local far = math.sqrt(x * x + z * z)
	if far > farthest then
		farthest, where = far, `{x}, {y}, {z}`
	end
	if math.abs(x) == HALF or math.abs(z) == HALF then
		break
	end
	for _, d in { 1, -1, W, -W, W * W, -W * W } do
		local j = i + d
		if j >= 0 and j < W * W * (TOP + 1) and buffer.readu8(solid, j) == 0 then
			buffer.writeu8(solid, j, 2)
			table.insert(queue, j)
		end
	end
end
assert(farthest < LIMIT, `a hole in the wall: a player gets {farthest} studs away, at {where}`)
for _, chamber in root.Chambers:GetChildren() do -- the wall does not stand in front of the doors
	local p = chamber.Exit.CFrame.Position
	assert(buffer.readu8(solid, index(math.round(p.X), math.round(p.Y), math.round(p.Z))) == 2, chamber.Name .. " cannot be reached")
	local d = chamber.Door.CFrame:PointToWorldSpace(R.Vector3.new(0, -2, 2))
	assert(buffer.readu8(solid, index(math.round(d.X), math.round(d.Y), math.round(d.Z))) == 2, chamber.Name .. ": no way to the door")
end
print(`walls test passed: nobody gets farther than {math.round(farthest)} studs from the middle`)
process.exit(0)
