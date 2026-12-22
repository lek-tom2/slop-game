-- BETA: buduje w edytorze folder workspace.WystawaBETA: drzewa, krzaki, kamienie i struktury w pustej przestrzeni za górami.
-- Usunięcie wystawy = skasowanie tego folderu. Uruchamiać jako ModuleScript obok kopii skryptu Mapa.
local SSS = script.Parent
local RS = game:GetService("ReplicatedStorage")
local Mapa = SSS:WaitForChild("Mapa")
local WZORY = Mapa:WaitForChild("Wzory")
local Piksele = require(RS:WaitForChild("Piksele"))

-- Brzeg wystawy od strony mapy. Góry kończą się ok. x = 1045. Po tej stronie padają cienie (lot plecami do słońca),
-- więc przody modeli są oświetlone.
-- Lokalnie: -Z = w stronę mapy (przód modeli), +Z = w głąb wystawy.
local BRZEG = Vector3.new(1090, 0, 600)
local BAZA = CFrame.lookAt(BRZEG, BRZEG - Vector3.xAxis)
local PRZERWA = 6 -- między modelami w rzędzie
local ODSTEP_RZEDU, ODSTEP_GRUPY = 12, 26
local PODPIS = 1.8 -- wysokość podpisu w studsach

local stara = workspace:FindFirstChild("WystawaBETA")
if stara then
	stara:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "WystawaBETA"

---------------------------------------------------------------- pomocnicze
local function model(nazwa, czesci)
	local m = Instance.new("Model")
	m.Name = nazwa
	for _, p in czesci do
		p.Anchored = true
		p.Parent = m
	end
	m.WorldPivot = CFrame.identity
	return m
end

local function poNumerze(poczatek) -- wzory o nazwie poczatek + numer, po kolei
	local lista = {}
	for _, w in WZORY:GetChildren() do
		local nr = w.Name:match("^" .. poczatek .. "(%d*)$")
		if nr then
			table.insert(lista, { w, tonumber(nr) or 0 })
		end
	end
	table.sort(lista, function(a, b)
		return a[2] < b[2]
	end)
	return lista
end

local function zWzoru(wzor, kolor, kolizja)
	local p = wzor:Clone()
	p.CFrame = wzor:GetAttribute("Srodek")
	if kolor then
		p.Color = kolor
	end
	p.CanCollide = kolizja == true
	return p
end

---------------------------------------------------------------- próbki z generatora ozdób
-- Ozdoby.rozmiesc stawia ozdoby na małej, płaskiej mapie na niby (nie trafia ona do gry). Bierzemy z niej
-- kolory liści, kory i mchu, po jednym egzemplarzu każdej budowli (atrybut Budowla) i elementy bez własnego wzoru.
local PROBEK = 40 -- ile takich map: na jednej są tylko dwie budowle
local kolory = {} -- [nazwa części] = lista kolorów
local budowle, elementy = {}, {} -- [nazwa] = { miara, czesci }: najpełniejsza budowla i najwyższy element
local function wyprostuj(modele, srodek, kat) -- kopie części przeniesione do (0, 0, 0) i obrócone o -kat
	local obrot = CFrame.Angles(0, -kat, 0) * CFrame.new(-srodek)
	local czesci = {}
	for _, m in modele do
		for _, p in m:GetChildren() do
			local k = p:Clone()
			k.CFrame = obrot * p.CFrame
			table.insert(czesci, k)
		end
	end
	return czesci
