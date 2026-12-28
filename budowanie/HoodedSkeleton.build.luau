-- Run by hand in the editor: puts the hooded skeleton (the owner picked it on 2026-12-28) into ServerScriptService.Moby in place
-- of the classic one, together with the half rib it throws. Both keep their names, "Szkielet" and "Zebro", their numbers and
-- their bones: the joints are the same, so RuchMobow, the throw and the hitboxes work as before.
-- Made from tekstury/szkielet5.glb, szkielet5_zebro.glb and szkielet5_wgraj.png and uploaded to the group from the editor.
-- Safe to run again. After it run budowanie/WeaponMeshes.build.luau: it has the halves of the skeleton killed by a card.
local MESH, RIB, PICTURE = 72269430915371, 81793874687941, 124149496190527
local DRY = true -- only checks and says what it would do

local AssetService = game:GetService("AssetService")
assert(MESH ~= 0 and RIB ~= 0 and PICTURE ~= 0, "upload the files first and write their ids here")

-- the box of the points in the .glb files, in studs with the feet at zero; the import turns the model, so its face is at +Z
local OLD_LOW, OLD_HIGH = Vector3.new(-1.5803, -0.0385, -2.2434), Vector3.new(2.0198, 5.5495, 0.9951)
local LOW, HIGH = Vector3.new(-1.6240, -0.0625, -2.0716), Vector3.new(2.0537, 6.4744, 1.5371)
local function hipsIn(low: Vector3, high: Vector3): Vector3 -- the point between the feet, seen from the middle of the mesh
	local middle = (low + high) / 2
	return Vector3.new(middle.X, -middle.Y, middle.Z)
end

local folder = game:GetService("ServerScriptService").Moby
local oldBody, oldRib = folder.Szkielet, folder.Zebro
local done = oldBody:GetAttribute("Look") == "Hooded"
local hips = oldBody:FindFirstChild("biodra")
assert(hips, "the skeleton has no bones")
local want = if done then hipsIn(LOW, HIGH) else hipsIn(OLD_LOW, OLD_HIGH)
assert((hips.Position - want).Magnitude < 0.02, `the bones are somewhere else than in the file: {hips.Position}, not {want}`)

local function remake(old: MeshPart, mesh: number, size: Vector3?): MeshPart
	local part = AssetService:CreateMeshPartAsync(Content.fromAssetId(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	if size then
		assert((part.Size - size).Magnitude < 0.03, `{old.Name}: the uploaded mesh has the size {part.Size}, not {size}`)
	end
	part.Name, part.Color, part.Material = old.Name, old.Color, old.Material
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = old.Anchored, old.CanCollide, old.CanTouch, old.CanQuery
	part.CastShadow, part.CFrame = old.CastShadow, old.CFrame
	for name, value in old:GetAttributes() do
		part:SetAttribute(name, value)
	end
	for _, child in old:GetChildren() do
		if not child:IsA("SurfaceAppearance") then
			child:Clone().Parent = part
		end
	end
	local look = old:FindFirstChildOfClass("SurfaceAppearance"):Clone()
	look.ColorMapContent = Content.fromAssetId(PICTURE)
	look.Parent = part
	return part
end

local body = remake(oldBody, MESH, HIGH - LOW)
body.biodra.Position = hipsIn(LOW, HIGH)
body:SetAttribute("Look", "Hooded")
local rib = remake(oldRib, RIB)
local text = `body {oldBody.Size} -> {body.Size}, rib {oldRib.Size} -> {rib.Size}, bones {#body:GetDescendants() - 1}`
if DRY then
	body:Destroy()
	rib:Destroy()
	return "only a try: " .. text
end
oldBody:Destroy()
oldRib:Destroy()
body.Parent, rib.Parent = folder, folder
return text
