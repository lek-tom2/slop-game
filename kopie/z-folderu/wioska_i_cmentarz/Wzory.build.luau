-- Jednorazowy skrypt budujący (uruchamiany w trybie edycji, nie w grze): tworzy folder
-- ServerScriptService.Mapa.Wzory z gotowymi bryłami, które Mapa.Ozdoby klonuje i skaluje.
--   Drzewo1..6 (Model: Pien + Korona, atrybut Zasieg = najdalszy punkt od osi pnia),
--   Krzak1..5 (Model: Liscie, czasem Galezie i Owoce), Trawa1..10 (kępki na polu 28x28),
--   Skala1..8 (Model: Kamien + Mech) i elementy budowli dla Mapa.Struktury (sekcja 7).
-- Atrybut Promien = koło zajęte przy ziemi (drzewa, krzaki, skały).
-- Każda bryła ma atrybut Srodek = CFrame względem podstawy (0, 0, 0). Pnie i korony mają dokładną kolizję
-- (zwykła "Default" odstaje od liści nawet o 2 studsy, więc gracz odbijałby się od powietrza).
local MS = game:GetService("MaterialService")
local los = Random.new(77)
local DOKLADNA, PUDELKO = Enum.CollisionFidelity.PreciseConvexDecomposition, Enum.CollisionFidelity.Box
local roboczy = Instance.new("WorldModel") -- CSG działa tylko na częściach podpiętych do gry; WorldModel, bo skały używają promieni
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
-- LisciePixel: osobny obrazek lisci (liscie_pixel.png), nie kopia kamienia
wariant("LisciePixel", Enum.Material.LeafyGrass, "KamienPixel", 14)
MS.LisciePixel.ColorMap = "rbxassetid://117946388884755"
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
-- kula: { środek, rozmiar } albo { środek, rozmiar, dol, gora } dla jaja; promien = promień pnia przy ziemi
local function drzewo(nazwa, pnie, kule, promien)
	local m = Instance.new("Model")
	m.Name = nazwa
	local a, b = {}, {}
	for _, p in pnie do
		table.insert(a, pal(p[1], p[2], p[3], p[4]))
	end
	for _, k in kule do
		table.insert(b, if k[3] then jajo(k[1], k[2], k[3], k[4]) else bryla(k[1], k[2]))
	end
	local pien, korona = suma(a), suma(b)
	-- zasięg: najdalszy punkt drzewa od osi pnia (Ozdoby sprawdza po nim, czy korona zmieści się na kafelku)
	local par, zasieg = RaycastParams.new(), 0
	par.FilterType = Enum.RaycastFilterType.Include
	par.FilterDescendantsInstances = { pien, korona }
	for y = 0.5, 62, 0.5 do
		for k = 0, 71 do
			local n = Vector3.new(math.cos(k * math.pi / 36), 0, math.sin(k * math.pi / 36))
			local r = roboczy:Raycast(Vector3.new(0, y, 0) + n * 30, n * -30, par)
			if r then
				zasieg = math.max(zasieg, Vector3.new(r.Position.X, 0, r.Position.Z).Magnitude)
			end
		end
	end
	m:SetAttribute("Zasieg", zasieg)
	m:SetAttribute("Promien", promien or 1.8)
	gotowe(pien, "Pien", Enum.Material.Wood, "KoraPixel", m)
	gotowe(korona, "Korona", Enum.Material.LeafyGrass, "LisciePixel", m)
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
-- krzaki: 5 wzorów, każdy to Model z atrybutem Promien (koło zajęte przy ziemi): Liscie (tylko ta bryła
-- koliduje, dlatego sięga prawie do ziemi), czasem Galezie i Owoce (owoce mają własne kolory)
local OWOCE = { Color3.new(1, 0.3, 0.32), Color3.new(0.85, 0.24, 0.3), Color3.new(1, 0.4, 0.34) } -- mnożą piaskowy obrazek skały
local function kepa(srodek, rozmiar) -- mniejsza bryła liści: z trzech sześcianów zamiast czterech, więc ma mniej trójkątów
	local b
	for _ = 1, 3 do
		local obrot = CFrame.Angles(los:NextNumber(0, 6.28), los:NextNumber(0, 6.28), los:NextNumber(0, 6.28))
		local k = klocek(Vector3.one * 8.6 * los:NextNumber(0.95, 1.05), obrot)
		b = if b then b:IntersectAsync({ k }, DOKLADNA) else k
		b.Parent = roboczy
	end
	b.Size = rozmiar
	b.CFrame = CFrame.new(srodek)
	return b
end
local function galaz(a, b) -- prosta gałązka od a do b
	return klocek(V(0.45, 0.45, (b - a).Magnitude), CFrame.lookAt(a:Lerp(b, 0.5), b))
end
local function krzak(nazwa, bryly, galezie, ileOwocow)
	local liscie = suma(bryly)
	local par = RaycastParams.new()
	par.FilterType = Enum.RaycastFilterType.Include
	par.FilterDescendantsInstances = { liscie }
	-- najmniejsze koło obejmujące liście do wysokości 3: do jego środka przesuwamy wzór
	local punkty = {}
	for y = 0.1, 3, 0.2 do
		for k = 0, 71 do
			local n = V(math.cos(k * math.pi / 36), 0, math.sin(k * math.pi / 36))
			local r = roboczy:Raycast(V(0, y, 0) + n * 20, n * -20, par)
			if r then
				table.insert(punkty, V(r.Position.X, 0, r.Position.Z))
			end
		end
	end
	local c, promien = Vector3.zero, 0
	for krok = 1, 400 do
		local dalej
		promien = 0
		for _, p in punkty do
			local d = (p - c).Magnitude
			if d > promien then
				promien, dalej = d, p
			end
		end
		c += (dalej - c) / (krok + 1)
	end
	-- owoce: kostki do połowy wciśnięte w liście, z góry i z boków, nie za blisko siebie
	local owoce = {}
	for _ = 1, 400 do
		if #owoce >= (ileOwocow or 0) then
			break
		end
		local kat, wznos = los:NextNumber(0, 6.28), los:NextNumber(0.35, 1.4)
		local n = V(math.cos(kat) * math.cos(wznos), math.sin(wznos), math.sin(kat) * math.cos(wznos))
		local cel = c + V(los:NextNumber(-0.6, 0.6) * promien, 0.6, los:NextNumber(-0.6, 0.6) * promien)
		local r = roboczy:Raycast(cel + n * 20, n * -20, par)
		local wolne = r ~= nil and r.Position.Y > 0.6
		for _, o in owoce do
			wolne = wolne and (o.Position - r.Position).Magnitude > 1.4
		end
		if wolne then
			local o = klocek(Vector3.one * los:NextNumber(0.5, 0.65), CFrame.new(r.Position))
			o.Color = OWOCE[los:NextInteger(1, #OWOCE)]
			table.insert(owoce, o)
		end
	end
	local m = Instance.new("Model")
	m.Name = nazwa
	m:SetAttribute("Promien", promien)
	liscie.CFrame -= c
	gotowe(liscie, "Liscie", Enum.Material.LeafyGrass, "LisciePixel", m)
	if galezie then
		local g = suma(galezie)
		g.CFrame -= c
		gotowe(g, "Galezie", Enum.Material.Wood, "KoraPixel", m)
	end
	if #owoce > 0 then
		local o = suma(owoce, PUDELKO)
		o.CFrame -= c
		gotowe(o, "Owoce", Enum.Material.Rock, "SkalaPixel", m)
		o.UsePartColor = false
		o.CanCollide = false
		o.CanQuery = false
		o.CastShadow = false
	end
	m.Parent = folder
end

-- 1) dwie niskie bryły
krzak("Krzak1", { bryla(V(0, 1.2, 0), V(5, 3.6, 4.6)), bryla(V(2.6, 0.8, 1), V(3.6, 2.6, 3.4)) })
-- następne mają własne ziarna, więc nie zmieniają siebie nawzajem ani pozostałych wzorów
-- 2) duży i gęsty: wysoka kopuła, dookoła niej cztery mniejsze bryły
los = Random.new(113)
krzak("Krzak2", {
	bryla(V(0, 2, 0), V(5, 5.2, 4.8)),
	kepa(V(-2.4, 1.3, 0.5), V(3.4, 3.6, 3.4)),
	kepa(V(2.3, 1.5, -0.5), V(3.5, 4.1, 3.4)),
	kepa(V(0.7, 0.9, 2.3), V(3.2, 2.9, 3)),
	kepa(V(-0.6, 1.1, -2.2), V(3.2, 3.3, 3)),
})
-- 3) wysoki i spiczasty, z dwóch pięter, przy nim dwa małe
los = Random.new(106)
krzak("Krzak3", {
	jajo(V(0, 1.55, 0), V(4, 4.3, 4), 1.85, 0.8),
	jajo(V(0.15, 3.5, 0.1), V(3.1, 4, 3.1), 1.45, 0.15),
	jajo(V(2.1, 1.1, 0.7), V(2.5, 3.4, 2.5), 1.15, 0.2),
	jajo(V(-1.3, 0.85, 1.8), V(2.2, 2.8, 2.2), 1.05, 0.2),
})
-- 4) rzadki: widoczne gałęzie, na końcach małe bryły liści, przy ziemi jedna niska
los = Random.new(104)
krzak("Krzak4", {
	kepa(V(-2.5, 2.8, 0.6), V(2.5, 2, 2.4)),
	kepa(V(2.2, 3.2, 0.9), V(2.7, 2.1, 2.5)),
	kepa(V(0.1, 4.4, -0.3), V(2.9, 2.2, 2.8)),
	kepa(V(-0.5, 2.2, -2.7), V(2.3, 1.9, 2.3)),
	kepa(V(-0.3, 0.6, 1.5), V(2.6, 2, 2.4)),
}, {
	klocek(V(0.55, 4.4, 0.55), CFrame.new(0, 1.7, 0)),
	galaz(V(0, 0.4, 0), V(-2.3, 2.6, 0.5)),
	galaz(V(0, 0.7, 0), V(2, 2.9, 0.8)),
	galaz(V(0, 0.2, 0), V(-0.4, 2, -2.4)),
})
-- 5) niski i szeroki, z czerwonymi jagodami
los = Random.new(113)
krzak("Krzak5", {
	kepa(V(0, 1.15, 0), V(4.8, 3.5, 4.4)),
	kepa(V(-2.3, 0.75, 0.9), V(3.3, 2.6, 3.2)),
	kepa(V(2.2, 0.85, -0.9), V(3.4, 2.8, 3.2)),
	kepa(V(0.9, 0.6, 2.2), V(3, 2.2, 2.8)),
}, nil, 10)

