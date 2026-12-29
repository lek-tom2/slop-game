-- ReplicatedStorage.PasekHUD: pasek na samej górze ekranu.
-- Cienki niebieski pasek expa, a pod nim: czas | złoto | zabite ... (środek pusty) ... koszt skrzynki | LVL
-- Ikony to pixel art z ramek, bez żadnych obrazków.
local TweenService = game:GetService("TweenService")
local Piksele = require(script.Parent:WaitForChild("Piksele"))

local M = {}

local WYS_EXP = 14
local KOLORY = {
	["#"] = Color3.fromRGB(20, 18, 24), -- kontur
	W = Color3.fromRGB(240, 240, 240),
	Y = Color3.fromRGB(255, 205, 50),
	L = Color3.fromRGB(255, 240, 150),
	O = Color3.fromRGB(205, 135, 25),
	B = Color3.fromRGB(150, 85, 35),
}
local IKONY = {
	zegar = {
		"...######...",
		".##WWWWWW##.",
		".#WWWW#WWW#.",
		"#WWWWW#WWWW#",
		"#WWWWW#WWWW#",
		"#WWWWW#WWWW#",
		"#WWWWW####W#",
		"#WWWWWWWWWW#",
		"#WWWWWWWWWW#",
		".#WWWWWWWW#.",
		".##WWWWWW##.",
		"...######...",
	},
	moneta = {
		"...######...",
		".##LLLLYY##.",
		".#LYYYYYYO#.",
		"#LYYOOOOYYO#",
		"#LYOOYYYYYO#",
		"#LYOOYYYYYO#",
		"#LYOOYYYYYO#",
		"#LYOOYYYYYO#",
		"#YYYOOOOYYO#",
		".#YYYYYYYO#.",
		".##OOOOOO##.",
		"...######...",
	},
	czaszka = {
		"..########..",
		".#WWWWWWWW#.",
		"#WWWWWWWWWW#",
		"#WWWWWWWWWW#",
		"#W###WW###W#",
		"#W###WW###W#",
		"#W###WW###W#",
		"#WWWW##WWWW#",
		".#WWWWWWWW#.",
		"..#W#WW#W#..",
		"..#W#WW#W#..",
		"..########..",
	},
	skrzynka = {
		"............",
		".##########.",
		"#YBBBBBBBBY#",
		"#YBBBBBBBBY#",
		"#YBBBBBBBBY#",
		"#YYYY##YYYY#",
		"#####LL#####",
		"#YBBBLLBBBY#",
		"#YBBBBBBBBY#",
		"#YBBBBBBBBY#",
		"#YYYYYYYYYY#",
		".##########.",
	},
}

-- jedna ramka na każdy poziomy ciąg pikseli w tym samym kolorze
local function ikona(rodzic, nazwa, kolejnosc)
	local mapa = IKONY[nazwa]
	local ramka = Instance.new("Frame")
	ramka.Name = nazwa
	ramka.BackgroundTransparency = 1
	ramka.LayoutOrder = kolejnosc
	ramka.Parent = rodzic
	for y, wiersz in mapa do
		local x = 1
		while x <= #wiersz do
			local znak = wiersz:sub(x, x)
			local koniec = x
			while koniec < #wiersz and wiersz:sub(koniec + 1, koniec + 1) == znak do
				koniec += 1
			end
			if KOLORY[znak] then
				local p = Instance.new("Frame")
				p.BorderSizePixel = 0
				p.BackgroundColor3 = KOLORY[znak]
				p.Position = UDim2.fromScale((x - 1) / 12, (y - 1) / 12)
				p.Size = UDim2.fromScale((koniec - x + 1) / 12, 1 / 12)
				p.Parent = ramka
			end
			x = koniec + 1
		end
	end
	return ramka
end

local function lista(rodzic, nazwa, strona)
	local f = Instance.new("Frame")
	f.Name = nazwa
	f.BackgroundTransparency = 1
	f.Parent = rodzic
	local u = Instance.new("UIListLayout")
	u.FillDirection = Enum.FillDirection.Horizontal
	u.HorizontalAlignment = strona
	u.VerticalAlignment = Enum.VerticalAlignment.Center
	u.SortOrder = Enum.SortOrder.LayoutOrder
	u.Parent = f
	return f, u
end

