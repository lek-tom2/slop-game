-- Mapa.Gory: ogromne góry dookoła mapy i niewidzialna ściana na jej brzegu.
--   require(Gory)(folder, uklad, los) -> liczba części;  uklad = { U, poziom, rampy, wysokosc }
-- Góry to powierzchnia z dużych trójkątów (jeden trójkąt = dwa kliny) rozpięta na punktach dookoła mapy.
-- Od mapy na zewnątrz idą rzędy punktów:
--   stopa  - tuż przed brzegiem mapy, schowana pod ziemią, więc między trawą a skałą nie ma szpar
--   prog   - szczyt stromej skały (na nią się nie wskoczy)
--   zbocze - mniej więcej połowa góry
--   gran   - na przemian szczyty i przełęcze
-- a za granią stoi drugie, jeszcze wyższe pasmo. Punkty są losowo przesunięte: każda mapa ma inne góry.
-- Kto jakimś cudem wejdzie na skały, zatrzyma się na niewidzialnej ścianie (stoi równo z brzegiem mapy).
local SKALA = Enum.Material.Cobblestone
local WARIANT = "GoryPixel" -- szary pikselowy kamień z MaterialService
local GRUBOSC = 4 -- grubość klinów, w głąb góry
local PROG = { 50, 80 } -- wysokość stromej skały nad ziemią (więcej niż poziom + skok, żeby nie dało się na nią wskoczyć z wyższego kafelka)
local NACHYLENIE = { 0.08, 0.18 } -- o ile skała cofa się na każdy studs wysokości (ok. 85-79 stopni, nie da się wejść)
local PRZELECZ, SZCZYT = { 215, 275 }, { 340, 470 } -- wysokości grani
local TLO_PRZELECZ, TLO_SZCZYT = { 400, 480 }, { 560, 720 } -- wysokości drugiego pasma
local SCIANA_GRUBOSC, SCIANA_WYSOKOSC = 40, 2000

