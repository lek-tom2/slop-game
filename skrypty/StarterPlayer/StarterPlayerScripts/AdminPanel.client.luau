-- BETA: StarterPlayerScripts.AdminPanel, panel admina do testów (tylko właściciel gry albo Studio). Część bety:
-- przy usuwaniu bety skasuj ten skrypt, RS.Admin i blok "BETA: panel admina" na końcu SSS.Ataki.
-- Serwer i tak sprawdza uprawnienia (Ataki), tu tylko rysujemy przyciski. Wygląd jak reszta UI (Piksele).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local gracz = Players.LocalPlayer
local function jestAdminem()
	if RunService:IsStudio() then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return gracz.UserId == game.CreatorId
	end
	local ok, ranga = pcall(gracz.GetRankInGroup, gracz, game.CreatorId)
	return ok and ranga == 255
end
if not jestAdminem() then
	return
end

local admin = RS:WaitForChild("Admin")
local Piksele = require(RS:WaitForChild("Piksele"))

local PX = 2 -- grubość pikselowej ramki
local WYL = Color3.fromRGB(45, 48, 90)
local WL = Color3.fromRGB(40, 140, 70)

local gui = Instance.new("ScreenGui")
gui.Name = "AdminPanel"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.Parent = gracz:WaitForChild("PlayerGui")

local function napis(t, rozmiar)
	t.FontFace = Piksele.CZCIONKA
	t.TextSize = rozmiar or 16
	t.TextColor3 = Color3.new(1, 1, 1)
	t.AutoButtonColor = false
end

local function przycisk(rodzic, txt, y)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -16, 0, 32)
	b.Position = UDim2.fromOffset(8, y)
	b.BorderSizePixel = 0
	b.BackgroundColor3 = WYL
	napis(b)
	b.Text = txt
	b.Parent = rodzic
	Piksele.wypuklosc(b, PX)
	Piksele.obrys(b, Piksele.CIEMNY, PX)
	return b
end

-- przycisk ADMIN w lewym dolnym rogu (góra ekranu jest zajęta przez pasek)
local otworz = Instance.new("TextButton")
otworz.AnchorPoint = Vector2.new(0, 1)
otworz.Size = UDim2.fromOffset(96, 32)
otworz.Position = UDim2.new(0, 12, 1, -12)
otworz.BorderSizePixel = 0
otworz.BackgroundColor3 = Color3.fromRGB(190, 45, 45)
napis(otworz)
otworz.Text = "ADMIN"
otworz.Parent = gui
Piksele.wypuklosc(otworz, PX)
Piksele.obrys(otworz, Piksele.CIEMNY, PX)

local WIERSZE = 13
local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0, 1)
panel.Size = UDim2.fromOffset(300, 8 + WIERSZE * 40)
panel.Position = UDim2.new(0, 12, 1, -56)
panel.BorderSizePixel = 0
panel.BackgroundColor3 = Piksele.PANEL
panel.Visible = false
panel.Parent = gui
Piksele.obrys(panel, Piksele.CIEMNY, PX)
otworz.MouseButton1Click:Connect(function()
	panel.Visible = not panel.Visible
end)

-- przełączniki: { nazwa, napis, gdzie trzymany stan }
local PRZELACZNIKI = {
	{ "Niesmiertelny", "GOD MODE", gracz },
	{ "JedenHit", "ONE HIT KILL", gracz },
	{ "BezSpawnu", "NO SPAWN", workspace },
	{ "Zloto", "FREE GOLD", gracz },
	{ "NoShooting", "NO SHOOTING", gracz }, -- bronie tego gracza nie zaczynają nowych strzałów (Ataki)
	{ "FreezeMobs", "FREEZE MOBS", workspace }, -- moby stoją i nie atakują (Moby)
}
local y = 8
for _, p in PRZELACZNIKI do
	local nazwa, tekst, obiekt = p[1], p[2], p[3]
	local b = przycisk(panel, "", y)
	local function odswiez()
		local wl = obiekt:GetAttribute("Admin_" .. nazwa) == true
		b.Text = tekst .. ": " .. (wl and "ON" or "OFF")
		b.BackgroundColor3 = wl and WL or WYL
	end
	obiekt:GetAttributeChangedSignal("Admin_" .. nazwa):Connect(odswiez)
	odswiez()
	b.MouseButton1Click:Connect(function()
		admin:FireServer("przelacz", nazwa)
	end)
	y += 40
