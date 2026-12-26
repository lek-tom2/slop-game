-- ServerScriptService.Kulki: kryształki z expem, które zostają po zabitych mobach.
-- Serwer pamięta tylko pozycję i exp każdego (bez części w świecie) i sprawdza, kto do niego podszedł.
-- Wygląd rysuje gracz: StarterPlayerScripts.KulkiWidok. Exp dostaje ten, kto kryształek zebrał,
-- ale dopiero gdy kryształek do niego doleci (M.LOT sekund; w pauzie lot stoi).
-- Jeden mob zostawia jeden kryształek z całym swoim expem, a kolor wynika z tego, ile expa jest w środku. Więcej kryształków
-- z jednego moba daje tylko pismo expa (SSS.Ataki).
--   Kulki.upusc(pozycjaMoba, exp, ile)  -- kryształek spada na ziemię pod mobem; ile = kilka takich samych obok siebie
--   Kulki.start(function(gracz, exp) end) -- co zrobić z zebranym expem
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Mapa = require(script.Parent:WaitForChild("Mapa"))
local Moby = require(script.Parent:WaitForChild("Moby"))

local M = {}
M.PROMIEN = 15 -- z tylu studsów (w poziomie) gracz zbiera kryształek
M.PIONOWO = 21 -- i najwyżej tyle wyżej albo niżej od jego stóp
M.MAX = 1000 -- przy większej liczbie najstarszy łączy się od razu, nie czekając M.LACZ_PO (exp nie przepada)
M.CO_ILE = 0.1 -- co ile sekund serwer sprawdza zbieranie i łączenie
M.LOT = 0.3 -- sekund leci zebrany kryształek; potem gracz dostaje exp (KulkiWidok czyta to z atrybutu)
M.WIDAC = require(game:GetService("ReplicatedStorage"):WaitForChild("MapConfig")).CRYSTALS_FROM -- od tylu studsów od gracza kryształek nie jest u niego wczytany; exp zostaje (też atrybut)
M.FIOLETOWY = 5 -- od tylu expa kryształek jest fioletowy, poniżej niebieski
M.CZERWONY = 25 -- a od tylu czerwony
M.LACZ_PO = 180 -- po tylu sekundach gry kryształek wlatuje w najbliższy i oddaje mu exp, a tamten liczy czas od nowa

local NAD_ZIEMIA = 1.1 -- środek kryształka nad podłożem
local OBOK = 2 -- studsów od pierwszego kryształka leżą następne z tego samego moba
local SKALA = 32 -- pozycje wysyłane w 1/32 studsa, jak przy mobach

local zdalne = RS:FindFirstChild("KulkiZdarzenia") or Instance.new("RemoteEvent")
zdalne.Name = "KulkiZdarzenia"
zdalne:SetAttribute("Lot", M.LOT)
zdalne:SetAttribute("Widac", M.WIDAC)
zdalne.Parent = RS

local kulki = {} -- [id] = { x, y, z, exp, od }
local wLocie = {} -- zebrane, lecą do gracza: { gracz, postac, exp, zostalo }
local liczba, licznik = 0, 0
local czasGry = 0 -- stoi w pauzie
local nowe, zebrane, wszystko = {}, {}, false -- do wysłania w tej klatce
local polaczone = {} -- też: { który, w który, kolor po połączeniu }

function M.liczba()
	return liczba
end

local function kolor(exp) -- 1 = niebieski, 2 = fioletowy, 3 = czerwony (wzory: KulkiWidok)
	return if exp >= M.CZERWONY then 3 elseif exp >= M.FIOLETOWY then 2 else 1
end

function M.wyczysc()
	table.clear(kulki)
	table.clear(wLocie)
	table.clear(nowe)
	table.clear(zebrane)
	table.clear(polaczone)
	liczba = 0
	wszystko = true
end

local function dodaj(x, y, z, exp, od)
	repeat
		licznik = (licznik + 1) % 65536
	until not kulki[licznik] and not nowe[licznik]
	local k = { x = x, y = y, z = z, exp = exp, od = od }
	kulki[licznik] = k
	nowe[licznik] = k
	liczba += 1
end

-- najstarszy, jeśli leży już tyle sekund, wlatuje w najbliższy, gdziekolwiek ten jest (zebrane są już poza listą)
local function polacz(sekund)
	local stary, od = nil, czasGry - sekund
	for id, k in kulki do
		if k.od <= od then
			stary, od = id, k.od
		end
	end
	if not stary or liczba < 2 then
		return
	end
	local s = kulki[stary]
	local cel, odl = nil, math.huge
	for id, k in kulki do
		local d = (k.x - s.x) ^ 2 + (k.y - s.y) ^ 2 + (k.z - s.z) ^ 2
		if id ~= stary and d < odl then
			cel, odl = id, d
		end
	end
	local k = kulki[cel]
	k.exp += s.exp
	k.od = czasGry
	kulki[stary] = nil
	nowe[stary] = nil
	liczba -= 1
	table.insert(polaczone, { stary, cel, kolor(k.exp) })
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.RespectCanCollide = true
local function podloze(p)
	local cele = {}
	for _, nazwa in { "Mapa", "Skrzynki" } do
		local f = workspace:FindFirstChild(nazwa)
		if f then
			table.insert(cele, f)
		end
	end
	local grunt = Mapa.wysokosc(p.X, p.Z)
	if #cele > 0 then
		params.FilterDescendantsInstances = cele
		local w = workspace:Raycast(p + Vector3.new(0, 2, 0), Vector3.new(0, -300, 0), params)
		if w then
			grunt = math.max(grunt, w.Position.Y) -- kamień, ruina, skrzynia: kryształek leży na wierzchu
		end
	end
	return grunt
