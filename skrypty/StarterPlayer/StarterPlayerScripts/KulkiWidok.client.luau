-- StarterPlayerScripts.KulkiWidok: rysuje u gracza kulki z expem (serwer: SSS.Kulki).
-- Kulka to płaski, pikselowy kryształek 2D: wyskakuje z zabitego moba i stoi pionowo przodem do kamery,
-- powoli obracając się w lewo i w prawo wokół pionowej osi (nigdy bokiem, bo płaski by zniknął).
-- Zebrana leci do gracza i znika; w tej samej chwili serwer dolicza exp. Kolor mówi, ile expa jest w środku; wzory są
-- w ReplicatedStorage: KrysztalExp (niebieski, 1-4), KrysztalExp5 (fioletowy, 5-24), KrysztalExp25 (czerwony, od 25).
-- Od 6 kafli od gracza (WIDAC) kryształek nie jest wczytany: zostaje tylko jego miejsce i kolor, a model powstaje, gdy gracz podejdzie.
-- Gdy dwa się łączą, jeden wlatuje w drugi, za każdym razem losowo jedną z dwóch animacji (ReplicatedStorage.CrystalMerge).
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local CrystalSound = require(RS:WaitForChild("CrystalSound"))
local CrystalMerge = require(RS:WaitForChild("CrystalMerge"))
local JA = game:GetService("Players").LocalPlayer
local ZDALNE = RS:WaitForChild("KulkiZdarzenia")
local WZOR = RS:WaitForChild("KrysztalExp")
local WZORY = { WZOR, RS:WaitForChild("KrysztalExp5"), RS:WaitForChild("KrysztalExp25") } -- [kolor]
local ROZMIARY = { WZOR.Size, WZORY[2].Size * 1.15, WZORY[3].Size * 1.3 }

local SKALA = 32
local BLISKO, DALEKO = 70, 150 -- dalej od kamery kulki odświeżają się rzadziej, a bardzo daleko całkiem rzadko
local WYSKOK = 0.35 -- sekund
local LOT = ZDALNE:GetAttribute("Lot") or 0.3 -- sekund od zebrania do gracza (ustawia serwer: Kulki.LOT)
ZDALNE:GetAttributeChangedSignal("Lot"):Connect(function() -- panel balansu
	LOT = ZDALNE:GetAttribute("Lot") or LOT
end)
local WIDAC = ZDALNE:GetAttribute("Widac") or 384 -- studsów od gracza, w poziomie (Kulki.WIDAC)
local OBROT = 1.6 -- tempo obrotu w lewo i w prawo
local WYCHYLENIE = math.rad(40) -- najdalej tyle od ustawienia przodem
local BIALY = Color3.new(1, 1, 1)

local folder = Instance.new("Folder")
folder.Name = "Kulki"
folder.Parent = workspace

CrystalSound.preload()

-- [id] = { p, faza, od, kolor, czesc, co, merge }; za daleko od gracza nie ma czesc; co = co ile klatek się odświeża;
-- merge jest tylko wtedy, gdy coś w niego wlatuje, i mówi, jak go wtedy rysować
local kulki = {}
local lecace = {} -- { czesc, p, gracz, od, kolor }; bez koloru = bez dźwięku
local laczenia = CrystalMerge.new(folder)
local klatka, czas = 0, 0 -- czas stoi w pauzie, tak jak lot na serwerze

local function gdzieGracz()
	local hrp = JA.Character and JA.Character:FindFirstChild("HumanoidRootPart")
	return hrp and hrp.Position or workspace.CurrentCamera.CFrame.Position
end

local function wczytaj(k)
	local c = WZORY[k.kolor]:Clone()
	c.Size = ROZMIARY[k.kolor]
	c.CFrame = CFrame.new(k.p)
	c.Parent = folder
	k.czesc, k.co = c, 1
end

local function schowaj(k)
	if k.merge then
		for _, c in laczenia:stop(k) do
			c:Destroy()
		end
	end
	if k.czesc then
		k.czesc:Destroy()
		k.czesc = nil
	end
end

local function zmienKolor(k, kolor) -- expa tylko przybywa, więc kolor nigdy nie wraca do niższego
	if kolor > k.kolor then
		k.kolor = kolor
		if k.czesc then
			k.czesc:Destroy()
			wczytaj(k)
		end
	end
end

local function sprawdzZasieg(k, gracz)
	local dx, dz = k.p.X - gracz.X, k.p.Z - gracz.Z
	if dx * dx + dz * dz >= WIDAC * WIDAC then
		schowaj(k)
	elseif not k.czesc then
		wczytaj(k)
	end
end

local function naEkranie(p, kamera)
	local v = p - kamera.Position
	return v.Magnitude < 15 or v:Dot(kamera.LookVector) > v.Magnitude * 0.3
end

-- a wlatuje w k; gdy tego nie widać, od razu jest po wszystkim
local function polacz(a, k, kolor)
	if a.merge then
		for _, c in laczenia:stop(a) do
			c:Destroy()
		end
	end
	local kamera = workspace.CurrentCamera.CFrame
	local widac = a.czesc and k.czesc and (naEkranie(a.p, kamera) or naEkranie(k.p, kamera))
	local leci = widac and laczenia:start(a.kolor, kolor, a.czesc, ROZMIARY[a.kolor], a.p, k, k.p, kamera, function()
		zmienKolor(k, kolor)
	end)
	if not leci then
		schowaj(a)
		zmienKolor(k, kolor)
	end
end

