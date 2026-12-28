-- StarterPlayerScripts.MobyWidok: rysuje moby u gracza.
-- Serwer (SSS.Moby) trzyma moby tylko u siebie i 20 razy na sekundę wysyła skrót ich ruchu
-- (ReplicatedStorage.MobyRuch: 10 bajtów na moba, tylko te, które się ruszyły). Tutaj każdy mob to własna
-- kopia bryły z ReplicatedStorage.MobyWzory w workspace.Moby, płynnie przesuwana między pakietami
-- (rysowana OPOZNIENIE sekund za serwerem). Błysk przy trafieniu, rzut i znikanie przychodzą przez MobyZdarzenia.
-- MobyAnimacje rusza kończynami tych kopii jak wcześniej (nazwa = rodzaj, atrybut "Rzut").
-- Golem to tutaj tylko niewidoczna bryła: model i animacje dokłada do niej GolemView (i chowa model razem z bryłą).
-- Nowy i przeniesiony bliżej gracza mob wychodzi z ziemi (bit 64 w bajcie rodzaju): wysuwa się, trzęsie i kurzy;
-- liczby są w ReplicatedStorage.MobyWychodzenie. Przesunięcie dostaje główna część, więc to, co za nią jedzie, też;
-- póki mob wychodzi, kopia ma atrybut Wychodzi (MobyAnimacje i GolemView nie biorą wtedy przesuwu w bok za chód).
-- Mgła (StarterPlayerScripts.Fog): dalej niż MapConfig.MOBS_FROM od gracza, czyli kafelek za pełną mgłą, kopia jest
-- schowana (LocalTransparencyModifier) i stoi, ale zostaje w workspace.Moby, a na serwerze mob żyje dalej; gdy gracz
-- wróci, znów ją widać. Bliżej, ale już w pełnej mgle, przesuwa się co FOG_STEP klatek. Bez mgły nic się nie chowa.
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local RUCH = RS:WaitForChild("MobyRuch")
local ZDARZENIA = RS:WaitForChild("MobyZdarzenia")
local wzoryFolder = RS:WaitForChild("MobyWzory")
local W = require(RS:WaitForChild("MobyWychodzenie"))

local folder = workspace:FindFirstChild("Moby")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Moby"
	folder.Parent = workspace
end

local OPOZNIENIE = 0.1 -- sekund za serwerem: pakiety są co 0.05 s, więc zwykle jest para, między którą mob idzie
local SKALA = 32 -- pozycje przychodzą w 1/32 studsa
local CO_ILE = { [false] = 0.05, [true] = 0.2 } -- co ile serwer wysyła bliskiego / dalekiego moba, gdy się rusza
local ZNIKA_PO = 5 -- mob bez wiadomości tak długo (poza pauzą) znika; serwer przypomina się co sekundę
local BLYSK = 0.08
local CO_KLATKE = 60 -- do tylu studsów od kamery mob przesuwa się co klatkę, dalej co 2., za RZADKO co 4.,
local RZADKO = 120 -- a poza ekranem co 8. (MobyAnimacje robi tak samo z kończynami)
local MapConfig = require(RS:WaitForChild("MapConfig"))
local FOG_STEP = 8 -- w pełnej mgle mob przesuwa się co tyle klatek (i tak go nie widać)
local BIALY = Color3.new(1, 1, 1)
local SKOK = 50 -- dalszy przeskok między pakietami to przeniesienie: nowa kopia zamiast przesuwania przez pół mapy

local wzory = {} -- [numer rodzaju] = { bryla, nazwa, kolor, srodek, wysokosc, promien }
local podmien = nil -- (stary wzór, nowy wzór): niżej
local function dodajWzor(w)
	local nr = w:GetAttribute("Numer")
	if not nr or not w:IsA("BasePart") then
		return
	end
	local biodra = w:FindFirstChild("biodra")
	local stary = wzory[nr]
	wzory[nr] = {
		bryla = w,
		nazwa = w.Name,
		kolor = w.Color,
		-- to samo co M.RODZAJE[...].srodek na serwerze: środek bryły względem punktu na ziemi
		srodek = if biodra then CFrame.new(-biodra.Position) else CFrame.new(0, w.Size.Y / 2, 0),
		wysokosc = w:GetAttribute("WysokoscWidoku") or w.Size.Y, -- jak głęboko schować przy wychodzeniu z ziemi
		emerge = w:GetAttribute("EmergeTime"), -- comes out in its own way, for so many seconds (BoneKings draws it); nil = like all others
		promien = math.max(w.Size.X, w.Size.Z) / 2, -- gdzie kurzy się wokół wychodzącego moba
	}
	if stary and podmien then
		podmien(stary, wzory[nr])
	end
