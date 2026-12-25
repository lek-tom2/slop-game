-- ReplicatedStorage.WeaponPixels: the small squares that weapons leave behind: trails, sparks, splashes and dust.
-- Drawn like the pixels of CrystalMerge: parts that always face the camera and shrink in steps. A part that is done goes
-- back to the pool and is used again. Used by StarterPlayerScripts.WeaponsView, every player draws them for themselves:
--   local pixels = WeaponPixels.new(folder)
--   pixels:add(style, position, velocity, floor) -- one square; it stops on floor (a height), if there is one
--   pixels:burst(style, position, count, speed, push, floor) -- count squares flying apart; push = velocity of all of them
--   pixels:step(dt, camera, parts, frames) -- every frame; adds to the lists for BulkMoveTo
-- style = { shades = colors one after another, sizes = side in crystal pixels for every shade, life = seconds,
--   gravity = studs per second squared, glow = Neon (it makes colors much brighter) }
local WeaponPixels = {}
WeaponPixels.__index = WeaponPixels

local PIXEL = 0.13 -- the same as in CrystalMerge
local FAR = 120 -- farther from the camera there are no pixels
local MAX = 160 -- the closer to this number, the more new ones are skipped
local AWAY = CFrame.new(0, 5000, 0)

function WeaponPixels.new(folder)
	return setmetatable({ folder = folder, live = {}, free = {}, camera = CFrame.identity }, WeaponPixels)
end

local function newPixel(folder)
	local part = Instance.new("Part")
	part.Name = "Pixel"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	part.CFrame = AWAY
	part.Parent = folder
	return { part = part, glow = false }
end

function WeaponPixels:near(position)
	return (position - self.camera.Position).Magnitude < FAR
end

function WeaponPixels:add(style, position, velocity, floor)
	if math.random() < #self.live / MAX or not self:near(position) then
		return
	end
	local p = table.remove(self.free) or newPixel(self.folder)
	p.style, p.position, p.velocity, p.floor = style, position, velocity or Vector3.zero, floor
	p.age, p.stage = 0, 0
	p.life = style.life * (0.7 + 0.6 * math.random())
	local glow = style.glow == true
	if p.glow ~= glow then
		p.glow = glow
		p.part.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	table.insert(self.live, p)
end

function WeaponPixels:burst(style, position, count, speed, push, floor)
	for _ = 1, count do
		local way = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
		if way.Magnitude > 0.01 then
			self:add(style, position, way.Unit * speed * (0.5 + 0.5 * math.random()) + (push or Vector3.zero), floor)
		end
	end
end

function WeaponPixels:step(dt, camera, parts, frames)
	self.camera = camera
	local live, turn = self.live, camera.Rotation
	for i = #live, 1, -1 do
		local p = live[i]
		p.age += dt
		local shades = p.style.shades
		local stage = 1 + p.age / p.life * #shades // 1
		if stage > #shades then
			live[i] = live[#live]
			live[#live] = nil
			table.insert(self.free, p)
			table.insert(parts, p.part)
			table.insert(frames, AWAY)
			continue
		end
		if stage ~= p.stage then
			p.stage = stage
			local side = p.style.sizes[stage] * PIXEL
			p.part.Size = Vector3.new(side, side, 0.05)
			p.part.Color = shades[stage]
		end
		p.velocity -= Vector3.new(0, (p.style.gravity or 0) * dt, 0)
		p.position += p.velocity * dt
		if p.floor and p.position.Y < p.floor then
			p.position = Vector3.new(p.position.X, p.floor, p.position.Z)
			p.velocity = Vector3.zero
		end
		table.insert(parts, p.part)
		table.insert(frames, turn + p.position)
	end
end

return WeaponPixels
