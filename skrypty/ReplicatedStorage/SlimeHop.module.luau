--!strict
-- ReplicatedStorage.SlimeHop: how the green slime moves. It squashes, jumps, stretches in the air and lands.
-- StarterPlayerScripts.MobyAnimacje plays it in place of a walk, so all slimes are in the same moment of the hop.
-- Only the picture jumps: for the server (hits, touch, collisions) the slime stays on the ground.
-- Lengths are studs of a slime with the attribute Scale 1 (2.5 wide, 1.78 tall; in the game it is Scale 2). Its front is +Z.
local SlimeHop = {}

SlimeHop.STEP = 5.4 -- how far it moves in one hop, so hops per second = speed / STEP (now 0.6 s for one)
local HEIGHT = 1.55 -- how high the hop is
local GROUND = 0.36 -- part of the hop it spends on the ground
local STAY = 0.9 -- on the ground it does not slide: while the enemy moves on, it goes from this far ahead of it to this far behind
-- { moment of the hop from 0 (landing) to 1, value }, with a smooth curve between them
local TALL = { -- height, 1 = at rest; the lower, the wider
	{ 0, 1.1 }, { 0.09, 0.62 }, { 0.17, 0.56 }, { 0.27, 0.8 }, { 0.36, 1.3 }, { 0.48, 1.22 }, { 0.66, 0.96 }, { 0.84, 1.08 }, { 0.95, 1.2 },
}
local LEAN = { { 0, -0.24 }, { 0.12, 0.42 }, { 0.24, 0.16 }, { 0.36, 0.49 }, { 0.6, 0 }, { 0.85, -0.33 } } -- how far its top leans forward
local TILT = { { 0, 5 }, { 0.08, 0 }, { 0.3, 0 }, { 0.42, -14 }, { 0.66, 0 }, { 0.9, 11 } } -- degrees, minus = nose up

local WIDER = 0.84 -- how much of the lost height goes into width (1 = the volume stays the same)
local BODY = 1.78 -- height at rest
local EDGE = { Vector3.new(0, 0, 1.18), Vector3.new(0, 0.163, 1.23) } -- the lowest edge of the mesh, front; the back is the same

-- The bones are the corners of a pyramid around the body, and every point of the mesh hangs on all four of them.
-- So where these corners go, the whole body follows: it can stretch, lean and turn with only four bones.
local CORNERS = { { "front", Vector3.new(0, 0, 3.3) }, { "left", Vector3.new(-2.86, 0, -1.65) }, { "right", Vector3.new(2.86, 0, -1.65) }, { "top", Vector3.new(0, 4.9, 0) } }

local function curve(keys: { { number } }, t: number): number
	local n = #keys
	local function key(i: number): (number, number)
		local turn = (i - 1) // n
		local k = keys[(i - 1) % n + 1]
		return k[1] + turn, k[2]
	end
	local i = 0
	for j, k in keys do
		if k[1] <= t then
			i = j
		end
	end
	local t0, v0 = key(i - 1)
	local t1, v1 = key(i)
	local t2, v2 = key(i + 1)
	local t3, v3 = key(i + 2)
	local h = t2 - t1
	local u = (t - t1) / h
	local m1, m2 = (v2 - v0) / (t2 - t0) * h, (v3 - v1) / (t3 - t1) * h
	return (2 * u ^ 3 - 3 * u ^ 2 + 1) * v1 + (u ^ 3 - 2 * u ^ 2 + u) * m1 + (3 * u ^ 2 - 2 * u ^ 3) * v2 + (u ^ 3 - u ^ 2) * m2
end

-- the bones at moment t (0-1) of a hop
local function hop(t: number): { CFrame }
	local tall, lean = curve(TALL, t), curve(LEAN, t)
	local wide = 1 + WIDER * (tall ^ -0.5 - 1)
	local turn = CFrame.Angles(math.rad(curve(TILT, t)), 0, 0)
	local middle = Vector3.new(0, BODY / 2, 0)
	local function body(p: Vector3): Vector3
		return turn * (Vector3.new(p.X * wide, p.Y * tall, p.Z * wide + lean * p.Y / BODY) - middle) + middle
	end
	local lowest = math.huge
	for _, p in EDGE do
		lowest = math.min(lowest, body(p).Y, body(p * Vector3.new(1, 1, -1)).Y)
	end
	local up, forward = 0, STAY * (1 - 2 * t / GROUND)
	if t > GROUND then
		local u = (t - GROUND) / (1 - GROUND)
		up, forward = 4 * u * (1 - u) * HEIGHT, STAY * (2 * u - 1)
	end
	local bones = {}
	for i, corner in CORNERS do
		local rest = corner[2] :: Vector3
		bones[i] = CFrame.new(body(rest) - rest + Vector3.new(0, up - lowest, forward)) * turn
	end
	return bones
end

local function rest(): { CFrame }
	return table.create(#CORNERS, CFrame.identity)
end

-- the same shape as an entry of RuchMobow, but the poses come from a function
SlimeHop.czlony = CORNERS
SlimeHop.ruchy = {
	chod = { czas = 0.6, petla = true, pose = hop, frames = 120 }, -- how many poses are prepared: enough for a new one in every frame of the game
	atak = { czas = 0.05, petla = false, pose = rest }, -- only its first pose is used: a standing slime
}
return SlimeHop
