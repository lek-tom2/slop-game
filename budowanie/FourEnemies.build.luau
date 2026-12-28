-- Run by hand in the editor: puts the spider, the ghost and the two mimics into ServerScriptService.Moby, made from the models
-- on the exhibition (workspace.WystawaBETA.MOBS). Safe to run again. Nothing is uploaded: the meshes are already in the group.
-- The exhibition shows them as big as they are in the game; Moby makes every enemy 2 times bigger, so here they get half the size.
local MESHES = {
	Spider = { from = "Black Widow", id = 76337204113022 },
	Ghost = { from = "Ghost", id = 90970304410439 },
	Hermit = { from = "Hermit Mimic", id = 127951917255959 },
	Grabber = { from = "Grabber Mimic", id = 81335157414837 },
}
local PIXEL_NOW, PIXEL = 0.23, 0.115 -- studs in one pixel of the model there and here (RS.MobMoves.PIXEL)

local mobs = game:GetService("ServerScriptService").Moby
local pattern = mobs.Mumia -- anchored, no collisions, no shadow
local report = {}
for name, mesh in MESHES do
	local shown = workspace.WystawaBETA.MOBS[mesh.from]:FindFirstChildWhichIsA("MeshPart", true)
	assert(string.find(shown.MeshId, tostring(mesh.id)), `{mesh.from} has another mesh`)
	local part = shown:Clone()
	for _, thing in part:GetDescendants() do
		if thing:IsA("Bone") then
			thing.Transform = CFrame.identity
		elseif not thing:IsA("SurfaceAppearance") then
			thing:Destroy()
		end
	end
	local model = Instance.new("Model")
	part.Parent = model
	model.PrimaryPart = part
	model:ScaleTo(PIXEL / PIXEL_NOW * part.MeshSize.X / part.Size.X)
	part.Parent = nil
	model:Destroy()
	for _, property in { "Material", "Anchored", "CanCollide", "CanQuery", "CanTouch", "CastShadow", "DoubleSided", "Transparency", "Massless" } do
		part[property] = pattern[property]
	end
	part.Name = name
	part.CFrame = CFrame.identity
	for attribute in part:GetAttributes() do
		part:SetAttribute(attribute, nil)
	end
	local old = mobs:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	part.Parent = mobs
	table.insert(report, `{name} {part.Size}, ground {part.biodra.Position}`)
end
return table.concat(report, "\n")
