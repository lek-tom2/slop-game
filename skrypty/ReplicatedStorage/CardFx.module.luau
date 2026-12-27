--!strict
-- ReplicatedStorage.CardFx: everything in the window with cards that is not a card: flying pixels, rays, glow, trails, shaking.
-- Nothing here remembers anything: in every frame RS.CardShow says again what is to be seen, and what it did not say disappears
-- (flush). The frames are made once and used again and again.
local RS = game:GetService("ReplicatedStorage")
local Piksele = require(RS:WaitForChild("Piksele")) :: any
local CardArt = require(RS:WaitForChild("CardArt"))

local CardFx = {}

local WHITE = Color3.new(1, 1, 1)

---------------------------------------------------------------- maths
-- 0..1 between the moments a and b
local function seg(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end
local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end
local function snap(v: number, unit: number?): number
	local u = unit or 2
	return math.round(v / u) * u
end
local function stepped(k: number, steps: number): number
	return math.round(k * steps) / steps
end
CardFx.seg, CardFx.lerp, CardFx.snap, CardFx.stepped = seg, lerp, snap, stepped

-- how things speed up and slow down, k = 0..1
function CardFx.smooth(k: number): number
	return k * k * (3 - 2 * k)
end
function CardFx.slowDown(k: number, power: number?): number
	return 1 - (1 - k) ^ (power or 2)
end
-- goes a little too far and comes back
function CardFx.overshoot(k: number, much: number?): number
	local s = much or 1.7
	return 1 + (s + 1) * (k - 1) ^ 3 + s * (k - 1) ^ 2
end

-- the same number 0..1 every time for the same whole numbers a, b and c
local NOISE: { number } = {}
do
	local seed = 12345
	for i = 1, 4096 do
		seed = seed * 16807 % 2147483647
		NOISE[i] = seed / 2147483647
	end
end
local function noise(a: number, b: number, c: number): number
	return NOISE[(a * 37 + b * 211 + c * 1021) % 4096 + 1]
end
CardFx.noise = noise

---------------------------------------------------------------- pixels
export type Dots = { layer: GuiObject, frames: { Frame }, used: number, shown: number }
local MOST = 320 -- at once in one layer; what is above that is not drawn

function CardFx.newDots(layer: GuiObject): Dots
	return { layer = layer, frames = {}, used = 0, shown = 0 }
end

-- x, y = the top left corner
local function rect(dots: Dots, x: number, y: number, w: number, h: number, color: Color3, alpha: number)
	if alpha <= 0 or dots.used >= MOST then
		return
	end
	dots.used += 1
	local f = dots.frames[dots.used]
	if not f then
		f = Piksele.kostka(dots.layer, color, UDim2.new(), UDim2.new())
		dots.frames[dots.used] = f
	elseif dots.used > dots.shown then
		f.Visible = true
	end
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 1 - alpha
end
CardFx.rect = rect

-- a square on the grid of pixels, given by its middle
local function dot(dots: Dots, x: number, y: number, size: number, color: Color3, alpha: number)
	rect(dots, snap(x - size / 2), snap(y - size / 2), size, size, color, alpha)
end
CardFx.dot = dot

function CardFx.flush(dots: Dots)
	for i = dots.used + 1, dots.shown do
		dots.frames[i].Visible = false
	end
	dots.shown = dots.used
	dots.used = 0
end

export type Burst = {
	count: number,
	x: number,
	y: number,
	width: number?, -- they start somewhere in this box around x, y
	height: number?,
	from: number?, -- angles they fly at, radians; 0 = to the right, pi / 2 = down
	to: number?,
	slow: number, -- pixels per second
	fast: number,
	drag: number?,
	gravity: number?,
	life: number, -- seconds
	small: number, -- size
	big: number,
	colors: { Color3 },
	seed: number,
}
-- an explosion that began age seconds ago
function CardFx.burst(dots: Dots, age: number, b: Burst)
	if age < 0 or age > b.life then
		return
	end
	local drag = b.drag or 0
	local way = if drag > 0 then (1 - math.exp(-drag * age)) / drag else age
	local from, to = b.from or 0, b.to or 2 * math.pi
	local seed = b.seed
	for i = 1, b.count do
		local life = b.life * (0.5 + 0.5 * noise(seed, i, 1))
		if age <= life then
			local k = age / life
			local angle, speed = lerp(from, to, noise(seed, i, 2)), lerp(b.slow, b.fast, noise(seed, i, 3))
			local x = b.x + (noise(seed, i, 4) - 0.5) * (b.width or 0) + math.cos(angle) * speed * way
			local y = b.y + (noise(seed, i, 5) - 0.5) * (b.height or 0) + math.sin(angle) * speed * way + (b.gravity or 0) * age * age / 2
			local size = math.max(2, snap(lerp(b.big, b.small, k) * (0.6 + 0.4 * noise(seed, i, 6))))
			local color = b.colors[math.floor(noise(seed, i, 7) * #b.colors) + 1]
			dot(dots, x, y, size, color, if k < 0.6 then 1 else stepped(1 - (k - 0.6) / 0.4, 3))
		end
	end
end

---------------------------------------------------------------- trails: pale shapes of cards that follow a fast one
export type Ghosts = { layer: GuiObject, list: { CardArt.Silhouette }, used: number, shown: number }
function CardFx.newGhosts(layer: GuiObject): Ghosts
	return { layer = layer, list = {}, used = 0, shown = 0 }
end
function CardFx.ghost(ghosts: Ghosts, x: number, y: number, scale: number, angle: number, color: Color3, alpha: number)
	ghosts.used += 1
	local g = ghosts.list[ghosts.used]
	if not g then
		g = CardArt.silhouette(ghosts.layer)
		g.holder.AnchorPoint = Vector2.new(0.5, 0.5)
		ghosts.list[ghosts.used] = g
	end
	g.holder.Position = UDim2.fromOffset(x, y)
	g.holder.Size = UDim2.fromOffset(CardArt.WIDTH * scale, CardArt.HEIGHT * scale)
	g.holder.Rotation = math.deg(angle)
	CardArt.tint(g, color, alpha)
end
function CardFx.flushGhosts(ghosts: Ghosts)
	for i = ghosts.used + 1, ghosts.shown do
		ghosts.list[i].holder.Visible = false
	end
	ghosts.shown = ghosts.used
	ghosts.used = 0
end

---------------------------------------------------------------- light of a card
-- rays made of blocks, each block further from the card is wider and paler
local BEAMS, REACH, HALF_ANGLE = 9, 400, 0.13
local BLOCKS = { -- from, to (parts of the length), alpha
	{ 0.2, 0.36, 0.78 },
	{ 0.36, 0.5, 0.78 },
	{ 0.5, 0.58, 0.78 },
	{ 0.58, 0.7, 0.56 },
	{ 0.7, 0.8, 0.56 },
	{ 0.8, 0.9, 0.34 },
	{ 0.9, 1, 0.34 },
}
export type Light = {
	root: Frame,
	scale: UIScale, -- of the rays
	beams: { { holder: Frame, blocks: { Frame } } },
	glow: { Frame },
	color: Color3?,
	alpha: number,
}

function CardFx.newLight(parent: GuiObject): Light
	local root = Piksele.kostka(parent, WHITE, UDim2.new(), UDim2.fromOffset(2, 2))
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.BackgroundTransparency = 1
	root.Visible = false
	local rays = Piksele.kostka(root, WHITE, UDim2.new(), UDim2.fromScale(1, 1))
	rays.BackgroundTransparency = 1
	local scale = Instance.new("UIScale")
	scale.Parent = rays
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	local beams = {}
	for i = 1, BEAMS do
		-- twice as long as the ray, because it turns around its middle
		local holder = Piksele.kostka(rays, WHITE, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(2, 2 * REACH))
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.BackgroundTransparency = 1
		local length = REACH * (if i % 2 == 0 then 0.82 else 1)
		local blocks = {}
		for j, b in BLOCKS do
			local w = snap(2 * math.tan(HALF_ANGLE) * length * (b[1] + b[2]) / 2, 4)
			blocks[j] =
				Piksele.kostka(holder, WHITE, UDim2.new(0.5, 0, 0, REACH - length * b[2]), UDim2.fromOffset(w, length * (b[2] - b[1])))
			blocks[j].AnchorPoint = Vector2.new(0.5, 0)
		end
		beams[i] = { holder = holder, blocks = blocks }
	end
	local glow: { Frame } = {}
	for i = 1, 6 do
		glow[i] = Piksele.kostka(root, WHITE, UDim2.new(), UDim2.new())
		glow[i].AnchorPoint = Vector2.new(0.5, 0.5)
		glow[i].Position = UDim2.fromScale(0.5, 0.5)
		glow[i].BackgroundTransparency = if i % 2 == 1 then 0.8 else 0.9
	end
	return { root = root, scale = scale, beams = beams, glow = glow, color = nil, alpha = 0 }
end

-- count rays from the point x, y, turned by angle, reach pixels long
function CardFx.shine(light: Light, x: number, y: number, count: number, angle: number, reach: number, color: Color3, alpha: number)
	light.root.Position = UDim2.fromOffset(x, y)
	light.scale.Scale = math.max(reach / REACH, 0.01)
	local on = alpha > 0
	local changed = on and (math.abs(alpha - light.alpha) > 0.01 or color ~= light.color)
	if changed then
		light.alpha, light.color = alpha, color
	end
	for i, beam in light.beams do
		beam.holder.Visible = on and i <= count
		if on and i <= count then
			beam.holder.Rotation = math.deg(angle) + (i - 1) / count * 360 + 90
		end
		if changed then
			for j, block in beam.blocks do
				block.BackgroundColor3 = if j <= 3 then color:Lerp(WHITE, 0.4) else color
				block.BackgroundTransparency = 1 - BLOCKS[j][3] * alpha
			end
		end
	end
end

-- light that leaks out from under a card which looks w x h big now; much = how far it reaches
function CardFx.glow(light: Light, w: number, h: number, much: number, color: Color3)
	for i, f in light.glow do
		f.Visible = much > 0
		if much > 0 then
			local out = 2 * ((i + 1) // 2) * 7 * much
			local cut = 8 -- corners
			f.Size = if i % 2 == 1 then UDim2.fromOffset(w + out, h + out - cut) else UDim2.fromOffset(w + out - cut, h + out)
			f.BackgroundColor3 = color
		end
	end
end

---------------------------------------------------------------- shaking
export type Kick = { at: number, power: number, long: number }
-- how far the window is thrown by all of its kicks at the moment t
function CardFx.shake(t: number, kicks: { Kick }): (number, number)
	local x, y = 0, 0
	for i, kick in kicks do
		local k = (t - kick.at) / kick.long
		if k >= 0 and k < 1 then
			local step, power = math.floor((t - kick.at) * 40), kick.power * (1 - k) ^ 2
			x += (noise(step, 11, i) - 0.5) * 2 * power
			y += (if step % 2 == 1 then -1 else 1) * power * (0.6 + 0.4 * noise(step, 12, i))
		end
	end
	return snap(x), snap(y)
end

return CardFx
