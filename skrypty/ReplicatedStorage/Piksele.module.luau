-- ReplicatedStorage.Piksele: wspólne klocki pikselowego (8-bitowego) UI. Same ramki, bez obrazków.
local M = {}

M.CZCIONKA = Font.fromEnum(Enum.Font.Arcade) -- Press Start 2P; najostrzejsza w rozmiarach 8, 16, 24, 32
M.CIEMNY = Color3.fromRGB(12, 12, 20)
M.PANEL = Color3.fromRGB(28, 32, 62)

-- zaokrąglenie do siatki pikseli
function M.siatka(x, piksel)
	return math.round(x / piksel) * piksel
end

local function wartosc(punkty, t)
	for i = 2, #punkty do
		local a, b = punkty[i - 1], punkty[i]
		if t <= b.Time then
			local k = b.Time > a.Time and (t - a.Time) / (b.Time - a.Time) or 1
			if typeof(a.Value) == "Color3" then
				return a.Value:Lerp(b.Value, k)
			end
			return a.Value + (b.Value - a.Value) * k
		end
	end
	return punkty[#punkty].Value
end

-- płynny gradient (ColorSequence albo NumberSequence) -> twarde pasy
function M.schodki(sekwencja, ile)
	ile = math.clamp(ile or 6, 2, 9)
	local kolorowa = typeof(sekwencja) == "ColorSequence"
	local Punkt = kolorowa and ColorSequenceKeypoint or NumberSequenceKeypoint
	local punkty = {}
	for i = 0, ile - 1 do
		local w = wartosc(sekwencja.Keypoints, (i + 0.5) / ile)
		table.insert(punkty, Punkt.new(i / ile, w))
		table.insert(punkty, Punkt.new(i == ile - 1 and 1 or (i + 1) / ile - 0.001, w))
	end
	return kolorowa and ColorSequence.new(punkty) or NumberSequence.new(punkty)
end

local function kostka(rodzic, kolor, pozycja, rozmiar, z)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = kolor
	f.Position = pozycja
	f.Size = rozmiar
	f.ZIndex = z or rodzic.ZIndex
	f.Parent = rodzic
	return f
end
M.kostka = kostka

-- pikselowa ramka na zewnątrz f: cztery paski, rogi zostają puste ("ścięte")
function M.obrys(f, kolor, px)
	return {
		kostka(f, kolor, UDim2.fromOffset(0, -px), UDim2.new(1, 0, 0, px)),
		kostka(f, kolor, UDim2.fromScale(0, 1), UDim2.new(1, 0, 0, px)),
		kostka(f, kolor, UDim2.fromOffset(-px, 0), UDim2.new(0, px, 1, 0)),
		kostka(f, kolor, UDim2.fromScale(1, 0), UDim2.new(0, px, 1, 0)),
	}
end

-- wypukłość w środku f: jasne góra i lewa, ciemne dół i prawa
function M.wypuklosc(f, px)
	local jasny, ciemny = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
	local czesci = {
		kostka(f, jasny, UDim2.new(), UDim2.new(1, 0, 0, px)),
		kostka(f, jasny, UDim2.fromOffset(0, px), UDim2.new(0, px, 1, -2 * px)),
		kostka(f, ciemny, UDim2.new(0, 0, 1, -px), UDim2.new(1, 0, 0, px)),
		kostka(f, ciemny, UDim2.new(1, -px, 0, px), UDim2.new(0, px, 1, -2 * px)),
	}
	for _, c in czesci do
		c.BackgroundTransparency = 0.65
	end
	return czesci
end

return M