-- wysokie drzewa: wyraźnie wyższe od pozostałych. Własne ziarno, więc nie zmieniają innych wzorów
los = Random.new(82)
-- 5) smukły świerk: pięć kanciastych pięter liści, coraz węższych ku górze
drzewo("Drzewo5", { { V(0, -0.5, 0), V(0, 3, 0), 1.75, 1.45 }, { V(0, 0, 0), V(0.3, 40, 0), 1.45, 0.4 } }, {
	{ V(0, 14.2, 0), V(20, 12.5, 20), 8.3, 4.8 },
	{ V(0.5, 22, 0.3), V(17, 11.5, 17), 7, 3.8 },
	{ V(-0.3, 29.5, -0.3), V(14, 10.5, 14), 5.6, 2.8 },
	{ V(0.4, 36.3, 0.1), V(11, 9.5, 11), 4.2, 1.9 },
	{ V(0.1, 42.8, 0), V(7.5, 10.5, 7.5), 2.8, 0.6 },
})
-- 6) olbrzym: gruby pień rozwidlony w górnej połowie, wielkie bryły na różnych wysokościach
drzewo("Drzewo6", {
	{ V(0, -0.5, 0), V(0, 3.5, 0), 2.05, 1.8 },
	{ V(0, 0, 0), V(0.3, 17, 0.3), 1.9, 1.55 },
	{ V(0.5, 15.4, 0.3), V(-4, 29.5, 1.6), 1.25, 0.7 },
	{ V(0.1, 15.4, 0.3), V(1.8, 38, -1), 1.4, 0.7 },
	{ V(0.2, 11, 0.1), V(5, 18, 2.4), 0.8, 0.5 },
	{ V(0.9, 22, -0.1), V(0.8, 27, -4.6), 0.75, 0.45 },
	{ V(1.1, 25, -0.3), V(5, 31, 1.8), 0.7, 0.45 },
}, {
	{ V(-4, 31.8, 1.6), V(10.4, 8.8, 10) },
	{ V(4.6, 20, 2.3), V(8.6, 6.8, 8.2) },
	{ V(0.8, 28.5, -4.6), V(9, 7.5, 8.6) },
	{ V(5, 32.6, 1.9), V(8, 6.6, 7.6) },
	{ V(1.2, 40.6, -0.8), V(14.5, 12.5, 14), 6.5, 4 },
}, 2.2)

-- 5) trawa: 10 pól 28x28, na każdym 1-3 kępki (średnio 2) w losowych miejscach, jedno pole = jedna bryła.
-- Źdźbła są schodkowe jak w pixel arcie: z klocków o wymiarach w pikselach tekstury (PX), wyższy jest węższy
-- i jaśniejszy. Klocki zachowują własne kolory (UsePartColor = false), więc na jednym polu są różne odcienie.
los = Random.new(78) -- osobne ziarno: zmiany w drzewach nie zmieniają trawy
wariant("PedyPixel", Enum.Material.LeafyGrass, "ZlotoPixel", 8)
local PX = 8 / 32 -- bok jednego piksela tekstury PedyPixel
-- odcień mnoży złoty obrazek, więc to nie są gotowe kolory (wychodzą zielenie i słomkowy)
local ZIELENIE = { Color3.new(0.5, 0.97, 0.95), Color3.new(0.5, 0.97, 0.95), Color3.new(0.4, 0.84, 1), Color3.new(0.6, 1, 0.9), Color3.new(0.38, 0.9, 1) }
local SLOMA = Color3.new(0.86, 1, 1)
local function jasnosc(kolor, k)
	return Color3.new(math.min(kolor.R * k, 1), math.min(kolor.G * k, 1), math.min(kolor.B * k, 1))
