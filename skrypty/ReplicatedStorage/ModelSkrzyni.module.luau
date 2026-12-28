-- ReplicatedStorage.ModelSkrzyni: model skrzyni, wspólny dla serwera (skrzynie na mapie, ServerScriptService.Ataki)
-- i klienta (skrzynia w oknie otwierania, ReplicatedStorage.OknoSkrzyni).
-- Korzeń "Skrzynka" to niewidoczna bryła kolizji (na niej się stoi, do niej należy ProximityPrompt,
-- HUD czyta jej Position i Size). Widoczne części są jej dziećmi: korpus, a w folderze "Wieko" wieko z zamkiem.
-- Przód skrzyni to LookVector (-Z), zawias wieka biegnie wzdłuż tylnej górnej krawędzi korpusu.
-- Pikselowe tekstury to warianty materiałów z MaterialService: DrewnoPixel, ZlotoPixel i ZelazoPixel.
-- zbuduj(baza, true) = the free chest that a killed boss leaves: the same shape out of the stone of a golem, a glowing gem instead
-- of the lock (no gold needed), and the folder "Signs" with a pillar of light and the word FREE, seen from far away.
local Piksele = require(game:GetService("ReplicatedStorage"):WaitForChild("Piksele"))
local M = {}

M.SZER, M.GLEB = 3.4, 2.4 -- wymiary bez wystających okuć (X, Z)
M.WYS_KORPUSU, M.WYS_CALA = 1.8, 2.73 -- wieko otwiera się na wysokości WYS_KORPUSU
M.KAT_OTWARCIA = math.rad(105)

local DREWNO, METAL, GLADKI = Enum.Material.Wood, Enum.Material.Metal, Enum.Material.SmoothPlastic
-- wygląd: { materiał, wariant z pikselową teksturą, odcień (mnoży kolor tekstury) }
local WYGLAD = {
	deska1 = { DREWNO, "DrewnoPixel", Color3.fromRGB(255, 255, 255) },
	deska2 = { DREWNO, "DrewnoPixel", Color3.fromRGB(228, 226, 224) },
	deska3 = { DREWNO, "DrewnoPixel", Color3.fromRGB(244, 242, 240) },
	rama = { DREWNO, "DrewnoPixel", Color3.fromRGB(150, 146, 148) },
	bok = { DREWNO, "DrewnoPixel", Color3.fromRGB(180, 176, 176) },
	rdzen = { DREWNO, "DrewnoPixel", Color3.fromRGB(85, 80, 80) },
	zloto = { METAL, "ZlotoPixel", Color3.fromRGB(255, 255, 255) },
	zelazo = { METAL, "ZelazoPixel", Color3.fromRGB(205, 210, 228) },
	nit = { GLADKI, "", Color3.fromRGB(240, 205, 110) },
	dziurka = { GLADKI, "", Color3.fromRGB(28, 22, 18) },
}
-- the free chest: these looks instead of the ones above, nothing here is uploaded, the textures are from the map
local ROCK = Enum.Material.Rock
local GLOW = Color3.fromRGB(120, 255, 90)
local FREE_LOOK = setmetatable({
	deska1 = { ROCK, "SkalaPixel", Color3.fromRGB(238, 246, 255) },
	deska2 = { ROCK, "SkalaPixel", Color3.fromRGB(205, 215, 240) },
	deska3 = { ROCK, "SkalaPixel", Color3.fromRGB(222, 231, 250) },
	rama = { METAL, "ZlotoPixel", Color3.fromRGB(255, 255, 255) },
	bok = { ROCK, "SkalaPixel", Color3.fromRGB(175, 184, 212) },
	rdzen = { ROCK, "SkalaPixel", Color3.fromRGB(85, 90, 110) },
	gem = { Enum.Material.Neon, "", GLOW },
	gemLight = { Enum.Material.Neon, "", Color3.fromRGB(205, 255, 185) },
}, { __index = WYGLAD })
local BEZ_CIENIA = { zelazo = true, nit = true, dziurka = true, gem = true, gemLight = true } -- drobiazgi nie rzucają cienia