return function(folder, uklad, los)
	local U, wysokosc = uklad.U, uklad.wysokosc
	local N, R, P = U.N, U.ROZMIAR, U.POCZATEK
	local K = P + N * R -- drugi brzeg mapy
	local Y = Vector3.yAxis
	local ile = 0

	-- cały czas wczytane u gracza (góry po drugiej stronie mapy są dalej niż zasięg wczytywania)
	local gory = Instance.new("Model")
	gory.Name = "Gory"
	gory.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local function rnd(zakres)
		return los:NextNumber(zakres[1], zakres[2])
	end
	local function miedzy(a, b, t)
		return a + (b - a) * t
	end

	local function klin(rozmiar, cf, kolor, kolizja)
		local p = Instance.new("WedgePart")
		p.Name = "Gora"
		p.Anchored = true
		p.Size = rozmiar
		p.CFrame = cf
		p.Material = SKALA
		p.MaterialVariant = WARIANT
		p.Color = kolor
		p.CastShadow = false -- cień gór przykryłby pół mapy
		p.CanTouch = false
		p.CanCollide = kolizja
		p.CanQuery = kolizja
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = gory
		ile += 1
	end

	-- trójkąt a, b, c widoczny od strony (b - a) x (c - a): dwa kliny stykające się na wysokości trójkąta
	local function trojkat(a, b, c, jasno, kolizja)
		-- podstawą jest najbardziej poziomy bok, na który spada wysokość: piksele tekstury leżą wtedy najrówniej
		local skos, x, y, z = math.huge, nil, nil, nil
		for _ = 1, 3 do
			local bok = c - b
			local t = (a - b):Dot(bok)
			if t >= 0 and t <= bok:Dot(bok) and math.abs(bok.Unit.Y) < skos then
				skos, x, y, z = math.abs(bok.Unit.Y), a, b, c
			end
			a, b, c = b, c, a
		end
		if not x then
			return -- punkty się pokrywają
		end
		a, b, c = x, y, z
		-- b-c to podstawa, f to spodek wysokości z wierzchołka a
		local dl = (c - b).Magnitude
		local e = (c - b) / dl
		local t = (a - b):Dot(e)
		local f = b + e * t
		local h = (a - f).Magnitude
		if h < 0.05 then
			return -- punkty na jednej prostej
		end
		local u = (a - f) / h
		local n = e:Cross(u)
		local odcien = jasno * los:NextNumber(0.9, 1)
		local kolor = Color3.new(odcien, odcien, odcien)
		if t > 0.05 then
			klin(Vector3.new(GRUBOSC, h, t), CFrame.fromMatrix((a + b) / 2 - n * GRUBOSC / 2, -n, u, e), kolor, kolizja)
		end
		if dl - t > 0.05 then
			klin(Vector3.new(GRUBOSC, h, dl - t), CFrame.fromMatrix((a + c) / 2 - n * GRUBOSC / 2, n, u, -e), kolor, kolizja)
		end
	end
	local function czworokat(a, b, c, d, jasno, kolizja) -- a, b na dole, c nad a, d nad b
		if (a - d).Magnitude < (b - c).Magnitude then
			trojkat(a, b, d, jasno, kolizja)
			trojkat(a, d, c, jasno, kolizja)
		else
			trojkat(a, b, c, jasno, kolizja)
			trojkat(b, d, c, jasno, kolizja)
		end
	end
	local function pas(dol, gora, jasno, kolizja) -- pas skał między dwoma rzędami punktów
		for k = 1, #dol do
			local m = k % #dol + 1
			czworokat(dol[k], dol[m], gora[k], gora[m], jasno, kolizja)
		end
	end

	-- boki mapy po kolei dookoła: początek, kierunek wzdłuż brzegu i na zewnątrz
	local X, Z = Vector3.xAxis, Vector3.zAxis
	local BOKI = {
		{ rog = Vector3.new(P, 0, P), wzdluz = X, zewn = -Z },
		{ rog = Vector3.new(K, 0, P), wzdluz = Z, zewn = X },
		{ rog = Vector3.new(K, 0, K), wzdluz = -X, zewn = Z },
		{ rog = Vector3.new(P, 0, K), wzdluz = -Z, zewn = -X },
	}
	-- kolumny punktów dookoła mapy: w rogach wachlarz pod kątami katy, na bokach co "co" kafelków
	local function obwod(co, katy)
		local lista = {}
		for b, bok in BOKI do
			local poprzedni = BOKI[(b - 2) % 4 + 1].zewn
			for _, stopnie in katy do
				local cs, sn = math.cos(math.rad(stopnie)), math.sin(math.rad(stopnie))
				local kier = (poprzedni * cs + bok.zewn * sn) / math.sqrt(math.max(cs, sn))
				table.insert(lista, { punkt = bok.rog, kier = kier, wzdluz = Vector3.zero, bok = bok, poprzedni = poprzedni })
			end
			for m = co, N - co, co do
				table.insert(lista, { punkt = bok.rog + bok.wzdluz * m * R, kier = bok.zewn, wzdluz = bok.wzdluz, bok = bok })
			end
		end
		return lista
	end
	local function punkt(kol, odl, y, bokiem) -- punkt w odległości odl od brzegu mapy
		local p = kol.punkt + kol.kier * odl + kol.wzdluz * los:NextNumber(-bokiem, bokiem)
		return Vector3.new(p.X, y, p.Z)
	end
	-- wysokości grani: na przemian szczyt i przełęcz co 1-3 kolumny, pomiędzy nimi po prostej
	local function gran(n, przelecz, szczyt)
		local wezly, k = {}, 1
		while k <= n do
			table.insert(wezly, { k, rnd(if #wezly % 2 == 0 then szczyt else przelecz) })
			k += los:NextInteger(1, 3)
		end
		if #wezly % 2 == 1 then
			table.remove(wezly) -- za ostatnią przełęczą znowu jest pierwszy szczyt
		end
		table.insert(wezly, { n + 1, wezly[1][2] })
		local h = {}
		for w = 1, #wezly - 1 do
			local a, b = wezly[w], wezly[w + 1]
			for i = a[1], b[1] - 1 do
				h[i] = miedzy(a[2], b[2], (i - a[1]) / (b[1] - a[1]))
			end
		end
		return h
	end

	-- 1) stroma skała tuż przy brzegu: idzie za wysokością skrajnych kafelków
	local stopy, progi = {}, {}
	local function skala(p, zewn, ziemia)
		local stopa = p - zewn * los:NextNumber(3.5, U.GORY)
		local h = rnd(PROG)
		local prog = stopa + zewn * h * rnd(NACHYLENIE)
		table.insert(stopy, Vector3.new(stopa.X, ziemia - 3, stopa.Z))
		table.insert(progi, Vector3.new(prog.X, ziemia + h, prog.Z))
	end
	local kolumny = obwod(1, { 0, 45, 90 })
	for _, kol in kolumny do
		local bok, p = kol.bok, kol.punkt
		if kol.poprzedni then -- róg: jedna skała dla całego wachlarza
			if kol.kier == kol.poprzedni then
				local r = p - (kol.poprzedni + bok.zewn) * 5
				skala(p, kol.poprzedni + bok.zewn, wysokosc(r.X, r.Z))
			end
			kol.od, kol.do_ = #stopy, #stopy
			continue
		end
		local function ziemia(s) -- wysokość ziemi przy brzegu, s studsów za granicą kafelków
			local q = p + bok.wzdluz * s - bok.zewn * 5
			return wysokosc(q.X, q.Z)
		end
		local przed, za = ziemia(-0.01), ziemia(0.01)
		kol.od = #stopy + 1
		if math.abs(przed - za) < 1 then
			local rowno = math.abs(ziemia(-16) - przed) < 0.1 and math.abs(ziemia(16) - za) < 0.1
			skala(p + bok.wzdluz * (if rowno then los:NextNumber(-15, 15) else 0), bok.zewn, przed)
		elseif przed > za then -- uskok: obie skały stoją w bloku wyższego kafelka, między nimi pionowa ściana
			skala(p - bok.wzdluz * 2, bok.zewn, przed)
			skala(p - bok.wzdluz, bok.zewn, za)
		else
			skala(p + bok.wzdluz, bok.zewn, przed)
			skala(p + bok.wzdluz * 2, bok.zewn, za)
		end
		kol.do_ = #stopy
	end
	pas(stopy, progi, 0.95, true)

	-- 2) zbocza i grań
	local zbocze, szczyty = {}, {}
	local h = gran(#kolumny, PRZELECZ, SZCZYT)
	for k, kol in kolumny do
		local dol = progi[kol.od].Y
		for q = kol.od, kol.do_ do
			dol = math.max(dol, progi[q].Y)
		end
		local gora = math.max(h[k], dol + 100)
		local t = math.clamp((gora - PRZELECZ[1]) / (SZCZYT[2] - PRZELECZ[1]), 0, 1) -- 0 = przełęcz, 1 = szczyt
		table.insert(zbocze, punkt(kol, miedzy(115, 75, t) + los:NextNumber(-12, 12), miedzy(dol, gora, los:NextNumber(0.34, 0.5)), 15))
		table.insert(szczyty, punkt(kol, miedzy(170, 210, t) + los:NextNumber(-18, 18), gora, 18))
	end
	for k, kol in kolumny do
		local m = k % #kolumny + 1
		local kol2 = kolumny[m]
		for q = kol.od, kol.do_ - 1 do
			trojkat(progi[q], progi[q + 1], zbocze[k], 0.95, true)
		end
		if kol.do_ == kol2.od then
			trojkat(progi[kol.do_], zbocze[m], zbocze[k], 0.95, true)
		else
			czworokat(progi[kol.do_], progi[kol2.od], zbocze[k], zbocze[m], 0.95, true)
		end
	end
	pas(zbocze, szczyty, 0.95, true)

	-- 3) drugie, wyższe pasmo w tle (jego dół zasłania pierwsze, więc jest bez kolizji)
	local tlo = obwod(2, { 0, 30, 60, 90 })
	local tlo1, tlo2, tlo3 = {}, {}, {}
	h = gran(#tlo, TLO_PRZELECZ, TLO_SZCZYT)
	for k, kol in tlo do
		table.insert(tlo1, punkt(kol, los:NextNumber(280, 310), 150, 20))
		table.insert(tlo2, punkt(kol, los:NextNumber(350, 390), miedzy(150, h[k], los:NextNumber(0.42, 0.6)), 30))
		table.insert(tlo3, punkt(kol, los:NextNumber(440, 500), h[k], 30))
	end
	pas(tlo1, tlo2, 0.9, false)
	pas(tlo2, tlo3, 0.9, false)

	-- 4) niewidzialna ściana równo z brzegiem mapy
	for _, bok in BOKI do
		local srodek = bok.rog + bok.wzdluz * (K - P) / 2 + bok.zewn * SCIANA_GRUBOSC / 2
		local p = Instance.new("Part")
		p.Name = "NiewidzialnaSciana"
		p.Anchored = true
		p.Size = Vector3.new(K - P + 2 * SCIANA_GRUBOSC, SCIANA_WYSOKOSC, SCIANA_GRUBOSC)
		p.CFrame = CFrame.fromMatrix(srodek + Y * (U.DNO + SCIANA_WYSOKOSC / 2), bok.wzdluz, Y)
		p.Transparency = 1
		p.CastShadow = false
		p.CanTouch = false
		p.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 100) -- śliska, nikt się na niej nie zatrzyma w powietrzu
		p.Parent = gory
		ile += 1
	end

	gory.Parent = folder
	return ile
end
