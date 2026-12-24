-- StarterPlayerScripts.KulkiWidok: rysuje u gracza kulki z expem (serwer: SSS.Kulki).
-- Kulka to płaski, pikselowy kryształek 2D: wyskakuje z zabitego moba i stoi pionowo przodem do kamery,
-- powoli obracając się w lewo i w prawo wokół pionowej osi (nigdy bokiem, bo płaski by zniknął).
-- Zebrana leci do gracza i znika; w tej samej chwili serwer dolicza exp. Kolor mówi, ile expa jest w środku; wzory są
-- w ReplicatedStorage: KrysztalExp (niebieski, 1-4), KrysztalExp5 (fioletowy, 5-24), KrysztalExp25 (czerwony, od 25).
-- Od 6 kafli od gracza (WIDAC) kryształek nie jest wczytany: zostaje tylko jego miejsce i kolor, a model powstaje, gdy gracz podejdzie.
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local CrystalSound = require(RS:WaitForChild("CrystalSound"))
local JA = game:GetService("Players").LocalPlayer
local ZDALNE = RS:WaitForChild("KulkiZdarzenia")
local WZOR = RS:WaitForChild("KrysztalExp")
local WZORY = { WZOR, RS:WaitForChild("KrysztalExp5"), RS:WaitForChild("KrysztalExp25") } -- [kolor]
local SKALE = { 1, 1.15, 1.3 }

local SKALA = 32
local BLISKO, DALEKO = 70, 150 -- dalej od kamery kulki odświeżają się rzadziej, a bardzo daleko całkiem rzadko
local WYSKOK = 0.35 -- sekund
local LOT = ZDALNE:GetAttribute("Lot") or 0.3 -- sekund od zebrania do gracza (ustawia serwer: Kulki.LOT)
local WIDAC = ZDALNE:GetAttribute("Widac") or 384 -- studsów od gracza, w poziomie (Kulki.WIDAC)
local OBROT = 1.6 -- tempo obrotu w lewo i w prawo
local WYCHYLENIE = math.rad(40) -- najdalej tyle od ustawienia przodem

local folder = Instance.new("Folder")
folder.Name = "Kulki"
folder.Parent = workspace

CrystalSound.preload()

local kulki = {} -- [id] = { p, faza, od, kolor, czesc, co }; za daleko od gracza nie ma czesc; co = co ile klatek się odświeża
local lecace = {} -- { czesc, p, gracz, od, kolor }
local klatka, czas = 0, 0 -- czas stoi w pauzie, tak jak lot na serwerze

local function gdzieGracz()
	local hrp = JA.Character and JA.Character:FindFirstChild("HumanoidRootPart")
	return hrp and hrp.Position or workspace.CurrentCamera.CFrame.Position
end

local function wczytaj(k)
	local c = WZORY[k.kolor]:Clone()
	c.Size *= SKALE[k.kolor]
	c.CFrame = CFrame.new(k.p)
	c.Parent = folder
	k.czesc, k.co = c, 1
end

local function schowaj(k)
	if k.czesc then
		k.czesc:Destroy()
		k.czesc = nil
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

local function usun(id)
	local k = kulki[id]
	if k then
		kulki[id] = nil
		schowaj(k)
	end
end

ZDALNE.OnClientEvent:Connect(function(wszystko, polaczone, zebrane, nowe)
	local zegar, gracz = os.clock(), gdzieGracz()
	if wszystko then
		for id in kulki do
			usun(id)
		end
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
		usun(l[1])
		local k = kulki[l[2]]
		if k and k.kolor ~= l[3] then
			k.kolor = l[3]
			if k.czesc then
				schowaj(k)
				wczytaj(k)
			end
		end
	end
	for _, z in zebrane do
		for _, id in z[2] do
			local k = kulki[id]
			kulki[id] = nil
			if k and k.czesc then
				table.insert(lecace, { czesc = k.czesc, p = k.czesc.Position, gracz = z[1], od = czas, kolor = k.kolor })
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
	if workspace:GetAttribute("MobyPauza") ~= true then
		czas += dt -- w pauzie kulki się nie kręcą, ale dalej patrzą w kamerę
	end
	doZasiegu -= dt
	if doZasiegu <= 0 then
		doZasiegu = 0.25
		local gracz = gdzieGracz()
		for _, k in kulki do
			sprawdzZasieg(k, gracz)
		end
	end
	table.clear(czesci)
	table.clear(ramki)
	for id, k in kulki do
		if not k.czesc or (klatka + id) % k.co ~= 0 then
			continue
		end
		local v = k.p - kam
		local odl = v.Magnitude
		local wiek = zegar - k.od
		k.co = if wiek < WYSKOK or odl < 15 then 1 elseif odl > DALEKO then 16 elseif v:Dot(przod) < odl * 0.3 then 8 elseif odl > BLISKO then 4 else 1
		local y = math.sin(czas * 2.5 + k.faza) * 0.15 + (k.czesc.Size.Y - WZOR.Size.Y) / 2 -- większy nie wchodzi w ziemię
		if wiek < WYSKOK then
			local u = wiek / WYSKOK
			y = y * u + 4 * u * (1 - u) * 2.5
		end
		table.insert(czesci, k.czesc)
		table.insert(ramki, CFrame.lookAlong(Vector3.new(k.p.X, k.p.Y + y, k.p.Z), v, gora) * CFrame.Angles(0, math.sin(czas * OBROT + k.faza) * WYCHYLENIE, 0))
	end
	for i = #lecace, 1, -1 do
		local l = lecace[i]
		local u = (czas - l.od) / LOT
		local postac = l.gracz and l.gracz.Character
		local hrp = postac and postac:FindFirstChild("HumanoidRootPart")
		if u >= 1 or not hrp then
			l.czesc:Destroy()
			table.remove(lecace, i)
			if hrp and l.gracz == JA then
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
