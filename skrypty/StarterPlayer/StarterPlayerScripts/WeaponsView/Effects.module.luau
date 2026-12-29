--!strict
-- StarterPlayerScripts.WeaponsView.Effects: pixels, dust and sparks of the weapons.
-- Every kind has some invisible boxes with emitters. emit() puts one of them in a place and lets particles out of it. They are
-- born only when the frame is drawn, all of them where the box is then, so for every place in one frame it takes another box.
local UserInputService = game:GetService("UserInputService")

local Effects = {}

local PIXEL = "rbxasset://textures/particles/SquareParticle.png" -- white square, every player has it with Roblox itself
local DUST = "rbxassetid://136726216905675" -- four beige clouds, the same as under the golems
local STAR, GREEN_STAR = "rbxassetid://115785621509642", "rbxassetid://118181819500630" -- sparks of the golems
local VIOLET_STAR, RED_STAR = "rbxassetid://111415149593705", "rbxassetid://71627248794924"
local BLUE_STAR = "rbxassetid://112155829461861"
local PER_SECOND = 700 -- not more particles than that...
local AT_ONCE = 350 -- ...and in one moment
local MOST_BOXES = 16 -- of one kind; with more places in one frame some particles would come out in a wrong one

type Kind = {
	texture: string,
	clouds: boolean?, -- the texture has four pictures
	ages: { string }?, -- colours one after another in the life of a particle
	colors: { string }?, -- or: every particle has one of these
	size: { number }, -- from, to, and what part of it is left at the end
	life: { number }, -- seconds, from and to
	speed: { number }, -- studs per second, from and to
	side: Enum.NormalId?, -- they fly out of this side of the box, usually its top
	spread: number, -- degrees
	ring: number?, -- only from the edge of a circle as wide as the box: where the edge begins (0 = the middle, 1 = the end)
	gravity: number,
	drag: number,
	front: number?, -- studs: it is drawn so much closer to the camera, in front of the others
}
local SOUL = { "eafff0", "a8ffc4", "5cf09a", "28c877", "159058" }
local GOLD = { "fffbe0", "ffe88e", "ffcf4a", "f2a928", "c47a18" }
local VIOLET = { "e4c4ff", "c48bff", "9f58f6", "7a34dc", "5a20b0" }
local RED = { "ffd9c2", "ff8a6a", "ff3b35", "e2262a", "c8141f" }
local STEEL = { "ffffff", "d5dce2", "a4aeb8" }
local ACID = { "fdffe8", "e2ff8f", "b4f53a", "74d420", "3a9414" }
local FIRE = { "fff6c4", "ffe06a", "ffb02c", "ff7a18", "e8480f" }
local STONE = { "cfcfcb", "b4b6b6", "989b9e", "7d8186", "63676c" }
local MOON = { "ffffff", "cdf3ff", "83d8ff", "3fb0f7", "1c74cc" }
-- sparks from an enemy that was hit
local function sparks(texture: string): Kind
	return { texture = texture, size = { 0.9, 1.6, 0.3 }, life = { 0.25, 0.55 }, speed = { 9, 26 }, spread = 80, gravity = -40, drag = 1.5 }
end
-- an enemy falls apart into pixels of its own colours
local function remains(colors: { string }): Kind
	return { texture = PIXEL, colors = colors, size = { 0.35, 0.8, 0.4 }, life = { 0.35, 0.8 }, speed = { 6, 20 }, spread = 45, gravity = -55, drag = 0.8 }