end

function M.upusc(pozycja, exp, ile)
	if exp <= 0 then
		return
	end
	local y = podloze(pozycja)
	local kat = math.random() * 2 * math.pi
	for i = 1, ile or 1 do
		local p, h = pozycja, y
		if i > 1 then
			kat += 2.4 -- kolejne dookoła, nigdy dwa w tym samym miejscu
			p = pozycja + Vector3.new(math.cos(kat), 0, math.sin(kat)) * OBOK
			h = podloze(p)
			if math.abs(h - y) > 3 then
				p, h = pozycja, y -- za krawędzią albo na ścianie: zostaje pod mobem
			end
		end
		dodaj(p.X, h + NAD_ZIEMIA, p.Z, exp, czasGry)
		if liczba > M.MAX then
			polacz(0)
		end
	end
end

-- 9 bajtów na kryształek: numer, x, y, z, kolor (samego expa gracz nie dostaje)
local function spakuj(lista)
	local n = 0
	for _ in lista do
		n += 1
	end
	local b, o = buffer.create(n * 9), 0
	for id, k in lista do
		buffer.writeu16(b, o, id)
		buffer.writei16(b, o + 2, math.clamp(math.round(k.x * SKALA), -32768, 32767))
		buffer.writei16(b, o + 4, math.clamp(math.round(k.y * SKALA), -32768, 32767))
		buffer.writei16(b, o + 6, math.clamp(math.round(k.z * SKALA), -32768, 32767))
		buffer.writeu8(b, o + 8, kolor(k.exp))
		o += 9
	end
	return b
end

function M.wyslij(...)
	zdalne:FireAllClients(...)
end

local function wyslijZmiany()
	if wszystko or next(nowe) or #zebrane > 0 or #polaczone > 0 then
		M.wyslij(wszystko, polaczone, zebrane, spakuj(nowe))
		nowe, zebrane, polaczone, wszystko = {}, {}, {}, false
	end
end

local function zywiGracze()
	local lista = {}
	for _, g in Players:GetPlayers() do
		local postac = g.Character
		local hum = postac and postac:FindFirstChildOfClass("Humanoid")
		local hrp = postac and postac:FindFirstChild("HumanoidRootPart")
		if hum and hrp and hum.Health > 0 then
			table.insert(lista, { gracz = g, postac = postac, poz = hrp.Position })
		end
	end
	return lista
end

-- kryształki, które właśnie doleciały: każdy liczy się raz. Kto zginął w trakcie lotu, zaczyna od nowa i nic nie dostaje
local function doloty(dt, gracze, przyZebraniu)
	if #wLocie == 0 or Moby.pauza then
		return
	end
	local sumy = {}
	for i = #wLocie, 1, -1 do
		local l = wLocie[i]
		l.zostalo -= dt
		if l.zostalo <= 0 then
			table.remove(wLocie, i)
			for _, g in gracze do
				if g.gracz == l.gracz and g.postac == l.postac then
					sumy[l.gracz] = (sumy[l.gracz] or 0) + l.exp
				end
			end
		end
	end
	for g, suma in sumy do
		przyZebraniu(g, suma)
	end
end

local doSprawdzenia = 0
local function krok(dt, gracze, przyZebraniu)
	if not Moby.pauza and #gracze > 0 then
		czasGry += dt
	end
	doloty(dt, gracze, przyZebraniu)
	doSprawdzenia -= dt
	if doSprawdzenia <= 0 then
		doSprawdzenia = M.CO_ILE
		if #gracze == 0 then
			if liczba > 0 then
				M.wyczysc() -- nikt nie żyje: gra zaczyna się od nowa, tak jak moby
			end
		elseif not Moby.pauza then
			for _, g in gracze do
				local x, y, z = g.poz.X, g.poz.Y - 3 + NAD_ZIEMIA, g.poz.Z
				local suma, ids = 0, {}
				for id, k in kulki do
					local dx, dz = k.x - x, k.z - z
					if dx * dx + dz * dz <= M.PROMIEN * M.PROMIEN and math.abs(k.y - y) <= M.PIONOWO then
						suma += k.exp
						table.insert(ids, id)
					end
				end
				if #ids > 0 then
					for _, id in ids do
						-- zostaje w nowe: powstał i zebrany w tej samej klatce też ma się pokazać i dolecieć
						kulki[id] = nil
						liczba -= 1
					end
					table.insert(zebrane, { g.gracz, ids })
					table.insert(wLocie, { gracz = g.gracz, postac = g.postac, exp = suma, zostalo = M.LOT })
				end
			end
			polacz(M.LACZ_PO) -- najwyżej jeden naraz: łączą się po kolei, a nie wszystkie w jednej klatce
		end
	end
	wyslijZmiany()
end
M.krok = krok -- do testów

local uruchomione = false
function M.start(przyZebraniu)
	if uruchomione then
		return
	end
	uruchomione = true
	-- nowy gracz pyta raz o kryształki, które już leżą
	local dostal = {}
	zdalne.OnServerEvent:Connect(function(g)
		if not dostal[g] then
			dostal[g] = true
			zdalne:FireClient(g, true, {}, {}, spakuj(kulki))
		end
	end)
	Players.PlayerRemoving:Connect(function(g)
		dostal[g] = nil
	end)
	RunService.Heartbeat:Connect(function(dt)
		krok(dt, zywiGracze(), przyZebraniu)
	end)
end

return M
