-- ReplicatedStorage.CrystalMerge: how one XP crystal flies into another, every time one of two animations at random.
-- Looks only: SSS.Kulki has already added the XP up. Used by KulkiWidok, every player draws it for themselves:
--   local merges = CrystalMerge.new(folder)
--   merges:start(tier, newTier, part, size, position, target, targetPosition, camera, onHit) -- true: it owns the part now
--   merges:step(dt, camera, parts, frames) -- every frame; adds to the lists for BulkMoveTo
--   merges:stop(target) -- the target is going away: returns the parts that were still flying into it
-- While something flies into it, target.merge says how to draw the other crystal: shift, wide, tall (its lower tip
-- stays where it is), roll, flash (all white). When over is true it is back to normal.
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

local function noise(i) -- 0..1, always the same for the same i
	return (sin(i * 127.1) * 43758.5453) % 1
end

---------------------------------------------------------------- what an animation can do with one merge
local Merge = {}
Merge.__index = Merge

-- the flying crystal: along = studs past the target (negative = still before it)
function Merge:fly(along, up, wide, tall, roll)
	self.along, self.up, self.wide, self.tall, self.roll = along, up, wide, tall, roll or 0
end

-- the target
function Merge:squash(s)
	local p = self.target.merge
	p.wide *= 1 + 0.8 * s
	p.tall *= 1 - s
end
function Merge:push(along, up, roll)
	local p = self.target.merge
	p.shift += self.way * along + UP * up
	p.roll += roll or 0
end

function Merge:place(along, up)
	return self.goal + self.way * along + UP * (up + self.rise * math.clamp(-along / self.dist, 0, 1))
end

-- a square of size x size crystal pixels; side = studs to the right of the way
function Merge:pixel(along, up, side, size, shade)
	if self.near then
		self.owner:pixel(self:place(along, up) + self.right * side, size * PIXEL, SHADES[if self.t < self.hit then self.tier else self.newTier][shade])
	end
end

---------------------------------------------------------------- the two animations
-- times(dist) -> when it hits, when all is over; draw(m, t, x) -> t = seconds from the start, x = from the hit
local CROUCH = 0.18
local CHARGE = 0.45
local ANIMATIONS = {
	{ -- HOP: crouches, leaps in a high arc with a somersault and lands on top of the other, which wobbles like jelly
		times = function(dist)
			local hit = CROUCH + 0.5 + min(dist, 150) * 0.004
			return hit, hit + 0.6
		end,
		draw = function(m, t, x)
			if t < CROUCH then
				local s = sin(t / CROUCH * PI / 2)
				m:fly(-m.dist, -0.35 * s * m.size.Y / 2, 1 + 0.28 * s, 1 - 0.35 * s)
			elseif x < 0 then
				local q = (t - CROUCH) / (m.hit - CROUCH)
				local stretch, small = max(0, 1 - q * 4), 1 - 0.45 * max(0, q - 0.8) / 0.2
				local height = 2.8 + min(m.dist, 150) * 0.15
				local turned = q * q * (3 - 2 * q)
				m:fly(-m.dist * (1 - q), 4 * height * q * (1 - q) + 0.7 * q, (1 - 0.2 * stretch) * small, (1 + 0.3 * stretch) * small, -m.toRight * 2 * PI * turned)
			else
				m:squash(0.45 * exp(-7 * x) * cos(21 * x))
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
	{ -- MAGNET: trembles and is pulled back, then shoots straight into the other and knocks it away for a moment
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
				m:fly(-m.dist - 0.8 * q * q + shake, 0, 1 - 0.15 * q, 1 + 0.08 * q, m.toRight * 0.3 * q * q)
				m:push(-shake * 0.5, 0)
			elseif x < 0 then
				m:fly(at((t - CHARGE) / time), 0.1, 1 + 0.7 * m.across, 1 - 0.35 * m.across)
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
}

---------------------------------------------------------------- running them
function CrystalMerge.new(folder)
	return setmetatable({ folder = folder, list = {}, pixels = {}, used = 0, shown = 0 }, CrystalMerge)
end

-- newTier = the colour of the target after the hit; onHit is called then. false = too many at once, nothing started
function CrystalMerge:start(tier, newTier, part, size, position, target, goal, camera, onHit)
	if #self.list >= MAX_MERGES then
		return false
	end
	local pick = math.random(#ANIMATIONS)
	if pick == self.last and self.twice then
		pick = pick % #ANIMATIONS + 1 -- never the same one three times in a row
	end
	self.last, self.twice = pick, pick == self.last
	local animation = ANIMATIONS[pick]
	local flat = (goal - position) * Vector3.new(1, 0, 1)
	local dist = max(flat.Magnitude, 0.01)
	local way = if dist > 0.1 then flat / dist else camera.RightVector
	local across = way:Dot(camera.RightVector)
	local hit, over = animation.times((goal - position).Magnitude)
	target.merge = target.merge or {}
	table.insert(self.list, setmetatable({
		owner = self, draw = animation.draw, t = 0, hit = hit, over = over, near = (goal - camera.Position).Magnitude < FAR,
		tier = tier, newTier = newTier, part = part, size = size, from = part.CFrame, target = target, goal = goal, onHit = onHit,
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

function CrystalMerge:step(dt, camera, parts, frames)
	if #self.list == 0 and self.shown == 0 then
		return
	end
	self.camera, self.parts, self.frames, self.used = camera, parts, frames, 0
	for _, m in self.list do -- several can fly into the same one, their changes add up
		local p = m.target.merge
		p.shift, p.wide, p.tall, p.roll, p.flash, p.over = Vector3.zero, 1, 1, 0, false, true
	end
	for i = #self.list, 1, -1 do
		local m = self.list[i]
		m.t += dt
		if m.t >= m.hit and m.part then
			m.part:Destroy()
			m.part = nil
			m.onHit()
		end
		if m.t >= m.over then
			table.remove(self.list, i)
			continue
		end
		m.target.merge.over = false
		m:draw(m.t, m.t - m.hit)
		if m.part then
			local at = m:place(m.along, m.up)
			local view = at - camera.Position
			-- a bit closer to the camera, so the two never flicker through each other
			local frame = CFrame.lookAlong(at - view.Unit * 0.15, view, camera.UpVector) * CFrame.Angles(0, 0, m.roll)
			table.insert(parts, m.part)
			table.insert(frames, if m.t < 0.1 then m.from:Lerp(frame, m.t / 0.1) else frame)
			m.part.Size = m.size * Vector3.new(m.wide, m.tall, 1)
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
			if m.part then
				m.onHit()
				table.insert(left, m.part)
			end
		end
	end
	target.merge = nil
	return left
end

return CrystalMerge
