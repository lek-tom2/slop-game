-- Mapa.Struktury: rodzaje ruin i innych budowli, które stawia Mapa.Ozdoby.
--   require(Struktury)(H) -> lista { nazwa = , buduj = function(los, kolor) -> { { plan, x, z }, ... } }
--     H = narzędzia z Ozdoby (plany, kolory, wzory), x i z = miejsce elementu względem środka kafelka,
--     kolor = nieużywany (kolory są w bryłach); nazwa trafia do atrybutu "Budowla" każdego elementu
-- Każda budowla to cała grupa elementów (nigdy samotny filar). Sam środek kafelka, 10 studsów dookoła, zostaje
-- pusty, bo tam pojawiają się gracze, a dookoła są przejścia szerokie na co najmniej 7 studsów. To, co wisi (łuk, belka),
-- jest zawsze w jednym elemencie ze swoimi podporami, bo element, który się nie mieści, jest pomijany.
-- Wszystko jest z gotowych brył z folderu Mapa.Wzory; ruiny z szarej cegły to wzory Ruin* (budowanie/Budowle.build.luau).
return function(H)
local nowyPlan, dodajWzor, obroc = H.nowyPlan, H.dodajWzor, H.obroc
local WZORY = H.WZORY
local BIALY = Color3.new(1, 1, 1)

-- GOTOWE BRYŁY. Przód każdego wzoru jest w stronę -Z.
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

-- RUINY Z SZAREJ CEGŁY
local function add(l, name, template, x, z, angle)
	table.insert(l, { element(name, template, CFrame.Angles(0, angle or 0, 0)), x, z })
end
local function addPillar(l, los, x, z) -- cały filar, co drugi z pęknięciem
	add(l, "Kolumna", if los:NextNumber() < 0.5 then "RuinPillar" else "RuinPillarCracked", x, z, los:NextInteger(0, 3) * math.pi / 2)
end
-- złamany filar; jego odłamek leży w stronę środka kafelka (we wzorze w stronę -X i trochę -Z)
local function addBroken(l, x, z, template)
	local angle = if z > 0 then (if x > 0 then 0 else -math.pi / 2) else (if x > 0 then math.pi / 2 else math.pi)
	add(l, "Kolumna", template or "RuinPillarBroken", x, z, angle)
end
-- stertki gruzu w wolnych miejscach, z dala od pozostałych elementów
local function addRubble(l, los, count)
	for _ = 1, count do
		for _ = 1, 12 do
			local a, r = los:NextNumber(0, 2 * math.pi), los:NextNumber(14, 23)
			local x, z, free = math.cos(a) * r, math.sin(a) * r, true
			for _, e in l do
				free = free and (e[2] - x) ^ 2 + (e[3] - z) ^ 2 > 81
			end
			if free then
				add(l, "Gruz", "RuinRubble", x, z, los:NextNumber(0, 2 * math.pi))
				break
			end
		end
	end