end
-- źdźbło w kępce cf: obrócone o kat, odsunięte od środka o odl, pochylone na zewnątrz o pochyl.
-- schodki = { { szerokość, wysokość }, ... } od dołu w pikselach; zgiecie = o ile każdy następny pochyla się bardziej
local function zdzblo(lista, cf, kat, odl, pochyl, schodki, kolor, zgiecie)
	local c = cf * CFrame.Angles(0, kat, 0) * CFrame.new(0, -PX, odl) * CFrame.Angles(pochyl, 0, 0)
		* CFrame.Angles(0, los:NextNumber(-0.4, 0.4), 0)
	for k, s in schodki do
		local h = s[2] * PX
		local p = klocek(V(s[1] * PX, h, 0.18), c * CFrame.new(0, h / 2, 0))
		p.Color = jasnosc(kolor, (0.6 + 0.4 * k / #schodki) * los:NextNumber(0.92, 1))
		table.insert(lista, p)
		c *= CFrame.new(0, h, 0) * CFrame.Angles(zgiecie or 0, 0, 0)
	end
	return c
end
local function dookola(ile, k) -- kąty równo dookoła, lekko losowe
	return k * 2 * math.pi / ile + los:NextNumber(-0.3, 0.3)
end
local function ile(a, b)
	return los:NextInteger(a, b)
end
local KEPKI = {
	zwykla = function(l, cf, kolor)
		for k = 1, 3 do zdzblo(l, cf, dookola(3, k), 0.3, 0.35, { { 3, ile(2, 4) }, { 2, ile(2, 3) }, { 1, ile(1, 2) } }, kolor) end
	end,
	wysoka = function(l, cf, kolor) -- smukłe, prawie pionowe
		for k = 1, 4 do zdzblo(l, cf, dookola(4, k), 0.32, los:NextNumber(0.08, 0.25), { { 2, ile(4, 7) }, { 1, ile(3, 6) } }, kolor) end
	end,
	niska = function(l, cf, kolor) -- gęsta, rozłożona na boki
		for k = 1, 5 do zdzblo(l, cf, dookola(5, k), 0.38, los:NextNumber(0.6, 0.9), { { 2, ile(3, 4) }, { 1, ile(1, 3) } }, kolor) end
	end,
	szeroka = function(l, cf, kolor) -- szerokie liście
		for k = 1, 3 do zdzblo(l, cf, dookola(3, k), 0.35, 0.5, { { 2, 2 }, { 4, ile(2, 4) }, { 2, 2 } }, kolor) end
	end,
	zgieta = function(l, cf, kolor) -- czubki opadają na boki
		for k = 1, 3 do zdzblo(l, cf, dookola(3, k), 0.3, 0.15, { { 2, ile(4, 7) }, { 2, 3 }, { 1, 2 } }, kolor, 0.55) end
	end,
	klosy = function(l, cf, kolor) -- łodygi ze słomkowym kłosem, pod nimi dwa krótkie źdźbła
		for k = 1, 2 do
			local c = zdzblo(l, cf, dookola(2, k), 0.25, los:NextNumber(0.1, 0.25), { { 1, ile(8, 11) } }, kolor)
			local klos = klocek(V(2 * PX, 3 * PX, 1.6 * PX), c * CFrame.new(0, 1.5 * PX, 0))
			klos.Color = SLOMA
			table.insert(l, klos)
			zdzblo(l, cf, dookola(2, k) + 1.5, 0.4, 0.6, { { 2, 3 }, { 1, 2 } }, kolor)
		end
	end,
	mala = function(l, cf, kolor) -- dwa małe listki
		for k = 1, 2 do zdzblo(l, cf, dookola(2, k), 0.2, 0.45, { { 2, ile(2, 3) }, { 1, ile(1, 2) } }, kolor) end
	end,
}
-- zwykłych i małych najwięcej, wysokie i kłosy rzadziej (trawa ma być lekka). Kępki idą po kolei
-- z potasowanego worka, więc żaden rodzaj nie zniknie, choć kępek jest mało
local WOREK = { "zwykla", "zwykla", "zwykla", "mala", "mala", "niska", "niska", "szeroka", "szeroka", "zgieta", "wysoka", "klosy" }
local worek = {}
local function rodzajKepki()
	if #worek == 0 then
		worek = table.clone(WOREK)
		los:Shuffle(worek)
	end
	return table.remove(worek)
end
for n, ileKepek in { 1, 2, 3, 2, 1, 3, 2, 1, 3, 2 } do
	local zdzbla, miejsca = {}, {}
	for _ = 1, ileKepek do
		local x, z, dobre
		repeat -- losowe miejsce, byle nie tuż obok innej kępki
			x, z, dobre = los:NextNumber(-12.5, 12.5), los:NextNumber(-12.5, 12.5), true
			for _, m in miejsca do
				dobre = dobre and (m[1] - x) ^ 2 + (m[2] - z) ^ 2 > 64
			end
		until dobre
		table.insert(miejsca, { x, z })
		local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, los:NextNumber(0, 6.28), 0)
		KEPKI[rodzajKepki()](zdzbla, cf, ZIELENIE[los:NextInteger(1, #ZIELENIE)])
	end
	local t = suma(zdzbla, PUDELKO)
	gotowe(t, "Trawa" .. n, Enum.Material.LeafyGrass, "PedyPixel", folder)
	t.UsePartColor = false
	t.CanCollide = false
	t.CanQuery = false
	t.CastShadow = false
end

-- 6) skały: 8 wzorów, każdy to Model z atrybutem Promien (koło zajęte przy ziemi): Kamien (bryła z kolizją)
-- i Mech (cienka zielona czapa bez kolizji, Ozdoby dodaje ją tylko do części skał).
-- Ściany mają kolor klocka, który je wyciął (UsePartColor = false): wierzch jasny, boki ciemniejsze,
-- odłupania najjaśniejsze, pęknięcia ciemne. Tekstura to ten sam obrazek co ściany kafelków, tylko drobniej.
wariant("SkalaPixel", Enum.Material.Rock, "KamienPixel", 9)
los = Random.new(80)
local function szary(k)
	k = math.min(k, 1)
	return Color3.new(k, k, k)
end
local function kierunek(kat, wznos) -- kąt w poziomie i wzniesienie w radianach
	return V(math.cos(kat) * math.cos(wznos), math.sin(wznos), math.sin(kat) * math.cos(wznos))
end
local function ramka(p, n) -- CFrame w punkcie p patrzący wzdłuż n
	return CFrame.lookAlong(p, n, if math.abs(n.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
end
-- kanciasty głaz: klocek z obciętymi krawędziami i dwoma dużymi skosami. Cięcia są liczone na sześcianie
-- jednostkowym i rozciągane do rozmiaru, więc płaskie głazy mają płaskie skosy. ostry = zwęża się ku górze
local function glaz(srodek, rozmiar, obrot, jasny, ostry)
	local cf = CFrame.new(srodek) * obrot
	local rdzen = klocek(rozmiar, cf)
	rdzen.Color = szary(jasny * 0.95)
	local tnij = {}
	local function utnij(kat, wznos, f) -- f = jaka część odległości do rogu zostaje
		local n = kierunek(kat, wznos)
		local m = n / rozmiar
		local d = f * (math.abs(n.X) + math.abs(n.Y) + math.abs(n.Z)) / 2 / m.Magnitude
		local w = cf:VectorToWorldSpace(m.Unit)
		local t = klocek(V(40, 40, 20), ramka(srodek + w * (d + 10), w))
		t.Color = szary(jasny * (0.9 + 0.1 * math.max(w.Y, 0)) * los:NextNumber(0.92, 1.05))
		table.insert(tnij, t)
	end
	for k = 0, 3 do
		utnij((k + 0.5) * math.pi / 2 + los:NextNumber(-0.25, 0.25), los:NextNumber(0, 0.25), los:NextNumber(0.72, 0.88))
		if ostry then
			utnij(k * math.pi / 2 + los:NextNumber(-0.3, 0.3), los:NextNumber(0.38, 0.55), los:NextNumber(0.56, 0.68))
		else
			utnij(k * math.pi / 2 + los:NextNumber(-0.35, 0.35), los:NextNumber(0.6, 0.95), los:NextNumber(0.72, 0.9))
		end
	end
	for _ = 1, 2 do
		utnij(los:NextNumber(0, 6.28), los:NextNumber(0.4, 1.1), los:NextNumber(0.6, 0.72))
	end
	local g = rdzen:SubtractAsync(tnij, DOKLADNA)
	g.Parent = roboczy
	return g
end
local function trafienie(g, srodek, n) -- punkt na powierzchni głazu w kierunku n od środka
	local par = RaycastParams.new()
	par.FilterType = Enum.RaycastFilterType.Include
	par.FilterDescendantsInstances = { g }
	return roboczy:Raycast(srodek + n * 25, n * -25, par)
end
-- detale: pekniecia = { { kąt, wzniesienie od, do, szerokość } } (łamana po powierzchni, coraz węższa)
-- i kilka odłupanych kawałków na krawędziach
local function porysuj(g, srodek, pekniecia, odlupania)
	local tnij = {}
	for _, p in pekniecia do
		local stary
		for k = 0, 4 do
			local r = trafienie(g, srodek, kierunek(p[1] + los:NextNumber(-0.2, 0.2), p[2] + (p[3] - p[2]) * k / 4))
			if r and stary then
				local szer = p[4] * (1.15 - 0.17 * k)
				local cf = CFrame.lookAt(stary.Position:Lerp(r.Position, 0.5), r.Position, (stary.Normal + r.Normal).Unit)
				local t = klocek(V(szer, 2, (r.Position - stary.Position).Magnitude + szer * 0.6), cf * CFrame.new(0, 0.6, 0))
				t.Color = szary(0.42)
				table.insert(tnij, t)
			end
			stary = r or stary
		end
	end
	for _ = 1, odlupania do
		local r = trafienie(g, srodek, kierunek(los:NextNumber(0, 6.28), los:NextNumber(0.15, 0.9)))
		if r then
			local obrot = CFrame.Angles(los:NextNumber(0, 6.28), los:NextNumber(0, 6.28), los:NextNumber(0, 6.28))
			local t = klocek(V(1.5, 0.9, 1.2) * los:NextNumber(0.7, 1.15), CFrame.new(r.Position) * obrot)
			t.Color = szary(1)
			table.insert(tnij, t)
		end
	end
	if #tnij == 0 then
		return g
	end
	local w = g:SubtractAsync(tnij, DOKLADNA)
	w.Parent = roboczy
	return w
end
-- mech: ten sam głaz odrobinę większy, przycięty do kratek (2 piksele tekstury) wokół punktu na wierzchu,
-- więc brzeg jest schodkowy, a po bokach mech zwisa na różną długość
local function mech(g, srodek, kat, promien, zwis)
	local m = g:Clone()
	m.Size *= 1.04
	m.CFrame += V(0, 0.05, 0)
	m.Parent = roboczy
	local gora = trafienie(g, srodek, Vector3.yAxis).Position.Y
	local KRATKA, H = 0.875, 14
	local ox, oz = srodek.X + math.cos(kat) * promien * 0.45, srodek.Z + math.sin(kat) * promien * 0.45
	local ziarno = los:NextNumber(0, 100)
	local n = math.ceil(promien * 1.3 / KRATKA)
	local maska = {}
	for i = -n, n do
		for j = -n, n do
			local szum = math.noise(i * 0.37 + ziarno, j * 0.37, ziarno)
			if math.sqrt(i * i + j * j) * KRATKA < promien * (1 + 0.55 * szum) then
				local dol = gora - zwis * math.clamp(0.55 + 1.3 * math.noise(i * 0.6, j * 0.6 + ziarno, 7), 0.12, 1)
				table.insert(maska, klocek(V(KRATKA + 0.02, H, KRATKA + 0.02), CFrame.new(ox + i * KRATKA, dol + H / 2, oz + j * KRATKA)))
			end
		end
	end
	local w = m:IntersectAsync(maska, PUDELKO)
	w.Parent = roboczy
	return w
end
local function obrot(kat, x, z)
	return CFrame.Angles(0, kat, 0) * CFrame.Angles(x or 0, 0, z or 0)
end
local function kamyki(lista, ile, promien) -- drobne kamienie wokół podstawy
	local a0 = los:NextNumber(0, 6.28)
	for k = 1, ile do
		local a, s = a0 + (k + los:NextNumber(-0.3, 0.3)) * 2 * math.pi / ile, los:NextNumber(0.9, 1.7)
		local r = promien * los:NextNumber(0.95, 1.12)
		table.insert(lista, glaz(V(math.cos(a) * r, s * 0.22, math.sin(a) * r), V(1.25, 0.95, 1) * s,
			obrot(los:NextNumber(0, 6.28), los:NextNumber(-0.25, 0.25), los:NextNumber(-0.25, 0.25)), los:NextNumber(0.84, 1)))
	end
end
local function skala(nazwa, buduj)
	local czesci, mchy = {}, {}
	buduj(czesci, mchy)
	local kamien = suma(czesci)
	-- najmniejsze koło obejmujące bryłę z góry: do jego środka przesuwamy wzór
	local punkty = {}
	local par = RaycastParams.new()
	par.FilterType = Enum.RaycastFilterType.Include
	par.FilterDescendantsInstances = { kamien }
	for y = 0.1, 9, 0.35 do
		for k = 0, 71 do
			local n = kierunek(k * math.pi / 36, 0)
			local r = roboczy:Raycast(V(0, y, 0) + n * 20, n * -20, par)
			if r then
				table.insert(punkty, V(r.Position.X, 0, r.Position.Z))
			end
		end
	end
	local c, promien = Vector3.zero, 0
	for krok = 1, 400 do
		local dalej
		promien = 0
		for _, p in punkty do
			local d = (p - c).Magnitude
			if d > promien then
				promien, dalej = d, p
			end
		end
		c += (dalej - c) / (krok + 1)
	end
	kamien.CFrame -= c
	local m = Instance.new("Model")
	m.Name = nazwa
	m:SetAttribute("Promien", promien)
	gotowe(kamien, "Kamien", Enum.Material.Rock, "SkalaPixel", m)
	kamien.UsePartColor = false
	for _, z in mchy do -- osobno, bo suma dwóch kawałków mchu zgłasza błąd "Result is empty"
		z.CFrame -= c
		gotowe(z, "Mech", Enum.Material.LeafyGrass, "LisciePixel", m)
		z.CanCollide = false
		z.CanQuery = false
		z.CastShadow = false
	end
	m.Parent = folder
end
local function wstaw(cz, mch, srodek, rozmiar, obr, jasny, opis) -- głaz z detalami opisanymi w opis
	local g = glaz(srodek, rozmiar, obr, jasny, opis.ostry)
	if opis.mech then
		table.insert(mch, mech(g, srodek, opis.mech[1], opis.mech[2], opis.mech[3]))
	end
	table.insert(cz, porysuj(g, srodek, opis.pekniecia or {}, opis.odlupania or 0))
end

-- 1) jeden duży głaz
skala("Skala1", function(cz, mch)
	wstaw(cz, mch, V(0, 1.9, 0), V(7, 5.4, 6), obrot(0.3, 0.1, -0.08), 1,
		{ pekniecia = { { 0.6, 1.3, -0.1, 0.4 }, { 3.6, 1, 0, 0.32 } }, odlupania = 4, mech = { 2.3, 2.7, 2.4 } })
	kamyki(cz, 4, 4)
end)
-- 2) dwa oparte o siebie
skala("Skala2", function(cz, mch)
	wstaw(cz, mch, V(-1, 2.3, 0), V(5.2, 6.6, 4.8), obrot(0.8, 0.12, 0.1), 1,
		{ pekniecia = { { 4.4, 1.2, -0.2, 0.38 } }, odlupania = 3, mech = { 3, 2.2, 2.6 } })
	wstaw(cz, mch, V(2.8, 1.1, 1), V(4.3, 3.5, 4), obrot(-0.4, -0.15, -0.2), 0.92,
		{ pekniecia = { { 0.4, 1.2, 0, 0.3 } }, odlupania = 2 })
	kamyki(cz, 3, 4.3)
end)
-- 3) warstwy: płaskie płyty jedna na drugiej
skala("Skala3", function(cz, mch)
	wstaw(cz, mch, V(0, 0.4, 0), V(8, 1.9, 6.6), obrot(0), 0.86, { odlupania = 3 })
	wstaw(cz, mch, V(0.4, 1.8, -0.2), V(6.9, 1.6, 5.8), obrot(0.18, 0.03, -0.03), 0.95, { odlupania = 3, mech = { 0.4, 2.4, 0.9 } })
	wstaw(cz, mch, V(-0.4, 3.1, 0.3), V(5.4, 1.6, 4.6), obrot(-0.2, -0.04, 0.05), 0.88, { pekniecia = { { 2, 1.2, 0, 0.3 } }, odlupania = 2 })
	wstaw(cz, mch, V(0.2, 4.3, 0.1), V(3.6, 1.3, 3.1), obrot(0.5, 0.05, 0.04), 1, { odlupania = 1, mech = { 4, 1.6, 1 } })
	kamyki(cz, 3, 4.6)
end)
-- 4) wysoka, ostra
skala("Skala4", function(cz, mch)
	wstaw(cz, mch, V(0, 2.9, 0), V(4.8, 8.6, 4.2), obrot(0.2, 0.08, -0.12), 1,
		{ ostry = true, pekniecia = { { 1, 1.1, -0.4, 0.36 } }, odlupania = 4, mech = { 4.2, 1.7, 4 } })
	wstaw(cz, mch, V(2.5, 1.2, -1), V(2.6, 4.8, 2.3), obrot(0.9, -0.1, -0.32), 0.9, { ostry = true, odlupania = 1 })
	kamyki(cz, 4, 3.4)
end)
-- 5) pęknięty na pół, z kamykiem w szczelinie
skala("Skala5", function(cz, mch)
	local s = V(0, 1.7, 0)
	local g = glaz(s, V(8.2, 5, 6.2), obrot(0.2, 0.05, 0.04), 1)
	local n = kierunek(0.35, 0.1)
	for _, strona in { 1, -1 } do
		local tnij = klocek(V(40, 40, 20), ramka(s - n * strona * 10, n))
		tnij.Color = szary(0.55)
		local pol = g:SubtractAsync({ tnij }, DOKLADNA)
		pol.Parent = roboczy
		local ruch = CFrame.new(n * strona * 0.45) * CFrame.fromAxisAngle(Vector3.yAxis:Cross(n).Unit, strona * 0.08)
		pol.CFrame = ruch * pol.CFrame
		local sp = s + n * strona * 2
		if strona == 1 then
			table.insert(mch, mech(pol, sp, 0.9, 2.2, 1.9))
		end
		table.insert(cz, porysuj(pol, sp, { { if strona == 1 then 5 else 2.6, 1.1, 0, 0.32 } }, 2))
	end
	table.insert(cz, glaz(V(0.2, 0.7, 1.9), V(1.3, 1.2, 1.4), obrot(0.7, 0.3, 0.2), 0.85))
	kamyki(cz, 3, 4.7)
end)
-- 6) kupka kamieni
skala("Skala6", function(cz, mch)
	wstaw(cz, mch, V(-2, 1.1, 0.3), V(4, 3.4, 3.6), obrot(0.4, 0.1, 0.1), 0.95, { pekniecia = { { 3, 1.1, 0, 0.3 } }, odlupania = 2 })
	wstaw(cz, mch, V(1.9, 0.9, -1), V(3.6, 3, 3.8), obrot(1.2, -0.12, 0.08), 0.86, { odlupania = 2, mech = { 5.4, 1.5, 1.4 } })
	wstaw(cz, mch, V(0.6, 0.7, 2.3), V(3.2, 2.6, 3), obrot(2.2, 0.1, -0.15), 1, { odlupania = 1 })
	wstaw(cz, mch, V(0, 3, 0.2), V(3.3, 2.6, 3), obrot(0.7, 0.16, -0.1), 0.92, { pekniecia = { { 0.8, 1.2, -0.1, 0.26 } }, odlupania = 1, mech = { 2.6, 1.4, 1.3 } })
	wstaw(cz, mch, V(-1.5, 0.5, -2.6), V(2.4, 2, 2.2), obrot(0.1, 0, 0.2), 1, {})
	kamyki(cz, 3, 4.2)
end)
-- 7) niska płyta, na niej druga
skala("Skala7", function(cz, mch)
	wstaw(cz, mch, V(0, 0.7, 0), V(8.6, 3, 6.4), obrot(0.1, 0.03, -0.05), 0.94,
		{ pekniecia = { { 2.4, 1.4, 0, 0.36 }, { 5.2, 1.3, 0, 0.32 } }, odlupania = 4, mech = { 3.3, 2.6, 1.3 } })
	wstaw(cz, mch, V(1.8, 2.3, -0.5), V(4.4, 1.6, 3.6), obrot(-0.5, 0.05, 0.12), 1, { odlupania = 2 })
	kamyki(cz, 4, 4.8)
end)
-- 8) mały głaz
skala("Skala8", function(cz, mch)
	wstaw(cz, mch, V(0, 1.3, 0), V(4.8, 4.1, 4.3), obrot(1, -0.1, 0.12), 1,
		{ pekniecia = { { 1.4, 1.2, -0.1, 0.32 } }, odlupania = 3, mech = { 4.6, 1.8, 1.8 } })
	kamyki(cz, 4, 2.9)
end)

