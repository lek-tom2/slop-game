-- Uruchamiane ręcznie w edytorze: robi wzór moba "Golem" w SSS.Moby z golema "Mossy Golem" z wystawy.
-- Wystawa zostaje bez zmian. Wzór to niewidoczna bryła do zderzeń, a widoczne części są jej dziećmi (rysuje je MobyWidok).
local SCALE = 0.5 -- na wystawie ma 24 x 20,7 studsa, w grze 12 x 10,3
local WIDTH = 8 -- szerokość do zderzeń = rozmiar w Moby.RODZAJE.Golem; pięści sięgają 4 studsy przed środek
local HEIGHT = 10.5
local GROUND = Vector3.new(0, -10.01, 2.18) -- punkt na ziemi pod środkiem golema, względem części Cialo (przed skalą)

local moby = game:GetService("ServerScriptService").Moby
assert(not moby:FindFirstChild("Golem"), "wzór Golem już jest, najpierw go usuń")

local copy = workspace.WystawaBETA.GOLEMS["Mossy Golem"]:Clone()
for _, d in copy:GetDescendants() do
	if d:IsA("Attachment") then
		d:Destroy() -- podpis z wystawy
	end
end
copy.PrimaryPart = nil
copy.WorldPivot = CFrame.new(copy.Cialo.Position + GROUND)
copy:ScaleTo(SCALE)
copy:PivotTo(CFrame.Angles(0, math.pi, 0)) -- na wystawie patrzy w -Z, a moby mają twarz po stronie +Z

local root = Instance.new("Part")
root.Name = "Golem"
root.Size = Vector3.new(WIDTH, HEIGHT, WIDTH)
root.CFrame = CFrame.new(0, HEIGHT / 2, 0)
root.Transparency = 1
for _, p in copy:GetChildren() do
	p.CanQuery = false
	p.Parent = root
end
for _, p in { root, table.unpack(root:GetChildren()) } do
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false
end
copy:Destroy()
root.Parent = moby
