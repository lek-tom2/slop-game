-- StarterPlayerScripts.KolekcjaUI: karta w stylu Prism + lista kolekcji
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local gracz = Players.LocalPlayer
local Karty = require(RS:WaitForChild("Karty"))
local zdarzenie = RS:WaitForChild("NowaKarta")
local kolekcja = gracz:WaitForChild("Kolekcja")

local gui = Instance.new("ScreenGui")
gui.Name = "KolekcjaUI"
gui.ResetOnSpawn = false
gui.Parent = gracz:WaitForChild("PlayerGui")

local function etykieta(rodzic, tekst, rozmiar, pozycja)
	local l = Instance.new("TextLabel")
	l.Size = rozmiar
	l.Position = pozycja
	l.BackgroundTransparency = 1
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextScaled = true
	l.Font = Enum.Font.Arcade
	l.Text = tekst
	l.Parent = rodzic
	return l
end

-- przycisk kolekcji
local przycisk = Instance.new("TextButton")
przycisk.Size = UDim2.fromOffset(200, 44)
przycisk.Position = UDim2.new(0, 12, 0.5, -22)
przycisk.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
przycisk.TextColor3 = Color3.new(1, 1, 1)
przycisk.TextScaled = true
przycisk.Font = Enum.Font.Arcade
przycisk.Parent = gui

-- okno kolekcji
local okno = Instance.new("Frame")
okno.Size = UDim2.fromOffset(360, 420)
okno.Position = UDim2.new(0.5, -180, 0.5, -210)
okno.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
okno.Visible = false
okno.Parent = gui
etykieta(okno, "CARD COLLECTION", UDim2.new(1, 0, 0, 36), UDim2.fromOffset(0, 4))

local lista = Instance.new("Frame")
lista.Size = UDim2.new(1, -20, 1, -50)
lista.Position = UDim2.fromOffset(10, 44)
lista.BackgroundTransparency = 1
lista.Parent = okno
local uklad = Instance.new("UIListLayout")
uklad.Padding = UDim.new(0, 2)
uklad.SortOrder = Enum.SortOrder.LayoutOrder
uklad.Parent = lista

local wiersze = {}
for i, k in Karty.Lista do
	local w = etykieta(lista, "", UDim2.new(1, 0, 0, 28), UDim2.new())
	w.LayoutOrder = i
	w.TextXAlignment = Enum.TextXAlignment.Left
	wiersze[k.id] = w
end

