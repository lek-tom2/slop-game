-- StarterPlayerScripts.MobyAnimacje: porusza kończynami szkieletów i mumii (kości bryły), tylko u gracza.
-- Zielony slime tak samo, tylko zamiast chodzić skacze: jego pozy liczy ReplicatedStorage.SlimeHop.
-- Serwer (SSS.Moby) przesuwa jedną część na moba i zwiększa atrybut "Rzut", gdy zaczyna rzut.
-- Ciosy z bliska nie mają animacji (zasada Tomka: ranią od razu).
-- Chód: wszystkie moby jednego rodzaju są w tej samej chwili kroku (życzenie Tomka); ataki i rzut każdy ma swoje.
-- Stojący mob ma pozę z początku ataku.
-- W pełnej mgle (FOG_DEPTH studsów przed FogHideFrom, liczone od gracza jak w StarterPlayerScripts.Fog) kończyny stoją: moba i tak nie widać.
local RunService = game:GetService("RunService")
local RUCH = table.clone(require(game:GetService("ReplicatedStorage"):WaitForChild("RuchMobow")))
local SlimeHop = require(game:GetService("ReplicatedStorage"):WaitForChild("SlimeHop"))
RUCH.Kulak = SlimeHop
local MobMoves = require(game:GetService("ReplicatedStorage"):WaitForChild("MobMoves")) -- spider, ghost and mimics
local folder = workspace:WaitForChild("Moby")

local SKALA = 0.17 -- studsów na piksel modelu (razy atrybut "Scale" wzoru z SSS.Moby, czyli MOB_SCALE)
local MOB_TEMPLATES = game:GetService("ReplicatedStorage"):WaitForChild("MobyWzory")
-- studsów na pełny cykl chodu przy "Scale" 1; cykli na sekundę = prędkość rodzaju (atrybut "Predkosc" wzoru) / te studsy razy "Scale"
local KROK = { Szkielet = 5.5, Mumia = 3.2, Wojownik = 6, Kulak = SlimeHop.STEP }
local TEMPO = { Szkielet = 0, Mumia = 0, Wojownik = 0, Kulak = 0 }
local FAZA = { Szkielet = 0, Mumia = 0, Wojownik = 0, Kulak = 0 } -- wspólna chwila kroku (0-1)
for kind, moves in MobMoves do
	RUCH[kind], KROK[kind], TEMPO[kind], FAZA[kind] = moves, moves.step, 0, 0
end
local RZUT_TEMPO = 1 -- ile razy szybciej idzie rzut (atrybut "RzutTempo" wzoru szkieleta)
local function ustawTempo(wzor)
	if KROK[wzor.Name] then
		TEMPO[wzor.Name] = (wzor:GetAttribute("Predkosc") or 0) / (KROK[wzor.Name] * (wzor:GetAttribute("Scale") or 1))
		RZUT_TEMPO = wzor:GetAttribute("RzutTempo") or RZUT_TEMPO
	end
end
local function nowyWzor(wzor)
	ustawTempo(wzor)
	wzor.AttributeChanged:Connect(function() -- panel balansu
		ustawTempo(wzor)
	end)
end
MOB_TEMPLATES.ChildAdded:Connect(nowyWzor)
for _, wzor in MOB_TEMPLATES:GetChildren() do
	nowyWzor(wzor)
end
local CO_KLATKE = 45 -- do tylu studsów od kamery kończyny ruszają się co klatkę, dalej co 2., a za RZADKO co 4.
local RZADKO = 100
local MapConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("MapConfig"))
local FOG_DEPTH = MapConfig.HIDE_FROM - MapConfig.FOG_FULL -- studsów przed FogHideFrom mgła jest już pełna (tak samo w MobyWidok)
local PRZEJSCIE = 0.12 -- sekund z chodu do ataku
local RZUT_STOI = 1.1 -- po tylu sekundach rzutu szkielet rusza (tyle samo co stoi w SSS.Moby), kość odrasta w marszu
local RZUT_ZEJSCIE = 0.25 -- sekund z rzutu do chodu

