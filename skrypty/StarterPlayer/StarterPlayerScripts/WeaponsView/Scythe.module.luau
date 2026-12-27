--!strict
-- StarterPlayerScripts.WeaponsView.Scythe: the scythe of one player. Between the cuts it hangs in the air at their right
-- hand; just before the next one it goes back like for a swing, then cuts and leaves a green crescent of light behind.
-- SSS.Weapons counts the hits, and RS.WeaponMotion says for both of us where the blade is.
-- Angles go round the player: 0 = in the direction of the cut, growing clockwise when seen from above.
local RS = game:GetService("ReplicatedStorage")
local WeaponMotion = require(RS:WaitForChild("WeaponMotion")) :: any
local Art = require(script.Parent:WaitForChild("Art")) :: any
local Effects = require(script.Parent:WaitForChild("Effects")) :: any

local REACH = 15.4 -- studs from the player to the edge of the blade, for size 1
local GRIP = 7.4 -- the player holds the end of the handle, so far from the middle of the model
local AHEAD = 0.52 -- the blade is so far (as an angle) in front of the handle
-- from the middle of the player: at the right hand, the blade turned outwards, so that it does not hide who is in front
local REST = CFrame.new(3.6, 1.6, 1.6) * CFrame.Angles(0, math.pi + 0.35, 0) * CFrame.Angles(0, 0, 0.28) * CFrame.Angles(-0.08, 0, 0)
local REST_SCALE = 0.6
local CATCH = 0.05 -- seconds from wherever it is into the cut
local WIND = 0.17 -- it goes back so long before a cut
local HOLD = 0.25 -- and waits so long when the cut does not come
local WAIT, BACK = 0.1, 0.34 -- after a cut it stands still, then goes back to the hand
local TURNS = 9 -- how fast it follows when the player turns
local LATE = 0.25 -- the news about a hit comes at most this much after the cut
local PAST = 0.3 -- seconds: the server sees a running player late, so it counts hits from where they were up to so long ago
local FLAT = Vector3.new(1, 0, 1)
local LONGEST = 2.5 -- radians, the crescent in its frames 0-9; in 10-15 it falls apart
local STEP = 0.28 -- radians, a piece of the way on which the blade loses pixels in one place

type Look = { cooldown: number, direction: Vector3, side: number, size: number, time: number, arc: number }

local Scythe = {}
Scythe.__index = Scythe

function Scythe.new(folder: Instance)
	local model, light = Art.model("Scythe"), Art.flat("ScytheCut")
	model.part.Parent, light.part.Parent = folder, folder
	return setmetatable({
		model = model, light = light,
		clock = math.random() * 10, -- for the slow movement up and down
		yaw = nil :: number?,
		at = nil :: Vector3?, velocity = Vector3.zero, -- of the player, on the ground
		size = 1,
		cut = nil :: Look?, -- the last one, until the scythe is back at the hand
		age = 0, -- seconds since its beginning
		shed = 0, -- the blade has already lost pixels as far as this part of the cut
		dusty = false,
		target = nil :: any, -- the enemy it takes aim at before the next cut
		-- where it was drawn last, from the middle of the player
		frame = REST, scale = REST_SCALE,
		from = REST, fromScale = REST_SCALE, -- the same at the beginning of the cut
	}, Scythe)
end

export type Scythe = typeof(Scythe.new(nil :: any))

local function part(x: number, from: number, to: number): number
	return math.clamp((x - from) / (to - from), 0, 1)
end

local function easeInOut(u: number): number
	return if u < 0.5 then 2 * u * u else 1 - (2 - 2 * u) ^ 2 / 2
end

-- the scythe held out so that its blade is at this angle
local function held(direction: Vector3, side: number, angle: number, scale: number, roll: number): CFrame
	return CFrame.lookAlong(Vector3.zero, direction)
		* CFrame.Angles(0, math.pi / 2 - angle - side * AHEAD, 0)
		* CFrame.Angles(0, 0, -math.pi / 2)
		* CFrame.Angles(0, -side * math.pi / 2 + roll, 0)
		* CFrame.new(0, GRIP * scale, 0)
