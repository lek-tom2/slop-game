-- StarterPlayerScripts.MobyHUD: górny pasek (exp, czas, złoto, zabite, skrzynka, level) i wybór 1 z 3 kart po levelu
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local gracz = Players.LocalPlayer
local levelUp = RS:WaitForChild("LevelUp")
local Piksele = require(RS:WaitForChild("Piksele"))
local GameIcons = require(RS:WaitForChild("GameIcons"))

local gui = Instance.new("ScreenGui")
gui.Name = "MobyHUD"
gui.ResetOnSpawn = false
gui.Parent = gracz:WaitForChild("PlayerGui")

local function tekst(rodzic, rozmiar, pozycja, txt, wielkosc)
	local t = Instance.new("TextLabel")
	t.Size = rozmiar
	t.Position = pozycja
	t.BackgroundTransparency = 1
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeColor3 = Color3.new(0, 0, 0)
	t.TextStrokeTransparency = 0
	t.TextSize = wielkosc or 16
	t.TextWrapped = true
	t.FontFace = Piksele.CZCIONKA
	t.Text = txt or ""
	t.Parent = rodzic
	return t
end

-- góra: pasek expa, czas, złoto, zabite, koszt skrzynki i level (wygląd: ReplicatedStorage.PasekHUD)
local GuiService = game:GetService("GuiService")
local PasekHUD = require(RS:WaitForChild("PasekHUD"))
local guiPasek = Instance.new("ScreenGui")
guiPasek.Name = "PasekHUD"
guiPasek.ResetOnSpawn = false
guiPasek.IgnoreGuiInset = true
guiPasek.DisplayOrder = -1 -- pod oknami gry
guiPasek.Parent = gracz.PlayerGui
local pasek = PasekHUD.zbuduj(guiPasek)

-- napisy omijają przyciski Robloxa w górnych rogach
local function dopasuj()
	local szer = guiPasek.AbsoluteSize.X
	local wolne = GuiService.TopbarInset
	if wolne.Width > 0 then
		pasek.rozmiar(szer, math.max(wolne.Max.Y, 44), wolne.Min.X, math.max(szer - wolne.Max.X, 0))
	else
		pasek.rozmiar(szer, 58, 0, 0)
	end
end
guiPasek:GetPropertyChangedSignal("AbsoluteSize"):Connect(dopasuj)
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(dopasuj)
dopasuj()

local function odswiez()
	pasek.ustaw({
		czas = workspace:GetAttribute("SurvCzas") or 0,
		zloto = gracz:GetAttribute("Zloto") or 0,
		zabite = gracz:GetAttribute("Zabite") or 0,
		koszt = gracz:GetAttribute("KosztSkrzynki") or 10,
		level = gracz:GetAttribute("Level") or 1,
	})
end
local function odswiezExp()
	pasek.ustawExp((gracz:GetAttribute("Exp") or 0) / (gracz:GetAttribute("ExpMax") or 10))
end
workspace:GetAttributeChangedSignal("SurvCzas"):Connect(odswiez)
for _, a in { "Zloto", "Zabite", "KosztSkrzynki", "Level" } do
	gracz:GetAttributeChangedSignal(a):Connect(odswiez)
end
for _, a in { "Exp", "ExpMax" } do
	gracz:GetAttributeChangedSignal(a):Connect(odswiezExp)
end
odswiez()
odswiezExp()

---------------------------------------------------------------- wybór karty
local ekran = Instance.new("Frame")
ekran.Size = UDim2.fromScale(1, 1)
ekran.BackgroundColor3 = Color3.new(0, 0, 0)
ekran.BackgroundTransparency = 0.45
ekran.Visible = false
ekran.ZIndex = 10
ekran.Parent = gui
local tytul = tekst(ekran, UDim2.new(1, -20, 0, 50), UDim2.new(0, 10, 0.18, 0), "", 40)
tytul.ZIndex = 11
tytul.TextColor3 = Color3.fromRGB(255, 220, 90)

local rzad = Instance.new("Frame")
rzad.AnchorPoint = Vector2.new(0.5, 0.5)
rzad.Position = UDim2.fromScale(0.5, 0.52)
rzad.Size = UDim2.fromOffset(3 * 200 + 2 * 24, 280)
rzad.BackgroundTransparency = 1
rzad.ZIndex = 10
rzad.Parent = ekran
local uklad = Instance.new("UIListLayout")
uklad.FillDirection = Enum.FillDirection.Horizontal
uklad.HorizontalAlignment = Enum.HorizontalAlignment.Center
uklad.Padding = UDim.new(0, 24)
uklad.Parent = rzad
-- na małym ekranie karty się zmniejszają
local skalaRzedu = Instance.new("UIScale")
skalaRzedu.Parent = rzad
local function dopasujKarty()
	local a = gui.AbsoluteSize
	if a.X > 0 and a.Y > 0 then
		skalaRzedu.Scale = math.min(1, a.X / 690, a.Y / 480)
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(dopasujKarty)
dopasujKarty()

local NEW_WEAPON = Color3.fromRGB(255, 140, 60) -- karta, która dopiero daje broń, nie ma jakości ani jej koloru

