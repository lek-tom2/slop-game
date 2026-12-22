-- ServerScriptService.Kulki: kulki z expem, które zostają po zabitych mobach.
-- Serwer pamięta tylko pozycję i exp każdej kulki (bez części w świecie) i sprawdza, kto do niej podszedł.
-- Wygląd rysuje gracz: StarterPlayerScripts.KulkiWidok. Exp dostaje ten, kto kulkę zebrał,
-- ale dopiero gdy kulka do niego doleci (M.LOT sekund; w pauzie lot stoi).
--   Kulki.upusc(pozycjaMoba, exp)       -- kulka spada na ziemię pod mobem
--   Kulki.start(function(gracz, exp) end) -- co zrobić z zebranym expem
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Mapa = require(script.Parent:WaitForChild("Mapa"))
local Moby = require(script.Parent:WaitForChild("Moby"))

local M = {}
M.PROMIEN = 20 -- z tylu studsów (w poziomie) gracz zbiera kulkę
M.PIONOWO = 28 -- i najwyżej tyle wyżej albo niżej od jego stóp
M.MAX = 500 -- przy większej liczbie najstarsza kulka łączy się z najbliższą (exp nie przepada)
M.CO_ILE = 0.1 -- co ile sekund serwer sprawdza zbieranie
M.LOT = 0.3 -- sekund leci zebrana kulka; potem gracz dostaje exp (KulkiWidok czyta to z atrybutu)

local NAD_ZIEMIA = 1.1 -- środek kulki nad podłożem
local SKALA = 32 -- pozycje wysyłane w 1/32 studsa, jak przy mobach
local MAX_EXP = 65535

local zdalne = RS:FindFirstChild("KulkiZdarzenia") or Instance.new("RemoteEvent")
zdalne.Name = "KulkiZdarzenia"
zdalne:SetAttribute("Lot", M.LOT)
zdalne.Parent = RS

local kulki = {} -- [id] = { x, y, z, exp, nr }
local wLocie = {} -- zebrane, lecą do gracza: { gracz, postac, exp, zostalo }
local liczba, licznik = 0, 0
local nowe, zebrane, usuniete, wszystko = {}, {}, {}, false -- do wysłania w tej klatce

function M.liczba()
	return liczba
end

local function usun(id)
	if kulki[id] then
		kulki[id] = nil
		nowe[id] = nil
		liczba -= 1
	end
end

function M.wyczysc()
	table.clear(kulki)
	table.clear(wLocie)
	table.clear(nowe)
	table.clear(zebrane)
	table.clear(usuniete)
	liczba = 0
	wszystko = true
end

-- najstarsza kulka oddaje exp najbliższej sąsiadce i znika
local function polaczNajstarsza()
	local id, stara
	for i, k in kulki do
		if not stara or k.nr < stara.nr then
			id, stara = i, k
		end
	end
	local cel, celId, odl = nil, nil, math.huge
	for i, k in kulki do
		if i ~= id then
			local d = (k.x - stara.x) ^ 2 + (k.y - stara.y) ^ 2 + (k.z - stara.z) ^ 2
			if d < odl then
				cel, celId, odl = k, i, d
			end
		end
	end
	if cel then
		cel.exp = math.min(cel.exp + stara.exp, MAX_EXP)
		nowe[celId] = cel -- u gracza robi się większa
		usun(id)
		table.insert(usuniete, id)
	end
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
			grunt = math.max(grunt, w.Position.Y) -- kamień, ruina, skrzynia: kulka leży na wierzchu
		end
	end
	return grunt
end

function M.upusc(pozycja, exp)
	repeat
		licznik = (licznik + 1) % 65536
	until not kulki[licznik]
	local k = { x = pozycja.X, y = podloze(pozycja) + NAD_ZIEMIA, z = pozycja.Z, exp = math.clamp(exp, 1, MAX_EXP), nr = os.clock() }
	kulki[licznik] = k
	nowe[licznik] = k
	liczba += 1
	while liczba > M.MAX do
		polaczNajstarsza()
	end
end

-- 10 bajtów na kulkę: numer, x, y, z, exp
local function spakuj(lista)
	local n = 0
	for _ in lista do
		n += 1
	end
	local b, o = buffer.create(n * 10), 0
	for id, k in lista do
		buffer.writeu16(b, o, id)
		buffer.writei16(b, o + 2, math.clamp(math.round(k.x * SKALA), -32768, 32767))
		buffer.writei16(b, o + 4, math.clamp(math.round(k.y * SKALA), -32768, 32767))
		buffer.writei16(b, o + 6, math.clamp(math.round(k.z * SKALA), -32768, 32767))
		buffer.writeu16(b, o + 8, k.exp)
		o += 10
	end
	return b
end

function M.wyslij(...)
	zdalne:FireAllClients(...)
end

local function wyslijZmiany()
	if wszystko or next(nowe) or #zebrane > 0 or #usuniete > 0 then
		M.wyslij(wszystko, usuniete, zebrane, spakuj(nowe))
		nowe, zebrane, usuniete, wszystko = {}, {}, {}, false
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

-- kulki, które właśnie doleciały: każda liczy się raz. Kto zginął w trakcie lotu, zaczyna od nowa i nic nie dostaje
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
						-- zostaje w nowe: powstała i zebrana w tej samej klatce też ma się pokazać i dolecieć
						kulki[id] = nil
						liczba -= 1
					end
					table.insert(zebrane, { g.gracz, ids })
					table.insert(wLocie, { gracz = g.gracz, postac = g.postac, exp = suma, zostalo = M.LOT })
				end
			end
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
	-- nowy gracz pyta raz o kulki, które już leżą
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