end
-- okrągła wieża: kolejne wycinki koła co 30 stopni, od całych do prawie zburzonych ("P" = wyłom z filarami, "-" = sam wyłom)
local RING_RADIUS = 17
local RINGS = {
	{ 1, 1, 1, 2, 3, 4, "P", 5, 5, "-", 5, 4 },
	{ 1, 1, 2, 3, 4, "P", 5, 5, "-", 5, 4, 4 },
	{ 1, 1, 1, 1, 2, 3, 4, "P", 5, 5, "-", 4 },
}
local BUDOWLE = {
	-- zburzony dom: filary w rogach, na bokach mury dosunięte wyższym końcem do jednego z rogów
	{ nazwa = "House", buduj = function(los)
		local l, a, b = {}, los:NextNumber(17, 20), los:NextNumber(16.5, 18)
		local used = {} -- rogi, przy których stoi mur
		for side = 0, 3 do
			local angle = side * math.pi / 2
			local cs, sn = math.cos(angle), math.sin(angle)
			local along, out = if side % 2 == 0 then a else b, if side % 2 == 0 then b else a
			if los:NextNumber() < 0.9 then
				local dir, tall = if los:NextNumber() < 0.5 then 1 else -1, los:NextNumber() < 0.5
				local u = dir * (along - (if tall then 8.7 else 7.2))
				add(l, "Mur", if tall then "RuinWallTall" else "RuinWallLow", u * cs + out * sn, out * cs - u * sn, angle + (if dir == 1 then 0 else math.pi))
				local cx, cz = dir * along * cs + out * sn, out * cs - dir * along * sn
				used[(if cx > 0 then 2 else 0) + (if cz > 0 then 1 else 0)] = true
			end
		end
		for corner = 0, 3 do
			local x, z = if corner >= 2 then a else -a, if corner % 2 == 1 then b else -b
			if used[corner] then
				addPillar(l, los, x, z)
			else
				addBroken(l, x, z, if los:NextNumber() < 0.5 then "RuinColumn" else nil)
			end
		end
		addRubble(l, los, 2)
		return l
	end },
	-- kolumnada: dwa rzędy filarów, niektóre połączone belką, na jednym końcu mur
	{ nazwa = "Colonnade", buduj = function(los)
		local l, b, d = {}, los:NextNumber(16, 18), los:NextNumber(10.5, 11.2)
		for side = -1, 1, 2 do
			local n, broken = 0, false
			while n <= 3 do
				if n < 3 and los:NextNumber() < 0.4 then
					add(l, "Brama", "RuinGate", (n - 1) * d, side * b, if side == 1 then 0 else math.pi)
					n += 2
				else
					if not broken and los:NextNumber() < 0.35 then
						broken = true
						add(l, "Kolumna", "RuinPillarBroken", (n - 1.5) * d, side * b, if side == 1 then 0 else math.pi)
					else
						addPillar(l, los, (n - 1.5) * d, side * b)
					end
					n += 1
				end
			end
		end
		add(l, "Mur", if los:NextNumber() < 0.5 then "RuinWallTall" else "RuinWall", 1.5 * d + 5.5, los:NextNumber(-2, 2), math.pi / 2)
		addRubble(l, los, 2)
		return l
	end },
	-- okrągła wieża: ściany w kole, coraz niższe, z dwoma wyłomami; przed jednym stoją dwa filary
	{ nazwa = "Round Tower", buduj = function(los)
		local l, ring, start = {}, RINGS[los:NextInteger(1, #RINGS)], los:NextInteger(0, 11)
		for k, part in ring do
			local angle = (start + k) * math.pi / 6
			if part == "P" then
				for side = -1, 1, 2 do
					local a = angle + side * 0.3
					addPillar(l, los, math.sin(a) * (RING_RADIUS + 6), math.cos(a) * (RING_RADIUS + 6))
				end
			elseif part ~= "-" then
				add(l, "Mur", "RuinRing" .. part, math.sin(angle) * RING_RADIUS, math.cos(angle) * RING_RADIUS, angle + math.pi)
			end
		end
		return l
	end },
	-- mur z bramą pośrodku i boczne ściany, naprzeciwko dwa filary
	{ nazwa = "Gate Wall", buduj = function(los)
		local l, b = {}, los:NextNumber(16, 17)
		add(l, "Brama", "RuinGate", 0, b, 0)
		local wing = if los:NextNumber() < 0.5 then 1 else -1
		for side = -1, 1, 2 do
			add(l, "Mur", "RuinWallLow", side * 12.9, b, if side == 1 then 0 else math.pi)
			addPillar(l, los, side * 20.2, b)
			if side == wing or los:NextNumber() < 0.5 then -- wyższy koniec przy narożnym filarze
				local tall = los:NextNumber() < 0.5
				add(l, "Mur", if tall then "RuinWallTall" else "RuinWallLow", side * 20.2, b - (if tall then 9.1 else 7.6), -math.pi / 2)
			end
		end
		addPillar(l, los, los:NextNumber(8, 12), -b)
		addBroken(l, -los:NextNumber(8, 12), -b, if los:NextNumber() < 0.5 then "RuinColumn" else nil)
		addRubble(l, los, 2)
		return l
	end },
}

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
		naKole(H.skala(los, 8), start + los:NextInteger(0, 4) * 0.4 * math.pi + los:NextNumber(-0.15, 0.15), R + 8.4)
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
	addPillar(l, los, s * -2, -15.6)
	addBroken(l, s * -13, -15.6)
	addRubble(l, los, 3)
	return l
end })
-- zamek: cała wieża (brama na zewnątrz), zrujnowana wieża (wejście od środka), mury z blankami na zewnątrz i brama
table.insert(BUDOWLE, { nazwa = "Castle", buduj = function(los)
	local l = {
		{ element("Wieza", "Wieza1", CFrame.Angles(0, if los:NextNumber() < 0.5 then math.pi else -math.pi / 2, 0)), 16.5, 16.5 },
		{ element("Wieza", "Wieza2", CFrame.Angles(0, -math.pi / 2, 0)), -16.5, 16.5 },
		{ element("MurObronny", "MurObronny1", CFrame.Angles(0, math.pi, 0)), 4.4, 17.5 },
		{ element("MurObronny", "MurObronny2", CFrame.Angles(0, -math.pi / 2, 0)), 17.5, 4.4 },
		{ element("MurObronny", "MurObronny1", CFrame.Angles(0, math.pi / 2, 0)), -17.5, 4.4 },
		{ element("Brama", "RuinGate"), 0, -17.5 },
	}
	addPillar(l, los, 17, -17)
	addBroken(l, -17, -16.5)
	addRubble(l, los, 2)
	return l
end })