-- 7) budowle: elementy, z których Mapa.Struktury składa kamienny krąg, akwedukt, cmentarz, zamek i wioskę.
-- Każdy wzór to Model, w nim najwyżej jedna bryła na materiał (nazwa bryły = nazwa materiału z tabeli niżej).
-- Klocki zachowują własne odcienie (UsePartColor = false): cokoły ciemniejsze, gzymsy jaśniejsze, wnęki prawie czarne.
los = Random.new(83)
local MATERIALY = {
	Cegla = { Enum.Material.Brick, "RuinyPixel", Color3.new(1, 1, 1) },
	Kamien = { Enum.Material.Metal, "ZelazoPixel", Color3.new(1, 1, 1) }, -- szary obrazek; bez mapy metaliczności to zwykły kamień
	Drewno = { Enum.Material.Wood, "DrewnoPixel", Color3.new(1, 1, 1) },
	Ziemia = { Enum.Material.Rock, "SkalaPixel", Color3.new(0.66, 0.52, 0.41) },
}
local function budowla(nazwa, buduj)
	local bryly, B = {}, {}
	-- k = klocek do wycinania albo dalszej obróbki; cf = CFrame albo sam środek
	function B.k(mat, rozmiar, cf, jasny, klasa)
		local p = klocek(rozmiar, if typeof(cf) == "Vector3" then CFrame.new(cf) else cf, klasa)
		local c, j = MATERIALY[mat][3], math.min(jasny or 1, 1)
		p.Color = Color3.new(c.R * j, c.G * j, c.B * j)
		return p
	end
	function B.wstaw(mat, p)
		bryly[mat] = bryly[mat] or {}
		table.insert(bryly[mat], p)
	end
	function B.d(mat, ...) -- d = dodaj klocek do bryły z tego materiału
		B.wstaw(mat, B.k(mat, ...))
	end
	function B.tnij(mat, lista) -- wycina klocki z tego, co już jest w bryle
		local b = suma(bryly[mat]):SubtractAsync(lista, DOKLADNA)
		b.Parent = roboczy
		bryly[mat] = { b }
	end
	-- wystające cegły na ścianie szer x wys; cf = środek ściany, -Z na zewnątrz
	function B.cegly(mat, ile, cf, szer, wys)
		for _ = 1, ile do
			local x = math.round(los:NextNumber(0.8 - szer / 2, szer / 2 - 0.8) * 2) / 2
			local y = math.round(los:NextNumber(0.5 - wys / 2, wys / 2 - 0.5) * 2) / 2
			B.d(mat, V(los:NextNumber(0.9, 1.5), 0.55, 0.5), cf * CFrame.new(x, y, -0.05), los:NextNumber(0.78, 1))
		end
	end
	function B.szczerby(mat, punkty) -- wyszczerbienia { x, y, z, wielkość }
		local l = {}
		for _, s in punkty do
			local obr = CFrame.Angles(los:NextNumber(0, 6.28), los:NextNumber(0, 6.28), los:NextNumber(0, 6.28))
			table.insert(l, B.k(mat, V(1, 0.8, 1) * s[4], CFrame.new(s[1], s[2], s[3]) * obr, 1))
		end
		B.tnij(mat, l)
	end
	function B.szczyt(mat, szer, wys, dl, cf, jasny) -- dwuspadowy szczyt z dwóch klinów, kalenica wzdłuż Z
		for strona = -1, 1, 2 do
			B.d(mat, V(dl, wys, szer / 2), cf * CFrame.new(strona * szer / 4, wys / 2, 0) * CFrame.Angles(0, -strona * math.pi / 2, 0), jasny, "WedgePart")
		end
	end
	function B.wielokat(mat, cf, a, dl, jasny) -- dwunastokątny walec: a = promień wpisany, oś wzdłuż Z
		local g
		for k = 0, 2 do
			local p = B.k(mat, V(2 * a, 2 * a, dl), cf * CFrame.Angles(0, 0, k * math.pi / 6), jasny)
			g = if g then g:IntersectAsync({ p }, DOKLADNA) else p
			g.Parent = roboczy
		end
		return g
	end
	function B.wneka(mat, x, dol, gora, z, a, gl, jasny) -- klocki do wycięcia otworu z łukiem: od dol do gora, szerokość 2a
		return { B.wielokat(mat, CFrame.new(x, gora - a, z), a, gl, jasny), B.k(mat, V(2 * a, gora - a - dol, gl), V(x, (gora - a + dol) / 2, z), jasny) }
	end
	function B.wieniec(mat, x, gora, z, a, szer, gl, jasny) -- wystający łuk z kamieni nad takim otworem
		local s = CFrame.new(x, gora - a, z)
		local w = B.wielokat(mat, s, a + szer, gl, jasny)
			:SubtractAsync({ B.wielokat(mat, s, a, gl + 2, jasny * 0.7), B.k(mat, V(40, 20, 20), s * CFrame.new(0, -10, 0), jasny) }, DOKLADNA)
		w.Parent = roboczy
		B.wstaw(mat, w)
	end
	function B.ostroslup(mat, rozmiar, srodek, kat, jasny) -- klocek ze ściankami pochylonymi do środka o kat
		local tnij = {}
		for k = 0, 3 do
			local pol = if k % 2 == 0 then rozmiar.Z / 2 else rozmiar.X / 2
			local cf = CFrame.new(srodek - V(0, rozmiar.Y / 2, 0)) * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(0, 0, pol) * CFrame.Angles(-kat, 0, 0)
			table.insert(tnij, B.k(mat, V(20, 40, 10), cf * CFrame.new(0, 0, 5), jasny * (0.86 + 0.05 * k)))
		end
		local w = B.k(mat, rozmiar, srodek, jasny):SubtractAsync(tnij, DOKLADNA)
		w.Parent = roboczy
		B.wstaw(mat, w)
	end
	buduj(B)
	local m = Instance.new("Model")
	m.Name = nazwa
	for mat, lista in bryly do
		local b = suma(lista)
		gotowe(b, mat, MATERIALY[mat][1], MATERIALY[mat][2], m)
		b.UsePartColor = false
	end
	m.Parent = folder
