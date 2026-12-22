-- Jednorazowy skrypt (tryb edycji): stawia workspace.Filar, szczegółową wersję filaru, który ktoś dodał ręcznie.
-- Oryginał (klocek 6x30x6) leży w ServerStorage.KopiaFilar; nowy stoi w tym samym miejscu i ma tę samą wysokość.
local SS = game:GetService("ServerStorage")
local stary = SS.KopiaFilar
assert(not workspace:FindFirstChild("Filar"), "Filar juz stoi")
local los = Random.new(12)
local DOKLADNA = Enum.CollisionFidelity.PreciseConvexDecomposition
local JASNY, ZWYKLY, CIEMNY = Color3.new(0.92, 0.92, 0.92), Color3.new(0.8, 0.8, 0.82), Color3.new(0.38, 0.38, 0.42)
local rob = Instance.new("WorldModel")
rob.Name, rob.Archivable = "_FilarRoboczy", false
rob.Parent = SS
local function kl(x, y, z, sx, sy, sz, kolor, obrot)
	local p = Instance.new("Part")
	p.Anchored, p.Material, p.Color = true, Enum.Material.Brick, kolor
	p.Size, p.CFrame = Vector3.new(sx, sy, sz), CFrame.new(x, y, z) * (obrot or CFrame.identity)
	p.Parent = rob
	return p
end
local function obrot(a, b, c)
	return CFrame.Angles(math.rad(a), math.rad(b), math.rad(c))
end

-- bryły: { x, y, z, sx, sy, sz, kolor }
local BRYLY = {
	{ 0, 0.8, 0, 9, 1.6, 9, ZWYKLY }, { 0, 2.2, 0, 8, 1.2, 8, JASNY }, { 0, 3.3, 0, 7, 1, 7, ZWYKLY }, -- podstawa
	{ 0, 13.8, 0, 5.6, 20, 5.6, ZWYKLY }, { 0, 13.2, 0, 6.4, 1.2, 6.4, JASNY }, -- trzon i pas w połowie
	{ 0, 24.2, 0, 6.6, 0.9, 6.6, JASNY }, { 0, 25.4, 0, 7.6, 1.5, 7.6, ZWYKLY }, { 0, 27.2, 0, 8.8, 2.1, 8.8, JASNY }, -- głowica
	{ 0.3, 29.1, -0.2, 5.2, 1.8, 5.2, ZWYKLY }, -- ułamany kawałek tego, co filar podtrzymywał
}
local dodaj, nadmiar = {}, {}
for _, b in BRYLY do
	table.insert(dodaj, kl(table.unpack(b)))
	table.insert(nadmiar, kl(b[1], b[2], b[3], b[4] + 0.3, b[5] + 0.3, b[6] + 0.3, b[7]))
end
local tnij = {}
local function t(...)
	table.insert(tnij, kl(...))
end
for k = 0, 3 do
	local r = CFrame.Angles(0, k * math.pi / 2, 0)
	local function sciana(x, y, sx, sy, gl, kat, kolor) -- wcięcie w ścianie trzonu o głębokości gl
		local p = r * Vector3.new(x, y, 2.8)
		t(p.X, p.Y, p.Z, sx, sy, gl * 2, kolor or CIEMNY, r * CFrame.Angles(0, 0, math.rad(kat or 0)))
	end
	sciana(0, 8.2, 2.6, 6.4, 0.35, 0, ZWYKLY) -- płytkie płyciny nad i pod pasem
	sciana(0, 18.6, 2.6, 7.4, 0.35, 0, ZWYKLY)
	local rog = r * Vector3.new(2.8, 0, 2.8) -- ścięte krawędzie trzonu
	t(rog.X, 8.2, rog.Z, 0.9, 8, 0.9, ZWYKLY, r * obrot(0, 45, 0))
	t(rog.X, 18.9, rog.Z, 0.9, 8.8, 0.9, ZWYKLY, r * obrot(0, 45, 0))
	-- pęknięcie: łamana z cienkich wcięć
	local x, y = los:NextNumber(-1.6, 1.6), if k % 2 == 0 then 21.5 else 11.5
	for n = 1, if k % 2 == 0 then 5 else 4 do
		local kat, dl = (if n % 2 == 0 then 1 else -1) * los:NextNumber(18, 48), los:NextNumber(1.5, 2.3)
		local dx, dy = math.sin(math.rad(kat)) * dl, -math.cos(math.rad(kat)) * dl
		sciana(x + dx / 2, y + dy / 2, 0.34 - n * 0.03, dl + 0.25, 0.75, kat)
		x, y = x + dx, y + dy
	end
