-- Builds ReplicatedStorage.GolemSpike: the stone spikes of a golem's attacks (StarterPlayerScripts.GolemView.Spikes draws copies):
-- one big spike and two small ones, one solid, nothing is uploaded. Run it in Edit; it can be run again.
local GeometryService = game:GetService("GeometryService")
local RS = game:GetService("ReplicatedStorage")
local COLOR = Color3.fromRGB(88, 90, 102)

-- a pyramid out of four corner wedges, its foot in the middle of `at`
local parts = {}
local function spike(at, wide, high)
	for i = 0, 3 do
		local w = Instance.new("CornerWedgePart")
		w.Anchored = true
		w.Size = Vector3.new(wide / 2, high, wide / 2)
		-- the highest corner of a corner wedge is at +X, -Z: that corner goes to the middle
		w.CFrame = at * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(-wide / 4, high / 2, wide / 4)
		w.Color, w.Material = COLOR, Enum.Material.Slate
		table.insert(parts, w)
	end
end
spike(CFrame.Angles(0, 0.4, 0.05), 5, 13.6)
spike(CFrame.new(1.8, 0, 0.9) * CFrame.Angles(0, 1.1, 0) * CFrame.Angles(0, 0, -0.3), 3, 7.5)
spike(CFrame.new(-1.6, 0, -0.9) * CFrame.Angles(0, 0.2, 0) * CFrame.Angles(0, 0, 0.34), 2.8, 6)

local solids = GeometryService:UnionAsync(table.remove(parts, 1), parts, {
	CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Performance, SplitApart = false,
})
local solid = solids[1]
solid.Name = "GolemSpike"
solid.UsePartColor = true
solid.Color, solid.Material = COLOR, Enum.Material.Slate
solid.Anchored = true
solid.CanCollide, solid.CanTouch, solid.CanQuery, solid.CastShadow = false, false, false, false
solid.CFrame = CFrame.new()
local old = RS:FindFirstChild("GolemSpike")
if old then
	old:Destroy()
end
solid.Parent = RS
return tostring(solid.Size) .. " tri " .. solid.TriangleCount
