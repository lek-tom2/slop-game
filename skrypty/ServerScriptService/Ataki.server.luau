-- ServerScriptService.Ataki: exp, levele, karty do wyboru, złoto, skrzynie i przedmioty (wersja testowa).
-- Zabity mob zostawia kulkę z expem (Kulki), którą trzeba zebrać. Po levelu gracz wybiera 1 z 3 kart (sam na serwerze: gra wtedy staje)
-- z BalanceConfig.UPGRADES: pismo daje jedną statystykę, a karta broni broń albo ulepszenie tylko do niej. Co wypada, losuje SSS.Loot,
-- a co gracz ma i co mu to razem daje, liczy SSS.PlayerStats.
-- Moby dają też złoto, za które otwiera się skrzynie (model z otwieranym wiekiem) z losowymi przedmiotami.
-- Bronie strzelają same: co robi która, liczy SSS.Weapons, a rysuje ją gracz (StarterPlayerScripts.WeaponsView).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local Moby = require(script.Parent:WaitForChild("Moby"))
local Mapa = require(script.Parent:WaitForChild("Mapa"))
local Kulki = require(script.Parent:WaitForChild("Kulki"))
local GoldCoins = require(script.Parent:WaitForChild("GoldCoins"))
local COINS = require(RS:WaitForChild("GoldCoinsConfig")).COINS -- [kind of enemy] = how many coins fly out of it
local PlayerStats = require(script.Parent:WaitForChild("PlayerStats"))
local PlayerShield = require(script.Parent:WaitForChild("PlayerShield"))
local Loot = require(script.Parent:WaitForChild("Loot"))
local Weapons = require(script.Parent:WaitForChild("Weapons"))
local LootOdds = require(script.Parent:WaitForChild("LootOdds"))
local Vases = require(script.Parent:WaitForChild("Vases"))
local BossTotems = require(script.Parent:WaitForChild("BossTotems"))
local BossSummon = require(script.Parent:WaitForChild("BossSummon"))
local Purchases = require(script.Parent:WaitForChild("Purchases"))
local PurchaseConfig = require(script.Parent:WaitForChild("PurchaseConfig"))
require(script.Parent:WaitForChild("PlayerColors")).start() -- colored outlines around the players

-- liczby gracza, leveli, kart, przedmiotów i skrzyń; czytane na bieżąco, bo panel balansu (SSS.Balance) zmienia je w trakcie gry
local BalanceConfig = require(script.Parent:WaitForChild("BalanceConfig"))
local PLAYER, LEVELS, CHESTS = BalanceConfig.PLAYER, BalanceConfig.LEVELS, BalanceConfig.CHESTS
local Balance = require(script.Parent:WaitForChild("Balance")) -- BETA: panel balansu

local levelUp = RS:WaitForChild("LevelUp") -- serwer -> klient: karty i przyciski pod nimi; klient -> serwer: wybór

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

---------------------------------------------------------------- bronie: skąd wiedzą o mobach, ziemi i graczu
local weaponEvents = Instance.new("RemoteEvent") -- serwer -> klient: zaczął się atak, który trzeba narysować
weaponEvents.Name = "WeaponEvents"
weaponEvents.Parent = RS
local weapons = Weapons.new({
	enemiesInRadius = Moby.wPromieniu,
	groundHeight = Mapa.wysokosc,
	level = PlayerStats.cardLevel,
	card = PlayerStats.card,
	cooldown = PlayerStats.cooldown,
	size = PlayerStats.size,
	projectiles = PlayerStats.projectiles,
	hit = PlayerStats.hit,
	playerAlive = function(g)
		local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
		return hum ~= nil and hum.Health > 0
	end,
	show = function(look)
		weaponEvents:FireAllClients(look)
	end,
})