end
local KINDS: { [string]: Kind } = {
	-- off the blade of the scythe, and from an enemy it has killed
	Soul = { texture = PIXEL, ages = SOUL, size = { 0.35, 0.75, 0.25 }, life = { 0.18, 0.42 }, speed = { 10, 18 }, side = Enum.NormalId.Front, spread = 18, gravity = 4, drag = 2 },
	SoulUp = { texture = PIXEL, ages = SOUL, size = { 0.35, 0.8, 0.25 }, life = { 0.35, 0.75 }, speed = { 5, 12 }, spread = 25, gravity = 16, drag = 1.5 },
	-- from the edge of a clock that opens, off its long hand, and from an enemy it has killed
	RimGold = { texture = PIXEL, ages = GOLD, size = { 0.35, 0.8, 0.25 }, life = { 0.25, 0.6 }, speed = { 4, 13 }, spread = 0, ring = 0.85, gravity = 8, drag = 0 },
	RimDust = { texture = DUST, clouds = true, size = { 0.9, 1.9, 0.35 }, life = { 0.4, 0.85 }, speed = { 3, 9 }, spread = 70, ring = 0.85, gravity = 0, drag = 3 },
	GoldUp = { texture = PIXEL, ages = GOLD, size = { 0.35, 0.8, 0.25 }, life = { 0.25, 0.6 }, speed = { 4, 13 }, spread = 0, gravity = 8, drag = 0 },
	Gold = { texture = PIXEL, ages = GOLD, size = { 0.35, 0.85, 0.25 }, life = { 0.18, 0.42 }, speed = { 1, 8 }, spread = 70, gravity = -14, drag = 2 },
	Dust = { texture = DUST, clouds = true, size = { 0.9, 1.9, 0.35 }, life = { 0.4, 0.85 }, speed = { 3, 9 }, spread = 70, gravity = 0, drag = 3 },
	-- along a stab of the spear, at its end, and from an enemy it has killed
	Violet = { texture = PIXEL, ages = VIOLET, size = { 0.35, 0.8, 0.25 }, life = { 0.2, 0.5 }, speed = { 8, 26 }, side = Enum.NormalId.Front, spread = 20, gravity = -6, drag = 3 },
	VioletFlash = { texture = VIOLET_STAR, size = { 3.2, 3.4, 0.5 }, life = { 0.13, 0.13 }, speed = { 0, 0 }, spread = 0, gravity = 0, drag = 0 },
	VioletUp = { texture = PIXEL, ages = VIOLET, size = { 0.35, 0.8, 0.25 }, life = { 0.3, 0.65 }, speed = { 6, 16 }, spread = 40, gravity = -20, drag = 1.5 },
	-- off a flying shuriken, and chips from an enemy it has hit
	SteelBits = { texture = PIXEL, ages = STEEL, size = { 0.25, 0.5, 0.25 }, life = { 0.12, 0.3 }, speed = { 0, 3 }, spread = 180, gravity = -6, drag = 2 },
	Steel = { texture = PIXEL, colors = STEEL, size = { 0.35, 0.8, 0.4 }, life = { 0.25, 0.55 }, speed = { 8, 22 }, spread = 60, gravity = -46, drag = 0 },
	-- off a flying card, what is left of one that has stopped, and the wound and the pixels of an enemy it has killed
	RedBits = { texture = PIXEL, ages = RED, size = { 0.3, 0.65, 0.25 }, life = { 0.18, 0.42 }, speed = { 0, 3 }, spread = 180, gravity = -8, drag = 2 },
	Paper = { texture = PIXEL, colors = { "ffffff", "f4ecd8", "e2d5ba", "c8141f" }, size = { 0.35, 0.8, 0.5 }, life = { 0.25, 0.6 }, speed = { 5, 18 }, side = Enum.NormalId.Front, spread = 55, gravity = -30, drag = 2 },
	RedLine = { texture = PIXEL, ages = { "ffffff", "ffd9c2", "ff8a6a", "ff3b35" }, size = { 0.5, 0.8, 0.4 }, life = { 0.12, 0.24 }, speed = { 0, 0 }, spread = 0, gravity = 0, drag = 0 },
	RedUp = { texture = PIXEL, ages = RED, size = { 0.35, 0.85, 0.25 }, life = { 0.25, 0.6 }, speed = { 6, 18 }, spread = 50, gravity = -34, drag = 1 },
	-- off a flying flask, its glass and the acid when it breaks, drops that jump out of the puddle, and from an enemy it has killed
	AcidBits = { texture = PIXEL, ages = ACID, size = { 0.35, 0.8, 0.25 }, life = { 0.2, 0.45 }, speed = { 0, 3 }, spread = 180, gravity = -14, drag = 1 },
	Glass = { texture = PIXEL, colors = { "ffffff", "dffbe0", "a7e8b0", "62bd78" }, size = { 0.35, 0.9, 0.5 }, life = { 0.3, 0.6 }, speed = { 9, 24 }, spread = 60, gravity = -50, drag = 0.5 },
	Acid = { texture = PIXEL, colors = { "fdffe8", "e2ff8f", "b4f53a", "74d420", "3a9414" }, size = { 0.45, 1.05, 0.4 }, life = { 0.3, 0.7 }, speed = { 10, 27 }, spread = 58, gravity = -58, drag = 0.5 },
	AcidDrop = { texture = PIXEL, ages = ACID, size = { 0.35, 0.8, 0.3 }, life = { 0.3, 0.55 }, speed = { 5, 11 }, spread = 20, gravity = -26, drag = 0 },
	AcidUp = { texture = PIXEL, ages = ACID, size = { 0.4, 0.9, 0.25 }, life = { 0.3, 0.7 }, speed = { 5, 14 }, spread = 30, gravity = -12, drag = 1 },
	-- out of the muzzle of the revolver, and from an enemy it has killed
	MuzzleFlash = { texture = STAR, size = { 2, 2.3, 0.4 }, life = { 0.08, 0.08 }, speed = { 0, 0 }, spread = 0, gravity = 0, drag = 0, front = 2 },
	Smoke = { texture = DUST, clouds = true, size = { 0.6, 1.1, 0.35 }, life = { 0.35, 0.7 }, speed = { 3, 9 }, side = Enum.NormalId.Front, spread = 30, gravity = 5, drag = 3 },
	Fire = { texture = PIXEL, ages = FIRE, size = { 0.4, 0.95, 0.3 }, life = { 0.1, 0.28 }, speed = { 14, 44 }, side = Enum.NormalId.Front, spread = 26, gravity = -8, drag = 5 },
	FireUp = { texture = PIXEL, ages = FIRE, size = { 0.35, 0.8, 0.25 }, life = { 0.25, 0.6 }, speed = { 6, 18 }, spread = 50, gravity = -34, drag = 1 },
	-- earth and leaves behind a boulder, chips from an enemy it has hit and what is left of it at the end
	Dirt = { texture = PIXEL, colors = { "4a3a26", "6f5b3e", "83704f", "4c762f", "80aa4b" }, size = { 0.35, 0.8, 0.4 }, life = { 0.25, 0.55 }, speed = { 5, 15 }, spread = 40, gravity = -48, drag = 0 },
	Stone = { texture = PIXEL, colors = STONE, size = { 0.4, 1, 0.45 }, life = { 0.3, 0.7 }, speed = { 7, 19 }, spread = 60, gravity = -50, drag = 0 },
	-- off a flying moon blade, and from an enemy it has killed
	MoonBits = { texture = PIXEL, ages = MOON, size = { 0.3, 0.65, 0.25 }, life = { 0.18, 0.42 }, speed = { 0, 3 }, spread = 180, gravity = -4, drag = 2 },
	MoonUp = { texture = PIXEL, ages = MOON, size = { 0.35, 0.8, 0.25 }, life = { 0.3, 0.65 }, speed = { 6, 16 }, spread = 40, gravity = -20, drag = 1.5 },
	-- from every enemy that was hit; the big ones mean a critical hit
	GreenStar = sparks(GREEN_STAR), Star = sparks(STAR), VioletStar = sparks(VIOLET_STAR), RedStar = sparks(RED_STAR), BlueStar = sparks(BLUE_STAR),
	Crit = { texture = STAR, size = { 1.3, 2.4, 0.3 }, life = { 0.3, 0.6 }, speed = { 14, 37 }, spread = 80, gravity = -40, drag = 1.5 },
	Kulak = remains({ "8fe070", "4faa48", "b6f59a", "3a8a3c" }),
	Szkielet = remains({ "d8ccaa", "968b6a", "efe6cb" }),
	Mumia = remains({ "6fa67a", "4c7c58", "c9c39a" }),
	Spider = remains({ "3a3648", "2a2836", "57506b", "c0282e" }),
	Ghost = remains({ "dfe9f2", "b4c4d4", "8fa3b8" }),
	FinalGhost = remains({ "dfe9f2", "b4c4d4", "8fa3b8" }),
	Grabber = remains({ "a8713f", "7a4a2a", "d8b04a", "c2486a" }),
	Hermit = remains({ "a8713f", "7a4a2a", "d8b04a", "8a4a9a" }),
	Wojownik = remains({ "d8ccaa", "8d97a1", "626b76", "9c2c2c" }),
	Golem = remains({ "b4b6b6", "7d8186", "cfcfcb" }),
	BoneKing = remains({ "d8ccaa", "968b6a", "efe6cb", "e0b83c" }),
}

