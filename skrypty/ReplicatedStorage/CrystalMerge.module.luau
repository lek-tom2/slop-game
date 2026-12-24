-- ReplicatedStorage.CrystalMerge: how one XP crystal flies into another. Five styles, Kulki.ANIMACJA picks one (0 = none).
-- Looks only: SSS.Kulki has already added the XP up. Used by KulkiWidok, every player draws it for themselves:
--   local merges = CrystalMerge.new(folder)
--   merges:start(style, tier, newTier, part, size, position, target, targetPosition, camera, onHit) -- true: it owns the part now
--   merges:step(dt, camera, parts, frames) -- every frame; adds to the lists for BulkMoveTo
--   merges:stop(target) -- the target is going away: returns the parts that were still flying into it
-- While something flies into it, target.merge says how to draw the other crystal: shift, wide, tall (its lower tip
-- stays where it is), turn, roll, flash (all white). When over is true it is back to normal.
local CrystalMerge = {}
CrystalMerge.__index = CrystalMerge

local PIXEL = 0.13 -- side of one pixel of the crystal
local FAR = 120 -- farther from the camera there are no pixels
local MAX_MERGES, MAX_PIXELS = 16, 160 -- above that crystals just join, or lose their pixels
local AWAY = CFrame.new(0, 5000, 0)
local UP = Vector3.yAxis
local PI, sin, cos, exp, min, max = math.pi, math.sin, math.cos, math.exp, math.min, math.max
local SHADES = { -- [tier] = light, middle, dark; Neon shows them with much more contrast
	{ Color3.fromRGB(200, 220, 230), Color3.fromRGB(102, 165, 200), Color3.fromRGB(90, 126, 175) },
	{ Color3.fromRGB(215, 158, 215), Color3.fromRGB(144, 113, 215), Color3.fromRGB(120, 94, 200) },
	{ Color3.fromRGB(215, 158, 149), Color3.fromRGB(215, 104, 99), Color3.fromRGB(215, 82, 80) },
}

local function ease(q)
	return q * q * (3 - 2 * q)
end
local function wobble(x, fade, speed) -- 1 at the hit, then swings out like jelly
	return exp(-fade * x) * cos(speed * x)
end
local function noise(i) -- 0..1, always the same for the same i
	return (sin(i * 127.1) * 43758.5453) % 1
end

---------------------------------------------------------------- what a style can do with one merge
local Merge = {}
Merge.__index = Merge

-- the flying crystal: along = studs past the target (negative = still before it), up, side = to the right of its way
function Merge:fly(along, up, side, wide, tall, roll)
	self.along, self.up, self.side, self.wide, self.tall, self.roll = along, up, side, wide, tall, roll or 0
end

-- the target
function Merge:squash(s)
	local p = self.target.merge
	p.wide *= 1 + 0.8 * s
	p.tall *= 1 - s
end
function Merge:grow(s)
	local p = self.target.merge
	p.wide *= s
	p.tall *= s
end
function Merge:push(along, up, roll)
	local p = self.target.merge
	p.shift += self.way * along + UP * up
	p.roll += roll or 0
end

function Merge:place(along, up, side)
	return self.goal + self.way * along + self.right * side + UP * (up + self.rise * math.clamp(-along / self.dist, 0, 1))
end

-- a square of size x size crystal pixels, x and y = studs right and up on the screen from that place
function Merge:pixel(along, up, side, size, shade, x, y)
	if self.near then
		local at = self:place(along, up, side)
		if x then
			at += self.owner.camera.RightVector * x + self.owner.camera.UpVector * y
		end
		self.owner:pixel(at, size * PIXEL, SHADES[if self.hitDone then self.newTier else self.tier][shade])
	end
end

---------------------------------------------------------------- the five styles
-- times(dist) -> when it hits, when all is over; draw(m, t, x) -> t = seconds from the start, x = from the hit
local CROUCH = 0.18
local CHARGE = 0.45
local ORBIT = 0.95
local FLY_APART, NEXT_PIXEL = 0.16, 0.042
local TOP, TARGET_JUMP, FREEZE, FALL = 3.4, 0.34, 0.08, 0.33

