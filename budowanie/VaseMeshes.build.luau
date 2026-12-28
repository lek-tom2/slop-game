-- Run by hand in the editor: makes ReplicatedStorage.VaseMeshes, the models of both vases, whole and broken, and their pieces.
-- SSS.Vases puts copies of the whole ones on the map, StarterPlayerScripts.VasesView draws the rest. Safe to run again: it takes
-- away only what it has made itself. Meshes and pictures are uploaded to the group ("ClayVaseModel", "ClayPicture" and so on);
-- the number 0 = not uploaded yet.
local AssetService = game:GetService("AssetService")
local RS = game:GetService("ReplicatedStorage")

-- the vases were drawn 3.9 and 3.4 studs high, in the game they are 1.8 and 1.5 (Tomek: at least two times smaller);
-- VasesView reads it too (attribute Scale), so that the pieces fly a shorter way
local SCALE = 0.45

local PICTURES = { Clay = 0, Mossy = 0 }
-- middle = where the middle of the mesh was when it was drawn (studs, before SCALE); the point zero is on the ground under the vase
local MODELS = {
	ClayVase = { mesh = 0, picture = "Clay", middle = Vector3.new(0, 1.97, 0) },
	ClayBroken = { mesh = 0, picture = "Clay", middle = Vector3.new(0.106, 1.0474, 0) },
	ClayShard = { mesh = 0, picture = "Clay", middle = Vector3.zero },
	MossyVase = { mesh = 0, picture = "Mossy", middle = Vector3.new(0, 1.685, 0) },
	MossyBroken = { mesh = 0, picture = "Mossy", middle = Vector3.new(0.0081, 0.9681, 0.0006) },
	StoneShard = { mesh = 0, picture = "Mossy", middle = Vector3.zero },
	MossShard = { mesh = 0, picture = "Mossy", middle = Vector3.zero },
}

local NAME, MARK = "VaseMeshes", "budowanie/VaseMeshes.build"
local old = RS:FindFirstChild(NAME)
assert(not old or old:GetAttribute("MadeBy") == MARK, `ReplicatedStorage has another {NAME}, nothing was changed`)
for name, model in MODELS do
	assert(model.mesh ~= 0 and PICTURES[model.picture] ~= 0, name .. " is not uploaded yet, nothing was changed")
end

local folder = Instance.new("Folder")
folder.Name = NAME
folder:SetAttribute("MadeBy", MARK)
folder:SetAttribute("Scale", SCALE)
for name, model in MODELS do
	local part = AssetService:CreateMeshPartAsync(Content.fromAssetId(model.mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	local look = Instance.new("SurfaceAppearance")
	look.ColorMapContent = Content.fromAssetId(PICTURES[model.picture])
	look.ResampleMode = Enum.ResamplerMode.Pixelated
	look.Parent = part
	part.Size *= SCALE
	part:SetAttribute("Middle", model.middle * SCALE)
	part.Name = name
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Parent = folder
end
if old then
	old:Destroy()
end
folder.Parent = RS
return `{#folder:GetChildren()} models`
