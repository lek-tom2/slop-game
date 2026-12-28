-- Run by hand in the editor, after the scripts BoneKingConfig, BoneKingMotion, BoneKingView (ReplicatedStorage) and BoneKingShow
-- (WystawaBETA.MOBS) are in: makes ReplicatedStorage.BoneKing, the model of the boss, ServerScriptService.Moby.BoneKing,
-- his invisible body, and puts a copy of the model on the exhibition.
-- Safe to run again, it makes both anew. The meshes and pictures were uploaded to the group from the editor on 2026-12-28.
-- He stands on a block of earth there: the exhibition has no ground, and he has to come out of something.
local RS = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")
assert(not game:GetService("RunService"):IsRunning(), "a test is running")
local Config = require(RS.BoneKingConfig:Clone())
local Piksele = require(RS.Piksele:Clone())
local SKINNED = { "gnd", "body", "ribL", "ribR", "cape", "head", "jaw", "crown", "upL", "foL", "haL", "upR", "foR", "haR" }
local GREEN, RED = Color3.fromHex("2be070"), Color3.fromHex("ff3355")
local PIECES = { -- Middle = the middle of the mesh, seen from the ground under him
	{ name = "Body1", mesh = 70696254722995, picture = 80417923252712, middle = Vector3.new(1.46262, 16.87309, 0.02284), size = Vector3.new(29.2684, 37.5253, 22.9632), bones = SKINNED },
	{ name = "Body2", mesh = 93979474234285, picture = 96757354729553, middle = Vector3.new(1.5581, 16.85419, -2.06318), size = Vector3.new(30.7489, 37.5631, 24.883), bones = { "fiL", unpack(SKINNED) } },
	{ name = "Gems", mesh = 132374644366940, color = RED, middle = Vector3.new(4.67166, 15.80877, -2.56236), size = Vector3.new(17.7658, 15.741, 9.4298), bones = { "body", "crown", "haR" } },
	{ name = "Runes", mesh = 81138520452595, color = GREEN, middle = Vector3.new(13.36215, 25.27864, -8.97309), size = Vector3.new(1.3847, 7.3869, 2.7061), bones = {} },
	{ name = "Eyes", mesh = 90908834337260, color = GREEN, middle = Vector3.new(0.26424, 17.96251, -6.53602), size = Vector3.new(4.4976, 1.0172, 0.8789), bones = {} },
	{ name = "Heart", mesh = 106133218571300, color = GREEN, middle = Vector3.new(0.10265, 7.65306, -0.44683), size = Vector3.new(3.5348, 4.5197, 3.3346), bones = {} },
}
local HOME = CFrame.lookAt(Vector3.new(1492, 0, 815), Vector3.new(0, 0, 815)) -- behind the golems, he looks at the map

local function still(part: BasePart)
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
end

