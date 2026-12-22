-- Mapa.Struktury: rodzaje ruin i innych budowli, które stawia Mapa.Ozdoby.
--   require(Struktury)(H) -> lista { nazwa = , buduj = function(los, kolor) -> { { plan, x, z }, ... } }
--     H = narzędzia z Ozdoby (plany, kolory, wzory), x i z = miejsce elementu względem środka kafelka,
--     kolor = odcień cegły starych ruin; nazwa trafia do atrybutu "Budowla" każdego elementu
-- Każda budowla to cała grupa elementów (nigdy samotny filar). Sam środek kafelka, 10 studsów dookoła, zostaje
-- pusty, bo tam pojawiają się gracze, a dookoła są przejścia szerokie na co najmniej 7 studsów. To, co wisi (łuk, belka, dach),
-- jest zawsze w jednym elemencie ze swoimi podporami, bo element, który się nie mieści, jest pomijany.
-- Cztery pierwsze rodzaje są z cegieł ustawianych tutaj, następne z gotowych brył z folderu Mapa.Wzory.
return function(H)
local odcien, zasieg, nowyPlan, dodaj, dodajWzor, obroc = H.odcien, H.zasieg, H.nowyPlan, H.dodaj, H.dodajWzor, H.obroc
local WZORY = H.WZORY
local CEGLA = Enum.Material.Brick
local BIALY = Color3.new(1, 1, 1)

-- złamana kolumna z cegły: cokół, trzon i skośny klin na złamaniu;
-- katOdlamka = kierunek, w którym leży odłamek trzonu (nil = bez odłamka)
local function kolumna(los, kolor, katOdlamka)
	local p = nowyPlan("Kolumna", 3)
	local w, h, c = los:NextNumber(3, 4), los:NextNumber(5, 15), odcien(los, kolor, 0.06)
	dodaj(p, "Part", nil, Vector3.new(w + 1.5, 1, w + 1.5), CFrame.new(0, 0.5, 0), c, CEGLA, true)
	dodaj(p, "Part", nil, Vector3.new(w, h, w), CFrame.new(0, 1 + h / 2, 0), c, CEGLA, true)
	local hk = los:NextNumber(1, 2.5)
	dodaj(p, "WedgePart", nil, Vector3.new(w, hk, w), CFrame.new(0, 1 + h + hk / 2, 0) * CFrame.Angles(0, los:NextInteger(0, 3) * math.pi / 2, 0), c, CEGLA, true)
	if katOdlamka then
		local s = Vector3.new(w * 0.9, w * 0.7, los:NextNumber(2, 3.5))
		local obrot = CFrame.Angles(0, los:NextNumber(0, math.pi), los:NextNumber(-0.25, 0.25))
		local _, hy = zasieg(s, obrot)
		local o = w / 2 + 4
		dodaj(p, "Part", nil, s, CFrame.new(math.cos(katOdlamka) * o, hy * 0.9, math.sin(katOdlamka) * o) * obrot, odcien(los, c, 0.05), CEGLA, true)
	end
	return p
end

-- kawałek złamanego muru wzdłuż osi X: 2-3 odcinki różnej wysokości i skośny klin na najwyższym
local function mur(los, kolor, dl)
	local p = nowyPlan("Mur", 3)
	local gr, n, h = los:NextNumber(2, 2.8), los:NextInteger(2, 3), los:NextNumber(6, 11)
	local c, dk = odcien(los, kolor, 0.06), dl / n
	for k = 1, n do
		local hk = if k == 1 then h else h * los:NextNumber(0.3, 0.8)
		dodaj(p, "Part", nil, Vector3.new(dk, hk, gr), CFrame.new(-dl / 2 + (k - 0.5) * dk, hk / 2, 0), odcien(los, c, 0.04), CEGLA, true)
	end
	local hw = los:NextNumber(1.5, 3) -- klin opada od zewnętrznego końca muru
	dodaj(p, "WedgePart", nil, Vector3.new(gr, hw, dk), CFrame.new(-dl / 2 + dk / 2, h + hw / 2, 0) * CFrame.Angles(0, -math.pi / 2, 0), c, CEGLA, true)
	return p
end

