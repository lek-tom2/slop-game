-- ReplicatedStorage.OknoSkrzyni: okno otwierania skrzynki (wersja testowa, bez grafik przedmiotów).
-- pokaz(rodzic, dane, opcje) buduje okno w ScreenGui i gra animację:
--   1) czekanie: skrzynia w oknie podskakuje i trzęsie się, iskierki, przycisk OPEN
--   2) otwarcie: wieko odskakuje, w górę bije snop światła, wylatują monetki
--   3) ruletka: w snopie lecą kwadraty w kolorach rzadkości, kwadrat łupu miga między kolorami i zwalnia
--   4) odsłona: błysk, potrząśnięcie, konfetti i smugi, obracające się promienie, napisy, DROP / TAKE
-- Wygląd 8-bitowy: ramki, czcionka i cząstki z pikseli (RS.Piksele); sama skrzynia to model 3D (tak chce Tomek).
-- Rzadszy łup = dłuższa ruletka, więcej cząstek, mocniejszy błysk i potrząśnięcie.
--
-- dane: { nazwa, rzadkosc, opis, kolor, poziom = 1..4, kolory = { kolory wszystkich rzadkości }, ikona = "" }
--   ikona: "" = sam kolorowy kwadrat (placeholder); "rbxassetid://..." = obrazek w tym kwadracie.
-- opcje: { wybor = function("zabierz" | "wyrzuc") end, autoOtworz = sekundy (tylko do testów) }
-- Zwraca sterowanie: { tempo = 1 (0 zatrzymuje animację, np. do zrzutów), zamknij = function() end }
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local ModelSkrzyni = require(RS:WaitForChild("ModelSkrzyni"))
local Piksele = require(RS:WaitForChild("Piksele"))
local siatka = Piksele.siatka

local M = {}

local SZ, WY, RAMKA = 480, 620, 12 -- okno razem z metalową ramką
local PW, PH = SZ - 2 * RAMKA, WY - 2 * RAMKA -- panel w środku: 456 x 596
local PASEK_H = 92 -- dolny ciemny pasek z przyciskami
local SX = PW / 2
local KW = Vector2.new(SX, 250) -- środek kwadratu łupu (i promieni)
local TEAL = Color3.fromRGB(14, 59, 59)
local ZLOTO = Color3.fromRGB(255, 205, 60)
local BIALY = Color3.new(1, 1, 1)
local CZCIONKA = Piksele.CZCIONKA

local VP_W, VP_H, VP_Y = 340, 250, 392 -- okno 3D ze skrzynią

-- DŹWIĘKI: wpisz ID ("rbxassetid://123" albo sam numer). Puste = cisza.
-- glosnosc: 0..1 (domyślnie 0.5)
M.DZWIEKI = {
	okno = { id = "81854516699634", glosnosc = 0.5 }, -- pojawia się okno ze skrzynią
	otwarcie_ruletka = { id = "108415819228450", glosnosc = 0.6 }, -- od kliknięcia OPEN, ok. 1,5 s: whoosh otwarcia + narastanie ruletki
	odslona = { id = "98414993632694", glosnosc = 0.7 }, -- w chwili odsłony łupu, ok. 1,6 s
	klik = { id = "", glosnosc = 0.5 }, -- opcjonalnie: klik w OPEN / DROP / TAKE
}
local DZWIEKI = M.DZWIEKI

---------------------------------------------------------------- pomocnicze
local function klamra(t)
	return math.clamp(t, 0, 1)
end
local function outBack(t)
	local c1 = 1.70158
	return 1 + (c1 + 1) * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
end
local function outCubic(t)
	return 1 - (1 - t) ^ 3
end

local function ramka(rodzic, cechy)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in cechy do
		f[k] = v
	end
	f.Parent = rodzic
	return f
end
local function obrys(f, kolor, grubosc)
	local s = Instance.new("UIStroke")
	s.Color = kolor
	s.Thickness = grubosc
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Miter -- ostre rogi
	s.Parent = f
	return s
end
local function gradient(f, przezroczystosc, obrot, kolory)
	local g = Instance.new("UIGradient")
	if przezroczystosc then
		local punkty = {}
		for _, p in przezroczystosc do
			table.insert(punkty, NumberSequenceKeypoint.new(p[1], p[2]))
		end
		g.Transparency = Piksele.schodki(NumberSequence.new(punkty), 9)
	end
	if kolory then
		g.Color = Piksele.schodki(kolory, 6)
	end
	g.Rotation = obrot or 0
	g.Parent = f
	return g