-- ruch ---------------------------------------------------------------------------------------------------
-- klucze jednego członu: { t, x, y, z }, między nimi gładka krzywa bez przestrzelenia (w ekstremach zwalnia do zera)
local function nachylenie(k, petla, i, c)
	local n = #k
	if not petla and (i == 1 or i == n) then
		return 0
	end
	local p, q = (i - 2) % n + 1, i % n + 1
	local t = k[i][1]
	local a = (k[i][c] - k[p][c]) / (t - k[p][1] + (if i == 1 then 1 else 0))
	local b = (k[q][c] - k[i][c]) / (k[q][1] - t + (if i == n then 1 else 0))
	return if a * b <= 0 then 0 else 2 * a * b / (a + b)
end

local function wartosc(k, petla, t)
	if not k then
		return Vector3.zero
	end
	local n = #k
	local i = n
	while i >= 1 and k[i][1] > t do
		i -= 1
	end
	if n == 1 or (not petla and (i == 0 or i == n)) then
		local w = k[math.max(i, 1)]
		return Vector3.new(w[2], w[3], w[4])
	end
	local a, b = (i - 1) % n + 1, i % n + 1
	local ta, tb = k[a][1] - (if i == 0 then 1 else 0), k[b][1] + (if i == n then 1 else 0)
	local h = tb - ta
	local u = (t - ta) / h
	local u2, u3 = u * u, u * u * u
	local w = {}
	for c = 2, 4 do
		w[c] = (2 * u3 - 3 * u2 + 1) * k[a][c]
			+ (u3 - 2 * u2 + u) * h * nachylenie(k, petla, a, c)
			+ (3 * u2 - 2 * u3) * k[b][c]
			+ (u3 - u2) * h * nachylenie(k, petla, b, c)
	end
	return Vector3.new(w[2], w[3], w[4])
end

-- zapisany tor członu (np. wyrwane żebro): klatki { x, y, z, obrót x, y, z }; skok ponad 15 px to przeniesienie
local function zToru(k, skala, t)
	local n = #k - 1
	local x = t * n
	local i = math.min(n - 1, math.floor(x))
	local a, b = k[i + 1], k[i + 2]
	local function cf(q)
		return CFrame.new(q[1], q[2], q[3]) * CFrame.fromOrientation(math.rad(q[4]), math.rad(q[5]), math.rad(q[6]))
	end
	local ca, cb = cf(a), cf(b)
	local w = if (cb.Position - ca.Position).Magnitude > 15 then ca else ca:Lerp(cb, x - i)
	return w.Rotation + w.Position * skala
end

-- ułożenie wszystkich kości w chwili t (0-1): [0] = biodra (przesunięcie), dalej obrót każdego członu w jego stawie
local function poza(d, skala: number, ruch: string, t: number)
	local r = d.ruchy[ruch]
	if r.pose then -- slime i MobMoves: poza z funkcji, w studsach przy "Scale" 1 (slime bez bioder, bo te stoją)
		local bones = r.pose(t)
		for nr, c in bones do
			bones[nr] = c.Rotation + c.Position * (skala / SKALA)
		end
		return bones
	end
	t = if r.petla then t % 1 else math.clamp(t, 0, 1)
	local n = #r.dy
	local x = (if r.petla then t else math.min(t, 1 - 1 / n)) * n
	local i = math.floor(x)
	local dy = r.dy[i % n + 1] * (1 - (x - i)) + r.dy[(i + 1) % n + 1] * (x - i)
	local o = { [0] = CFrame.new((wartosc(r.klucze.biodra, r.petla, t) + Vector3.new(0, dy, 0)) * skala) }
	for nr, c in d.czlony do
		local tor = r.tory and r.tory[c[1]]
		if tor then
			o[nr] = zToru(tor, skala, t)
			continue
		end
		local k = wartosc(r.klucze[c[1]], r.petla, t)
		o[nr] = CFrame.fromOrientation(math.rad(k.X), math.rad(k.Y), math.rad(k.Z))
	end
	return o
