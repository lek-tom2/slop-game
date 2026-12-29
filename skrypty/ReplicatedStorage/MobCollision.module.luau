--!strict
-- ReplicatedStorage.MobCollision: the player cannot walk through the enemies.
-- Enemies have no physics. Here each one is a circle with a height, and StarterPlayerScripts.Movement asks every frame how
-- much of the player's velocity they let through. The numbers are in ReplicatedStorage.MovementConfig, "enemies".
-- A light enemy gives way: the server (SSS.Moby) moves it out of the player's circle. The player sees that about a quarter
-- of a second later, so until then `pushed` moves the enemy on his own screen (StarterPlayerScripts.MobyWidok).
-- The head of a light enemy is ground, so a hop can end on it.
-- A golem stands firm, and from its back he slides off.
local RS = game:GetService("ReplicatedStorage")
local C = require(script.Parent:WaitForChild("MovementConfig")) :: any

local MobCollision = {}

-- The table of MobyWidok, [id] = one enemy: p = its point on the ground as the server had it, nr = number of its kind,
-- wychodziOd = it is still coming out of the ground, under = it goes under the ground (StarterPlayerScripts.BoneKings writes it).
-- Only `pushed` is written here: how far it is drawn from p.
type Mob = { p: Vector3, nr: number, wychodziOd: number?, under: boolean?, pushed: Vector3? }
MobCollision.mobs = {} :: { [number]: Mob }

local TALL = 5 -- studs from the feet of the player to his head
local STAND = 0.5 -- studs: this far beyond the edge of a head he still stands on it
local OUT_RATE = 10 -- per second: how fast the overlap with a golem goes away
local ROUNDS = 3 -- over all contacts, because the way out of one enemy can lead into the next

type Kind = { radius: number, height: number, heavy: boolean }
local kinds: { [number]: Kind } = {}
local widest = 5 -- studs, the biggest radius

-- the server has changed the size of an enemy (MobyWidok calls it): read the shapes again
function MobCollision.forget()
	table.clear(kinds)
	widest = 5
end

-- the shapes come from the server with the look of the enemies
local function kindOf(number: number): Kind?
	local folder = RS:FindFirstChild("MobyWzory")
	for _, shape in if folder then folder:GetChildren() else {} do
		if shape:IsA("BasePart") and shape:GetAttribute("Numer") == number then
			local kind = {
				radius = (shape:GetAttribute("Promien") or shape.Size.X / 2) :: number,
				height = (shape:GetAttribute("WysokoscWidoku") or shape.Size.Y) :: number,
				heavy = shape:GetAttribute("Ciezki") == true,
			}
			kinds[number] = kind
			widest = math.max(widest, kind.radius)
		end
	end
	return kinds[number]
end

---------------------------------------------------------------- the enemies he can reach in this frame, not the ones above his head
type Near = { mob: Mob, top: number, radius: number, heavy: boolean }
local near: { Near } = {}
local count = 0

-- none, and all of them are drawn again where the server has them
function MobCollision.clear()
	for n = 1, count do
		near[n].mob.pushed = nil
	end
	count = 0
end

-- call it first in every frame. way: how far he can get in this frame
function MobCollision.look(feet: Vector3, way: number)
	MobCollision.clear()
	local x, z, above = feet.X, feet.Z, feet.Y + TALL
	local far = widest + C.MOB_GAP + way
	for _, mob in MobCollision.mobs do -- up to 400 every frame, so the far ones have to go quickly
		local p = mob.p
		if math.abs(p.X - x) < far and math.abs(p.Z - z) < far and p.Y < above and not mob.wychodziOd and not mob.under then
			local kind = kinds[mob.nr] or kindOf(mob.nr)
			local reach = if kind then kind.radius + C.MOB_GAP + way else 0
			if kind and math.abs(p.X - x) < reach and math.abs(p.Z - z) < reach then
				count += 1
				local one = near[count]
				if not one then
					one = {} :: any
					near[count] = one
				end
				one.mob, one.radius, one.heavy = mob, kind.radius, kind.heavy
				one.top = p.Y + kind.height
			end
		end
	end
end

-- height of the highest head under him, at most `step` above his feet
function MobCollision.head(feet: Vector3, step: number): number?
	local best: number? = nil
	for n = 1, count do
		local one = near[n]
		if one.top <= feet.Y + step and (not best or one.top > best) then
			local d = one.mob.p - feet
			if d.X * d.X + d.Z * d.Z < (one.radius + STAND) ^ 2 then
				best = one.top
			end
		end
	end
	return best
