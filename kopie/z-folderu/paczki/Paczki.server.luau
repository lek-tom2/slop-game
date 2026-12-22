-- ServerScriptService.Paczki: piedestał, odradzająca się paczka kart, kolekcja gracza
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local Karty = require(RS:WaitForChild("Karty"))
local zdarzenie = RS:WaitForChild("NowaKarta")
local piedestal = workspace:WaitForChild("Piedestal")
local miejsce = piedestal:WaitForChild("MiejscePaczki")

local CZAS_ODRODZENIA = 4

Players.PlayerAdded:Connect(function(gracz)
	local f = Instance.new("Folder")
	f.Name = "Kolekcja"
	f.Parent = gracz
end)

local function dodajKarte(gracz, karta)
	local f = gracz:FindFirstChild("Kolekcja")
	if not f then
		return 0
	end
	local v = f:FindFirstChild(karta.id)
	if not v then
		v = Instance.new("IntValue")
		v.Name = karta.id
		v.Parent = f
	end
	v.Value += 1
	return v.Value
end

local TweenService = game:GetService("TweenService")

-- grafika paczki w stylu "Prism" (jak ekspozycja Tomka obok piedestału)
local function grafika(p, strona)
	local dark = Color3.fromRGB(25, 28, 53)
	local accent = Color3.fromRGB(255, 197, 91)
	local white = Color3.fromRGB(241, 247, 255)
	local gui = Instance.new("SurfaceGui")
	gui.Face = strona
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(320, 460)
	gui.LightInfluence = 0
	gui.Parent = p
	local function box(x, y, w, h, col, rot)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(w, h)
		f.BackgroundColor3 = col
		f.BorderSizePixel = 0
		f.Rotation = rot or 0
		f.Parent = gui
		return f
	end
	local function label(y, h, txt, col, sz)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromOffset(10, y)
		l.Size = UDim2.fromOffset(300, h)
		l.Text = txt
		l.TextColor3 = col
		l.TextSize = sz
		l.Font = Enum.Font.Arcade
		l.Parent = gui
	end
	local bg = box(160, 230, 316, 456, dark)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.fromRGB(48, 42, 87), Color3.fromRGB(15, 21, 42))
	g.Rotation = 65
	g.Parent = bg
	for i = 0, 7 do
		box(160, 120 + i * 29, 245, 2, accent, -20).BackgroundTransparency = 0.84
	end
	local s = Instance.new("UIStroke")
	s.Color = accent
	s.Thickness = 4
	s.LineJoinMode = Enum.LineJoinMode.Miter
	s.Parent = bg
	label(13, 28, "PRISM  /  PACK", accent, 17)
	box(160, 52, 254, 2, accent)
	box(160, 216, 130, 130, accent, 45)
	box(160, 216, 115, 115, dark, 45)
	local core = box(160, 216, 79, 79, accent, 45)
	local cg = Instance.new("UIGradient")
	cg.Color = ColorSequence.new(white, accent)
	cg.Rotation = 90
	cg.Parent = core
	box(160, 216, 35, 35, white, 45)
	label(309, 44, "CARD PACK", white, 29)
	label(355, 28, "ANIME CARDS", accent, 16)
	box(160, 397, 254, 2, accent)
	label(404, 32, "COLLECTION - SEALED", white, 13)
end

local function poziomRzadkosci(nazwa)
	for i, r in Karty.Rzadkosci do
		if r.nazwa == nazwa then
			return i
		end
	end
	return 1
end

local function emiter(rodzic, kolor, props)
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(kolor)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new(0.35, 0)
	e.Transparency = NumberSequence.new(0, 1)
	e.Speed = NumberRange.new(1, 2)
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	for k, v in props or {} do
		e[k] = v
	end
	e.Parent = rodzic
	return e
end

local function fala(pozycja, kolor, rozmiar)
	local r = Instance.new("Part")
	r.Anchored = true
	r.CanCollide = false
	r.CanQuery = false
	r.CanTouch = false
	r.Shape = Enum.PartType.Cylinder
	r.Material = Enum.Material.Neon
	r.Color = kolor
	r.Size = Vector3.new(0.2, 1, 1)
	r.CFrame = CFrame.new(pozycja) * CFrame.Angles(0, 0, math.rad(90))
	r.Parent = workspace
	TweenService:Create(r, TweenInfo.new(0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.05, rozmiar, rozmiar),
		Transparency = 1,
	}):Play()
	task.delay(0.8, function()
		r:Destroy()
	end)
end

local function slupSwiatla(pozycja, kolor)
	local s = Instance.new("Part")
	s.Anchored = true
	s.CanCollide = false
	s.CanQuery = false
	s.CanTouch = false
	s.Shape = Enum.PartType.Cylinder
	s.Material = Enum.Material.Neon
	s.Color = kolor
	s.Transparency = 0.2
	s.Size = Vector3.new(120, 0.5, 0.5)
	s.CFrame = CFrame.new(pozycja + Vector3.new(0, 60, 0)) * CFrame.Angles(0, 0, math.rad(90))
	s.Parent = workspace
	TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(120, 4, 4),
	}):Play()
	task.delay(0.6, function()
		local t = TweenService:Create(s, TweenInfo.new(1.2), { Size = Vector3.new(120, 0.1, 0.1), Transparency = 1 })
		t:Play()
		t.Completed:Wait()
		s:Destroy()
	end)