end
local function zbierzProbki()
	local Ozdoby = require(Mapa.Ozdoby)
	local N, R = 8, 64
	local P = -N * R / 2
	local poziom = {}
	for i = 1, N do
		poziom[i] = table.create(N, 0)
	end
	local U = { N = N, ROZMIAR = R, KROK = 40, MIN_POZIOM = 0, MAX_POZIOM = 0, POCZATEK = P, DNO = -20, GRUBOSC_TRAWY = 2, GORY = 0 }
	for ziarno = 1, PROBEK do
		local pudlo = Instance.new("Folder")
		Ozdoby.rozmiesc(pudlo, { U = U, poziom = poziom, rampy = {}, wysokosc = function()
			return 0
		end }, Random.new(ziarno))
		local grupy = {} -- elementy budowli według kafelka
		for _, m in pudlo.Ozdoby:GetChildren() do
			local rodzaj = m:GetAttribute("Budowla")
			if rodzaj then
				local poz = m.WorldPivot.Position
				local i, j = math.floor((poz.X - P) / R), math.floor((poz.Z - P) / R)
				local g = grupy[i * 100 + j]
				if not g then
					local _, kat = m.WorldPivot:ToOrientation()
					g = { rodzaj = rodzaj, srodek = Vector3.new(P + (i + 0.5) * R, 0, P + (j + 0.5) * R), kat = kat, modele = {} }
					grupy[i * 100 + j] = g
				end
				table.insert(g.modele, m)
				local _, s = m:GetBoundingBox()
				if not elementy[m.Name] or s.Y > elementy[m.Name][1] then
					local _, kat = m:FindFirstChildWhichIsA("BasePart").CFrame:ToOrientation()
					elementy[m.Name] = { s.Y, wyprostuj({ m }, poz, kat) }
				end
			elseif m:IsA("Model") then
				for _, p in m:GetChildren() do
					kolory[p.Name] = kolory[p.Name] or {}
					table.insert(kolory[p.Name], p.Color)
				end
			end
		end
		for _, g in grupy do -- na brzegu mapy część elementów się nie mieści
			if not budowle[g.rodzaj] or #g.modele > budowle[g.rodzaj][1] then
				budowle[g.rodzaj] = { #g.modele, wyprostuj(g.modele, g.srodek, g.kat) }
			end
		end
		pudlo:Destroy()
		task.wait()
	end
end
local function kolor(nazwa, nr) -- kolejny kolor, jaki generator dał częściom o tej nazwie
	local l = kolory[nazwa]
	return l and l[(nr - 1) % #l + 1]
end

---------------------------------------------------------------- grupy
-- każda grupa: tytuł, ile modeli w kolejnych rzędach (ostatnia liczba także w następnych) i funkcja zwracająca
-- listę { podpis, model }
local GRUPY = {
	{ "TREES", { 6, 5 }, function()
		local l = {}
		for nr, w in poNumerze("Drzewo") do
			table.insert(l, { "Tree " .. nr, model(w[1].Name, {
				zWzoru(w[1].Pien, kolor("Pien", nr), true),
				zWzoru(w[1].Korona, kolor("Korona", nr)),
			}) })
		end
		for nr, w in poNumerze("Krzak") do
			local czesci = {}
			for _, p in w[1]:GetChildren() do -- owoce mają kolory w bryle
				table.insert(czesci, zWzoru(p, if p.Name ~= "Owoce" then kolor(p.Name, nr) else nil, p.Name == "Liscie"))
			end
			table.insert(l, { "Bush " .. nr, model(w[1].Name, czesci) })
		end
		return l
	end },
	{ "ROCKS", { 8 }, function()
		local l = {}
		for _, mech in { false, true } do
			for nr, w in poNumerze("Skala") do
				local czesci = { zWzoru(w[1].Kamien, nil, true) }
				for _, m in w[1]:GetChildren() do
					if mech and m.Name == "Mech" then
						table.insert(czesci, zWzoru(m, kolor("Mech", nr)))
					end
				end
				if not mech or #czesci > 1 then
					table.insert(l, { (if mech then "Mossy Rock " else "Rock ") .. nr, model(w[1].Name, czesci) })
				end
			end
		end
		return l
	end },
	{ "STRUCTURES", { 4, 6, 7, 6, 4, 5 }, function()
		local l = {}
		-- pojedyncze elementy: z folderu Wzory (przodem do oglądającego), a te bez własnego wzoru z próbek
		for _, e in {
			{ "Kolumna", "Column" }, { "Mur", "Wall" }, { "Brama", "Gate" }, { "Gruz", "Rubble" },
			{ "Trylit", "Stone Gate" }, { "Przeslo1", "Aqueduct" }, { "Przeslo2", "Broken Aqueduct" }, { "Krypta", "Crypt" }, { "SucheDrzewo", "Dead Tree" }, { "Murek", "Low Wall" },
			{ "Nagrobek1", "Grave 1" }, { "Nagrobek2", "Grave 2" }, { "Nagrobek3", "Grave 3" }, { "Nagrobek4", "Grave 4" }, { "Studnia", "Well" }, { "Plot", "Fence" }, { "Woz", "Cart" },
			{ "Wieza1", "Tower" }, { "Wieza2", "Ruined Tower" }, { "MurObronny1", "Castle Wall" }, { "MurObronny2", "Broken Castle Wall" }, { "Chata1", "Hut" }, { "Chata2", "Burnt Hut" },
		} do
			local wzor = WZORY:FindFirstChild(e[1])
			local czesci = elementy[e[1]] and elementy[e[1]][2]
			if wzor then
				czesci = {}
				for _, p in wzor:GetChildren() do
					table.insert(czesci, zWzoru(p, nil, true))
				end
			end
			if czesci then
				local m = model(e[1], czesci)
				local _, s = m:GetBoundingBox()
				if not wzor and s.Z > s.X then -- dłuższym bokiem do oglądającego
					m:PivotTo(CFrame.Angles(0, math.pi / 2, 0))
					m.WorldPivot = CFrame.identity
				end
				table.insert(l, { e[2], m })
			end
		end
		-- całe budowle, tak jak stoją na mapie
		for _, b in {
			{ "House", "Ruins: House" }, { "Colonnade", "Ruins: Colonnade" }, { "Round Tower", "Ruins: Round Tower" }, { "Gate Wall", "Ruins: Gate Wall" },
			{ "Stone Circle", "Stone Circle" }, { "Aqueduct", "Aqueduct Ruins" }, { "Graveyard", "Graveyard" }, { "Castle", "Castle" }, { "Village", "Village" },
		} do
			if budowle[b[1]] then
				table.insert(l, { b[2], model(b[1], budowle[b[1]][2]) })
			end
		end
		return l
	end },
}

---------------------------------------------------------------- ustawianie
local function szerokoscNapisu(txt, wys)
	return (#txt * 0.75 + 1) * wys
end
local function napis(txt, poz, wys, zasieg, m) -- tabliczka zawsze przodem do kamery
	local a = Instance.new("Attachment")
	a.Name = txt
	a.Parent = m:FindFirstChildWhichIsA("BasePart")
	a.WorldCFrame = BAZA * CFrame.new(poz)
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromScale(szerokoscNapisu(txt, wys), wys * 1.5)
	b.MaxDistance = zasieg
	b.LightInfluence = 0
	b.Adornee = a
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BorderSizePixel = 0
	t.BackgroundColor3 = Piksele.PANEL
	t.FontFace = Piksele.CZCIONKA
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextScaled = true
	t.Text = txt
	t.Parent = b
	local o = Instance.new("UIPadding")
	o.PaddingLeft, o.PaddingRight = UDim.new(0.04, 0), UDim.new(0.04, 0)
	o.PaddingTop, o.PaddingBottom = UDim.new(0.15, 0), UDim.new(0.15, 0)
	o.Parent = t
	b.Parent = a
end

local function zbuduj()
	local ok, blad = pcall(zbierzProbki)
	if not ok then
		warn("WystawaBETA: próbki ozdób: " .. tostring(blad))
	end
	-- najpierw modele i ich miejsca, potem podpisy
	local napisy = {}
	local z = 0
	for _, g in GRUPY do
		local dobrze, lista = pcall(g[3])
		if not dobrze then
			warn("WystawaBETA: " .. g[1] .. ": " .. tostring(lista)) -- reszta wystawy i tak powstaje
			continue
		end
		if #lista == 0 then
			continue
		end
		local grupa = Instance.new("Folder")
		grupa.Name = g[1]
		grupa.Parent = folder
		local od, nrRzedu = 1, 1
		while od <= #lista do
			local doKtorego = math.min(od + g[2][math.min(nrRzedu, #g[2])] - 1, #lista)
			local rzad, szer, gleb, wys = {}, -PRZERWA, 0, 0
			for i = od, doKtorego do
				local cf, s = lista[i][2]:GetBoundingBox()
				local miejsce = math.max(s.X, szerokoscNapisu(lista[i][1], PODPIS))
				table.insert(rzad, { lista[i][1], lista[i][2], cf.Position, s, miejsce })
				szer += miejsce + PRZERWA
				gleb = math.max(gleb, s.Z)
				wys = math.max(wys, cf.Y + s.Y / 2)
			end
			local x = -szer / 2
			for _, e in rzad do
				local sx, sz = -x - e[5] / 2, z + gleb / 2 -- od lewej do prawej, patrząc od strony mapy
				e[2]:PivotTo(BAZA * CFrame.new(sx - e[3].X, 0, sz - e[3].Z))
				e[2].Name = e[1]
				e[2].Parent = grupa
				-- w niskim rzędzie podpis nad modelem, w wysokim przed nim (wszystkie w jednej linii)
				local poz = if wys < 10 then Vector3.new(sx, e[3].Y + e[4].Y / 2 + 2, sz) else Vector3.new(sx, PODPIS, z - 2)
				table.insert(napisy, { e[1], poz, PODPIS, 220, e[2] })
				x += e[5] + PRZERWA
			end
			z += gleb + ODSTEP_RZEDU
			od, nrRzedu = doKtorego + 1, nrRzedu + 1
			task.wait()
		end
		z += ODSTEP_GRUPY - ODSTEP_RZEDU
	end
	for _, n in napisy do
		napis(n[1], n[2], n[3], n[4], n[5])
	end
	folder.Parent = workspace
end
zbuduj()
return folder