end
local function napis(rodzic, tekst, y, wys, maks, kolor, z)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.FontFace = CZCIONKA
	t.Text = tekst
	t.TextColor3 = kolor or BIALY
	t.TextScaled = true
	t.TextWrapped = true
	t.AnchorPoint = Vector2.new(0.5, 0)
	t.Size = UDim2.fromOffset(PW - 30, wys)
	t.Position = UDim2.fromOffset(SX, y)
	t.ZIndex = z or 6
	t.TextStrokeTransparency = 0
	t.TextStrokeColor3 = Color3.fromRGB(5, 18, 18)
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maks
	c.Parent = t
	t.Parent = rodzic
	return t
end

-- odtwarza dźwięk z tabeli DZWIEKI (tylko u tego gracza: Sound w jego GUI); puste ID = nic
local rodzicDzwiekow
local function graj(nazwa, wysokosc)
	local d = DZWIEKI[nazwa]
	if not d or not d.id or d.id == "" or not rodzicDzwiekow or not rodzicDzwiekow.Parent then
		return nil
	end
	local id = tostring(d.id)
	if not id:find("^rbxassetid://") then
		id = "rbxassetid://" .. id
	end
	local snd = Instance.new("Sound")
	snd.SoundId = id
	snd.Volume = d.glosnosc or 0.5
	snd.PlaybackSpeed = wysokosc or 1
	snd.Parent = rodzicDzwiekow
	snd.Ended:Connect(function()
		snd:Destroy()
	end)
	snd:Play()
	return snd
end

-- przycisk z "grubością" (ciemniejszy spód), lekko się wciska
local function przycisk(rodzic, tekst, kolor, szer)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.Text = ""
	b.BorderSizePixel = 0
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Size = UDim2.fromOffset(szer, 56)
	b.BackgroundColor3 = kolor:Lerp(Color3.new(0, 0, 0), 0.5)
	b.ZIndex = 8
	Piksele.obrys(b, Color3.fromRGB(8, 14, 18), 4)
	local wierzch = ramka(b, {
		Size = UDim2.new(1, 0, 1, -8),
		BackgroundColor3 = kolor,
		ZIndex = 9,
	})
	Piksele.wypuklosc(wierzch, 4)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.FontFace = CZCIONKA
	t.Text = tekst
	t.TextColor3 = BIALY
	t.TextSize = 36
	t.TextStrokeTransparency = 0
	t.TextStrokeColor3 = Color3.fromRGB(10, 15, 25)
	t.Size = UDim2.fromScale(1, 1)
	t.ZIndex = 10
	t.Parent = wierzch
	b.MouseButton1Down:Connect(function()
		wierzch.Position = UDim2.fromOffset(0, 4)
	end)
	b.MouseButton1Up:Connect(function()
		wierzch.Position = UDim2.new()
	end)
	b.MouseLeave:Connect(function()
		wierzch.Position = UDim2.new()
	end)
	b.MouseButton1Click:Connect(function()
		graj("klik")
	end)
	local skala = Instance.new("UIScale")
	skala.Parent = b
	b.Parent = rodzic
	return b, skala
end

