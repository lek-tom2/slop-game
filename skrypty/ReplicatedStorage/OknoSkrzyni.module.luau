-- ReplicatedStorage.OknoSkrzyni: okno otwierania skrzynki (emotki z RS.ItemIcons zamiast grafik przedmiotów).
-- pokaz(rodzic, dane, opcje) buduje okno w ScreenGui i gra animację (czasy od kliknięcia OPEN):
--   1) czekanie: skrzynia w oknie podskakuje i trzęsie się, iskierki, przycisk OPEN, dźwięk powtarzany z przerwą
--   2) 0,00 s trzęsienie, coraz mocniejsze, spod wieka bije światło w kolorze Common
--   3) pierwsze uderzenie dźwięku, wybuch: wieko odlatuje, robi obrót i ląduje otwarte
--   4) z każdym uderzeniem kolejna rzadkość, od Common do wylosowanej: snopy w jej kolorze, a nad skrzynią
--      przeskakują przedmioty; poprzedni przedmiot rozpada się na piksele
--   5) w wylosowanej rzadkości przeskakiwanie zwalnia i na ostatniej nucie staje na wylosowanym przedmiocie
--   6) odsłona: błysk, promienie, gwiazda, nazwa i opis pisane po literze, DROP / TAKE; dźwięk w pętli
-- Czasy pochodzą z dźwięków otwierania (TIMES): każda rzadkość ma swój, a zegar animacji pilnuje pozycji w dźwięku.
-- Kliknięcie albo dotknięcie w trakcie 2-5 (i ster.skip()) od razu przechodzi do 6.
-- Wygląd 8-bitowy: ramki, czcionka i cząstki z pikseli (RS.Piksele); sama skrzynia to model 3D (tak chce Tomek).
--
-- dane: { nazwa, rzadkosc, opis, kolor, poziom = 1..4, kolory = { kolory wszystkich rzadkości }, ikona = "" }
--   ikona: "" = emotka (beta); "rbxassetid://..." = obrazek wylosowanego przedmiotu.
-- opcje: { wybor = function("zabierz" | "wyrzuc") end, closed = function() end (okno zniknęło),
--   autoOtworz = sekundy (tylko do testów) }
-- Zwraca sterowanie: { tempo = 1 (0 zatrzymuje animację, np. do zrzutów), zamknij = function() end,
--   skip = function() end (od razu pokazuje przedmiot) }
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local RS = game:GetService("ReplicatedStorage")
local ModelSkrzyni = require(RS:WaitForChild("ModelSkrzyni"))
local Piksele = require(RS:WaitForChild("Piksele"))
local ItemIcons = require(RS:WaitForChild("ItemIcons"))
local siatka = Piksele.siatka

local M = {}

local SZ, WY, RAMKA = 480, 620, 12 -- okno razem z metalową ramką
local PW, PH = SZ - 2 * RAMKA, WY - 2 * RAMKA -- panel w środku: 456 x 596
local PASEK_H = 92 -- dolny ciemny pasek z przyciskami
local SX = PW / 2
local TEAL = Color3.fromRGB(14, 59, 59)
local ZLOTO = Color3.fromRGB(255, 205, 60)
local BIALY = Color3.new(1, 1, 1)
local CZCIONKA = Piksele.CZCIONKA

local VP_W, VP_H, VP_Y = PW, 460, 392 -- okno 3D ze skrzynią (wysokie, bo wieko odlatuje w górę)
local VP_FOV = math.deg(2 * math.atan(math.tan(math.rad(18)) * VP_H / 250)) -- skrzynia ma ten sam rozmiar co w oknie 250 px z kątem 36
local LIGHT = Color3.fromRGB(255, 245, 225)

-- timing of the animation, in seconds after OPEN; measured in the opening sounds, so change them together
-- tiers: the hits, each starts the next rarity (with the first one the lid flies off)
-- land: the last note, the drawn item stops; reveal: the last low hit, its name shows
local TIMES = {
	{ tiers = { 0.13 }, land = 1.65, reveal = 1.75 }, -- Common
	{ tiers = { 0.165, 0.485 }, land = 1.4, reveal = 1.5 }, -- Rare
	{ tiers = { 0.205, 0.525, 0.845 }, land = 3.84, reveal = 3.94 }, -- Epic
	{ tiers = { 0.28, 0.575, 0.875, 1.19 }, land = 4.21, reveal = 4.48 }, -- Legendary
}
local NOTE_TIME = 0.0936 -- from one note to the next, the items change with the notes
local LID_FLIGHT = 0.6
local FLIGHT_TIME = 0.2 -- item flying out of the chest
local WARNING_TIME = 0.12 -- chest shivering before the next rarity
local SLOW_SWAPS = { 1, 2, 2, 2, 3, 3 } -- last pauses between items, in notes; short sounds use only the final ones
local SLOW_SHARE = 0.75 -- the longest part of the drawn rarity these pauses may take
local BUTTONS_AT = 0.9 -- DROP / TAKE, after the reveal
local BUTTONS_AFTER_SKIP = 0.45
local SKIP_GUARD = 0.25 -- a double click on OPEN does not skip
local LOOP_FADE = 0.5 -- the looped sound grows while the opening sound fades out
local WAIT_REPEAT = 4.36 -- the sound of the closed chest starts again after this time: 3.16 s of sound, then a pause
local WAIT_FADE = 0.15 -- it goes quiet after OPEN
local CLOSE_FADE = 0.05 -- all sounds of the window stop after DROP / TAKE, this short fade only prevents a crackle