end

-- megality kamiennego kręgu: grubo ciosane kamienie z płytko ściętymi krawędziami (Skala) i czapą mchu (Mech)
local function megalit(nazwa, rozmiar, obr, jasny, skos, pekniecia, mchu)
	local srodek = V(0, rozmiar.Y / 2 - 0.4, 0)
	local cf = CFrame.new(srodek) * obr
	local rdzen = klocek(rozmiar, cf)
	rdzen.Color = szary(jasny * 0.93)
	local tnij = {}
	local function utnij(kat, wznos, f)
		local n = kierunek(kat, wznos)
		local w = cf:VectorToWorldSpace((n / rozmiar).Unit)
		local d = f * (math.abs(n.X) + math.abs(n.Y) + math.abs(n.Z)) / 2 / (n / rozmiar).Magnitude
		local t = klocek(V(40, 40, 20), ramka(srodek + w * (d + 10), w))
		t.Color = szary(jasny * (0.9 + 0.1 * math.max(w.Y, 0)) * los:NextNumber(0.92, 1.05))
		table.insert(tnij, t)
	end
	for k = 0, 3 do
		utnij((k + 0.5) * math.pi / 2 + los:NextNumber(-0.2, 0.2), los:NextNumber(-0.1, 0.1), los:NextNumber(0.84, 0.93))
		utnij(k * math.pi / 2 + los:NextNumber(-0.2, 0.2), los:NextNumber(0.65, 0.9), los:NextNumber(0.86, 0.94))
		utnij(k * math.pi / 2 + los:NextNumber(-0.2, 0.2), -los:NextNumber(0.65, 0.9), los:NextNumber(0.88, 0.95))
	end
	utnij(los:NextNumber(0, 6.28), los:NextNumber(0.7, 1.1), skos)
	local g = rdzen:SubtractAsync(tnij, DOKLADNA)
	g.Parent = roboczy
	local m = Instance.new("Model")
	m.Name = nazwa
	local mch = mech(g, srodek, mchu[1], mchu[2], mchu[3])
	local s = porysuj(g, srodek, pekniecia, 4)
	gotowe(s, "Skala", Enum.Material.Rock, "SkalaPixel", m)
	s.UsePartColor = false
	gotowe(mch, "Mech", Enum.Material.LeafyGrass, "LisciePixel", m)
	mch.CanCollide = false
	mch.CanQuery = false
	mch.CastShadow = false
	m.Parent = folder