---------------------------------------------------------------- okno
function M.pokaz(rodzic, dane, opcje)
	opcje = opcje or {}
	local ster = { tempo = 1 }
	local kolor = dane.kolor or BIALY
	local poziom = math.clamp(dane.poziom or 1, 1, 4)
	local kolory = dane.kolory and #dane.kolory > 0 and dane.kolory or { kolor }
	local idxCelu = table.find(kolory, kolor) or 1
	local moc = 1 + 0.6 * (poziom - 1) -- mnożnik cząstek
	local czasRuletki = 1.1 + 0.35 * (poziom - 1) -- + 0,4 s otwierania: odsłona 1,5 s po OPEN (rzadsze dłużej)

	-- stare okno (gdyby jakieś zostało) znika
	local stare = rodzic:FindFirstChild("OknoSkrzyni")
	if stare then
		stare:Destroy()
	end

	local calosc = ramka(rodzic, {
		Name = "OknoSkrzyni",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 50,
	})
	rodzicDzwiekow = calosc
	local tlo = ramka(calosc, {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		Active = true, -- klik obok okna nie przechodzi do gry
		ZIndex = 50,
	})

	-- metalowa ramka z nitami
	local okno = ramka(calosc, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(SZ, WY),
		BackgroundColor3 = Color3.fromRGB(96, 104, 112),
		ZIndex = 51,
	})
	Piksele.obrys(okno, Color3.fromRGB(22, 26, 30), 6)
	gradient(okno, nil, 90, ColorSequence.new(Color3.fromRGB(235, 240, 245), Color3.fromRGB(120, 125, 130)))
	local skalaOkna = Instance.new("UIScale")
	skalaOkna.Parent = okno
	for _, r in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
		local nit = ramka(okno, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(r[1], r[1] == 0 and 9 or -9, r[2], r[2] == 0 and 9 or -9),
			Size = UDim2.fromOffset(10, 10),
			BackgroundColor3 = Color3.fromRGB(200, 205, 210),
			ZIndex = 52,
		})
		obrys(nit, Color3.fromRGB(40, 45, 50), 2)
	end

	-- panel (morskie tło); wszystko dalej jest w nim i jest do niego przycięte
	local panel = ramka(okno, {
		Position = UDim2.fromOffset(RAMKA, RAMKA),
		Size = UDim2.fromOffset(PW, PH),
		BackgroundColor3 = TEAL,
		ClipsDescendants = true,
		ZIndex = 52,
	})
	obrys(panel, Color3.fromRGB(6, 22, 22), 3)
	gradient(panel, nil, 90, ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 165, 165)))
	-- podłoga pod skrzynią
	ramka(panel, {
		Position = UDim2.fromOffset(0, 460),
		Size = UDim2.new(1, 0, 0, PH - 460),
		BackgroundColor3 = Color3.fromRGB(9, 38, 40),
		ZIndex = 52,
	})
	ramka(panel, {
		Position = UDim2.fromOffset(0, 460),
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundColor3 = Color3.fromRGB(40, 120, 115),
		ZIndex = 52,
	})

	-- promienie (wachlarz), obracają się wokół kwadratu łupu
	local promienie = {}
	for i = 0, 11 do
		local dlugi = i % 2 == 0
		local r = ramka(panel, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(KW.X, KW.Y),
			Size = UDim2.fromOffset(dlugi and 1100 or 760, dlugi and 46 or 24),
			BackgroundColor3 = kolor,
			BackgroundTransparency = 1,
			ZIndex = 53,
		})
		gradient(r, { { 0, 1 }, { 0.3, 0.85 }, { 0.5, 0.15 }, { 0.7, 0.85 }, { 1, 1 } }, 0)
		table.insert(promienie, { r = r, kat = i * 15 })
	end

	-- skrzynia: nasz model w oknie 3D
	local vp = Instance.new("ViewportFrame")
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.Position = UDim2.fromOffset(SX, VP_Y)
	vp.Size = UDim2.fromOffset(VP_W, VP_H)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(150, 150, 150)
	vp.LightColor = Color3.fromRGB(255, 245, 225)
	vp.LightDirection = Vector3.new(-0.6, -1, 0.7)
	vp.ZIndex = 54
	vp.Parent = panel
	local kam = Instance.new("Camera")
	kam.FieldOfView = 36
	kam.CFrame = CFrame.lookAt(Vector3.new(2.2, 4.6, -7.6), Vector3.new(0, 1.55, 0))
	kam.Parent = vp
	vp.CurrentCamera = kam
	local model = ModelSkrzyni.zbuduj(CFrame.new())
	local H, D = ModelSkrzyni.WYS_KORPUSU, ModelSkrzyni.GLEB
	local zawias = CFrame.new(0, H, D / 2)
	local czesci = {} -- { czesc, wzgledem, jestWieko }
	local wieko = model:FindFirstChild("Wieko")
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local wW = p:IsDescendantOf(wieko)
			table.insert(czesci, { p, wW and zawias:Inverse() * p.CFrame or p.CFrame, wW })
		end
	end
	model.Parent = vp
	-- środek wylotu skrzyni w pikselach panelu (z tego miejsca bije snop)
	local function naEkran(punkt)
		local w = kam.CFrame:PointToObjectSpace(punkt)
		local f = math.tan(math.rad(kam.FieldOfView / 2))
		local x = (w.X / -w.Z) / (f * VP_W / VP_H)
		local y = (w.Y / -w.Z) / f
		return Vector2.new(SX - VP_W / 2 + (1 + x) * VP_W / 2, VP_Y - VP_H / 2 + (1 - y) * VP_H / 2)
	end
	local usta = naEkran(Vector3.new(0, H, 0))
	local swiecenie -- neonowe dno skrzyni po otwarciu

	-- snop światła z wylotu do góry
	local snop = ramka(panel, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromOffset(usta.X, usta.Y),
		Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = kolor,
		ZIndex = 55,
	})
	gradient(snop, { { 0, 1 }, { 0.25, 0.65 }, { 0.5, 0.05 }, { 0.75, 0.65 }, { 1, 1 } }, 0)
	local rdzen = ramka(snop, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(0.3, 1),
		BackgroundColor3 = BIALY,
		ZIndex = 55,
	})
	gradient(rdzen, { { 0, 1 }, { 0.5, 0 }, { 1, 1 } }, 0)
	local wylot = ramka(panel, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(usta.X, usta.Y),
		Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = kolor,
		BackgroundTransparency = 0.35,
		ZIndex = 55,
	})
	gradient(wylot, { { 0, 1 }, { 0.5, 0 }, { 1, 1 } }, 0)

	-- kwadrat łupu (placeholder obrazka) z poświatą
	local poswiata = ramka(panel, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(KW.X, KW.Y),
		Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = kolor,
		BackgroundTransparency = 0.5,
		ZIndex = 56,
	})
	local kwadrat = ramka(panel, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(KW.X, KW.Y),
		Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = kolor,
		Visible = false,
		ZIndex = 57,
	})
	local obrysKw = obrys(kwadrat, BIALY, 4)
	gradient(kwadrat, nil, 90, ColorSequence.new(BIALY, Color3.fromRGB(170, 170, 170)))
	local blikKw = ramka(kwadrat, {
		Position = UDim2.fromScale(0.12, 0.1),
		Size = UDim2.fromScale(0.32, 0.12),
		BackgroundColor3 = BIALY,
		BackgroundTransparency = 0.45,
		ZIndex = 57,
	})
	if dane.ikona and dane.ikona ~= "" then
		local obraz = Instance.new("ImageLabel")
		obraz.BackgroundTransparency = 1
		obraz.Image = dane.ikona
		obraz.ResampleMode = Enum.ResamplerMode.Pixelated
		obraz.AnchorPoint = Vector2.new(0.5, 0.5)
		obraz.Position = UDim2.fromScale(0.5, 0.5)
		obraz.Size = UDim2.fromScale(0.85, 0.85)
		obraz.ZIndex = 58
		obraz.Parent = kwadrat
	end

	-- cząstki (nad wszystkim oprócz napisów i paska)
	local warstwaCzastek = ramka(panel, {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 58,
	})

	-- napisy u góry
	local lRzadkosc = napis(panel, string.upper(dane.rzadkosc or ""), 18, 40, 40, kolor, 60)
	local lNazwa = napis(panel, dane.nazwa or "", 66, 32, 32, BIALY, 60)
	local lOpis = napis(panel, dane.opis or "", 104, 36, 24, Color3.fromRGB(190, 230, 225), 60)
	local napisy = { { lRzadkosc, 18, 0.15 }, { lNazwa, 66, 0.27 }, { lOpis, 104, 0.39 } }
	for _, n in napisy do
		n[1].TextTransparency = 1
		n[1].TextStrokeTransparency = 1
	end

	-- dolny pasek z przyciskami
	local pasek = ramka(panel, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, PASEK_H),
		BackgroundColor3 = Color3.fromRGB(7, 26, 27),
		ZIndex = 61,
	})
	ramka(pasek, {
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = Color3.fromRGB(3, 12, 12),
		ZIndex = 61,
	})
	local NIEBIESKI = Color3.fromRGB(45, 135, 235)
	local CZERWONY = Color3.fromRGB(215, 55, 50)
	local bOtworz, sOtworz = przycisk(pasek, "OPEN", NIEBIESKI, 220)
	bOtworz.Position = UDim2.fromScale(0.5, 0.5)
	local bWyrzuc = przycisk(pasek, "DROP", CZERWONY, 180)
	local bZabierz = przycisk(pasek, "TAKE", NIEBIESKI, 180)
	bWyrzuc.Visible, bZabierz.Visible = false, false

	-- błysk na cały panel
	local blysk = ramka(panel, {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = BIALY,
		BackgroundTransparency = 1,
		ZIndex = 70,
	})

	---------------------------------------------------------------- cząstki
	local czastki = {}
	local function czastka(c)
		if #czastki > 320 then
			return
		end
		local g = ramka(warstwaCzastek, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(c.w, c.h),
			BackgroundColor3 = c.kolor,
			ZIndex = 58,
		})
		if c.obrys then
			c.uis = obrys(g, c.obrys, c.grubosc or 2)
		end
		c.g, c.zycie = g, 0
		c.vx, c.vy = c.vx or 0, c.vy or 0
		c.grav, c.opor = c.grav or 0, c.opor or 0
		table.insert(czastki, c)
		g.Position = UDim2.fromOffset(c.x, c.y)
		return c
	end
	local function los(a, b)
		return a + math.random() * (b - a)
	end
	local KOLORY_KONFETTI = { ZLOTO, BIALY, Color3.fromRGB(255, 90, 140), Color3.fromRGB(80, 220, 255), Color3.fromRGB(120, 240, 120) }
	local function moneta(x, y, vx, vy)
		czastka({
			x = x, y = y, vx = vx, vy = vy, grav = 900, w = 12, h = 12, kolor = ZLOTO,
			obrys = Color3.fromRGB(170, 105, 10), max = los(0.9, 1.3), obrot = los(8, 16),
		})
	end
	local function iskra(x, y, k, rozm)
		czastka({
			x = x, y = y, vx = los(-15, 15), vy = los(-40, -10), w = rozm or 6, h = rozm or 6, kolor = k or BIALY,
			max = los(0.5, 0.9), migotanie = true,
		})
	end
	local function aktualizujCzastki(dt)
		for i = #czastki, 1, -1 do
			local c = czastki[i]
			c.zycie += dt
			local k = c.zycie / c.max
			if k >= 1 then
				c.g:Destroy()
				table.remove(czastki, i)
				continue
			end
			c.vy += c.grav * dt
			local tl = math.max(0, 1 - c.opor * dt)
			c.vx *= tl
			c.vy *= tl
			c.x += c.vx * dt
			c.y += c.vy * dt
			local g = c.g
			g.Position = UDim2.fromOffset(siatka(c.x, 4), siatka(c.y, 4))
			local w, h = c.w, c.h
			if c.obrot then -- moneta/konfetti obraca się (zwęża w poziomie)
				w = w * math.max(0.15, math.abs(math.cos(c.zycie * c.obrot)))
			end
			if c.migotanie then
				local s = math.sin(math.pi * k)
				w, h = w * s, h * s
			end
			g.Size = UDim2.fromOffset(math.max(4, siatka(w, 4)), math.max(4, siatka(h, 4)))
			-- pod koniec życia mruga zamiast płynnie zanikać
			local zanik = k > 0.7 and math.floor(c.zycie * 20) % 2 == 0 and 1 or 0
			g.BackgroundTransparency = zanik
			if c.uis then
				c.uis.Transparency = zanik
			end
		end
	end

	---------------------------------------------------------------- ruletka: kiedy kwadrat zmienia kolor (coraz wolniej)
	local zmiany = {}
	local N = 15 + poziom * 2
	local nastepny = idxCelu
	for k = N, 1, -1 do
		local idx = nastepny
		if k < N then
			repeat
				idx = math.random(1, #kolory)
			until #kolory == 1 or idx ~= nastepny
		end
		zmiany[k] = { czas = czasRuletki * ((k - 1) / (N - 1)) ^ 1.7, idx = idx }
		nastepny = idx
	end

	---------------------------------------------------------------- przebieg
	local faza, t, tFazy = "wejscie", 0, 0
	local kolorTeraz = kolor
	local ostatniaZmiana, ostatniIdx = -1, 0
	local katPromieni = 0
	local doIskry, doKwadratu = 0, 0
	local wybrano = false
	local polaczenie

	local function nowaFaza(f)
		faza, tFazy = f, t
	end
	local function ustawKolor(k)
		kolorTeraz = k
		snop.BackgroundColor3 = k
		wylot.BackgroundColor3 = k
		for _, p in promienie do
			p.r.BackgroundColor3 = k
		end
		if swiecenie then
			swiecenie.Color = k
		end
	end

	local function zamknij(w)
		if wybrano then
			return
		end
		wybrano = true
		nowaFaza("zamykanie")
		if opcje.wybor then
			task.spawn(opcje.wybor, w)
		end
	end
	ster.zamknij = function()
		zamknij(nil)
	end

	bOtworz.MouseButton1Click:Connect(function()
		if faza == "czeka" or faza == "wejscie" then
			nowaFaza("otwiera")
			graj("otwarcie_ruletka")
		end
	end)
	bWyrzuc.MouseButton1Click:Connect(function()
		if faza == "odslona" and t - tFazy > 0.6 then
			zamknij("wyrzuc")
		end
	end)
	bZabierz.MouseButton1Click:Connect(function()
		if faza == "odslona" and t - tFazy > 0.6 then
			zamknij("zabierz")
		end
	end)

	-- skrzynia w oknie: przesunięcie/obrót całości i kąt wieka
	local function ustawSkrzynie(przes, katWieka)
		local zw = przes * zawias * CFrame.Angles(katWieka, 0, 0)
		for _, c in czesci do
			c[1].CFrame = c[3] and zw * c[2] or przes * c[2]
		end
	end

	local function skalaBazowa()
		local a = rodzic.AbsoluteSize
		if a.X < 1 or a.Y < 1 then
			return 1
		end
		return math.min(1, (a.Y - 24) / WY, (a.X - 24) / SZ)
	end

	local function klatka(dtPrawdziwe)
		local dt = math.min(dtPrawdziwe, 1 / 20) * ster.tempo
		if dt <= 0 then
			return
		end
		t += dt
		local ft = t - tFazy
		local baza = skalaBazowa()
		katPromieni += dt * 14

		-- skrzynia: podskok i kołysanie przed otwarciem, potem spokojne "oddychanie"
		local kat = ModelSkrzyni.KAT_OTWARCIA
		local przes
		if faza == "wejscie" or faza == "czeka" then
			local f = (t % 1.2) / 1.2
			local skok = f < 0.3 and 0.35 * math.sin(f / 0.3 * math.pi) or 0
			kat = 0
			przes = CFrame.new(0, skok, 0) * CFrame.Angles(0, 0, 0.06 * math.sin(t * 3))
		else
			przes = CFrame.new(0, 0.04 * math.sin(t * 2), 0)
		end

		if faza == "wejscie" then
			local k = klamra(ft / 0.3)
			skalaOkna.Scale = baza * (0.6 + 0.4 * outBack(k))
			tlo.BackgroundTransparency = 1 - 0.45 * k
			if k >= 1 then
				nowaFaza("czeka")
			end
		elseif faza == "czeka" then
			skalaOkna.Scale = baza
			sOtworz.Scale = 1 + 0.04 * math.sin(t * 6)
			doIskry -= dt
			if doIskry <= 0 then
				doIskry = 0.18
				iskra(usta.X + los(-90, 90), usta.Y + los(-60, 30), math.random() < 0.5 and ZLOTO or BIALY, los(4, 8))
			end
			if opcje.autoOtworz and ft >= opcje.autoOtworz then
				nowaFaza("otwiera")
			end
			if faza == "otwiera" then
				graj("otwarcie_ruletka")
			end
		elseif faza == "otwiera" then
			skalaOkna.Scale = baza
			ft = t - tFazy
			sOtworz.Scale = 1 - klamra(ft / 0.15)
			bOtworz.Visible = ft < 0.15
			kat = ModelSkrzyni.KAT_OTWARCIA * outBack(klamra(ft / 0.35))
			przes = CFrame.new(0, 0.3 * math.sin(klamra(ft / 0.3) * math.pi), 0)
			if not swiecenie then
				swiecenie = ModelSkrzyni.czesc(model, "Part", Vector3.new(ModelSkrzyni.SZER - 0.3, 0.1, D - 0.3), CFrame.new(0, H - 0.03, 0), kolor, Enum.Material.Neon)
				table.insert(czesci, { swiecenie, swiecenie.CFrame, false })
				for _ = 1, math.floor(8 * moc) do
					moneta(usta.X + los(-30, 30), usta.Y - 10, los(-220, 220), los(-650, -380))
				end
			end
			local k = klamra((ft - 0.08) / 0.3)
			snop.Size = UDim2.fromOffset(110 * outCubic(k), (usta.Y + 20) * outCubic(k))
			wylot.Size = UDim2.fromOffset(siatka(200 * k, 4), siatka(20 * k, 4))
			if ft >= 0.4 then
				nowaFaza("ruletka")
			end
		elseif faza == "ruletka" then
			-- kolor kwadratu: ostatnia zmiana, która już nastąpiła
			local idx = zmiany[1].idx
			local tZm = 0
			for _, z in zmiany do
				if z.czas <= ft then
					idx, tZm = z.idx, z.czas
				end
			end
			if idx ~= ostatniIdx or tZm ~= ostatniaZmiana then
				ostatniIdx, ostatniaZmiana = idx, tZm
				ustawKolor(kolory[idx])
				kwadrat.BackgroundColor3 = kolory[idx]
				poswiata.BackgroundColor3 = kolory[idx]
			end
			kwadrat.Visible = true
			local pop = 1 + 0.2 * (1 - klamra((ft - tZm) / 0.12))
			local wejscie = outBack(klamra(ft / 0.25))
			local rozm = siatka(78 * pop * wejscie, 4)
			kwadrat.Size = UDim2.fromOffset(rozm, rozm)
			poswiata.Size = UDim2.fromOffset(rozm * 1.5, rozm * 1.5)
			poswiata.BackgroundTransparency = 0.6 + 0.1 * math.sin(t * 20)
			-- snop pulsuje, promienie słabo
			local szer = siatka(110 + 14 * math.sin(t * 22), 8)
			snop.Size = UDim2.fromOffset(szer, usta.Y + 20)
			wylot.Size = UDim2.fromOffset(siatka(200 + 20 * math.sin(t * 15), 8), 20)
			for _, p in promienie do
				p.r.Rotation = siatka(p.kat + katPromieni * 2, 5)
				p.r.BackgroundTransparency = 0.55 + 0.1 * math.sin(t * 10)
			end
			-- w snopie lecą kwadraty w kolorach rzadkości (jak przewijane przedmioty)
			local zwolnienie = 1 - klamra(ft / czasRuletki) * 0.7
			doKwadratu -= dt
			if doKwadratu <= 0 then
				doKwadratu = 0.06 / zwolnienie
				local r = los(16, 30)
				czastka({
					x = usta.X + los(-28, 28), y = usta.Y - 8, vx = los(-25, 25), vy = -los(330, 520) * zwolnienie,
					opor = 0.6, w = r, h = r, kolor = kolory[math.random(1, #kolory)], obrys = BIALY, grubosc = 2,
					max = los(0.7, 1),
				})
			end
			doIskry -= dt
			if doIskry <= 0 then
				doIskry = 0.04 / moc
				iskra(usta.X + los(-140, 140), usta.Y - los(0, 320), math.random() < 0.5 and kolorTeraz or ZLOTO, los(4, 9))
				if math.random() < 0.12 then
					moneta(usta.X + los(-30, 30), usta.Y - 10, los(-180, 180), los(-560, -350))
				end
			end
			if ft >= czasRuletki then
				nowaFaza("odslona")
				graj("odslona")
				ustawKolor(kolor)
				kwadrat.BackgroundColor3 = kolor
				poswiata.BackgroundColor3 = kolor
					-- wybuch: konfetti, smugi, monety
				for _ = 1, math.floor(36 * moc) do
					local a = los(0, math.pi * 2)
					local v = los(250, 650)
					czastka({
						x = KW.X, y = KW.Y, vx = math.cos(a) * v * 1.3, vy = math.sin(a) * v - 200, grav = 700, opor = 1.6,
						w = los(7, 11), h = los(10, 16), kolor = math.random() < 0.35 and kolor or KOLORY_KONFETTI[math.random(1, #KOLORY_KONFETTI)],
						obrot = los(6, 14), max = los(1.2, 2),
					})
				end
				for _ = 1, math.floor(16 * moc) do
					local a = los(0, math.pi * 2)
					local v = los(700, 1200)
					czastka({
						x = KW.X, y = KW.Y, vx = math.cos(a) * v, vy = math.sin(a) * v, opor = 3.2,
						w = 8, h = 8, kolor = math.random() < 0.5 and ZLOTO or kolor, max = los(0.45, 0.7),
					})
				end
				for _ = 1, math.floor(6 * moc) do
					moneta(KW.X + los(-20, 20), KW.Y, los(-300, 300), los(-500, -200))
				end
			end
		elseif faza == "odslona" then
			-- błysk i potrząśnięcie
			local szczyt = ({ 0.35, 0.2, 0.08, 0 })[poziom]
			blysk.BackgroundTransparency = szczyt + (1 - szczyt) * outCubic(klamra(ft / 0.4))
			local sila = (6 + 4 * (poziom - 1)) * (1 - klamra(ft / 0.45))
			okno.Position = UDim2.new(0.5, siatka(los(-sila, sila), 4), 0.5, siatka(los(-sila, sila), 4))
			skalaOkna.Scale = baza
			-- snop się zwija, zostaje poświata wylotu
			local z = klamra(ft / 0.3)
			snop.Size = UDim2.fromOffset(110 * (1 - z) ^ 2, (usta.Y + 20) * (1 - 0.3 * z))
			wylot.Size = UDim2.fromOffset(siatka(180 + 10 * math.sin(t * 4), 8), 20)
			-- duży kwadrat łupu z obwódką i poświatą
			local rozm = siatka(78 + (128 - 78) * outBack(klamra(ft / 0.35)), 4)
			local unos = siatka(6 * math.sin(t * 2.2), 4)
			kwadrat.Size = UDim2.fromOffset(rozm, rozm)
			kwadrat.Position = UDim2.fromOffset(KW.X, KW.Y + unos)
			obrysKw.Thickness = 5
			poswiata.Size = UDim2.fromOffset(siatka(rozm * 1.6 + 10 * math.sin(t * 3), 8), siatka(rozm * 1.6 + 10 * math.sin(t * 3), 8))
			poswiata.Position = kwadrat.Position
			poswiata.BackgroundTransparency = 0.55 + 0.08 * math.sin(t * 3)
			-- obracające się promienie w kolorze rzadkości
			local wejscieP = klamra(ft / 0.3)
			for _, p in promienie do
				p.r.Rotation = siatka(p.kat + katPromieni, 5)
				p.r.BackgroundTransparency = 1 - wejscieP * (0.75 + 0.1 * math.sin(t * 2 + p.kat))
			end
			-- napisy zjeżdżają z góry
			for _, n in napisy do
				local k = klamra((ft - n[3]) / 0.3)
				n[1].Position = UDim2.fromOffset(SX, siatka(n[2] - 60 * (1 - outBack(k)), 2))
				n[1].TextTransparency = 1 - klamra((ft - n[3]) / 0.15)
				n[1].TextStrokeTransparency = n[1].TextTransparency
			end
			-- przyciski wjeżdżają od dołu
			local kb = klamra((ft - 0.45) / 0.3)
			bWyrzuc.Visible, bZabierz.Visible = ft >= 0.45, ft >= 0.45
			local yb = PASEK_H / 2 + 90 * (1 - outBack(kb))
			bWyrzuc.Position = UDim2.fromOffset(PW / 2 - 100, yb)
			bZabierz.Position = UDim2.fromOffset(PW / 2 + 100, yb)
			-- iskierki wokół łupu
			doIskry -= dt
			if doIskry <= 0 then
				doIskry = 0.12 / moc
				local a = los(0, math.pi * 2)
				local r = los(70, 120)
				iskra(KW.X + math.cos(a) * r, KW.Y + math.sin(a) * r, math.random() < 0.5 and kolor or BIALY, los(5, 10))
			end
		elseif faza == "zamykanie" then
			local k = klamra(ft / 0.2)
			skalaOkna.Scale = baza * (1 - 0.25 * k)
			tlo.BackgroundTransparency = 0.55 + 0.45 * k
			okno.Visible = k < 1
			if k >= 1 then
				polaczenie:Disconnect()
				calosc:Destroy()
				return
			end
		end
		ustawSkrzynie(przes, kat)
		aktualizujCzastki(dt)
	end

	skalaOkna.Scale = 0.6 * skalaBazowa()
	ustawSkrzynie(CFrame.new(), 0)
	polaczenie = RunService.Heartbeat:Connect(klatka)
	graj("okno")
	calosc.Destroying:Connect(function()
		if polaczenie.Connected then
			polaczenie:Disconnect()
		end
	end)
	return ster
end

return M
