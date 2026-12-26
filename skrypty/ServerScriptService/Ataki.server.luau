-- ServerScriptService.Ataki: exp, levele, karty do wyboru, złoto, skrzynie i przedmioty (wersja testowa).
-- Broni i kart na razie nie ma: wszystkie usunięto 26.12.2026, bo powstaną od nowa. Co musi zrobić nowa broń: szukaj niżej "bronie".
-- Zabity mob zostawia kulkę z expem (Kulki), którą trzeba zebrać. Po levelu gra staje i gracz wybiera 1 z 3 kart
-- z BalanceConfig.UPGRADES; dopóki ta tabela jest pusta, level tylko rośnie i nic nie staje.
-- Moby dają też złoto, za które otwiera się skrzynie (model z otwieranym wiekiem) z losowymi przedmiotami.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local Moby = require(script.Parent:WaitForChild("Moby"))
local Mapa = require(script.Parent:WaitForChild("Mapa"))
local Kulki = require(script.Parent:WaitForChild("Kulki"))

-- liczby gracza, leveli, kart, przedmiotów i skrzyń; czytane na bieżąco, bo panel balansu (SSS.Balance) zmienia je w trakcie gry
local BalanceConfig = require(script.Parent:WaitForChild("BalanceConfig"))
local PLAYER, LEVELS, CHESTS = BalanceConfig.PLAYER, BalanceConfig.LEVELS, BalanceConfig.CHESTS
local Balance = require(script.Parent:WaitForChild("Balance")) -- BETA: panel balansu

local levelUp = RS:WaitForChild("LevelUp") -- serwer -> klient: karty; klient -> serwer: wybór

local EXP_ZA = BalanceConfig.EXP
local function expNaLevel(level)
	return math.max(1, LEVELS.exp + level * LEVELS.expPerLevel)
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

---------------------------------------------------------------- stan graczy
local stan = {} -- [Player] = { ulepszenia = {nazwa = poziom}, przedmioty = {id = ile}, karty = nil, doWyboru = 0 }

local function nowyStan()
	return {
		ulepszenia = {}, przedmioty = {},
		upgradeOrder = {}, itemOrder = {}, -- kolejność zdobycia = kolejność slotów na HUD
		otwarte = 0, karty = nil, doWyboru = 0,
	}
end

local function ile(s, id)
	return s.przedmioty[id] or 0
end

-- pauza: moby stoją, dopóki ktoś wybiera kartę albo ma otwarte okno skrzynki
local function odswiezPauze()
	local pauza = Balance.paused -- BETA: PAUSE w panelu balansu
	for g, s in stan do
		local choosing = s.karty ~= nil or s.lup ~= nil
		g:SetAttribute("Choosing", choosing) -- StarterPlayerScripts.Movement: ten gracz stoi
		pauza = pauza or choosing
	end
	Moby.pauza = pauza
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
local function kolorRzadkosci(nazwa)
	for _, r in RZADKOSCI_P do
		if r.name == nazwa then
			return r.color
		end
	end
	return Color3.new(1, 1, 1)
end

-- wszystko, co pokazuje LoadoutHUD: sloty broni i ulepszeń, przedmioty oraz statystyki (atrybut "Loadout", JSON)
local function publishLoadout(g)
	local s = stan[g]
	local items, upgrades = {}, {}
	for _, id in s.itemOrder do
		local p = PRZEDMIOTY[id]
		table.insert(items, {
			name = p.name,
			count = s.przedmioty[id],
			color = kolorRzadkosci(p.rarity):ToHex(),
			icon = p.icon or "",
		})
	end
	for _, id in s.upgradeOrder do
		table.insert(upgrades, { id = id, name = ULEPSZENIA[id].name, level = s.ulepszenia[id] })
	end
	g:SetAttribute("Loadout", HttpService:JSONEncode({
		slots = LEVELS.slots,
		weapons = {}, -- { id, name, level } każdej broni gracza; na razie broni nie ma
		items = items,
		upgrades = upgrades,
		stats = {
			damage = mnoznikObrazen(s),
			attackSpeed = 1 / mnoznikCzasu(s),
			moveSpeed = if PLAYER.speed > 0 then predkoscBiegu(s) / PLAYER.speed else 1,
			gold = mnoznikZlota(s),
			hpPerKill = fromAll(s, "healPerKill"),
			extraBolts = dodatkowePociski(s),
			extraJumps = dodatkoweSkoki(s),
			pickupRange = Kulki.PROMIEN,
			chests = s.otwarte,
		},
	}))