local function odswiez()
	local maSz = 0
	for _, k in Karty.Lista do
		local v = kolekcja:FindFirstChild(k.id)
		local w = wiersze[k.id]
		if v and v.Value > 0 then
			maSz += 1
			w.Text = string.format("%s (%s) x%d", k.imie, k.rzadkosc, v.Value)
			w.TextColor3 = Karty.kolorRzadkosci(k.rzadkosc)
		else
			w.Text = "??? (" .. k.rzadkosc .. ")"
			w.TextColor3 = Color3.fromRGB(90, 90, 90)
		end
	end
	przycisk.Text = string.format("CARDS %d/%d", maSz, #Karty.Lista)
end

przycisk.MouseButton1Click:Connect(function()
	okno.Visible = not okno.Visible
end)

-- karta wylosowana w stylu "Prism": rewers, obrót, błysk, promienie, holo-połysk, trzęsienie kamery
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local DARK = Color3.fromRGB(25, 28, 53)
local WHITE = Color3.fromRGB(241, 247, 255)
local ZLOTY = Color3.fromRGB(255, 197, 91)

local function tween(obj, czas, props, styl, kier)
	local t = TweenService:Create(obj, TweenInfo.new(czas, styl or Enum.EasingStyle.Quad, kier or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

-- błysk całego ekranu
local blysk = Instance.new("Frame")
blysk.Size = UDim2.fromScale(1, 1)
blysk.BackgroundColor3 = Color3.new(1, 1, 1)
blysk.BackgroundTransparency = 1
blysk.BorderSizePixel = 0
blysk.ZIndex = 50
blysk.Parent = gui
gui.IgnoreGuiInset = true

-- przyciemnienie tła
local cien = Instance.new("Frame")
cien.Size = UDim2.fromScale(1, 1)
cien.BackgroundColor3 = Color3.new(0, 0, 0)
cien.BackgroundTransparency = 1
cien.BorderSizePixel = 0
cien.ZIndex = 1
cien.Parent = gui

-- kontener karty
local wynik = Instance.new("Frame")
wynik.AnchorPoint = Vector2.new(0.5, 0.5)
wynik.Position = UDim2.fromScale(0.5, 0.47)
wynik.Size = UDim2.fromOffset(320, 460)
wynik.BackgroundTransparency = 1
wynik.Visible = false
wynik.ZIndex = 5
wynik.Parent = gui
local skala = Instance.new("UIScale")
skala.Parent = wynik

-- promienie za kartą
local promienie = Instance.new("Frame")
promienie.AnchorPoint = Vector2.new(0.5, 0.5)
promienie.Position = UDim2.fromScale(0.5, 0.5)
promienie.Size = UDim2.fromOffset(10, 10)
promienie.BackgroundTransparency = 1
promienie.ZIndex = 2
promienie.Parent = wynik
local listaPromieni = {}
for i = 0, 11 do
	local r = Instance.new("Frame")
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.Position = UDim2.fromScale(0.5, 0.5)
	r.Size = UDim2.fromOffset(46, 1100)
	r.Rotation = i * 15
	r.BorderSizePixel = 0
	r.BackgroundTransparency = 0.75
	r.ZIndex = 2
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Rotation = 90
	g.Parent = r
	r.Parent = promienie
	table.insert(listaPromieni, r)
end

local function strona(nazwa)
	local c = Instance.new("CanvasGroup")
	c.Name = nazwa
	c.Size = UDim2.fromScale(1, 1)
	c.BackgroundTransparency = 1
	c.ZIndex = 5
	c.Parent = wynik
	return c
end
local przod = strona("Przod")
local tyl = strona("Tyl")

local akcentTlo, akcentTekst = {}, {}
local function box(rodzic, x, y, w, h, col, rot, akcent)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = col
	f.BorderSizePixel = 0
	f.Rotation = rot or 0
	f.Parent = rodzic
	if akcent then
		table.insert(akcentTlo, f)
	end
	return f
end
local function label(rodzic, y, h, txt, col, sz, akcent)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(10, y)
	l.Size = UDim2.fromOffset(300, h)
	l.Text = txt
	l.TextColor3 = col
	l.TextSize = sz
	l.Font = Enum.Font.Arcade
	l.Parent = rodzic
	if akcent then
		table.insert(akcentTekst, l)
	end
	return l
end
local function tlo(rodzic, kolorObrysu)
	local bg = box(rodzic, 160, 230, 316, 456, DARK)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.fromRGB(48, 42, 87), Color3.fromRGB(15, 21, 42))
	g.Rotation = 65
	g.Parent = bg
	local s = Instance.new("UIStroke")
	s.Thickness = 4
	s.LineJoinMode = Enum.LineJoinMode.Miter
	s.Color = kolorObrysu
	s.Parent = bg
	return bg, s
end

-- rewers (jak paczka)
tlo(tyl, ZLOTY)
for i = 0, 7 do
	box(tyl, 160, 120 + i * 29, 245, 2, ZLOTY, -20).BackgroundTransparency = 0.84
end
label(tyl, 13, 28, "PRISM  /  ???", ZLOTY, 17)
box(tyl, 160, 216, 130, 130, ZLOTY, 45)
box(tyl, 160, 216, 115, 115, DARK, 45)
label(tyl, 186, 60, "?", ZLOTY, 60)
label(tyl, 330, 40, "WHO IS IT?", WHITE, 22)

-- awers
local _, obrys = tlo(przod, WHITE)
for i = 0, 7 do
	box(przod, 160, 120 + i * 29, 245, 2, WHITE, -20, true).BackgroundTransparency = 0.8
end
label(przod, 13, 28, "PRISM  /  CARD", WHITE, 17, true)
box(przod, 160, 52, 254, 2, WHITE, 0, true)
-- ramka na portret postaci (jak na kartach w ekspozycji)
local oprawa = box(przod, 160, 185, 272, 236, WHITE, 0, true)
local wnetrze = box(przod, 160, 185, 267, 231, DARK)
local romb = box(przod, 160, 185, 130, 130, WHITE, 45, true)
box(przod, 160, 185, 115, 115, DARK, 45)
local core = box(przod, 160, 185, 79, 79, WHITE, 45)
local cg = Instance.new("UIGradient")
cg.Rotation = 90
cg.Parent = core
box(przod, 160, 185, 35, 35, WHITE, 45)
-- portret: obrazek z pola "obraz" w module Karty (id wgranego obrazka); bez niego zostaje romb
local portret = Instance.new("ImageLabel")
portret.AnchorPoint = Vector2.new(0.5, 0.5)
portret.Position = UDim2.fromOffset(160, 185)
portret.Size = UDim2.fromOffset(261, 225)
portret.BackgroundColor3 = DARK
portret.BorderSizePixel = 0
portret.ScaleType = Enum.ScaleType.Crop
portret.ResampleMode = Enum.ResamplerMode.Pixelated
portret.Visible = false
portret.Parent = przod
local tImie = label(przod, 300, 50, "", WHITE, 32)
local tRzadkosc = label(przod, 352, 30, "", WHITE, 18, true)
box(przod, 160, 397, 254, 2, WHITE, 0, true)
local tOpis = label(przod, 404, 32, "", WHITE, 12)
-- holograficzny połysk przesuwający się po karcie
local holo = Instance.new("Frame")
holo.Size = UDim2.fromScale(1, 1)
holo.BackgroundColor3 = Color3.new(1, 1, 1)
holo.BorderSizePixel = 0
holo.Parent = przod
local holoG = Instance.new("UIGradient")
holoG.Rotation = 25
holoG.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.42, 1),
	NumberSequenceKeypoint.new(0.5, 0.55),
	NumberSequenceKeypoint.new(0.58, 1),
	NumberSequenceKeypoint.new(1, 1),
})
holoG.Parent = holo

