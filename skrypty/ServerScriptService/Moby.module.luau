-- ServerScriptService.Moby: system mobów w stylu "survivors" (wersja testowa).
-- Moby to zwykłe kotwiczone części przesuwane przez serwer (bez Humanoidów i fizyki),
-- żeby dało się ich mieć kilkaset naraz. Pionowo: spadają z grawitacją jak gracz, po ścianach
-- i po wolniejszych mobach wspinają się powoli, rampą wchodzą i schodzą normalnie.
-- Pojawiają się i chodzą tylko na mapie. Moby dalej niż ZASIEG_BLISKO od
-- najbliższego gracza sprawdzają kierunek co ok. sekundę i nie zderzają się ze sobą (oszczędza serwer).
-- Dalej niż ZASIEG_SZYBKO idą szybciej; gdy co najmniej PROG_ZGUBIONYCH mobów jest za pełną mgłą (dalej niż RELOCATE_FROM),
-- najstarszy z nich przenosi się bliżej gracza. Przy mniejszej części nikt się nie przenosi: gracz, który wróci, spotka te same moby.
-- Każdy nowy i przeniesiony mob najpierw wychodzi z ziemi (ReplicatedStorage.MobyWychodzenie): stoi, nie rani i nie rzuca,
-- ale można go trafić. Wysuwanie, trzęsienie i pył rysuje gracz (StarterPlayerScripts.MobyWidok).
-- Zasada Tomka: wrogowie walczący z bliska nie mają animacji ataku, ranią od razu po dotknięciu gracza i nie stają.
-- Wyjątek: golem uderza w ziemię i skacze z animacją, a wtedy stoi (GolemBrain); tak samo boss Król Kości (BoneKingBrain).
-- Animację ma tylko atak z dystansu: klasyczny szkielet rzuca połówką żebra. Ruch kończyn robi klient: StarterPlayerScripts.MobyAnimacje.
-- Skok slime'a też jest tylko w obrazie: tutaj slime cały czas stoi na ziemi.
--
-- Dla przyszłej broni:
--   local Moby = require(game.ServerScriptService.Moby)
--   PlayerStats.hit(gracz, mob, 10) -- trafienie bronią: z obrażeniami, krytami i wampiryzmem gracza (SSS.PlayerStats)
--   Moby.obrazenia(mob, 10, gracz) -- zadaje dokładnie tyle obrażeń, zabija przy 0 HP (gracz dostaje exp)
--   Moby.wPromieniu(pozycja, 15)   -- lista mobów w promieniu
--   Moby.Zabity.Event:Connect(function(mob, rodzaj, pozycja, zabojca) end)
--   Moby.NewRun.Event:Connect(function() end) -- nikt już nie żyje: czas i moby zaczynają od nowa

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local DamageNumbers = require(script.Parent:WaitForChild("DamageNumbers")) -- liczby obrażeń u graczy (StarterPlayerScripts.DamageNumbersView)
local PlayerShield = require(script.Parent:WaitForChild("PlayerShield")) -- tarcza gracza bierze obrażenia przed zdrowiem
local Mapa = require(script.Parent:WaitForChild("Mapa")) -- wysokość podłogi (losowe kwadraty)
local BalanceConfig = require(script.Parent:WaitForChild("BalanceConfig")) -- fale mobów, nietykalność gracza i limit pancerza
local GolemConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("GolemConfig")) -- wszystkie liczby golema
local MobSpawner = require(script.Parent:WaitForChild("MobSpawner")) -- ile mobów przychodzi i jakie
local GolemBrain = require(script.Parent:WaitForChild("GolemBrain")) -- co robi golem: idzie, uderza w ziemię albo skacze
local BoneKingConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("BoneKingConfig")) :: any -- every number of the boss Bone King
local BoneKingBrain = require(script.Parent:WaitForChild("BoneKingBrain")) :: any -- what he does: crawls, cuts, slams, summons
local BossHealth = require(script.Parent:WaitForChild("BossHealth")) :: any -- health of the bosses for the bar on the screen (StarterPlayerScripts.BossBar)
local MovementConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("MovementConfig")) -- zderzenia z graczem (MOB_...)
local WYCHODZENIE = require(game:GetService("ReplicatedStorage"):WaitForChild("MobyWychodzenie")) -- czas wychodzenia z ziemi
local M = {}

-- granice mapy: moby pojawiają się i chodzą tylko na niej (poza nią nie ma podłogi)
local MAPA_OD, MAPA_DO = -math.huge, math.huge
if Mapa.U then
	MAPA_OD = Mapa.U.POCZATEK
	MAPA_DO = Mapa.U.POCZATEK + Mapa.U.N * Mapa.U.ROZMIAR
end
local function naMapie(x, z, margines)
	return x >= MAPA_OD + margines and x <= MAPA_DO - margines and z >= MAPA_OD + margines and z <= MAPA_DO - margines
end

local GRAWITACJA = workspace.Gravity -- spadają tak jak postać gracza (196.2 studsa/s²)
M.WSPINANIE = 12 -- studsy na sekundę w górę po ścianie albo po innym mobie (było 15)

-- wzor = bryła w tym skrypcie, rozmiar = szerokość do zderzeń; mob z kośćmi ma rozmiar bryły, a bryła golema jest skalowana do rozmiaru.
-- od = sekunda gry, od której przychodzi; koszt = ile punktów za niego płaci MobSpawner (silniejszy przychodzi rzadziej)
-- przerwa = sekund między ciosami jednego moba; rzut: czas = długość animacji, trafia = kiedy wylatuje żebro, tempo = ile razy szybciej
-- idzie cały rzut, pierwszy = w ciągu tylu sekund od zobaczenia gracza, zasieg w studsach
M.RODZAJE = {
	Kulak = {
		wzor = "Slime", hp = 10, predkosc = 9, obrazenia = 5, rozmiar = 2.5, kolor = Color3.fromRGB(110, 200, 90), od = 0, waga = 50, koszt = 1, przerwa = 0.8,
	},
	Szkielet = {
		wzor = "Szkielet", hp = 15, predkosc = 8, obrazenia = 6, rozmiar = 2.8, kolor = Color3.fromRGB(156, 141, 108), od = 60, waga = 20, koszt = 1.25, przerwa = 1.2,
		rzut = {
			atrybut = "Rzut", czas = 2, stoi = 1.1, trafia = 0.88, tempo = 1, zasieg = 45, odZasiegu = 9,
			pierwszy = 1.5, przerwaOd = 4, przerwaDo = 6, obrazenia = 8, predkosc = 38, lot = 60,
		},
	},
	Mumia = {
		wzor = "Mumia", hp = 30, predkosc = 6.5, obrazenia = 10, rozmiar = 2.8, kolor = Color3.fromRGB(74, 120, 84), od = 120, waga = 15, koszt = 1.5, przerwa = 1.25,
	},
	-- the spider, the ghost and the two mimics: their walk is in ReplicatedStorage.MobMoves
	Spider = { -- quick and weak
		wzor = "Spider", hp = 12, predkosc = 10, obrazenia = 6, rozmiar = 3, kolor = Color3.fromRGB(44, 42, 54), od = 150, waga = 15, koszt = 1.25, przerwa = 0.9,
	},
	Ghost = {
		wzor = "Ghost", hp = 20, predkosc = 7.5, obrazenia = 8, rozmiar = 2.6, kolor = Color3.fromRGB(200, 212, 222), od = 270, waga = 12, koszt = 1.5, przerwa = 1.1,
	},
	-- the same ghost, but fast and strong: only these come after the timer (BalanceConfig.WAVES.finale), weight 0 before that.
	-- final = its health, damage and speed grow every minute from then on
	FinalGhost = {
		wzor = "Ghost", hp = 60, predkosc = 11, obrazenia = 25, rozmiar = 2.6, kolor = Color3.fromRGB(200, 212, 222), od = 0, waga = 0, koszt = 1, przerwa = 0.8,
		final = true,
	},
	Grabber = { -- a chest that pulls itself along with long arms
		wzor = "Grabber", hp = 45, predkosc = 7.5, obrazenia = 12, rozmiar = 3.4, kolor = Color3.fromRGB(136, 88, 56), od = 330, waga = 10, koszt = 2, przerwa = 1.25,
	},
	Hermit = { -- a chest with legs and claws: slow and tough
		wzor = "Hermit", hp = 70, predkosc = 5.5, obrazenia = 14, rozmiar = 3.8, kolor = Color3.fromRGB(136, 88, 56), od = 390, waga = 8, koszt = 2.5, przerwa = 1.3,
	},
	-- golem: liczby w ReplicatedStorage.GolemConfig, ataki w GolemBrain, modele i animacje u gracza w GolemView.
	-- obrazenia = za dotyk, ciezki = inne moby go nie przepychają, maxLosowo = gdy tyle żyje, następny nie pojawia się sam
	Golem = {
		wzor = "Golem", hp = GolemConfig.HEALTH, predkosc = GolemConfig.SPEED, obrazenia = GolemConfig.TOUCH_DAMAGE, rozmiar = GolemConfig.BODY,
		kolor = Color3.fromRGB(134, 146, 194), od = GolemConfig.FROM, waga = GolemConfig.WEIGHT, koszt = GolemConfig.COST, przerwa = GolemConfig.TOUCH_PAUSE,
		golem = true, ciezki = true, bezWchodzenia = true, maxNaraz = GolemConfig.MAX_ALIVE, maxLosowo = GolemConfig.MAX_RANDOM,
		dropsFreeChest = true, -- killed, it leaves a chest that costs nothing (SSS.Ataki); any kind of enemy can have it
	},
	-- the boss: comes only from BoneKing.spawn (SSS.BoneKing), weight 0. Drawn by StarterPlayerScripts.BoneKings.
	-- wychodzenie = he comes out of the ground in his own way and for so long
	BoneKing = {
		wzor = "BoneKing", hp = BoneKingConfig.FIGHT.HEALTH, predkosc = BoneKingConfig.FIGHT.SPEED, obrazenia = BoneKingConfig.FIGHT.TOUCH_DAMAGE,
		rozmiar = BoneKingConfig.FIGHT.BODY, kolor = Color3.fromRGB(216, 204, 170), od = 0, waga = 0, koszt = 10, przerwa = BoneKingConfig.FIGHT.TOUCH_PAUSE,
		king = true, ciezki = true, bezWchodzenia = true, maxNaraz = BoneKingConfig.FIGHT.MAX_ALIVE, wychodzenie = BoneKingConfig.FIGHT.EMERGE,
		dropsFreeChest = true,
	},
	Wojownik = {
		-- waga 0: na razie nie pojawia się sam (Tomek, 28.12.2026, nie wie, czy zostanie); żeby wrócił, wpisz znowu 15
		wzor = "Wojownik", hp = 45, predkosc = 10, obrazenia = 12, rozmiar = 3.2, kolor = Color3.fromRGB(156, 141, 108), od = 300, waga = 0, koszt = 2, przerwa = 1.25,
	},
}
-- Wszystkie moby są MOB_SCALE razy większe od swoich brył i chodzą MOB_SPEED razy szybciej (życzenie Tomka: 2 i 2).
-- Golem ma swoje liczby w GolemConfig (SCALE, BODY, SPEED). Chód u gracza pasuje sam: krok rośnie razem z mobem (MobyAnimacje).
M.MOB_SCALE = 2
M.MOB_SPEED = 2
local function scaled(w, s) -- kopia bryły s razy większa, razem z kośćmi
	local c = w:Clone()
	local model = Instance.new("Model")
	c.Parent = model
	model.PrimaryPart = c
	model:ScaleTo(s)
	c.Parent = nil
	model:Destroy()
	return c
end
for _, r in M.RODZAJE do
	if not r.golem and not r.king then
		r.rozmiar *= M.MOB_SCALE
		r.predkosc *= M.MOB_SPEED
	end
	r.szerokosc = r.rozmiar -- tak szeroki jest rysowany mob bez kości (bryła golema)
