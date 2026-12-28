-- Run by hand in the editor: makes ReplicatedStorage.WeaponMeshes, the models and flat pictures of the weapons.
-- StarterPlayerScripts.WeaponsView draws copies of them. Safe to run again: it takes away only what it has made itself.
-- Meshes and pictures are uploaded to the group ("ScytheModel", "ScythePicture", "ScytheGlow" and so on).
-- The models have to stand ready in the place, because a running game may not put a glow picture on a model.
-- The flat pictures are on SurfaceGuis: they are always bright, and a glowing Decal is not drawn before the place is saved.
local AssetService = game:GetService("AssetService")
local RS = game:GetService("ReplicatedStorage")

-- middle = where the middle of the mesh was when it was drawn (studs); the weapons are put in their places by the point zero.
-- trail = the light it leaves behind: its picture (the head is at the top), both its sides and how many seconds it stays; flat = it
-- is not turned to the camera
local MODELS: { [string]: any } = {
	Scythe = { mesh = 89131662176693, picture = 71032948066098, glow = 115123320092944, middle = Vector3.new(-3.9116, 0.1348, 0) },
	LongHand = { mesh = 74485304244602, picture = 88881039748020, glow = 136731915862885, middle = Vector3.new(0, 0.285, -3.9) },
	ShortHand = { mesh = 75367917869956, picture = 88881039748020, glow = 136731915862885, middle = Vector3.new(0, 0.285, -1.9) },
	ClockFace = { mesh = 103199800759884, picture = 95284533492551, glow = 98516936050747, middle = Vector3.new(0, 0.275, 0) },
	Spear = {
		mesh = 84542478385900, picture = 84345904692037, glow = 106613485148430, middle = Vector3.new(-0.0219, 2.7, 0),
		trail = { picture = 137822089450625, from = Vector3.new(-1.75, 8.6, 0), to = Vector3.new(1.75, 8.6, 0), time = 0.17 },
	},
	-- these two spin, so the sides of their light are on the axis
	Shuriken = {
		mesh = 137232133056908, picture = 84345904692037, glow = 106613485148430, middle = Vector3.zero,
		trail = { picture = 110477490476507, from = Vector3.new(0, 1.1, 0), to = Vector3.new(0, -1.1, 0), time = 0.13 },
	},
	Card = {
		mesh = 87635163099296, picture = 94208638849653, glow = 129522175019962, middle = Vector3.zero,
		trail = { picture = 125807422690847, from = Vector3.new(0, 0, 1.4), to = Vector3.new(0, 0, -1.4), time = 0.13 },
	},
	Flask = { mesh = 139251858730421, picture = 107020982118768, glow = 130821443401493, middle = Vector3.new(0, 0.88, 0.1629) },
	FlaskGlass = { mesh = 138204182221474, picture = 108100862293629, clear = 0.3, middle = Vector3.new(0, 0.52, 0) }, -- clear = one sees through it
	Boulder = { mesh = 87264379253199, picture = 74363611138453, middle = Vector3.new(0.1066, 0.0398, 0.0211) },
	Revolver = { mesh = 129179067512321, picture = 85659723507186, middle = Vector3.new(0, -0.8635, -0.7976) },
	RevolverDrum = { mesh = 125751279726865, picture = 85659723507186, middle = Vector3.zero },
	RevolverHammer = { mesh = 72175722697959, picture = 85659723507186, middle = Vector3.new(0, 0.5535, 0.2371) },
	Bullet = {
		mesh = 100174343696175, picture = 85659723507186, glow = 82608902808318, middle = Vector3.new(0, 0, -0.06),
		trail = { picture = 97448104327984, from = Vector3.new(0, 0.36, 0), to = Vector3.new(0, -0.36, 0), time = 0.2 },
	},
	-- it spins clockwise, and the light follows its left point
	MoonBlade = {
		mesh = 118743657862693, picture = 101110634236499, glow = 82480343984097, middle = Vector3.new(0.0067, 0, -0.5335),
		trail = { picture = 114269852821410, from = Vector3.new(-2.19, 0, 2.29), to = Vector3.new(-1.57, 0, 1.79), time = 0.15, flat = true },
	},
	-- halves of killed enemies: they get the picture of the living one. whole = height of the mesh before it was cut
	SlimeTop = { mesh = 122843747679513, middle = Vector3.new(-0.0036, 0.3459, 0.0172), whole = 1.7767 },
	SlimeBottom = { mesh = 139081527225834, middle = Vector3.new(0, -0.349, 0), whole = 1.7767 },
	SlimeLeft = { mesh = 75436475617875, middle = Vector3.new(0.6318, 0, 0), whole = 1.7767 },
	SlimeRight = { mesh = 124886894742556, middle = Vector3.new(-0.6181, 0, 0), whole = 1.7767 },
	SkeletonLeft = { mesh = 122846288244632, middle = Vector3.new(0.9069, -0.0068, 0), whole = 5.588 },
	SkeletonRight = { mesh = 88911195517060, middle = Vector3.new(-0.8932, 0.0193, -0.0089), whole = 5.588 },
	MummyLeft = { mesh = 94953725642799, middle = Vector3.new(0.6489, 0, 0), whole = 4.032 },
	MummyRight = { mesh = 108776875701649, middle = Vector3.new(-0.6352, -0.1431, 0.8025), whole = 4.032 },
	WarriorLeft = { mesh = 139522817129385, middle = Vector3.new(0.9291, -0.0382, -0.7311), whole = 6.0442 },
	WarriorRight = { mesh = 125211430976202, middle = Vector3.new(-0.9154, 0, 0.0778), whole = 6.0442 },
}
-- size = studs of one frame, cell = its pixels, columns = how many frames are next to each other in the picture
local PICTURES = {
	ScytheCut = { picture = 79439315961770, size = 32, cell = 64, columns = 4, sides = { "Top", "Bottom" } },
	ClockTrail = { picture = 100005333319735, size = 22.4, cell = 64, columns = 4, sides = { "Top" } },
	ClockWave = { picture = 110960444217465, size = 27.2, cell = 64, columns = 4, sides = { "Top" } },
	ClockFade = { picture = 74833856349072, size = 24, cell = 256, columns = 2, sides = { "Top" } },
	Acid = { picture = 96085028132438, size = 17.2, cell = 64, columns = 4, sides = { "Top" } }, -- puddle: 0-7 bubbles, 8-13 falls apart, 16-23 the wave
	MoonWave = { picture = 131625973860332, size = 12, cell = 48, columns = 4, sides = { "Top" } },
}
-- What rolls over the ground and tears it up: a strip that stays where it was drawn. The picture repeats after `long` studs.
local TRACKS = {
	BoulderTrack = { picture = 95486933079190, wide = 2.4, long = 12.8, time = 0.95 },
}
local FAR = 220 -- studs from the camera; farther away the fog begins, and it does not cover these pictures