end
-- odłupane rogi i krawędzie
t(4.6, 28.2, 4.6, 4.2, 3.6, 4.2, CIEMNY, obrot(28, 38, 17))
t(-4.7, 26.6, 3.2, 2, 2.4, 2.6, CIEMNY, obrot(20, 15, 40))
t(-2.4, 30.4, -2.6, 4.4, 2.4, 4, CIEMNY, obrot(14, 25, 22))
t(3, 17.5, 3.1, 1.9, 3, 1.9, CIEMNY, obrot(20, 30, 12))
t(-3.1, 10.2, 3, 1.7, 2.4, 1.7, CIEMNY, obrot(10, 50, 25))
t(-3.3, 13.4, -3.3, 2, 2, 2, CIEMNY, obrot(35, 20, 15))
t(4.6, 1.6, 4.4, 2.4, 2, 2.6, CIEMNY, obrot(25, 40, 10))
t(-4.6, 1.9, -3.4, 1.6, 1.8, 2.4, CIEMNY, obrot(15, 20, 35))
t(3.1, 7, -3, 1.4, 1.9, 1.4, CIEMNY, obrot(30, 10, 20))

local cegla = dodaj[1]:UnionAsync({ table.unpack(dodaj, 2) }, DOKLADNA)
cegla.Parent = rob
cegla = cegla:SubtractAsync(tnij, DOKLADNA)
cegla.Parent = rob
-- odłamki leżące przy podstawie
local gruz = {
	kl(6, 0.7, 3.6, 2.4, 1.6, 1.9, ZWYKLY, obrot(8, 35, 6)), kl(4.4, 0.5, 6, 1.5, 1.2, 1.4, JASNY, obrot(12, 70, 10)),
	kl(-5.7, 0.45, 4.4, 1.6, 1.1, 1.3, ZWYKLY, obrot(6, 20, 14)), kl(6.6, 0.3, 6, 0.9, 0.8, 0.8, ZWYKLY, obrot(20, 10, 30)),
}
cegla = cegla:UnionAsync(gruz, DOKLADNA)
cegla.Parent = rob
-- mech: cienka warstwa na powierzchni, wycięta kanciastymi plamami
local skorupa = nadmiar[1]:UnionAsync({ table.unpack(nadmiar, 2) }, DOKLADNA)
skorupa.Parent = rob
skorupa = skorupa:SubtractAsync(tnij, DOKLADNA)
skorupa.Parent = rob
local plamy = {
	kl(-3.2, 2.2, 3.4, 5.4, 4.6, 5, JASNY, obrot(20, 35, 15)), kl(-3, 6.2, 3, 2.4, 6.4, 2.2, JASNY, obrot(8, 20, 12)),
	kl(3.6, 1.8, -3.6, 4.2, 3, 4.6, JASNY, obrot(15, 25, 20)), kl(-2.8, 27.6, 2.6, 4.6, 4, 4.8, JASNY, obrot(25, 30, 10)),
	kl(-3.6, 25, 4, 1.7, 5.4, 1.8, JASNY, obrot(5, 15, 8)), kl(3.2, 13.8, -1, 2, 1.9, 3.6, JASNY, obrot(15, 12, 10)),
	kl(2, 28.5, -3.4, 4.2, 2, 3.4, JASNY, obrot(10, 30, 12)),
}
local plama = plamy[1]:UnionAsync({ table.unpack(plamy, 2) }, DOKLADNA)
plama.Parent = rob
local mech = skorupa:IntersectAsync({ plama }, Enum.CollisionFidelity.Box)
mech.Parent = rob

local model = Instance.new("Model")
model.Name = "Filar"
cegla.Name, cegla.Material, cegla.MaterialVariant, cegla.UsePartColor = "Cegla", Enum.Material.Brick, "RuinyPixel", false
mech.Name, mech.Material, mech.MaterialVariant, mech.UsePartColor = "Mech", Enum.Material.LeafyGrass, "LisciePixel", true
mech.Color, mech.CanCollide, mech.CanQuery = Color3.new(0.9, 1, 0.88), false, false
local przesun = CFrame.new(stary.Position - Vector3.yAxis * stary.Size.Y / 2)
for _, p in { cegla, mech } do
	p.Anchored, p.CanTouch, p.SmoothingAngle = true, false, 0
	p.CFrame = przesun * p.CFrame
	p.Parent = model
end
model.PrimaryPart = cegla
model.WorldPivot = przesun
model.Parent = workspace
rob:Destroy()
local cf, s = model:GetBoundingBox()
return string.format("rozmiar %s, dol %.2f, trojkaty %d + %d", tostring(s), cf.Y - s.Y / 2, cegla.TriangleCount, mech.TriangleCount)