local tIle = Instance.new("TextLabel")
tIle.AnchorPoint = Vector2.new(0.5, 0)
tIle.Position = UDim2.new(0.5, 0, 1, 14)
tIle.Size = UDim2.fromOffset(320, 40)
tIle.BackgroundTransparency = 1
tIle.Font = Enum.Font.Arcade
tIle.TextSize = 24
tIle.TextColor3 = ZLOTY
tIle.TextStrokeTransparency = 0
tIle.ZIndex = 6
tIle.Parent = wynik

-- ciągłe animacje: promienie, połysk, pulsowanie, trzęsienie kamery
local trzesienie = 0
local czasStart = 0
RunService:BindToRenderStep("KartaEfekty", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if not wynik.Visible then
		return
	end
	local t = os.clock() - czasStart
	promienie.Rotation += dt * 25
	holoG.Offset = Vector2.new(((t * 0.8) % 2) - 1, 0)
	obrys.Thickness = 4 + math.sin(t * 6) * 2
	tIle.Rotation = math.sin(t * 8) * 4
	if trzesienie > 0 then
		trzesienie = math.max(0, trzesienie - dt)
		local cam = workspace.CurrentCamera
		local s = trzesienie * 0.6
		cam.CFrame = cam.CFrame * CFrame.Angles((math.random() - 0.5) * s * 0.1, (math.random() - 0.5) * s * 0.1, 0)
	end
end)