end
-- bryła i wymiary rodzaju, times razy większe niż z liczb wyżej (w trakcie gry zmienia to M.resize)
local function ustawBryle(r, times)
	r.skala = (if r.golem then GolemConfig.SCALE elseif r.king then 1 else M.MOB_SCALE) * times
	local w = script:WaitForChild(r.wzor)
	w = if r.golem or r.king then w:Clone() else scaled(w, r.skala)
	w:SetAttribute("EmergeTime", r.wychodzenie) -- MobyWidok: the view of this enemy draws how it comes out
	w:SetAttribute("Scale", r.skala) -- MobyAnimacje: o tyle dłuższy krok i przesunięcia kości; GolemView: skala modelu
	r.bryla = w
	local biodra = w:FindFirstChild("biodra") -- kość w punkcie między stopami
	r.wielkosc = if biodra then w.Size else w.Size / w.Size.X * (r.szerokosc * times) -- Size moba
	r.wysokosc = r.wielkosc.Y -- stosy i ustawianie na ziemi
	r.srodek = if biodra then CFrame.new(-biodra.Position) else CFrame.new(0, r.wysokosc / 2, 0) -- środek bryły względem punktu na ziemi
	local tall = w:GetAttribute("WysokoscWidoku") -- wysokość rysowanego modelu (golem), rośnie razem z bryłą
	if tall then
		w:SetAttribute("WysokoscWidoku", tall * r.wielkosc.X / w.Size.X)
	end
	if r.rzut then
		r.zebro = scaled(script:WaitForChild("Zebro"), r.skala) -- żebro rośnie razem ze szkieletem
	end
end
for _, r in M.RODZAJE do
	ustawBryle(r, 1)
end

M.MAX_MOBOW = 250
M.PROMIEN_POJAWIANIA = 110
M.ZASIEG_BLISKO = 180 -- dalej od najbliższego gracza: kierunek rzadziej i bez zderzeń z innymi mobami (moby nie znikają)
M.CO_ILE_DALEKO = 1 -- sekund między sprawdzeniami kierunku dalekiego moba
M.ZASIEG_SZYBKO = require(game:GetService("ReplicatedStorage"):WaitForChild("MapConfig")).HURRY_FROM -- dalej od najbliższego gracza mob idzie szybciej
M.MNOZNIK_DALEKO = 1.5
M.PROG_ZGUBIONYCH = 0.4 -- gdy tyle mobów jest dalej niż RELOCATE_FROM, najstarszy z nich przenosi się bliżej gracza (po jednym na klatkę)
M.RELOCATE_FROM = require(game:GetService("ReplicatedStorage"):WaitForChild("MapConfig")).FOG_FULL -- od najbliższego gracza: za pełną mgłą, więc nikt nie widzi, że mob znika
M.POJAWIANIE_OD = 70 -- najbliżej, jak mob może się pojawić (zwykle i tak 100-120), licząc od miejsca, do którego gracz dobiegnie
M.SPAWN_AHEAD_TIME = WYCHODZENIE.CZAS -- przez tyle sekund: zanim mob wyjdzie z ziemi, biegnący gracz będzie już dalej (jak w Megabonku)
M.SPAWN_AHEAD_BIAS = 0.4 -- gdy gracz biegnie w jedną stronę, więcej mobów pojawia się przed nim: 0,1 = po równo, 0,4 = ok. 84% (jak w Megabonku)
M.SPAWN_FARTHER = 0.04 -- co minutę gry pojawiają się o tyle dalej (jak w Megabonku)...
M.SPAWN_FARTHEST = 1.5 -- ...najwyżej tyle razy dalej: 120 * 1,5 to ZASIEG_BLISKO
M.MAX_STOS = math.huge -- bez limitu pięter (piramida zostaje: wejść można tylko na moba na ziemi albo na dwóch innych)

M.NewRun = Instance.new("BindableEvent") -- nikt już nie żyje i gra zaczyna się od nowa (raz, nie co klatkę)
M.Zabity = Instance.new("BindableEvent")

-- Części mobów są tylko na serwerze (ServerStorage nie trafia do graczy). Do graczy idzie 20 razy na sekundę
-- skrót ruchu przez ReplicatedStorage.MobyRuch, a każdy gracz rysuje własne kopie w workspace.Moby
-- (StarterPlayerScripts.MobyWidok). Wcześniej sam ruch 500 mobów to było ok. 1,1 MB/s do każdego gracza.
local folder = Instance.new("Folder")
folder.Name = "MobySerwer"
folder.Parent = game:GetService("ServerStorage")

local folderZeber = workspace:FindFirstChild("PociskiMobow") or Instance.new("Folder")
folderZeber.Name = "PociskiMobow"
folderZeber.Parent = workspace

local moby = {} -- [Part] = { rodzaj, hp, nastepnyAtak }

---------------------------------------------------------------- przesyłanie do graczy
-- wzory brył (rozmiar i kolor jak w grze) dla MobyWidok; numer rodzaju idzie w pakiecie
local RepS = game:GetService("ReplicatedStorage")
local MobSignals = require(RepS:WaitForChild("MobSignals")) -- lista broni, wspólna dla serwera i graczy
local function zdalne(klasa, nazwa)
	local z = RepS:FindFirstChild(nazwa) or Instance.new(klasa)
	z.Name = nazwa
	z.Parent = RepS
	return z
end
local RUCH = zdalne("UnreliableRemoteEvent", "MobyRuch") -- bez gwarancji: zgubiony pakiet zastępuje następny
local ZDARZENIA = zdalne("RemoteEvent", "MobyZdarzenia") -- usunięcia, błyski, rzuty (pewne)
local KNOCKBACK = zdalne("RemoteEvent", "Knockback") -- cios moba: punkt, od którego gracza odpycha (StarterPlayerScripts.Movement)
local NUMER = {}
local wzory = RepS:FindFirstChild("MobyWzory") or Instance.new("Folder")
-- tempo ruchów kończyn (MobyAnimacje)
local function ustawTempo(nazwa)
	local r, w = M.RODZAJE[nazwa], wzory[nazwa]
	w:SetAttribute("Predkosc", r.predkosc)
	w:SetAttribute("RzutTempo", if r.rzut then r.rzut.tempo else nil)
