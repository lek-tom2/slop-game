--!strict
-- StarterPlayerScripts.WeaponsView.Spear: the spears of one player. Between the stabs they stand in the air at the left side
-- of the player, spread like a fan. Just before a stab each one takes aim at its own enemy, then it goes through everyone in
-- the line and comes back.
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
local REST_SCALE = 0.72 -- between the stabs they are smaller
local CATCH = 0.04 -- seconds from wherever it is into the stab
local HOLD = 0.09 -- at the end of a stab it stands still for a moment
local BACK = 0.2 -- and then it comes back
local WIND = 0.17 -- it takes aim so long before the next stab
local LOST = 0.25 -- and waits so long when the stab does not come
local APART = 0.97 -- two spears take aim at different enemies when the cosinus between them is smaller

type Line = { start: Vector3, direction: Vector3 } -- the way of one point, from the middle of the player
type Stab = { cooldown: number, reach: number, time: number, lines: { Line } }
type One = {
	model: any,
	frame: CFrame, scale: number, -- where it was drawn last, from the middle of the player
	from: CFrame, fromScale: number, -- the same at the beginning of the stab
}

local Spear = {}
Spear.__index = Spear

function Spear.new(folder: Instance)
	local self = setmetatable({
		folder = folder,
		spears = {} :: { One }, -- as many as stabbed the last time
		scale = SCALE,
		stab = nil :: Stab?, -- the last one, until all of them are back
		age = 0, -- seconds since its beginning
		shed = 0, -- pixels are already out for this part of the stab
		dusty = false,
		aims = nil :: { Line }?, -- of the next stab
	}, Spear)
	self:count(1)
	return self
end

export type Spear = typeof(Spear.new(nil :: any))

-- between the stabs, from the middle of the player; left = how much more to the left because of the cards in the hand
local function rest(i: number, clock: number, left: number): CFrame
	local lean = 0.12 + 0.2 * (i - 1)
	local x = -2.4 - left - 0.5 * (i - 1) - 3.1 * math.sin(lean)
	return CFrame.new(x, 2.1 + math.sin(clock * 3 + i * 2) * 0.25, 0.8 + 0.3 * i) * CFrame.Angles(-0.12, 0, lean)
end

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

-- Who the next stab will most likely go at: the nearest enemies, each in another direction. SSS.Weapons decides that, but the
-- spears turn there already.
local function takeAim(enemies: { [any]: any }, at: Vector3, reach: number, count: number): { Line }?
	local near = {}
	for _, enemy in enemies do
		local to = enemy.p + Vector3.new(0, 2.9, 0) - at
		local distance = to.Magnitude
		if distance > 0.1 and distance < reach + 1.5 then
			table.insert(near, { direction = to / distance, distance = distance })
		end
	end
	table.sort(near, function(a, b)
		return a.distance < b.distance
	end)
	local aims, chosen = {}, {}
	for _, e in near do
		local free = #aims < count
		for _, direction in chosen do
			free = free and direction:Dot(e.direction) < APART
		end
		if free then
			table.insert(chosen, e.direction)
			table.insert(aims, lineOf(e.direction, Vector3.zero, reach))
		end
	end
	local found = #aims
	for i = found + 1, if found > 0 then count else 0 do -- fewer enemies than spears
		aims[i] = aims[(i - 1) % found + 1]
	end
	return if found > 0 then aims else nil
end

function Spear.count(self: Spear, count: number)
	for i = #self.spears + 1, count do
		local model = Art.model("Spear")
		model.part.Parent = self.folder
		self.spears[i] = { model = model, frame = rest(i, 0, 0), scale = REST_SCALE * self.scale, from = CFrame.identity, fromScale = 1 }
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
	self.stab = { cooldown = look.cooldown, reach = look.reach, time = look.time, lines = lines }
	self.scale = look.reach / REACH * SCALE
	self.age, self.shed, self.dusty, self.aims = 0, 0, onGround, nil
	self:count(#lines)
	for _, one in self.spears do
		one.from, one.fromScale = one.frame, one.scale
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

-- stand = where the player is (as in WeaponsView), enemies = the table of MobyWidok, move = puts a part in a place
function Spear.update(self: Spear, dt: number, stand: any, enemies: { [any]: any }, move: (BasePart, CFrame) -> ())
	self.age += dt
	local at, big = stand.at, self.scale
	local stab, x = self.stab, self.age
	local left, wind = math.huge, WIND -- to the next stab, if there is somebody to stab
	if stab then
		left, wind = stab.cooldown - x, math.min(WIND, (stab.cooldown - stab.time) * 0.7)
		if left > 0 and left < wind and not self.aims then
			self.aims = takeAim(enemies, at, stab.reach, #self.spears)
		elseif left < -LOST - BACK then
			self.stab, self.aims, stab = nil, nil, nil
		end
		if stab then
			shedPixels(self, stab, at)
		end
	end
	for i, one in self.spears do
		local frame, scale, hot = stand.turn * rest(i, stand.clock, stand.left), big * REST_SCALE, 0
		if stab and x < stab.time + HOLD + BACK then
			local point, back = stab.reach * WeaponMotion.stab(x / stab.time), 0
			if x > stab.time + HOLD then
				back = part(x, stab.time + HOLD, stab.time + HOLD + BACK)
				point -= 9 * big * easeInOut(back)
			elseif x > stab.time then
				point += 0.5 * math.sin((x - stab.time) / HOLD * math.pi)
			end
			local out, outScale = onLine(stab.lines[i], point, big), big
			if x < CATCH then
				out, outScale = one.from:Lerp(out, x / CATCH), one.fromScale + (big - one.fromScale) * x / CATCH
			end
			frame, scale, hot = out:Lerp(frame, back ^ 3), outScale + (scale - outScale) * back ^ 3, 1 - back
		end
		local aim = stab and self.aims and self.aims[i]
		if stab and aim then
			local u, late = part(wind - left, 0, wind), part(-left, LOST, LOST + BACK)
			local share = easeInOut(math.min(1, u * 1.25)) * (1 - easeInOut(late))
			frame = frame:Lerp(onLine(aim, stab.reach * WeaponMotion.stab(0), big), share)
			scale += (big - scale) * share
			hot = math.max(hot, u * (1 - late))
		end
		one.frame, one.scale = frame, scale
		Art.shine(one.model, stab ~= nil and x >= CATCH and x < stab.time)
		Art.glow(one.model, 0.7 + 1.1 * hot)
		move(one.model.part, Art.place(one.model, frame + at, scale))
	end
end

-- a dead player has no spears
function Spear.show(self: Spear, visible: boolean)
	for _, one in self.spears do
		Art.show(one.model, visible)
		if not visible then
			Art.shine(one.model, false)
		end
	end
	if not visible then
		self.stab, self.aims = nil, nil
	end
end

function Spear.destroy(self: Spear)
	self:count(0)
end

return Spear