local NAME, MARK = "WeaponMeshes", "budowanie/WeaponMeshes.build"
local old = RS:FindFirstChild(NAME)
assert(not old or old:GetAttribute("MadeBy") == MARK, `ReplicatedStorage has another {NAME}, nothing was changed`)

local folder = Instance.new("Folder")
folder.Name = NAME
folder:SetAttribute("MadeBy", MARK)

local function still(part: BasePart, name: string)
	part.Name = name
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Parent = folder
end

-- a Trail between two places of a part; without a change it is a light that is always turned to the camera
local function trailOn(part: BasePart, from: Vector3, to: Vector3, picture: number, time: number): Trail
	local trail = Instance.new("Trail")
	local one, other = Instance.new("Attachment"), Instance.new("Attachment")
	one.Position, other.Position = from, to
	one.Parent, other.Parent = part, part
	trail.Attachment0, trail.Attachment1 = one, other
	trail.TextureContent, trail.TextureMode = Content.fromAssetId(picture), Enum.TextureMode.Stretch
	trail.Lifetime, trail.FaceCamera, trail.Enabled = time, true, false
	trail.Transparency, trail.LightInfluence = NumberSequence.new(0), 0
	trail.Parent = part
	return trail
end

for name, model in MODELS do
	local part = AssetService:CreateMeshPartAsync(Content.fromAssetId(model.mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	part:SetAttribute("Middle", model.middle)
	part:SetAttribute("Whole", model.whole)
	if model.picture then
		local look = Instance.new("SurfaceAppearance")
		look.ColorMapContent = Content.fromAssetId(model.picture)
		if model.clear then
			look.AlphaMode, part.Transparency = Enum.AlphaMode.Transparency, model.clear
		elseif model.glow then
			look.EmissiveMaskContent = Content.fromAssetId(model.glow)
		end
		look.ResampleMode = Enum.ResamplerMode.Pixelated
		look.Parent = part
	end
	if model.trail then
		local trail = trailOn(part, model.trail.from, model.trail.to, model.trail.picture, model.trail.time)
		trail.FaceCamera = not model.trail.flat
	end
	still(part, name)
end

for name, track in TRACKS do
	local part = Instance.new("Part")
	part.Size, part.Transparency, part.CastShadow = Vector3.one * 0.2, 1, false
	part:SetAttribute("Middle", Vector3.zero) -- WeaponsView moves it like a model
	local trail = trailOn(part, Vector3.new(-track.wide / 2, 0, 0), Vector3.new(track.wide / 2, 0, 0), track.picture, track.time)
	trail.FaceCamera, trail.LightInfluence = false, 1
	trail.TextureMode, trail.TextureLength, trail.MinLength = Enum.TextureMode.Static, track.long, 0.6
	trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.7, 0.9), NumberSequenceKeypoint.new(1, 0) })
	still(part, name)
end

for name, flat in PICTURES do
	local part = Instance.new("Part")
	part.Size, part.Transparency, part.CastShadow = Vector3.new(flat.size, 0.05, flat.size), 1, false
	part:SetAttribute("Cell", flat.cell)
	part:SetAttribute("Columns", flat.columns)
	for _, side in flat.sides do
		local gui = Instance.new("SurfaceGui")
		gui.Name, gui.Face, gui.Enabled = side, (Enum.NormalId :: any)[side], false
		gui.LightInfluence, gui.MaxDistance = 0, FAR
		gui.SizingMode, gui.CanvasSize = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(flat.cell, flat.cell)
		local picture = Instance.new("ImageLabel")
		picture.Name, picture.BackgroundTransparency, picture.Size = "Picture", 1, UDim2.fromScale(1, 1)
		picture.ImageContent, picture.ResampleMode = Content.fromAssetId(flat.picture), Enum.ResamplerMode.Pixelated
		picture.Rotation = 90 -- now up in the picture is -Z of the part, and right is +X
		picture.Parent = gui
		gui.Parent = part
	end
	still(part, name)
end

if old then
	old:Destroy()
end
folder.Parent = RS
return `{NAME}: {#folder:GetChildren()} models and pictures`
