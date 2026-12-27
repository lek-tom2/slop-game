--!strict
-- StarterPlayerScripts.WeaponsView.Revolver: the gun of one player. There is only one, however many bullets it shoots. It comes
-- out with a twirl, turns to one enemy after another, shoots and is gone again. SSS.Weapons says when and at whom; the bullets
-- are drawn by Flying, from the place that shoot() returns.
local RS = game:GetService("ReplicatedStorage")
local WeaponMotion = require(RS:WaitForChild("WeaponMotion")) :: any
local Art = require(script.Parent:WaitForChild("Art")) :: any
local Effects = require(script.Parent:WaitForChild("Effects")) :: any
local part, easeInOut = WeaponMotion.part, WeaponMotion.easeInOut

local SCALE, SMALL = 0.54, 0.05 -- it grows from the small one
local FAR, ABOVE = 2.35, 0.87 -- studs from the middle of the player to the gun
local MUZZLE = Vector3.new(0, 0.62, -4.3) -- these three in the space of the model
local DRUM, HAMMER = Vector3.new(0, 0.1, 0.05), Vector3.new(0, 0.85, 1.2)
local CHAMBER = math.pi / 3 -- the drum turns so far with every shot
local COCKED = 0.85 -- so far the hammer goes back before a shot
local HOLD, AWAY = 0.2, 0.14 -- seconds: it waits so long after its last shot, and then it goes away
local KICK = 15 -- the bigger, the sooner it is still again after a shot
local TAU = 2 * math.pi

local Revolver = {}
Revolver.__index = Revolver

function Revolver.new(folder: Instance)
	local self = setmetatable({
		gun = Art.model("Revolver"), drum = Art.model("RevolverDrum"), hammer = Art.model("RevolverHammer"),
		directions = {} :: { Vector3 }, -- to the enemies of this attack
		next = 1, -- the number of the next shot
		draw = 0, gap = 0, -- seconds before the first shot and from one to the next
		age = nil :: number?, -- seconds since the beginning of the attack; without it the gun is not seen
		twirls = false, -- it was not out when the attack began
		lowered = 0, -- how far it had already gone away then (0-1)
		yaw = 0, pitch = 0, -- where it points
		fromYaw = 0, fromPitch = 0, turnedAt = 0, -- the same when it began to turn to the next enemy, and when that was
		shotAt = -math.huge, shots = 0, -- the last one, and all of them
	}, Revolver)
	for _, model in { self.gun, self.drum, self.hammer } do
		Art.show(model, false)
		model.part.Parent = folder
	end
	return self
end

export type Revolver = typeof(Revolver.new(nil :: any))

local function anglesOf(direction: Vector3): (number, number)
	return math.atan2(-direction.X, -direction.Z), math.asin(math.clamp(direction.Y, -1, 1))
end

-- the frame of the gun: out = 0-1, how much of it has come out, twist = around its trigger, kick = 0-1
local function pose(self: Revolver, at: Vector3, out: number, twist: number, kick: number): CFrame
	return CFrame.new(at)
		* CFrame.Angles(0, self.yaw, 0)
		* CFrame.new(0, ABOVE + 0.2 * kick - 1.2 * (1 - out), 0.6 * kick - FAR)
		* CFrame.Angles(self.pitch + 0.55 * kick + twist, 0, 0)
end

local function turnFromHere(self: Revolver, age: number)
	self.fromYaw, self.fromPitch, self.turnedAt = self.yaw, self.pitch, age
end