end

local ZLOTY = Color3.fromRGB(255, 197, 91)

local function nowaPaczka()
	local p = Instance.new("Part")
	p.Name = "Paczka"
	p.Anchored = true
	p.CanCollide = false
	p.Size = Vector3.new(1.5, 2.15, 0.25)
	p.Color = Color3.fromRGB(71, 76, 112)
	p.Material = Enum.Material.SmoothPlastic
	p.CFrame = miejsce.CFrame
	p.Parent = piedestal
	grafika(p, Enum.NormalId.Front)
	grafika(p, Enum.NormalId.Back)

	-- poświata: obrys, światło i iskry dookoła
	local obrys = Instance.new("Highlight")
	obrys.FillTransparency = 1
	obrys.OutlineColor = ZLOTY
	obrys.OutlineTransparency = 0.2
	obrys.DepthMode = Enum.HighlightDepthMode.Occluded
	obrys.Parent = p
	local swiatlo = Instance.new("PointLight")
	swiatlo.Color = ZLOTY
	swiatlo.Brightness = 2
	swiatlo.Range = 10
	swiatlo.Parent = p
	local aura = emiter(p, ZLOTY, { Rate = 12, Speed = NumberRange.new(0.5, 1.2), Size = NumberSequence.new(0.2, 0) })
	-- pojawienie się: paczka wyrasta z zera
	local docelowy = p.Size
	p.Size = docelowy * 0.05
	TweenService:Create(p, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = docelowy }):Play()
	fala(miejsce.Position - Vector3.new(0, 2, 0), ZLOTY, 7)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = "Card pack"
	prompt.Style = Enum.ProximityPromptStyle.Custom -- wygląd: StarterPlayerScripts.PikselPrompt
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = p

	local otwierana = false
	task.spawn(function()
		local kat = 0
		while p.Parent and not otwierana do
			kat += 3
			p.CFrame = miejsce.CFrame * CFrame.new(0, math.sin(kat / 30) * 0.3, 0) * CFrame.Angles(0, math.rad(kat), 0)
			task.wait(1 / 30)
		end
	end)

	prompt.Triggered:Connect(function(gracz)
		if otwierana or not p.Parent then
			return
		end
		otwierana = true
		prompt.Enabled = false

		-- wynik znany od razu, żeby efekty miały kolor rzadkości
		local karta = Karty.losuj()
		local kolor = Karty.kolorRzadkosci(karta.rzadkosc)
		local poziom = poziomRzadkosci(karta.rzadkosc)

		-- 1) ładowanie: coraz mocniejsze trzęsienie, światło i iskry zmieniają kolor
		obrys.OutlineColor = kolor
		swiatlo.Color = kolor
		aura.Color = ColorSequence.new(kolor)
		aura.Rate = 40 + poziom * 20
		aura.Speed = NumberRange.new(2, 5)
		local baza = p.CFrame
		local czas = 0.6 + poziom * 0.2
		local t0 = os.clock()
		while os.clock() - t0 < czas do
			local k = (os.clock() - t0) / czas
			local sila = 4 + k * 22
			p.CFrame = baza
				* CFrame.new(0, k * 1.2, 0)
				* CFrame.Angles(math.rad(math.random(-10, 10) * k), math.rad(k * 720), math.rad((math.random() - 0.5) * sila))
			swiatlo.Brightness = 2 + k * 10
			swiatlo.Range = 10 + k * 14
			task.wait(1 / 30)
		end

		-- 2) eksplozja
		local srodek = p.Position
		p.Transparency = 1
		obrys:Destroy()
		for _, sg in p:GetChildren() do
			if sg:IsA("SurfaceGui") then
				sg.Enabled = false
			end
		end
		aura.Rate = 0
		local wybuch = emiter(p, kolor, {
			Speed = NumberRange.new(12, 26),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) }),
			Lifetime = NumberRange.new(0.5, 1.1),
			Drag = 4,
		})
		wybuch:Emit(60 + poziom * 30)
		local zlote = emiter(p, ZLOTY, {
			Speed = NumberRange.new(6, 14),
			Size = NumberSequence.new(0.25, 0),
			Lifetime = NumberRange.new(1, 2),
			Acceleration = Vector3.new(0, -12, 0),
		})
		zlote:Emit(40)
		fala(srodek, kolor, 14 + poziom * 4)
		task.delay(0.12, fala, srodek, Color3.new(1, 1, 1), 10 + poziom * 3)
		if poziom >= 4 then
			slupSwiatla(srodek, kolor)
		end
		TweenService:Create(swiatlo, TweenInfo.new(1), { Brightness = 0 }):Play()

		local ile = dodajKarte(gracz, karta)
		zdarzenie:FireClient(gracz, karta.id, ile)

		task.delay(2.5, function()
			p:Destroy()
		end)
		task.delay(CZAS_ODRODZENIA, nowaPaczka)
	end)
end

nowaPaczka()