-- ściana ze skośnym wierzchem wzdłuż osi X: wysokość h1 na końcu -X, h2 na końcu +X
local function scianka(los, kolor, dl, h1, h2)
	local p = nowyPlan("Mur", 3)
	local c, h, hk = odcien(los, kolor, 0.05), math.min(h1, h2), math.abs(h1 - h2)
	dodaj(p, "Part", nil, Vector3.new(dl, h, 2.4), CFrame.new(0, h / 2, 0), c, CEGLA, true)
	if hk > 0.2 then
		local obrot = CFrame.Angles(0, if h1 > h2 then -math.pi / 2 else math.pi / 2, 0)
		dodaj(p, "WedgePart", nil, Vector3.new(2.4, hk, dl), CFrame.new(0, h + hk / 2, 0) * obrot, c, CEGLA, true)
	end
	return p
end

-- brama: dwa równe filary (rozstaw między ich osiami) i belka na górze
local function brama(los, kolor, rozstaw)
	local p = nowyPlan("Brama", 3)
	local w, h, c = los:NextNumber(3, 3.6), los:NextNumber(9, 12), odcien(los, kolor, 0.06)
	for strona = -1, 1, 2 do
		local x = strona * rozstaw / 2
		dodaj(p, "Part", nil, Vector3.new(w + 1.5, 1, w + 1.5), CFrame.new(x, 0.5, 0), c, CEGLA, true)
		dodaj(p, "Part", nil, Vector3.new(w, h, w), CFrame.new(x, 1 + h / 2, 0), c, CEGLA, true)
	end
	dodaj(p, "Part", nil, Vector3.new(rozstaw + w + 1.6, 2.2, w + 0.8), CFrame.new(0, h + 2.1, 0), odcien(los, c, 0.05), CEGLA, true)
	return p
end

-- gruz: kilka małych kawałków cegły leżących obok siebie
local function gruz(los, kolor)
	local p = nowyPlan("Gruz", 2)
	for _ = 1, los:NextInteger(2, 4) do
		local s = Vector3.new(los:NextNumber(1.6, 3), los:NextNumber(1, 1.7), los:NextNumber(1.3, 2.2))
		local obrot = CFrame.Angles(los:NextNumber(-0.25, 0.25), los:NextNumber(0, math.pi), los:NextNumber(-0.25, 0.25))
		local _, hy = zasieg(s, obrot)
		dodaj(p, "Part", nil, s, CFrame.new(los:NextNumber(-2.2, 2.2), hy * 0.8, los:NextNumber(-2.2, 2.2)) * obrot, odcien(los, kolor, 0.08), CEGLA, true)
	end
	return p
end

-- RUINY Z CEGIEŁ
local function filar(los, kolor) -- co trzeci filar ma obok odłamany kawałek
	return kolumna(los, kolor, if los:NextNumber() < 0.35 then los:NextNumber(0, 2 * math.pi) else nil)
end
local function dodajGruz(l, los, kolor, ile)
	for _ = 1, ile do
		local a, r = los:NextNumber(0, 2 * math.pi), los:NextNumber(14, 23)
		table.insert(l, { gruz(los, kolor), math.cos(a) * r, math.sin(a) * r })
	end
