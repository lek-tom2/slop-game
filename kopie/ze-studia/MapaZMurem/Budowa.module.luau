-- Mapa.Budowa: stawia teren z gotowego układu kafelków (poziom + rampy).
-- Równe kafelki tego samego poziomu łączą się w duże prostokąty: skalna kolumna od dna
-- i warstwa trawy na wierzchu. Kafelki-rampy leżące na jednej pochylni
-- (rampy obok siebie i oba kafelki długiej rampy) łączą się w jedną rampę: kolumna, klin i trawa.
-- Na końcu dookoła mapy (tuż za jej brzegiem) staje wielki kamienny mur.
--   require(Budowa)(folder, uklad) -> liczba części;  uklad = { U, poziom, rampy, wysokosc }
-- pikselowe tekstury to MaterialVarianty w MaterialService (TrawaPixel, KamienPixel, MurPixel);
-- kolor tekstury jest w obrazku, więc kolor części tylko ją lekko przyciemnia
local TRAWA = Enum.Material.Grass
local KAMIEN = Enum.Material.Rock -- ściany kafelków i ramp
local KOLOR_KAMIENIA = Color3.new(1, 1, 1)
local MUR = Enum.Material.Cobblestone -- mur na krańcach mapy
local KOLOR_MURU = Color3.new(1, 1, 1)
local WARIANT = { [TRAWA] = "TrawaPixel", [KAMIEN] = "KamienPixel", [MUR] = "MurPixel" }
local MUR_NAD = 80 -- o tyle mur wystaje ponad najwyższy poziom terenu
local MUR_GRUBOSC = 24
local ZAB, ZAB_CO, ZAB_WYS = 24, 48, 16 -- zęby na szczycie muru: szerokość, co ile, wysokość
local MAKS_BOK = 2000 -- bok części w Robloxie może mieć najwyżej 2048 studsów