end

-- noclip (tylko u tego gracza): lata i przechodzi przez wszystko, też przez niewidzialne ściany.
-- WASD / drążek = ruch w stronę kamery, Spacja = w górę, Ctrl = w dół.
local UIS = game:GetService("UserInputService")
local PREDKOSC_NOCLIP = 60
local noclip = false
local bNoclip = przycisk(panel, "", y)
local function odswiezNoclip()
	bNoclip.Text = "NOCLIP: " .. (noclip and "ON" or "OFF")
	bNoclip.BackgroundColor3 = noclip and WL or WYL
end
odswiezNoclip()
bNoclip.MouseButton1Click:Connect(function()
	noclip = not noclip
	odswiezNoclip()
	local postac = gracz.Character
	local hum = postac and postac:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.PlatformStand = noclip
		if not noclip then
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
		end
	end
end)
RunService.Stepped:Connect(function()
	if not noclip then
		return
	end
	local postac = gracz.Character
	local hum = postac and postac:FindFirstChildOfClass("Humanoid")
	local hrp = postac and postac:FindFirstChild("HumanoidRootPart")
	if not (hum and hrp) then
		return
	end
	hum.PlatformStand = true
	for _, c in postac:GetDescendants() do
		if c:IsA("BasePart") then
			c.CanCollide = false
		end
	end
	local kamera = workspace.CurrentCamera
	local ruch = hum.MoveDirection
	if ruch.Magnitude > 0 and kamera then
		-- w poziomie jak zwykle, a do tego w górę/w dół tam, gdzie patrzy kamera
		local patrz = kamera.CFrame.LookVector
		local poziom = Vector3.new(patrz.X, 0, patrz.Z)
		if poziom.Magnitude > 0.01 then
			local wprzod = ruch:Dot(poziom.Unit)
			ruch += Vector3.new(0, patrz.Y * wprzod, 0)
		end
	end
	if UIS:IsKeyDown(Enum.KeyCode.Space) then
		ruch += Vector3.yAxis
	end
	if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then
		ruch -= Vector3.yAxis
	end
	hrp.AssemblyLinearVelocity = ruch.Magnitude > 0 and ruch.Unit * PREDKOSC_NOCLIP or Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
end)
y += 40

-- mgła (tylko u tego gracza, skrypt Fog); przycisk zajmuje lewą połowę wiersza
local fog = przycisk(panel, "", y)
fog.Size = UDim2.new(0.5, -12, 0, 32)
local function showFog()
	local on = workspace:GetAttribute("Fog") == true
	fog.Text = "FOG: " .. (on and "ON" or "OFF")
	fog.BackgroundColor3 = on and WL or WYL
end
workspace:GetAttributeChangedSignal("Fog"):Connect(showFog)
showFog()
fog.MouseButton1Click:Connect(function()
	workspace:SetAttribute("Fog", workspace:GetAttribute("Fog") ~= true)
end)
-- prawa połowa wiersza (lewa jest dla FOG): hitboxy mobów i ich ataków, rysuje je AdminHitboxes
local hitboxes = przycisk(panel, "HITBOXES", y)
hitboxes.Size = UDim2.new(0.5, -12, 0, 32)
hitboxes.Position = UDim2.new(0.5, 4, 0, y)
local function showHitboxes()
	hitboxes.BackgroundColor3 = gracz:GetAttribute("Admin_Hitboxes") and WL or WYL
end
gracz:GetAttributeChangedSignal("Admin_Hitboxes"):Connect(showHitboxes)
showHitboxes()
hitboxes.MouseButton1Click:Connect(function()
	admin:FireServer("przelacz", "Hitboxes")
end)
y += 40