end

-- w danych liczba n w torze znaczy: poprzednia klatka jeszcze n razy
for _, d in RUCH do
	for _, r in d.ruchy do
		for nazwa, k in r.tory or {} do
			local pelny = {}
			for _, q in k do
				if typeof(q) == "number" then
					for _ = 1, q do
						table.insert(pelny, pelny[#pelny])
					end
				else
					table.insert(pelny, q)
				end
			end
			r.tory[nazwa] = pelny
		end
	end
end

-- gotowe klatki wszystkich ruchów, żeby w grze tylko przepisywać
local KLATKI = {}
local function policzKlatki(nazwa, wzorScale)
	local d, w = RUCH[nazwa], {}
	local scale = SKALA * wzorScale
	for ruch, r in d.ruchy do
		local ile = r.frames or if r.petla then 32 else math.ceil(r.czas * 40)
		local k = table.create(ile)
		for i = 1, ile do
			local t = if r.petla then (i - 1) / ile else (i - 1) / (ile - 1)
			k[i] = poza(d, scale, ruch, t)
			if r.puszcza and t >= r.puszcza and t < 0.64 then
				-- żebro leci już jako osobny pocisk: w szkielecie chowa się, aż zacznie odrastać
				local schowane = poza(d, scale, ruch, 0.64)
				for nr, c in d.czlony do
					if string.sub(c[1], 1, 5) == "zebro" then
						k[i][nr] = schowane[nr]
					end
				end
			end
		end
		w[ruch] = { czas = r.czas, ile = ile, klatki = k }
	end
	KLATKI[nazwa] = { scale = wzorScale, ruchy = w }
end
for nazwa in RUCH do
	policzKlatki(nazwa, MOB_TEMPLATES:WaitForChild(nazwa):GetAttribute("Scale") or 1)
end

local moby = {} -- [MeshPart] = stan
local function dodaj(mob)
	if not KLATKI[mob.Name] or moby[mob] then
		return
	end
	local scale = mob:GetAttribute("Scale") or 1
	if KLATKI[mob.Name].scale ~= scale then
		policzKlatki(mob.Name, scale) -- panel balansu zmienił rozmiar tego rodzaju
	end
	local ruchy = KLATKI[mob.Name].ruchy
	local s = { ruchy = ruchy, czlony = RUCH[mob.Name].czlony, poz = mob.Position, v = 0, waga = 0, zalegly = 0, nr = math.random(0, 3) }
	moby[mob] = s
	for atrybut, ruch in { Rzut = "rzut" } do
		if ruchy[ruch] then
			mob:GetAttributeChangedSignal(atrybut):Connect(function()
				s.atak, s.czas = ruchy[ruch], 0
				if ruch == "rzut" then
					s.kosc = 0 -- czas od początku rzutu: żebro ma własny zegar
				end
			end)
		end
	end
end
folder.ChildAdded:Connect(dodaj)
folder.ChildRemoved:Connect(function(mob)
	moby[mob] = nil
end)
for _, mob in folder:GetChildren() do
	dodaj(mob)
end

local function znajdzKosci(mob, czlony)
	local o = { [0] = mob:FindFirstChild("biodra") }
	if not o[0] then
		return nil
	end
	for nr, c in czlony do
		o[nr] = mob:FindFirstChild(c[1], true)
		if not o[nr] then
			return nil -- jeszcze się wczytuje
		end
	end
	return o
end

local klatka = 0
RunService.PreRender:Connect(function(dt)
	if workspace:GetAttribute("MobyPauza") then
		return
	end
	klatka += 1
	for nazwa, f in FAZA do
		FAZA[nazwa] = (f + dt * TEMPO[nazwa]) % 1
	end
	local kam = workspace.CurrentCamera.CFrame
	local focus = workspace.CurrentCamera.Focus.Position -- mgłę liczy się od gracza
	local stillFrom = (workspace:GetAttribute("FogHideFrom") or math.huge) - FOG_DEPTH
	for mob, s in moby do
		local poz = mob.Position
		s.zalegly = s.zalegly + dt
		local v = poz - kam.Position
		local daleko = v.Magnitude
		if daleko > CO_KLATKE and (klatka + s.nr) % (if daleko > RZADKO then 4 else 2) ~= 0 then
			continue
		end
		local d = s.zalegly
		s.zalegly = 0
		local droga = ((poz - s.poz) * Vector3.new(1, 0, 1)).Magnitude
		if mob:GetAttribute("Wychodzi") then
			droga = 0 -- wychodzi z ziemi (MobyWidok): przesuw w bok to nie chód
		end
		s.poz = poz
		s.v += (droga / d - s.v) * math.min(1, d * 6)
		s.waga = math.clamp(s.waga + (if s.v > 1.5 then d else -d) * 6, 0, 1)
		if s.atak then
			s.czas += d * RZUT_TEMPO
			if s.atak == s.ruchy.rzut then
				if s.czas >= RZUT_STOI + RZUT_ZEJSCIE then
					s.atak, s.waga = nil, 1
				end
			elseif s.czas >= s.atak.czas then
				s.atak, s.waga = nil, 0
			end
		end
		if s.kosc then
			s.kosc += d * RZUT_TEMPO
			if s.kosc >= s.ruchy.rzut.czas then
				s.kosc = nil
			end
		end
		if daleko > 20 and v:Dot(kam.LookVector) < daleko * 0.3 then
			continue -- poza ekranem
		end
		if (poz - focus).Magnitude >= stillFrom then
			continue -- w pełnej mgle albo schowany za nią (MobyWidok): kończyny stoją, jak stały
		end
		local kosci = s.kosci
		if not kosci then
			kosci = znajdzKosci(mob, s.czlony)
			s.kosci = kosci
			if not kosci then
				continue
			end
		end
		local chod = s.ruchy.chod
		local a = chod.klatki[math.floor(FAZA[mob.Name] * chod.ile) % chod.ile + 1]
		local b, u -- poza docelowa i jej udział
		if s.atak then
			b = s.atak.klatki[math.min(s.atak.ile, math.floor(s.czas / s.atak.czas * (s.atak.ile - 1) + 0.5) + 1)]
			u = math.max(1 - s.waga, math.min(1, s.czas / PRZEJSCIE))
			if s.atak == s.ruchy.rzut and s.czas > RZUT_STOI then
				u = 1 - (s.czas - RZUT_STOI) / RZUT_ZEJSCIE
			end
		else
			b = s.ruchy.atak.klatki[1]
			u = 1 - s.waga
		end
		if u <= 0 then
			b, u = nil, 0
		elseif u >= 1 then
			a, u = nil, 1 -- sama poza b: faza chodu nie ma znaczenia
		end
		if s.kosc == nil and a == s.bylA and b == s.bylB and u == s.bylU then
			continue -- ta sama poza co ostatnio: kości już tak stoją
		end
		s.bylA, s.bylB, s.bylU = a, b, u
		if s.kosc then
			s.bylU = nil -- żebro ma własny zegar, po nim trzeba ustawić wszystko od nowa
		end
		for nr, c in a or b do
			kosci[nr].Transform = if a and b then c:Lerp(b[nr], u) else c
		end
		if s.kosc then -- żebro odrasta do końca także w marszu i przy ciosie
			local r = s.ruchy.rzut
			local z = r.klatki[math.min(r.ile, math.floor(s.kosc / r.czas * (r.ile - 1) + 0.5) + 1)]
			for nr, c in s.czlony do
				if string.sub(c[1], 1, 5) == "zebro" then
					kosci[nr].Transform = z[nr]
				end
			end
		end
	end
end)
