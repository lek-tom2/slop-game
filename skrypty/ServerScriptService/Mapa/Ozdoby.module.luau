-- Mapa.Ozdoby: drzewa, krzaki, skały i ruiny rozrzucone po płaskich kafelkach mapy.
--   Ozdoby.rozmiesc(folder, uklad, los) -> przeszkody
--     uklad = { U = U, poziom = poziom, rampy = rampy, wysokosc = function(x, z) }
--     tworzy w folder folder "Ozdoby" (każda ozdoba to Model z pivotem w punkcie podstawy)
--     i zwraca listę kół { x = , z = , r = } zajętych przy ziemi: pnie, skały, ruiny i krzaki
--   Ozdoby.czyWolne(przeszkody, x, z, promien) -> true, gdy koło nie dotyka żadnej przeszkody
-- Drzewa rosną równomiernie na całej mapie (nie w skupiskach), skały i budowle częściej w dolinach,
-- budowle (rodzaje w Mapa.Struktury) zawsze całą grupą elementów, nigdy samotny filar, a lekka trawa jest
-- wszędzie, także na rampach. Drzewa, krzaki, skały i trawa to gotowe bryły z folderu
-- Mapa.Wzory (buduje je Wzory.build.luau), tu tylko klonowane i skalowane. Ozdoby stoją tylko na
-- płaskich kafelkach, nie wiszą nad urwiskami, nie zasłaniają wejść na rampy i środków kafelków.
-- Liście drzew i krzaków nie mają kolizji: gracz, moby i kamera przez nie przechodzą. Twardy jest tylko pień
-- z gałęziami drzewa. Krzak dalej zajmuje miejsce na liście przeszkód, żeby nic w nim nie stawało.
local O = {}

local CZYSTO_SRODEK = 10 -- nic bliżej środka kafelka (tam pojawiają się gracze)
local CZYSTO_KORONA = 4 -- korona drzewa też nie wisi bliżej środka kafelka (zasłaniałaby widok na starcie)
local CZYSTO_RAMPA = 16 -- nic bliżej krawędzi, którą wchodzi się na rampę albo z niej schodzi
local MARGINES_KLIF = 2 -- odstęp od krawędzi, za którą jest niżej, rampa albo koniec mapy
local MARGINES = 1 -- odstęp od pozostałych krawędzi kafelka
local PRZERWA = 5 -- najmniejsza przerwa między ozdobami przy ziemi (da się przejść)
local NAD_ZIEMIA = 3 -- część zaczynająca się wyżej nie zawadza na ziemi (korony drzew)
local LIMIT_CZESCI, LIMIT_OZDOB = 1200, 480 -- na mapę 16x16, rosną z polem mapy
local KOMORKA = 48 -- bok komórki siatki do szukania bliskich ozdób (więcej niż dwa największe głazy i przerwa)

local CEGLA = Enum.Material.Brick
local WARIANT = { [CEGLA] = "RuinyPixel" } -- pikselowa tekstura z MaterialService
local KULA, WALEC = Enum.PartType.Ball, Enum.PartType.Cylinder
local BOKI = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } } -- w kolejności odstępów { -X, +X, -Z, +Z }
local BRAK = {}