-- Części zamkniętej skrzyni: { klasa, wygląd, szer, wys, gł, x, y, z, pochylenie w stopniach, odbicie }.
-- Środek (0, 0, 0) = środek spodu skrzyni. Odbicie "x" / "z" / "xz" dodaje takie same części po drugiej stronie.
local KORPUS = {
	{ "Part", "rdzen", 3.16, 1.74, 2.16, 0, 0.93, 0 }, -- ciemny środek, widać go w szczelinach i po otwarciu
	{ "Part", "deska1", 3.3, 0.39, 2.3, 0, 0.475, 0 },
	{ "Part", "deska2", 3.3, 0.39, 2.3, 0, 0.91, 0 },
	{ "Part", "deska3", 3.3, 0.39, 2.3, 0, 1.345, 0 },
	{ "Part", "rama", 3.44, 0.26, 2.44, 0, 0.13, 0 }, -- listwa przy ziemi
	{ "Part", "rama", 3.44, 0.24, 2.44, 0, 1.66, 0 }, -- listwa pod wiekiem
	{ "Part", "zloto", 0.42, 1.77, 0.42, 1.57, 0.885, 1.07, "xz" }, -- narożniki
	{ "Part", "nit", 0.14, 0.14, 0.06, 1.57, 0.3, 1.29, "xz" },
	{ "Part", "nit", 0.14, 0.14, 0.06, 1.57, 1.47, 1.29, "xz" },
	{ "Part", "zelazo", 0.3, 0.24, 0.12, 0, 1.62, -1.25 }, -- skobel, widać go po otwarciu
	{ "Part", "zelazo", 0.14, 0.16, 0.9, 1.86, 0.98, 0, "x" }, -- uchwyty z boków
	{ "Part", "zelazo", 0.26, 0.2, 0.16, 1.76, 0.98, 0.42, "xz" },
	{ "Part", "zelazo", 0.44, 0.16, 0.16, 0.85, 1.8, 1.27, "x" }, -- zawiasy z tyłu
	{ "Part", "zelazo", 0.3, 0.5, 0.06, 0.85, 1.5, 1.25, "x" },
}
local WIEKO = {
	{ "Part", "rama", 3.44, 0.22, 0.4, 0, 1.93, 1.02, "z" }, -- rama wieka, od spodu pusta w środku
	{ "Part", "rama", 0.4, 0.22, 1.64, 1.52, 1.93, 0, "x" },
	{ "Part", "zloto", 0.42, 0.24, 0.42, 1.57, 1.95, 1.07, "xz" },
	{ "Part", "deska1", 3.3, 0.16, 0.42, 0, 2.181, 0.97, 61.2, "z" }, -- łuk z pięciu desek
	{ "Part", "deska2", 3.3, 0.16, 0.58, 0, 2.466, 0.614, 22.8, "z" },
	{ "Part", "deska3", 3.3, 0.16, 0.68, 0, 2.58, 0 },
	{ "Part", "bok", 3.2, 0.36, 1.68, 0, 2.18, 0 }, -- wypełnienie pod deskami, widać je z boków
	{ "WedgePart", "bok", 3.2, 0.36, 0.22, 0, 2.18, -0.95, "z" },
	{ "Part", "bok", 3.2, 0.22, 0.6, 0, 2.47, 0 },
	{ "WedgePart", "bok", 3.2, 0.22, 0.54, 0, 2.47, -0.57, "z" },
	{ "Part", "zloto", 0.42, 0.2, 0.49, 1.57, 2.206, 1.014, 61.2, "xz" }, -- złote łuki na końcach
	{ "Part", "zloto", 0.42, 0.2, 0.657, 1.57, 2.512, 0.633, 22.8, "xz" },
	{ "Part", "zloto", 0.42, 0.2, 0.748, 1.57, 2.63, 0, "x" },
	{ "Part", "zelazo", 0.86, 0.78, 0.1, 0, 1.79, -1.26 }, -- zamek z dziurką od klucza
	{ "Part", "zloto", 0.7, 0.62, 0.12, 0, 1.79, -1.32 },
	{ "Part", "dziurka", 0.18, 0.18, 0.04, 0, 1.86, -1.385 },
	{ "Part", "dziurka", 0.1, 0.2, 0.04, 0, 1.7, -1.385 },
	{ "Part", "zelazo", 0.3, 0.3, 0.06, 0.85, 1.98, 1.25, "x" },
}
-- the lid of the free chest: no lock but a gem, and spikes of stone on top like on the back of a golem
local FREE_LID = {}
for _, piece in WIEKO do
	if piece[2] ~= "dziurka" and piece[8] ~= -1.26 and piece[8] ~= -1.32 then
		table.insert(FREE_LID, piece)
	end
