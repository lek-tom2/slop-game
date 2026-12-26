-- ServerScriptService.Ataki: automatyczne bronie, exp, levele i karty do wyboru (wersja testowa).
-- Gracz zaczyna z jedną bronią (LEVELS.startWeapon). Zabity mob zostawia kulkę z expem (Kulki), którą trzeba zebrać; po levelu gra staje
-- i gracz wybiera 1 z 3 kart: nową broń, ulepszenie broni albo ulepszenie postaci.
-- Moby dają też złoto, za które otwiera się skrzynie (model z otwieranym wiekiem) z losowymi przedmiotami.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local Moby = require(script.Parent:WaitForChild("Moby"))
local Mapa = require(script.Parent:WaitForChild("Mapa"))
local Kulki = require(script.Parent:WaitForChild("Kulki"))
local Weapons = require(script.Parent:WaitForChild("Weapons")) -- nowe bronie: co robią i ich liczby (Weapons.Config)

-- liczby gracza, leveli, kart, przedmiotów i skrzyń; czytane na bieżąco, bo panel balansu (SSS.Balance) zmienia je w trakcie gry
local BalanceConfig = require(script.Parent:WaitForChild("BalanceConfig"))
local PLAYER, LEVELS, CHESTS = BalanceConfig.PLAYER, BalanceConfig.LEVELS, BalanceConfig.CHESTS
local Balance = require(script.Parent:WaitForChild("Balance")) -- BETA: panel balansu

local levelUp = RS:WaitForChild("LevelUp") -- serwer -> klient: karty; klient -> serwer: wybór

local EXP_ZA = BalanceConfig.EXP
local function expNaLevel(level)
	return math.max(1, LEVELS.exp + level * LEVELS.expPerLevel)
end

-- bronie, które są teraz w grze (karty po levelu). Bolt, Aura i Slash są na razie wyjęte:
-- żeby wróciły, dopisz tu "Pocisk", "Aura" albo "Ciecie".
local WEAPONS_IN_GAME = { "Spear", "Boomerang", "OrbitStones", "AcidFlask" }
-- statystyki broni na poziomie 1; każdy kolejny poziom: +30% obrażeń, -10% czasu między atakami (BalanceConfig.LEVELS)
local BRONIE = {
	Pocisk = { nazwa = "Bolt", opis = "Flies at the nearest enemy", co = 0.8, obrazenia = 10, predkosc = 60, zasieg = 60, promien = 1, coIlePoziomow = 2 },
	Aura = { nazwa = "Aura", opis = "Hurts everything around you", co = 0.5, obrazenia = 4, promien = 8, promienCoPoziom = 1.5 },
	Ciecie = { nazwa = "Slash", opis = "Cuts enemies in front of you", co = 1.5, obrazenia = 15, dlugosc = 12, dlugoscCoPoziom = 2, szerokosc = 5 },
}
for id, c in Weapons.Config do
	BRONIE[id] = { nazwa = c.name, opis = c.description } -- obrażenia i odstęp czyta statBroni prosto z Weapons.Config
end
local ULEPSZENIA = BalanceConfig.UPGRADES

-- złoto za moby i przedmioty ze skrzynek
local ZLOTO_ZA = BalanceConfig.GOLD
local RZADKOSCI_P = BalanceConfig.RARITIES
local PRZEDMIOTY = {} -- [id] = przedmiot
for _, p in BalanceConfig.ITEMS do
	PRZEDMIOTY[p.id] = p
end

local folder = workspace:FindFirstChild("Ataki") or Instance.new("Folder")
folder.Name = "Ataki"
folder.Parent = workspace

-- nowe bronie: serwer liczy trafienia (SSS.Weapons), a gracze rysują je u siebie (StarterPlayerScripts.WeaponsView)
local weaponEvents = Instance.new("RemoteEvent") -- (id, wygląd) = pokaż albo zmień, samo (id) = usuń
weaponEvents.Name = "WeaponEvents"
weaponEvents.Parent = RS
local weapons = Weapons.new({
	enemiesInRadius = Moby.wPromieniu,
	damage = Moby.obrazenia,
	groundHeight = Mapa.wysokosc,
	show = function(id, look)
		weaponEvents:FireAllClients(id, look)
	end,
	hide = function(id)
		weaponEvents:FireAllClients(id)
	end,
})

---------------------------------------------------------------- stan graczy
local stan = {} -- [Player] = { bronie = {nazwa = poziom}, ulepszenia = {nazwa = poziom}, nastepny = {}, karty = nil, doWyboru = 0 }

local function nowyStan()
	return { bronie = { [LEVELS.startWeapon] = 1 }, ulepszenia = {}, przedmioty = {}, otwarte = 0, nastepny = {}, karty = nil, doWyboru = 0 }
end

local function ile(s, id)
	return s.przedmioty[id] or 0
end