local WZORY = script.Parent:WaitForChild("Wzory")
local DRZEWA_RODZAJE, DRZEWA_NISKIE = 6, 4 -- Drzewo1..6 w folderze Wzory; 5 i 6 są wyraźnie wyższe, więc mniej się różnią skalą
local DRZEWA_GESTOSC = 0.71 -- na jakiej części płaskich kafelków rośnie drzewo (najwyżej jedno na kafelku)
local TRAWA_POLA = 2 -- pola trawy (po 1-3 kępki) wzdłuż boku kafelka, więc na kafelku są 4
local TRAWA_WZOR = 32 -- bok pola, na które zrobione są wzory trawy; na większym polu wzór leży w losowym miejscu
local TRAWA_RODZAJE = 10 -- Trawa1..10 w folderze Wzory, każde pole to inna mieszanka kępek (kolory są w bryłach)
-- odcienie mnożą kolor pikselowej tekstury
local LISCIE = { Color3.new(0.9, 1, 0.88), Color3.new(1, 1, 0.9), Color3.new(0.82, 0.95, 0.92), Color3.new(1, 0.96, 0.8) }
local KORA = { Color3.new(0.95, 0.6, 0.5), Color3.new(0.85, 0.52, 0.45), Color3.new(1, 0.68, 0.55) }
local KRZAKI_RODZAJE = 4 -- Krzak1..4 w folderze Wzory
local SKALY_RODZAJE = 8 -- Skala1..8 w folderze Wzory (kolory są w bryłach)
local KLODY_RODZAJE = 7 -- Kloda1..7 w folderze Wzory
local KLODY, RUINY = 10, 8 -- ile kłód i ile grup ruin na mapę 16x16
local SKALY_ROZMIAR = 2 -- ile razy skały są większe od wzorów
local MECH_SZANSA = 0.6 -- jaka część skał jest porośnięta mchem
local CEGLA_JASNA, CEGLA_CIEMNA = Color3.new(1, 1, 1), Color3.new(0.85, 0.85, 0.85)