end
local function ustawWzor(nazwa)
	local r = M.RODZAJE[nazwa]
	local stary = wzory:FindFirstChild(nazwa)
	if stary then
		stary:Destroy()
	end
	local w = r.bryla:Clone()
	w.Name = nazwa
	w.Size = r.wielkosc
	w.Color = r.kolor
	w:SetAttribute("Numer", NUMER[nazwa])
	w:SetAttribute("Promien", r.rozmiar / 2) -- zderzenia u gracza (RS.MobCollision)
	w:SetAttribute("Ciezki", r.ciezki == true)
	w:SetAttribute("Mob", true)
	w:SetAttribute("Czesci", #w:GetDescendants()) -- MobyWidok: na tyle czeka, zanim użyje wzoru
	w.Parent = wzory
	ustawTempo(nazwa)
end
do
	local nazwy = {}
	for nazwa in M.RODZAJE do
		table.insert(nazwy, nazwa)
	end
	table.sort(nazwy)
	assert(#nazwy < 64, "numer rodzaju musi się zmieścić w 6 bitach bajtu rodzaju (MobyRuch)")
	wzory.Name = "MobyWzory"
	wzory:ClearAllChildren()
	for i, nazwa in nazwy do
		NUMER[nazwa] = i
		ustawWzor(nazwa)
	end
	wzory.Parent = RepS
end
local SIEC_CO = 0.05 -- 20 razy na sekundę
local SIEC_SKALA = 32 -- pozycja w 1/32 studsa (mapa ma ±640, mieści się do ±1023)
local NA_PAKIET = 64 -- 10 bajtów na moba; pakiet bez gwarancji może mieć najwyżej 900 bajtów
local doWysylki, nrWysylki = 0, 0
-- usun i blysk niosą też broń: do numeru moba (do 65535) dochodzi 65536 razy jej miejsce na liście
local WEAPON_CODE: { [string]: number } = setmetatable({}, { __index = function() return 0 end }) :: any
for i, weapon in MobSignals.WEAPONS do
	WEAPON_CODE[weapon] = i * 65536
end
local zdarzenia = { usun = {}, blysk = {}, rzut = {}, wszystko = false }
local function idMoba(d)
	return d.nr % 65536
end

-- moby, które się ruszyły (albo nie były wysłane od sekundy); dalekie co 4. raz.
-- Bajt rodzaju: numer rodzaju (1-63) + 64, gdy mob wychodzi z ziemi, + 128, gdy jest daleko od graczy.
-- Wychodzący mob idzie w każdym pakiecie przez pierwsze 0,2 s (pakiet może zginąć), a jego wychodzenie liczy się
-- od czasu pierwszego pakietu, w którym był: ten sam czas ma gracz, więc obaj kończą wychodzenie razem.
local function wyslijRuch(dt, lista)
	doWysylki -= dt
	if doWysylki > 0 then
		return
	end
	doWysylki = math.max(doWysylki + SIEC_CO, 0)
	nrWysylki += 1
	local zegar = os.clock()
	local teraz = workspace:GetServerTimeNow()
	local wybrane, n = {}, 0
	for _, e in lista do
		local d = e.d
		if d.daleko and (nrWysylki + d.nr) % 4 ~= 0 then
			continue
		end
		local qx = math.clamp(math.round(d.x * SIEC_SKALA), -32768, 32767)
		local qy = math.clamp(math.round(d.dol * SIEC_SKALA), -32768, 32767)
		local qz = math.clamp(math.round(d.z * SIEC_SKALA), -32768, 32767)
		local qo = math.round((e.kat or 0) / (2 * math.pi) * 256) % 256
		local qf = if d.wychodzi then 64 else 0
		local swiezy = d.wychodzi and (d.wychodziStart == nil or teraz - d.wychodziStart < 0.2)
		if qx ~= d.qx or qy ~= d.qy or qz ~= d.qz or qo ~= d.qo or qf ~= d.qf or swiezy or zegar - (d.wyslano or 0) >= 1 then
			d.qx, d.qy, d.qz, d.qo, d.qf, d.wyslano = qx, qy, qz, qo, qf, zegar
			if d.wychodzi and not d.wychodziStart then
				d.wychodziStart = teraz
			end
			n += 1
			wybrane[n] = d
		end
	end
	local i = 1
	while i <= n do
		local ile = math.min(NA_PAKIET, n - i + 1)
		local b = buffer.create(8 + ile * 10)
		buffer.writef64(b, 0, teraz)
		for j = 0, ile - 1 do
			local d = wybrane[i + j]
			local o = 8 + j * 10
			buffer.writeu16(b, o, idMoba(d))
			buffer.writeu8(b, o + 2, NUMER[d.rodzaj] + d.qf + (if d.daleko then 128 else 0))
			buffer.writei16(b, o + 3, d.qx)
			buffer.writei16(b, o + 5, d.qy)
			buffer.writei16(b, o + 7, d.qz)
			buffer.writeu8(b, o + 9, d.qo)
		end
		RUCH:FireAllClients(b)
		i += ile
	end
end

local function wyslijZdarzenia()
	local z = zdarzenia
	if #z.usun > 0 or next(z.blysk) or #z.rzut > 0 or z.wszystko then
		local blyski = {}
		for id, code in z.blysk do
			table.insert(blyski, id + code)
		end
		zdarzenia = { usun = {}, blysk = {}, rzut = {}, wszystko = false }
		ZDARZENIA:FireAllClients(z.usun, blyski, z.rzut, z.wszystko)
	end
end
local zebra = {} -- lecące żebra: { czesc, poz, kier, r, przelecial }
local czasStartu = os.clock()
local nietykalnyDo = {} -- [Player] = czas

local function zywiGracze()
	local lista = {}
	for _, g in Players:GetPlayers() do
		local postac = g.Character
		local hum = postac and postac:FindFirstChildOfClass("Humanoid")
		local hrp = postac and postac:FindFirstChild("HumanoidRootPart")
		if hum and hrp and hum.Health > 0 then
			-- feet: wysokość stóp; postacie mają różne nogi
			local legs = hrp.Size.Y / 2 + hum.HipHeight + (if hum.RigType == Enum.HumanoidRigType.R6 then 2 else 0)
			table.insert(lista, { gracz = g, hum = hum, hrp = hrp, feet = hrp.Position.Y - legs })
		end
	end
	return lista
end

function M.czas()
	return os.clock() - czasStartu
end

-- BETA (panel admina): przesuwa zegar gry do przodu, razem z trudnością i tempem pojawiania się
function M.dodajCzas(sekundy)
	czasStartu -= sekundy
end

function M.liczba()
	local n = 0
	for _ in moby do
		n += 1
	end
	return n
end

-- czy mob jeszcze wychodzi z ziemi (wtedy stoi, nie rani i nie atakuje; trafić go można)
function M.wychodzi(mob)
	local d = moby[mob]
	return d ~= nil and d.wychodzi == true
end

-- zdrowie moba, który pojawia się w sekundzie t: z czasem moby są twardsze
-- i przy ilu żywych graczach
local function pelneHp(r, t, players)
	local waves = BalanceConfig.WAVES
	local growth = if r.final then MobSpawner.growth(waves, t, "health") else 1
	return r.hp * growth * (1 + t / waves.healthEvery) * MobSpawner.toughness(waves, players, r.golem == true or r.king == true)
end
local playersAlive = 1 -- ustawia krok

local licznikMobow = 0 -- kolejność pojawiania się (najstarszy = najmniejszy nr)
-- the bar at the top of the screen
local function showHealth(d)
	if M.RODZAJE[d.rodzaj].king then
		BossHealth.set(idMoba(d), "BONE KING", d.hp, d.pelne)
	end
end

-- look = który model golema (miejsce w GolemConfig.LOOKS), nil = losowy
local function stworz(nazwa, pozycja, look)
	local r = M.RODZAJE[nazwa]
	local t = M.czas()
	local hp = pelneHp(r, t, playersAlive)
	local p = r.bryla:Clone() -- zakotwiczony, bez kolizji i cienia (ustawione we wzorze)
	p.Name = nazwa
	p.Size = r.wielkosc
	p.Color = r.kolor
	local grunt = Mapa.wysokosc(pozycja.X, pozycja.Z)
	p.CFrame = CFrame.new(pozycja.X, grunt, pozycja.Z) * r.srodek
	p:SetAttribute("Mob", true)
	p.Parent = folder
	-- dol = wysokość spodu moba (podłoga albo grzbiet innego moba, na który się wspiął);
	-- vy = prędkość spadania (0, gdy stoi albo się wspina); wychodzi = jeszcze wychodzi z ziemi
	-- (wychodziStart = czas serwera pierwszego pakietu z tym mobem, ustawia go wyslijRuch)
	licznikMobow += 1
	while look and GolemConfig.look(licznikMobow % 65536) ~= GolemConfig.LOOKS[look] do
		licznikMobow += 1 -- wygląd wynika z numeru (idMoba), więc bierze najbliższy numer z tym wyglądem
	end
	-- pelne = zdrowie na początku, powstal = sekunda gry, w której się pojawił, players = ilu graczy wtedy żyło (M.refresh)
	moby[p] = {
		rodzaj = nazwa, hp = hp, pelne = hp, powstal = t, players = playersAlive, nastepnyAtak = 0, dol = grunt, vy = 0, nr = licznikMobow,
		x = pozycja.X, z = pozycja.Z, wychodzi = true,
	}
	showHealth(moby[p])
	return p
end

-- crit = trafienie krytyczne: zmienia tylko wygląd liczby. weapon = nazwa broni z MobSignals.WEAPONS (albo nil): gracze rysują
-- po niej iskry i rozcięcie. Zwraca true, gdy mob zginął, false, gdy żyje, nil, gdy już go nie było
function M.obrazenia(mob, ile, zabojca, crit, weapon)
	local d = moby[mob]
	if not d then
		return nil
	end
	if d.king and d.king.under then
		return false -- the Bone King goes under the ground: whatever was flying at him misses
	end
	if zabojca and zabojca:GetAttribute("Admin_JedenHit") then
		ile = math.huge -- panel admina: zabijanie na 1 hita
	end
	DamageNumbers.dealt(zabojca, idMoba(d), if ile == math.huge then d.hp else ile, crit)
	d.hp -= ile
	if d.hp <= 0 then
		local poz = mob.Position
		moby[mob] = nil
		table.insert(zdarzenia.usun, idMoba(d) + WEAPON_CODE[weapon or ""])
		mob:Destroy()
		if M.RODZAJE[d.rodzaj].king then
			BoneKingBrain.died(idMoba(d)) -- the players see him fall apart
			BossHealth.died(idMoba(d))
		end
		M.Zabity:Fire(mob, d.rodzaj, poz, zabojca)
		return true
	end
	showHealth(d)
	zdarzenia.blysk[idMoba(d)] = WEAPON_CODE[weapon or ""] -- krótki błysk u graczy (MobyWidok)
	return false
end

-- siatka mobów do szukania w promieniu (bronie pytają wiele razy na klatkę); budowana raz na klatkę w krok
local SIATKA_KOM = 8
local SIATKA_ZAPAS = 1 -- + największy promień moba: przesunięcie środka bryły od punktu na ziemi (liczy zmierzMoby)
local siatkaMobow = nil -- [klucz] = { mob, ... }; nil = jeszcze nie zbudowana
local function kluczSiatki(ix, iz)
	return (ix + 2048) * 4096 + (iz + 2048)
end
local function zbudujSiatke(lista)
	local s = {}
	for _, e in lista do
		local k = kluczSiatki(math.floor(e.d.x / SIATKA_KOM), math.floor(e.d.z / SIATKA_KOM))
		local l = s[k]
		if not l then
			l = {}
			s[k] = l
		end
		l[#l + 1] = e.mob
	end
	siatkaMobow = s
end

function M.wPromieniu(pozycja, promien)
	local wynik = {}
	local zasieg = promien + SIATKA_ZAPAS
	if not siatkaMobow or zasieg > 150 then
		for mob, d in moby do
			if not (d.king and d.king.under) and (mob.Position - pozycja).Magnitude <= promien + M.RODZAJE[d.rodzaj].rozmiar / 2 then
				table.insert(wynik, mob)
			end
		end
		return wynik
	end
	for ix = math.floor((pozycja.X - zasieg) / SIATKA_KOM), math.floor((pozycja.X + zasieg) / SIATKA_KOM) do
		for iz = math.floor((pozycja.Z - zasieg) / SIATKA_KOM), math.floor((pozycja.Z + zasieg) / SIATKA_KOM) do
			local l = siatkaMobow[kluczSiatki(ix, iz)]
			if l then
				for _, mob in l do
					local d = moby[mob] -- zabity w tej klatce już go nie ma
					if d and not (d.king and d.king.under) and (mob.Position - pozycja).Magnitude <= promien + M.RODZAJE[d.rodzaj].rozmiar / 2 then
						table.insert(wynik, mob)
					end
				end
			end
		end
	end
	return wynik
end

function M.wyczysc()
	for mob in moby do
		mob:Destroy()
	end
	table.clear(moby)
	BossHealth.clear()
	zdarzenia.wszystko = true
	for _, z in zebra do
		z.czesc:Destroy()
	end
	table.clear(zebra)
end

---------------------------------------------------------------- ataki szkieletów i mumii

-- Zderzenia z graczem: gracza zatrzymuje na mobach jego własny skrypt (RS.MobCollision), a tutaj lekkie moby schodzą mu
-- z drogi (krok, koniec punktu 3).
local PLAYER_TALL = 5 -- studsy od stóp gracza do głowy
local SLIP_FROM = 3 -- gdy gracz idzie choć tak szybko, odpychany mob ucieka też na bok

-- Te same liczby rysuje HITBOXES w panelu admina (StarterPlayerScripts.AdminHitboxes).
-- Postać gracza (R15): ok. 1,2 studsa od środka do boku, czubek głowy ok. 3,5 nad HumanoidRootPart.
M.HITBOX = {
	player = {
		radius = 1.4, -- promień postaci + 0,2 zapasu
		underFeet = 0.5, -- tyle pod stopami (stanie na głowie moba to też dotyk)...
		above = 3.3, -- ...i tyle nad HumanoidRootPart
		solid = MovementConfig.MOB_GAP,
		tall = PLAYER_TALL,
	},
	rib = 1.7, -- lecące żebro trafia, gdy jest w poziomie tak blisko środka postaci...
	ribHeight = 3.3, -- ...a w pionie tak
}
local DOTYK = M.HITBOX.player
M.DOTYK_CZAS = 0.1 -- tyle sekund musi trwać dotyk, zanim zrani

-- gracz, którego teraz nic nie rani ani nie odpycha; ustawia to SSS.Ataki
M.isSafe = function(_: Player): boolean
	return false
end

-- skad = punkt, od którego cios lekko odpycha gracza; zawsze = także w chwili nietykalności po innym ciosie (uderzenie golema
-- w ziemię)
local function zran(cel, ile, skad, zawsze)
	local g = cel.gracz
	if M.isSafe(g) then
		return -- wybiera kartę, a gra idzie dalej, bo nie jest sam
	end
	if os.clock() < (nietykalnyDo[g] or 0) and not zawsze then
		return
	end
	nietykalnyDo[g] = os.clock() + BalanceConfig.PLAYER.immunity
	KNOCKBACK:FireClient(g, skad)
	if g:GetAttribute("Admin_Niesmiertelny") then
		return -- cios odpycha, ale nie rani
	end
	if cel.hum.Parent:FindFirstChildOfClass("ForceField") then
		return -- ochrona po odrodzeniu
	end
	local pancerz = math.min(g:GetAttribute("Pancerz") or 0, BalanceConfig.PLAYER.maxArmor)
	local obrazenia = ile * (1 - pancerz)
	local reszta = PlayerShield.absorb(g, obrazenia)
	cel.hum:TakeDamage(reszta)
	DamageNumbers.taken(g, reszta, obrazenia - reszta)
end

-- czy na prostej od a do b nie ma ziemi (sprawdza punkt co ok. 1 studsa)
local function czystyStrzal(a, b)
	local n = math.ceil((b - a).Magnitude)
	for i = 1, n do
		local p = a:Lerp(b, i / n)
		if p.Y < Mapa.wysokosc(p.X, p.Z) then
			return false
		end
	end
	return true
end

-- skąd wylatuje żebro: dłoń z przodu, na wysokości barku
local function dlon(d, r, kierunek)
	return Vector3.new(d.x, d.dol + 4 * r.skala, d.z) + kierunek * 1.6 * r.skala
end

-- BETA (panel admina, FREEZE MOBS): moby stoją tak, jak były w chwili kliknięcia (także w połowie ściany), i nie zaczynają
-- ataków; zaczęty rzut albo uderzenie golema się kończy. Nowe dalej wychodzą z ziemi, a mob bez podpory spada. Da się je
-- trafić i odepchnąć, a dotknięcie ich rani. Zatrzymane rozsuwa tylko mob, którego coś ruszyło (d.lagodnieDo).
local frozen = false -- krok czyta to z atrybutu Workspace

-- atak z dystansu; zwraca true, gdy mob właśnie rzuca (wtedy stoi w miejscu)
local function walka(mob, d, r, cel, odl, kierunek, dt, teraz)
	local a = d.akcja
	d.odrasta = math.max(0, (d.odrasta or 0) - dt * r.rzut.tempo) -- ile sekund brakuje do pełnej kości
	if a then
		d.akcjaCzas += dt * a.tempo
		if not d.trafil and d.akcjaCzas >= a.trafia then
			d.trafil = true
			local start = dlon(d, r, kierunek)
			local lot = cel.hrp.Position - start
			if lot.Magnitude > 0.01 then
				local c = r.zebro:Clone()
				c.CFrame = CFrame.new(start)
				c.Parent = folderZeber
				table.insert(zebra, { czesc = c, poz = start, kier = lot.Unit, r = a, przelecial = 0 })
			end
		end
		if d.akcjaCzas < (a.stoi or a.czas) then -- po rzucie rusza od razu, kość odrasta w marszu
			return true
		end
		d.akcja = nil
	end
	if frozen or d.wspinaSie or (d.vy or 0) ~= 0 then
		return false -- w powietrzu albo na ścianie nie atakuje
	end
	local nowa
	if odl <= r.rzut.zasieg and odl >= r.rzut.odZasiegu then
		d.nastepnyRzut = d.nastepnyRzut or teraz + math.random() * r.rzut.pierwszy
		if teraz >= d.nastepnyRzut and d.odrasta <= 0 then
			if czystyStrzal(dlon(d, r, kierunek), cel.hrp.Position) then
				nowa = r.rzut
				d.odrasta = r.rzut.czas
				d.nastepnyRzut = teraz + r.rzut.przerwaOd + math.random() * (r.rzut.przerwaDo - r.rzut.przerwaOd)
			else
				d.nastepnyRzut = teraz + 0.5
			end
		end
	end
	if not nowa then
		return false
	end
	d.akcja, d.akcjaCzas, d.trafil = nowa, 0, false
	mob:SetAttribute(nowa.atrybut, (mob:GetAttribute(nowa.atrybut) or 0) + 1)
	if nowa.atrybut == "Rzut" then
		table.insert(zdarzenia.rzut, idMoba(d)) -- klient (MobyWidok) ustawia atrybut, MobyAnimacje odtwarza rzut
	end
	return true
end

-- lot żeber: prosto, z obrotem; zatrzymuje je ziemia, trafiają tylko graczy
local function ruszZebra(dt, gracze)
	local czesci, ramki = {}, {}
	for i = #zebra, 1, -1 do
		local z = zebra[i]
		local droga = z.r.predkosc * dt
		local n = math.ceil(droga)
		local koniec = false
		for _ = 1, n do -- po najwyżej 1 studsie, żeby przy zacięciu nic nie przeskoczyć
			z.poz += z.kier * (droga / n)
			z.przelecial += droga / n
			if z.poz.Y < Mapa.wysokosc(z.poz.X, z.poz.Z) or z.przelecial >= z.r.lot then
				koniec = true
				break
			end
			for _, g in gracze do
				local v = g.hrp.Position - z.poz
				if v.X * v.X + v.Z * v.Z <= M.HITBOX.rib * M.HITBOX.rib and math.abs(v.Y) <= M.HITBOX.ribHeight then
					zran(g, z.r.obrazenia, z.poz - z.kier * z.przelecial) -- odpycha od miejsca rzutu
					koniec = true
					break
				end
			end
			if koniec then
				break
			end
		end
		if koniec then
			z.czesc:Destroy()
			table.remove(zebra, i)
		else
			table.insert(czesci, z.czesc)
			table.insert(ramki, CFrame.lookAt(z.poz, z.poz + z.kier) * CFrame.Angles(-z.przelecial * 0.4, 0, math.rad(90)))
		end
	end
	if #czesci > 0 then
		workspace:BulkMoveTo(czesci, ramki, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function ileRodzaju(nazwa)
	local n = 0
	for _, d in moby do
		if d.rodzaj == nazwa then
			n += 1
		end
	end
	return n
end

-- rodzaje, które mogą teraz same przyjść (dla MobSpawner)
local function rodzajeTeraz(t)
	local pula = {}
	for nazwa, r in M.RODZAJE do
		if r.waga and r.waga > 0 and t >= r.od and (not r.maxLosowo or ileRodzaju(nazwa) < r.maxLosowo) then
			table.insert(pula, { name = nazwa, weight = r.waga, cost = r.koszt or 1, from = r.od })
		end
	end
	return pula
end

---------------------------------------------------------------- przeszkody: drzewa, kamienie, krzaki, ruiny
-- Ozdoby mapy zamieniam raz (po starcie, kawałkami) na siatkę co 1 stud: komórka jest zajęta, gdy w jej
-- słupku coś stoi wyżej niż PRZ_STOPIEN nad ziemią i nie da się pod tym przejść (pod koronami drzew i łukami
-- można). Pamiętam wysokość wierzchu, a dla komórek do POLE_ZASIEG od przeszkody najbliższą zajętą komórkę
-- brzegową: z niej jest odstęp moba od przeszkody i kierunek odepchnięcia.
-- Mob, który wpada na przeszkodę, wybiera szybszą drogę: obchodzi ją bokiem albo się po niej wspina
-- (wspinanie WSPINANIE studsów/s, obejście liczone z wielkości przeszkody). Po wierzchu chodzi jak po ziemi.
local PRZ_STOPIEN = 1.2 -- niższe rzeczy (drobny gruz) mob po prostu przechodzi
local PRZ_PRZEJSCIE = 3 -- gdy pod czymś jest tyle wolnego miejsca nad ziemią, mob przechodzi pod spodem
local OBJAZD = 1.5 -- z takim zapasem mob zaczyna skręcać wzdłuż przeszkody
local POLE_ZASIEG = 6 -- >= promień największego moba + OBJAZD (liczy zmierzMoby)
local POLE_NAJWIECEJ = 20 -- ale nie dalej: pole dla całej mapy zajmuje pamięć; większy mob zachodzi na drzewa
M.PRZ_MAX_WSPIN = 8 -- na wyższe przeszkody (np. pnie drzew) mob się nie wspina, tylko je obchodzi
local KL = 8192
local function klucz(ix, iz)
	return (ix + 4096) * KL + (iz + 4096)
end
local function srodekKomorki(k)
	return k // KL - 4096 + 0.5, k % KL - 4096 + 0.5
end
local zajete = {} -- [komórka] = wysokość wierzchu przeszkody
local najblizsza = {} -- [komórka] = najbliższa zajęta komórka brzegowa (tylko w zasięgu POLE_ZASIEG)
local wielkosc = {} -- [komórka brzegowa] = promień całej przeszkody (koło o tym samym polu)
local wyjscie = {} -- [zajęta komórka] = najbliższa wolna (liczona, gdy potrzebna)
local przeszkodyGotowe = false

local brzeg = {} -- komórki brzegowe wszystkich przeszkód (klucze wielkosc)
-- pole najblizsza wokół brzegu, kawałkami; gdy moby urosną, liczy się od nowa obok starego
local poleSieLiczy = false
local function zbudujPole()
	if poleSieLiczy then
		return -- samo zauważy, że zasięg urósł
	end
	poleSieLiczy = true
	repeat
		local R = POLE_ZASIEG
		local pole = if przeszkodyGotowe then {} else najblizsza
		local odl2 = {}
		local naraz = math.max(1, 400 * 121 // (R * R)) -- 400 komórek brzegu na klatkę przy zasięgu 11
		for n, k in brzeg do
			for dx = -R, R do
				for dz = -R, R do
					local d2 = dx * dx + dz * dz
					if d2 <= R * R then
						local k2 = k + dx * KL + dz
						local s = odl2[k2]
						if not s or d2 < s then
							odl2[k2] = d2
							pole[k2] = k
						end
					end
				end
			end
			if n % naraz == 0 then
				task.wait()
			end
		end
		najblizsza = pole
	until POLE_ZASIEG <= R
	poleSieLiczy = false
end

local function zbudujPrzeszkody()
	local mapa = workspace:FindFirstChild("Mapa")
	local ozdoby = mapa and mapa:FindFirstChild("Ozdoby")
	if not ozdoby then
		return
	end
	local czesci, niskie = {}, {}
	for _, p in ozdoby:GetDescendants() do
		if p:IsA("BasePart") and p.CanCollide and p.CanQuery then
			table.insert(czesci, p)
			local cf, s = p.CFrame, p.Size
			local r, g, l = cf.RightVector, cf.UpVector, cf.LookVector
			local ey = (math.abs(r.Y) * s.X + math.abs(g.Y) * s.Y + math.abs(l.Y) * s.Z) / 2
			if cf.Y - ey < Mapa.wysokosc(cf.X, cf.Z) + PRZ_PRZEJSCIE then -- korony drzew wiszą wyżej
				local ex = (math.abs(r.X) * s.X + math.abs(g.X) * s.Y + math.abs(l.X) * s.Z) / 2
				local ez = (math.abs(r.Z) * s.X + math.abs(g.Z) * s.Y + math.abs(l.Z) * s.Z) / 2
				table.insert(niskie, { cf.X - ex, cf.X + ex, cf.Z - ez, cf.Z + ez })
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = czesci
	local sprawdzone, licznik = {}, 0
	for _, b in niskie do
		for ix = math.floor(b[1]), math.floor(b[2]) do
			for iz = math.floor(b[3]), math.floor(b[4]) do
				local k = klucz(ix, iz)
				if not sprawdzone[k] then
					sprawdzone[k] = true
					local x, z = ix + 0.5, iz + 0.5
					local g = Mapa.wysokosc(x, z)
					local w = workspace:Raycast(Vector3.new(x, g + 150, z), Vector3.new(0, -(150 - PRZ_STOPIEN), 0), params)
					if w then
						local zajeta = true
						if w.Position.Y > g + PRZ_PRZEJSCIE then
							-- wysoko: może to korona albo łuk; promień od dołu nie trafi, gdy zaczyna się w środku bryły
							local pod = workspace:Raycast(Vector3.new(x, g + 0.3, z), Vector3.new(0, w.Position.Y - g - 0.3, 0), params)
							zajeta = not (pod and pod.Position.Y > g + PRZ_PRZEJSCIE)
						end
						if zajeta then
							-- drzewo liczy się w całości na wysokość pnia, żeby moby nie wchodziły na korzenie i niskie gałęzie
							local pien = w.Instance
							zajete[k] = if pien.Parent.Name == "Drzewo" then pien.Position.Y + pien.Size.Y / 2 else w.Position.Y
						end
					end
					licznik += 1
					if licznik % 3000 == 0 then
						task.wait()
					end
				end
			end
		end
	end
	-- dziury i szczeliny po 1 stud (np. w liściach krzaków) zapełniam, żeby moby nie wpadały w kieszenie
	for _ = 1, 2 do
		local dodac = {}
		for k in zajete do
			for _, s in { KL, -KL, 1, -1 } do
				local b = k + s
				if not zajete[b] and not dodac[b] then
					local l, p, g, d = zajete[b - KL], zajete[b + KL], zajete[b - 1], zajete[b + 1]
					local n = (if l then 1 else 0) + (if p then 1 else 0) + (if g then 1 else 0) + (if d then 1 else 0)
					if n >= 3 or (l and p) or (g and d) then
						dodac[b] = math.max(l or -math.huge, p or -math.huge, g or -math.huge, d or -math.huge)
					end
				end
			end
		end
		for b, t in dodac do
			zajete[b] = t
		end
	end
	-- brzeg (zajęta komórka z wolną sąsiadką) i wielkość każdej przeszkody (spójne kawałki)
	local odwiedzone = {}
	for k in zajete do
		if not odwiedzone[k] then
			local kolejka, czesc, i = { k }, {}, 1
			odwiedzone[k] = true
			while kolejka[i] do
				local a = kolejka[i]
				i += 1
				for _, s in { KL, -KL, 1, -1 } do
					local b = a + s
					if zajete[b] then
						if not odwiedzone[b] then
							odwiedzone[b] = true
							table.insert(kolejka, b)
						end
					elseif czesc[a] == nil then
						czesc[a] = true
					end
				end
			end
			local r = math.sqrt((i - 1) / math.pi)
			for a in czesc do
				wielkosc[a] = r
				table.insert(brzeg, a)
			end
		end
	end
	zbudujPole()
	przeszkodyGotowe = true
end
M.zbudujPrzeszkody = zbudujPrzeszkody

-- wszystko, co zależy od rozmiarów mobów
local KOM = 0 -- komórka siatki do rozdzielania mobów w krok: >= średnica zwykłych mobów + ZAPAS
local ZAPAS = 1.5
local function zmierzMoby()
	SIATKA_ZAPAS, KOM = 1, 4 * M.MOB_SCALE
	local zasieg = POLE_ZASIEG
	for _, r in M.RODZAJE do
		SIATKA_ZAPAS = math.max(SIATKA_ZAPAS, r.rozmiar / 2 + math.max(1, r.skala / M.MOB_SCALE))
		zasieg = math.max(zasieg, math.ceil(r.rozmiar / 2 + OBJAZD))
		if not r.ciezki then
			KOM = math.max(KOM, r.rozmiar + ZAPAS)
		end
	end
	POLE_ZASIEG = math.min(zasieg, POLE_NAJWIECEJ)
end
zmierzMoby()

-- BETA (panel balansu, SSS.Balance): rodzaj times razy większy niż z liczb w RODZAJE, razem z żywymi mobami. Osobną liczbą jest
-- r.rozmiar (szerokość do zderzeń i trafień): kto ją zmienia, też woła resize.
function M.resize(kind, times)
	local r, poprzedni = M.RODZAJE[kind], POLE_ZASIEG
	ustawBryle(r, times)
	ustawWzor(kind) -- MobyWidok podmienia wtedy kopie u graczy
	for mob, d in moby do
		if d.rodzaj == kind then
			mob.Size = r.wielkosc
		end
	end
	zmierzMoby()
	if POLE_ZASIEG > poprzedni and przeszkodyGotowe then
		task.spawn(zbudujPole)
	end
end

-- BETA (panel balansu): po zmianie innych liczb mobów. Żywym zostaje ta sama część zdrowia, a stare odczekiwania
-- na cios, rzut i uderzenie już się nie liczą
function M.refresh()
	for _, d in moby do
		local pelne = pelneHp(M.RODZAJE[d.rodzaj], d.powstal, d.players)
		d.hp *= pelne / d.pelne
		d.pelne = pelne
		showHealth(d)
		d.nastepnyAtak, d.nastepnyRzut = 0, nil
		if d.golem then
			d.golem.rest = math.min(d.golem.rest, GolemConfig.FIRST_REST)
		end
		if d.king then
			d.king.rest = math.min(d.king.rest, BoneKingConfig.FIGHT.FIRST_REST)
		end
	end
	table.clear(nietykalnyDo)
	for nazwa in M.RODZAJE do
		ustawTempo(nazwa)
	end
end

-- najbliższa wolna komórka dla komórki w środku przeszkody (pierścieniami coraz dalej)
local function szukajWyjscia(k)
	local ix, iz = k // KL - 4096, k % KL - 4096
	for r = 1, 12 do
		local best, bd = nil, math.huge
		for dx = -r, r do
			for dz = -r, r do
				if math.max(math.abs(dx), math.abs(dz)) == r then
					local k2 = klucz(ix + dx, iz + dz)
					local d2 = dx * dx + dz * dz
					if not zajete[k2] and d2 < bd then
						best, bd = k2, d2
					end
				end
			end
		end
		if best then
			wyjscie[k] = best
			return best
		end
	end
	wyjscie[k] = k
	return k
end

-- odstęp punktu od najbliższej przeszkody (od jej brzegu), kierunek od przeszkody i wysokość jej wierzchu;
-- nil = żadnej przeszkody w pobliżu
local function przeszkoda(x, z)
	local n = najblizsza[klucz(math.floor(x), math.floor(z))]
	if not n then
		return nil
	end
	local cx, cz = srodekKomorki(n)
	local vx, vz = x - cx, z - cz
	local L = math.sqrt(vx * vx + vz * vz)
	if L < 0.001 then
		return -0.5, 1, 0, zajete[n]
	end
	return L - 0.5, vx / L, vz / L, zajete[n]
end

local function wolneOdPrzeszkod(x, z, promien)
	if zajete[klucz(math.floor(x), math.floor(z))] then
		return false
	end
	local wolne = przeszkoda(x, z)
	return wolne == nil or wolne >= promien
end

-- czy obok punktu ziemia nie opada urwiskiem: mob wychodzi z ziemi, więc przy krawędzi wyższego kafelka
-- wystawałby ze ściany (rampa opada najwyżej ok. 1 stud na stud, więc przechodzi)
local function bezUrwiska(x, z, margines)
	local h = Mapa.wysokosc(x, z)
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		if h - Mapa.wysokosc(x + c[1] * margines, z + c[2] * margines) > 1.5 * margines then
			return false
		end
	end
	return true
end

-- dokąd gracz ostatnio biegnie: [Player] = wektor o długości do 4, po ok. pół sekundy biegu 1, po dwóch sekundach 4;
-- gdy stoi, powoli wraca do zera. Krótki skok w bok niewiele zmienia.
local bieg = {}
local function zapamietajBieg(gracze, dt)
	local nowe = {}
	for _, g in gracze do
		local v = g.hrp.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		local b = bieg[g.gracz] or Vector3.zero
		if v.Magnitude < 4 then
			b *= math.exp(-dt)
		else
			b += v.Unit * 2 * dt
			if b.Magnitude > 4 then
				b = b.Unit * 4
			end
		end
		nowe[g.gracz] = b
	end
	bieg = nowe
end

-- kierunek od gracza do nowego moba: gdy gracz od chwili biegnie w jedną stronę, częściej przed nim
local function kierunekPojawienia(b)
	local dokad = math.random() * math.pi * 2
	local przewaga = math.clamp((b.Magnitude - 1) / 3, 0, M.SPAWN_AHEAD_BIAS)
	if przewaga <= 0.1 then
		return dokad
	end
	local wprzod = 1 - 2 * math.random() ^ (przewaga * 10) -- od 1 (prosto przed nim) do -1 (za nim)
	local bok = math.sqrt(math.max(0, 1 - wprzod * wprzod)) * math.cos(dokad)
	return math.atan2(b.Z, b.X) + math.atan2(bok, wprzod)
end

-- losowy punkt na okręgu wokół gracza, ale tylko na mapie (z odstępem od krawędzi na promień moba).
-- Gracz w rogu mapy ma na niej co najmniej ćwierć okręgu, więc kilkanaście prób wystarcza;
-- nil = nic się nie znalazło (np. gracz spadł poza mapę) i tym razem mob się nie pojawia.
local ODSTEP_CIEZKICH = 6 -- tyle studsów między bryłami dwóch golemów; ręce wystają poza bryłę
local function zDalaOdCiezkich(x, z, r) -- żeby golem nie wyszedł z ziemi w innym golemie
	for _, d in moby do
		local o = M.RODZAJE[d.rodzaj]
		local min = (r.rozmiar + o.rozmiar) / 2 + ODSTEP_CIEZKICH
		if o.ciezki and (d.x - x) * (d.x - x) + (d.z - z) * (d.z - z) < min * min then
			return false
		end
	end
	return true
end

local function punktNaOkregu(cel, r)
	local margines = r.rozmiar / 2 + 1
	local stoi = cel.hrp.Position
	local dobiegnie = stoi + cel.hrp.AssemblyLinearVelocity * Vector3.new(1, 0, 1) * M.SPAWN_AHEAD_TIME
	local dalej = math.clamp(1 + M.czas() / 60 * M.SPAWN_FARTHER, 1, math.max(1, M.SPAWN_FARTHEST))
	for proba = 1, 30 do
		-- biegnie w stronę krawędzi mapy i tam nie ma miejsca: druga połowa prób równo wokół miejsca, gdzie stoi
		local przed = proba <= 15
		local kat = kierunekPojawienia(if przed then bieg[cel.gracz] or Vector3.zero else Vector3.zero)
		-- odległość losowa: zwykle 100-120, czasem bliżej (do POJAWIANIE_OD)
		local u = math.random()
		local daleko = (M.POJAWIANIE_OD + (M.PROMIEN_POJAWIANIA + 10 - M.POJAWIANIE_OD) * (1 - u * u)) * dalej
		local p = (if przed then dobiegnie else stoi) + Vector3.new(math.cos(kat) * daleko, 0, math.sin(kat) * daleko)
		local odGracza = ((p - stoi) * Vector3.new(1, 0, 1)).Magnitude
		if odGracza >= math.min(25, M.POJAWIANIE_OD) and naMapie(p.X, p.Z, margines) and wolneOdPrzeszkod(p.X, p.Z, margines) and bezUrwiska(p.X, p.Z, margines)
			and (not r.ciezki or zDalaOdCiezkich(p.X, p.Z, r)) then
			return p
		end
	end
	return nil
end

local function pojaw(nazwa, cel, look) -- false = nie było miejsca
	local p = punktNaOkregu(cel, M.RODZAJE[nazwa])
	if p then
		stworz(nazwa, p, look)
	end
	return p ~= nil
end

-- daleki mob przenosi się w pobliże gracza (tak jak przy pojawianiu się) i znów wychodzi z ziemi;
-- zostaje tym samym mobem (zdrowie, rodzaj, exp, numer u graczy). false = tym razem nie było miejsca
local function przenies(mob, d, cel)
	local r = M.RODZAJE[d.rodzaj]
	local p = punktNaOkregu(cel, r)
	if not p then
		return false
	end
	local grunt = Mapa.wysokosc(p.X, p.Z)
	d.x, d.z, d.dol, d.vy = p.X, p.Z, grunt, 0
	d.daleko, d.szybko, d.akcja, d.wspinaSie, d.dotykOd, d.lagodnieDo = false, false, nil, false, nil, nil
	d.pietro, d.podpory, d.wspinaDo, d.bokDo, d.postepCzas, d.zawrocil = 1, 0, nil, nil, nil, 0
	d.wychodzi, d.wychodziStart, d.lost, d.king = true, nil, false, nil
	mob.CFrame = CFrame.new(p.X, grunt, p.Z) * r.srodek
	return true
end

-- BETA (panel admina): count mobów obok gracza, najpierw przed nim i na jego poziomie; zwraca, ile się zmieściło
function M.spawnNear(kind, origin, look, count)
	local r = M.RODZAJE[kind]
	local alive = 0
	for _, d in moby do
		if d.rodzaj == kind then
			alive += 1
		end
	end
	count = math.min(count, M.MAX_MOBOW - M.liczba(), (r.maxNaraz or math.huge) - alive)
	local margin = r.rozmiar / 2 + 1
	local ground = Mapa.wysokosc(origin.X, origin.Z)
	local frontAngle = math.atan2(look.Z, look.X)
	local spots = {}
	local function isFree(x, z, sameLevel)
		if not naMapie(x, z, margin) or not wolneOdPrzeszkod(x, z, margin) then
			return false
		end
		local h = Mapa.wysokosc(x, z)
		if sameLevel and math.abs(h - ground) > 6 then
			return false
		end
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do -- nie w ścianie i nie nad urwiskiem (rampa może być)
			if math.abs(Mapa.wysokosc(x + c[1] * margin, z + c[2] * margin) - h) > 2 * margin then
				return false
			end
		end
		for _, s in spots do
			if (s - Vector3.new(x, 0, z)).Magnitude < 2 * margin then
				return false
			end
		end
		return true
	end
	for _, sameLevel in { true, false } do
		for dist = 14 + margin, 70, 2 * margin do
			for i = 0, 15 do
				if #spots >= count then
					break
				end
				local angle = frontAngle + (if i % 2 == 0 then 1 else -1) * math.ceil(i / 2) * math.pi / 8 -- od przodu na boki
				local x, z = origin.X + math.cos(angle) * dist, origin.Z + math.sin(angle) * dist
				if isFree(x, z, sameLevel) then
					table.insert(spots, Vector3.new(x, 0, z))
				end
			end
		end
	end
	for _, s in spots do
		stworz(kind, s)
	end
	return #spots
end

-- a boss that somebody has called: exactly here, with his full strength; nil = it did not come.
-- wait = seconds more before his first attack, so that several of them do not strike together
function M.spawnBoss(kind, position, wait)
	local r = M.RODZAJE[kind]
	if #zywiGracze() == 0 or not naMapie(position.X, position.Z, r.rozmiar / 2) or ileRodzaju(kind) >= r.maxNaraz then
		return nil
	end
	local mob = stworz(kind, position)
	moby[mob].wait = wait
	return mob
end

-- tyle o świecie musi wiedzieć GolemBrain
local SWIAT_GOLEMA = { ground = Mapa.wysokosc, onMap = naMapie, gap = przeszkoda, hurt = zran }
-- and BoneKingBrain; summon = one enemy comes out of the ground here, nil = no room
local KING_WORLD = {
	ground = Mapa.wysokosc, hurt = zran,
	summon = function(kind, x, z)
		local margin = M.RODZAJE[kind].rozmiar / 2 + 1
		if M.liczba() >= M.MAX_MOBOW or not naMapie(x, z, margin) or not wolneOdPrzeszkod(x, z, margin) or not bezUrwiska(x, z, margin) then
			return nil
		end
		return stworz(kind, Vector3.new(x, 0, z))
	end,
	alive = function(mob)
		return moby[mob] ~= nil
	end,
	-- where the king `d` can jump out of the ground: at x, z or close to it. Not into another big enemy
	exit = function(d, x, z)
		local own = M.RODZAJE[d.rodzaj].rozmiar / 2
		local margin = own + 1
		local big = {}
		for _, o in moby do
			if o ~= d and M.RODZAJE[o.rodzaj].ciezki then
				table.insert(big, o)
			end
		end
		local function free(px, pz)
			if not naMapie(px, pz, margin) or not wolneOdPrzeszkod(px, pz, margin) then
				return false
			end
			local h = Mapa.wysokosc(px, pz)
			for i = 0, 7 do
				local angle = i * math.pi / 4
				if math.abs(Mapa.wysokosc(px + math.cos(angle) * margin, pz + math.sin(angle) * margin) - h) > BoneKingConfig.FIGHT.FLAT then
					return false
				end
			end
			for _, o in big do
				local ox, oz = o.x, o.z
				if o.king and o.king.out then -- another king is on his way there
					ox, oz = o.king.out.X, o.king.out.Z
				end
				if (ox - px) ^ 2 + (oz - pz) ^ 2 < (own + M.RODZAJE[o.rodzaj].rozmiar / 2) ^ 2 then
					return false
				end
			end
			return true
		end
		for _, ring in { 0, 4, 8, 11 } do -- not farther: the player should be in the red circle
			for i = 1, if ring == 0 then 1 else 12 do
				local angle = i * math.pi / 6
				local px, pz = x + math.cos(angle) * ring, z + math.sin(angle) * ring
				if free(px, pz) then
					return Vector3.new(px, Mapa.wysokosc(px, pz), pz)
				end
			end
		end
		return nil
	end,
}

---------------------------------------------------------------- pętla
-- pismo trudności: o taką część więcej mobów i szybciej (atrybut Difficulty, liczy go SSS.PlayerStats)
local function trudnosc(cel)
	return cel.gracz:GetAttribute("Difficulty") or 0
end
-- przy kim pojawia się następny mob: kto wziął pismo trudności, przy tym pojawia się ich odpowiednio więcej
local function losujGracza(gracze)
	local suma = 0
	for _, g in gracze do
		suma += 1 + trudnosc(g)
	end
	local x = math.random() * suma
	for _, g in gracze do
		x -= 1 + trudnosc(g)
		if x <= 0 then
			return g
		end
	end
	return gracze[#gracze]
end

local spawner = MobSpawner.new()
M.extraGolems = 0 -- o tyle więcej golemów przychodzi o każdej ich porze (razem żyje najwyżej maxNaraz); po śmierci wszystkich znowu 0

M.pauza = false -- true = moby stoją (np. gdy gracz, który gra sam, wybiera kartę)

local pauzaByla = false
local pusto = true -- nikt nie żyje
local function krok(dt)
	if M.pauza ~= pauzaByla then
		pauzaByla = M.pauza
		workspace:SetAttribute("MobyPauza", M.pauza) -- klient zatrzymuje animacje mobów
	end
	if M.pauza then
		czasStartu += dt -- czas gry nie leci w pauzie
		for _, d in moby do
			if d.wychodziStart then
				d.wychodziStart += dt -- wychodzenie z ziemi też czeka (u gracza tak samo)
			end
		end
		return
	end
	local gracze = zywiGracze()
	if #gracze == 0 then
		-- nikt nie żyje: czyścimy i zaczynamy od nowa
		if next(moby) or #zebra > 0 then
			M.wyczysc()
		end
		siatkaMobow = nil
		czasStartu = os.clock()
		spawner = MobSpawner.new()
		M.extraGolems = 0
		if not pusto then
			pusto = true
			M.NewRun:Fire()
		end
		return
	end
	pusto = false
	playersAlive = #gracze
	PlayerShield.step(dt)
	local t = M.czas()
	local freeze = workspace:GetAttribute("Admin_FreezeMobs") == true
	if freeze and not frozen then
		for _, d in moby do
			if (d.lagodnieDo or 0) > os.clock() then
				d.lagodnieDo, d.wasFar = nil, true -- dokończy rozsuwanie, gdy ruszy
			end
		end
	end
	frozen = freeze

	-- 1) pojawianie się: ile i jakie, decyduje MobSpawner (jak w Megabonku), a miejsce punktNaOkregu
	zapamietajBieg(gracze, dt)
	local bezSpawnu = workspace:GetAttribute("Admin_BezSpawnu") == true -- panel admina
	if not bezSpawnu then
		local fale = BalanceConfig.WAVES
		local zPism = 0 -- trudność z pism wszystkich graczy razem, przy kilku graczach słabsza
		for _, g in gracze do
			zPism += trudnosc(g)
		end
		zPism = MobSpawner.difficulty(fale, zPism, #gracze)
		local limit = MobSpawner.limit(fale, M.MAX_MOBOW, zPism, #gracze)
		MobSpawner.step(spawner, fale, {
			time = t, alive = M.liczba(), finalAlive = ileRodzaju(fale.finale.kind), limit = limit, players = #gracze, difficulty = zPism,
			kinds = rodzajeTeraz(t),
			spawn = function(rodzaj)
				return pojaw(rodzaj, losujGracza(gracze))
			end,
			looks = #GolemConfig.LOOKS,
			golems = 1 + M.extraGolems,
			golem = function(look)
				return ileRodzaju("Golem") < (M.RODZAJE.Golem.maxNaraz or math.huge) and pojaw("Golem", losujGracza(gracze), look)
			end,
		}, dt)
	end

	local finalSpeed, finalDamage = MobSpawner.growth(BalanceConfig.WAVES, t, "speed"), MobSpawner.growth(BalanceConfig.WAVES, t, "damage")

	-- 2) ruch w stronę najbliższego gracza + obrażenia przy dotyku
	local lista = {} -- { mob, r, x, z, promien, kierunek, daleko }
	local teraz = os.clock()
	local czasSerwera = workspace:GetServerTimeNow()
	for mob, d in moby do
		local r = M.RODZAJE[d.rodzaj]
		local speed = if r.final then r.predkosc * finalSpeed else r.predkosc
		local poz = Vector3.new(d.x, 0, d.z)
		local promien = r.rozmiar / 2
		local e = {
			mob = mob, r = r, d = d, promien = promien, kierunek = Vector3.zero, nad = -math.huge,
			px = math.clamp(poz.X, MAPA_OD + promien, MAPA_DO - promien),
			pz = math.clamp(poz.Z, MAPA_OD + promien, MAPA_DO - promien),
		}
		if d.wychodzi and d.wychodziStart and czasSerwera >= d.wychodziStart + (r.wychodzenie or WYCHODZENIE.CZAS) then
			d.wychodzi, d.wychodziStart = false, nil
			d.lagodnieDo = teraz + 2 -- mógł wyjść tuż obok innych mobów: rozsuwa się łagodnie
		end
		if d.wychodzi then
			-- wychodzi z ziemi: stoi i patrzy na najbliższego gracza, nie rani i nie rzuca (trafić go można)
			local najblizszy, odl = nil, math.huge
			for _, g in gracze do
				local m = ((g.hrp.Position - poz) * Vector3.new(1, 0, 1)).Magnitude
				if m < odl then
					najblizszy, odl = g, m
				end
			end
			e.wychodzi = true
			e.x, e.z = d.x, d.z
			e.patrz = if odl > 0.01 then ((najblizszy.hrp.Position - poz) * Vector3.new(1, 0, 1)).Unit else Vector3.zero
			table.insert(lista, e)
			continue
		end
		if d.daleko and teraz < d.nastepnyKierunek and not frozen then
			-- daleki mob: idzie w zapamiętanym kierunku, gracza szuka dopiero przy następnym sprawdzeniu
			e.daleko = true
			e.kierunek = d.kierunek
			e.predkosc = speed * (d.szybko and M.MNOZNIK_DALEKO or 1)
			local dalej = poz + d.kierunek * e.predkosc * dt
			e.x, e.z = dalej.X, dalej.Z
			table.insert(lista, e)
			continue
		end
		local najblizszy, odl = nil, math.huge
		for _, g in gracze do
			local m = ((g.hrp.Position - poz) * Vector3.new(1, 0, 1)).Magnitude
			if m < odl then
				najblizszy, odl = g, m
			end
		end
		local kierunek = odl > 0.01 and ((najblizszy.hrp.Position - poz) * Vector3.new(1, 0, 1)).Unit or Vector3.zero
		e.kierunek = kierunek
		if frozen then
			e.kierunek, e.patrz = Vector3.zero, d.patrz -- nigdzie nie idzie i patrzy tam, gdzie ostatnio
		end
		d.lost = odl > M.RELOCATE_FROM -- liczy się do PROG_ZGUBIONYCH (na końcu kroku)
		if odl > M.ZASIEG_BLISKO then
			-- daleko od wszystkich graczy: kierunek co ok. sekundę (każdy mob w innej chwili),
			-- bez zderzeń z innymi mobami (mogą na siebie nachodzić); teren dalej normalnie
			d.daleko = true
			d.akcja = nil
			d.golem = nil
			if d.king then
				BoneKingBrain.leave(d, r, idMoba(d))
			end
			d.kierunek = kierunek
			d.nastepnyKierunek = teraz + M.CO_ILE_DALEKO * (0.8 + math.random() * 0.4)
			d.szybko = odl > M.ZASIEG_SZYBKO -- bardzo daleko: szybciej, żeby dogonił gracza
			e.daleko = true
			e.predkosc = speed * (d.szybko and M.MNOZNIK_DALEKO or 1)
			local dalej = poz + e.kierunek * e.predkosc * dt
			e.x, e.z = dalej.X, dalej.Z
		else
			if d.daleko then
				d.daleko, d.wasFar = false, true
			end
			if d.wasFar and not frozen then
				-- wrócił w zasięg: przez chwilę rozsuwa się z innymi łagodnie, żeby nałożone moby nie wystrzeliły na boki
				d.wasFar = nil
				d.lagodnieDo = teraz + 2
			end
			if r.final then
				e.predkosc = speed
			end
			-- przy samym graczu mob przestaje się pchać do środka
			local naprzod = odl > r.rozmiar * 0.5 + math.min(1.2, DOTYK.radius - 0.1) and e.kierunek or Vector3.zero
			if r.rzut and walka(mob, d, r, najblizszy, odl, kierunek, dt, teraz) then
				naprzod = Vector3.zero
				e.kierunek, e.patrz = Vector3.zero, kierunek -- stoi (nie wspina się i nie obchodzi), ale patrzy na gracza
			end
			if r.golem and (not frozen or d.golem and d.golem.attack) then
				naprzod, e.predkosc, e.patrz = GolemBrain.step(d, idMoba(d), najblizszy, odl, kierunek, dt, gracze, SWIAT_GOLEMA)
				e.kierunek = naprzod
				if frozen then
					d.lagodnieDo = teraz + 1 -- kończy skok: rozsuwa te, na których wyląduje
				end
			end
			local pace = e.predkosc or r.predkosc
			if r.king then
				if not frozen or d.king and d.king.attack then
					-- he goes in pulls: `pace` changes all the time, but around rocks and up walls he goes with his usual speed
					naprzod, pace, e.patrz = BoneKingBrain.step(d, r, idMoba(d), najblizszy, odl, kierunek, dt, gracze, KING_WORLD)
					e.kierunek = naprzod
				else
					BoneKingBrain.hold(d, idMoba(d))
				end
				e.under = d.king ~= nil and d.king.under == true
				if e.under then
					d.lagodnieDo = teraz + 1 -- he comes out among others: they make room for him softly
				end
			end
			local dalej = poz + naprzod * pace * dt
			e.x, e.z = dalej.X, dalej.Z

			-- dotyk gracza: rani od razu, bez animacji, ale tylko przy prawdziwym dotknięciu: bryła moba styka się
			-- z postacią w poziomie (promień moba + DOTYK.radius) i w pionie. Dotyk musi trwać DOTYK_CZAS, bo gracz
			-- widzi moby ok. 0,1 s za serwerem (MobyWidok) i inaczej dostawał cios, zanim mob do niego doszedł.
			local hy = najblizszy.hrp.Position.Y
			local styka = not e.under and odl <= r.rozmiar / 2 + DOTYK.radius
				and d.dol <= hy + DOTYK.above and d.dol + r.wysokosc >= najblizszy.feet - DOTYK.underFeet
			if not styka then
				d.dotykOd = nil
			elseif not d.dotykOd then
				d.dotykOd = teraz
			end
			if styka and teraz - d.dotykOd >= M.DOTYK_CZAS and os.clock() >= d.nastepnyAtak then
				d.nastepnyAtak = os.clock() + r.przerwa
				zran(najblizszy, if r.final then r.obrazenia * finalDamage else r.obrazenia, poz)
			end
		end
		table.insert(lista, e)
	end

	-- 3) twarde rozdzielanie: moby nie mogą w siebie wchodzić.
	-- Kilka przejść; nachodzące pary rozsuwamy, większy mob przesuwa się mniej.
	-- Wyjątek: szybszy mob, który wpada na wolniejszego przed sobą, wspina się na niego
	-- i przechodzi górą (e.nad = wysokość, na którą ma wejść).
	-- rozdzielamy tylko bliskie moby (dalekie mogą na siebie nachodzić).
	-- Pola potrzebne parom liczymy raz na klatkę (dol, góra, prędkość, czy stoi) - w trakcie rozdzielania się nie zmieniają.
	local bliskie = {}
	local nb = 0
	for _, e in lista do
		if not e.daleko and not e.wychodzi and not e.under then
			local d = e.d
			e.lagodnie = (d.lagodnieDo or 0) > teraz
			e.dol = d.dol
			e.gora = d.dol + e.r.wysokosc
			e.szybkosc = if e.r.final then e.predkosc or e.r.predkosc else e.r.predkosc
			e.stoi = (d.vy or 0) == 0
			-- piętro w stosie z poprzedniej klatki (1 = na ziemi) i ile mobów było pod nim
			e.pietro = d.pietro or 1
			e.podpory = d.podpory or 0
			e.podNim, e.podporyTeraz = 0, 0
			nb += 1
			bliskie[nb] = e
		end
	end
	-- jedna para: rozsuwa, albo szybszy wspina się na wolniejszego. Pary dalsze niż suma promieni nic nie robią.
	-- moby wchodzą tylko na stojącego na ziemi albo na takiego, który stoi na co najmniej dwóch innych
	-- (stos rośnie w piramidę, nie w wieżę) i tylko poniżej MAX_STOS
	local function moznaWejscNa(o)
		return not o.r.bezWchodzenia and o.pietro < M.MAX_STOS and (o.pietro == 1 or o.podpory >= 2)
	end
	local function stoiNa(gora, dol, liczyc, wysokosc)
		gora.nad = math.max(gora.nad, wysokosc or dol.gora)
		if liczyc then
			gora.podNim = math.max(gora.podNim, dol.pietro)
			gora.podporyTeraz += 1
		end
	end
	local function para(e, o, liczyc)
		local min = e.promien + o.promien
		local rx = e.x - o.x -- rx, rz wskazują od o do e
		if rx >= min or rx <= -min then
			return
		end
		local rz = e.z - o.z
		local odl2 = rx * rx + rz * rz
		if odl2 >= min * min then
			return
		end
		local odl = math.sqrt(odl2)
		local eDol, oDol, eGora, oGora = e.dol, o.dol, e.gora, o.gora
		-- mob wyraźnie wyżej (piętro wyżej w stosie, na kamieniu) nie dotyka niższego: podporą jest tylko mob
		-- tuż pod spodem, inaczej w ciasnym słupie każdy liczył wszystkich pod sobą i słup rósł bez końca
		if eDol > oGora + 0.5 + (e.d.vy or 0) * dt or oDol > eGora + 0.5 + (o.d.vy or 0) * dt then
			return
		end
		if frozen and not (e.lagodnie or o.lagodnie) then
			-- oba zatrzymane: nie rozsuwają się, a wyższy trzyma się tam, gdzie był (także w połowie wchodzenia na drugiego)
			if eDol > oDol + 0.5 then
				stoiNa(e, o, liczyc, math.min(eDol, oGora))
			elseif oDol > eDol + 0.5 then
				stoiNa(o, e, liczyc, math.min(oDol, eGora))
			end
			return
		end
		-- stać na drugim może tylko wtedy, gdy ten stoi na ziemi albo na co najmniej dwóch (piramida, nie słup);
		-- mob, który spadł z góry (ze ściany, z kamienia) na samotny słupek, zsuwa się z niego na bok
		local eNad, oNad = eDol >= oGora - 0.3, oDol >= eGora - 0.3
		local nadSoba = (eNad and moznaWejscNa(o)) or (oNad and moznaWejscNa(e))
		if odl > 0.001 and not nadSoba then
			-- szybszy mob, który idzie w stronę wolniejszego, wspina się na niego
			if e.szybkosc > o.szybkosc + 0.5 and e.stoi and moznaWejscNa(o) and (e.kierunek.X * -rx + e.kierunek.Z * -rz) / odl > 0.3 then
				stoiNa(e, o, liczyc)
				return
			elseif o.szybkosc > e.szybkosc + 0.5 and o.stoi and moznaWejscNa(e) and (o.kierunek.X * rx + o.kierunek.Z * rz) / odl > 0.3 then
				stoiNa(o, e, liczyc)
				return
			end
		elseif nadSoba then
			-- już jest na górze: trzyma się wysokości, dopóki nie zejdzie
			if eDol > oDol then
				stoiNa(e, o, liczyc)
			else
				stoiNa(o, e, liczyc)
			end
			return
		end
		if odl < 0.001 then
			local kat = math.random() * math.pi * 2
			rx, rz, odl = math.cos(kat), math.sin(kat), 1
		end
		local nx, nz = rx / odl, rz / odl
		local zachodzi = min - odl
		if e.lagodnie or o.lagodnie then
			-- wciąż mocno nałożone (np. cała kupka wspina się na ścianę): łagodnie dłużej, żeby po 2 s nie rozskoczyły się naraz
			-- (zatrzymane nie: ściśnięty między golemem a skałą drżałby bez końca)
			if zachodzi > 0.1 * min and not frozen then
				if e.lagodnie then
					e.d.lagodnieDo = math.max(e.d.lagodnieDo, teraz + 0.5)
				end
				if o.lagodnie then
					o.d.lagodnieDo = math.max(o.d.lagodnieDo, teraz + 0.5)
				end
			end
			zachodzi = math.min(zachodzi, 4 * dt) -- świeżo wrócił z daleka: rozsuwa się powoli
		end
		local we, wo = o.promien / min, e.promien / min
		if e.r.ciezki ~= o.r.ciezki then
			we, wo = if e.r.ciezki then 0 else 1, if o.r.ciezki then 0 else 1 -- ciężkiego lżejszy nie przepchnie
		end
		e.x += nx * zachodzi * we
		e.z += nz * zachodzi * we
		o.x -= nx * zachodzi * wo
		o.z -= nz * zachodzi * wo
	end
	-- 1. przejście po siatce; pary, które są blisko (z zapasem), zapamiętujemy na 2. i 3. przejście.
	-- Siatka o komórce KOM (>= średnica zwykłych mobów); duże moby (golem) sprawdzamy z każdym osobno.
	local siatka, duze = {}, {}
	for i = 1, nb do
		local e = bliskie[i]
		if e.promien * 2 > KOM then
			duze[#duze + 1] = i
		else
			local gx, gz = math.floor(e.x / KOM), math.floor(e.z / KOM)
			e.gx, e.gz = gx, gz
			local k = gx * 100000 + gz
			local l = siatka[k]
			if not l then
				l = {}
				siatka[k] = l
			end
			l[#l + 1] = i
		end
	end
	local pa, pb, np = {}, {}, 0
	local function sprawdzPare(e, o)
		local m = e.promien + o.promien + ZAPAS
		local rx, rz = e.x - o.x, e.z - o.z
		if rx * rx + rz * rz < m * m then
			np += 1
			pa[np], pb[np] = e, o
			para(e, o, true)
		end
	end
	for i = 1, nb do
		local e = bliskie[i]
		if e.promien * 2 <= KOM then
			local gx, gz = e.gx, e.gz
			for dx = -1, 1 do
				for dz = -1, 1 do
					local l = siatka[(gx + dx) * 100000 + (gz + dz)]
					if l then
						for _, j in l do
							if j > i then
								sprawdzPare(e, bliskie[j])
							end
						end
					end
				end
			end
		end
	end
	for _, i in duze do
		local e = bliskie[i]
		for j = 1, nb do
			local o = bliskie[j]
			if o.promien * 2 <= KOM or j > i then
				sprawdzPare(e, o)
			end
		end
	end
	for _ = 2, 3 do
		for k = 1, np do
			para(pa[k], pb[k], false)
		end
	end
	-- Na końcu gracz: lekki mob nie wchodzi w jego koło, a gdy gracz na niego napiera, cofa się i ucieka na bok.
	-- Ciężkiego gracz nie ruszy. Tylko moby na wysokości postaci: te pod stopami i nad głową zostają (stosy).
	for _, g in gracze do
		local p, v = g.hrp.Position, g.hrp.AssemblyLinearVelocity
		local step = MovementConfig.MOB_STEP
		local onGround = g.feet - Mapa.wysokosc(p.X, p.Z) < 0.5
		local lowest = g.feet + (if onGround then step.ground elseif math.abs(v.Y) < 2 then step.head else step.air)
		local slips = v.X * v.X + v.Z * v.Z > SLIP_FROM * SLIP_FROM
		for i = 1, nb do
			local e = bliskie[i]
			local min = e.promien + MovementConfig.MOB_GAP
			local rx, rz = e.x - p.X, e.z - p.Z -- od gracza do moba
			local odl2 = rx * rx + rz * rz
			if odl2 < min * min and odl2 > 0 and not e.r.ciezki and e.gora > lowest and e.dol < g.feet + PLAYER_TALL then
				local odl = math.sqrt(odl2)
				local o = min - odl
				local side = if not slips then 0 elseif v.X * rz - v.Z * rx >= 0 then 1 else -1
				e.x += (rx - rz * side) / odl * o
				e.z += (rz + rx * side) / odl * o
				if frozen and o > 0.02 then -- naprawdę go popchnął, a nie tylko dotyka
					e.d.lagodnieDo = teraz + 0.5
				end
			end
		end
	end

	local czesci, ramki = {}, {}
	for _, e in lista do
		local d = e.d
		if e.under then -- the Bone King under the ground: straight on through everything, his brain knows how high
			d.x = math.clamp(e.x, MAPA_OD + e.promien, MAPA_DO - e.promien)
			d.z = math.clamp(e.z, MAPA_OD + e.promien, MAPA_DO - e.promien)
			d.dol, d.vy, d.pietro, d.podpory, d.wspinaSie, d.wspinaDo, d.bokDo = d.king.level, 0, 1, 0, false, nil, nil
			d.patrz = e.patrz
			e.kat = math.atan2(e.patrz.X, e.patrz.Z)
			local position = Vector3.new(d.x, d.dol, d.z)
			table.insert(czesci, e.mob)
			table.insert(ramki, CFrame.lookAt(position, position - e.patrz) * e.r.srodek)
			continue
		end
		if frozen and not e.wychodzi then -- zatrzymany: czy nic go nie ruszyło i nie zabrało mu podpory
			e.still = math.abs(e.x - d.x) + math.abs(e.z - d.z) < 0.001 and e.patrz == d.patrz and (d.vy or 0) == 0
				and (e.daleko or e.pietro == 1 or e.podNim > 0)
		end
		if e.wychodzi or e.still then
			-- wychodzi z ziemi: stoi tam, gdzie się pojawił (bez przeszkód, ścian i spadania); zatrzymany tak samo
			local pozycja = Vector3.new(d.x, d.dol, d.z)
			local patrz = e.patrz or e.kierunek
			d.patrz = patrz
			e.kat = if patrz.Magnitude > 0 then math.atan2(patrz.X, patrz.Z) else 0
			table.insert(czesci, e.mob)
			table.insert(ramki, if patrz.Magnitude > 0 then CFrame.lookAt(pozycja, pozycja - patrz) * e.r.srodek else CFrame.new(pozycja) * e.r.srodek)
			continue
		end
		local h = d.dol
		-- nigdy poza mapą (rozpychanie mogło wypchnąć moba za krawędź)
		e.x = math.clamp(e.x, MAPA_OD + e.promien, MAPA_DO - e.promien)
		e.z = math.clamp(e.z, MAPA_OD + e.promien, MAPA_DO - e.promien)
		-- przeszkody (drzewa, kamienie, krzaki, ruiny): obejść albo wejść na górę, co szybsze; po wierzchu chodzi
		if przeszkodyGotowe then
			local tuWierzch = zajete[klucz(math.floor(e.x), math.floor(e.z))]
			if tuWierzch then
				local grunt0 = Mapa.wysokosc(e.x, e.z)
				if h >= tuWierzch - PRZ_STOPIEN or ((d.wspinaDo or 0) > teraz and tuWierzch - h <= M.PRZ_MAX_WSPIN) or (h > grunt0 + 0.5 and h >= tuWierzch - 6) then
					-- stoi na niej, właśnie na nią wchodzi albo idzie po wierzchu w górę (kamienie są wypukłe)
					e.nad = math.max(e.nad, tuWierzch)
				else
					-- wepchnięty w przeszkodę przy ziemi: wychodzi do najbliższego wolnego miejsca
					local w = wyjscie[klucz(math.floor(e.x), math.floor(e.z))] or szukajWyjscia(klucz(math.floor(e.x), math.floor(e.z)))
					local wx, wz = srodekKomorki(w)
					local vx, vz = wx - e.x, wz - e.z
					local L = math.sqrt(vx * vx + vz * vz)
					if L > 0.001 then
						e.x += vx / L * (L + e.promien)
						e.z += vz / L * (L + e.promien)
					end
				end
			else
				local wolne, nx, nz, wierzch = przeszkoda(e.x, e.z)
				if wolne then
					if h >= wierzch - PRZ_STOPIEN then
						if wolne < e.promien * 0.6 then
							e.nad = math.max(e.nad, wierzch) -- skraj wierzchu jeszcze go trzyma
						elseif (d.wspinaDo or 0) > teraz and wolne < e.promien + 0.3 then
							e.nad = math.max(e.nad, wierzch) -- kończy wspinaczkę i wchodzi na wierzch
							d.wspinaDo = teraz + 0.4
						end
					else
						local k = e.kierunek
						local wprost = k.X * nx + k.Z * nz -- < 0: idzie na przeszkodę
						if wolne < e.promien + OBJAZD and wprost < -0.1 then
							local zaWysoko = wierzch - h > M.PRZ_MAX_WSPIN
							local wspina = (d.wspinaDo or 0) > teraz and not zaWysoko
							if not wspina and (d.bokDo or 0) <= teraz then
								-- co szybsze: wspinaczka na wierzch czy obejście (pół obwodu zamiast średnicy)
								local szybkosc = e.predkosc or e.r.predkosc
								wspina = not zaWysoko and (wierzch - h) / M.WSPINANIE < 1.14 * (wielkosc[najblizsza[klucz(math.floor(e.x), math.floor(e.z))]] or 1) / szybkosc
								if not wspina then
									local t = k.X * -nz + k.Z * nx
									d.bok = if t > 0.05 then 1 elseif t < -0.05 then -1 elseif math.random() < 0.5 then 1 else -1
								end
							end
							if wspina then
								d.wspinaDo = teraz + 0.4
								if wolne < e.promien + 0.3 then
									e.nad = math.max(e.nad, wierzch)
								end
							else
								d.bokDo = teraz + 0.6
								-- zamiast pchać się w przeszkodę idzie bokiem wzdłuż niej
								local v = (e.predkosc or e.r.predkosc) * dt * -wprost
								e.x += -nz * d.bok * v
								e.z += nx * d.bok * v
							end
						elseif (d.wspinaDo or 0) > teraz and wolne < e.promien + 0.3 and wierzch - h <= M.PRZ_MAX_WSPIN then
							e.nad = math.max(e.nad, wierzch)
						end
						-- utknął przy obchodzeniu (np. wklęsły kawałek ruin): co sekundę sprawdza postęp;
						-- bez postępu najpierw zawraca w drugą stronę, potem wspina się na przeszkodę
						if (d.bokDo or 0) > teraz then
							if not d.postepCzas then
								d.postepCzas, d.postepX, d.postepZ = teraz, e.x, e.z
							elseif teraz - d.postepCzas >= 1 then
								local px, pz = e.x - d.postepX, e.z - d.postepZ
								if px * px + pz * pz < ((e.predkosc or e.r.predkosc) * 0.3) ^ 2 then
									d.zawrocil = (d.zawrocil or 0) + 1
									if d.zawrocil >= 2 and wierzch - h <= M.PRZ_MAX_WSPIN then
										d.zawrocil, d.bokDo, d.wspinaDo = 0, 0, teraz + 3
									else
										d.bok = -d.bok
									end
								end
								d.postepCzas, d.postepX, d.postepZ = teraz, e.x, e.z
							end
						else
							d.postepCzas, d.zawrocil = nil, 0
						end
						-- twardo: środek nie bliżej przeszkody niż promień moba
						for _ = 1, 2 do
							local w2, nx2, nz2, wierzch2 = przeszkoda(e.x, e.z)
							if not w2 or w2 >= e.promien or h >= wierzch2 - PRZ_STOPIEN then
								break
							end
							e.x += nx2 * (e.promien - w2)
							e.z += nz2 * (e.promien - w2)
						end
					end
				end
			end
		end
		-- ściana = skok podłoża w górę względem miejsca, gdzie mob stał. Rampa wznosi się najwyżej
		-- o 40 studsów na kafelek (64), więc na tej samej odległości zawsze mniej i nie jest ścianą.
		local tu = Mapa.wysokosc(e.px, e.pz)
		local function sciana(x, z)
			-- x = MAPA_DO to już "poza mapą" (wysokosc = 0), a punkt z przodu moba przy krawędzi tam sięga
			local g = Mapa.wysokosc(math.min(x, MAPA_DO - 0.01), math.min(z, MAPA_DO - 0.01))
			local dx, dz = x - e.px, z - e.pz
			return g > tu + 0.5 + math.sqrt(dx * dx + dz * dz), g
		end
		local k = e.kierunek
		-- środek wepchnięty w wyższy kafelek (np. przez inne moby): zostaje, gdzie był,
		-- ale jeśli sam tam idzie (mały stopień albo róg kafelka, których punkt z przodu nie łapie), wspina się
		local sc, gc = sciana(e.x, e.z)
		if sc and gc > h + 0.5 then
			e.x, e.z = e.px, e.pz
			local kr = (e.predkosc or e.r.predkosc) * dt
			local sw, gw = sciana(e.px + k.X * kr, e.pz + k.Z * kr)
			if sw and gw > h + 0.5 and (d.vy or 0) < M.WSPINANIE then
				e.nad = math.max(e.nad, gw)
			end
			-- niski stopień, w który środek właśnie wszedł (punkt z wyprzedzeniem mógł trafić tuż obok progu)
			if gc <= h + 0.5 + e.promien and (d.vy or 0) < M.WSPINANIE then
				e.nad = math.max(e.nad, gc)
			end
		end
		-- ściana przed mobem: nie wchodzi w nią, tylko wspina się po niej aż na samą górę
		-- (spadający najpierw spada na ziemię, dopiero potem się wspina)
		local sp, gp = sciana(e.x + k.X * e.promien, e.z + k.Z * e.promien)
		if sp and gp > h + 0.5 then
			e.x, e.z = e.px, e.pz
			if (d.vy or 0) < M.WSPINANIE then -- dopiero zaczął spadać (na chwilę zgubił ścianę): łapie się dalej
				e.nad = math.max(e.nad, gp)
			end
		elseif sp then
			e.nad = math.max(e.nad, gp) -- już u góry: przodem stoi na krawędzi wyższego kafelka
		end
		local grunt = Mapa.wysokosc(e.x, e.z)
		h = math.max(h, grunt) -- nigdy pod podłogą (zepchnięty w górę rampy albo szybki mob na stromej rampie)
		local cel = math.max(grunt, e.nad)
		-- mały stopień (rampa w górę albo w dół) mob po prostu przechodzi, trzymając się podłoża
		local stopien = math.max(0.5, (e.predkosc or e.r.predkosc) * dt * 1.5)
		d.wspinaSie = cel - h > stopien
		if cel > h then
			-- w górę: po ścianie albo po grzbiecie innego moba wspina się powoli
			h = if cel - h <= stopien then cel else math.min(cel, h + M.WSPINANIE * dt)
			d.vy = 0
		elseif cel < h then
			if (d.vy or 0) == 0 and h - cel <= stopien then
				h = cel
			else
				-- w dół: spada z grawitacją (coraz szybciej), aż wyląduje
				d.vy = (d.vy or 0) + GRAWITACJA * dt
				h = math.max(cel, h - d.vy * dt)
				if h <= cel then
					d.vy = 0
				end
			end
		else
			d.vy = 0
		end
		d.dol = h
		-- piętro w stosie na następną klatkę
		if (e.podNim or 0) > 0 and h > grunt + 0.5 then
			d.pietro = e.podNim + 1
		else
			d.pietro = 1
		end
		d.podpory = e.podporyTeraz or 0
		d.x, d.z = e.x, e.z
		local pozycja = Vector3.new(e.x, h, e.z)
		local patrz = e.patrz or e.kierunek
		d.patrz = patrz
		e.kat = if patrz.Magnitude > 0 then math.atan2(patrz.X, patrz.Z) else 0 -- obrót do wysłania graczom
		table.insert(czesci, e.mob)
		if patrz.Magnitude > 0 then
			-- we wgranych bryłach twarz jest po stronie +Z, więc -Z ustawiam tyłem do kierunku ruchu
			table.insert(ramki, CFrame.lookAt(pozycja, pozycja - patrz) * e.r.srodek)
		else
			table.insert(ramki, CFrame.new(pozycja) * e.r.srodek)
		end
	end
	workspace:BulkMoveTo(czesci, ramki, Enum.BulkMoveMode.FireCFrameChanged)
	ruszZebra(dt, gracze)
	wyslijRuch(dt, lista)
	zbudujSiatke(lista)

	-- za dużo zgubionych: gdy co najmniej PROG_ZGUBIONYCH mobów jest za mgłą każdego gracza, najstarszy z nich
	-- przenosi się w pobliże gracza i znów wychodzi z ziemi (po jednym na klatkę; nic nie znika, ważny mob też nie)
	-- po końcu odliczania przenoszą się tylko mocne duchy: nikt inny już nie przychodzi
	local finale = MobSpawner.finale(BalanceConfig.WAVES, t) ~= nil
	local dalekich, najstarszy, wszystkich = 0, nil, 0
	for _, e in lista do
		if finale and not e.r.final then
			continue
		end
		wszystkich += 1
		if e.d.lost then
			dalekich += 1
			if not najstarszy or (e.d.nr or 0) < (najstarszy.d.nr or 0) then
				najstarszy = e
			end
		end
	end
	if najstarszy and dalekich >= M.PROG_ZGUBIONYCH * wszystkich and not frozen then
		local d = najstarszy.d
		for _, g in gracze do -- daleki mob sprawdza odległość co ok. sekundę, a gracz mógł już do niego podbiec
			if (g.hrp.Position * Vector3.new(1, 0, 1) - Vector3.new(d.x, 0, d.z)).Magnitude <= M.RELOCATE_FROM then
				d.lost = false
			end
		end
		if d.lost then
			przenies(najstarszy.mob, d, gracze[math.random(1, #gracze)])
		end
	end

	workspace:SetAttribute("FinaleAt", BalanceConfig.WAVES.finale.at) -- licznik na ekranie odlicza do tej sekundy (MobyHUD)
	workspace:SetAttribute("SurvCzas", math.floor(t))
	workspace:SetAttribute("SurvMoby", M.liczba())
end

local uruchomiony = false
function M.start()
	if uruchomiony then
		return
	end
	uruchomiony = true
	workspace:SetAttribute("FinaleAt", BalanceConfig.WAVES.finale.at)
	czasStartu = os.clock()
	task.spawn(zbudujPrzeszkody) -- kawałkami, zanim moby dojdą do pierwszych ozdób
	RunService.Heartbeat:Connect(krok)
	RunService.Heartbeat:Connect(wyslijZdarzenia) -- także w pauzie
end

return M
