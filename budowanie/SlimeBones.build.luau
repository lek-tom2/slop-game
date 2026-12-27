-- Run by hand in the editor: puts the green slime with bones into ServerScriptService.Moby, in place of the old "Slime".
-- Safe to run again. Needs ReplicatedStorage.SlimeHop, which moves these bones.
-- The shape, texture and size are the same as without bones; only the mesh is already 2.5 studs wide, like the other enemies
-- with bones. The bone "biodra" stands still in the point on the ground, the four others are the corners from SlimeHop.
-- After a change of CORNERS in SlimeHop set MESH to 0: the script then makes and uploads a new mesh and prints its id for
-- this line. Do it only when needed, because an uploaded mesh cannot be deleted.
local MESH = 135729340252293
local PLAIN_MESH = 82173984265647 -- the slime from slime.glb, without bones
local GROUP = 346820859
local WIDTH = 2.5

local AssetService = game:GetService("AssetService")
local CORNERS = require(game:GetService("ReplicatedStorage").SlimeHop:Clone()).czlony

-- the plain mesh with bones and weights, and the point on the ground in it
local function meshWithBones(): (EditableMesh, Vector3)
	local mesh = AssetService:CreateEditableMeshAsync(Content.fromAssetId(PLAIN_MESH), { FixedSize = false })
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, v in mesh:GetVertices() do
		low, high = low:Min(mesh:GetPosition(v)), high:Max(mesh:GetPosition(v))
	end
	local scale = WIDTH / (high.X - low.X)
	local ground = Vector3.new(0, low.Y * scale, 0)
	local root = mesh:AddBone({ Name = "biodra", CFrame = CFrame.new(ground), Virtual = false })
	local ids = {}
	for i, corner in CORNERS do
		ids[i] = mesh:AddBone({ Name = corner[1], ParentId = root, CFrame = CFrame.new(ground + corner[2]), Virtual = false })
	end
	-- weights = where the point is between the four corners, so moving the corners moves every point with them
	local top = CORNERS[4][2]
	local a, b, c = CORNERS[1][2] - top, CORNERS[2][2] - top, CORNERS[3][2] - top
	local volume = a:Dot(b:Cross(c))
	for _, v in mesh:GetVertices() do
		local p = mesh:GetPosition(v) * scale
		mesh:SetPosition(v, p)
		local d = p - ground - top
		local w = { d:Dot(b:Cross(c)) / volume, a:Dot(d:Cross(c)) / volume, a:Dot(b:Cross(d)) / volume }
		w[4] = 1 - w[1] - w[2] - w[3]
		local bones, weights, sum = {}, {}, 0
		for i = 1, 4 do
			assert(w[i] > -1e-4, "the corners in SlimeHop have to be outside the body")
			if w[i] > 1e-4 then
				table.insert(bones, ids[i])
				table.insert(weights, w[i])
				sum += w[i]
			end
		end
		for i, x in weights do
			weights[i] = x / sum
		end
		mesh:SetVertexBones(v, bones)
		mesh:SetVertexBoneWeights(v, weights)
	end
	return mesh, ground
end

if MESH == 0 then
	local uploaded = AssetService:CreatePlatformContentAsync((meshWithBones()), Enum.AssetType.Mesh, {
		Name = "Slime With Bones",
		Description = "Mesh with bones for the green slime, so it can hop",
		CreatorId = GROUP,
		CreatorType = Enum.AssetCreatorType.Group,
	})
	print("New mesh, write it to MESH: " .. tostring(uploaded.Uri))
	return
end

local folder = game:GetService("ServerScriptService").Moby
local old = folder.Slime
local slime = AssetService:CreateMeshPartAsync(Content.fromAssetId(MESH), { CollisionFidelity = Enum.CollisionFidelity.Box })
slime.Name = "Slime"
slime.Color = Color3.fromRGB(110, 200, 90)
slime.Material = Enum.Material.SmoothPlastic
slime.Anchored = true
slime.CanCollide = false
slime.CanTouch = false
slime.CanQuery = true
slime.CastShadow = false -- like all enemies
slime.CFrame = old.CFrame
old:FindFirstChildOfClass("SurfaceAppearance"):Clone().Parent = slime -- the pixel texture with the face
local root = Instance.new("Bone")
root.Name = "biodra"
root.Position = Vector3.new(0, -slime.Size.Y / 2, 0)
root.Parent = slime
for _, corner in CORNERS do
	local bone = Instance.new("Bone")
	bone.Name = corner[1]
	bone.Position = corner[2]
	bone.Parent = root
end
old:Destroy()
slime.Parent = folder