function Revolver.attack(self: Revolver, look: any)
	local age = self.age
	self.twirls, self.lowered = not age, 0
	if age then
		local over = self.draw + (#self.directions - 1) * self.gap + HOLD
		self.lowered = part(age, over, over + AWAY)
	else
		self.yaw, self.pitch = anglesOf(look.directions[1])
	end
	self.directions, self.draw, self.gap, self.next = look.directions, look.draw, look.gap, 1
	self.shotAt -= age or 0
	self.age = 0
	turnFromHere(self, 0)
	for _, model in { self.gun, self.drum, self.hammer } do
		Art.show(model, true)
	end
end

-- A bullet has left the gun. Returns where it is seen for the first time; at = the middle of the player.
function Revolver.shoot(self: Revolver, look: any, at: Vector3): Vector3?
	local age = self.age
	if not age then
		return nil
	end
	local way = look.thrown[1].points[2] - at - Vector3.new(0, ABOVE + MUZZLE.Y * SCALE, 0)
	if way.Magnitude > 0.1 then
		self.yaw, self.pitch = anglesOf(way.Unit) -- the enemy has moved since the beginning of the attack
	end
	self.next = look.shot + 1
	self.shots += 1
	self.shotAt = age
	turnFromHere(self, age)
	local muzzle = pose(self, at, 1, 0, 0) * CFrame.new(MUZZLE * SCALE)
	Effects.emit("MuzzleFlash", muzzle * CFrame.new(0, 0, -0.6), 1)
	Effects.emit("Fire", muzzle, 15, Vector3.one * 0.5)
	Effects.emit("Smoke", muzzle, 5, Vector3.one * 0.6)
	return muzzle.Position
end

-- at = the middle of the player, move = puts a part in a place
function Revolver.update(self: Revolver, dt: number, at: Vector3, move: (BasePart, CFrame) -> ())
	if not self.age then
		return
	end
	local age = self.age + dt
	self.age = age
	local over = self.draw + (#self.directions - 1) * self.gap + HOLD
	if age >= over + AWAY then
		self:stop()
		return
	end
	-- to the next enemy; it points at him a moment before the shot
	local goal, shot = self.directions[self.next], self.draw + (self.next - 1) * self.gap
	if goal then
		local yaw, pitch = anglesOf(goal)
		local last = if self.next == 1 then 0 else self.gap
		local turned = easeInOut(part(age, self.turnedAt + 0.25 * last, math.max(shot - 0.12 * self.gap, self.turnedAt + 0.3 * last + 0.001)))
		self.yaw = self.fromYaw + ((yaw - self.fromYaw + math.pi) % TAU - math.pi) * turned
		self.pitch = self.fromPitch + (pitch - self.fromPitch) * turned
	end
	local u = part(age, 0, math.max(0.01, self.draw * 0.8))
	local out = if self.twirls then 1 - (1 - u) ^ 2 else 1
	local lowered = math.max(self.lowered * (1 - u), part(age, over, over + AWAY))
	local since = age - self.shotAt
	local kick = math.min(1, since / 0.012) * math.exp(-KICK * since)

	local frame = pose(self, at, out, (out - 1) * TAU - 2.2 * lowered ^ 2, kick)
	local scale = SCALE * math.max(SMALL, math.min(out, 1 - lowered ^ 3))
	local turn = (self.shots - 1 + easeInOut(part(since, 0.015, 0.08))) * CHAMBER
	local cocked = if goal then part(age, shot - 0.07, shot - 0.02) else 0
	move(self.gun.part, Art.place(self.gun, frame, scale))
	move(self.drum.part, Art.place(self.drum, frame * CFrame.new(DRUM * scale) * CFrame.Angles(0, 0, turn), scale))
	move(self.hammer.part, Art.place(self.hammer, frame * CFrame.new(HAMMER * scale) * CFrame.Angles(-COCKED * cocked, 0, 0), scale))
end

function Revolver.stop(self: Revolver)
	if self.age then
		self.age, self.shotAt = nil, -math.huge
		for _, model in { self.gun, self.drum, self.hammer } do
			Art.show(model, false)
		end
	end
end

function Revolver.destroy(self: Revolver)
	for _, model in { self.gun, self.drum, self.hammer } do
		model.part:Destroy()
	end
end

return Revolver