end

local function bladeAngle(cut: Look, u: number): number
	return cut.side * cut.arc * (0.5 - WeaponMotion.cut(u))
end

function Scythe.attack(self: Scythe, look: Look, onGround: boolean)
	self.from, self.fromScale = self.frame, self.scale
	self.cut, self.age, self.shed, self.dusty = look, 0, 0, onGround
	self.size, self.target = look.size, nil
end

-- pixels off the blade and dust under it, on the way it has made since the last frame
local function shedPixels(self: Scythe, cut: Look, at: Vector3)
	local u = math.min(1, self.age / cut.time)
	if u <= self.shed then
		return
	end
	local base = CFrame.lookAlong(at, cut.direction)
	local from, to = bladeAngle(cut, self.shed), bladeAngle(cut, u)
	local steps = math.ceil(math.abs(to - from) / STEP)
	local size = cut.size
	local share = math.abs(to - from) / steps / cut.arc -- one place gives this part of all pixels
	local long = math.abs(to - from) / steps * 12.2 * size
	for i = 1, steps do
		local angle = from + (to - from) * (i - 0.5) / steps
		-- a box along the blade (its X); its front looks where the blade goes
		local blade = base * CFrame.Angles(0, -angle, 0) * CFrame.new(0, 0, -12.2 * size) * CFrame.Angles(0, cut.side * math.pi / 2, 0)
		Effects.emit("Soul", blade, 46 * share, Vector3.new(6.4 * size, 1.2, long))
		if self.dusty then
			Effects.emit("Dust", blade * CFrame.new(0, -2.4, 0), 16 * share, Vector3.new(6 * size, 0.4, long))
		end
	end
	self.shed = u
end

local function drawLight(self: Scythe, cut: Look, at: Vector3, move: (BasePart, CFrame) -> ())
	local x, time, light = self.age, cut.time, self.light
	local falling = part(x, 0.95 * time, time + 0.2)
	if falling >= 1 then
		Art.frame(light, nil)
		return
	end
	local u = math.min(1, x / time)
	local frame
	if falling > 0 then
		frame = 10 + math.min(5, math.floor(falling * 6))
	else
		local length = math.min(cut.arc * WeaponMotion.cut(u) + 0.1, LONGEST)
		frame = math.clamp(math.ceil(length / LONGEST * 10) - 1, 0, 9)
	end
	Art.scale(light, cut.size)
	Art.frame(light, frame, cut.side < 0)
	move(light.part, CFrame.lookAlong(at, cut.direction) * CFrame.Angles(0, cut.side * 0.06 - bladeAngle(cut, u), 0))
end

-- nearest enemy the scythe could reach
local function nearestEnemy(enemies: { [any]: any }, at: Vector3, reach: number): any
	local best, bestDistance = nil, reach
	for _, enemy in enemies do
		local distance = (enemy.p - at).Magnitude
		if distance < bestDistance then
			best, bestDistance = enemy, distance
		end
	end
	return best
end