---------------------------------------------------------------- stan graczy
-- [Player] = { otwarte = ile skrzyń za złoto (od tego rośnie cena), freeOpened = ile darmowych po bossach,
-- zlotoDokladne = z ułamkami, karty = z czego teraz wybiera, doWyboru = ile razy jeszcze
-- wybierze, used = ile razy użył przycisków (bez kupionych użyć; REMOVE pod kartami i w oknie skrzyni liczy się razem), removed i
-- removedItems = karty i przedmioty wyrzucone na stałe ([id] = true), paidRemove = któryś z nich wyrzucił kupionym użyciem, odds =
-- szanse w procentach dla otwartego okna, lup = { item, rarity }, przedmiot w otwartym oknie skrzyni i numer jego rzadkości,
-- choosing = ma otwarte okno, safeUntil = do kiedy (os.clock) nic go wtedy nie rani }
local stan = {}

local function nowyStan()
	return {
		otwarte = 0, freeOpened = 0, zlotoDokladne = 0, karty = nil, doWyboru = 0,
		used = { remove = 0, skip = 0, shuffle = 0 }, removed = {}, removedItems = {}, paidRemove = false,
		choosing = false, safeUntil = 0,
	}
end

-- wybiera kartę albo ma otwarte okno skrzynki
local function isChoosing(s)
	return s.karty ~= nil or s.lup ~= nil
end

-- pauza: moby stoją, dopóki wybiera ktoś, kto jest na serwerze sam. Przy dwóch i więcej graczach gra idzie dalej, a tego,
-- kto wybiera, przez PLAYER.choosingSafe sekund nic nie rani (i jeszcze PLAYER.safeAfterChoosing po zamknięciu okna)
local function odswiezPauze()
	local first = next(stan)
	local alone = first ~= nil and next(stan, first) == nil
	local pauza = Balance.paused -- BETA: PAUSE w panelu balansu
	local now = os.clock()
	for g, s in stan do
		local choosing = isChoosing(s)
		g:SetAttribute("Choosing", choosing) -- StarterPlayerScripts.Movement: ten gracz stoi
		pauza = pauza or alone and choosing
		if choosing and (not s.choosing or Moby.pauza) then
			s.safeUntil = now + PLAYER.choosingSafe -- also when somebody joins and the pause ends with his window open
		elseif s.choosing and not choosing then
			s.safeUntil = if Moby.pauza then 0 else math.min(s.safeUntil, now + PLAYER.safeAfterChoosing)
		end
		s.choosing = choosing
	end
	Moby.pauza = pauza
end
Moby.isSafe = function(g)
	local s = stan[g]
	return s ~= nil and os.clock() < s.safeUntil
end

local function predkoscBiegu(g)
	return PLAYER.speed * PlayerStats.moveSpeed(g)
end
local function kosztSkrzynki(s)
	return math.floor(CHESTS.cost * CHESTS.growth ^ s.otwarte)