local UNIT = PW / 200 -- 1 pixel of the preview animation
local ITEM_POS = Vector2.new(SX, 262)
local ITEM_SIZE = 76
local REVEAL_SCALE = 1.2
local BEAM_BLOCKS, BEAM_LENGTH, BEAM_WIDTH = 7, 520, 46
local RING_SQUARES = 28
local MAX_PARTICLES = 200
local SILVER = Color3.fromRGB(205, 215, 235)
local TIER_NAMES = { "COMMON", "RARE", "EPIC", "LEGENDARY" }
-- beams of each rarity: { angle in degrees, brightness }
local FANS = {
	{ { 0, 1 }, { -18, 0.3 }, { 18, 0.3 } },
	{ { 0, 1 }, { -13, 0.6 }, { 13, 0.6 } },
	{ { 0, 1 }, { -16.5, 0.7 }, { 16.5, 0.7 }, { -33, 0.6 }, { 33, 0.6 } },
	{ { 0, 1 }, { -16, 0.8 }, { 16, 0.8 }, { -32, 0.7 }, { 32, 0.7 }, { -48, 0.6 }, { 48, 0.6 }, { -64, 0.6 }, { 64, 0.6 } },
}

-- DŹWIĘKI: wpisz ID ("rbxassetid://123" albo sam numer). Puste = cisza.
-- glosnosc: 0..1 (domyślnie 0.5); region: { od, do } w sekundach, gdy dźwięk jest fragmentem dłuższego pliku
local CHEST_SOUNDS = "132163163847741" -- one upload with five sounds, silence between them
M.DZWIEKI = {
	beforeOpen = { id = CHEST_SOUNDS, region = { 0.25, 3.41 }, glosnosc = 0.35 }, -- od pojawienia się okna do OPEN, co WAIT_REPEAT sekund
	-- otwieranie od OPEN do wybrzmienia, osobne dla każdej rzadkości (czasy: TIMES)
	open1 = { id = CHEST_SOUNDS, region = { 4, 6.26 }, glosnosc = 0.35 }, -- Common
	open2 = { id = CHEST_SOUNDS, region = { 7, 8.95 }, glosnosc = 0.35 }, -- Rare
	open3 = { id = CHEST_SOUNDS, region = { 9.5, 13.75 }, glosnosc = 0.35 }, -- Epic
	open4 = { id = CHEST_SOUNDS, region = { 14.5, 19.48 }, glosnosc = 0.35 }, -- Legendary
	itemLoop = { id = "140658161366923", glosnosc = 0.12 }, -- w pętli, dopóki widać przedmiot, 1 s
	choice = { id = "122727148845711", region = { 0, 0.095 }, glosnosc = 0.35 }, -- DROP / TAKE: samo kliknięcie, dalej w pliku jest muzyka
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
local function newSound(d)
	local id = tostring(d.id)
	if not id:find("^rbxassetid://") then
		id = "rbxassetid://" .. id
	end
	local snd = Instance.new("Sound")
	snd.SoundId = id
	snd.Volume = d.glosnosc or 0.5
	if d.region then
		snd.PlaybackRegionsEnabled = true
		snd.PlaybackRegion = NumberRange.new(d.region[1], d.region[2])
		snd.LoopRegion = snd.PlaybackRegion
		snd.TimePosition = d.region[1] -- without this a sound that is still loading starts from the beginning of the file
	end
	return snd
end
-- loads all sounds up front (yields), so that they start together with the window and the animation;
-- one Sound of each file stays in the game, otherwise every new one would load again and start about 0.4 s late
local keptSounds = {}
function M.preload()
	local sounds = {}
	for _, d in DZWIEKI do
		if d.id and d.id ~= "" and not keptSounds[d.id] then
			local snd = newSound(d)
			snd.Name = "ChestSound"
			snd.Parent = SoundService
			keptSounds[d.id] = snd
			table.insert(sounds, snd)
		end
	end
	ContentProvider:PreloadAsync(sounds)
end
local function graj(nazwa, rodzic)
	rodzic = rodzic or rodzicDzwiekow
	local d = DZWIEKI[nazwa]
	if not d or not d.id or d.id == "" or not rodzic or not rodzic.Parent then
		return nil
	end
	local snd = newSound(d)
	snd.Parent = rodzic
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
	-- covers everything while the chest is opening: a click or a tap anywhere skips to the item
	local skipArea = Instance.new("TextButton")
	skipArea.Size = UDim2.fromScale(1, 1)
	skipArea.BackgroundTransparency = 1
	skipArea.AutoButtonColor = false
	skipArea.Text = ""
	skipArea.Visible = false
	skipArea.ZIndex = 100
	skipArea.Parent = calosc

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

	-- rays behind the item, only during the reveal
	local rays = {}
	for i = 0, 11 do
		local long = i % 2 == 0
		local r = ramka(panel, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(ITEM_POS.X, ITEM_POS.Y),
			Size = UDim2.fromOffset(long and 1100 or 760, long and 46 or 24),
			BackgroundColor3 = kolor,
			Visible = false,
			ZIndex = 53,
		})
		gradient(r, { { 0, 1 }, { 0.3, 0.9 }, { 0.5, 0.4 }, { 0.7, 0.9 }, { 1, 1 } }, 0)
		table.insert(rays, { frame = r, angle = i * 15 })
	end

	-- skrzynia: nasz model w oknie 3D
	local vp = Instance.new("ViewportFrame")
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.Position = UDim2.fromOffset(SX, VP_Y)
	vp.Size = UDim2.fromOffset(VP_W, VP_H)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(150, 150, 150)
	vp.LightColor = LIGHT
	vp.LightDirection = Vector3.new(-0.6, -1, 0.7)
	vp.ZIndex = 54
	vp.Parent = panel
	local kam = Instance.new("Camera")
	kam.FieldOfView = VP_FOV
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
	-- punkt skrzyni w pikselach panelu
	local function naEkran(punkt)
		local w = kam.CFrame:PointToObjectSpace(punkt)
		local f = math.tan(math.rad(VP_FOV / 2))
		local x = (w.X / -w.Z) / (f * VP_W / VP_H)
		local y = (w.Y / -w.Z) / f
		return Vector2.new(SX - VP_W / 2 + (1 + x) * VP_W / 2, VP_Y - VP_H / 2 + (1 - y) * VP_H / 2)
	end
	local usta = naEkran(Vector3.new(0, H, 0)) -- środek wylotu skrzyni, stąd biją snopy
	local neon -- glowing inside of the chest, appears after OPEN

	-- light beams: each is a stack of blocks, narrow and bright at the mouth, wide and faint at the end.
	-- The frame is centred on the mouth (rotation turns around the centre), only its upper half is filled.
	local beams = {}
	for i = 1, 9 do
		local b = ramka(panel, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(usta.X, usta.Y),
			Size = UDim2.new(),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 55,
		})
		local blocks = {}
		for j = 1, BEAM_BLOCKS do
			blocks[j] = ramka(b, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 0.5 - (j - 1) / BEAM_BLOCKS / 2),
				Size = UDim2.fromScale(0.3 + 0.7 * (j - 1) / (BEAM_BLOCKS - 1), 0.5 / BEAM_BLOCKS),
				BackgroundColor3 = kolor,
			})
		end
		beams[i] = { frame = b, blocks = blocks }
	end
	local wylot = ramka(panel, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(usta.X, usta.Y),
		Size = UDim2.new(),
		BackgroundColor3 = kolor,
		BackgroundTransparency = 0.35,
		ZIndex = 55,
	})
	gradient(wylot, { { 0, 1 }, { 0.5, 0 }, { 1, 1 } }, 0)

	-- twelve-pointed star behind the item, only during the reveal
	local star = ramka(panel, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(ITEM_POS.X, ITEM_POS.Y),
		Size = UDim2.fromOffset(200, 200),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 56,
	})
	local starScale = Instance.new("UIScale")
	starScale.Parent = star
	for i = 0, 11 do
		local long = i % 2 == 0
		local spike = ramka(star, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(16, long and 184 or 140),
			BackgroundTransparency = 1,
			Rotation = i * 30,
		})
		for j, width in { 1, 0.5, 0.25 } do
			ramka(spike, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 0.2 - (j - 1) * 0.0667 + 0.0667),
				Size = UDim2.fromScale(width, 0.07),
				BackgroundColor3 = kolor:Lerp(BIALY, 0.25),
			})
		end
	end

	-- the item: silhouette in the rarity colour, the emoji (or picture), white silhouette for flashes
	local item = ramka(panel, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(ITEM_SIZE, ITEM_SIZE),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 57,
	})
	local itemScale = Instance.new("UIScale")
	itemScale.Parent = item
	local function silhouetteLayer(z)
		return { holder = ramka(item, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = z }), frames = {} }
	end
	local outline, whiteout = silhouetteLayer(1), silhouetteLayer(3)
	whiteout.holder.Visible = false
	local emojiLabel = Instance.new("TextLabel")
	emojiLabel.BackgroundTransparency = 1
	emojiLabel.FontFace = CZCIONKA
	emojiLabel.TextColor3 = BIALY
	emojiLabel.TextSize = math.round(ITEM_SIZE * ItemIcons.TEXT_SIZE)
	emojiLabel.Size = UDim2.fromScale(1, 1)
	emojiLabel.ZIndex = 2
	emojiLabel.Parent = item
	local picture
	if dane.ikona and dane.ikona ~= "" then
		picture = Instance.new("ImageLabel")
		picture.BackgroundTransparency = 1
		picture.Image = dane.ikona
		picture.ResampleMode = Enum.ResamplerMode.Pixelated
		picture.Size = UDim2.fromScale(1, 1)
		picture.Visible = false
		picture.ZIndex = 2
		picture.Parent = item
	end
	local function drawSilhouette(layer, rects, color)
		for i, r in rects do
			local f = layer.frames[i]
			if not f then
				f = ramka(layer.holder, {})
				layer.frames[i] = f
			end
			-- a little overlap, so no gaps show between the rectangles
			f.Position = UDim2.fromScale(r[1] / ItemIcons.GRID, r[2] / ItemIcons.GRID)
			f.Size = UDim2.fromScale((r[3] + 0.1) / ItemIcons.GRID, (r[4] + 0.1) / ItemIcons.GRID)
			f.BackgroundColor3 = color
			f.Visible = true
		end
		for i = #rects + 1, #layer.frames do
			layer.frames[i].Visible = false
		end
	end
	local shownEmoji
	local function showEmoji(emoji, color)
		shownEmoji = emoji
		emojiLabel.Text = emoji
		drawSilhouette(outline, ItemIcons.silhouette(emoji), color)
	end

	-- cząstki (nad wszystkim oprócz napisów i paska)
	local warstwaCzastek = ramka(panel, {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 58,
	})

	-- expanding pixel rings (two are enough: they last at most 0.35 s)
	local rings = {}
	for i = 1, 2 do
		local ring = { squares = {}, age = 1, life = 0 }
		for j = 1, RING_SQUARES do
			ring.squares[j] = ramka(warstwaCzastek, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = BIALY,
				Visible = false,
			})
		end
		rings[i] = ring
	end
	local nextRing = 1
	local function startRing(pos, from, to, grow, life)
		local ring = rings[nextRing]
		nextRing = nextRing % #rings + 1
		ring.pos, ring.from, ring.to, ring.grow, ring.life, ring.age = pos, from * UNIT, to * UNIT, grow, life, 0
	end
	local function updateRings(dt)
		for _, ring in rings do
			if ring.age < ring.life then
				ring.age += dt
				local on = ring.age < ring.life
				local q = klamra(ring.age / ring.grow)
				local radius = ring.from + (ring.to - ring.from) * outCubic(q)
				local size = math.max(4, siatka(14 * (1 - ring.age / ring.life), 4))
				for j, s in ring.squares do
					local a = j / RING_SQUARES * math.pi * 2
					s.Visible = on
					s.Size = UDim2.fromOffset(size, size)
					s.Position = UDim2.fromOffset(siatka(ring.pos.X + math.cos(a) * radius, 4), siatka(ring.pos.Y + math.sin(a) * radius, 4))
				end
			end
		end
	end

	-- small sparkles circling the revealed item
	local orbiters = {}
	for i = 1, 6 do
		orbiters[i] = ramka(warstwaCzastek, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = i % 2 == 0 and BIALY or kolor:Lerp(BIALY, 0.4),
			Visible = false,
		})
	end

	-- napisy u góry
	local lRzadkosc = napis(panel, string.upper(dane.rzadkosc or ""), 18, 40, 40, kolor, 60)
	local lNazwa = napis(panel, dane.nazwa or "", 66, 32, 32, BIALY, 60)
	local lOpis = napis(panel, dane.opis or "", 104, 44, 22, Color3.fromRGB(190, 230, 225), 60)
	lRzadkosc.Visible, lNazwa.Visible, lOpis.Visible = false, false, false
	-- small rarity name above the item while it is rolling
	local tierLabel = napis(panel, "", ITEM_POS.Y - 74, 18, 18, kolor, 60)
	tierLabel.Visible = false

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
	-- frames are reused: a finished particle goes back to `spare` instead of being destroyed
	local czastki, spare = {}, {}
	local skipping = false -- the skipped events change the state, but show no effects
	local function czastka(c)
		if skipping or #czastki >= MAX_PARTICLES then
			return
		end
		local g = table.remove(spare) or ramka(warstwaCzastek, { AnchorPoint = Vector2.new(0.5, 0.5) })
		g.Size = UDim2.fromOffset(c.w, c.h)
		g.BackgroundColor3 = c.kolor
		g.Position = UDim2.fromOffset(c.x, c.y)
		g.Visible = true
		c.g, c.zycie = g, 0
		c.vx, c.vy = c.vx or 0, c.vy or 0
		c.grav, c.opor = c.grav or 0, c.opor or 0
		table.insert(czastki, c)
	end
	local function los(a, b)
		return a + math.random() * (b - a)
	end
	local function iskra(x, y, k, rozm)
		czastka({
			x = x, y = y, vx = los(-15, 15), vy = los(-40, -10), w = rozm or 6, h = rozm or 6, kolor = k or BIALY,
			max = los(0.5, 0.9), migotanie = true,
		})
	end
	-- coin or silver crystal floating slowly up out of the chest
	local function floater()
		czastka({
			x = usta.X + los(-75, 75), y = usta.Y - los(0, 20), vx = los(-22, 22), vy = los(-75, -40), w = 10, h = 12,
			kolor = math.random() < 0.65 and ZLOTO or SILVER, max = los(1.3, 2.1), obrot = los(5, 9),
		})
	end
	-- burst in all directions
	local function burst(pos, count, color, slow, fast, grav)
		for _ = 1, count do
			local a, v = los(0, math.pi * 2), los(slow, fast)
			local s = los(5, 11)
			czastka({
				x = pos.X, y = pos.Y, vx = math.cos(a) * v, vy = math.sin(a) * v, grav = grav, opor = 2, w = s, h = s,
				kolor = math.random() < 0.6 and color or BIALY, max = los(0.4, 0.9),
			})
		end
	end
	-- thin vertical streak flying up
	local function streak(x, y, color)
		czastka({ x = x, y = y, vy = -los(280, 620), opor = 0.8, w = 4, h = los(16, 44), kolor = color, max = los(0.35, 0.7) })
	end
	local function aktualizujCzastki(dt)
		for i = #czastki, 1, -1 do
			local c = czastki[i]
			c.zycie += dt
			local k = c.zycie / c.max
			if k >= 1 then
				c.g.Visible = false
				table.insert(spare, c.g)
				czastki[i] = czastki[#czastki]
				czastki[#czastki] = nil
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
			if c.obrot then -- moneta obraca się (zwęża w poziomie)
				w = w * math.max(0.15, math.abs(math.cos(c.zycie * c.obrot)))
			end
			if c.migotanie then
				local s = math.sin(math.pi * k)
				w, h = w * s, h * s
			end
			g.Size = UDim2.fromOffset(math.max(4, siatka(w, 4)), math.max(4, siatka(h, 4)))
			-- pod koniec życia mruga zamiast płynnie zanikać
			g.Visible = k <= 0.7 or math.floor(c.zycie * 20) % 2 == 1
		end
	end

	---------------------------------------------------------------- stan animacji
	local faza, t, tFazy = "wejscie", 0, 0
	local wybrano = false
	local polaczenie
	local doIskry, toFloater, toStreak = 0, 0, 0

	local function tierColor(level)
		return kolory[level] or kolor
	end
	local tierStarts, landTime, revealTime = TIMES[poziom].tiers, TIMES[poziom].land, TIMES[poziom].reveal
	local burstTime = tierStarts[1]
	-- drawn rarity: fast changes until slowFrom, then the pauses from SLOW_SWAPS that fit, the longest at the end
	local rollTime = landTime - tierStarts[poziom]
	local slowFrom, firstSlow = rollTime, #SLOW_SWAPS + 1
	while firstSlow > 1 and rollTime - slowFrom + SLOW_SWAPS[firstSlow - 1] * NOTE_TIME <= rollTime * SLOW_SHARE do
		firstSlow -= 1
		slowFrom -= SLOW_SWAPS[firstSlow] * NOTE_TIME
	end
	local waitSound, openSound, loopSound
	local waitAgain = 0 -- when the sound of the closed chest starts again
	local openRegion = DZWIEKI["open" .. poziom].region
	local openSoundStart = openRegion and openRegion[1] or 0 -- place of the opening sound in its file
	local skipped = false

	local flash = { time = -10, peak = 0, length = 1 }
	local shake = { time = -10, power = 0, length = 1 }
	local function startFlash(peak, length)
		flash.time, flash.peak, flash.length = t, peak, length
	end
	local function startShake(power, length)
		shake.time, shake.power, shake.length = t, power, length
	end

	local tier, tierTime = 0, 0 -- current rarity level and the moment it started
	local swapTime, slowSwap = -10, false -- last item change
	local landed = false
	local hopTime = -10

	local function setNeon(color)
		neon.Color = color
		wylot.BackgroundColor3 = color
	end

	-- lays out the fan of a rarity level; its length is then animated by setBeams
	local activeBeams = 0
	local function layBeams(fan, color)
		activeBeams = #fan
		for i, b in beams do
			local spec = fan[i]
			b.frame.Visible = false
			if spec then
				b.frame.Rotation = spec[1]
				for j, block in b.blocks do
					local fade = (j - 1) / (BEAM_BLOCKS - 1)
					block.BackgroundColor3 = color:Lerp(BIALY, 0.25 * (1 - fade))
					block.BackgroundTransparency = 1 - spec[2] * (0.62 - 0.44 * fade)
				end
			end
		end
	end
	local function setBeams(length, width)
		for i = 1, activeBeams do
			beams[i].frame.Visible = length > 1 and width > 1
			beams[i].frame.Size = UDim2.fromOffset(width, length * 2)
		end
	end

	---------------------------------------------------------------- zdarzenia po OPEN
	local events = {} -- { time after OPEN, function, order }, sorted by time
	local function at(time, fn)
		table.insert(events, { time, fn, #events })
	end

	at(0, function()
		openSound = graj("open" .. poziom)
		neon = ModelSkrzyni.czesc(model, "Part", Vector3.new(ModelSkrzyni.SZER - 0.3, 0.1, D - 0.3), CFrame.new(0, H - 0.03, 0), tierColor(1), Enum.Material.Neon)
		table.insert(czesci, { neon, neon.CFrame, false })
		setNeon(tierColor(1))
		layBeams({ { -14, 0.8 }, { 0, 1 }, { 14, 0.8 } }, tierColor(1))
	end)

	at(burstTime, function()
		startFlash(0.55, 0.3)
		startShake(10, 0.45)
		startRing(usta, 6, 32, 0.25, 0.35)
		burst(usta - Vector2.new(0, 10), 50, tierColor(1), 120, 520, 350)
		for _ = 1, 7 do
			floater()
		end
		layBeams(FANS[1], tierColor(1))
	end)

	local finalEmoji = ItemIcons.forItem(dane.nazwa, poziom)
	local lastPick -- two changes in a row never show the same item
	for level = 1, poziom do
		local start, color = tierStarts[level], tierColor(level)
		at(start, function()
			if level > 1 then -- the previous item falls apart
				local pos = item.Position
				local from = Vector2.new(pos.X.Offset, pos.Y.Offset)
				burst(from, 34, tierColor(level - 1), 60, 330, 500)
				startRing(from, 5, 18, 0.15, 0.2)
				startFlash(0.2, 0.2)
				hopTime = t
			end
			tier, tierTime = level, t
			setNeon(color)
			vp.LightColor = LIGHT:Lerp(color, 0.25)
			layBeams(FANS[level] or FANS[1], color)
			tierLabel.Text = level == poziom and lRzadkosc.Text or TIER_NAMES[level]
			tierLabel.TextColor3 = color
			item.Visible = true
		end)
		-- item changes
		local function swapAt(time, slow)
			at(time, function()
				local pick
				repeat -- the drawn item does not show while the changes slow down
					pick = ItemIcons.random(level, lastPick)
				until not slow or pick ~= finalEmoji
				lastPick = pick
				showEmoji(lastPick, color)
				swapTime, slowSwap = t, slow
			end)
		end
		local fast = level == poziom and slowFrom or tierStarts[level + 1] - start
		swapAt(start, false)
		for i = 1, math.round(fast / NOTE_TIME) - 1 do -- counted from the end, so that they fall on the notes
			swapAt(start + fast - i * NOTE_TIME, false)
		end
		if level == poziom then
			local time = start + slowFrom
			for i = firstSlow, #SLOW_SWAPS do -- each picture stays a little longer than the one before
				swapAt(time, true)
				time += SLOW_SWAPS[i] * NOTE_TIME
			end
		end
	end

	at(landTime, function()
		landed = true
		showEmoji(finalEmoji, kolor)
		if picture then
			picture.Visible, emojiLabel.Visible, outline.holder.Visible = true, false, false
		else
			drawSilhouette(whiteout, ItemIcons.silhouette(shownEmoji), BIALY)
			whiteout.holder.Visible = true
		end
		startRing(ITEM_POS, 12, 28, 0.2, 0.22)
		for _ = 1, 14 do
			iskra(ITEM_POS.X + los(-55, 55), ITEM_POS.Y + los(-55, 55), math.random() < 0.5 and kolor or BIALY, los(5, 11))
		end
	end)

	at(revealTime, function()
		faza, tFazy = "odslona", t
		skipArea.Visible = false
		loopSound = graj("itemLoop")
		if loopSound then
			loopSound.Looped = true
			loopSound.Volume = 0
		end
		startFlash(0.4, 0.25)
		startShake(8, 0.4)
		startRing(ITEM_POS, 10, 34, 0.18, 0.28)
		for _ = 1, 40 do
			streak(ITEM_POS.X + los(-85, 85), ITEM_POS.Y + los(-20, 60), kolor:Lerp(BIALY, los(0, 0.4)))
		end
		for i = 1, 14 do -- flat shards to both sides
			czastka({
				x = ITEM_POS.X, y = ITEM_POS.Y + los(-30, 30), vx = (i % 2 == 0 and 1 or -1) * los(350, 800), opor = 2.5,
				w = los(14, 30), h = 4, kolor = math.random() < 0.6 and kolor or BIALY, max = los(0.3, 0.55),
			})
		end
		burst(ITEM_POS, 24, kolor, 150, 500, 300)
		star.Visible = true
		lRzadkosc.Visible, lNazwa.Visible, lOpis.Visible = true, true, true
		lNazwa.MaxVisibleGraphemes, lOpis.MaxVisibleGraphemes = 0, 0
		for _, r in rays do
			r.frame.Visible = true
		end
	end)
	table.sort(events, function(a, b)
		if a[1] == b[1] then
			return a[3] < b[3]
		end
		return a[1] < b[1]
	end)
	local nextEvent = 1
	local openTime = 0

	local function nowaFaza(f)
		faza, tFazy = f, t
	end
	local function open()
		openTime = t
		nowaFaza("otwiera")
		skipArea.Visible = true
	end
	-- jumps to the reveal, in the sound too
	ster.skip = function()
		if faza ~= "otwiera" or t - openTime < SKIP_GUARD then
			return
		end
		skipping, skipped = true, true
		while events[nextEvent][1] < revealTime do
			events[nextEvent][2]()
			nextEvent += 1
		end
		skipping = false
		t = openTime + revealTime
		if openSound then
			openSound.TimePosition = openSoundStart + revealTime
		end
		bOtworz.Visible = false
	end
	skipArea.MouseButton1Down:Connect(function()
		ster.skip()
	end)

	local function zamknij(w)
		if wybrano then
			return
		end
		wybrano = true
		skipArea.Visible = false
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
			open()
		end
	end)
	local function buttonsAt()
		return skipped and BUTTONS_AFTER_SKIP or BUTTONS_AT
	end
	bWyrzuc.MouseButton1Click:Connect(function()
		if faza == "odslona" and t - tFazy > buttonsAt() then
			graj("choice", rodzic) -- not in the window, because it is about to disappear
			zamknij("wyrzuc")
		end
	end)
	bZabierz.MouseButton1Click:Connect(function()
		if faza == "odslona" and t - tFazy > buttonsAt() then
			graj("choice", rodzic)
			zamknij("zabierz")
		end
	end)

	-- skrzynia w oknie: przesunięcie/obrót całości, kąt wieka i jego uniesienie nad zawias
	local function ustawSkrzynie(przes, katWieka, uniesienie)
		local zw = przes * CFrame.new(0, uniesienie or 0, 0) * zawias * CFrame.Angles(katWieka, 0, 0)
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

	-- chest between OPEN and the end: placement, lid angle in degrees, lid height
	local function chestPose(a)
		if a < burstTime then
			local p = a / burstTime
			local move = CFrame.new(0.09 * p * math.sin(a * 75), 0.22 * p * math.abs(math.sin(a * 22)), 0)
				* CFrame.Angles(0, 0, 0.05 * p * math.sin(a * 60))
			return move, 2 + 6 * p * math.abs(math.sin(a * 38)), 0
		end
		-- shivers harder and harder just before the next rarity
		local move = CFrame.new(0, 0.04 * math.sin(t * 2), 0)
		if tier > 0 and tier < poziom then
			local p = klamra((a - (tierStarts[tier + 1] - WARNING_TIME)) / WARNING_TIME)
			move *= CFrame.new(0.1 * p * math.sin(t * 80), 0, 0) * CFrame.Angles(0, 0, 0.04 * p * math.sin(t * 65))
		end
		local hop = klamra((t - hopTime) / 0.25)
		move *= CFrame.new(0, 0.3 * math.sin(hop * math.pi), 0)
		if faza == "odslona" or faza == "zamykanie" then
			move *= CFrame.Angles(0, 0, 0.03 * math.sin((a - revealTime) * 3))
		end
		local q = (a - burstTime) / LID_FLIGHT
		if q < 1 then
			return move, (105 + 360) * outCubic(q), 2.6 * math.sin(math.pi * q)
		end
		local b = a - burstTime - LID_FLIGHT
		return move, 105 - 12 * math.exp(-7 * b) * math.cos(28 * b), 0
	end

	-- everything between OPEN and the reveal
	local function rollFrame(a, dt)
		sOtworz.Scale = 1 - klamra(a / 0.15)
		bOtworz.Visible = a < 0.15

		if a < burstTime then
			local p = a / burstTime
			setBeams(siatka((40 + 55 * p) * (0.8 + 0.2 * math.sin(a * 40)), 4), 24)
			wylot.Size = UDim2.fromOffset(siatka(190 * p, 4), 8)
			doIskry -= dt
			if doIskry <= 0 then
				doIskry = 0.05
				iskra(usta.X + los(-90, 90), usta.Y + los(-20, 25), math.random() < 0.6 and tierColor(1) or BIALY, los(4, 8))
			end
			return
		end

		local since = t - tierTime
		wylot.Size = UDim2.fromOffset(siatka(200 + 16 * math.sin(t * 15), 8), 20)
		if tier == 0 then
			setBeams(BEAM_LENGTH * outCubic(klamra((a - burstTime) / 0.05)), BEAM_WIDTH)
			return
		end
		-- in Common the fan already shines since the burst, the next ones grow from zero
		setBeams(BEAM_LENGTH * (tier == 1 and 1 or outCubic(klamra(since / 0.3))), BEAM_WIDTH)

		-- flight out of the chest, then gentle swaying
		local q = klamra(since / FLIGHT_TIME)
		local pos = usta:Lerp(ITEM_POS, outBack(q))
		local sway = q >= 1 and 5 * math.sin((since - FLIGHT_TIME) * 4) or 0
		item.Position = UDim2.fromOffset(pos.X, pos.Y + sway)
		item.Rotation = q < 1 and 360 * outCubic(q) or 0
		local scale = 1 / 3 + 2 / 3 * q
		if landed then
			local after = a - landTime
			scale = 1.35 - 0.35 * outCubic(klamra(after / 0.3))
			local white = klamra(after / 0.15)
			whiteout.holder.Visible = not picture and white < 1
			for _, f in whiteout.frames do
				f.BackgroundTransparency = 0.2 + 0.8 * white
			end
		elseif slowSwap then
			scale = 1.1 - 0.1 * klamra((t - swapTime) / 0.1)
		end
		itemScale.Scale = scale

		local shown = klamra((since - 0.05) / 0.08)
		tierLabel.Visible = shown > 0
		tierLabel.TextTransparency, tierLabel.TextStrokeTransparency = 1 - shown, 1 - shown

		-- the glow blinks between this rarity and the next one just before the change
		if tier < poziom and a > tierStarts[tier + 1] - WARNING_TIME then
			setNeon(tierColor(math.floor(a * 24) % 2 == 0 and tier or tier + 1))
		end
		if tier == poziom then -- slight zoom while the items slow down
			kam.FieldOfView = VP_FOV / (1 + 0.03 * klamra((since - slowFrom) / (rollTime - slowFrom)))
		end

		-- streaks and sparks from the mouth, more for rarer levels
		toStreak -= dt
		if toStreak <= 0 then
			toStreak = 0.07 / (0.6 + 0.4 * tier)
			streak(usta.X + los(-60, 60), usta.Y - los(0, 30), tierColor(tier):Lerp(BIALY, los(0, 0.5)))
		end
		doIskry -= dt
		if doIskry <= 0 then
			doIskry = 0.08 / (0.6 + 0.4 * tier)
			iskra(usta.X + los(-130, 130), usta.Y - los(-10, 230), math.random() < 0.6 and tierColor(tier) or BIALY, los(4, 9))
		end
	end

	-- the item is known: name, description, buttons
	local function revealFrame(ft, dt)
		local gone = klamra(ft / 0.2)
		setBeams(BEAM_LENGTH, BEAM_WIDTH * (1 - gone))
		tierLabel.TextTransparency, tierLabel.TextStrokeTransparency = gone, gone
		tierLabel.Visible = gone < 1
		wylot.Size = UDim2.fromOffset(siatka(180 + 10 * math.sin(t * 4), 8), 20)

		whiteout.holder.Visible = false
		local scale = REVEAL_SCALE * (1.9 - 0.9 * outCubic(klamra(ft / 0.45)))
		local y = ITEM_POS.Y + 5 * math.sin(ft * 2.2)
		itemScale.Scale = scale
		item.Rotation = 0
		item.Position = UDim2.fromOffset(ITEM_POS.X, y)
		star.Position = item.Position
		starScale.Scale = outBack(klamra(ft / 0.35)) * (1 + 0.05 * math.sin(ft * 5))
		star.Rotation = ft * 12
		local show = klamra(ft / 0.3)
		for _, r in rays do
			r.frame.Rotation = siatka(r.angle + ft * 14, 1)
			r.frame.BackgroundTransparency = 1 - 0.55 * show
		end
		for i, o in orbiters do
			local a = ft * 1.6 + i / #orbiters * math.pi * 2
			local s = siatka(9 * math.abs(math.sin(ft * 4 + i * 1.7)), 4)
			o.Visible = show >= 1 and s > 0
			o.Size = UDim2.fromOffset(s, s)
			o.Position = UDim2.fromOffset(siatka(ITEM_POS.X + math.cos(a) * 84, 4), siatka(y + math.sin(a) * 60, 4))
		end

		lRzadkosc.Position = UDim2.fromOffset(SX, siatka(18 - 70 * (1 - outBack(klamra(ft / 0.35))), 2))
		if skipped then
			lNazwa.MaxVisibleGraphemes, lOpis.MaxVisibleGraphemes = -1, -1
		else
			lNazwa.MaxVisibleGraphemes = math.max(0, math.floor((ft - 0.3) * 30))
			lOpis.MaxVisibleGraphemes = math.max(0, math.floor((ft - 0.7) * 40))
		end
		if loopSound then
			loopSound.Volume = DZWIEKI.itemLoop.glosnosc * klamra(ft / LOOP_FADE)
		end

		-- przyciski wjeżdżają od dołu
		local kb = klamra((ft - buttonsAt()) / 0.3)
		bWyrzuc.Visible, bZabierz.Visible = kb > 0, kb > 0
		local yb = PASEK_H / 2 + 90 * (1 - outBack(kb))
		bWyrzuc.Position = UDim2.fromOffset(PW / 2 - 100, yb)
		bZabierz.Position = UDim2.fromOffset(PW / 2 + 100, yb)

		doIskry -= dt
		if doIskry <= 0 then
			doIskry = 0.16 - 0.025 * poziom
			local a, r = los(0, math.pi * 2), los(70, 130)
			iskra(ITEM_POS.X + math.cos(a) * r, ITEM_POS.Y + math.sin(a) * r, math.random() < 0.5 and kolor or BIALY, los(5, 10))
		end
	end

	local function klatka(dtPrawdziwe)
		local dt = math.min(dtPrawdziwe, 1 / 20) * ster.tempo
		if dt <= 0 then
			return
		end
		if faza == "otwiera" and openSound and openSound.IsPlaying then -- the animation gently follows its sound
			local drift = openSound.TimePosition - openSoundStart - (t - openTime)
			if math.abs(drift) < 0.5 then
				dt += math.clamp(drift * 0.15, -dt / 2, dt)
			end
		end
		t += dt
		local baza = skalaBazowa()
		local przes, kat, uniesienie = CFrame.identity, 0, 0

		if faza == "wejscie" or faza == "czeka" then -- podskoki i kołysanie przed otwarciem
			if t >= waitAgain then
				waitAgain = t + WAIT_REPEAT
				if waitSound then
					waitSound:Destroy()
				end
				waitSound = graj("beforeOpen")
			end
			local ft = t - tFazy
			local f = (t % 1.2) / 1.2
			local skok = f < 0.3 and 0.35 * math.sin(f / 0.3 * math.pi) or 0
			przes = CFrame.new(0, skok, 0) * CFrame.Angles(0, 0, 0.06 * math.sin(t * 3))
			if faza == "wejscie" then
				local k = klamra(ft / 0.3)
				skalaOkna.Scale = baza * (0.6 + 0.4 * outBack(k))
				tlo.BackgroundTransparency = 1 - 0.45 * k
				if k >= 1 then
					nowaFaza("czeka")
				end
			else
				skalaOkna.Scale = baza
				sOtworz.Scale = 1 + 0.04 * math.sin(t * 6)
				doIskry -= dt
				if doIskry <= 0 then
					doIskry = 0.18
					iskra(usta.X + los(-90, 90), usta.Y + los(-60, 30), math.random() < 0.5 and ZLOTO or BIALY, los(4, 8))
				end
				if opcje.autoOtworz and ft >= opcje.autoOtworz then
					open()
				end
			end
		elseif faza == "zamykanie" then
			local k = klamra((t - tFazy) / 0.2)
			skalaOkna.Scale = baza * (1 - 0.25 * k)
			tlo.BackgroundTransparency = 0.55 + 0.45 * k
			local quiet = klamra((t - tFazy) / CLOSE_FADE)
			for _, snd in { waitSound or false, openSound or false, loopSound or false } do
				if snd then
					snd.Volume *= 1 - quiet
				end
			end
			if k >= 1 then
				polaczenie:Disconnect()
				calosc:Destroy()
				return
			end
			if neon then
				przes, kat, uniesienie = chestPose(t - openTime)
				kat = math.rad(kat)
			end
		else
			local a = t - openTime
			if waitSound then
				local quiet = klamra(a / WAIT_FADE)
				waitSound.Volume = DZWIEKI.beforeOpen.glosnosc * (1 - quiet)
				if quiet >= 1 then
					waitSound:Destroy()
					waitSound = nil
				end
			end
			while events[nextEvent] and events[nextEvent][1] <= a do
				events[nextEvent][2]()
				nextEvent += 1
			end
			skalaOkna.Scale = baza
			tlo.BackgroundTransparency = 0.55
			if faza == "odslona" then
				revealFrame(t - tFazy, dt)
			else
				rollFrame(a, dt)
				if a > burstTime then
					toFloater -= dt
					if toFloater <= 0 then
						toFloater = 0.25
						floater()
					end
				end
			end
			przes, kat, uniesienie = chestPose(a)
			kat = math.rad(kat)

			local power = shake.power * (1 - klamra((t - shake.time) / shake.length))
			local tremble = a < burstTime and 3 * a / burstTime * math.sin(a * 70) or 0
			okno.Position = UDim2.new(0.5, los(-power, power) + tremble, 0.5, los(-power, power))
			blysk.BackgroundTransparency = 1 - flash.peak * (1 - klamra((t - flash.time) / flash.length))
		end
		ustawSkrzynie(przes, kat, uniesienie)
		updateRings(dt)
		aktualizujCzastki(dt)
	end

	skalaOkna.Scale = 0.6 * skalaBazowa()
	ustawSkrzynie(CFrame.new(), 0)
	polaczenie = RunService.Heartbeat:Connect(klatka)
	calosc.Destroying:Connect(function()
		if polaczenie.Connected then
			polaczenie:Disconnect()
		end
		if opcje.closed then
			opcje.closed()
		end
	end)
	return ster
end

return M