-- root = HumanoidRootPart of the player, enemies = the table of MobyWidok, move = puts a part in a place
function Scythe.update(self: Scythe, dt: number, root: BasePart, enemies: { [any]: any }, move: (BasePart, CFrame) -> ())
	self.clock += dt
	local at, look = root.Position, root.CFrame.LookVector
	if dt > 0 then
		self.velocity = self.velocity:Lerp((at - (self.at or at)) * FLAT / dt, 1 - math.exp(-20 * dt))
		self.at = at
	end
	local yaw = math.atan2(-look.X, -look.Z)
	local old = self.yaw or yaw
	old += ((yaw - old + math.pi) % (2 * math.pi) - math.pi) * (1 - math.exp(-TURNS * dt))
	self.yaw = old

	local frame = CFrame.Angles(0, old, 0) * CFrame.new(0, math.sin(self.clock * 3) * 0.3, 0) * REST
	local scale = REST_SCALE * math.sqrt(self.size)
	local hot = 0 -- how much brighter it glows
	local cut = self.cut
	if cut then
		self.age += dt
		local x, time = self.age, cut.time
		local left = cut.cooldown - x -- to the next cut, if there is somebody to cut
		shedPixels(self, cut, at)
		drawLight(self, cut, at, move)

		if x < time + WAIT + BACK then
			local swung, back
			if x < time then
				local u = x / time
				swung = held(cut.direction, cut.side, bladeAngle(cut, u), cut.size, math.sin(u * math.pi) * 0.14 * cut.side)
				if x < CATCH then
					swung = self.from:Lerp(swung, x / CATCH)
				end
				back = 0
			else -- the blade goes a little too far
				local over = 0.42 * math.sin(math.min(1, (x - time) / 0.12) * math.pi / 2)
				swung = held(cut.direction, cut.side, -cut.side * (cut.arc / 2 + over), cut.size, 0)
				back = easeInOut(part(x, time + WAIT, time + WAIT + BACK))
			end
			local swungScale = if x < CATCH then self.fromScale + (cut.size - self.fromScale) * x / CATCH else cut.size
			frame, scale = swung:Lerp(frame, back), swungScale + (scale - swungScale) * back
			hot = 1 - part(x, time, time + 0.35)
		end

		if left < WIND then
			if not self.target and left > 0 then
				self.target = nearestEnemy(enemies, at, REACH * cut.size + 1.5)
			end
			local late = part(-left, HOLD, HOLD + BACK)
			local target = self.target
			if target and late < 1 then
				local to = (target.p - at) * Vector3.new(1, 0, 1)
				local direction = if to.Magnitude > 0.1 then to.Unit else cut.direction
				local u = part(WIND - left, 0, WIND)
				local side = -cut.side
				local swing = math.sin(u * math.pi)
				local back = held(direction, side, side * (cut.arc / 2 + 0.5 * swing), cut.size, 0) + Vector3.new(0, 1.1 * swing, 0)
				local share = easeInOut(math.min(1, u / 0.85)) * (1 - easeInOut(late))
				frame, scale = frame:Lerp(back, share), scale + (cut.size - scale) * share
				hot = math.max(hot, u * (1 - late))
			elseif x > time + WAIT + BACK and left < 0 then
				self.cut, self.target = nil, nil
				Art.frame(self.light, nil)
			end
		end
	end
	self.frame, self.scale = frame, scale
	Art.glow(self.model, 0.8 + 0.9 * hot)
	move(self.model.part, Art.place(self.model, frame + at, scale))
end

-- What the cut does to an enemy in this place: where it throws the enemy, how the wound goes (normal of the plane) and
-- which sparks fly. nil = it was not this cut.
function Scythe.blow(self: Scythe, at: Vector3, enemy: Vector3, radius: number): any
	local cut = self.cut
	if not cut or self.age > cut.time + LATE then
		return nil
	end
	local to, past = (enemy - at) * FLAT, self.velocity * PAST
	local back = if past.Magnitude > 0.1 then math.clamp(-to:Dot(past) / past:Dot(past), 0, 1) else 0
	if (to + past * back).Magnitude > REACH * cut.size + radius + 2 then
		return nil
	end
	local angle = math.atan2(to.Z, to.X)
	local c, s = math.cos(angle), math.sin(angle)
	return {
		push = Vector3.new(12 * cut.side * s, 6, -12 * cut.side * c),
		normal = Vector3.new(-0.18 * c, 1, -0.18 * s).Unit,
		sparks = "GreenStar", pixels = "SoulUp",
	}
end

-- a dead player has no scythe
function Scythe.show(self: Scythe, visible: boolean)
	local transparency = if visible then 0 else 1
	if self.model.part.Transparency ~= transparency then
		self.model.part.Transparency = transparency
	end
	if not visible then
		self.at, self.velocity = nil, Vector3.zero -- the next life begins somewhere else
	end
	if not visible and self.cut then
		self.cut, self.target = nil, nil
		Art.frame(self.light, nil)
	end
end

function Scythe.destroy(self: Scythe)
	self.model.part:Destroy()
	self.light.part:Destroy()
end

return Scythe