local king = Instance.new("Model")
king.Name = "BoneKing"
local root = Instance.new("Part") -- on the ground under him, its front is his front
root.Name, root.Size, root.Transparency = "Root", Vector3.one, 1
still(root)
root.Parent = king
king.PrimaryPart = root
for _, p in PIECES do
	local part = AssetService:CreateMeshPartAsync(Content.fromAssetId(p.mesh), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
	assert((part.Size - p.size).Magnitude < 0.01, `{p.name} has the size {part.Size}`)
	part.Name = p.name
	part.CFrame = CFrame.new(p.middle)
	part:SetAttribute("Middle", p.middle)
	part:SetAttribute("FullSize", part.Size)
	if p.picture then
		part.Material, part.CastShadow = Enum.Material.SmoothPlastic, true
		part.TextureContent = Content.fromAssetId(p.picture)
	else
		part.Material, part.Color, part.CastShadow = Enum.Material.Neon, p.color, false
	end
	still(part)
	for _, name in p.bones do
		local place = Config.PIVOT[name] * Config.SCALE
		local bone = Instance.new("Bone")
		bone.Name = name
		bone.CFrame = CFrame.new(Vector3.new(-place.X, place.Y, -place.Z) - p.middle)
		bone.Parent = part
	end
	part.Parent = king
end
local light = Instance.new("PointLight")
light.Color, light.Range, light.Brightness, light.Shadows = GREEN, 18, 0.5, false
light.Parent = king.Heart

local before = RS:FindFirstChild("BoneKing")
if before then
	before:Destroy()
end
king.Parent = RS

-- the invisible box the server moves (ServerScriptService.Moby clones it and stops without it); HEIGHT because weapons aim at its middle
local moby = game:GetService("ServerScriptService").Moby
before = moby:FindFirstChild("BoneKing")
if before then
	before:Destroy()
end
local body = Instance.new("Part")
body.Name, body.Size = "BoneKing", Vector3.new(Config.FIGHT.BODY, Config.FIGHT.HEIGHT, Config.FIGHT.BODY)
body.CFrame = CFrame.new(0, Config.FIGHT.HEIGHT / 2, 0)
body.Transparency, body.CastShadow = 1, false
body.Anchored, body.CanCollide, body.CanTouch, body.CanQuery = true, false, false, false
body:SetAttribute("WysokoscWidoku", Config.FIGHT.TALL)
body.Parent = moby

local mobs = workspace.WystawaBETA.MOBS
local shown = king:Clone()
shown.Name = "Bone King"
shown.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
shown:PivotTo(HOME)
local earth = Instance.new("Part")
earth.Name, earth.Size, earth.Color, earth.Material = "Earth", Vector3.new(64, 46, 90), Color3.fromRGB(52, 66, 48), Enum.Material.SmoothPlastic
earth.TopSurface, earth.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
still(earth)
earth.CanCollide = true
earth.CFrame = HOME * CFrame.new(0, -23, -25)
earth.Parent = shown
local above = Instance.new("Attachment")
above.Name = "Sign"
above.Position = Vector3.new(0, 48, 0) - (shown.Body1:GetAttribute("Middle") :: Vector3)
above.Parent = shown.Body1
local function sign(name: string, text: string, width: number, up: number)
	local board = Instance.new("BillboardGui")
	board.Name, board.Size, board.StudsOffset, board.MaxDistance, board.LightInfluence, board.Adornee = name .. "Board", UDim2.fromScale(width, 2.7), Vector3.new(0, up, 0), 260, 0, above
	local label = Instance.new("TextLabel")
	label.Name, label.Size, label.BorderSizePixel, label.BackgroundColor3 = name, UDim2.fromScale(1, 1), 0, Piksele.PANEL
	label.FontFace, label.TextColor3, label.TextScaled, label.Text = Piksele.CZCIONKA, Color3.new(1, 1, 1), true, text
	local space = Instance.new("UIPadding")
	space.PaddingLeft, space.PaddingRight, space.PaddingTop, space.PaddingBottom = UDim.new(0.04, 0), UDim.new(0.04, 0), UDim.new(0.15, 0), UDim.new(0.15, 0)
	space.Parent, label.Parent, board.Parent = label, board, above
end
sign("Title", "Bone King", 14, 3.2)
sign("Animation", "IDLE", 24, 0)
before = mobs:FindFirstChild("Bone King")
if before then
	before:Destroy()
end
shown.Parent = mobs

if not mobs:FindFirstChild("BoneKingShowStart") then
	local start = Instance.new("Script")
	start.Name = "BoneKingShowStart"
	start.RunContext = Enum.RunContext.Client
	start.Source = "-- WystawaBETA.MOBS.BoneKingShowStart (Script, RunContext = Client): turns on the Bone King on the exhibition.\nrequire(script.Parent:WaitForChild(\"BoneKingShow\"))(script.Parent)\n"
	start.Parent = mobs
end
return `{#king:GetDescendants()} things in the model, on the exhibition at {HOME.Position}`