local quality = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 0.5 else 1 -- phones draw half of them
local left = AT_ONCE
type Box = { part: Part, emitters: { ParticleEmitter } }
local pools: { [string]: { boxes: { Box }, last: number, used: number } } = {} -- last = box used last, used = how many in this frame
local home: Instance

local function inSteps(colors: { string }): ColorSequence
	local keys = {}
	for i, hex in colors do
		local color = Color3.fromHex(hex)
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / #colors, color))
		table.insert(keys, ColorSequenceKeypoint.new(if i == #colors then 1 else i / #colors - 0.001, color))
	end
	return ColorSequence.new(keys)
end

local function emitterOf(kind: Kind, color: ColorSequence): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	local middle, half = (kind.size[1] + kind.size[2]) / 2, (kind.size[2] - kind.size[1]) / 2
	local rest = kind.size[3]
	e.Enabled = false
	e.Texture = kind.texture
	if kind.clouds then
		e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid2x2, Enum.ParticleFlipbookMode.Loop
		e.FlipbookStartRandom, e.FlipbookFramerate = true, NumberRange.new(0)
	end
	e.Color = color
	e.Transparency = NumberSequence.new(0)
	e.LightInfluence, e.LightEmission = 0, 0
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, middle, half),
		NumberSequenceKeypoint.new(0.5, middle * (1 - (1 - rest) * 0.25), half * (1 - (1 - rest) * 0.25)),
		NumberSequenceKeypoint.new(1, middle * rest, half * rest),
	})
	e.Lifetime = NumberRange.new(kind.life[1], kind.life[2])
	e.Speed = NumberRange.new(kind.speed[1], kind.speed[2])
	e.EmissionDirection = kind.side or Enum.NormalId.Top
	e.SpreadAngle = Vector2.new(kind.spread, kind.spread)
	e.Acceleration, e.Drag = Vector3.new(0, kind.gravity, 0), kind.drag
	e.ZOffset = kind.front or 0
	e.Rotation, e.RotSpeed = NumberRange.new(0), NumberRange.new(0)
	e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	if kind.ring then
		e.Shape, e.ShapePartial = Enum.ParticleEmitterShape.Disc, kind.ring
	end
	return e