end
local BUDOWLE = {
	-- zburzony dom: filary w rogach, na bokach mury dosunięte do jednego z rogów
	{ nazwa = "House", buduj = function(los, kolor)
		local l, a, b = {}, los:NextNumber(16, 20), los:NextNumber(15, 18)
		for bok = 0, 3 do
			local kat = bok * math.pi / 2
			local cs, sn = math.cos(kat), math.sin(kat)
			local wzdluz, od = if bok % 2 == 0 then a else b, if bok % 2 == 0 then b else a
			table.insert(l, { filar(los, kolor), wzdluz * cs + od * sn, od * cs - wzdluz * sn })
			if los:NextNumber() < 0.9 then
				local dl = los:NextNumber(9, 0.9 * wzdluz)
				local u = (if los:NextNumber() < 0.5 then 1 else -1) * (wzdluz - 3.5 - dl / 2)
				table.insert(l, { obroc(mur(los, kolor, dl), kat), u * cs + od * sn, od * cs - u * sn })
			end
		end
		dodajGruz(l, los, kolor, 3)
		return l
	end },
	-- kolumnada: dwa rzędy filarów, niektóre połączone belką, na jednym końcu mur
	{ nazwa = "Colonnade", buduj = function(los, kolor)
		local l, b, d = {}, los:NextNumber(15, 18), los:NextNumber(10, 11)
		for strona = -1, 1, 2 do
			local n = 0
			while n <= 3 do
				if n < 3 and los:NextNumber() < 0.4 then
					table.insert(l, { brama(los, kolor, d), (n - 1) * d, strona * b })
					n += 2
				else
					table.insert(l, { filar(los, kolor), (n - 1.5) * d, strona * b })
					n += 1
				end
			end
		end
		table.insert(l, { obroc(mur(los, kolor, los:NextNumber(12, 16)), math.pi / 2), 1.5 * d + 5.5, los:NextNumber(-3, 3) })
		dodajGruz(l, los, kolor, 3)
		return l
	end },
	-- okrągła wieża: ściany w kole, coraz niższe, z dwoma wyłomami; przed jednym stoją dwa filary
	{ nazwa = "Round Tower", buduj = function(los, kolor)
		local l, R, n = {}, los:NextNumber(16.5, 18), 12
		local dl, h = 2 * (R + 1.2) * math.tan(math.pi / n), los:NextNumber(12, 16)
		local start, wylom1, wylom2 = los:NextInteger(0, n - 1), los:NextInteger(3, 5), los:NextInteger(8, 10)
		for k = 0, n - 1 do
			local kat, h2 = (start + k) * 2 * math.pi / n, math.max(h - los:NextNumber(0.2, 2), 2)
			if k == wylom1 then
				for strona = -1, 1, 2 do
					local a = kat + strona * 0.3
					table.insert(l, { filar(los, kolor), math.sin(a) * (R + 6), math.cos(a) * (R + 6) })
				end
			elseif k ~= wylom2 then
				table.insert(l, { obroc(scianka(los, kolor, dl, h, h2), kat), math.sin(kat) * R, math.cos(kat) * R })
			end
			h = h2
		end
		dodajGruz(l, los, kolor, 2)
		return l
	end },
	-- mur z bramą pośrodku i boczne ściany, naprzeciwko dwa filary
	{ nazwa = "Gate Wall", buduj = function(los, kolor)
		local l, b, d = {}, los:NextNumber(15, 16.5), los:NextNumber(11, 12)
		table.insert(l, { brama(los, kolor, d), 0, b })
		local bok = if los:NextNumber() < 0.5 then 1 else -1
		for strona = -1, 1, 2 do
			local dl = los:NextNumber(7, 9)
			local x = d / 2 + 2.6 + dl
			table.insert(l, { obroc(mur(los, kolor, dl), if strona == 1 then 0 else math.pi), strona * (x - dl / 2), b })
			table.insert(l, { filar(los, kolor), strona * (x + 3), b })
			if strona == bok or los:NextNumber() < 0.5 then
				local dl2 = los:NextNumber(9, 14)
				table.insert(l, { obroc(mur(los, kolor, dl2), math.pi / 2), strona * (x + 3), b - 3.5 - dl2 / 2 })
			end
			table.insert(l, { filar(los, kolor), strona * los:NextNumber(7, 12), -b })
		end
		dodajGruz(l, los, kolor, 3)
		return l
	end },
}

-- NOWE BUDOWLE z gotowych brył. Przód każdego wzoru jest w stronę -Z.
-- wzór postawiony w cf (względem podstawy elementu), skala k; mech tylko wtedy, gdy podano jego kolor
local function wstaw(p, nazwa, cf, k, zielen)
	for _, b in WZORY[nazwa]:GetChildren() do
		if b.Name ~= "Mech" then
			dodajWzor(p, b, k or 1, BIALY, true, nil, false, cf)
		elseif zielen then
			dodajWzor(p, b, k or 1, zielen, false, 0, false, cf)
		end
	end
end
local function element(nazwa, wzor, cf)
	local p = nowyPlan(nazwa, 3)
	wstaw(p, wzor, cf or CFrame.identity)
	return p
end
local function przechyl(los, d) -- lekko krzywo, jak wszystko, co stoi od dawna
	return CFrame.Angles(los:NextNumber(-d, d), los:NextNumber(-d, d), los:NextNumber(-d, d))
end