-- limit mobów: wpisz liczbę 1-500 i Enter
local wiersz = Instance.new("Frame")
wiersz.Size = UDim2.new(1, -16, 0, 32)
wiersz.Position = UDim2.fromOffset(8, y)
wiersz.BackgroundTransparency = 1
wiersz.Parent = panel
local etykieta = Instance.new("TextLabel")
etykieta.Size = UDim2.new(1, -96, 1, 0)
etykieta.BackgroundTransparency = 1
etykieta.FontFace = Piksele.CZCIONKA
etykieta.TextSize = 16
etykieta.TextColor3 = Color3.new(1, 1, 1)
etykieta.TextXAlignment = Enum.TextXAlignment.Left
etykieta.Text = "MOB LIMIT"
etykieta.Parent = wiersz
local pole = Instance.new("TextBox")
pole.AnchorPoint = Vector2.new(1, 0)
pole.Size = UDim2.new(0, 88, 1, 0)
pole.Position = UDim2.fromScale(1, 0)
pole.BorderSizePixel = 0
pole.BackgroundColor3 = Piksele.CIEMNY
pole.FontFace = Piksele.CZCIONKA
pole.TextSize = 16
pole.TextColor3 = Color3.fromRGB(255, 220, 90)
pole.ClearTextOnFocus = true
pole.Parent = wiersz
Piksele.obrys(pole, Color3.fromRGB(90, 96, 150), PX)
local function pokazLimit()
	pole.Text = tostring(workspace:GetAttribute("Admin_MaxMobow") or 250)
end
workspace:GetAttributeChangedSignal("Admin_MaxMobow"):Connect(pokazLimit)
pokazLimit()
pole.FocusLost:Connect(function()
	local n = tonumber(pole.Text)
	if n then
		admin:FireServer("limit", math.clamp(math.floor(n), 1, 500))
	end
	pokazLimit()
end)
y += 40

-- dwa przyciski w jednym wierszu (wyższy panel nie zmieściłby się na ekranie)
local function pair(left, leftClick, right, rightClick)
	local a, b = przycisk(panel, left, y), przycisk(panel, right, y)
	a.Size, b.Size = UDim2.new(0.5, -12, 0, 32), UDim2.new(0.5, -12, 0, 32)
	b.Position = UDim2.new(0.5, 4, 0, y)
	a.MouseButton1Click:Connect(leftClick)
	b.MouseButton1Click:Connect(rightClick)
	y += 40
end
pair("+1 LEVEL", function()
	admin:FireServer("level", 1)
end, "+5 LEVELS", function()
	admin:FireServer("level", 5)
end)
pair("+1000 GOLD", function()
	admin:FireServer("zloto", 1000)
end, "+5 MIN TIME", function()
	admin:FireServer("czas", 300)
end)
przycisk(panel, "SPAWN CHEST", y).MouseButton1Click:Connect(function()
	admin:FireServer("skrzynka")
end)
y += 40
przycisk(panel, "KILL ALL MOBS", y).MouseButton1Click:Connect(function()
	admin:FireServer("wyczysc")
end)

-- druga kolumna: moby obok gracza (po jednym albo po 10); limity sprawdza serwer
local MOBS = {
	{ "Kulak", "SLIME" },
	{ "Szkielet", "SKELETON" },
	{ "Mumia", "MUMMY" },
	{ "Spider", "SPIDER" },
	{ "Ghost", "GHOST" },
	{ "Grabber", "GRABBER" },
	{ "Hermit", "HERMIT" },
	{ "Wojownik", "WARRIOR" },
	{ "Golem", "GOLEM" },
	{ "BoneKing", "BONE KING" },
}
local mobPanel = Instance.new("Frame")
mobPanel.AnchorPoint = Vector2.new(0, 1)
mobPanel.Size = UDim2.fromOffset(240, 8 + (#MOBS + 1) * 40)
mobPanel.Position = UDim2.new(1, 12, 1, 0)
mobPanel.BorderSizePixel = 0
mobPanel.BackgroundColor3 = Piksele.PANEL
mobPanel.Parent = panel
Piksele.obrys(mobPanel, Piksele.CIEMNY, PX)
local mobTitle = etykieta:Clone()
mobTitle.Size = UDim2.new(1, -16, 0, 32)
mobTitle.Position = UDim2.fromOffset(8, 8)
mobTitle.Text = "SPAWN MOB"
mobTitle.Parent = mobPanel
for i, mob in MOBS do
	local one = przycisk(mobPanel, mob[2], 8 + i * 40)
	one.Size = UDim2.new(1, -80, 0, 32)
	one.MouseButton1Click:Connect(function()
		admin:FireServer("mob", mob[1], 1)
	end)
	local ten = przycisk(mobPanel, "X10", 8 + i * 40)
	ten.Size = UDim2.fromOffset(56, 32)
	ten.Position = UDim2.new(1, -64, 0, 8 + i * 40)
	ten.MouseButton1Click:Connect(function()
		admin:FireServer("mob", mob[1], 10)
	end)
end