end

local function ustawExp(g, exp, level)
	g:SetAttribute("Exp", exp)
	g:SetAttribute("Level", level)
	g:SetAttribute("ExpMax", expNaLevel(level))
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
	ustawExp(g, 0, 1)
	g:SetAttribute("Zabite", 0)
	g:SetAttribute("Zloto", 0)
	g:SetAttribute("Pancerz", 0)
	updateMovement(g)
	g:SetAttribute("KosztSkrzynki", kosztSkrzynki(stan[g]))
	publishLoadout(g)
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
	odswiezPauze()
end)

local function losujKarty(s)
	local pula = {}
	for nazwa, u in ULEPSZENIA do
		local poz = s.ulepszenia[nazwa] or 0
		if poz == 0 and #s.upgradeOrder >= LEVELS.slots then
			continue -- wszystkie sloty ulepszeń zajęte
		end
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
		s.doWyboru = 0 -- nie ma żadnych kart albo wszystko wymaksowane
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
	if not s.ulepszenia[karta.id] then
		table.insert(s.upgradeOrder, karta.id)
	end
	s.ulepszenia[karta.id] = (s.ulepszenia[karta.id] or 0) + 1
	ustawZdrowie(g)
	publishLoadout(g)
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

---------------------------------------------------------------- bronie
-- Na razie nie ma żadnej, stare są w wersji 275 miejsca. Nowa broń:
--   - trafia przez Moby.wPromieniu i Moby.obrazenia(mob, ile, gracz); wtedy działają złoto, exp i ONE HIT KILL z panelu admina
--   - liczy przedmioty gracza: obrażenia * mnoznikObrazen(s), odstęp * mnoznikCzasu(s), pociski + dodatkowePociski(s)
--   - stoi, gdy Moby.pauza, i nie zaczyna strzału, gdy gracz ma atrybut Admin_NoShooting (NO SHOOTING w panelu admina)
--   - pokazuje się w slocie na HUD przez pole weapons w publishLoadout, a w panelu BALANCE po dopisaniu jej w SSS.Balance

---------------------------------------------------------------- skrzynki z przedmiotami
local lup = RS:WaitForChild("Lup") -- serwer -> klient: okienko z łupem albo komunikat
local skrzynki = workspace:FindFirstChild("Skrzynki") or Instance.new("Folder")
skrzynki.Name = "Skrzynki"
skrzynki.Parent = workspace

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

local function dajPrzedmiot(g, p)
	local s = stan[g]
	if ile(s, p.id) == 0 then
		table.insert(s.itemOrder, p.id)
	end
	s.przedmioty[p.id] = ile(s, p.id) + 1
	ustawZdrowie(g)
	local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = predkoscBiegu(s)
	end
	g:SetAttribute("Pancerz", pancerz(s))
	updateMovement(g)
	publishLoadout(g)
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
	publishLoadout(g)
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
	pause = odswiezPauze,
	players = function()
		for g, s in stan do
			ustawZdrowie(g)
			updateMovement(g)
			g:SetAttribute("Pancerz", pancerz(s))
			g:SetAttribute("KosztSkrzynki", kosztSkrzynki(s))
			local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
			if hum and not s.karty and not s.lup then
				hum.WalkSpeed = predkoscBiegu(s)
			end
			dodajExp(g, 0) -- pasek expa; gdy próg spadł, od razu level
			publishLoadout(g)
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