local BLOCKS = { -- PIXELS: x, y of the crystal's pieces (in its pixels), size, shade; in the order they leave
	{ 3, 2, 3, 1 }, { 1, 3, 2, 1 }, { 3, -1, 3, 2 }, { 0, 5, 3, 2 }, { -1, 0, 2, 1 }, { 0, 2, 3, 3 }, { 2, -4, 3, 2 },
	{ 1, -3, 2, 1 }, { 0, -1, 3, 2 }, { -3, 2, 3, 2 }, { -3, 1, 2, 1 }, { 0, -5, 3, 3 }, { -3, -1, 3, 3 }, { -2, -4, 3, 1 },
}

local function orbitPath(m, t) -- curves in from the side, then circles faster and faster and closer and closer
	local ring, circle = min(m.dist, 2.5), m.hit - ORBIT
	if t < circle then
		local q = max(t, 0) / circle
		local r, angle = m.dist + (ring - m.dist) * ease(q), PI / 2 * q * q
		return -r * cos(angle), 0.05 * q, r * sin(angle), 0
	end
	local q = min((t - circle) / ORBIT, 1)
	local r, angle = ring * (1 - q) ^ 0.7, PI / 2 + ORBIT * (9 * q + 6.5 * q * q)
	local along = -r * cos(angle)
	return along, 0.35 + 1.1 * sin(PI * q ^ 1.3) - 0.3 * r / ring * sin(angle) - m.rise * math.clamp(-along / m.dist, 0, 1), r * sin(angle), q
end

