-- Builds ReplicatedStorage.BoneKingSpike: one spike of bone, a pyramid 1 x 1 x 1 (StarterPlayerScripts.BoneKings.Spikes draws copies of
-- every size). One solid, nothing is uploaded. Run it in Edit; it can be run again.
local GeometryService = game:GetService("GeometryService")
local RS = game:GetService("ReplicatedStorage")

local parts = {}
for i = 0, 3 do
	local w = Instance.new("CornerWedgePart")
	w.Anchored = true
	w.Size = Vector3.new(2, 4, 2)
	-- the highest corner of a corner wedge is at +X, -Z: that corner goes to the middle
	w.CFrame = CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(-1, 2, 1)
	table.insert(parts, w)
end
local solid = GeometryService:UnionAsync(table.remove(parts, 1), parts, {
	CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Performance, SplitApart = false,
})[1]
solid.Name = "BoneKingSpike"
solid.UsePartColor = true
solid.Color, solid.Material = Color3.fromRGB(216, 204, 170), Enum.Material.SmoothPlastic
solid.Anchored = true
solid.CanCollide, solid.CanTouch, solid.CanQuery, solid.CastShadow = false, false, false, false
solid.Size = Vector3.one
solid.CFrame = CFrame.new()
local old = RS:FindFirstChild("BoneKingSpike")
if old then
	old:Destroy()
end
solid.Parent = RS
return tostring(solid.Size) .. " tri " .. solid.TriangleCount