end
-- takes gold; false = he has too little. With FREE GOLD from the admin panel everything is free
local function pay(g, price)
	local s = stan[g]
	if g:GetAttribute("Admin_Zloto") ~= true then
		if math.floor(s.zlotoDokladne) < price then
			return false
		end
		s.zlotoDokladne -= price
		g:SetAttribute("Zloto", math.floor(s.zlotoDokladne))
	end
	return true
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
	local run = PlayerStats.run(g)
	local items, weapons, upgrades = {}, {}, {}
	for _, id in run.itemOrder do
		local p = PRZEDMIOTY[id]
		table.insert(items, {
			name = p.name,
			count = run.items[id],
			color = kolorRzadkosci(p.rarity):ToHex(),
			icon = p.icon or "",
		})
	end
	for _, id in run.cardOrder do
		local u = ULEPSZENIA[id]
		table.insert(if u.weapon then weapons else upgrades, { id = id, name = u.name, icon = u.icon, level = run.cards[id].level })
	end
	g:SetAttribute("Loadout", HttpService:JSONEncode({
		slots = LEVELS.slots,
		weapons = weapons,
		items = items,
		upgrades = upgrades,
		stats = {
			damage = PlayerStats.damage(g),
			attackSpeed = PlayerStats.attackSpeed(g),
			critChance = PlayerStats.critChance(g),
			critDamage = PlayerStats.critDamage(g),
			extraBolts = PlayerStats.projectiles(g),
			size = PlayerStats.size(g),
			lifesteal = PlayerStats.total(g, "lifesteal"),
			regen = PLAYER.regen * PlayerStats.maxHealth(g) + PlayerStats.total(g, "regen"),
			shield = math.max(0, PlayerStats.total(g, "shield")),
			armor = PlayerStats.armor(g),
			moveSpeed = PlayerStats.moveSpeed(g),
			gold = PlayerStats.gold(g),
			exp = 1 + PlayerStats.total(g, "exp"),
			difficulty = 1 + PlayerStats.total(g, "difficulty"),
			luck = PlayerStats.total(g, "luck"),
			hpPerKill = PlayerStats.total(g, "healPerKill"),
			extraJumps = math.max(0, PlayerStats.total(g, "jumps")),
			pickupRange = Kulki.PROMIEN,
			chests = stan[g].otwarte + stan[g].freeOpened,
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
	local przybylo = if hum then PlayerStats.maxHealth(g) - hum.MaxHealth else 0
	if przybylo ~= 0 then
		hum.MaxHealth += przybylo
		if hum.Health > 0 then
			hum.Health = math.min(hum.Health + math.max(przybylo, 0), hum.MaxHealth)
		end
	end
end

-- po każdej zmianie tego, co gracz ma: tu idzie wszystko, co czytają inne skrypty. Reszta (obrażenia, kryty, szczęście, exp,
-- złoto...) liczy się dopiero wtedy, gdy jest potrzebna
local function refreshStats(g)
	ustawZdrowie(g)
	PlayerShield.setMax(g, math.max(0, PlayerStats.total(g, "shield")))
	g:SetAttribute("Pancerz", PlayerStats.armor(g)) -- Moby
	g:SetAttribute("Difficulty", math.max(0, PlayerStats.total(g, "difficulty"))) -- Moby: o tyle więcej mobów i szybciej
	g:SetAttribute("MoveSpeed", predkoscBiegu(g)) -- StarterPlayerScripts.Movement
	g:SetAttribute("ExtraJumps", math.max(0, PlayerStats.total(g, "jumps")))
	publishLoadout(g)
end

local function reset(g)
	stan[g] = nowyStan()
	weapons:clear(g)
	PlayerStats.reset(g)
	if ULEPSZENIA[LEVELS.startWeapon] then
		PlayerStats.addCard(g, LEVELS.startWeapon, 1, {})
	end
	PlayerShield.reset(g)
	ustawExp(g, 0, 1)
	g:SetAttribute("Zabite", 0)
	g:SetAttribute("Zloto", 0)
	g:SetAttribute("KosztSkrzynki", kosztSkrzynki(stan[g]))
	refreshStats(g)
	odswiezPauze()
end

local function dolaczyl(g)
	reset(g)
	g.CharacterAdded:Connect(function(postac)
		reset(g) -- nowe życie = nowy bieg
		local hum = postac:WaitForChild("Humanoid", 10)
		if hum and g.Character == postac then
			ustawZdrowie(g)
			hum.WalkSpeed = predkoscBiegu(g)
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
	PlayerStats.forget(g)
	odswiezPauze()
end)

-- karta tak, jak pokazuje ją okno wyboru (StarterPlayerScripts.CardWindow)
local function cardForWindow(card)
	local u = ULEPSZENIA[card.id]
	local rarity = card.quality and BalanceConfig.CARD_RARITIES[card.quality]
	return {
		typ = if u.weapon then "bron" else "ulepszenie",
		id = card.id,
		icon = u.icon,
		tytul = u.name,
		opis = if rarity then BalanceConfig.describeCard(u, card.quality, card.stats) else u.text or "",
		level = card.level, -- który raz ją weźmie; 1 = jeszcze jej nie ma
		rarity = rarity and rarity.name, -- karta, która dopiero daje broń, nie ma jakości
		color = rarity and rarity.color,
	}
end

-- A button under the cards, REMOVE is in the chest window too: how many uses he has, the gold for the next one, and whether that
-- one was bought for Robux. The uses of this run go first, for free and then for gold. A bought one goes when they are over or when
-- he has too little gold.
local function nextUse(g, name)
	local buttons, used = LEVELS.buttons, stan[g].used[name]
	local ofRun, bought = math.max(buttons.uses - used, 0), Purchases.left(g, name)
	local free = used < buttons.free or g:GetAttribute("Admin_Zloto")
	local price = if free then 0 else math.floor(buttons.price * buttons.growth ^ (used - buttons.free))
	if bought > 0 and (ofRun == 0 or stan[g].zlotoDokladne < price) then
		return ofRun + bought, 0, true
	end
	return ofRun + bought, price, false
end

-- he uses it: a bought use goes or he pays with gold. Returns why he cannot: "limit" or "poor"
local function use(g, name)
	local left, price, bought = nextUse(g, name)
	if left == 0 then
		return "limit"
	elseif not pay(g, price) then
		return "poor"
	elseif bought then
		Purchases.spend(g, name)
		stan[g].paidRemove = stan[g].paidRemove or name == "remove"
	else
		stan[g].used[name] += 1
	end
	return nil
end

-- he wants to buy more uses of it; false = he cannot
local function buy(g, name)
	return stan[g].used[name] ~= nil and nextUse(g, name) == 0 and Purchases.prompt(g, name)
end

-- the button as the windows show it
local function buttonForWindow(g, name)
	local left, price = nextUse(g, name)
	return { left = left, price = price, buy = if left == 0 then Purchases.offer(g, name) else nil }
end

-- the chances for the list in the window, of the next cards and of the next chest; counted again only for other cards or other luck
local function oddsForWindow(g)
	local s, luck = stan[g], PlayerStats.total(g, "luck")
	if not s.odds or s.odds.karty ~= s.karty or s.odds.luck ~= luck then
		local list = LootOdds.list(g, s.removed, s.karty)
		table.insert(list, LootOdds.chests(g, s.removedItems))
		s.odds = { karty = s.karty, luck = luck, list = list }
	end
	return s.odds.list
end

-- Opens the window with the cards he can choose from now. With a note the cards are the same and only the buttons change:
-- "limit" or "poor" = why the button he has just used does not work, "bought" or "cancelled" = how buying more uses ended.
-- They go out again, because if his window has closed, he would stand and choose forever
local function sendCards(g, note)
	local s = stan[g]
	local cards, buttons, showOdds = {}, {}, s.paidRemove
	for i, card in s.karty do
		cards[i] = cardForWindow(card)
	end
	for name in s.used do
		buttons[name] = buttonForWindow(g, name)
		showOdds = showOdds or PurchaseConfig.random[name] and (buttons[name].buy ~= nil or Purchases.left(g, name) > 0)
	end
	levelUp:FireClient(g, cards, g:GetAttribute("Level"), buttons, note, if showOdds then oddsForWindow(g) else nil)
end

local function pokazKarty(g)
	local s = stan[g]
	if not s or s.karty or s.lup or s.doWyboru <= 0 then
		return -- with a chest open the cards come after it
	end
	local karty = Loot.cards(g, s.removed)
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
	sendCards(g)
end

-- he has chosen: the game goes on, or the next cards come when he got a few levels at once
local function closeCards(g)
	stan[g].karty, stan[g].odds = nil, nil
	local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = predkoscBiegu(g)
	end
	odswiezPauze()
	pokazKarty(g)
end

-- from the window: a number = he takes this card; "remove" and a number, "skip" or "shuffle" = a button under the cards;
-- "buy" and the name of a button = he wants more uses of it for Robux
levelUp.OnServerEvent:Connect(function(g, what, number)
	local s = stan[g]
	if not s or not s.karty then
		return
	end
	if typeof(what) == "number" then
		local card = s.karty[what]
		if card then
			PlayerStats.addCard(g, card.id, card.quality or 1, card.stats)
			refreshStats(g)
			closeCards(g)
		end
		return
	end
	if what == "buy" then
		if not buy(g, number) then
			sendCards(g, "cancelled")
		end
		return
	end
	local card = typeof(number) == "number" and s.karty[number]
	if not s.used[what] or what == "remove" and not card then
		return
	end
	local refused = use(g, what)
	if refused then
		sendCards(g, refused)
		return
	end
	if what == "shuffle" then
		local cards = Loot.cards(g, s.removed, s.karty)
		s.karty = if #cards > 0 then cards else s.karty
		sendCards(g)
		return
	end
	if what == "remove" and PlayerStats.cardLevel(g, card.id) == 0 then
		s.removed[card.id] = true -- a card he already has stays in the run, so with it REMOVE does the same as SKIP
	end
	closeCards(g)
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
	s.zlotoDokladne += (ZLOTO_ZA[rodzaj] or 1) * PlayerStats.gold(g)
	g:SetAttribute("Zloto", math.floor(s.zlotoDokladne))
	GoldCoins.drop(g, pozycja, COINS[rodzaj] or 1) -- only a picture, the gold is already his
	PlayerStats.heal(g, PlayerStats.total(g, "healPerKill")) -- wampirzy kieł
	-- jeden mob zostawia jeden kryształek, a pismo expa czasem dokłada następne, każdy z całym expem moba
	Kulki.upusc(pozycja, EXP_ZA[rodzaj] or 1, 1 + PlayerStats.times(PlayerStats.total(g, "exp")))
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
-- Gracz ma broń, gdy wziął jej kartę; pierwszą, LEVELS.startWeapon, dostaje na początku biegu (reset). Pauza zatrzymuje
-- bronie, a NO SHOOTING z panelu admina tylko nowe ataki. Jak dodać następną broń, jest na górze SSS.Weapons.
RunService.Heartbeat:Connect(function(dt)
	if Moby.pauza then
		return
	end
	weapons:update(dt)
	for g in stan do
		local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
		local root = hum and hum.Health > 0 and g.Character:FindFirstChild("HumanoidRootPart")
		if root and not g:GetAttribute("Admin_NoShooting") then
			weapons:fire(g, root)
		end
	end
end)

---------------------------------------------------------------- skrzynki z przedmiotami
local lup = RS:WaitForChild("Lup") -- serwer -> klient: przedmiot i przycisk REMOVE; klient -> serwer: wybór
local skrzynki = workspace:FindFirstChild("Skrzynki") or Instance.new("Folder")
skrzynki.Name = "Skrzynki"
skrzynki.Parent = workspace
local freeChests: { [BasePart]: true } = {} -- those that killed bosses left and nobody has opened yet
local FARTHER = 6 -- studs more than openDistance are still fine, because the server sees a running player a moment later

local function dajPrzedmiot(g, p)
	PlayerStats.addItem(g, p.id)
	refreshStats(g)
	local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = predkoscBiegu(g)
	end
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
	local signs = k:FindFirstChild("Signs") -- of a free chest
	if signs then
		signs:Destroy()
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

-- Opens the window with the item that he has drawn. With a note only the REMOVE button changes, like in sendCards; when it says
-- "limit" or "poor" and his window has already closed, it opens again, because the game waits for his choice
local function sendLoot(g, note)
	local s = stan[g]
	local p, poziom = s.lup.item, s.lup.rarity
	local remove, odds = nil, nil
	if Loot.canRemoveItem(p.id, s.removedItems) then
		remove = buttonForWindow(g, "remove")
		local _, _, bought = nextUse(g, "remove")
		if bought or remove.buy then
			odds = oddsForWindow(g) -- he sees them before he uses a bought REMOVE and before he buys new ones
		end
	end
	local kolory = {}
	for i, r in RZADKOSCI_P do
		kolory[i] = r.color
	end
	lup:FireClient(g, {
		nazwa = p.name,
		rzadkosc = p.rarity,
		opis = BalanceConfig.describe(p),
		kolor = kolory[poziom],
		poziom = poziom,
		kolory = kolory,
		ikona = p.icon or "",
		remove = remove,
		odds = odds,
	}, note)
end

-- a free chest takes no gold and does not make the next ones more expensive, everything else is the same
local function otworz(g, skrzynka)
	local s = stan[g]
	local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
	if not s or not skrzynka.Parent or skrzynka:GetAttribute("Otwarta") or not hum or hum.Health <= 0 or Moby.pauza or isChoosing(s) then
		return
	end
	local root = g.Character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position - skrzynka.Position).Magnitude > CHESTS.openDistance + FARTHER then
		return
	end
	if freeChests[skrzynka] then
		freeChests[skrzynka] = nil
		s.freeOpened += 1
	elseif pay(g, kosztSkrzynki(s)) then
		s.otwarte += 1
	else
		return -- za mało złota: nic się nie dzieje
	end
	g:SetAttribute("KosztSkrzynki", kosztSkrzynki(s))
	publishLoadout(g)
	local p, poziom = Loot.item(g, s.removedItems)
	-- łup czeka w oknie skrzynki, dopóki gracz nie kliknie TAKE albo REMOVE
	s.lup = { item = p, rarity = poziom }
	hum.WalkSpeed = 0
	odswiezPauze()
	animacjaOtwarcia(skrzynka, RZADKOSCI_P[poziom].color)
	sendLoot(g)
end

-- z okna skrzynki: "zabierz" daje łup, "remove" wyrzuca go na stałe i po obu gra rusza dalej; "buy" = chce kupić użycia REMOVE
lup.OnServerEvent:Connect(function(g, wybor)
	local s = stan[g]
	if not s or not s.lup then
		return
	end
	local p = s.lup.item
	local removable = Loot.canRemoveItem(p.id, s.removedItems)
	if wybor == "zabierz" then
		dajPrzedmiot(g, p)
	elseif wybor == "remove" then
		local refused = if removable then use(g, "remove") else "limit"
		if refused then
			sendLoot(g, refused)
			return
		end
		s.removedItems[p.id] = true
	else
		if wybor == "buy" and not (removable and buy(g, "remove")) then
			sendLoot(g, "cancelled")
		end
		return
	end
	s.lup, s.odds = nil, nil
	local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = predkoscBiegu(g)
	end
	odswiezPauze()
	pokazKarty(g)
end)

-- more uses of a button are bought, or not: the window that is open shows it
Purchases.start(function(g, note, button)
	local s = stan[g]
	if s and s.karty then
		sendCards(g, note)
	elseif s and s.lup and button == "remove" then
		sendLoot(g, note)
	end
end)

-- dobre miejsce na skrzynię, wazę albo totem: na mapie, nie na rampie, nie w drzewie, skale ani ruinie (Mapa.czyWolne),
-- cała na płaskim (nie wisi nad urwiskiem, nie wchodzi w ścianę), co najmniej odstep od takich samych rzeczy (folder te)
-- i 8 studsów od reszty
local function dobreMiejsce(x, z, odstep, te, bok)
	bok = bok or 2.5 -- pół boku kwadratu, który musi być płaski
	if not Mapa.czyWolne(x, z, bok + 0.5) then
		return false
	end
	local h = Mapa.wysokosc(x, z)
	for _, d in { { -bok, -bok }, { bok, -bok }, { -bok, bok }, { bok, bok } } do
		if math.abs(Mapa.wysokosc(x + d[1], z + d[2]) - h) > 0.01 then
			return false
		end
	end
	for _, f in { skrzynki, workspace:FindFirstChild("Vases"), workspace:FindFirstChild("Totems"), workspace:FindFirstChild("BossSummon") } do
		local minimum = if f == te then odstep else math.min(odstep, 8)
		for _, k in f:GetChildren() do
			if (Vector3.new(k.Position.X, 0, k.Position.Z) - Vector3.new(x, 0, z)).Magnitude < minimum then
				return false
			end
		end
	end
	return true
end

-- skrzynia na ziemi w punkcie (x, z), obrócona przodem (zamkiem) w stronę kąta kat; free = darmowa, po bossie
local function nowaSkrzynka(x, z, kat, free)
	local k = zbudujSkrzynke(CFrame.new(x, Mapa.wysokosc(x, z), z) * CFrame.Angles(0, kat, 0), free)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = if free then "Free chest" else "Chest"
	prompt.Style = Enum.ProximityPromptStyle.Custom -- wygląd: StarterPlayerScripts.PikselPrompt
	prompt.HoldDuration = 0 -- skrzynka otwiera się od razu po naciśnięciu
	prompt.MaxActivationDistance = CHESTS.openDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = k
	prompt.Triggered:Connect(function(g)
		otworz(g, k)
	end)
	if free then
		freeChests[k] = true
	end
	k.Parent = skrzynki
	return k
end

-- Free chests: every killed enemy whose kind has dropsFreeChest = true in Moby.RODZAJE leaves one. They are not a part of
-- CHESTS.count. The place is the nearest good one, not in the very middle, where the crystal of the boss lies.
local function freeChestPlace(position)
	local level = Mapa.wysokosc(position.X, position.Z)
	local start = math.random() * math.pi * 2
	local function free(x, z)
		if not dobreMiejsce(x, z, 6, skrzynki) then
			return false
		end
		for g in stan do -- not on top of a player
			local root = g.Character and g.Character:FindFirstChild("HumanoidRootPart")
			if root and ((root.Position - Vector3.new(x, 0, z)) * Vector3.new(1, 0, 1)).Magnitude < 4 then
				return false
			end
		end
		return true
	end
	-- first on the ground where the boss stood, then on any other
	for _, reach in { 40, 160 } do
		for distance = 5, reach, 3 do
			for i = 1, 16 do
				local angle = start + i * math.pi / 8
				local x, z = position.X + math.cos(angle) * distance, position.Z + math.sin(angle) * distance
				if (reach > 40 or math.abs(Mapa.wysokosc(x, z) - level) < 3) and free(x, z) then
					return x, z
				end
			end
		end
	end
	return position.X, position.Z -- no place at all: better here than no reward
end
Moby.Zabity.Event:Connect(function(_, kind, position, killer)
	local about = Moby.RODZAJE[kind]
	if not about or not about.dropsFreeChest then
		return
	end
	local x, z = freeChestPlace(position)
	local root = killer and killer.Character and killer.Character:FindFirstChild("HumanoidRootPart")
	local from = if root then root.Position else position
	nowaSkrzynka(x, z, math.atan2(x - from.X, z - from.Z), true) -- with its front to whoever killed the boss
end)
-- nobody is alive: a new run begins and free chests go away, like enemies and crystals
RunService.Heartbeat:Connect(function()
	if not next(freeChests) or Moby.pauza then
		return
	end
	for g in stan do
		local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			return
		end
	end
	for chest in freeChests do
		chest:Destroy()
	end
	table.clear(freeChests)
end)

-- na starcie gry: tyle rzeczy (skrzynie, wazy, totemy) w losowych miejscach całej mapy, postaw(x, z) stawia jedną; otwarte nie wracają.
-- odstep = między takimi samymi (gdy go nie ma, 40), bok: patrz dobreMiejsce
local function rozstaw(te, potrzeba, postaw, odstep, bok)
	local calaMapa = Mapa.N * Mapa.ROZMIAR
	local ile = 0
	for proba = 1, 20000 do
		if ile >= potrzeba then
			break
		end
		local x, z = (math.random() - 0.5) * calaMapa, (math.random() - 0.5) * calaMapa
		-- środki kafelków zostają wolne, bo tam pojawiają się gracze
		local sx, sz = x % Mapa.ROZMIAR - Mapa.ROZMIAR / 2, z % Mapa.ROZMIAR - Mapa.ROZMIAR / 2
		-- takie same nie stoją obok siebie; gdyby brakło miejsca, wystarczy mniejszy odstęp
		if sx * sx + sz * sz > 64 and dobreMiejsce(x, z, if proba <= 10000 then odstep or 40 else 8, te, bok) then
			postaw(x, z)
			ile += 1
		end
	end
	if ile < potrzeba then
		warn(te.Name .. ": zmieściło się tylko " .. ile .. " z " .. potrzeba)
	end
end
local function rozstawSkrzynki(potrzeba)
	rozstaw(skrzynki, potrzeba, function(x, z)
		nowaSkrzynka(x, z, math.random() * math.pi * 2)
	end)
end
local rozstawione = CHESTS.count
rozstawSkrzynki(rozstawione)

-- wazy: rozstawione tak samo jak skrzynki, rozbija się je za darmo, w środku złoto albo exp (SSS.Vases)
local function mayOpen(g)
	local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
	return stan[g] ~= nil and hum ~= nil and hum.Health > 0 and not Moby.pauza and not isChoosing(stan[g])
end
local vases = Vases.start({
	mayOpen = mayOpen,
	expForLevel = function(g)
		return expNaLevel(g:GetAttribute("Level") or 1)
	end,
	giveGold = function(g, gold, middle, ground)
		local s = stan[g]
		s.zlotoDokladne += gold
		g:SetAttribute("Zloto", math.floor(s.zlotoDokladne))
		GoldCoins.drop(g, middle, gold, ground) -- one coin for one gold, only a picture
	end,
	dropExp = Kulki.upusc,
	place = function(te, potrzeba, put)
		rozstaw(te, potrzeba, function(x, z)
			put(x, Mapa.wysokosc(x, z), z)
		end)
	end,
})

-- totemy: każdy kliknięty to o jednego bossa więcej o każdej porze golemów (SSS.BossTotems); nowy bieg = nowe totemy
local totems = BossTotems.start({
	mayOpen = mayOpen,
	changed = function(extra)
		Moby.extraGolems = extra
	end,
	place = function(te, potrzeba, put)
		rozstaw(te, potrzeba, function(x, z)
			put(x, Mapa.wysokosc(x, z), z)
		end, BalanceConfig.TOTEMS.apart, 3.5)
	end,
})
-- the boss summoner (SSS.BossSummon): one on the map, after everything else, because it needs the most room
local summoner = BossSummon.start({
	mayOpen = mayOpen,
	height = Mapa.wysokosc,
	free = Mapa.czyWolne,
	tile = Mapa.ROZMIAR,
	tiles = Mapa.N,
	now = os.clock,
})
Moby.NewRun.Event:Connect(function()
	totems.newRun()
	summoner.newRun() -- after the totems, so that it stands far from the new ones
end)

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
-- and the circle of a slam of a golem or the Bone King, at the moment the server checks who is inside
local function onStrike(middle, reach, height)
	for _, g in Players:GetPlayers() do
		if g:GetAttribute("Admin_Hitboxes") then
			admin:FireClient(g, "slam", middle, reach, height)
		end
	end
end
require(script.Parent:WaitForChild("GolemBrain")).onStrike = onStrike
require(script.Parent:WaitForChild("BoneKingBrain")).onStrike = onStrike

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
				if (not tenSamPoziom or math.abs(Mapa.wysokosc(x, z) - stopy) < 6) and dobreMiejsce(x, z, 6, skrzynki) then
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
		s.zlotoDokladne += 1000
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
			refreshStats(g)
			g:SetAttribute("KosztSkrzynki", kosztSkrzynki(s))
			local hum = g.Character and g.Character:FindFirstChildOfClass("Humanoid")
			if hum and not s.karty and not s.lup then
				hum.WalkSpeed = predkoscBiegu(g)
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
				if not freeChests[k] then
					table.insert(stoja, k)
				end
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
	vases = vases.refresh,
	totems = totems.refresh,
	hitboxes = function()
		for _, g in Players:GetPlayers() do
			if g:GetAttribute("Admin_Hitboxes") then
				admin:FireClient(g, "hitboxes", hitboxShapes())
			end
		end
	end,
})