-- pauza: moby i bronie stoją, dopóki ktoś wybiera kartę albo ma otwarte okno skrzynki
local function odswiezPauze()
	local pauza = Balance.paused -- BETA: PAUSE w panelu balansu
	for g, s in stan do
		local choosing = s.karty ~= nil or s.lup ~= nil
		g:SetAttribute("Choosing", choosing) -- StarterPlayerScripts.Movement: ten gracz stoi
		pauza = pauza or choosing
	end
	Moby.pauza = pauza
end

local function ustawExp(g, exp, level)
	g:SetAttribute("Exp", exp)
	g:SetAttribute("Level", level)
	g:SetAttribute("ExpMax", expNaLevel(level))
end

-- co razem daje jedna statystyka (np. "damage") z tego, co gracz ma: [id] = ile sztuk albo który poziom
local function sum(owned, configs, stat)
	local total = 0
	for id, count in owned do
		total += (configs[id][stat] or 0) * count
	end
	return total
end
-- to samo, gdy każda sztuka zabiera część tego, co zostało (krótszy odstęp, mniejsze obrażenia)
local function left(owned, configs, stat)
	local part = 1
	for id, count in owned do
		part *= (1 - (configs[id][stat] or 0)) ^ count
	end
	return part
end
local function fromAll(s, stat)
	return sum(s.ulepszenia, ULEPSZENIA, stat) + sum(s.przedmioty, PRZEDMIOTY, stat)
end

local function mnoznikObrazen(s)
	return (1 + sum(s.ulepszenia, ULEPSZENIA, "damage")) * (1 + sum(s.przedmioty, PRZEDMIOTY, "damage"))
end
local function mnoznikCzasu(s)
	return left(s.ulepszenia, ULEPSZENIA, "cooldown") * left(s.przedmioty, PRZEDMIOTY, "cooldown")
end
local function predkoscBiegu(s)
	return PLAYER.speed * math.max(0, 1 + fromAll(s, "speed"))
end
local function mnoznikZlota(s)
	return math.max(0, 1 + fromAll(s, "gold"))
end
local function pancerz(s) -- część obrażeń, którą zabiera
	return math.min(1 - left(s.ulepszenia, ULEPSZENIA, "armor") * left(s.przedmioty, PRZEDMIOTY, "armor"), PLAYER.maxArmor)
end
local function maxZdrowie(s)
	return math.max(1, math.round(PLAYER.health + fromAll(s, "health")))
end
local function dodatkoweSkoki(s)
	return math.max(0, fromAll(s, "jumps"))
end
local function dodatkowePociski(s)
	return fromAll(s, "projectiles")
end
local function kosztSkrzynki(s)
	return math.floor(CHESTS.cost * CHESTS.growth ^ s.otwarte)
end

-- maksymalne zdrowie z tego, co gracz ma; o ile przybyło, o tyle też leczy
local function ustawZdrowie(g)
	local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
	local przybylo = if hum then maxZdrowie(stan[g]) - hum.MaxHealth else 0
	if przybylo ~= 0 then
		hum.MaxHealth += przybylo
		if hum.Health > 0 then
			hum.Health = math.min(hum.Health + math.max(przybylo, 0), hum.MaxHealth)
		end
	end
end

-- prędkość biegu i dodatkowe skoki dla StarterPlayerScripts.Movement
local function updateMovement(g)
	local s = stan[g]
	g:SetAttribute("MoveSpeed", predkoscBiegu(s))
	g:SetAttribute("ExtraJumps", dodatkoweSkoki(s))
end

local function reset(g)
	stan[g] = nowyStan()
	weapons:clear(g) -- to, co jeszcze leci albo leży z poprzedniego biegu
	ustawExp(g, 0, 1)
	g:SetAttribute("Zabite", 0)
	g:SetAttribute("Zloto", 0)
	g:SetAttribute("Pancerz", 0)
	updateMovement(g)
	g:SetAttribute("KosztSkrzynki", kosztSkrzynki(stan[g]))
	g:SetAttribute("Przedmioty", "")
	odswiezPauze()
end

local function dolaczyl(g)
	reset(g)
	g.CharacterAdded:Connect(function(postac)
		reset(g) -- nowe życie = nowy bieg
		local hum = postac:WaitForChild("Humanoid", 10)
		if hum and g.Character == postac then
			ustawZdrowie(g)
			hum.WalkSpeed = predkoscBiegu(stan[g])
		end
	end)
end
Players.PlayerAdded:Connect(dolaczyl)
for _, g in Players:GetPlayers() do
	dolaczyl(g)
end
Players.PlayerRemoving:Connect(function(g)
	stan[g] = nil
	weapons:clear(g)
	odswiezPauze()
end)

local function statBroni(s, nazwa)
	local b, c = BRONIE[nazwa], Weapons.Config[nazwa]
	local poz = s.bronie[nazwa]
	local obrazenia, co = if c then c.damage else b.obrazenia, if c then c.cooldown else b.co
	return obrazenia * (1 + LEVELS.weaponDamage) ^ (poz - 1) * mnoznikObrazen(s),
		co * (1 - LEVELS.weaponCooldown) ^ (poz - 1) * mnoznikCzasu(s),
		poz
