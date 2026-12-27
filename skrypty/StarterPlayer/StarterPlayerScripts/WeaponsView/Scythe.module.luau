--!strict
-- StarterPlayerScripts.WeaponsView.Scythe: the scythe of one player. It is seen only during a cut: it grows out of the hands
-- of the player, cuts, leaves a green crescent of light behind and is gone again.
-- SSS.Weapons counts the hits, and RS.WeaponMotion says for both of us where the blade is. All of the scythe stays inside the
-- angle that is hit, so a bigger one reaches further but never goes further round the player.
-- Angles go round the player: 0 = in the direction of the cut, growing clockwise when seen from above.
local RS = game:GetService("ReplicatedStorage")
local WeaponMotion = require(RS:WaitForChild("WeaponMotion")) :: any
local Art = require(script.Parent:WaitForChild("Art")) :: any
local Effects = require(script.Parent:WaitForChild("Effects")) :: any
local part, easeInOut = WeaponMotion.part, WeaponMotion.easeInOut

local GRIP = 7.4 -- the player holds the end of the handle, so far from the middle of the model
local AHEAD = 0.52 -- the middle of the blade is so far (as an angle) in front of the handle...
local POINT = 0.38 -- ...and its point so far in front of the middle
local OVER = 0.1 -- after the cut the blade goes so much too far
local SMALL = 0.02 -- the scale from which it grows and to which it shrinks
local CATCH = 0.05 -- seconds from nothing, or from the end of the last cut, into this one
local WAIT, LEAVE = 0.1, 0.14 -- after a cut it stands still, then it is pulled back and disappears
local LONGEST = 2.5 -- radians, the crescent grows to it in its frames 0-9; in 10-15 it falls apart
local HEAD = 0.06 -- radians, the crescent begins so far in front of the middle of the blade
local STEP = 0.28 -- radians, a piece of the way on which the blade loses pixels in one place

type Look = { cooldown: number, direction: Vector3, side: number, size: number, time: number, arc: number }

local Scythe = {}
Scythe.__index = Scythe

function Scythe.new(folder: Instance)
	local model, light = Art.model("Scythe"), Art.flat("ScytheCut")
	Art.show(model, false)
	model.part.Parent, light.part.Parent = folder, folder
	return setmetatable({
		model = model, light = light,
		size = 1, side = 1, -- of the last cut
		cut = nil :: Look?, -- the present one; without it nothing is seen
		age = 0, -- seconds since its beginning
		shed = 0, -- the blade has already lost pixels as far as this part of the cut
		dusty = false,
		-- where it was drawn last, from the middle of the player, and where it was at the beginning of the cut
		frame = CFrame.identity, scale = SMALL,
		from = CFrame.identity, fromScale = SMALL,
	}, Scythe)
end

export type Scythe = typeof(Scythe.new(nil :: any))

-- the scythe held out so that its blade is at this angle
local function held(direction: Vector3, side: number, angle: number, scale: number, roll: number): CFrame
	return CFrame.lookAlong(Vector3.zero, direction)
		* CFrame.Angles(0, math.pi / 2 - angle - side * AHEAD, 0)
		* CFrame.Angles(0, 0, -math.pi / 2)
		* CFrame.Angles(0, -side * math.pi / 2 + roll, 0)
		* CFrame.new(0, GRIP * scale, 0)
end

-- The middle of the blade begins at one edge of the angle that is hit, and its point ends at the other one. An enemy that is
-- hit now is always between the two.
local function bladeAngle(cut: Look, u: number): number
	local way = math.max(cut.arc - POINT, cut.arc / 2)
	return cut.side * (cut.arc / 2 - way * WeaponMotion.cut(u))
end

function Scythe.attack(self: Scythe, look: Look, onGround: boolean)
	if self.cut then -- the last one can still be seen
		self.from, self.fromScale = self.frame, self.scale
	else
		self.from, self.fromScale = held(look.direction, look.side, bladeAngle(look, 0), SMALL, 0), SMALL
	end
	self.cut, self.age, self.shed, self.dusty = look, 0, 0, onGround
	self.size, self.side = look.size, look.side
	Art.show(self.model, true)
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
	local angle = bladeAngle(cut, u)
	local frame
	if falling > 0 then
		frame = 10 + math.min(5, math.floor(falling * 6))
	else -- its tail never sticks out behind the place where the cut began
		local length = math.abs(bladeAngle(cut, 0) - angle) + HEAD
		frame = math.min(9, math.floor(length / LONGEST * 10) - 1)
	end
	Art.scale(light, cut.size)
	Art.frame(light, if frame >= 0 then frame else nil, cut.side < 0)
	move(light.part, CFrame.lookAlong(at, cut.direction) * CFrame.Angles(0, cut.side * HEAD - angle, 0))
end

-- at = the middle of the player, move = puts a part in a place
function Scythe.update(self: Scythe, dt: number, at: Vector3, move: (BasePart, CFrame) -> ())
	local cut = self.cut
	if not cut then
		return
	end
	self.age += dt
	local x, time = self.age, cut.time
	if x >= time + WAIT + LEAVE then
		self:stop()
		return
	end
	shedPixels(self, cut, at)
	drawLight(self, cut, at, move)
	local frame, scale
	if x < time then
		local u, caught = x / time, math.min(1, x / CATCH)
		frame = held(cut.direction, cut.side, bladeAngle(cut, u), cut.size, math.sin(u * math.pi) * 0.14 * cut.side)
		frame, scale = self.from:Lerp(frame, caught), self.fromScale + (cut.size - self.fromScale) * caught
	else
		local over = OVER * math.sin(math.min(1, (x - time) / 0.12) * math.pi / 2)
		scale = math.max(SMALL, cut.size * (1 - easeInOut(part(x, time + WAIT, time + WAIT + LEAVE))))
		frame = held(cut.direction, cut.side, bladeAngle(cut, 1) - cut.side * over, scale, 0)
	end
	self.frame, self.scale = frame, scale
	Art.glow(self.model, 0.8 + 0.9 * (1 - part(x, time, time + 0.35)))
	move(self.model.part, Art.place(self.model, frame + at, scale))
end

-- which way the blade went through an enemy; away = from the player to the enemy, level
function Scythe.direction(self: Scythe, away: Vector3): Vector3
	return away:Cross(Vector3.yAxis) * -self.side
end

function Scythe.stop(self: Scythe)
	if self.cut then
		self.cut = nil
		Art.show(self.model, false)
		Art.frame(self.light, nil)
	end
end

function Scythe.destroy(self: Scythe)
	self.model.part:Destroy()
	self.light.part:Destroy()
end

return Scythe