end
-- kości i kończyny mogą dojść z serwera chwilę po samym wzorze
local function nowyWzor(w)
	while #w:GetDescendants() < (w:GetAttribute("Czesci") or 0) do
		w.DescendantAdded:Wait()
	end
	dodajWzor(w)
end
for _, w in wzoryFolder:GetChildren() do
	task.spawn(nowyWzor, w)
end
wzoryFolder.ChildAdded:Connect(nowyWzor)

-- pył przy wychodzeniu z ziemi: jedna niewidoczna część i po jednym pyle (z RS.MobyWychodzenie.Pyl) na rodzaj,
-- skalowanym do szerokości moba. Przed każdą cząstką przyczep przeskakuje w nowe miejsce (cząstka zostaje, gdzie powstała).
local pylCzesc = Instance.new("Part")
pylCzesc.Name = "PylWychodzenia"
pylCzesc.Anchored = true
pylCzesc.CanCollide = false
pylCzesc.CanQuery = false
pylCzesc.CanTouch = false
pylCzesc.Transparency = 1
pylCzesc.Size = Vector3.new(0.2, 0.2, 0.2)
pylCzesc.Parent = workspace
local pyly = {} -- [wzor] = { przyczep, emiter, ile }
local budzetPylu = 0 -- ile cząstek wolno jeszcze wypuścić (odnawia się co klatkę, W.PYL_NA_SEKUNDE)
local function skaluj(sekwencja, s)
	local k = {}
	for _, p in sekwencja.Keypoints do
		table.insert(k, NumberSequenceKeypoint.new(p.Time, p.Value * s, p.Envelope * s))
	end
	return NumberSequence.new(k)
end
local function kurz(w, p, ile)
	if not W.pyl then
		return
	end
	local d = pyly[w]
	if not d then
		local s = math.clamp(w.promien / 1.5, 0.6, 2) -- wzór pyłu jest dla moba szerokiego na 3 studsy, duży nie znika w chmurze
		local przyczep = Instance.new("Attachment")
		local emiter = W.pyl:Clone()
		emiter.Size = skaluj(emiter.Size, s)
		emiter.Speed = NumberRange.new(emiter.Speed.Min * math.sqrt(s), emiter.Speed.Max * math.sqrt(s))
		emiter.Parent = przyczep
		przyczep.Parent = pylCzesc
		d = { przyczep = przyczep, emiter = emiter, ile = math.max(1, math.round(s)) }
		pyly[w] = d
	end
	ile *= d.ile
	if budzetPylu < ile then
		return
	end
	budzetPylu -= ile
	for _ = 1, ile do
		local kat = math.random() * 2 * math.pi
		local r = w.promien * (0.5 + 0.5 * math.random())
		d.przyczep.WorldPosition = Vector3.new(p.X + math.cos(kat) * r, p.Y + 0.3, p.Z + math.sin(kat) * r)
		d.emiter:Emit(1)
	end
end

local moby = {} -- [id] = { czesc, wzor, nr, ts, ps, ys, ostatnio, blyskDo, stoi, wychodzil, wychodziOd, pylDo }
-- Zderzenia gracza z mobami (RS.MobCollision) czytają stąd p, nr i wychodziOd, a wpisują pushed: o tyle mob, którego gracz
-- właśnie odpycha, jest rysowany dalej od p, bo serwer odsunie go dopiero za chwilę.
local MobCollision = require(RS:WaitForChild("MobCollision"))
MobCollision.mobs = moby
local MobSignals = require(RS:WaitForChild("MobSignals")) -- WeaponsView rysuje iskry i wrogów rozciętych na pół
local usuniete = {} -- [id] = do kiedy ignorować spóźnione pakiety
local function usun(id)
	local m = moby[id]
	if m then
		moby[id] = nil
		m.czesc:Destroy()
	end
