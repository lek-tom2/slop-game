-- ServerScriptService.Kulki: kulki z expem, które zostają po zabitych mobach.
-- Serwer pamięta tylko pozycję i exp każdej kulki (bez części w świecie) i sprawdza, kto do niej podszedł.
-- Wygląd rysuje gracz: StarterPlayerScripts.KulkiWidok. Exp dostaje ten, kto kulkę zebrał,
-- ale dopiero gdy kulka do niego doleci (M.LOT sekund; w pauzie lot stoi).
-- Kryształki mają nominały: niebieski 1, fioletowy 5, czerwony 25. Mob zostawia ich jak najmniej, ale dokładnie za swój exp.
--   Kulki.upusc(pozycjaMoba, exp)       -- kryształki spadają na ziemię pod mobem
--   Kulki.start(function(gracz, exp) end) -- co zrobić z zebranym expem
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Mapa = require(script.Parent:WaitForChild("Mapa"))
local Moby = require(script.Parent:WaitForChild("Moby"))

local M = {}
M.PROMIEN = 20 -- z tylu studsów (w poziomie) gracz zbiera kulkę
M.PIONOWO = 28 -- i najwyżej tyle wyżej albo niżej od jego stóp
M.MAX = 500 -- przy większej liczbie kryształki łączą się w wyższe nominały (exp nie przepada)
M.CO_ILE = 0.1 -- co ile sekund serwer sprawdza zbieranie
M.LOT = 0.3 -- sekund leci zebrana kulka; potem gracz dostaje exp (KulkiWidok czyta to z atrybutu)
-- łączenie: 5 kryształków jednego koloru, które leżą blisko siebie, zamienia się w jeden wyższy (5 x 1 = 5, 5 x 5 = 25)
M.LACZ_PO = 10 -- tyle sekund gry kryształek musi już leżeć
M.LACZ_DALEKO = 40 -- i tyle studsów co najmniej mieć do każdego gracza
M.LACZ_KOMORKA = 14 -- łączą się leżące w jednym kwadracie o tym boku (siatka co sekundę przesuwa się losowo)

local NAD_ZIEMIA = 1.1 -- środek kulki nad podłożem
local SKALA = 32 -- pozycje wysyłane w 1/32 studsa, jak przy mobach
local NOMINALY = { 1, 5, 25 } -- 1 = niebieski, 2 = fioletowy, 3 = czerwony (wzory: KulkiWidok)
local ROZRZUT = 0.95 -- przy kilku kryształkach: promień kółka, na którym leżą

local zdalne = RS:FindFirstChild("KulkiZdarzenia") or Instance.new("RemoteEvent")
zdalne.Name = "KulkiZdarzenia"
zdalne:SetAttribute("Lot", M.LOT)
zdalne.Parent = RS

local kulki = {} -- [id] = { x, y, z, nominal (1-3), exp, nr, od }
local wLocie = {} -- zebrane, lecą do gracza: { gracz, postac, exp, zostalo }
local liczba, licznik, kolejny = 0, 0, 0
local reszta = 0 -- ułamek expa, który jeszcze nie dał całego kryształka
local czasGry = 0 -- stoi w pauzie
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
	liczba, reszta = 0, 0
	wszystko = true
end

local function dodaj(x, y, z, nominal, exp)
	repeat
		licznik = (licznik + 1) % 65536
	until not kulki[licznik] and not nowe[licznik]
	kolejny += 1
	local k = { x = x, y = y, z = z, nominal = nominal, exp = exp, nr = kolejny, od = czasGry }
	kulki[licznik] = k
	nowe[licznik] = k
	liczba += 1
end

-- pięć kryształków jednego koloru znika, a w miejscu pierwszego powstaje jeden wyższy; exp to dokładna suma
local function zamien(piatka)
	local p = kulki[piatka[1]]
	local suma = 0
	for _, id in piatka do
		suma += kulki[id].exp
		usun(id)
		table.insert(usuniete, id)
	end
	dodaj(p.x, p.y, p.z, p.nominal + 1, suma)
end