-- trylit: dwa kamienie i nadproże; w rozpadniętym drugi kamień jest ułamany, a nadproże leży przed nimi (w stronę +Z)
local function trylit(los, zielen, rozpadniety)
	local p = nowyPlan("Trylit", 3)
	wstaw(p, "Megalit1", CFrame.new(-3.6, 0, 0) * CFrame.Angles(0, los:NextInteger(0, 1) * math.pi, 0), 1, rozpadniety and zielen)
	if rozpadniety then
		wstaw(p, "Megalit2", CFrame.new(3.6, 0, 0) * CFrame.Angles(0, los:NextNumber(-0.2, 0.2), 0), 1, zielen)
		wstaw(p, "Megalit3", CFrame.new(1, 0.1, 3.8) * CFrame.Angles(0.06, 0.22, -0.05), 1, zielen)
	else
		wstaw(p, "Megalit1", CFrame.new(3.6, 0, 0) * CFrame.Angles(0, los:NextInteger(0, 1) * math.pi, 0))
		wstaw(p, "Megalit3", CFrame.new(0, 10.5, 0) * CFrame.Angles(0, los:NextInteger(0, 1) * math.pi + los:NextNumber(-0.05, 0.05), 0), 1, zielen)
	end
	return p
end
-- niski murek cmentarza wzdłuż osi X: dwa słupki, między nimi mur z daszkiem, czasem z wyrwą
local function murek(los, dl)
	local p = nowyPlan("Murek", 3)
	local c = odcien(los, BIALY, 0.06)
	for strona = -1, 1, 2 do
		dodaj(p, "Part", nil, Vector3.new(1.7, 3.7, 1.7), CFrame.new(strona * (dl / 2 - 0.85), 1.85, 0), c, CEGLA, true)
	end
	local od, do_ = -dl / 2 + 1.7, dl / 2 - 1.7
	if los:NextNumber() < 0.4 then -- wyrwa przy jednym ze słupków
		local dziura = los:NextNumber(2.5, 4)
		if los:NextNumber() < 0.5 then
			od += dziura
		else
			do_ -= dziura
		end
	end
	local x, s = (od + do_) / 2, do_ - od
	dodaj(p, "Part", nil, Vector3.new(s, 2.3, 1.1), CFrame.new(x, 1.15, 0), odcien(los, c, 0.05), CEGLA, true)
	dodaj(p, "Part", nil, Vector3.new(s, 0.5, 1.6), CFrame.new(x, 2.55, 0), c, CEGLA, true)
	return p
end