end
for _, piece in {
	{ "Part", "zloto", 1.06, 0.98, 0.14, 0, 1.79, -1.28 },
	{ "Part", "gem", 0.42, 0.74, 0.12, 0, 1.79, -1.36 }, -- a pixel diamond
	{ "Part", "gem", 0.74, 0.42, 0.12, 0, 1.79, -1.355 },
	{ "Part", "gemLight", 0.2, 0.3, 0.04, -0.06, 1.85, -1.41 },
	{ "WedgePart", "deska2", 0.62, 0.8, 0.45, 0, 3.02, -0.225, "z" },
	{ "WedgePart", "deska1", 0.5, 0.52, 0.36, 0.86, 2.9, -0.18, "xz" },
} do
	table.insert(FREE_LID, piece)
end
local PILLAR = { { 0.5, 7, 0.45 }, { 0.6, 7, 0.6 }, { 0.55, 7, 0.75 }, { 0.5, 7, 0.88 } } -- from the ground up: width, height, transparency
-- klocek obrócony o 180 stopni ma ten sam kształt, ale pokazuje inny kawałek tekstury
local OBROTY = { CFrame.identity, CFrame.Angles(0, math.pi, 0), CFrame.Angles(math.pi, 0, 0), CFrame.Angles(0, 0, math.pi) }

function M.czesc(rodzic, klasa, rozmiar, cf, kolor, material, wariant)
	local p = Instance.new(klasa)
	p.Anchored = true
	p.CanCollide = false -- koliduje tylko korzeń
	p.CanQuery = false
	p.CanTouch = false
	p.Size = rozmiar
	p.CFrame = cf
	p.Color = kolor
	p.Material = material or GLADKI
	p.MaterialVariant = wariant or ""
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = rodzic
	return p
end

-- what tells from far away that this chest costs nothing; SSS.Ataki removes it when the chest opens
local function addSigns(chest, base)
	local signs = Instance.new("Folder")
	signs.Name = "Signs"
	local y = M.WYS_CALA
	for _, piece in PILLAR do
		local part = M.czesc(signs, "Part", Vector3.new(piece[1], piece[2], piece[1]), base * CFrame.new(0, y + piece[2] / 2, 0), GLOW, Enum.Material.Neon)
		part.Transparency = piece[3]
		part.CastShadow = false
		y += piece[2]
	end
	local board = Instance.new("BillboardGui")
	board.Name = "Free"
	board.Adornee = chest
	board.Size = UDim2.fromScale(6, 2)
	board.StudsOffsetWorldSpace = Vector3.new(0, M.WYS_CALA / 2 + 2.6, 0)
	board.StudsOffset = Vector3.new(0, 0, 1.2) -- in front of the pillar
	board.LightInfluence = 0
	board.MaxDistance = 200
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.FontFace = Piksele.CZCIONKA
	text.Text = "FREE"
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeColor3 = Piksele.CIEMNY
	text.TextStrokeTransparency = 0
	text.Parent = board
	board.Parent = signs
	signs.Parent = chest
end

-- baza = środek spodu skrzyni, LookVector = przód
function M.zbuduj(baza, free)
	local k = Instance.new("Part")
	k.Name = "Skrzynka"
	k.Anchored = true
	k.Transparency = 1
	k.CastShadow = false
	k.Size = Vector3.new(M.SZER + 0.2, M.WYS_CALA, M.GLEB + 0.2)
	k.CFrame = baza * CFrame.new(0, M.WYS_CALA / 2, 0)
	local wieko = Instance.new("Folder")
	wieko.Name = "Wieko"
	wieko.Parent = k

	local n = 0
	local function ustaw(rodzic, lista)
		for _, c in lista do
			local w = (if free then FREE_LOOK else WYGLAD)[c[2]]
			local kat = type(c[9]) == "number" and math.rad(c[9]) or 0
			local odbicie = type(c[#c]) == "string" and c[#c] or ""
			for _, sx in odbicie:find("x") and { 1, -1 } or { 1 } do
				for _, sz in odbicie:find("z") and { 1, -1 } or { 1 } do
					local cf = baza * CFrame.new(c[6] * sx, c[7], c[8] * sz)
					if c[1] == "WedgePart" then -- klin: wysoki koniec do środka wieka
						cf *= CFrame.Angles(0, sz < 0 and math.pi or 0, 0)
					else
						cf *= CFrame.Angles(kat * sz, 0, 0) * OBROTY[n % 4 + 1]
					end
					n += 1
					local p = M.czesc(rodzic, c[1], Vector3.new(c[3], c[4], c[5]), cf, w[3], w[1], w[2])
					p.CastShadow = not BEZ_CIENIA[c[2]]
				end
			end
		end
	end
	ustaw(k, KORPUS)
	ustaw(wieko, if free then FREE_LID else WIEKO)
	if free then
		addSigns(k, baza)
	end
	return k
end

return M