-- karty wybiera się myszką albo klawiszami 1, 2, 3 (także na klawiaturze numerycznej)
local UserInputService = game:GetService("UserInputService")
local wybierz -- function(numer), ustawiana przy każdym pokazaniu kart
local klawisze = Instance.new("InputContext")
klawisze.Name = "WyborKarty"
klawisze.Priority = 2000
klawisze.Sink = true
klawisze.Enabled = false -- działa tylko, gdy karty są na ekranie
for i, kody in { { Enum.KeyCode.One, Enum.KeyCode.KeypadOne }, { Enum.KeyCode.Two, Enum.KeyCode.KeypadTwo }, { Enum.KeyCode.Three, Enum.KeyCode.KeypadThree } } do
	local akcja = Instance.new("InputAction")
	akcja.Name = "Karta" .. i
	akcja.Type = Enum.InputActionType.Bool
	for _, kod in kody do
		local b = Instance.new("InputBinding")
		b.KeyCode = kod
		b.Parent = akcja
	end
	akcja.Pressed:Connect(function()
		if wybierz and not UserInputService:GetFocusedTextBox() then -- cyfra wpisywana w panelu nie wybiera karty
			wybierz(i)
		end
	end)
	akcja.Parent = klawisze
end
klawisze.Parent = RS

-- największy ostry rozmiar tytułu, przy którym całość mieści się w polu na karcie i żadne słowo nie łamie się w środku
local TextService = game:GetService("TextService")
local function titleSize(text, field)
	local function measure(txt, size, width)
		return TextService:GetTextSize(txt, size, Enum.Font.Arcade, Vector2.new(width, 1000)) -- czcionka jak Piksele.CZCIONKA
	end
	for _, size in { 32, 24 } do
		local fits = measure(text, size, field.X).Y <= field.Y
		for word in string.gmatch(text, "%S+") do
			fits = fits and measure(word, size, 1000).X <= field.X
		end
		if fits then
			return size
		end
	end
	return 16
end

levelUp.OnClientEvent:Connect(function(karty, level)
	for _, c in rzad:GetChildren() do
		if c:IsA("TextButton") then
			c:Destroy()
		end
	end
	tytul.Text = "LEVEL " .. tostring(level) .. "! PICK A CARD"
	wybierz = function(numer)
		if not karty[numer] then
			return
		end
		wybierz = nil
		klawisze.Enabled = false
		ekran.Visible = false
		levelUp:FireServer(numer)
	end
	for i, k in karty do
		local kolor = k.color or NEW_WEAPON
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(200, 280)
		b.BackgroundColor3 = Color3.fromRGB(25, 28, 53)
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.Text = ""
		b.LayoutOrder = i
		b.ZIndex = 11
		b.Parent = rzad
		Piksele.wypuklosc(b, 4)
		local obrys = Piksele.obrys(b, kolor, 6)
		-- kolorowy pasek z jakością karty
		local belka = Piksele.kostka(b, kolor, UDim2.fromOffset(4, 4), UDim2.new(1, -8, 0, 40), 12)
		local typ = tekst(belka, UDim2.new(1, -40, 1, 0), UDim2.fromOffset(38, 0), string.upper(k.rarity or "New weapon"), 16)
		typ.ZIndex = 13
		-- numer klawisza w rogu karty (na telefonie i padzie ukryty)
		local numer = Piksele.kostka(belka, Color3.fromRGB(235, 235, 240), UDim2.fromOffset(4, 4), UDim2.fromOffset(32, 32), 13)
		numer.Visible = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		Piksele.wypuklosc(numer, 4)
		local cyfra = tekst(numer, UDim2.fromScale(1, 1), UDim2.new(), tostring(i), 24)
		cyfra.TextColor3 = Piksele.CIEMNY
		cyfra.TextStrokeTransparency = 1
		cyfra.ZIndex = 14
		-- ikonka nad nazwą; bez niej nazwa ma więcej miejsca
		local obrazek = Instance.new("ImageLabel")
		obrazek.BackgroundTransparency = 1
		obrazek.Position = UDim2.new(0.5, -32, 0, 50)
		obrazek.Size = UDim2.fromOffset(64, 64)
		obrazek.ZIndex = 12
		obrazek.Parent = b
		local pole = Vector2.new(180, if GameIcons.apply(obrazek, k.icon) then 28 else 60)
		local nazwa = tekst(b, UDim2.fromOffset(pole.X, pole.Y), UDim2.fromOffset(10, 144 - pole.Y), k.tytul, titleSize(k.tytul, pole))
		nazwa.ZIndex = 12
		Piksele.kostka(b, kolor, UDim2.fromOffset(20, 148), UDim2.new(1, -40, 0, 4), 12)
		local opis = tekst(b, UDim2.new(1, -20, 0, 84), UDim2.fromOffset(10, 158), k.opis, 18)
		opis.LineHeight = 1.2
		opis.TextColor3 = Color3.fromRGB(200, 205, 230)
		opis.ZIndex = 12
		local ktory = tekst(b, UDim2.new(1, -20, 0, 24), UDim2.fromOffset(10, 248), if k.level == 1 then "NEW" else "LEVEL " .. k.level, 16)
		ktory.TextColor3 = if k.level == 1 then Color3.fromRGB(255, 220, 90) else Color3.fromRGB(150, 155, 185)
		ktory.ZIndex = 12
		-- najechanie: biała ramka
		b.MouseEnter:Connect(function()
			for _, o in obrys do
				o.BackgroundColor3 = Color3.new(1, 1, 1)
			end
		end)
		b.MouseLeave:Connect(function()
			for _, o in obrys do
				o.BackgroundColor3 = kolor
			end
		end)
		b.MouseButton1Click:Connect(function()
			if wybierz then
				wybierz(i)
			end
		end)
		-- wjazd karty
		local skala = Instance.new("UIScale")
		skala.Scale = 0
		skala.Parent = b
		task.delay((i - 1) * 0.08, function()
			TweenService:Create(skala, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end)
	end
	ekran.Visible = true
	klawisze.Enabled = true
end)

-- sloty broni i przedmiotów, HP i statystyki: StarterPlayerScripts.LoadoutHUD