ZDALNE.OnClientEvent:Connect(function(wszystko, polaczone, zebrane, nowe)
	local zegar, gracz = os.clock(), gdzieGracz()
	if wszystko then
		for _, k in kulki do
			schowaj(k)
		end
		table.clear(kulki)
	end
	for o = 0, buffer.len(nowe) - 9, 9 do
		local id = buffer.readu16(nowe, o)
		local p = Vector3.new(buffer.readi16(nowe, o + 2), buffer.readi16(nowe, o + 4), buffer.readi16(nowe, o + 6)) / SKALA
		local kolor = buffer.readu8(nowe, o + 8)
		if not kulki[id] then
			-- przy pełnej liście (wejście do gry) bez wyskoku
			kulki[id] = { p = p, faza = math.random() * 6.28, od = if wszystko then 0 else zegar, kolor = kolor }
			sprawdzZasieg(kulki[id], gracz)
		end
	end
	-- po nowych: kulka może powstać i od razu połączyć się z inną albo zostać zebrana, wszystko w jednej wiadomości
	for _, l in polaczone do -- { który, w który, kolor po połączeniu }
		local a, k = kulki[l[1]], kulki[l[2]]
		kulki[l[1]] = nil
		if a and k then
			polacz(a, k, l[3])
		elseif a then
			schowaj(a)
		end
	end
	for _, z in zebrane do
		for _, id in z[2] do
			local k = kulki[id]
			kulki[id] = nil
			if k and k.czesc then
				local wDrodze = if k.merge then laczenia:stop(k) else {} -- co w niego wlatywało, leci do tego samego gracza
				k.czesc.Size = ROZMIARY[k.kolor]
				k.czesc.UsePartColor = false
				table.insert(lecace, { czesc = k.czesc, p = k.czesc.Position, gracz = z[1], od = czas, kolor = k.kolor })
				for _, c in wDrodze do
					table.insert(lecace, { czesc = c, p = c.Position, gracz = z[1], od = czas })
				end
			end
		end
	end
end)
ZDALNE:FireServer() -- jestem gotowy: poproszę o kulki, które już leżą

-- kryształek stoi przodem do punktu, w którym jest kamera (przy brzegu ekranu też), i wychyla się wokół swojej pionowej osi
local czesci, ramki = {}, {}
local doZasiegu = 0
RunService.PreRender:Connect(function(dt)
	local zegar = os.clock()
	local kamera = workspace.CurrentCamera.CFrame
	local kam, przod, obrot = kamera.Position, kamera.LookVector, kamera.Rotation
	local gora = kamera.UpVector -- dzięki temu na ekranie każdy stoi pionowo
	klatka += 1
	doZasiegu -= dt
	if doZasiegu <= 0 then
		doZasiegu = 0.25
		local gracz = gdzieGracz()
		for _, k in kulki do
			sprawdzZasieg(k, gracz)
		end
	end
	if workspace:GetAttribute("MobyPauza") == true then
		dt = 0 -- w pauzie kulki się nie kręcą i nie łączą, ale dalej patrzą w kamerę
	end
	czas += dt
	table.clear(czesci)
	table.clear(ramki)
	laczenia:step(dt, kamera, czesci, ramki)
	for id, k in kulki do
		local m = k.merge
		if not k.czesc or not m and (klatka + id) % k.co ~= 0 then
			continue
		end
		local v = k.p - kam
		local odl = v.Magnitude
		local wiek = zegar - k.od
		k.co = if wiek < WYSKOK or odl < 15 then 1 elseif odl > DALEKO then 16 elseif v:Dot(przod) < odl * 0.3 then 8 elseif odl > BLISKO then 4 else 1
		local rozmiar = ROZMIARY[k.kolor]
		local y = math.sin(czas * 2.5 + k.faza) * 0.15 + (rozmiar.Y - WZOR.Size.Y) / 2 -- większy nie wchodzi w ziemię
		if wiek < WYSKOK then
			local u = wiek / WYSKOK
			y = y * u + 4 * u * (1 - u) * 2.5
		end
		local p, kat = Vector3.new(k.p.X, k.p.Y + y, k.p.Z), math.sin(czas * OBROT + k.faza) * WYCHYLENIE
		table.insert(czesci, k.czesc)
		if m then
			k.czesc.Size = rozmiar * Vector3.new(m.wide, m.tall, 1)
			k.czesc.Color = BIALY
			k.czesc.UsePartColor = m.flash
			p += m.shift + Vector3.new(0, (m.tall - 1) * rozmiar.Y / 2, 0) -- dolny czubek zostaje na miejscu
			table.insert(ramki, CFrame.lookAlong(p, v, gora) * CFrame.Angles(0, 0, m.roll) * CFrame.Angles(0, kat, 0))
			if m.over then
				k.merge = nil
			end
		else
			table.insert(ramki, CFrame.lookAlong(p, v, gora) * CFrame.Angles(0, kat, 0))
		end
	end
	for i = #lecace, 1, -1 do
		local l = lecace[i]
		local u = (czas - l.od) / LOT
		local postac = l.gracz and l.gracz.Character
		local hrp = postac and postac:FindFirstChild("HumanoidRootPart")
		if u >= 1 or not hrp then
			l.czesc:Destroy()
			table.remove(lecace, i)
			if hrp and l.gracz == JA and l.kolor then
				CrystalSound.play(l.kolor) -- doleciał do mnie
			end
		else
			table.insert(czesci, l.czesc)
			table.insert(ramki, obrot + l.p:Lerp(hrp.Position, u * u))
		end
	end
	if #czesci > 0 then
		workspace:BulkMoveTo(czesci, ramki, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