end
megalit("Megalit1", V(3.5, 11, 2.6), obrot(0, 0.02, 0.03), 0.95, 0.86, { { 4.7, 1, -0.6, 0.3 }, { 1.4, 0.6, -0.3, 0.26 } }, { 2, 1.7, 2.6 })
megalit("Megalit2", V(3.2, 7.6, 2.4), obrot(0, -0.04, -0.04), 0.88, 0.7, { { 1.6, 1, -0.5, 0.3 } }, { 4, 1.6, 1.8 })
megalit("Megalit3", V(11.4, 2.4, 3.1), obrot(0), 1, 0.88, { { 4.4, 0.8, -0.5, 0.28 }, { 1.2, 0.8, -0.5, 0.28 } }, { 0.6, 2.6, 1.2 }) -- nadproże

-- przęsło akweduktu (14 x 14.7): dwie połówki filarów, łuk i koryto; sąsiednie przęsła stykają się filarami
for nr = 1, 2 do
	budowla("Przeslo" .. nr, function(B)
		B.d("Cegla", V(14, 12.6, 3.6), V(0, 5.9, 0), 0.93)
		B.tnij("Cegla", B.wneka("Cegla", 0, -1, 11.6, 0, 4.7, 8, 0.6))
		B.wieniec("Cegla", 0, 11.6, 0, 4.7, 0.9, 4.1, 1)
		for strona = -1, 1, 2 do
			B.d("Cegla", V(3, 1.8, 4.8), V(strona * 5.5, 0.5, 0), 0.84)
			B.d("Cegla", V(2.5, 0.7, 4.3), V(strona * 5.75, 6.9, 0), 0.86)
			B.d("Cegla", V(14, 0.9, 0.7), V(0, 14.2, strona * 1.85), 0.88)
			B.cegly("Cegla", 3, CFrame.new(5.8, 4, -strona * 1.8) * CFrame.Angles(0, if strona == 1 then 0 else math.pi, 0), 2.2, 5)
			B.cegly("Cegla", 3, CFrame.new(-5.8, 4, -strona * 1.8) * CFrame.Angles(0, if strona == 1 then 0 else math.pi, 0), 2.2, 5)
		end
		B.d("Cegla", V(14, 1.7, 4.4), V(0, 13, 0), 1)
		if nr == 1 then
			B.szczerby("Cegla", { { 2.5, 14.7, -2.1, 1.4 }, { -4, 14.6, 2.2, 1.7 }, { -4.6, 3.5, -1.8, 1.1 }, { 7, 9.5, 2, 1.2 } })
		else -- środek zawalony: zostają filary i kawałki łuku
			B.tnij("Cegla", {
				B.k("Cegla", V(7, 12, 9), CFrame.new(0.6, 14.4, 0) * CFrame.Angles(0.05, 0, 0.3), 1),
				B.k("Cegla", V(5, 9, 9), CFrame.new(3, 13.2, 0) * CFrame.Angles(0, 0.1, -0.45), 0.95),
			})
			B.szczerby("Cegla", { { -4.2, 14.4, -2, 1.8 }, { 5.6, 14.3, 2, 2 }, { -3.4, 11.4, 1.5, 1.6 }, { 6.9, 5, -1.8, 1.3 } })
		end
	end)
end

-- nagrobki: przód i kopczyk ziemi w stronę -Z
for nr = 1, 4 do
	budowla("Nagrobek" .. nr, function(B)
		B.ostroslup("Ziemia", V(3, 1.1, 5.4), V(0, 0.05, -1.4), 0.75, 1)
		B.ostroslup("Ziemia", V(1.4, 0.8, 1.6), CFrame.new(0.9, 0.1, -3.2).Position, 0.5, 0.86)
		B.d("Kamien", V(3, 1.1, 1.6), V(0, 0.2, 2), 0.78)
		if nr == 1 then -- płyta ze ściętymi rogami i wykutym krzyżem
			B.d("Kamien", V(2.5, 3.6, 0.8), V(0, 2.4, 2), 0.95)
			B.tnij("Kamien", {
				B.k("Kamien", V(1.3, 1.3, 3), CFrame.new(-1.25, 4.2, 2) * CFrame.Angles(0, 0, math.pi / 4), 1),
				B.k("Kamien", V(1.3, 1.3, 3), CFrame.new(1.25, 4.2, 2) * CFrame.Angles(0, 0, math.pi / 4), 1),
				B.k("Kamien", V(0.4, 1.8, 0.4), V(0, 2.6, 1.6), 0.4),
				B.k("Kamien", V(1.3, 0.4, 0.4), V(0, 3, 1.6), 0.4),
			})
			B.szczerby("Kamien", { { 1.3, 1.6, 1.6, 0.8 }, { -1.5, 0.7, 1.3, 0.7 } })
		elseif nr == 2 then -- krzyż
			B.d("Kamien", V(0.9, 4.8, 0.8), V(0, 2.8, 2), 0.92)
			B.d("Kamien", V(2.8, 0.9, 0.8), V(0, 3.7, 2), 1)
			B.szczerby("Kamien", { { 1.4, 4.1, 1.7, 0.7 }, { -0.5, 1.8, 1.7, 0.6 }, { 0.4, 5.1, 2.3, 0.6 } })
		elseif nr == 3 then -- złamana płyta, górna część leży na kopczyku
			B.d("Kamien", V(2.5, 3.4, 0.8), V(0, 2.3, 2), 0.88)
			B.tnij("Kamien", { B.k("Kamien", V(6, 4, 4), CFrame.new(0.4, 4.6, 2) * CFrame.Angles(0, 0, 0.5), 1) })
			B.d("Kamien", V(2.4, 0.8, 1.9), CFrame.new(0.2, 0.75, -0.6) * CFrame.Angles(0.22, 0.5, 0.1), 0.95)
			B.szczerby("Kamien", { { -1.2, 1.4, 1.6, 0.7 }, { 1.1, 1, -1, 0.8 } })
		else -- mały obelisk
			B.d("Kamien", V(2.2, 0.9, 1.9), V(0, 1, 2), 0.88)
			B.ostroslup("Kamien", V(1.5, 4.2, 1.5), V(0, 3.4, 2), 0.06, 0.95)
			B.ostroslup("Kamien", V(1.2, 0.9, 1.2), V(0, 5.75, 2), 0.62, 1)
			B.szczerby("Kamien", { { 0.8, 3.4, 1.3, 0.8 }, { -0.8, 1.4, 1.1, 0.7 } })
		end
	end)
