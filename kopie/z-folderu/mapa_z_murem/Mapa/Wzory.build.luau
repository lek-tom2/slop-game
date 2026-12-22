-- Jednorazowy skrypt budujący (uruchamiany w trybie edycji, nie w grze): tworzy folder
-- ServerScriptService.Mapa.Wzory z gotowymi bryłami, które Mapa.Ozdoby klonuje i skaluje.
--   Drzewo1..4 (Model: Pien + Korona), Krzak (Part), Trawa1..3 (kępki na polu 28x28)
-- Każda bryła ma atrybut Srodek = CFrame względem podstawy (0, 0, 0). Pnie i korony mają dokładną kolizję
-- (zwykła "Default" odstaje od liści nawet o 2 studsy, więc gracz odbijałby się od powietrza).
local MS = game:GetService("MaterialService")
local los = Random.new(77)
local DOKLADNA, PUDELKO = Enum.CollisionFidelity.PreciseConvexDecomposition, Enum.CollisionFidelity.Box
local roboczy = Instance.new("Folder") -- CSG działa tylko na częściach podpiętych do gry
roboczy.Name = "_WzoryRobocze"
roboczy.Parent = game:GetService("ServerStorage")

-- ten sam wgrany obrazek co kamień, w innej skali (nic nowego do wgrania); kolor liści i kory nadaje Ozdoby
local function wariant(nazwa, baza, wzor, studsy)
	local v = MS:FindFirstChild(nazwa) or Instance.new("MaterialVariant")
	v.Name = nazwa
	v.BaseMaterial = baza
	v.ColorMap = MS[wzor].ColorMap
	v.StudsPerTile = studsy
	v.MaterialPattern = Enum.MaterialPattern.Regular
	v.Parent = MS
end
wariant("LiscPixel", Enum.Material.LeafyGrass, "KamienPixel", 14)
wariant("KoraPixel", Enum.Material.Wood, "KamienPixel", 9)