end

local function newBox(name: string): Box
	local kind = KINDS[name]
	local part = Instance.new("Part")
	part.Name, part.Transparency, part.Size = name, 1, Vector3.one * 0.2
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	local emitters = {}
	local colors = if kind.ages then { inSteps(kind.ages) } else {}
	for _, hex in kind.colors or {} do
		table.insert(colors, ColorSequence.new(Color3.fromHex(hex)))
	end
	if #colors == 0 then
		colors[1] = ColorSequence.new(Color3.new(1, 1, 1)) -- the picture has its own colours
	end
	for _, color in colors do
		local e = emitterOf(kind, color)
		e.Parent = part
		table.insert(emitters, e)
	end
	part.Parent = home
	return { part = part, emitters = emitters }
end

function Effects.load(folder: Instance)
	home = folder
	for name in KINDS do
		pools[name] = { boxes = { newBox(name) }, last = 1, used = 0 }
	end
end

-- count particles from anywhere in a box of this size (without it: from one point) that stands in this frame
function Effects.emit(name: string, frame: CFrame, count: number, size: Vector3?)
	local pool = pools[name]
	if not pool then
		return
	end
	count = math.min(math.floor(count * quality + math.random()), math.floor(left))
	if count < 1 then
		return
	end
	left -= count
	pool.used += 1
	if pool.used > #pool.boxes and #pool.boxes < MOST_BOXES then
		table.insert(pool.boxes, pool.last + 1, newBox(name))
	end
	pool.last = pool.last % #pool.boxes + 1
	local box = pool.boxes[pool.last]
	local part, emitters = box.part, box.emitters
	local wanted = size or Vector3.one * 0.2
	if part.Size ~= wanted then
		part.Size = wanted
	end
	part.CFrame = frame
	local n = #emitters
	local first = math.random(n)
	for i = 1, math.min(n, count) do
		emitters[(first + i) % n + 1]:Emit((count + n - i) // n)
	end
end

-- call at the end of PreRender: what came out of the boxes is drawn now, so they can move again
function Effects.update(dt: number)
	left = math.min(AT_ONCE, left + PER_SECOND * dt)
	for _, pool in pools do
		pool.used = 0
	end
end

return Effects
