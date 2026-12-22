-- StarterPlayerScripts.MobyHUD: górny pasek (exp, czas, złoto, zabite, skrzynka, level) i wybór 1 z 3 kart po levelu
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local gracz = Players.LocalPlayer
local levelUp = RS:WaitForChild("LevelUp")

local gui = Instance.new("ScreenGui")
gui.Name = "MobyHUD"
gui.ResetOnSpawn = false
gui.Parent = gracz:WaitForChild("PlayerGui")

local function tekst(rodzic, rozmiar, pozycja, txt)
	local t = Instance.new("TextLabel")
	t.Size = rozmiar
	t.Position = pozycja
	t.BackgroundTransparency = 1
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextScaled = true
	t.Font = Enum.Font.GothamBold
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
local tytul = tekst(ekran, UDim2.fromOffset(500, 50), UDim2.new(0.5, -250, 0.2, 0), "")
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

local KOLORY = { bron = Color3.fromRGB(255, 140, 60), ulepszenie = Color3.fromRGB(90, 170, 255) }

levelUp.OnClientEvent:Connect(function(karty, level)
	for _, c in rzad:GetChildren() do
		if c:IsA("TextButton") then
			c:Destroy()
		end
	end
	tytul.Text = "LEVEL " .. tostring(level) .. "!  Wybierz kartę"
	local wybrano = false
	for i, k in karty do
		local kolor = KOLORY[k.typ] or Color3.new(1, 1, 1)
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(200, 280)
		b.BackgroundColor3 = Color3.fromRGB(25, 28, 53)
		b.AutoButtonColor = true
		b.Text = ""
		b.LayoutOrder = i
		b.ZIndex = 11
		b.Parent = rzad
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 14)
		local obrys = Instance.new("UIStroke")
		obrys.Color = kolor
		obrys.Thickness = 4
		obrys.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		obrys.Parent = b
		local typ = tekst(b, UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 14), k.typ == "bron" and "BROŃ" or "ULEPSZENIE")
		typ.TextColor3 = kolor
		typ.ZIndex = 12
		local nazwa = tekst(b, UDim2.new(1, -20, 0, 50), UDim2.fromOffset(10, 90), k.tytul)
		nazwa.ZIndex = 12
		local opis = tekst(b, UDim2.new(1, -20, 0, 70), UDim2.fromOffset(10, 160), k.opis)
		opis.TextWrapped = true
		opis.Font = Enum.Font.Gotham
		opis.TextColor3 = Color3.fromRGB(200, 205, 230)
		opis.ZIndex = 12
		b.MouseButton1Click:Connect(function()
			if wybrano then
				return
			end
			wybrano = true
			ekran.Visible = false
			levelUp:FireServer(i)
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
end)

---------------------------------------------------------------- przedmioty (okno otwierania skrzynki: StarterPlayerScripts.OknoSkrzyni)

-- lista przedmiotów po prawej
local listaP = tekst(gui, UDim2.fromOffset(220, 300), UDim2.new(1, -232, 0.3, 0), "")
listaP.TextScaled = false
listaP.TextSize = 16
listaP.TextXAlignment = Enum.TextXAlignment.Right
listaP.TextYAlignment = Enum.TextYAlignment.Top
listaP.TextStrokeTransparency = 0.3
local function odswiezPrzedmioty()
	local t = gracz:GetAttribute("Przedmioty") or ""
	listaP.Text = t ~= "" and ("PRZEDMIOTY\n" .. t) or ""
end
gracz:GetAttributeChangedSignal("Przedmioty"):Connect(odswiezPrzedmioty)
odswiezPrzedmioty()