local function wybierz(los, lista)
	return lista[los:NextInteger(1, #lista)]
end

local function odcien(los, c, d) -- kolor odrobinę jaśniejszy albo ciemniejszy
	local k = los:NextNumber(1 - d, 1 + d)
	return Color3.new(math.min(c.R * k, 1), math.min(c.G * k, 1), math.min(c.B * k, 1))
end

-- połowy wymiarów obróconego klocka wzdłuż osi X, Y, Z świata
local function zasieg(s, cf)
	local r, g, l = cf.RightVector, cf.UpVector, cf.LookVector
	return (math.abs(r.X) * s.X + math.abs(g.X) * s.Y + math.abs(l.X) * s.Z) / 2,
		(math.abs(r.Y) * s.X + math.abs(g.Y) * s.Y + math.abs(l.Y) * s.Z) / 2,
		(math.abs(r.Z) * s.X + math.abs(g.Z) * s.Y + math.abs(l.Z) * s.Z) / 2
end

-- odległość między prostokątami { x0, x1, z0, z1 } (0, gdy na siebie nachodzą)
local function odleglosc(a, b)
	local dx = math.max(b[1] - a[2], a[1] - b[2], 0)
	local dz = math.max(b[3] - a[4], a[3] - b[4], 0)
	return math.sqrt(dx * dx + dz * dz)
end

local function poszerz(r, x0, x1, z0, z1)
	r[1], r[2], r[3], r[4] = math.min(r[1], x0), math.max(r[2], x1), math.min(r[3], z0), math.max(r[4], z1)
end

-- PLAN OZDOBY: części ustawione względem podstawy (0, 0, 0) = środek ozdoby na ziemi.
-- odstep = promień "własnego miejsca" (pnie drzew stoją co najmniej 12 studsów od siebie),
-- korona = promień koła, w którym mieści się cała ozdoba (tylko drzewa).
local function nowyPlan(nazwa, odstep)
	return { nazwa = nazwa, odstep = odstep, czesci = {} }
end

local function dodaj(plan, klasa, ksztalt, rozmiar, cf, kolor, material, kolizja)
	table.insert(plan.czesci, { klasa = klasa, ksztalt = ksztalt, rozmiar = rozmiar, cf = cf, kolor = kolor, material = material, kolizja = kolizja })
end

-- obrót całej ozdoby wokół pionowej osi przez podstawę
local function obroc(plan, kat)
	local r = CFrame.Angles(0, kat, 0)
	for _, c in plan.czesci do
		c.cf = r * c.cf
	end
	plan.cala = nil
	return plan
end

-- prostokąty zajęte przez całą ozdobę i przez jej część przy ziemi oraz koła przeszkód
-- (części przy ziemi), wszystko względem podstawy
local function zmierz(plan)
	local cala = { math.huge, -math.huge, math.huge, -math.huge }
	local dol = { math.huge, -math.huge, math.huge, -math.huge }
	local kola = {}
	for _, c in plan.czesci do
		local p, s = c.cf.Position, c.rozmiar
		local ex, ey, ez
		if c.promien then -- gotowa bryła: przy ziemi zajmuje tylko koło o tym promieniu (0 = nic)
			ex, ey, ez = zasieg(s, c.cf)
			poszerz(cala, p.X - ex, p.X + ex, p.Z - ez, p.Z + ez)
			if c.promien > 0 then
				poszerz(dol, -c.promien, c.promien, -c.promien, c.promien)
				table.insert(kola, { 0, 0, c.promien })
			end
			continue
		end
		local okragla = c.ksztalt == KULA or (c.ksztalt == WALEC and math.abs(c.cf.RightVector.Y) > 0.99)
		if okragla then -- kula albo pionowy walec: w poziomie koło
			ex = if c.ksztalt == KULA then s.X / 2 else s.Y / 2
			ez = ex
			ey = if c.ksztalt == KULA then ex else s.X / 2
		else
			ex, ey, ez = zasieg(s, c.cf)
		end
		poszerz(cala, p.X - ex, p.X + ex, p.Z - ez, p.Z + ez)
		if p.Y - ey < NAD_ZIEMIA then
			poszerz(dol, p.X - ex, p.X + ex, p.Z - ez, p.Z + ez)
			table.insert(kola, { p.X, p.Z, if okragla then ex else math.sqrt(ex * ex + ez * ez) })
		end
	end
	if dol[1] > dol[2] then
		dol = { 0, 0, 0, 0 }
	end
	local r = plan.korona
	if r then -- pudełko obróconej korony bywa dużo większe od niej samej, więc przycinamy je do koła
		cala = { math.max(cala[1], -r), math.min(cala[2], r), math.max(cala[3], -r), math.min(cala[4], r) }
	end
	plan.cala, plan.dol, plan.kola = cala, dol, kola
end

-- gotowa bryła z folderu Wzory w skali k; promien = ile zajmuje przy ziemi (nil = tyle, co jej pudełko);
-- niewidoczna = sama kolizja; cf = miejsce względem podstawy ozdoby (nil = w podstawie)
local function dodajWzor(plan, wzor, k, kolor, kolizja, promien, niewidoczna, cf)
	local srodek = wzor:GetAttribute("Srodek")
	srodek -= srodek.Position * (1 - k)
	table.insert(plan.czesci, {
		wzor = wzor,
		rozmiar = wzor.Size * k,
		cf = if cf then cf * srodek else srodek,
		kolor = kolor,
		kolizja = kolizja,
		promien = promien,
		niewidoczna = niewidoczna,
	})
end

-- drzewo: pień z gałęziami i korona z kilku kanciastych brył (skala od 1, żeby dało się przejść pod liśćmi)
local function drzewo(los)
	local p = nowyPlan("Drzewo", 12)
	local nr = los:NextInteger(1, DRZEWA_RODZAJE)
	local wzor, k = WZORY["Drzewo" .. nr], los:NextNumber(1, if nr > DRZEWA_NISKIE then 1.15 else 1.3)
	p.korona = wzor:GetAttribute("Zasieg") * k
	dodajWzor(p, wzor.Pien, k, odcien(los, wybierz(los, KORA), 0.06), true, wzor:GetAttribute("Promien") * k)
	local liscie = odcien(los, wybierz(los, LISCIE), 0.08)
	dodajWzor(p, wzor.Korona, k, liscie, false, 0)
	return p
end

-- krzak: liście i czasem gałęzie, wszystko bez kolizji
local function krzak(los)
	local p = nowyPlan("Krzak", 3)
	local wzor, k = WZORY["Krzak" .. los:NextInteger(1, KRZAKI_RODZAJE)], los:NextNumber(0.8, 1.3)
	local liscie = odcien(los, wybierz(los, LISCIE), 0.08)
	dodajWzor(p, wzor.Liscie, k, liscie, false, wzor:GetAttribute("Promien") * k)
	if wzor:FindFirstChild("Galezie") then
		dodajWzor(p, wzor.Galezie, k, odcien(los, wybierz(los, KORA), 0.06), false, 0)
	end
	return p
end

-- skała: gotowa bryła z pęknięciami, odłupaniami i drobnymi kamykami, czasem porośnięta mchem
local function skala(los, nr) -- nr = który wzór (nil = losowy)
	local p = nowyPlan("Skala", 3.5)
	local wzor, k = WZORY["Skala" .. (nr or los:NextInteger(1, SKALY_RODZAJE))], los:NextNumber(0.75, 1.25) * SKALY_ROZMIAR
	p.przezKrawedz = true -- duży głaz może leżeć na styku kafelków tej samej wysokości
	dodajWzor(p, wzor.Kamien, k, Color3.new(1, 1, 1), true, wzor:GetAttribute("Promien") * k)
	if los:NextNumber() < MECH_SZANSA then
		local zielen = odcien(los, wybierz(los, LISCIE), 0.08)
		for _, m in wzor:GetChildren() do
			if m.Name == "Mech" then
				dodajWzor(p, m, k, zielen, false, 0)
			end
		end
	end
	return p
end

-- kłoda: zwalony pień, czasem z mchem, albo pniak (koliduje sam pień)
local function kloda(los)
	local p = nowyPlan("Kloda", 3)
	local wzor, k = WZORY["Kloda" .. los:NextInteger(1, KLODY_RODZAJE)], los:NextNumber(0.9, 1.25)
	local zielen = odcien(los, wybierz(los, LISCIE), 0.08)
	for _, c in wzor:GetChildren() do
		if c.Name == "Pien" then
			dodajWzor(p, c, k, odcien(los, c.Color, 0.05), true)
		else
			dodajWzor(p, c, k, if c.Name == "Mech" then zielen else c.Color, false, 0)
		end
	end
	return p
end

-- rodzaje ruin i innych budowli (kamienny krąg, akwedukt, zamek...)
local BUDOWLE = require(script.Parent:WaitForChild("Struktury"))({
	WZORY = WZORY,
	odcien = odcien,
	zasieg = zasieg,
	nowyPlan = nowyPlan,
	dodaj = dodaj,
	dodajWzor = dodajWzor,
	obroc = obroc,
	skala = skala,
	zielen = function(los)
		return odcien(los, wybierz(los, LISCIE), 0.08)
	end,
})

function O.rozmiesc(folder, uklad, los)
	local U, poziom, rampy, wysokosc = uklad.U, uklad.poziom, uklad.rampy or {}, uklad.wysokosc
	local N, S, P = U.N, U.ROZMIAR, U.POCZATEK
	local pole = N * N / 256 -- pole mapy względem mapy 16x16
	local limitCzesci, limitOzdob = math.floor(LIMIT_CZESCI * pole), math.floor(LIMIT_OZDOB * pole)
	local stare = folder:FindFirstChild("Ozdoby")
	if stare then
		stare:Destroy()
	end
	local ozdoby = Instance.new("Folder")
	ozdoby.Name = "Ozdoby"
	local przeszkody = {}

	local function wMapie(i, j)
		return i >= 1 and i <= N and j >= 1 and j <= N
	end
	local function rampa(i, j)
		return rampy[i * 100 + j] ~= nil
	end

	-- 1) płaskie kafelki: odstępy od krawędzi i wagi skupisk
	local marg = {} -- [klucz] = odstępy od krawędzi { -X, +X, -Z, +Z }; rampy go nie mają
	local plaskie = {}
	local zakres = math.max(U.MAX_POZIOM - U.MIN_POZIOM, 1)
	for i = 1, N do
		for j = 1, N do
			if not rampa(i, j) then
				local L, m, obokWzgorza, otwarte = poziom[i][j], {}, false, true
				for n, b in BOKI do
					local i2, j2 = i + b[1], j + b[2]
					local L2 = if wMapie(i2, j2) and not rampa(i2, j2) then poziom[i2][j2] else nil
					local nizej = L2 == nil or L2 < L -- urwisko w dół, rampa albo koniec mapy
					m[n] = if nizej then MARGINES_KLIF else MARGINES
					obokWzgorza = obokWzgorza or (L2 ~= nil and L2 > L and L2 >= 1)
					otwarte = otwarte and L2 == L
				end
				marg[i * 100 + j] = m
				local t = (L - U.MIN_POZIOM) / zakres -- 0 = najgłębsza dolina, 1 = najwyższe wzgórze
				table.insert(plaskie, {
					i = i,
					j = j,
					t = t,
					skaly = 0.1 + (1 - t) + (if otwarte then 0.3 else 0),
					ruiny = 0.05 + 0.6 * (1 - t) + (if otwarte then 0.8 else 0),
				})
			end
		end
	end

	-- 2) wejścia na rampy: krawędź, na której koniec rampy (albo łańcucha ramp) styka się z płaskim kafelkiem
	local wejscia = {} -- [klucz kafelka] = krawędzie wejść, które mogą leżeć blisko tego kafelka
	for k, r in rampy do
		local i, j = k // 100, k % 100
		local di, dj = r[3] or r.di, r[4] or r.dj
		for _, strona in { 1, -1 } do -- przód (wysoki koniec) i tył (niski koniec)
			local i2, j2 = i + strona * di, j + strona * dj
			if wMapie(i2, j2) and not rampa(i2, j2) then
				local sx, sz = P + (i - 0.5 + strona * di / 2) * S, P + (j - 0.5 + strona * dj / 2) * S -- środek krawędzi
				local kr = { sx - math.abs(dj) * S / 2, sx + math.abs(dj) * S / 2, sz - math.abs(di) * S / 2, sz + math.abs(di) * S / 2 }
				for a = i2 - 1, i2 + 1 do
					for b = j2 - 1, j2 + 1 do
						local lista = wejscia[a * 100 + b] or {}
						wejscia[a * 100 + b] = lista
						table.insert(lista, kr)
					end
				end
			end
		end
	end

	-- 3) czy miejsce jest dobre (odstępy jak w próbkowaniu Poissona); zwraca prostokąt zajęty przy ziemi albo nil
	local siatka = {} -- [komórka] = postawione ozdoby
	local liczbaCzesci, liczbaOzdob = 0, 0
	local function pasuje(plan, x, z, grupa)
		if liczbaOzdob >= limitOzdob or liczbaCzesci + #plan.czesci > limitCzesci then
			return nil
		end
		local i, j = math.floor((x - P) / S) + 1, math.floor((z - P) / S) + 1
		local m = wMapie(i, j) and marg[i * 100 + j]
		if not m then
			return nil -- poza mapą albo na rampie
		end
		if not plan.cala then
			zmierz(plan)
		end
		local c, d = plan.cala, plan.dol
		local cala = { x + c[1], x + c[2], z + c[3], z + c[4] }
		local dol = { x + d[1], x + d[2], z + d[3], z + d[4] }
		-- cała w swoim kafelku, z odstępem od krawędzi (nic nie wisi nad urwiskiem ani nad rampą)
		local x0, z0 = P + (i - 1) * S, P + (j - 1) * S
		if plan.przezKrawedz then -- albo na kilku płaskich kafelkach tej samej wysokości; ich środki też są wolne
			local g = MARGINES_KLIF
			for a = math.floor((cala[1] - g - P) / S) + 1, math.floor((cala[2] + g - P) / S) + 1 do
				for b = math.floor((cala[3] - g - P) / S) + 1, math.floor((cala[4] + g - P) / S) + 1 do
					if not wMapie(a, b) or rampa(a, b) or poziom[a][b] ~= poziom[i][j] then
						return nil
					end
					local sa, sb = P + (a - 0.5) * S, P + (b - 0.5) * S
					if odleglosc(dol, { sa, sa, sb, sb }) < CZYSTO_SRODEK then
						return nil
					end
				end
			end
		elseif cala[1] < x0 + m[1] or cala[2] > x0 + S - m[2] or cala[3] < z0 + m[3] or cala[4] > z0 + S - m[4] then
			return nil
		end
		-- przy brzegu mapy stoją skały gór (korona może się o nie oprzeć, pień nie)
		local odBrzegu = U.GORY + PRZERWA
		if dol[1] < P + odBrzegu or dol[3] < P + odBrzegu or dol[2] > P + N * S - odBrzegu or dol[4] > P + N * S - odBrzegu then
			return nil
		end
		-- wolny środek kafelka i wolne wejścia na rampy (pod koroną da się przejść, więc liczy się głównie pień)
		local sx, sz = x0 + S / 2, z0 + S / 2
		local srodek = { sx, sx, sz, sz }
		local odKorony = odleglosc(cala, srodek)
		if plan.korona then
			odKorony = math.max(odKorony, math.sqrt((x - sx) ^ 2 + (z - sz) ^ 2) - plan.korona)
		end
		if odleglosc(dol, srodek) < CZYSTO_SRODEK or odKorony < CZYSTO_KORONA then
			return nil
		end
		for _, kr in wejscia[i * 100 + j] or BRAK do
			if odleglosc(dol, kr) < CZYSTO_RAMPA then
				return nil
			end
		end
		-- odstęp od innych ozdób (kawałki jednych ruin mogą stać bliżej siebie)
		local kx, kz = math.floor((x - P) / KOMORKA), math.floor((z - P) / KOMORKA)
		for a = kx - 1, kx + 1 do
			for b = kz - 1, kz + 1 do
				for _, o in siatka[a * 1000 + b] or BRAK do
					local r = o.odstep + plan.odstep
					if (grupa == nil or o.grupa ~= grupa) and ((o.x - x) ^ 2 + (o.z - z) ^ 2 < r * r or odleglosc(dol, o.dol) < PRZERWA) then
						return nil
					end
				end
			end
		end
		return dol
	end
	-- stawianie ozdoby (jeśli miejsce jest dobre): podstawa dokładnie na wierzchu kafelka
	local function postaw(plan, x, z, grupa)
		local dol = pasuje(plan, x, z, grupa)
		if not dol then
			return false
		end
		local baza = CFrame.new(x, wysokosc(x, z), z)
		local model = Instance.new("Model")
		model.Name = plan.nazwa
		for _, cz in plan.czesci do
			local p = if cz.wzor then cz.wzor:Clone() else Instance.new(cz.klasa)
			if cz.ksztalt then
				p.Shape = cz.ksztalt
			end
			p.Size = cz.rozmiar
			p.CFrame = baza * cz.cf
			p.Color = cz.kolor
			if not cz.wzor then -- wzory mają już swój materiał
				p.Material = cz.material
				p.MaterialVariant = WARIANT[cz.material] or ""
				p.TopSurface = Enum.SurfaceType.Smooth
				p.BottomSurface = Enum.SurfaceType.Smooth
			end
			p.Anchored = true
			p.CanCollide = cz.kolizja
			p.CanQuery = cz.kolizja -- korony i krzaki nie łapią promieni (myszka, kamera)
			p.CanTouch = false
			if cz.niewidoczna then
				p.Name = cz.wzor.Name .. "Kolizja"
				p.Transparency = 1
				p.CastShadow = false
			end
			p.Parent = model
		end
		model.WorldPivot = baza
		if grupa then -- z której budowli jest ten element i jak jest ona obrócona (części są już obrócone)
			model:SetAttribute("Budowla", grupa.nazwa)
			model.WorldPivot = baza * CFrame.Angles(0, grupa.kat, 0)
		end
		model.Parent = ozdoby
		local klucz = math.floor((x - P) / KOMORKA) * 1000 + math.floor((z - P) / KOMORKA)
		siatka[klucz] = siatka[klucz] or {}
		table.insert(siatka[klucz], { x = x, z = z, odstep = plan.odstep, dol = dol, grupa = grupa })
		for _, k in plan.kola do
			table.insert(przeszkody, { x = x + k[1], z = z + k[2], r = k[3] })
		end
		liczbaOzdob += 1
		liczbaCzesci += #plan.czesci
		return true
	end

	-- 4) skupiska: środek na kafelku losowanym z wagą, z dala od środków innych skupisk
	-- (gdy żaden kafelek nie ma wagi, np. mapa bez wzgórz, każdy jest tak samo dobry)
	local srodki = {}
	local function kafelekSkupiska(rodzaj, odstep)
		local suma = 0
		for _, k in plaskie do
			suma += k[rodzaj]
		end
		for _ = 1, 30 do
			local r, wybrany = los:NextNumber(0, suma), nil
			for _, k in plaskie do
				if k[rodzaj] > 0 then
					wybrany = k
					r -= k[rodzaj]
					if r <= 0 then
						break
					end
				end
			end
			wybrany = wybrany or plaskie[los:NextInteger(1, #plaskie)]
			local x, z = P + (wybrany.i - 0.5) * S, P + (wybrany.j - 0.5) * S
			local daleko = true
			for _, s in srodki do
				if (s[1] - x) ^ 2 + (s[2] - z) ^ 2 < odstep * odstep then
					daleko = false
					break
				end
			end
			if daleko then
				table.insert(srodki, { x, z })
				return wybrany
			end
		end
		return nil
	end
	local function punktW(k) -- losowy punkt na kafelku
		return P + (k.i - 1) * S + los:NextNumber(4, S - 4), P + (k.j - 1) * S + los:NextNumber(4, S - 4)
	end
	-- kilka prób postawienia ozdoby w losowym miejscu koła wokół (cx, cz)
	local function sprobuj(plan, cx, cz, promien, proby)
		obroc(plan, los:NextNumber(0, 2 * math.pi))
		for _ = 1, proby do
			local a, o = los:NextNumber(0, 2 * math.pi), promien * math.sqrt(los:NextNumber())
			if postaw(plan, cx + math.cos(a) * o, cz + math.sin(a) * o) then
				return true
			end
		end
		return false
	end

	-- budowla: cała grupa elementów wokół środka kafelka. Rodzaje idą po kolei z potasowanej listy, więc żaden
	-- nie powtarza się, zanim nie staną wszystkie. Najpierw liczymy, ile elementów się zmieści: gdy brakuje więcej niż co
	-- piątego albo brakuje pierwszego (najważniejszego), próbujemy na innym kafelku
	local kolejka = {}
	local function ruiny()
		if #kolejka == 0 then
			kolejka = table.clone(BUDOWLE)
			los:Shuffle(kolejka)
		end
		local kolor = if los:NextNumber() < 0.6 then CEGLA_JASNA else CEGLA_CIEMNA
		local budowla = table.remove(kolejka)
		for _ = 1, 25 do
			local k = kafelekSkupiska("ruiny", 1.8 * S)
			if not k then
				return
			end
			local cx, cz = P + (k.i - 0.5) * S, P + (k.j - 0.5) * S
			local kat = los:NextInteger(0, 3) * math.pi / 2 + los:NextNumber(-0.3, 0.3)
			local cs, sn = math.cos(kat), math.sin(kat)
			local grupa, elementy, dobre = { nazwa = budowla.nazwa, kat = kat }, budowla.buduj(los, kolor), {}
			for n, e in elementy do
				local x, z = cx + e[2] * cs + e[3] * sn, cz - e[2] * sn + e[3] * cs
				if pasuje(obroc(e[1], kat), x, z, grupa) then
					table.insert(dobre, { e[1], x, z })
				elseif n == 1 then
					break
				end
			end
			if #dobre >= 0.8 * #elementy then
				for _, e in dobre do
					postaw(e[1], e[2], e[3], grupa)
				end
				return
			end
			table.remove(srodki) -- ten kafelek zostaje wolny dla innych skupisk
		end
	end

	-- drzewa równomiernie: ułamek z (i, j) rozkłada puste kafelki równo po całej mapie, więc nie ma
	-- ani skupisk drzew, ani dużych pustych miejsc
	local function drzewa()
		local start = los:NextNumber()
		for _, k in plaskie do
			if (start + k.i * 0.7548777 + k.j * 0.5698403) % 1 < DRZEWA_GESTOSC then
				local plan = obroc(drzewo(los), los:NextNumber(0, 2 * math.pi))
				for _ = 1, 60 do
					if postaw(plan, punktW(k)) then
						break
					end
				end
			end
		end
	end

	-- lekka trawa na całej mapie, także na rampach (sam wygląd: bez kolizji i cienia)
	local function trawa()
		local pola = Instance.new("Folder")
		pola.Name = "Trawa"
		local bokPola = S / TRAWA_POLA
		local luz = math.max(bokPola - TRAWA_WZOR, 0) / 2
		for i = 1, N do
			for j = 1, N do
				local r = rampy[i * 100 + j]
				local spad = if r then (r[2] - r[1]) / S else 0
				local gora = if r then Vector3.new(-spad * r[3], 1, -spad * r[4]).Unit else Vector3.yAxis
				local bok = Vector3.zAxis:Cross(gora).Unit * -1
				for a = 1, TRAWA_POLA do
					for b = 1, TRAWA_POLA do
						local x = P + (i - 1) * S + (a - 0.5) * bokPola + los:NextNumber(-luz, luz)
						local z = P + (j - 1) * S + (b - 0.5) * bokPola + los:NextNumber(-luz, luz)
						local wzor = WZORY["Trawa" .. los:NextInteger(1, TRAWA_RODZAJE)]
						local p = wzor:Clone()
						p.CFrame = CFrame.fromMatrix(Vector3.new(x, wysokosc(x, z), z), bok, gora)
							* CFrame.Angles(0, los:NextInteger(0, 3) * math.pi / 2, 0)
							* wzor:GetAttribute("Srodek")
						p.Parent = pola
					end
				end
			end
		end
		pola.Parent = ozdoby
	end

	-- skały: kilka głazów blisko siebie, czasem krzak
	local function skaly()
		local k = kafelekSkupiska("skaly", 1.8 * S)
		if not k then
			return
		end
		local cx, cz = punktW(k)
		local promien = los:NextNumber(28, 42)
		local nr = los:NextInteger(1, SKALY_RODZAJE)
		for k = 1, los:NextInteger(3, 5) do -- co trzeci wzór, więc w jednym skupisku żaden się nie powtarza
			sprobuj(skala(los, (nr + 3 * k) % SKALY_RODZAJE + 1), cx, cz, promien, 60)
		end
		if los:NextNumber() < 0.4 then
			sprobuj(krzak(los), cx, cz, promien + 6, 8)
		end
	end

	-- pojedyncza ozdoba gdziekolwiek
	local function pojedyncza()
		local cx, cz = punktW(plaskie[los:NextInteger(1, #plaskie)])
		if los:NextNumber() < 0.45 then
			sprobuj(skala(los), cx, cz, 30, 40)
		else
			sprobuj(krzak(los), cx, cz, 16, 8)
		end
	end

	if #plaskie > 0 then
		for _ = 1, math.max(1, math.round(RUINY * pole)) do
			ruiny()
		end
		for _ = 1, math.max(1, math.round(5 * pole)) do
			skaly()
		end
		for _ = 1, math.round(22 * pole) do
			pojedyncza()
		end
		for _ = 1, math.round(KLODY * pole) do
			local cx, cz = punktW(plaskie[los:NextInteger(1, #plaskie)])
			sprobuj(kloda(los), cx, cz, 20, 20)
		end
		drzewa()
	end
	trawa()
	ozdoby.Parent = folder
	return przeszkody
end

function O.czyWolne(przeszkody, x, z, promien)
	for _, o in przeszkody do
		local dx, dz, r = x - o.x, z - o.z, promien + o.r
		if dx * dx + dz * dz < r * r then
			return false
		end
	end
	return true
end

return O
