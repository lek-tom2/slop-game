--!strict
-- StarterPlayerScripts.WeaponsView.Spear: the spears of one player. They are seen only during a stab: each one comes out of
-- the player, goes through everyone in its line, comes back and is gone again.
-- SSS.Weapons counts the hits, and RS.WeaponMotion says for both of us where the points of the spears are.
local RS = game:GetService("ReplicatedStorage")
local WeaponMotion = require(RS:WaitForChild("WeaponMotion")) :: any
local Art = require(script.Parent:WaitForChild("Art")) :: any
local Effects = require(script.Parent:WaitForChild("Effects")) :: any
local part, easeInOut = WeaponMotion.part, WeaponMotion.easeInOut

local REACH, SCALE = 16, 0.74 -- the model in this scale is right for a stab of 16 studs
local POINT = 11.2 -- studs from the point zero of the model to the point of the spear
local BESIDE, ABOVE = 1.2, 0.6 -- a stab begins so far from the middle of the player, not inside the body
local ROLL = 0.5 -- the blade is turned a little, so that it can be seen from behind
local SMALL, HOME = 0.02, 2 -- it grows from this scale and shrinks to it, its point so many studs from the player
local CATCH = 0.04 -- seconds from there, or from the way back of the last stab, into this one
local HOLD = 0.09 -- at the end of a stab it stands still for a moment
local BACK = 0.2 -- and then it comes back

type Line = { start: Vector3, direction: Vector3 } -- the way of one point, from the middle of the player
type Stab = { reach: number, time: number, lines: { Line } }
type One = {
	model: any,
	frame: CFrame, scale: number, -- where it was drawn last, from the middle of the player; scale 0 = it is not seen
	from: CFrame, fromScale: number, -- the same at the beginning of the stab
}

local Spear = {}
Spear.__index = Spear

function Spear.new(folder: Instance)
	local self = setmetatable({
		folder = folder,
		spears = {} :: { One }, -- as many as stabbed the last time
		scale = SCALE,
		stab = nil :: Stab?, -- the present one; without it nothing is seen
		age = 0, -- seconds since its beginning
		shed = 0, -- pixels are already out for this part of the stab
		dusty = false,
	}, Spear)
	self:count(1)
	return self
end

export type Spear = typeof(Spear.new(nil :: any))

-- at the end of the stab the point is where SSS.Weapons has it: offset + direction * reach
local function lineOf(direction: Vector3, offset: Vector3, reach: number): Line
	local beside = if offset.Magnitude > 0.1 then offset else direction:Cross(Vector3.yAxis).Unit * -BESIDE
	local start = beside + Vector3.new(0, ABOVE, 0)
	return { start = start, direction = (offset + direction * reach - start).Unit }
end

-- the spear on its line, its point so many studs from the player
local function onLine(line: Line, point: number, scale: number): CFrame
	return CFrame.lookAlong(line.start + line.direction * (point - POINT * scale), line.direction)
		* CFrame.Angles(0, 0, ROLL)
		* CFrame.Angles(-math.pi / 2, 0, 0)
end

function Spear.count(self: Spear, count: number)
	for i = #self.spears + 1, count do
		local model = Art.model("Spear")
		Art.show(model, false)
		model.part.Parent = self.folder
		self.spears[i] = { model = model, frame = CFrame.identity, scale = 0, from = CFrame.identity, fromScale = 0 }
	end
	for i = #self.spears, count + 1, -1 do
		self.spears[i].model.part:Destroy()
		self.spears[i] = nil
	end
end

function Spear.attack(self: Spear, look: any, onGround: boolean)
	local lines = {}
	for i, spear in look.spears do
		lines[i] = lineOf(spear.direction, spear.offset, look.reach)
	end
	self.stab = { reach = look.reach, time = look.time, lines = lines }
	self.scale = look.reach / REACH * SCALE
	self.age, self.shed, self.dusty = 0, 0, onGround
	self:count(#lines)
	for i, one in self.spears do
		if one.scale > 0 then -- the last stab can still be seen
			one.from, one.fromScale = one.frame, one.scale
		else
			one.from, one.fromScale = onLine(lines[i], HOME, SMALL), SMALL
		end
		Art.show(one.model, true)
	end
end

-- pixels and dust on the way the points have made since the last frame, a big spark at its end
local function shedPixels(self: Spear, stab: Stab, at: Vector3)
	local u = math.min(1, self.age / stab.time)
	if u <= self.shed then
		return
	end
	local share = (u - self.shed) / math.sqrt(#stab.lines) -- the more spears, the fewer for each
	local from, to = stab.reach * WeaponMotion.stab(self.shed), stab.reach * WeaponMotion.stab(u)
	for _, line in stab.lines do
		local way = CFrame.lookAlong(at + line.start + line.direction * (from + to) / 2, line.direction)
		Effects.emit("Violet", way, 26 * share, Vector3.new(1.6, 1.4, to - from))
		if self.dusty then
			Effects.emit("Dust", way - Vector3.new(0, 3.1, 0), 12 * share, Vector3.new(2, 0.4, to - from))
		end
		if u == 1 then
			Effects.emit("VioletFlash", way * CFrame.new(0, 0, (from - to) / 2 - 0.6), 1)
		end
	end
	self.shed = u
end

-- at = the middle of the player, move = puts a part in a place
function Spear.update(self: Spear, dt: number, at: Vector3, move: (BasePart, CFrame) -> ())
	local stab = self.stab
	if not stab then
		return
	end
	self.age += dt
	local x = self.age
	if x >= stab.time + HOLD + BACK then
		self:stop()
		return
	end
	shedPixels(self, stab, at)
	local back = part(x, stab.time + HOLD, stab.time + HOLD + BACK)
	local point = stab.reach * WeaponMotion.stab(x / stab.time)
	if back > 0 then
		point += (HOME - point) * easeInOut(back)
	elseif x > stab.time then
		point += 0.5 * math.sin((x - stab.time) / HOLD * math.pi)
	end
	local scale, caught = math.max(SMALL, self.scale * (1 - back ^ 3)), math.min(1, x / CATCH)
	for i, one in self.spears do
		one.frame = one.from:Lerp(onLine(stab.lines[i], point, scale), caught)
		one.scale = one.fromScale + (scale - one.fromScale) * caught
		Art.shine(one.model, caught == 1 and x < stab.time)
		Art.glow(one.model, 0.7 + 1.1 * (1 - back))
		move(one.model.part, Art.place(one.model, one.frame + at, one.scale))
	end
end

function Spear.stop(self: Spear)
	if self.stab then
		self.stab = nil
		for _, one in self.spears do
			one.scale = 0
			Art.show(one.model, false)
			Art.shine(one.model, false)
		end
	end
end

function Spear.destroy(self: Spear)
	self:count(0)
end

return Spear