-- MSZYSTE RUINY: szczegółowe bryły (Filar1 bez mchu, Filar2 z mchem, FilarZlamany, LukMech, MurMech, Obelisk, Oltarz).
-- Zawsze w grupie: główny element z jednej strony kafelka, filary i mury dookoła, przodem do środka.
local DO_SRODKA = { przod = 0, tyl = math.pi, lewo = -math.pi / 2, prawo = math.pi / 2 } -- obrót elementu stojącego po stronie +Z, -Z, -X, +X
local function mszysty(l, nazwa, wzor, x, z, k, kat, zielen)
	local p = nowyPlan(nazwa, 3)
	wstaw(p, wzor, CFrame.Angles(0, kat, 0), k, zielen)
	table.insert(l, { p, x, z })
end
local function mszystyFilar(l, los, x, z, zielen) -- na zmianę bez mchu i z mchem, różnej wysokości
	mszysty(l, "Filar", if #l % 2 == 0 then "Filar1" else "Filar2", x, z, los:NextNumber(0.68, 0.8), los:NextInteger(0, 3) * math.pi / 2, zielen)
end
-- świątynia: ołtarz, a przed nim dwa rzędy filarów
table.insert(BUDOWLE, { nazwa = "Sanctuary", buduj = function(los)
	local l, zielen = {}, H.zielen(los)
	mszysty(l, "Oltarz", "Oltarz", 0, 20.6, 0.85, DO_SRODKA.przod, zielen)
	for _, m in { { 19, 7 }, { 18.5, -8 }, { 8, -18.5 }, { -8, -18.5 }, { -18.5, -8 }, { -19, 7 } } do
		mszystyFilar(l, los, m[1], m[2], zielen)
	end
	return l
end })
-- dziedziniec z obeliskiem: z boków mur i złamany filar, naprzeciwko dwa filary
table.insert(BUDOWLE, { nazwa = "Obelisk Court", buduj = function(los)
	local l, zielen, s = {}, H.zielen(los), if los:NextNumber() < 0.5 then 1 else -1
	mszysty(l, "Obelisk", "Obelisk", 0, 20, los:NextNumber(0.9, 1), DO_SRODKA.przod, zielen)
	mszysty(l, "MszystyMur", "MurMech", s * 19.5, 0, 0.85, if s == 1 then DO_SRODKA.prawo else DO_SRODKA.lewo, zielen)
	mszysty(l, "ZlamanyFilar", "FilarZlamany", s * -19, 0, 0.8, if s == 1 then DO_SRODKA.lewo else DO_SRODKA.prawo, zielen)
	mszystyFilar(l, los, 9, -19, zielen)
	mszystyFilar(l, los, -9, -19, zielen)
	return l
end })
-- omszała brama: łuk, po bokach mury, naprzeciwko filary
table.insert(BUDOWLE, { nazwa = "Mossy Gate", buduj = function(los)
	local l, zielen = {}, H.zielen(los)
	mszysty(l, "Luk", "LukMech", 0, 19.5, 0.9, DO_SRODKA.przod, zielen)
	mszysty(l, "MszystyMur", "MurMech", 19.5, -1, 0.8, DO_SRODKA.prawo, zielen)
	mszysty(l, "MszystyMur", "MurMech", -19.5, -1, 0.8, DO_SRODKA.lewo, zielen)
	mszystyFilar(l, los, 9, -19, zielen)
	mszystyFilar(l, los, -9, -19, zielen)
	return l
end })
-- sala filarów: dwa rzędy po trzy (jeden złamany), z jednej strony mur
table.insert(BUDOWLE, { nazwa = "Pillar Hall", buduj = function(los)
	local l, zielen, zlamany = {}, H.zielen(los), los:NextInteger(1, 6)
	for n = 1, 6 do
		local x, z = ((n - 1) % 3 - 1) * 14, if n <= 3 then 18.5 else -18.5
		if n == zlamany and x == 0 then
			mszysty(l, "ZlamanyFilar", "FilarZlamany", x, z * 1.04, 0.62, if z > 0 then DO_SRODKA.przod else DO_SRODKA.tyl, zielen)
		else
			mszystyFilar(l, los, x, z, zielen)
		end
	end
	local s = if los:NextNumber() < 0.5 then 1 else -1
	mszysty(l, "MszystyMur", "MurMech", s * 21, 0, 0.7, if s == 1 then DO_SRODKA.prawo else DO_SRODKA.lewo, zielen)
	return l
end })

return BUDOWLE
end