end

---------------------------------------------------------------- a way out between golems and walls
local ghost = 0 -- seconds left in which golems let him through
local stuck = 0 -- seconds

local function canLeave(feet: Vector3, ray: RaycastParams): boolean
	for n = 1, 16 do
		local angle = n / 16 * 2 * math.pi
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 2
		local free = true
		for i = 1, count do
			local one = near[i]
			if one.heavy and one.top > feet.Y then
				local d = (one.mob.p - feet) * Vector3.new(1, 0, 1)
				local closest = (d - way * math.clamp(d:Dot(way) / way:Dot(way), 0, 1)).Magnitude
				free = free and closest > math.min(one.radius + C.MOB_GAP, d.Magnitude) - 0.2
			end
		end
		if free and not workspace:Raycast(feet + Vector3.yAxis * 1.5, way * 1.5, ray) then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- velocity
local nx, nz, most = {}, {}, {} -- contacts: direction to the enemy, the highest speed that way

-- what the contacts leave of a velocity
local function held(velocity: Vector3, contacts: number): Vector3
	local x, z = velocity.X, velocity.Z
	for _ = 1, if contacts > 1 then ROUNDS else 1 do
		for n = 1, contacts do
			local over = x * nx[n] + z * nz[n] - most[n]
			if over > 0 then
				x -= nx[n] * over
				z -= nz[n] * over
			end
		end
	end
	return Vector3.new(x, 0, z)
end

-- velocity: horizontal, what he wants. knock: the push of a hit. step: an enemy whose head is at most this much above his
-- feet is not in the way. push: how fast he can push a light enemy. ray: finds walls.
-- Returns what is left of the velocity, and the velocity that others give him: the hit, and golems that came too close.
function MobCollision.limit(
	velocity: Vector3,
	knock: Vector3,
	feet: Vector3,
	step: number,
	push: number,
	ray: RaycastParams,
	dt: number
): (Vector3, Vector3)
	local contacts, out, inGolem, againstGolem = 0, Vector3.zero, false, false
	for n = 1, count do
		local one = near[n]
		local d = (one.mob.p - feet) * Vector3.new(1, 0, 1)
		local distance, contact = d.Magnitude, one.radius + C.MOB_GAP
		local direction = if distance > 0.01 then d / distance elseif velocity.Magnitude > 0.01 then velocity.Unit else Vector3.xAxis
		local onTop = one.top <= feet.Y + step
		if onTop and one.heavy and one.top > feet.Y - 1 and distance < one.radius + STAND then
			out -= direction * C.MOB_OUT -- off its back
		elseif not onTop then
			local depth = math.max(contact - distance, 0)
			local give = 0
			if one.heavy then
				inGolem = inGolem or depth > 0.1
				if ghost > 0 then
					continue
				end
				out -= direction * depth * OUT_RATE
			else
				give = push * (1 - depth / contact) -- when it cannot give way, he stops
				if depth > 0 then
					one.mob.pushed = direction * depth
				end
			end
			-- does he touch it on his way in this frame?
			local way = (velocity + knock) * dt
			local closest = (d - way * math.clamp(d:Dot(way) / math.max(way:Dot(way), 1e-6), 0, 1)).Magnitude
			if closest < contact then
				contacts += 1
				nx[contacts], nz[contacts] = direction.X, direction.Z
				most[contacts] = math.max(distance - contact, 0) / dt + give
				againstGolem = againstGolem or one.heavy
			end
		end
	end

	local left = held(velocity, contacts)

	-- he pushes against a golem and gets nowhere: in a corner or between several of them he may walk through
	stuck = if againstGolem and velocity.Magnitude > 0.5 and left.Magnitude < 2 then stuck + dt else 0
	if stuck > 0.4 then
		stuck = 0
		if not canLeave(feet, ray) then
			ghost = 2
		end
	end
	ghost = if ghost > 1.6 or inGolem then math.max(ghost - dt, 0) else 0

	if out.Magnitude > C.MOB_OUT then
		out = out.Unit * C.MOB_OUT
	end
	if knock ~= Vector3.zero then -- together never faster than one of them
		local fastest = math.max(out.Magnitude, knock.Magnitude)
		out += held(left + knock, contacts) - left
		if out.Magnitude > fastest then
			out = out.Unit * fastest
		end
	end
	return left, out
end

return MobCollision