end

local function losujKarty(s)
	local pula = {}
	for _, nazwa in WEAPONS_IN_GAME do
		local b = BRONIE[nazwa]
		local poz = s.bronie[nazwa]
		if not poz then
			table.insert(pula, { typ = "bron", id = nazwa, tytul = b.nazwa, opis = "NEW WEAPON: " .. b.opis })
		elseif poz < LEVELS.maxWeaponLevel then
			local opis = BalanceConfig.describe({
				text = "+{damage} damage" .. (if LEVELS.weaponCooldown > 0 then ", faster attacks" else ""),
				damage = LEVELS.weaponDamage,
			})
			table.insert(pula, { typ = "bron", id = nazwa, tytul = b.nazwa .. " " .. (poz + 1), opis = opis })
		end
	end
	for nazwa, u in ULEPSZENIA do
		local poz = s.ulepszenia[nazwa] or 0
		if poz < u.max then
			table.insert(pula, { typ = "ulepszenie", id = nazwa, tytul = u.name .. " " .. (poz + 1), opis = BalanceConfig.describe(u) })
		end
	end
	local wynik = {}
	for _ = 1, math.min(LEVELS.cards, #pula) do
		table.insert(wynik, table.remove(pula, math.random(1, #pula)))
	end
	return wynik
end

local function pokazKarty(g)
	local s = stan[g]
	if not s or s.karty or s.doWyboru <= 0 then
		return
	end
	local karty = losujKarty(s)
	if #karty == 0 then
		s.doWyboru = 0 -- wszystko wymaksowane
		return
	end
	s.doWyboru -= 1
	s.karty = karty
	local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 0
	end
	odswiezPauze()
	levelUp:FireClient(g, karty, g:GetAttribute("Level"))
end

local function zastosuj(g, karta)
	local s = stan[g]
	if karta.typ == "bron" then
		s.bronie[karta.id] = (s.bronie[karta.id] or 0) + 1
	else
		s.ulepszenia[karta.id] = (s.ulepszenia[karta.id] or 0) + 1
		ustawZdrowie(g)
		local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
		if hum and karta.id == "Serce" then
			hum.Health = hum.MaxHealth
		end
	end
end

levelUp.OnServerEvent:Connect(function(g, numer)
	local s = stan[g]
	if not s or not s.karty or typeof(numer) ~= "number" then
		return
	end
	local karta = s.karty[math.floor(numer)]
	if not karta then
		return
	end
	s.karty = nil
	zastosuj(g, karta)
	updateMovement(g)
	local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = predkoscBiegu(s)
	end
	odswiezPauze()
	pokazKarty(g) -- jeśli wpadło kilka leveli naraz
end)

---------------------------------------------------------------- zabójstwa: złoto od razu, exp w kulce do zebrania
Moby.Zabity.Event:Connect(function(_, rodzaj, pozycja, zabojca)
	if not zabojca or not stan[zabojca] then
		return
	end
	local g = zabojca
	local s = stan[g]
	g:SetAttribute("Zabite", (g:GetAttribute("Zabite") or 0) + 1)
	-- złoto (ułamki się sumują, na ekranie pokazujemy całe)
	s.zlotoDokladne = (s.zlotoDokladne or 0) + (ZLOTO_ZA[rodzaj] or 1) * mnoznikZlota(s)
	g:SetAttribute("Zloto", math.floor(s.zlotoDokladne))
	-- wampirzy kieł
	local leczenie = fromAll(s, "healPerKill")
	if leczenie > 0 then
		local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			hum.Health = math.min(hum.MaxHealth, hum.Health + leczenie)
		end
	end
	Kulki.upusc(pozycja, EXP_ZA[rodzaj] or 1)
end)

local function dodajExp(g, ileExp)
	if not stan[g] then
		return
	end
	local exp = (g:GetAttribute("Exp") or 0) + ileExp
	local level = g:GetAttribute("Level") or 1
	while exp >= expNaLevel(level) do
		exp -= expNaLevel(level)
		level += 1
		stan[g].doWyboru += 1
	end
	ustawExp(g, exp, level)
	pokazKarty(g)
end
Kulki.start(dodajExp) -- gracz zebrał kulki

---------------------------------------------------------------- efekty
local function efekt(rozmiar, cf, kolor, ksztalt)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = kolor
	p.Size = rozmiar
	p.CFrame = cf
	if ksztalt then
		p.Shape = ksztalt
	end
	p.Parent = folder
	return p
end

local function zniknij(p, czas)
	TweenService:Create(p, TweenInfo.new(czas), { Transparency = 1 }):Play()
	task.delay(czas, function()
		p:Destroy()
	end)
end

---------------------------------------------------------------- bronie
local pociski = {} -- { czesc, kierunek, przelecial, obrazenia, gracz }

-- ziemia zatrzymuje wszystko, co rzucone albo wystrzelone (ta sama wysokość podłogi, po której chodzą moby)
local function podZiemia(p)
	return p.Y < Mapa.wysokosc(p.X, p.Z)
end

-- czy na prostej od a do b nie ma ziemi (sprawdza punkt co ok. 1 studsa)
local function czystyStrzal(a, b)
	local n = math.ceil((b - a).Magnitude)
	for i = 1, n do
		if podZiemia(a:Lerp(b, i / n)) then
			return false
		end
	end
	return true
end

-- najbliższe moby, w które da się trafić z punktu start (nie zasłania ich ziemia)
local function najblizszeMoby(poz, zasieg, ile, start)
	local lista = Moby.wPromieniu(poz, zasieg)
	table.sort(lista, function(a, b)
		return (a.Position - poz).Magnitude < (b.Position - poz).Magnitude
	end)
	local wynik = {}
	for _, mob in lista do
		if #wynik >= ile then
			break
		end
		if czystyStrzal(start, mob.Position) then
			table.insert(wynik, mob)
		end
	end
	return wynik
end

local function pocisk(g, hrp, obr, poz)
	local b = BRONIE.Pocisk
	-- poziom 2: 2 pociski, poziom 4: 3 pociski (coIlePoziomow), każdy Kołczan +1
	local liczba = 1 + math.floor(poz / b.coIlePoziomow) + dodatkowePociski(stan[g])
	local start = hrp.Position - Vector3.new(0, 1.5, 0) -- ok. 1.5 nad stopami (mapa ma różne wysokości)
	for _, cel in najblizszeMoby(hrp.Position, b.zasieg, liczba, start) do
		local kier = cel.Position - start -- prosto w środek moba, także w górę i w dół
		if kier.Magnitude > 0.01 then
			local p = efekt(Vector3.one, CFrame.new(start), Color3.fromRGB(90, 200, 255), Enum.PartType.Ball)
			table.insert(pociski, { czesc = p, kierunek = kier.Unit, przelecial = 0, obrazenia = obr, gracz = g })
		end
	end
end

local function aura(g, hrp, obr, poz)
	local promien = BRONIE.Aura.promien + (poz - 1) * BRONIE.Aura.promienCoPoziom
	local srodek = hrp.Position
	for _, mob in Moby.wPromieniu(srodek, promien) do
		Moby.obrazenia(mob, obr, g)
	end
	local k = efekt(
		Vector3.new(0.2, promien * 2, promien * 2),
		CFrame.new(srodek.X, srodek.Y - 2.85, srodek.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(255, 220, 80),
		Enum.PartType.Cylinder
	)
	k.Transparency = 0.6
	zniknij(k, 0.3)
end

local function ciecie(g, hrp, obr, poz)
	local b = BRONIE.Ciecie
	local dlugosc = b.dlugosc + (poz - 1) * b.dlugoscCoPoziom
	local przod = hrp.CFrame.LookVector * Vector3.new(1, 0, 1)
	if przod.Magnitude < 0.01 then
		return
	end
	-- od poziomu 3 tnie też do tyłu
	local kierunki = poz >= 3 and { przod.Unit, -przod.Unit } or { przod.Unit }
	for _, kier in kierunki do
		local srodek = hrp.Position + kier * (dlugosc / 2)
		local cf = CFrame.lookAt(srodek, srodek + kier)
		for _, mob in Moby.wPromieniu(srodek, dlugosc / 2 + b.szerokosc) do
			local lok = cf:PointToObjectSpace(mob.Position)
			local r = mob.Size.X / 2
			if math.abs(lok.X) <= b.szerokosc / 2 + r and math.abs(lok.Z) <= dlugosc / 2 + r then
				Moby.obrazenia(mob, obr, g)
			end
		end
		local e = efekt(Vector3.new(b.szerokosc, 0.3, dlugosc), cf, Color3.new(1, 1, 1))
		e.Transparency = 0.3
		zniknij(e, 0.2)
	end
end

-- broń może zwrócić false: nie było w co strzelić
local FUNKCJE = { Pocisk = pocisk, Aura = aura, Ciecie = ciecie }
for id in Weapons.Config do
	FUNKCJE[id] = function(g, hrp, obr, poz)
		return weapons:fire(id, g, hrp, obr, poz, dodatkowePociski(stan[g]))
	end
end

---------------------------------------------------------------- pętle
RunService.Heartbeat:Connect(function(dt)
	if Moby.pauza then
		return
	end
	weapons:update(dt)
	local b = BRONIE.Pocisk
	for i = #pociski, 1, -1 do
		local pc = pociski[i]
		local krok = b.predkosc * dt
		local nowa = pc.czesc.Position + pc.kierunek * krok
		pc.przelecial += krok
		pc.czesc.CFrame = CFrame.new(nowa)
		local wZiemi = podZiemia(nowa)
		local trafiony = not wZiemi and Moby.wPromieniu(nowa, b.promien)[1]
		if trafiony or wZiemi or pc.przelecial >= b.zasieg then
			if trafiony then
				Moby.obrazenia(trafiony, pc.obrazenia, pc.gracz)
			end
			pc.czesc:Destroy()
			table.remove(pociski, i)
		end
	end
end)

RunService.Heartbeat:Connect(function()
	if Moby.pauza then
		return
	end
	local teraz = os.clock()
	for g, s in stan do
		local postac = g.Character
		local hum = postac and postac:FindFirstChildOfClass("Humanoid")
		local hrp = postac and postac:FindFirstChild("HumanoidRootPart")
		-- BETA: NO SHOOTING w panelu admina wstrzymuje tylko nowe strzały, to, co już leci, leci dalej
		if hum and hrp and hum.Health > 0 and not g:GetAttribute("Admin_NoShooting") then
			for nazwa in s.bronie do
				if teraz >= (s.nastepny[nazwa] or 0) then
					local obr, co, poz = statBroni(s, nazwa)
					s.nastepny[nazwa] = teraz + co
					if FUNKCJE[nazwa](g, hrp, obr, poz) == false then
						s.nastepny[nazwa] = teraz + 0.2 -- bez celu nie czeka całego odstępu, tylko zaraz próbuje znowu
					end
				end
			end
		end
	end
end)

---------------------------------------------------------------- skrzynki z przedmiotami
local lup = RS:WaitForChild("Lup") -- serwer -> klient: okienko z łupem albo komunikat
local skrzynki = workspace:FindFirstChild("Skrzynki") or Instance.new("Folder")
skrzynki.Name = "Skrzynki"
skrzynki.Parent = workspace

local function kolorRzadkosci(nazwa)
	for _, r in RZADKOSCI_P do
		if r.name == nazwa then
			return r.color
		end
	end
	return Color3.new(1, 1, 1)
end

local function losujPrzedmiot()
	local pule, suma = {}, 0
	for _, p in BalanceConfig.ITEMS do
		pule[p.rarity] = pule[p.rarity] or {}
		table.insert(pule[p.rarity], p)
	end
	for _, r in RZADKOSCI_P do
		suma += if pule[r.name] then r.chance else 0 -- rzadkość bez przedmiotów nie wypada
	end
	local x = math.random() * suma
	local pula = pule[BalanceConfig.ITEMS[1].rarity]
	for _, r in RZADKOSCI_P do
		if pule[r.name] and r.chance > 0 then
			pula = pule[r.name]
			x -= r.chance
			if x <= 0 then
				break
			end
		end
	end
	return pula[math.random(1, #pula)]
end

local function opiszPrzedmioty(s)
	local linie = {}
	for _, p in BalanceConfig.ITEMS do
		local n = ile(s, p.id)
		if n > 0 then
			table.insert(linie, p.name .. " x" .. n)
		end
	end
	return table.concat(linie, "\n")
end

local function dajPrzedmiot(g, p)
	local s = stan[g]
	s.przedmioty[p.id] = ile(s, p.id) + 1
	ustawZdrowie(g)
	local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = predkoscBiegu(s)
	end
	g:SetAttribute("Pancerz", pancerz(s))
	updateMovement(g)
	g:SetAttribute("Przedmioty", opiszPrzedmioty(s))
end

-- MODEL SKRZYNI: ReplicatedStorage.ModelSkrzyni.
local ModelSkrzyni = require(RS:WaitForChild("ModelSkrzyni")) -- model skrzyni (ten sam w oknie otwierania u klienta)
local SZER, GLEB = ModelSkrzyni.SZER, ModelSkrzyni.GLEB
local WYS_KORPUSU, WYS_CALA = ModelSkrzyni.WYS_KORPUSU, ModelSkrzyni.WYS_CALA
local KAT_OTWARCIA = ModelSkrzyni.KAT_OTWARCIA
local czesc = ModelSkrzyni.czesc
local zbudujSkrzynke = ModelSkrzyni.zbuduj

-- lekka animacja: wieko odskakuje do tyłu, ze środka bije światło w kolorze rzadkości łupu,
-- w górę leci świecąca kulka, po chwili skrzynia znika
local function animacjaOtwarcia(k, kolor)
	k:SetAttribute("Otwarta", true) -- HUD chowa cenę, drugi raz się nie otworzy
	local prompt = k:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt:Destroy()
	end
	local baza = k.CFrame * CFrame.new(0, -WYS_CALA / 2, 0)
	local zawias = baza * CFrame.new(0, WYS_KORPUSU, GLEB / 2)
	local wieko = {}
	local folderWieka = k:FindFirstChild("Wieko")
	for _, p in folderWieka and folderWieka:GetChildren() or {} do
		table.insert(wieko, { p, zawias:ToObjectSpace(p.CFrame) })
	end
	-- kolizja już tylko na korpusie (kto stał na wieku, staje na skrzyni)
	k.Size = Vector3.new(k.Size.X, WYS_KORPUSU, k.Size.Z)
	k.CFrame = baza * CFrame.new(0, WYS_KORPUSU / 2, 0)
	-- światło ze środka
	local blask = czesc(k, "Part", Vector3.new(SZER - 0.4, 0.1, GLEB - 0.4), baza * CFrame.new(0, WYS_KORPUSU - 0.03, 0), kolor, Enum.Material.Neon)
	local swiatlo = Instance.new("PointLight")
	swiatlo.Color = kolor
	swiatlo.Brightness = 3
	swiatlo.Range = 14
	swiatlo.Parent = blask
	local kulka = efekt(Vector3.one * 0.9, baza * CFrame.new(0, WYS_KORPUSU, 0), kolor, Enum.PartType.Ball)
	TweenService:Create(kulka, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = baza * CFrame.new(0, WYS_KORPUSU + 4, 0),
		Size = Vector3.one * 0.3,
		Transparency = 1,
	}):Play()
	task.delay(0.8, function()
		kulka:Destroy()
	end)
	task.spawn(function()
		-- wieko: obrót wokół zawiasu, z lekkim odbiciem na końcu
		local start = os.clock()
		while k.Parent do
			local t = math.min((os.clock() - start) / 0.35, 1)
			local obrot = zawias * CFrame.Angles(KAT_OTWARCIA * TweenService:GetValue(t, Enum.EasingStyle.Back, Enum.EasingDirection.Out), 0, 0)
			for _, c in wieko do
				c[1].CFrame = obrot * c[2]
			end
			if t >= 1 then
				break
			end
			RunService.Heartbeat:Wait()
		end
		-- chwila na popatrzenie, potem skrzynia gaśnie i znika
		task.wait(0.9)
		if not k.Parent then
			return
		end
		local zanik = TweenInfo.new(0.35)
		for _, d in k:GetDescendants() do
			if d:IsA("BasePart") then
				TweenService:Create(d, zanik, { Transparency = 1 }):Play()
			elseif d:IsA("PointLight") then
				TweenService:Create(d, zanik, { Brightness = 0 }):Play()
			end
		end
		task.wait(0.35)
		k:Destroy()
	end)
end

local function otworz(g, skrzynka)
	local s = stan[g]
	local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
	if not s or not skrzynka.Parent or skrzynka:GetAttribute("Otwarta") or not hum or hum.Health <= 0 or Moby.pauza then
		return
	end
	local koszt = kosztSkrzynki(s)
	local zaDarmo = g:GetAttribute("Admin_Zloto") == true -- admin: nielimitowane złoto
	if not zaDarmo and math.floor(s.zlotoDokladne or 0) < koszt then
		-- za mało złota: nic się nie dzieje
		return
	end
	if not zaDarmo then
		s.zlotoDokladne -= koszt
	end
	s.otwarte += 1
	g:SetAttribute("Zloto", math.floor(s.zlotoDokladne))
	g:SetAttribute("KosztSkrzynki", kosztSkrzynki(s))
	local p = losujPrzedmiot()
	local kolor = kolorRzadkosci(p.rarity)
	-- łup czeka w oknie skrzynki: gra stoi, dopóki gracz nie kliknie ZABIERZ albo WYRZUĆ
	s.lup = p
	hum.WalkSpeed = 0
	odswiezPauze()
	animacjaOtwarcia(skrzynka, kolor)
	local kolory, poziom = {}, 1
	for i, r in RZADKOSCI_P do
		kolory[i] = r.color
		if r.name == p.rarity then
			poziom = i
		end
	end
	lup:FireClient(g, {
		nazwa = p.name,
		rzadkosc = p.rarity,
		opis = BalanceConfig.describe(p),
		kolor = kolor,
		poziom = poziom,
		kolory = kolory,
		ikona = p.icon or "",
	})
end

-- odpowiedź z okna skrzynki: "zabierz" daje łup, "wyrzuc" go wyrzuca; w obu razach gra rusza dalej
lup.OnServerEvent:Connect(function(g, wybor)
	local s = stan[g]
	if not s or not s.lup then
		return
	end
	local p = s.lup
	s.lup = nil
	if wybor == "zabierz" then
		dajPrzedmiot(g, p)
	end
	local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = predkoscBiegu(s)
	end
	odswiezPauze()
	pokazKarty(g)
end)

-- dobre miejsce na skrzynię: na mapie, nie na rampie, nie w drzewie, skale ani ruinie (Mapa.czyWolne),
-- cała na płaskim (nie wisi nad urwiskiem, nie wchodzi w ścianę) i co najmniej odstep od innych skrzyń
local function dobreMiejsce(x, z, odstep)
	if not Mapa.czyWolne(x, z, 3) then
		return false
	end
	local h = Mapa.wysokosc(x, z)
	for _, d in { { -2.5, -2.5 }, { 2.5, -2.5 }, { -2.5, 2.5 }, { 2.5, 2.5 } } do
		if math.abs(Mapa.wysokosc(x + d[1], z + d[2]) - h) > 0.01 then
			return false
		end
	end
	for _, k in skrzynki:GetChildren() do
		if (Vector3.new(k.Position.X, 0, k.Position.Z) - Vector3.new(x, 0, z)).Magnitude < odstep then
			return false
		end
	end
	return true
end

-- skrzynia na ziemi w punkcie (x, z), obrócona przodem (zamkiem) w stronę kąta kat
local function nowaSkrzynka(x, z, kat)
	local k = zbudujSkrzynke(CFrame.new(x, Mapa.wysokosc(x, z), z) * CFrame.Angles(0, kat, 0))
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = "Chest"
	prompt.Style = Enum.ProximityPromptStyle.Custom -- wygląd: StarterPlayerScripts.PikselPrompt
	prompt.HoldDuration = 0 -- skrzynka otwiera się od razu po naciśnięciu
	prompt.MaxActivationDistance = CHESTS.openDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = k
	prompt.Triggered:Connect(function(g)
		otworz(g, k)
	end)
	k.Parent = skrzynki
	return k
end

-- na starcie gry: CHESTS.count skrzyń w losowych miejscach całej mapy; otwarte nie wracają
local function rozstawSkrzynki(potrzeba)
	local bok = Mapa.N * Mapa.ROZMIAR
	local ile = 0
	for proba = 1, 20000 do
		if ile >= potrzeba then
			break
		end
		local x, z = (math.random() - 0.5) * bok, (math.random() - 0.5) * bok
		-- środki kafelków zostają wolne, bo tam pojawiają się gracze
		local sx, sz = x % Mapa.ROZMIAR - Mapa.ROZMIAR / 2, z % Mapa.ROZMIAR - Mapa.ROZMIAR / 2
		-- skrzynie nie stoją obok siebie; gdyby brakło miejsca, wystarczy mniejszy odstęp
		if sx * sx + sz * sz > 64 and dobreMiejsce(x, z, if proba <= 10000 then 40 else 8) then
			nowaSkrzynka(x, z, math.random() * math.pi * 2)
			ile += 1
		end
	end
	if ile < potrzeba then
		warn("Skrzynki: zmieściło się tylko " .. ile .. " z " .. potrzeba)
	end
end
local rozstawione = CHESTS.count
rozstawSkrzynki(rozstawione)

---------------------------------------------------------------- BETA: panel admina (tylko właściciel gry albo Studio)
-- Część bety: przy usuwaniu bety skasuj ten blok do końca pliku, RS.Admin i StarterPlayerScripts.AdminPanel, a do tego
-- StarterPlayerScripts.AdminHitboxes i SSS.Balance (w ich nagłówkach jest, co usunąć razem z nimi).
local admin = RS:WaitForChild("Admin")
workspace:SetAttribute("Admin_MaxMobow", Moby.MAX_MOBOW) -- panel pokazuje aktualny limit mobów
local function jestAdminem(g)
	if RunService:IsStudio() then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return g.UserId == game.CreatorId
	end
	local ok, ranga = pcall(g.GetRankInGroup, g, game.CreatorId)
	return ok and ranga == 255
end
local PRZELACZNIKI = {
	Niesmiertelny = "gracz", JedenHit = "gracz", Zloto = "gracz", Hitboxes = "gracz", NoShooting = "gracz",
	BezSpawnu = "swiat", FreezeMobs = "swiat",
}

-- HITBOXES, drawn by StarterPlayerScripts.AdminHitboxes: the numbers that Moby counts hits and touches with
local function hitboxShapes()
	local enemies = {}
	for name, r in Moby.RODZAJE do
		-- ground = the point under the enemy that touches are counted from, seen from the middle of its body
		enemies[name] = { radius = r.rozmiar / 2, height = r.wysokosc, ground = -r.srodek.Position }
	end
	return { enemies = enemies, player = Moby.HITBOX.player, rib = Moby.HITBOX.rib }
end
-- and the circle of a golem's slam at the moment GolemBrain checks who is inside
require(script.Parent:WaitForChild("GolemBrain")).onStrike = function(middle, reach, height)
	for _, g in Players:GetPlayers() do
		if g:GetAttribute("Admin_Hitboxes") then
			admin:FireClient(g, "slam", middle, reach, height)
		end
	end
end

-- skrzynka z panelu: tuż przy graczu, najlepiej przed nim i na tej samej wysokości, zamkiem do niego
local function skrzynkaObok(g)
	local hrp = g.Character and g.Character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	local o, przod = hrp.Position, hrp.CFrame.LookVector
	local kat0 = math.atan2(przod.Z, przod.X)
	local stopy = Mapa.wysokosc(o.X, o.Z)
	for _, tenSamPoziom in { true, false } do
		for odl = 7, 40, 3 do
			for i = 0, 15 do
				local kat = kat0 + (if i % 2 == 0 then 1 else -1) * math.ceil(i / 2) * math.pi / 8 -- od przodu na boki
				local x, z = o.X + math.cos(kat) * odl, o.Z + math.sin(kat) * odl
				if (not tenSamPoziom or math.abs(Mapa.wysokosc(x, z) - stopy) < 6) and dobreMiejsce(x, z, 6) then
					nowaSkrzynka(x, z, math.atan2(x - o.X, z - o.Z))
					return
				end
			end
		end
	end
end

admin.OnServerEvent:Connect(function(g, co, arg, count)
	if not jestAdminem(g) or not stan[g] then
		return
	end
	if co == "przelacz" and PRZELACZNIKI[arg] then
		local obiekt = PRZELACZNIKI[arg] == "swiat" and workspace or g
		obiekt:SetAttribute("Admin_" .. arg, not obiekt:GetAttribute("Admin_" .. arg))
		if arg == "Niesmiertelny" and g:GetAttribute("Admin_Niesmiertelny") then
			local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.Health = hum.MaxHealth
			end
		elseif arg == "Hitboxes" then
			admin:FireClient(g, "hitboxes", if g:GetAttribute("Admin_Hitboxes") then hitboxShapes() else nil)
		end
	elseif co == "level" and (arg == 1 or arg == 5) then
		local level = (g:GetAttribute("Level") or 1) + arg
		stan[g].doWyboru += arg
		ustawExp(g, 0, level)
		pokazKarty(g)
	elseif co == "zloto" and arg == 1000 then
		local s = stan[g]
		s.zlotoDokladne = (s.zlotoDokladne or 0) + 1000
		g:SetAttribute("Zloto", math.floor(s.zlotoDokladne))
	elseif co == "wyczysc" then
		Moby.wyczysc()
	elseif co == "skrzynka" then
		skrzynkaObok(g)
	elseif co == "mob" and typeof(arg) == "string" and Moby.RODZAJE[arg] and (count == 1 or count == 10) then
		local hrp = g.Character and g.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			Moby.spawnNear(arg, hrp.Position, hrp.CFrame.LookVector, count) -- limity mobów sprawdza Moby
		end
	elseif co == "czas" and arg == 300 then
		Moby.dodajCzas(300)
	elseif co == "limit" and typeof(arg) == "number" and arg == arg then
		Moby.MAX_MOBOW = math.clamp(math.floor(arg), 1, 500)
		workspace:SetAttribute("Admin_MaxMobow", Moby.MAX_MOBOW)
	end
end)

-- BALANCE, panel balansu (SSS.Balance zmienia liczby, StarterPlayerScripts.BalancePanel to jego okno). Gra czyta liczby na
-- bieżąco; niżej jest tylko to, co po zmianie trzeba odświeżyć u tych, którzy już grają
Balance.start({
	isAdmin = jestAdminem,
	oldWeapons = BRONIE,
	weaponsInGame = WEAPONS_IN_GAME,
	pause = odswiezPauze,
	players = function()
		local teraz = os.clock()
		for g, s in stan do
			ustawZdrowie(g)
			updateMovement(g)
			g:SetAttribute("Pancerz", pancerz(s))
			g:SetAttribute("KosztSkrzynki", kosztSkrzynki(s))
			local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
			if hum and not s.karty and not s.lup then
				hum.WalkSpeed = predkoscBiegu(s)
			end
			for nazwa, kiedy in s.nastepny do -- broń z krótszym odstępem nie czeka do końca starego
				local _, co = statBroni(s, nazwa)
				s.nastepny[nazwa] = math.min(kiedy, teraz + co)
			end
			dodajExp(g, 0) -- pasek expa; gdy próg spadł, od razu level
		end
	end,
	chests = function()
		local stoja = {} -- jeszcze nieotwarte
		for _, k in skrzynki:GetChildren() do
			local prompt = k:FindFirstChildOfClass("ProximityPrompt")
			if prompt then
				prompt.MaxActivationDistance = CHESTS.openDistance
				table.insert(stoja, k)
			end
		end
		local otwarte = rozstawione - #stoja
		local potrzeba = math.max(CHESTS.count - otwarte, 0)
		rozstawione = otwarte + potrzeba
		if potrzeba > #stoja then
			rozstawSkrzynki(potrzeba - #stoja)
		end
		for _ = potrzeba + 1, #stoja do
			table.remove(stoja, math.random(1, #stoja)):Destroy()
		end
	end,
	hitboxes = function()
		for _, g in Players:GetPlayers() do
			if g:GetAttribute("Admin_Hitboxes") then
				admin:FireClient(g, "hitboxes", hitboxShapes())
			end
		end
	end,
})