local function klocek(rozmiar, cf, klasa)
	local p = Instance.new(klasa or "Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = rozmiar
	p.CFrame = cf
	p.Parent = roboczy
	return p
end
local function suma(lista, kolizja)
	if #lista == 1 then
		return lista[1]
	end
	local u = lista[1]:UnionAsync({ table.unpack(lista, 2) }, kolizja or DOKLADNA)
	u.Parent = roboczy
	return u
end

-- kanciasta "kula": część wspólna kilku losowo obróconych sześcianów. Przecinamy po jednym, bo
-- IntersectAsync z listą przecina z SUMĄ tych części (wychodzą pudełka z wyszczerbionymi rogami)
local function bryla(srodek, rozmiar)
	local b
	for _ = 1, 4 do
		local obrot = CFrame.Angles(los:NextNumber(0, 6.28), los:NextNumber(0, 6.28), los:NextNumber(0, 6.28))
		local k = klocek(Vector3.one * 8.6 * los:NextNumber(0.95, 1.05), obrot)
		if b then
			b = b:IntersectAsync({ k }, DOKLADNA)
			b.Parent = roboczy
		else
			b = k
		end
	end
	b.Size = rozmiar
	b.CFrame = CFrame.new(srodek)
	return b
end

-- jajo: taka sama bryła ścięta dookoła, więc zwęża się ku górze (promień: dol na 1/3 wysokości, gora na czubku)
local function jajo(srodek, rozmiar, dol, gora)
	local b = bryla(srodek, rozmiar)
	local y = srodek.Y - rozmiar.Y * 0.2
	local kat = math.atan2(dol - gora, rozmiar.Y * 0.7)
	local tnij = {}
	for k = 0, 6 do
		local cf = CFrame.new(srodek.X, y, srodek.Z) * CFrame.Angles(0, (k + los:NextNumber(-0.15, 0.15)) * 2 * math.pi / 7, 0)
			* CFrame.new(0, 0, dol) * CFrame.Angles(-kat, 0, 0) * CFrame.new(0, 0, 10)
		table.insert(tnij, klocek(Vector3.new(60, 80, 20), cf))
	end
	local j = b:SubtractAsync(tnij, DOKLADNA)
	j.Parent = roboczy
	return j
end

-- zwężający się sześciokątny pal od a do b (promień ra na dole, rb na górze)
local function pal(a, b, ra, rb)
	local dl = (b - a).Magnitude
	local os = (b - a).Unit
	local bok = if math.abs(os.Y) > 0.99 then Vector3.xAxis else os:Cross(Vector3.yAxis).Unit
	local ramka = CFrame.fromMatrix(a:Lerp(b, 0.5), bok, os) -- oś Y wzdłuż pala
	local rdzen = klocek(Vector3.new(ra * 3, dl, ra * 3), ramka)
	local tnij = {}
	for k = 0, 5 do
		local kat = math.atan2(ra - rb, dl)
		local sr = (ra + rb) / 2
		local cf = ramka * CFrame.Angles(0, k * math.pi / 3, 0) * CFrame.new(0, 0, sr) * CFrame.Angles(-kat, 0, 0) * CFrame.new(0, 0, ra * 2)
		table.insert(tnij, klocek(Vector3.new(ra * 8, dl * 1.5, ra * 4), cf))
	end
	local p = rdzen:SubtractAsync(tnij, DOKLADNA)
	p.Parent = roboczy
	return p
end

local folder = Instance.new("Folder")
folder.Name = "Wzory"
local function gotowe(p, nazwa, material, war, rodzic)
	p.Name = nazwa
	p.UsePartColor = true
	p.Color = Color3.new(1, 1, 1)
	p.Material = material
	p.MaterialVariant = war
	p.Anchored = true
	p.CanTouch = false
	p:SetAttribute("Srodek", p.CFrame)
	p.Parent = rodzic
end
local function drzewo(nazwa, pnie, kule) -- kula: { środek, rozmiar } albo { środek, rozmiar, dol, gora } dla jaja
	local m = Instance.new("Model")
	m.Name = nazwa
	local a, b = {}, {}
	for _, p in pnie do
		table.insert(a, pal(p[1], p[2], p[3], p[4]))
	end
	for _, k in kule do
		table.insert(b, if k[3] then jajo(k[1], k[2], k[3], k[4]) else bryla(k[1], k[2]))
	end
	gotowe(suma(a), "Pien", Enum.Material.Wood, "KoraPixel", m)
	gotowe(suma(b), "Korona", Enum.Material.LeafyGrass, "LiscPixel", m)
	m.Parent = folder
end
local V = Vector3.new

-- 1) krępe: prosty pień, cztery bryły
drzewo("Drzewo1", { { V(0, -0.5, 0), V(0.3, 9, 0), 1.7, 1.0 }, { V(0.2, 7, 0), V(-4, 10, 1), 0.6, 0.4 }, { V(0.2, 7.5, 0), V(4, 10.5, -1), 0.6, 0.4 } }, {
	{ V(0.5, 15.5, 0), V(10, 9, 10) },
	{ V(-4.8, 10.8, 1.5), V(7.5, 6.8, 7.5) },
	{ V(4.8, 11.3, -1.5), V(8, 7, 8) },
	{ V(0.5, 10.6, 4), V(7, 6.5, 7) },
})
-- 2) wysokie: gruby pień i jedna wielka jajowata korona
drzewo("Drzewo2", { { V(0, -0.5, 0), V(0, 13, 0), 1.9, 1.3 } }, {
	{ V(0, 21.5, 0), V(15, 22, 15), 6.8, 3.4 },
})
-- 3) krzywe: wygięty pień, gałęzie na boki, bryły osobno
drzewo("Drzewo3", { { V(0, -0.5, 0), V(1, 6.5, 0), 1.5, 1.1 }, { V(0.9, 6, 0), V(-1.2, 13, 0.6), 1.15, 0.7 }, { V(0.7, 7.5, 0), V(6, 10.5, 0.5), 0.65, 0.4 }, { V(0, 9, 0.3), V(-5.5, 11, -1.5), 0.6, 0.4 } }, {
	{ V(-1.2, 16.2, 0.6), V(9.5, 8, 9) },
	{ V(7.2, 12, 0.5), V(7, 6, 6.5) },
	{ V(-6.6, 12, -1.8), V(7.5, 6.5, 7) },
})
-- 4) rozłożyste: duża płaska bryła z boku
drzewo("Drzewo4", { { V(0, -0.5, 0), V(-0.8, 7, 0.4), 1.6, 1.1 }, { V(-0.8, 6.5, 0.4), V(1.6, 12, 0), 1.1, 0.6 }, { V(-0.4, 7.5, 0.3), V(-5, 9.5, 1.5), 0.6, 0.35 } }, {
	{ V(1.2, 15.5, 0), V(12, 8.5, 10) },
	{ V(7, 11.8, -1.5), V(9.5, 6.5, 8.5) },
	{ V(-5.8, 10.5, 1.8), V(6.5, 5.8, 6) },
	{ V(-1.5, 11.8, -3.5), V(6.5, 5.5, 6) },
})
-- krzak: dwie niskie bryły
gotowe(suma({ bryla(V(0, 1.2, 0), V(5, 3.6, 4.6)), bryla(V(2.6, 0.8, 1), V(3.6, 2.6, 3.4)) }), "Krzak", Enum.Material.LeafyGrass, "LiscPixel", folder)

-- 5) trawa: 8 kępek po 3 źdźbła na polu 28x28 jako jedna bryła
for n = 1, 3 do
	local zdzbla = {}
	for k = 0, 7 do
		local kom = if k >= 4 then k + 1 else k -- siatka 3x3 bez środka
		local x = (kom % 3 - 1) * 9.3 + los:NextNumber(-3, 3)
		local z = (kom // 3 - 1) * 9.3 + los:NextNumber(-3, 3)
		local kat0 = los:NextNumber(0, 6.28)
		for s = 0, 2 do
			local h = los:NextNumber(1.1, 2)
			local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, kat0 + s * 2.1 + los:NextNumber(-0.3, 0.3), 0)
				* CFrame.new(0, 0, 0.5) * CFrame.Angles(0.35, 0, 0) * CFrame.new(0, h / 2 - 0.2, 0)
			table.insert(zdzbla, klocek(V(0.18, h, 0.6), cf, "WedgePart"))
		end
	end
	local t = suma(zdzbla, PUDELKO) -- źdźbło jest mniejsze niż piksel tekstury, więc zwykły matowy materiał (plastik błyszczy na biało)
	gotowe(t, "Trawa" .. n, Enum.Material.Plaster, "", folder)
	t.CanCollide = false
	t.CanQuery = false
	t.CastShadow = false
end

local cel = game:GetService("ServerScriptService").Mapa
local stary = cel:FindFirstChild("Wzory")
if stary then
	stary:Destroy()
end
folder.Parent = cel
roboczy:Destroy()
local out = {}
for _, d in folder:GetDescendants() do
	if d:IsA("PartOperation") then
		table.insert(out, d:GetFullName() .. " " .. tostring(d.Size) .. " @ " .. tostring(d:GetAttribute("Srodek")) .. " tri " .. d.TriangleCount .. " " .. d.CollisionFidelity.Name)
	end
end
return table.concat(out, "\n")