local licznik = 0
zdarzenie.OnClientEvent:Connect(function(id, ile)
	local karta
	for _, k in Karty.Lista do
		if k.id == id then
			karta = k
		end
	end
	if not karta then
		return
	end
	local kolor = Karty.kolorRzadkosci(karta.rzadkosc)
	local poziom = 1
	for i, r in Karty.Rzadkosci do
		if r.nazwa == karta.rzadkosc then
			poziom = i
		end
	end
	for _, f in akcentTlo do
		f.BackgroundColor3 = kolor
	end
	for _, l in akcentTekst do
		l.TextColor3 = kolor
	end
	for _, r in listaPromieni do
		r.BackgroundColor3 = kolor
	end
	obrys.Color = kolor
	cg.Color = ColorSequence.new(WHITE, kolor)
	tImie.Text = string.upper(karta.imie)
	tRzadkosc.Text = string.upper(karta.rzadkosc) .. "  " .. string.rep("*", poziom)
	tOpis.Text = karta.opis
	if karta.obraz then
		portret.Image = "rbxthumb://type=Asset&id=" .. tostring(karta.obraz) .. "&w=420&h=420"
		portret.Visible = true
	else
		portret.Visible = false
	end
	tIle.Text = ile == 1 and "NEW CARD!" or ("DUPLICATE x" .. ile)
	tIle.TextTransparency = 1
	tIle.TextStrokeTransparency = 1

	licznik += 1
	local moj = licznik
	czasStart = os.clock()

	-- 1) błysk ekranu i rewers wlatuje z obrotem
	blysk.BackgroundColor3 = kolor
	blysk.BackgroundTransparency = 0.2
	tween(blysk, 0.5, { BackgroundTransparency = 1 })
	tween(cien, 0.3, { BackgroundTransparency = 0.45 })
	przod.GroupTransparency = 1
	tyl.GroupTransparency = 0
	promienie.Visible = false
	skala.Scale = 0
	wynik.Rotation = -200
	wynik.Visible = true
	tween(skala, 0.5, { Scale = 0.8 }, Enum.EasingStyle.Back)
	tween(wynik, 0.5, { Rotation = 0 }, Enum.EasingStyle.Back)
	task.wait(0.55 + poziom * 0.12) -- im rzadsza, tym dłużej trzyma w napięciu
	if licznik ~= moj then
		return
	end

	-- 2) "obrót" karty: ściśnięcie, podmiana na awers, rozprężenie z błyskiem
	tween(skala, 0.12, { Scale = 0.7 }).Completed:Wait()
	tyl.GroupTransparency = 1
	przod.GroupTransparency = 0
	blysk.BackgroundColor3 = Color3.new(1, 1, 1)
	blysk.BackgroundTransparency = poziom >= 4 and 0 or 0.4
	tween(blysk, 0.6, { BackgroundTransparency = 1 })
	promienie.Visible = true
	tween(skala, 0.35, { Scale = 0.85 + poziom * 0.03 }, Enum.EasingStyle.Back)
	trzesienie = poziom >= 3 and (0.15 * poziom) or 0
	tIle.TextTransparency = 0
	tIle.TextStrokeTransparency = 0

	-- 3) chowanie po chwili
	task.delay(2.8 + poziom * 0.3, function()
		if licznik ~= moj then
			return
		end
		tween(cien, 0.3, { BackgroundTransparency = 1 })
		local t = tween(skala, 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		t.Completed:Wait()
		if licznik == moj then
			wynik.Visible = false
		end
	end)
	odswiez()
end)

kolekcja.ChildAdded:Connect(function(v)
	v.Changed:Connect(odswiez)
	odswiez()
end)
for _, v in kolekcja:GetChildren() do
	v.Changed:Connect(odswiez)
end
odswiez()