-- kamienny krąg: pięć trylitów (jeden rozpadnięty), w przerwach dwa mniejsze kamienie i głazy
table.insert(BUDOWLE, { nazwa = "Stone Circle", buduj = function(los)
	local l, R, start = {}, los:NextNumber(17, 18), los:NextNumber(0, 2 * math.pi)
	local zielen, zly = H.zielen(los), los:NextInteger(1, 5)
	local function naKole(plan, kat, r)
		table.insert(l, { obroc(plan, kat), math.sin(kat) * r, math.cos(kat) * r })
	end
	for k = 1, 5 do
		naKole(trylit(los, zielen, k == zly), start + k * 0.4 * math.pi, R)
	end
	local przerwa = los:NextInteger(0, 4) -- trzy z pięciu przerw zostają całkiem wolne
	for k = 0, 1 do
		local p = nowyPlan("Menhir", 3)
		wstaw(p, "Megalit2", przechyl(los, 0.12), los:NextNumber(0.55, 0.75), zielen)
		naKole(p, start + (przerwa + 2 * k + 0.5) * 0.4 * math.pi, R + 4)
	end
	for k = 1, 2 do
		naKole(H.skala(los, 8), start + los:NextInteger(0, 4) * 0.4 * math.pi + los:NextNumber(-0.15, 0.15), R + 4.2)
	end
	return l
end })
-- akwedukt: rząd trzech przęseł (jedno zawalone), naprzeciwko resztki drugiego rzędu
table.insert(BUDOWLE, { nazwa = "Aqueduct", buduj = function(los)
	local l, zawalone = {}, los:NextInteger(-1, 1)
	for i = -1, 1 do
		table.insert(l, { element("Akwedukt", if i == zawalone then "Przeslo2" else "Przeslo1"), i * 14, 15.6 })
	end
	local s = if los:NextNumber() < 0.5 then 1 else -1
	local obrot = CFrame.Angles(0, if s == 1 then math.pi else 0, 0)
	table.insert(l, { element("Akwedukt", "Przeslo2", obrot), s * 13, -15.6 })
	table.insert(l, { filar(los, BIALY), s * -2, -15.6 })
	table.insert(l, { filar(los, BIALY), s * -13, -15.6 })
	dodajGruz(l, los, BIALY, 4)
	return l
end })
-- cmentarz: krypta, osiem nagrobków po bokach alejki, niskie murki z wejściem i uschnięte drzewo
table.insert(BUDOWLE, { nazwa = "Graveyard", buduj = function(los)
	local l = { { element("Krypta", "Krypta"), 0, 17.2 } }
	local miejsca = {}
	for _, x in { -19.3, -13.6, 13.6, 19.3 } do
		for i = 0, 3 do
			table.insert(miejsca, { x, i * 8 - 15.5 })
		end
	end
	los:Shuffle(miejsca)
	for k = 1, 8 do
		local n = element("Nagrobek", "Nagrobek" .. k % 4 + 1, przechyl(los, 0.07))
		table.insert(l, { n, miejsca[k][1], miejsca[k][2] })
	end
	for strona = -1, 1, 2 do
		table.insert(l, { murek(los, 15.5), strona * 14.8, -21 })
		if los:NextNumber() < 0.8 then
			table.insert(l, { obroc(murek(los, 12), math.pi / 2), strona * 22.5, los:NextNumber(-9, 6) })
		end
	end
	local drzewo = nowyPlan("SucheDrzewo", 3)
	dodajWzor(drzewo, WZORY.Drzewo3.Pien, 0.85, odcien(los, Color3.new(0.62, 0.6, 0.6), 0.06), true, 1.6)
	table.insert(l, { obroc(drzewo, los:NextNumber(0, 2 * math.pi)), (if los:NextNumber() < 0.5 then 1 else -1) * 12.5, 18.5 })
	return l
end })
-- zamek: cała wieża, zrujnowana wieża, mury z blankami na zewnątrz i brama
table.insert(BUDOWLE, { nazwa = "Castle", buduj = function(los)
	local l = {
		{ element("Wieza", "Wieza1", CFrame.Angles(0, los:NextInteger(0, 1) * math.pi / -2, 0)), -16.5, 16.5 },
		{ element("Wieza", "Wieza2", CFrame.Angles(0, los:NextInteger(0, 1) * math.pi / 2, 0)), 16.5, 16.5 },
		{ element("MurObronny", "MurObronny1", CFrame.Angles(0, math.pi, 0)), -5, 17.5 },
		{ element("MurObronny", "MurObronny2", CFrame.Angles(0, math.pi / 2, 0)), -17.5, 5 },
		{ element("MurObronny", "MurObronny2", CFrame.Angles(0, -math.pi / 2, 0)), 17.5, -6 },
		{ brama(los, BIALY, 11.5), 0, -17.5 },
		{ filar(los, BIALY), 17, -17 },
		{ filar(los, BIALY), -17, -13 },
	}
	dodajGruz(l, los, BIALY, 3)
	return l
end })
-- wioska: trzy chaty (jedna spalona), studnia, wóz i płot
table.insert(BUDOWLE, { nazwa = "Village", buduj = function(los)
	local spalona = los:NextInteger(1, 3)
	local l = {}
	for k, m in { { -15.5, 15.2, 0 }, { 16, 13.5, math.pi / 2 }, { 15, -15.5, math.pi } } do
		local kat = m[3] + los:NextNumber(-0.12, 0.12)
		table.insert(l, { element("Chata", if k == spalona then "Chata2" else "Chata1", CFrame.Angles(0, kat, 0)), m[1], m[2] })
	end
	table.insert(l, { element("Studnia", "Studnia", CFrame.Angles(0, los:NextNumber(0, 3), 0)), -15.5, -4 })
	table.insert(l, { element("Woz", "Woz", CFrame.Angles(0, los:NextNumber(-0.3, 0.3), 0)), 1.5, 17.8 })
	table.insert(l, { element("Plot", "Plot", przechyl(los, 0.04)), -17, -18.5 })
	table.insert(l, { element("Plot", "Plot", przechyl(los, 0.04)), -6.5, -18.5 })
	table.insert(l, { element("Plot", "Plot", CFrame.Angles(0, math.pi / 2, 0) * przechyl(los, 0.04)), -22.3, -13.2 })
	return l
end })

return BUDOWLE
end