end

-- krypta: ceglany grobowiec z uchylonymi kamiennymi drzwiami i dwuspadowym dachem, przód w stronę -Z
budowla("Krypta", function(B)
	B.d("Cegla", V(11, 1.8, 9.8), V(0, 0.4, 0), 0.84)
	B.d("Cegla", V(9.4, 7.6, 7.8), V(0, 5, 0.3), 0.95)
	for strona = -1, 1, 2 do
		B.d("Cegla", V(1.5, 7.6, 1), V(strona * 3.95, 5, -3.8), 1)
		B.cegly("Cegla", 5, CFrame.new(strona * 4.7, 5, 0.3) * CFrame.Angles(0, -strona * math.pi / 2, 0), 7, 6)
	end
	B.cegly("Cegla", 6, CFrame.new(0, 5, 4.2) * CFrame.Angles(0, math.pi, 0), 8.6, 6)
	B.tnij("Cegla", B.wneka("Cegla", 0, 1.3, 6.9, -3.4, 1.5, 2.2, 0.14))
	B.wieniec("Cegla", 0, 6.9, -3.7, 1.5, 0.6, 0.6, 1)
	B.szczerby("Cegla", { { 4.7, 2.5, -4.3, 1.5 }, { -4.7, 6.8, 4.2, 1.6 }, { -5.5, 1.2, -4.9, 1.2 } })
	B.d("Kamien", V(10.8, 0.8, 9.4), V(0, 9, 0), 0.82)
	B.szczyt("Kamien", 11.4, 3.3, 9.8, CFrame.new(0, 9.4, 0), 0.95)
	B.d("Kamien", V(0.9, 0.6, 10.2), V(0, 12.7, 0), 1)
	B.d("Kamien", V(0.7, 3, 0.7), V(0, 14, -4.2), 0.95)
	B.d("Kamien", V(2.1, 0.7, 0.7), V(0, 14.5, -4.2), 0.95)
	B.d("Kamien", V(4.8, 1, 1.8), V(0, 0.2, -5.6), 0.78)
	B.d("Kamien", V(2.7, 4.7, 0.4), CFrame.new(-0.7, 3.6, -3.7) * CFrame.Angles(0, 0.5, 0), 0.7)
	B.szczerby("Kamien", { { 5.6, 9.4, -4.8, 1.4 }, { -3.2, 11.3, 4.9, 1.6 }, { 2.4, 0.7, -6.4, 0.9 } })
end)
-- wieża zamkowa 9 x 9: cała z blankami i ruina pusta w środku; wejście w stronę -Z
budowla("Wieza1", function(B)
	B.d("Cegla", V(10.4, 1.9, 10.4), V(0, 0.5, 0), 0.84)
	B.d("Cegla", V(9, 13.4, 9), V(0, 7.9, 0), 0.94)
	for k = 0, 3 do
		local sciana = CFrame.Angles(0, k * math.pi / 2, 0)
		for i = -1, 1 do
			B.d("Cegla", V(0.9, 1.1, 1), sciana * CFrame.new(i * 3.4, 13.9, -4.7), 0.8)
		end
		B.d("Cegla", V(2.3, 2, 1.2), sciana * CFrame.new(0, 17.5, -4.7), 0.96)
		B.d("Cegla", V(2.3, 2, 2.3), sciana * CFrame.new(-4.15, 17.5, -4.15), 1)
		B.cegly("Cegla", 7, sciana * CFrame.new(0, 7.5, -4.5), 8, 11)
	end
	B.d("Cegla", V(10.6, 2.4, 10.6), V(0, 15.5, 0), 1)
	local tnij = { B.k("Cegla", V(8.2, 8, 8.2), V(0, 19.6, 0), 0.8) }
	for k = 0, 3 do
		table.insert(tnij, B.k("Cegla", V(0.9, 2.8, 2), CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(0, 10.4, -4.6), 0.12))
	end
	for _, w in B.wneka("Cegla", 0, 1.4, 6.8, -4.4, 1.6, 2, 0.12) do
		table.insert(tnij, w)
	end
	B.tnij("Cegla", tnij)
	B.wieniec("Cegla", 0, 6.8, -4.5, 1.6, 0.7, 0.8, 1)
	B.szczerby("Cegla", { { 4.5, 4.5, -4.5, 1.9 }, { -4.5, 9.8, -4.5, 1.6 }, { 4.6, 11.5, 4.5, 2 }, { -5.2, 18.4, 5, 1.8 }, { 5.2, 1.3, 5.2, 1.6 } })
end)
budowla("Wieza2", function(B)
	B.d("Cegla", V(10.4, 1.4, 10.4), V(0, 0.2, 0), 0.84)
	B.d("Cegla", V(9, 12, 9), V(0, 6.4, 0), 0.94)
	for k = 0, 3 do
		B.cegly("Cegla", 6, CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(0, 4.5, -4.5), 8, 6)
	end
	local tnij = {
		B.k("Cegla", V(6.2, 20, 6.2), V(0, 10.9, 0), 0.72),
		B.k("Cegla", V(24, 14, 24), CFrame.new(4, 14.6, 0) * CFrame.Angles(0.12, 0.2, -0.52), 1),
		B.k("Cegla", V(9, 12, 24), CFrame.new(5.5, 9.6, 5) * CFrame.Angles(0.35, 0.3, -0.2), 0.96),
		B.k("Cegla", V(0.9, 2.6, 4), CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(0, 6.6, -4), 0.3),
	}
	for _, w in B.wneka("Cegla", 0, 0.9, 6.6, -4, 1.7, 4, 0.5) do
		table.insert(tnij, w)
	end
	B.tnij("Cegla", tnij)
	B.szczerby("Cegla", { { -4.5, 8.4, -4.5, 2 }, { -1, 9, 4.5, 2 }, { 4.5, 2.6, -4.5, 1.6 }, { -4.5, 3, 4.5, 1.4 } })
	for _, g in { { 1.4, 1.2, 1.6, 1.7 }, { -1.6, 1.1, 1.9, 1.3 }, { 5.6, 0.5, 3.6, 1.8 }, { 6.4, 0.3, 0.6, 1.2 } } do -- gruz
		B.d("Cegla", V(1.5, 1, 1.1) * g[4], CFrame.new(g[1], g[2], g[3]) * CFrame.Angles(los:NextNumber(-0.3, 0.3), los:NextNumber(0, 3), los:NextNumber(-0.3, 0.3)), los:NextNumber(0.82, 1))
	end
end)
-- mur obronny 13 studsów: blanki po stronie -Z; drugi ma zawalony prawy koniec
for nr = 1, 2 do
	budowla("MurObronny" .. nr, function(B)
		B.d("Cegla", V(13, 1.7, 3.3), V(0, 0.4, 0), 0.84)
		B.d("Cegla", V(13, 7.6, 2.3), V(0, 4.4, 0), 0.94)
		B.d("Cegla", V(13, 0.8, 3.3), V(0, 8.2, 0), 1)
		for i = 0, 3 do
			B.d("Cegla", V(2, 2, 1), V(-5.3 + i * 3.53, 9.5, -1.15), 0.96)
			B.d("Cegla", V(0.8, 0.9, 0.7), V(-5.3 + i * 3.53, 7.4, -1.4), 0.8)
		end
		B.cegly("Cegla", 8, CFrame.new(0, 4, -1.15), 12, 5)
		B.cegly("Cegla", 7, CFrame.new(0, 4, 1.15) * CFrame.Angles(0, math.pi, 0), 12, 5)
		if nr == 1 then
			B.szczerby("Cegla", { { 2.4, 8.6, 1.6, 1.7 }, { -6.4, 5, -1.2, 1.5 }, { 5.6, 10.4, -1.2, 1.2 }, { 0.6, 1.2, -1.7, 1.1 } })
		else
			B.tnij("Cegla", {
				B.k("Cegla", V(12, 12, 9), CFrame.new(6, 11.6, 0) * CFrame.Angles(0.08, 0, -0.55), 1),
				B.k("Cegla", V(6, 8, 9), CFrame.new(7.4, 7.6, 0) * CFrame.Angles(0, 0.15, -0.15), 0.95),
			})
			B.szczerby("Cegla", { { -1.4, 8.4, 1.2, 1.8 }, { 2.6, 5, -1.2, 1.6 }, { -5.4, 3, 1.2, 1.2 } })
		end
	end)