-- gui: ScreenGui z IgnoreGuiInset = true
function M.zbuduj(gui)
	local ikony, napisy, odstepy = {}, {}, {}

	local pasek = Instance.new("Frame")
	pasek.Name = "Pasek"
	pasek.BorderSizePixel = 0
	pasek.BackgroundColor3 = Color3.new(1, 1, 1)
	pasek.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Color = Piksele.schodki(ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(58, 12, 20)),
		ColorSequenceKeypoint.new(0.25, Color3.fromRGB(24, 38, 58)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(36, 62, 84)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(24, 38, 58)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(58, 12, 20)),
	}), 9)
	gradient.Parent = pasek
	-- gruby pikselowy brzeg na dole paska
	Piksele.kostka(pasek, Color3.fromRGB(12, 12, 20), UDim2.new(0, 0, 1, -4), UDim2.new(1, 0, 0, 4))

	local tloExp = Instance.new("Frame")
	tloExp.Name = "Exp"
	tloExp.Size = UDim2.new(1, 0, 0, WYS_EXP)
	tloExp.BackgroundColor3 = Color3.fromRGB(8, 8, 12)
	tloExp.BorderSizePixel = 0
	tloExp.Parent = gui
	local exp = Instance.new("Frame")
	exp.Name = "Wypelnienie"
	exp.Size = UDim2.fromScale(0, 1)
	exp.BackgroundColor3 = Color3.fromRGB(0, 170, 255)
	exp.BorderSizePixel = 0
	exp.Parent = tloExp
	local linia = Instance.new("Frame")
	linia.Name = "Linia"
	linia.AnchorPoint = Vector2.new(0, 1)
	linia.Position = UDim2.fromScale(0, 1)
	linia.Size = UDim2.new(1, 0, 0, 2)
	linia.BackgroundColor3 = Color3.fromRGB(70, 74, 86)
	linia.BorderSizePixel = 0
	linia.ZIndex = 2
	linia.Parent = tloExp
	-- exp podzielony na 20 kratek, z jaśniejszą górą wypełnienia
	for i = 1, 19 do
		Piksele.kostka(tloExp, Color3.fromRGB(8, 8, 12), UDim2.new(i / 20, -1, 0, 0), UDim2.new(0, 2, 1, 0), 3)
	end
	Piksele.kostka(exp, Color3.fromRGB(130, 220, 255), UDim2.new(), UDim2.new(1, 0, 0, 4), 2)

	local lewa, ukladL = lista(pasek, "Lewa", Enum.HorizontalAlignment.Left)
	local prawa, ukladP = lista(pasek, "Prawa", Enum.HorizontalAlignment.Right)
	odstepy[1], odstepy[2] = ukladL, ukladP

	-- grupa: ikony i napis obok siebie
	local function grupa(rodzic, nazwa, kolejnosc, listaIkon)
		local g, u = lista(rodzic, nazwa, Enum.HorizontalAlignment.Left)
		g.LayoutOrder = kolejnosc
		g.Size = UDim2.fromScale(0, 1)
		g.AutomaticSize = Enum.AutomaticSize.X
		u.Padding = UDim.new(0, 6)
		for i, n in listaIkon do
			table.insert(ikony, ikona(g, n, i))
		end
		local t = Instance.new("TextLabel")
		t.Name = "Napis"
		t.LayoutOrder = 10
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0, 1)
		t.AutomaticSize = Enum.AutomaticSize.X
		t.Font = Enum.Font.Arcade
		t.TextColor3 = Color3.new(1, 1, 1)
		t.TextStrokeColor3 = Color3.new(0, 0, 0)
		t.TextStrokeTransparency = 0
		t.Text = ""
		t.Parent = g
		table.insert(napisy, t)
		return t
	end
	local tCzas = grupa(lewa, "Czas", 1, { "zegar" })
	local tZloto = grupa(lewa, "Zloto", 2, { "moneta" })
	local tZabite = grupa(lewa, "Zabite", 3, { "czaszka" })
	local tKoszt = grupa(prawa, "Skrzynka", 1, { "skrzynka", "moneta" })
	local tLevel = grupa(prawa, "Level", 2, {})

	local api = {}

	-- wysokosc: cały pasek razem z expem; odLewej/odPrawej: miejsce na przyciski Robloxa w rogach
	function api.rozmiar(szerokosc, wysokosc, odLewej, odPrawej)
		pasek.Position = UDim2.fromOffset(0, WYS_EXP)
		pasek.Size = UDim2.new(1, 0, 0, wysokosc - WYS_EXP)
		local wolne = szerokosc - odLewej - odPrawej
		local tekst, piksel, odstep = 32, 2, 44
		if wolne < 640 then
			tekst, piksel, odstep = 16, 1, 12
		elseif wolne < 1000 then
			tekst, piksel, odstep = 24, 2, 20
		end
		for _, i in ikony do
			i.Size = UDim2.fromOffset(12 * piksel, 12 * piksel)
		end
		for _, t in napisy do
			t.TextSize = tekst
		end
		for _, u in odstepy do
			u.Padding = UDim.new(0, odstep)
		end
		lewa.Position = UDim2.fromOffset(odLewej + 14, 0)
		lewa.Size = UDim2.new(1, -(odLewej + odPrawej + 28), 1, 0)
		prawa.Position = lewa.Position
		prawa.Size = lewa.Size
	end

	function api.ustaw(d)
		-- odlicza do d.koniec (0 = bez końca, wtedy liczy w górę); potem na czerwono, ile gracz już wytrzymał: +0:12
		local left = d.koniec - d.czas
		local shown = if d.koniec > 0 then math.abs(left) else d.czas
		tCzas.Text = string.format("%s%d:%02d", if d.koniec > 0 and left < 0 then "+" else "", shown // 60, shown % 60)
		tCzas.TextColor3 = if d.koniec > 0 and left <= 30 then Color3.fromRGB(255, 80, 70) else Color3.new(1, 1, 1)
		tZloto.Text = tostring(d.zloto)
		tZabite.Text = tostring(d.zabite)
		tKoszt.Text = tostring(d.koszt)
		tLevel.Text = "LVL " .. d.level
	end

	function api.ustawExp(ulamek)
		TweenService:Create(exp, TweenInfo.new(0.15), { Size = UDim2.fromScale(math.clamp(ulamek, 0, 1), 1) }):Play()
	end

	return api
end

return M