end

-- kopia wzoru dla moba id, spodem w punkcie p; wychodzi = od kiedy wychodzi z ziemi (czas serwera), nil = już wyszedł
local function kopia(w, id, p, kat, wychodzi)
	local c = w.bryla:Clone()
	c.Name = w.nazwa
	c:SetAttribute("Numer", nil)
	c:SetAttribute("Id", id) -- GolemView: wygląd i ataki tego golema
	c.CFrame = CFrame.new(p) * CFrame.Angles(0, kat, 0) * w.srodek
	if wychodzi and w.emerge then
		c:SetAttribute("Wychodzi", true)
		c:SetAttribute("EmergeFrom", wychodzi) -- server time
	elseif wychodzi then
		c.CFrame += Vector3.new(0, -W.GLEBOKOSC * w.wysokosc, 0) -- jeszcze cały pod ziemią
		c:SetAttribute("Wychodzi", true) -- MobyAnimacje i GolemView: przesuw w bok to nie chód
	end
	return c
end

-- BETA (panel balansu): serwer zmienił rozmiar rodzaju, więc przysłał nowy wzór. Te same moby dostają nowe kopie, a za
-- nimi MobyAnimacje i GolemView
podmien = function(stary, nowy)
	MobCollision.forget()
	if pyly[stary] then
		pyly[stary].przyczep:Destroy()
		pyly[stary] = nil
	end
	for id, m in moby do
		if m.wzor == stary then
			local c = kopia(nowy, id, m.p, m.ys[1], m.wychodziOd)
			c.LocalTransparencyModifier = m.czesc.LocalTransparencyModifier -- schowany za mgłą zostaje schowany
			m.czesc:Destroy()
			m.czesc, m.wzor = c, nowy
			m.stoi = false -- w tej klatce staje tam, gdzie jest
			c.Parent = folder
		end
	end
end