local STYLES = {
	{ -- crouches, leaps in a high arc with a somersault and lands on top of the other, which wobbles like jelly
		name = "HOP",
		times = function(dist)
			local hit = CROUCH + 0.5 + min(dist, 150) * 0.004
			return hit, hit + 0.6
		end,
		draw = function(m, t, x)
			if t < CROUCH then
				local s = sin(t / CROUCH * PI / 2)
				m:fly(-m.dist, -0.35 * s * m.size.Y / 2, 0, 1 + 0.28 * s, 1 - 0.35 * s)
			elseif x < 0 then
				local q = (t - CROUCH) / (m.hit - CROUCH)
				local stretch, small = max(0, 1 - q * 4), 1 - 0.45 * max(0, q - 0.8) / 0.2
				local height = 2.8 + min(m.dist, 150) * 0.15
				m:fly(-m.dist * (1 - q), 4 * height * q * (1 - q) + 0.7 * q, 0, (1 - 0.2 * stretch) * small, (1 + 0.3 * stretch) * small, -m.toRight * 2 * PI * ease(q))
			else
				m:squash(0.45 * wobble(x, 7, 21))
				for i = 1, 10 do
					local life = x / (0.35 + 0.25 * noise(i))
					if life < 1 then
						local angle, speed = i * PI / 5 + noise(i + 20), 2.5 + 3 * noise(i + 40)
						m:pixel(cos(angle) * speed * x, 0.3 + (5 + 4 * noise(i + 60)) * x - 15 * x * x, sin(angle) * speed * x, if life < 0.6 then 2 else 1, 1 + i % 3)
					end
				end
			end
		end,
	},
	{ -- trembles and is pulled back, then shoots straight into the other and knocks it away for a moment
		name = "MAGNET",
		times = function(dist)
			local hit = CHARGE + 0.15 + min(dist, 150) * 0.0025
			return hit, hit + 0.65
		end,
		draw = function(m, t, x)
			local start, time = m.dist + 0.8, m.hit - CHARGE
			local function at(q)
				return -start * (1 - math.clamp(q, 0, 1) ^ 2.4)
			end
			if t < CHARGE then
				local q = t / CHARGE
				local shake = (t * 30 // 1 % 2 * 2 - 1) * PIXEL * (0.25 + 0.6 * q) -- jumps by whole steps, like a pixel animation
				m:fly(-m.dist - 0.8 * q * q + shake, 0, 0, 1 - 0.15 * q, 1 + 0.08 * q, m.toRight * 0.3 * q * q)
				m:push(-shake * 0.5, 0)
			elseif x < 0 then
				m:fly(at((t - CHARGE) / time), 0.1, 0, 1 + 0.7 * m.across, 1 - 0.35 * m.across)
			else
				local k = exp(-6 * x) * sin(15 * x)
				m:push(1.1 * k, 0.25 * math.abs(k), -m.toRight * 0.55 * k)
				m.target.merge.flash = x < 0.07
				for i = 1, 12 do
					local life = x / (0.22 + 0.22 * noise(i))
					if life < 1 then
						local far = (6 + 8 * noise(i + 20)) * x * (1 - 0.4 * life)
						m:pixel(0.4 + far, (noise(i + 40) - 0.4) * far * 0.9, (noise(i + 60) - 0.5) * far * 0.9, if life < 0.35 then 3 elseif life < 0.7 then 2 else 1, 1 + i % 3)
					end
				end
			end
			for i = 1, 12 do -- the streak behind it
				local q = (t - CHARGE) / time - i * 0.07
				if q > 0 and q < 1 then
					m:pixel(at(q), 0.1 + (noise(i) - 0.5) * 1.1, 0, if i < 5 then 3 elseif i < 9 then 2 else 1, 1 + i % 3)
				end
			end
		end,
	},
	{ -- circles around the other closer and closer until it falls in, the other spins like a coin
		name = "ORBIT",
		times = function(dist)
			local hit = 0.35 + min(dist, 150) * 0.004 + ORBIT
			return hit, hit + 0.8, hit + 0.07 -- the new colour comes when the coin stands edge-on
		end,
		draw = function(m, t, x)
			if x < 0 then
				local along, up, side, q = orbitPath(m, t)
				m:fly(along, up, side, 1 - 0.45 * q, 1 - 0.45 * q)
				m:push(0, 0.4 * ease(q))
				m.target.merge.turn += 2 * PI * q ^ 3
			else
				local rest = 1 - min(x / 0.8, 1)
				m:push(0, 0.4 * rest * rest)
				m:grow(1 + 0.3 * exp(-6 * x) * cos(12 * x))
				m.target.merge.turn += 2 * PI * (2 - rest ^ 3)
				for i = 1, 8 do
					local life = x / (0.4 + 0.3 * noise(i))
					if life < 1 then
						local angle, r = i * PI / 4 + 9 * x, 0.5 + 1.6 * life
						m:pixel(cos(angle) * r, 0.3 + 1.6 * life + 0.8 * noise(i + 20), sin(angle) * r, if life < 0.6 then 2 else 1, 1 + i % 3)
					end
				end
			end
			for i = 1, 9 do -- the tail
				local past = t - i * 0.028
				if past > 0.05 and past < m.hit then
					local along, up, side = orbitPath(m, past)
					m:pixel(along, up, side, if i < 4 then 3 elseif i < 7 then 2 else 1, 1 + i % 3)
				end
			end
		end,
	},
	{ -- falls apart into pixels, they stream into the other one by one and it swells with each of them
		name = "PIXELS",
		onlyNear = true, -- far away it is a HOP
		times = function(dist)
			local hit = FLY_APART + (#BLOCKS - 1) * NEXT_PIXEL + 0.36 + min(dist, 150) * 0.003
			return hit, hit + 0.6
		end,
		draw = function(m, t, x)
			if t < 0.1 then
				m:fly(-m.dist, 0, 0, 1 + t * 1.5, 1 + t * 1.5)
			end
			local first = m.hit - (#BLOCKS - 1) * NEXT_PIXEL -- when the first one arrives
			for i, b in BLOCKS do
				local start = FLY_APART + (i - 1) * NEXT_PIXEL
				if t >= 0.1 and t < start then
					local apart = 1 + 0.4 * min((t - 0.1) / 0.12, 1)
					m:pixel(-m.dist, 0.08 * sin(t * 14 + i * 2), 0, b[3], b[4], b[1] * PIXEL * apart, b[2] * PIXEL * apart)
				elseif t >= start and t < start + first - FLY_APART then
					local q = (t - start) / (first - FLY_APART)
					local e, left = q ^ 1.7, 1.4 * (1 - q)
					m:pixel(-m.dist * (1 - e), (0.7 + 1.5 * noise(i)) * sin(PI * q), (noise(i + 20) - 0.5) * 2.4 * sin(PI * q), if q < 0.6 then b[3] else 2, b[4], b[1] * PIXEL * left, b[2] * PIXEL * left)
				end
			end
			if x < 0 then
				local came = max((t - first) / NEXT_PIXEL + 1, 0) -- how many are in already
				m:grow(1 + 0.32 * min(came // 1 / #BLOCKS, 1) + (if came >= 1 then 0.08 * (1 - came % 1) else 0))
			else
				m:grow(1 + 0.42 * wobble(x, 7, 17))
				m.target.merge.flash = x < 0.06
			end
		end,
	},
	{ -- both leap up and crash into each other in the air, one crystal falls back down
		name = "CLASH",
		times = function(dist)
			local hit = CROUCH + 0.42 + min(dist, 150) * 0.004
			return hit, hit + FREEZE + FALL + 0.45
		end,
		draw = function(m, t, x)
			if t < CROUCH then
				local s = sin(t / CROUCH * PI / 2)
				m:fly(-m.dist, -0.35 * s * m.size.Y / 2, 0, 1 + 0.28 * s, 1 - 0.35 * s)
			elseif x < 0 then
				local q = (t - CROUCH) / (m.hit - CROUCH)
				m:fly(-m.dist + (m.dist - 0.6) * q, TOP * sin(q * PI / 2) + min(m.dist, 150) * 0.4 * q * (1 - q), 0, 0.92, 1.1, -m.toRight * 0.6 * q)
			end
			if x < 0 then
				local q = 1 + x / TARGET_JUMP
				if q > 0 then
					m:push(0.9 * sin(PI * q) + 0.35 * q, TOP * sin(q * PI / 2), m.toRight * 0.6 * q)
				elseif q > -0.4 then
					m:squash(0.35 * sin((q + 0.4) / 0.4 * PI / 2))
				end
				return
			end
			local fall = max(x - FREEZE, 0)
			if fall < FALL then
				m:push(0.35 * (1 - fall / FALL), TOP * (1 - (fall / FALL) ^ 2))
				m:grow(1 + 0.5 * exp(-7 * x))
				m.target.merge.flash = x < FREEZE
			else
				local down = fall - FALL
				m:squash(0.4 * wobble(down, 9, 23))
				for i = 1, 6 do -- dust where it lands
					local life = down / 0.3
					if life < 1 then
						m:pixel(0, -0.6 + 0.5 * life, 0, if life < 0.5 then 2 else 1, 1 + i % 3, (i - 3.5) * (0.35 + 0.8 * life), 0)
					end
				end
			end
			local life = x / 0.42
			if life < 1 then -- a ring of pixels around the crash
				local r = 0.5 + 2.9 * (1 - (1 - life) ^ 2)
				for i = 1, 16 do
					local angle = i * PI / 8
					m:pixel(0, TOP, 0, if life < 0.35 then 3 elseif life < 0.7 then 2 else 1, 1 + i % 2, cos(angle) * r, sin(angle) * r)
				end
			end
		end,
	},
}
CrystalMerge.NAMES = {}
for i, style in STYLES do
	CrystalMerge.NAMES[i] = style.name
end

---------------------------------------------------------------- running them
function CrystalMerge.new(folder)
	return setmetatable({ folder = folder, list = {}, pixels = {}, used = 0, shown = 0 }, CrystalMerge)
end

-- newTier = the colour of the target after the hit; onHit is called then. false = no such style or too many at once
function CrystalMerge:start(style, tier, newTier, part, size, position, target, goal, camera, onHit)
	if not STYLES[style] or #self.list >= MAX_MERGES then
		return false
	end
	local near = (goal - camera.Position).Magnitude < FAR
	local s = STYLES[if near or not STYLES[style].onlyNear then style else 1]
	local flat = (goal - position) * Vector3.new(1, 0, 1)
	local dist = max(flat.Magnitude, 0.01)
	local way = if dist > 0.1 then flat / dist else camera.RightVector
	local across = way:Dot(camera.RightVector)
	local hit, over, look = s.times((goal - position).Magnitude)
	target.merge = target.merge or {}
	table.insert(self.list, setmetatable({
		owner = self, style = s, t = 0, hit = hit, over = over, look = look or hit, near = near, tier = tier, newTier = newTier,
		part = part, size = size, from = part.CFrame, target = target, goal = goal, onHit = onHit,
		way = way, right = way:Cross(UP), dist = dist, rise = position.Y - goal.Y, across = math.abs(across), toRight = if across < 0 then -1 else 1,
	}, Merge))
	return true
end

function CrystalMerge:pixel(at, size, color)
	local i = self.used + 1
	if i > MAX_PIXELS then
		return
	end
	self.used = i
	local p = self.pixels[i]
	if not p then
		local part = Instance.new("Part")
		part.Name = "Pixel"
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
		part.Material = Enum.Material.Neon
		part.Parent = self.folder
		p = { part = part }
		self.pixels[i] = p
	end
	if p.size ~= size then
		p.size = size
		p.part.Size = Vector3.new(size, size, 0.05)
	end
	if p.color ~= color then
		p.color = color
		p.part.Color = color
	end
	table.insert(self.parts, p.part)
	table.insert(self.frames, self.camera.Rotation + at)
end

local function neutral(pose)
	pose.shift, pose.wide, pose.tall, pose.turn, pose.roll, pose.flash, pose.over = Vector3.zero, 1, 1, 0, 0, false, true
end

function CrystalMerge:step(dt, camera, parts, frames)
	if #self.list == 0 and self.shown == 0 then
		return
	end
	self.camera, self.parts, self.frames, self.used = camera, parts, frames, 0
	for _, m in self.list do -- several can fly into the same one, their changes add up
		neutral(m.target.merge)
	end
	for i = #self.list, 1, -1 do
		local m = self.list[i]
		m.t += dt
		if m.t >= m.look and not m.hitDone then
			m.hitDone = true
			m.onHit()
		end
		if m.t >= m.hit and m.part then
			m.part:Destroy()
			m.part = nil
		end
		if m.t >= m.over then
			table.remove(self.list, i)
			continue
		end
		m.target.merge.over = false
		m.along = nil
		m.style.draw(m, m.t, m.t - m.hit)
		if m.part then
			table.insert(parts, m.part)
			if m.along then
				local at = m:place(m.along, m.up, m.side)
				local view = at - camera.Position
				-- a bit closer to the camera, so the two never flicker through each other
				local frame = CFrame.lookAlong(at - view.Unit * 0.15, view, camera.UpVector) * CFrame.Angles(0, 0, m.roll)
				table.insert(frames, if m.t < 0.1 then m.from:Lerp(frame, m.t / 0.1) else frame)
				m.part.Size = m.size * Vector3.new(m.wide, m.tall, 1)
			else
				table.insert(frames, AWAY)
			end
		end
	end
	for i = self.used + 1, self.shown do
		table.insert(parts, self.pixels[i].part)
		table.insert(frames, AWAY)
	end
	self.shown = self.used
end

function CrystalMerge:stop(target)
	local left = {}
	for i = #self.list, 1, -1 do
		local m = self.list[i]
		if m.target == target then
			table.remove(self.list, i)
			if not m.hitDone then
				m.onHit()
			end
			if m.part and m.along then
				table.insert(left, m.part)
			elseif m.part then
				m.part:Destroy()
			end
		end
	end
	target.merge = nil
	return left
end

return CrystalMerge