-- co sekundę: leżące od dawna i daleko od graczy łączą się piątkami (jedno przejście po wszystkich, bez porównywania par)
local function polaczDalekie(gracze)
	local kom = M.LACZ_KOMORKA
	local px, pz = math.random() * kom, math.random() * kom
	local grupy, gotowe = {}, {}
	for id, k in kulki do
		if k.nominal < 3 and czasGry - k.od >= M.LACZ_PO then
			local daleko = true
			for _, g in gracze do
				local dx, dz = k.x - g.poz.X, k.z - g.poz.Z
				if dx * dx + dz * dz < M.LACZ_DALEKO * M.LACZ_DALEKO then
					daleko = false
					break
				end
			end
			if daleko then
				local klucz = Vector3.new((k.x + px) // kom, k.y // kom, (k.z + pz) // kom) * 4 + Vector3.new(k.nominal, 0, 0)
				local gr = grupy[klucz]
				if not gr then
					gr = {}
					grupy[klucz] = gr
				end
				table.insert(gr, id)
				if #gr == 5 then
					table.insert(gotowe, gr)
					grupy[klucz] = nil
				end
			end
		end
	end
	for _, gr in gotowe do
		zamien(gr)
	end
end

-- awaryjnie, gdy mimo to jest ich więcej niż MAX: łączy się najstarszy z 4 najbliższymi tego samego koloru.
-- Gdy zostały prawie same czerwone, najstarszy oddaje exp najbliższemu czerwonemu
local function polacz()
	local ile, najstarszy = { 0, 0, 0 }, {}
	for id, k in kulki do
		local n = k.nominal
		ile[n] += 1
		if not najstarszy[n] or k.nr < kulki[najstarszy[n]].nr then
			najstarszy[n] = id
		end
	end
	local n = if ile[1] >= 5 then 1 elseif ile[2] >= 5 then 2 else 3
	local id = najstarszy[n]
	local stary = kulki[id]
	local sasiedzi = {}
	for i, k in kulki do
		if i ~= id and k.nominal == n then
			table.insert(sasiedzi, { id = i, odl = (k.x - stary.x) ^ 2 + (k.y - stary.y) ^ 2 + (k.z - stary.z) ^ 2 })
		end
	end
	table.sort(sasiedzi, function(a, b)
		return a.odl < b.odl
	end)
	if n == 3 then
		kulki[sasiedzi[1].id].exp += stary.exp
		usun(id)
		table.insert(usuniete, id)
	else
		zamien({ id, sasiedzi[1].id, sasiedzi[2].id, sasiedzi[3].id, sasiedzi[4].id })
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
	-- ułamki nie giną: czekają w reszta, aż uzbiera się cały punkt
	reszta += exp
	local zostalo = math.floor(reszta + 1e-6)
	reszta -= zostalo
	local lista = {}
	for n = #NOMINALY, 1, -1 do
		for _ = 1, zostalo // NOMINALY[n] do
			table.insert(lista, n)
		end
		zostalo %= NOMINALY[n]
	end
	if #lista == 0 then
		return
	end
	local grunt = podloze(pozycja)
	local kat0 = math.random() * 2 * math.pi
	for i, n in lista do
		local x, y, z = pozycja.X, grunt, pozycja.Z
		if #lista > 1 then
			local kat = kat0 + i / #lista * 2 * math.pi
			local obok = pozycja + Vector3.new(math.cos(kat), 0, math.sin(kat)) * ROZRZUT
			local g = podloze(obok)
			if math.abs(g - grunt) <= 3 then -- nie na wyższy kafelek i nie w przepaść
				x, y, z = obok.X, g, obok.Z
			end
		end
		dodaj(x, y + NAD_ZIEMIA, z, n, NOMINALY[n])
	end
	while liczba > M.MAX do
		polacz()
	end
end

-- 9 bajtów na kryształek: numer, x, y, z, nominał (samego expa gracz nie dostaje)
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
		buffer.writeu8(b, o + 8, k.nominal)
		o += 9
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

local doSprawdzenia, doLaczenia = 0, 1
local function krok(dt, gracze, przyZebraniu)
	if not Moby.pauza and #gracze > 0 then
		czasGry += dt
		doLaczenia -= dt
		if doLaczenia <= 0 then
			doLaczenia = 1
			polaczDalekie(gracze)
		end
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