return function(folder, uklad)
	local U, poziom, rampy = uklad.U, uklad.poziom, uklad.rampy
	local N, R, G, P, DNO = U.N, U.ROZMIAR, U.GRUBOSC_TRAWY, U.POCZATEK, U.DNO
	local MAKS = math.max(1, math.floor(MAKS_BOK / R)) -- najwięcej kafelków w prostokącie wzdłuż jednej osi
	local ile = 0

	local function czesc(klasa, nazwa, rozmiar, cf, material, kolor)
		local p = Instance.new(klasa)
		p.Name = nazwa
		p.Anchored = true
		p.Size = rozmiar
		p.CFrame = cf
		p.Material = material
		p.MaterialVariant = WARIANT[material]
		p.Color = kolor
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = folder
		ile += 1
	end
	local function trawa(p) -- odcień szarości: im wyższy poziom, tym jaśniejsza trawa
		local t = math.clamp((p - U.MIN_POZIOM) / math.max(U.MAX_POZIOM - U.MIN_POZIOM, 1), 0, 1)
		local j = 0.78 + 0.22 * t
		return Color3.new(j, j, j)
	end
	local function kolumna(cx, cz, sx, sz, gora) -- skalny słup od dna do wysokości gora
		if gora - DNO > 0.01 then
			czesc("Part", "Kolumna", Vector3.new(sx, gora - DNO, sz), CFrame.new(cx, (gora + DNO) / 2, cz), KAMIEN, KOLOR_KAMIENIA)
		end
	end

	-- 1) klucz kafelka: sąsiednie kafelki o tym samym kluczu stają się jedną częścią
	local klucz, wierzch, rampa = {}, {}, {}
	for i = 1, N do
		for j = 1, N do
			local k = i * 100 + j
			local r = rampy[k]
			if r and r[2] ~= r[1] then
				local n, w, di, dj = r[1], r[2], r[3], r[4]
				if w < n then
					n, w, di, dj = w, n, -di, -dj -- odwrotnie zapisana rampa: rośnie w drugą stronę
				end
				rampa[k] = { n, w, di, dj }
				-- wysokość pochylni przedłużonej do brzegu mapy; ta sama = kafelki leżą na jednej pochylni
				local s = if di ~= 0 then i else j
				local zwrot = di + dj
				klucz[k] = table.concat({ "r", di, dj, w - n, n - zwrot * (w - n) * (s - (zwrot + 1) / 2) }, " ")
			else
				wierzch[k] = if r then r[1] else poziom[i][j] * U.KROK -- płaska "rampa" to zwykły kafelek
				klucz[k] = "p" .. wierzch[k]
			end
		end
	end

	-- 2) jeden prostokąt kafelków (w x h od rogu i, j): płaski albo z jedną wspólną pochylnią
	local function zbuduj(i, j, w, h)
		local sx, sz = w * R, h * R
		local cx, cz = P + (i - 1) * R + sx / 2, P + (j - 1) * R + sz / 2
		local r = rampa[i * 100 + j]
		if not r then
			local gora = wierzch[i * 100 + j]
			kolumna(cx, cz, sx, sz, gora - G)
			czesc("Part", "Wierzch", Vector3.new(sx, G, sz), CFrame.new(cx, gora - G / 2, cz), TRAWA, trawa(gora / U.KROK))
			return
		end
		local nisko, wysoko = math.huge, -math.huge -- najniższy i najwyższy brzeg całej pochylni
		for a = i, i + w - 1 do
			for b = j, j + h - 1 do
				nisko = math.min(nisko, rampa[a * 100 + b][1])
				wysoko = math.max(wysoko, rampa[a * 100 + b][2])
			end
		end
		local dh = wysoko - nisko
		local dlug, szer = sx, sz -- długość wzdłuż rampy i szerokość w poprzek
		if r[3] == 0 then
			dlug, szer = sz, sx
		end
		kolumna(cx, cz, sx, sz, nisko)
		local c = Vector3.new(cx, nisko + dh / 2, cz)
		local klin = CFrame.lookAt(c, c - Vector3.new(r[3], 0, r[4])) -- wysoki koniec klina (+Z) tam, gdzie rampa rośnie
		czesc("WedgePart", "Rampa", Vector3.new(szer, dh, dlug), klin, KAMIEN, KOLOR_KAMIENIA)
		-- pochylnia przechodzi przez środek klina; obrócona ramka ma oś Y prostopadłą do pochylni.
		-- Trawa jest o 0.1 szersza od klina i wystaje 0.05 nad pochylnię, żeby nic nie migotało.
		local pochylnia = klin * CFrame.Angles(-math.atan2(dh, dlug), 0, 0)
		local dl = math.sqrt(dlug * dlug + dh * dh)
		czesc("Part", "RampaWierzch", Vector3.new(szer + 0.1, G, dl), pochylnia * CFrame.new(0, 0.05 - G / 2, 0), TRAWA, trawa(nisko / U.KROK))
	end

	-- 3) zachłannie łączymy kafelki w prostokąty: od pierwszego wolnego kafelka rośniemy wzdłuż X,
	-- potem Z (albo odwrotnie) i bierzemy większy z dwóch prostokątów
	local zajete = {}
	local function wolny(i, j, k)
		return i <= N and j <= N and not zajete[i * 100 + j] and klucz[i * 100 + j] == k
	end
	local function rosnij(i, j, najpierwZ)
		local k, w, h = klucz[i * 100 + j], 1, 1
		local function dalejX() -- cała następna kolumna kafelków pasuje
			if w >= MAKS then
				return false
			end
			for b = 0, h - 1 do
				if not wolny(i + w, j + b, k) then
					return false
				end
			end
			return true
		end
		local function dalejZ() -- cały następny rząd kafelków pasuje
			if h >= MAKS then
				return false
			end
			for a = 0, w - 1 do
				if not wolny(i + a, j + h, k) then
					return false
				end
			end
			return true
		end
		if najpierwZ then
			while dalejZ() do
				h += 1
			end
		end
		while dalejX() do
			w += 1
		end
		while dalejZ() do
			h += 1
		end
		return w, h
	end
	for j = 1, N do
		for i = 1, N do
			if not zajete[i * 100 + j] then
				local w, h = rosnij(i, j, false)
				local w2, h2 = rosnij(i, j, true)
				if w2 * h2 > w * h then
					w, h = w2, h2
				end
				for a = i, i + w - 1 do
					for b = j, j + h - 1 do
						zajete[a * 100 + b] = true
					end
				end
				zbuduj(i, j, w, h)
			end
		end
	end

	-- 4) mur dookoła mapy: stoi w całości za brzegiem, więc nie zabiera miejsca na kafelkach
	local bok = N * R
	local srodek = P + bok / 2
	local gora = U.MAX_POZIOM * U.KROK + MUR_NAD
	local wys = gora - DNO
	local odl = bok / 2 + MUR_GRUBOSC / 2 -- od środka mapy do środka muru
	for k = 0, 3 do
		-- ściany 0 i 2 obejmują rogi, 1 i 3 wchodzą między nie (nic się nie nakłada)
		local dl = if k % 2 == 0 then bok + 2 * MUR_GRUBOSC else bok
		local ramka = CFrame.new(srodek, 0, srodek) * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(0, 0, odl)
		czesc("Part", "Mur", Vector3.new(dl, wys, MUR_GRUBOSC), ramka * CFrame.new(0, DNO + wys / 2, 0), MUR, KOLOR_MURU)
		local ileZebow = math.floor((bok - ZAB) / ZAB_CO) + 1
		for n = 1, ileZebow do
			local x = (n - (ileZebow + 1) / 2) * ZAB_CO
			czesc("Part", "MurZab", Vector3.new(ZAB, ZAB_WYS, MUR_GRUBOSC), ramka * CFrame.new(x, gora + ZAB_WYS / 2, 0), MUR, KOLOR_MURU)
		end
	end
	return ile
end