end

-- wioska: chata z desek (druga spalona do połowy), studnia, płot i wóz
for nr = 1, 2 do
	budowla("Chata" .. nr, function(B)
		B.d("Cegla", V(9.4, 1.2, 9.8), V(0, 0.1, 0), 0.8)
		B.d("Cegla", V(1.8, 12, 1.8), V(2.5, 6.5, 2), 0.95) -- komin od samej podłogi
		B.d("Cegla", V(2.3, 0.6, 2.3), V(2.5, 12.6, 2), 1)
		for rzad = 0, 5 do -- deski ścian, co druga jaśniejsza i odrobinę wysunięta
			local y, j, w = 1.2 + rzad * 1.05, if rzad % 2 == 0 then 0.78 else 0.9, if rzad % 2 == 0 then 0 else 0.06
			for strona = -1, 1, 2 do
				B.d("Drewno", V(0.4, 1.06, 8.4), V(strona * (4 + w), y, 0), j)
				B.d("Drewno", V(2.2, 1.06, 0.4), V(strona * 3, y, -4.2 - w), j)
			end
			B.d("Drewno", V(8, 1.06, 0.4), V(0, y, 4.2 + w), j)
		end
		B.d("Drewno", V(8, 0.9, 0.5), V(0, 6.8, -4.25), 0.72) -- nadproże: otwór drzwi 3.4 x 5.6
		for _, x in { -4, 4 } do
			for _, z in { -4.2, 4.2 } do
				B.d("Drewno", V(0.9, 7, 0.9), V(x, 3.9, z), 0.64)
			end
			B.d("Drewno", V(0.45, 6, 0.7), V(x * 0.485, 3.6, -4.3), 0.62)
		end
		B.szczyt("Drewno", 8.6, 3.35, 0.4, CFrame.new(0, 6.95, -4.2), 0.82)
		B.szczyt("Drewno", 8.6, 3.35, 0.4, CFrame.new(0, 6.95, 4.2), 0.82)
		for strona = -1, 1, 2 do -- dach z trzech zachodzących na siebie warstw desek
			for k = 0, 2 do
				local od = 1.05 + k * 1.95
				B.d("Drewno", V(2.3, 0.4, 10.2 - k * 0.12), CFrame.new(0, 10.55 - k * 0.1, 0) * CFrame.Angles(0, 0, -strona * 0.64) * CFrame.new(strona * od, 0, 0), 0.62 - 0.05 * k)
			end
		end
		B.d("Drewno", V(1, 0.6, 10.5), V(0, 10.75, 0), 0.5)
		if nr == 1 then
			B.szczerby("Drewno", { { 3.3, 8, -5.2, 1.5 }, { -3, 8.6, 5.1, 1.6 } })
		else
			B.tnij("Drewno", {
				B.k("Drewno", V(12, 12, 20), CFrame.new(6.6, 12.4, -1) * CFrame.Angles(-0.15, 0, -0.5), 0.3),
				B.k("Drewno", V(8, 9, 9), CFrame.new(4.6, 9, -4.6) * CFrame.Angles(0.3, 0.3, -0.35), 0.3),
			})
			B.szczerby("Drewno", { { -2.6, 5.2, 4.4, 1.8 }, { 4, 3.4, 2.4, 1.6 }, { -3, 8.5, 0.6, 1.7 } })
			B.szczerby("Cegla", { { 3.3, 12.6, 1.2, 1.9 }, { 1.8, 11.4, 2.8, 1.2 } })
			B.d("Drewno", V(0.6, 0.6, 7), CFrame.new(-1.4, 2.2, 1) * CFrame.Angles(-0.5, 0.7, 0), 0.4) -- belka, która spadła do środka
		end
	end)
end
budowla("Studnia", function(B)
	local pion = CFrame.new(0, 1.1, 0) * CFrame.Angles(math.pi / 2, 0, 0)
	B.wstaw("Cegla", B.wielokat("Cegla", pion, 2.6, 2.8, 0.9))
	B.wstaw("Cegla", B.wielokat("Cegla", pion + V(0, 1.35, 0), 2.9, 0.6, 1))
	B.tnij("Cegla", { B.wielokat("Cegla", pion + V(0, 1.2, 0), 1.9, 2.6, 0.35) }) -- dno na 1 stud, prawie czarne
	B.szczerby("Cegla", { { 2.6, 2.8, 1.4, 1.1 }, { -2.4, 0.9, -1.6, 0.9 } })
	for strona = -1, 1, 2 do
		B.d("Drewno", V(0.6, 7, 0.6), V(strona * 2.4, 3.4, 0), 0.75)
		B.d("Drewno", V(6.4, 0.35, 2.5), CFrame.new(0, 7.35, 0) * CFrame.Angles(strona * 0.6, 0, 0) * CFrame.new(0, 0, strona * 1.05), 0.6)
	end
	B.d("Drewno", V(5.8, 0.5, 0.5), V(0, 5.6, 0), 0.85)
	B.d("Drewno", V(6.6, 0.45, 0.6), V(0, 7.5, 0), 0.5)
	B.d("Drewno", V(0.14, 2.2, 0.14), V(0.5, 4.5, 0), 0.4)
	B.d("Drewno", V(1, 1, 1), V(0.5, 3.2, 0), 0.95)
end)
budowla("Plot", function(B)
	for i = 0, 3 do
		local h = 3.6 + 0.3 * (i % 2)
		B.ostroslup("Drewno", V(0.6, h, 0.6), V(-4.5 + i * 3, h / 2 - 0.4, 0), 0.02, 0.75 + 0.06 * (i % 2))
	end
	B.d("Drewno", V(9.8, 0.55, 0.3), V(0, 1.2, -0.35), 0.92)
	B.d("Drewno", V(6.6, 0.55, 0.3), V(-1.6, 2.4, -0.35), 0.98)
	B.d("Drewno", V(3.4, 0.55, 0.3), CFrame.new(3, 1.7, -0.4) * CFrame.Angles(0, 0, -0.45), 0.86) -- oderwana deska
end)
budowla("Woz", function(B) -- wóz bez jednego koła, przechylony w stronę +Z
	local p = CFrame.new(0, 1.5, 0) * CFrame.Angles(0.24, 0, 0)
	B.d("Drewno", V(6.6, 0.45, 3.6), p, 0.75)
	for strona = -1, 1, 2 do
		B.d("Drewno", V(6.6, 1.3, 0.3), p * CFrame.new(0, 0.8, strona * 1.7), 0.92)
		B.d("Drewno", V(0.3, 1.3, 3.6), p * CFrame.new(strona * 3.2, 0.8, 0), 0.86)
		B.d("Drewno", V(4.4, 0.35, 0.35), p * CFrame.new(-5, -0.3, strona * 1.1) * CFrame.Angles(0, 0, 0.22), 0.7)
	end
	B.d("Drewno", V(0.45, 0.45, 5), p * CFrame.new(0.6, -0.4, 0), 0.6)
	for _, k in { p * CFrame.new(0.6, -0.3, -2.2), CFrame.new(3.4, 0.35, 4.4) * CFrame.Angles(math.pi / 2 - 0.1, 0, 0.4) } do -- drugie koło leży obok
		local kolo = B.wielokat("Drewno", k, 1.7, 0.45, 0.62):SubtractAsync({ B.wielokat("Drewno", k, 1.3, 2, 0.5) }, DOKLADNA)
		kolo.Parent = roboczy
		B.wstaw("Drewno", kolo)
		for s = 0, 1 do
			B.d("Drewno", V(2.8, 0.35, 0.3), k * CFrame.Angles(0, 0, 0.4 + s * math.pi / 2), 0.85)
		end
	end
end)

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