RUCH.OnClientEvent:Connect(function(b)
	if typeof(b) ~= "buffer" then
		return
	end
	local t = buffer.readf64(b, 0)
	local n = (buffer.len(b) - 8) // 10
	local zegar = os.clock()
	for i = 0, n - 1 do
		local o = 8 + i * 10
		local id = buffer.readu16(b, o)
		if usuniete[id] and zegar < usuniete[id] then
			continue
		end
		local bajt = buffer.readu8(b, o + 2)
		local nr, wychodzi, daleko = bajt % 64, bajt % 128 >= 64, bajt >= 128
		local p = Vector3.new(buffer.readi16(b, o + 3), buffer.readi16(b, o + 5), buffer.readi16(b, o + 7)) / SKALA
		local kat = buffer.readu8(b, o + 9) / 256 * 2 * math.pi
		local m = moby[id]
		if m and m.nr ~= nr then
			usun(id)
			m = nil
		end
		if m and t > m.ts[#m.ts] and ((wychodzi and not m.wychodzil) or (p - m.ps[#m.ps]).Magnitude > SKOK) then
			-- przeniesiony bliżej gracza: nowa kopia w nowym miejscu (bez przesuwania przez mapę, animacje od nowa)
			usun(id)
			m = nil
		end
		if not m then
			local w = wzory[nr]
			if not w then
				continue -- wzór jeszcze się wczytuje
			end
			local c = kopia(w, id, p, kat, if wychodzi then t else nil)
			c.Parent = folder
			m = { czesc = c, wzor = w, nr = nr, ts = { t }, ps = { p }, ys = { kat }, ostatnio = zegar, los = math.random(0, 7), p = p }
			m.wychodzil = wychodzi -- flaga z ostatniego pakietu
			m.wychodziOd = if wychodzi then t else nil -- czas serwera początku wychodzenia (ten sam liczy serwer)
			moby[id] = m
			continue
		end
		local k = #m.ts
		if t <= m.ts[k] then
			continue -- spóźniony pakiet (bez gwarancji kolejności)
		end
		-- mob stał (serwer go nie wysyłał): do ostatniej chwili przed ruchem stoi w miejscu, potem idzie
		local co = CO_ILE[daleko]
		if t - m.ts[k] > co * 1.5 then
			k += 1
			m.ts[k], m.ps[k], m.ys[k] = t - co, m.ps[k - 1], m.ys[k - 1]
		end
		k += 1
		m.ts[k], m.ps[k], m.ys[k] = t, p, kat
		m.ostatnio = zegar
		m.stoi = false
		m.wychodzil = wychodzi
		while k > 6 do
			table.remove(m.ts, 1)
			table.remove(m.ps, 1)
			table.remove(m.ys, 1)
			k -= 1
		end
	end
end)

ZDARZENIA.OnClientEvent:Connect(function(doUsuniecia, blyski, rzuty, wszystko)
	local zegar = os.clock()
	if wszystko then
		for id in moby do
			usun(id)
		end
	end
	-- numer moba + 65536 * miejsce broni w MobSignals.WEAPONS (0 = to nie była broń)
	for _, code in doUsuniecia or {} do
		local id = code % 65536
		local m = moby[id]
		if m and MobSignals.killed and MobSignals.killed(m, MobSignals.WEAPONS[code // 65536]) then
			moby[id] = nil -- kopię bierze WeaponsView i sam ją usunie
		else
			usun(id)
		end
		usuniete[id] = zegar + 2
	end
	for _, code in blyski or {} do
		local m = moby[code % 65536]
		if m then
			m.czesc.Color = BIALY
			m.blyskDo = zegar + BLYSK
			if MobSignals.hit then
				MobSignals.hit(m, MobSignals.WEAPONS[code // 65536])
			end
		end
	end
	for _, id in rzuty or {} do
		local m = moby[id]
		if m then
			m.czesc:SetAttribute("Rzut", (m.czesc:GetAttribute("Rzut") or 0) + 1) -- MobyAnimacje odtwarza rzut
		end
	end
end)

local function katMiedzy(a, b, u)
	local d = (b - a + math.pi) % (2 * math.pi) - math.pi
	return a + d * u
end

local czesci, ramki = {}, {}
local sprzatanie = 0
local klatka = 0
RunService.PreRender:Connect(function(dt)
	local zegar = os.clock()
	klatka += 1
	local kamera = workspace.CurrentCamera.CFrame
	local kam, przod = kamera.Position, kamera.LookVector
	local focus = workspace.CurrentCamera.Focus.Position -- jak w StarterPlayerScripts.Fog: mgłę liczy się od gracza
	local foggy = workspace:GetAttribute("FogHideFrom") ~= nil -- bez mgły nic się nie chowa
	local hideFrom = if foggy then MapConfig.MOBS_FROM else math.huge
	local fogFrom = if foggy then MapConfig.FOG_FULL else math.huge
	local pauza = workspace:GetAttribute("MobyPauza") == true
	local rt = workspace:GetServerTimeNow() - OPOZNIENIE
	budzetPylu = math.min(budzetPylu + dt * W.PYL_NA_SEKUNDE, W.PYL_NA_SEKUNDE * 0.25)
	local n = 0
	for id, m in moby do
		if pauza then
			m.ostatnio = zegar
			if m.wychodziOd then
				m.wychodziOd += dt -- w pauzie wychodzenie czeka (na serwerze też)
			end
		elseif zegar - m.ostatnio > ZNIKA_PO then
			usun(id)
			continue
		end
		if m.hidden then
			m.p = m.ps[#m.ps] -- schowanego się nie rysuje, wystarczy ostatnie znane miejsce
		end
		local focusDist = (m.p - focus).Magnitude
		if focusDist >= hideFrom then
			if not m.hidden then
				m.hidden = true
				m.czesc.LocalTransparencyModifier = 1 -- za mgłą: niewidoczny, ale zostaje w workspace.Moby
			end
			if m.wychodziOd and rt - m.wychodziOd >= (m.wzor.emerge or W.CZAS) then
				m.wychodziOd = nil
				m.czesc:SetAttribute("Wychodzi", nil)
			end
			continue
		end
		local returning = m.hidden == true
		if returning then
			m.hidden = false
			m.czesc.LocalTransparencyModifier = 0
			m.stoi = false -- wraca zza mgły: w tej klatce staje tam, gdzie jest
		end
		local inFog = focusDist >= fogFrom
		if m.blyskDo and zegar >= m.blyskDo then
			m.blyskDo = nil
			m.czesc.Color = m.wzor.kolor
		end
		if m.stoi and not m.wychodziOd and m.pushed == m.drawnPushed then
			continue -- już stoi w ostatnim znanym miejscu
		end
		local v = m.p - kam
		local odl = v.Magnitude
		if not returning then -- wracający zza mgły staje na miejscu od razu
			local co = if inFog then FOG_STEP elseif odl <= CO_KLATKE or m.wzor.emerge and v:Dot(przod) > 0 then 1 elseif v:Dot(przod) < odl * 0.3 then 8 elseif odl > RZADKO then 4 else 2
			if co > 1 and (klatka + m.los) % co ~= 0 then
				continue
			end
		end
		local ts, ps, ys = m.ts, m.ps, m.ys
		-- zostaw jako pierwszą ostatnią próbkę sprzed chwili rysowania
		while #ts >= 2 and ts[2] <= rt do
			table.remove(ts, 1)
			table.remove(ps, 1)
			table.remove(ys, 1)
		end
		local p, kat
		if #ts >= 2 and ts[1] <= rt then
			local u = (rt - ts[1]) / (ts[2] - ts[1])
			p = ps[1]:Lerp(ps[2], u)
			kat = katMiedzy(ys[1], ys[2], u)
		else
			p, kat = ps[1], ys[1]
			if #ts == 1 and ts[1] <= rt then
				m.stoi = true -- nic nowego: zostaje, dopóki nie przyjdzie następny pakiet
			end
		end
		m.p = p
		m.drawnPushed = m.pushed
		if m.pushed then
			p += m.pushed
		end
		-- to samo co CFrame.new(p) * CFrame.Angles(0, kat, 0) * srodek (srodek to samo przesunięcie), w jednym kroku
		local c, s = math.cos(kat), math.sin(kat)
		local o = m.wzor.srodek.Position
		n += 1
		czesci[n] = m.czesc
		local ramka = CFrame.new(p.X + o.X * c + o.Z * s, p.Y + o.Y, p.Z - o.X * s + o.Z * c, c, 0, s, 0, 1, 0, -s, 0, c)
		if m.wychodziOd then
			local wiek = rt - m.wychodziOd
			if wiek >= (m.wzor.emerge or W.CZAS) then
				m.wychodziOd = nil
				m.czesc:SetAttribute("Wychodzi", nil)
			elseif not m.wzor.emerge then
				local wz = m.wzor
				local dy, dx = W.przesuniecie(wiek, wz.wysokosc, math.max(wz.wysokosc, wz.promien * 2), m.los)
				ramka += Vector3.new(c * dx, dy, -s * dx) -- w dół i w bok (w prawo od moba), bez przechyłu
				if wiek >= 0 and wiek < W.CZAS * 0.85 and zegar >= (m.pylDo or 0) and odl < W.PYL_ZASIEG and v:Dot(przod) > 0 then
					kurz(m.wzor, p, if m.pylDo then W.PYL_ILE else W.PYL_ILE * 3)
					m.pylDo = zegar + W.PYL_CO
				end
			end
		end
		ramki[n] = ramka
	end
	if n > 0 then
		for i = n + 1, #czesci do
			czesci[i], ramki[i] = nil, nil
		end
		workspace:BulkMoveTo(czesci, ramki, Enum.BulkMoveMode.FireCFrameChanged)
	end
	sprzatanie += dt
	if sprzatanie > 5 then
		sprzatanie = 0
		for id, t in usuniete do
			if zegar >= t then
				usuniete[id] = nil
			end
		end
	end
end)
