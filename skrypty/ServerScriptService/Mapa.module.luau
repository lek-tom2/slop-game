-- ServerScriptService.Mapa: losowy teren z kafelków: płaskowyże, wzgórza tarasowe, doliny i rampy.
-- Mapa 1280x1280 (20x20 kafelków po 64 studsy), poziomy od -2 do +2 (po 40 studsów).
-- Generator składa się z modułów-dzieci tego skryptu:
--   UkladBloby / UkladSzum -> poziom każdego kafelka (dwa różne kształty terenu)
--   Rampy  -> rampy tak, żeby na każdy kawałek mapy dało się wejść
--   Budowa -> części terenu (kolumny z żółtej cegły, zielone wierzchy ze studsami, rampy)
--   Ozdoby -> drzewa, krzaki, skały, trawa i budowle
--   Struktury -> rodzaje budowli (ruiny, zamek, akwedukt...), stawiają je Ozdoby
--   Gory   -> ogromne góry dookoła mapy i niewidzialna ściana na jej brzegu
-- Dla innych skryptów:
--   Mapa.wysokosc(x, z) -> wysokość podłogi w tym miejscu
--   Mapa.czyWolne(x, z, promien) -> czy można tu coś postawić (na mapie, nie na rampie, nie w drzewie ani skale)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local M = {}
local MapConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("MapConfig"))
M.N = MapConfig.TILES -- 20x20 kafelków
M.ROZMIAR = MapConfig.TILE -- bok kafelka
M.KROK = 40 -- wysokość jednego poziomu (ściana, na którą się nie wskoczy, są rampy)
M.MIN_POZIOM = -2
M.MAX_POZIOM = 2
local U = {
	N = M.N,
	ROZMIAR = M.ROZMIAR,
	KROK = M.KROK,
	MIN_POZIOM = M.MIN_POZIOM,
	MAX_POZIOM = M.MAX_POZIOM,
	POCZATEK = -M.N * M.ROZMIAR / 2, -- lewy/górny brzeg mapy (-640)
	DNO = M.MIN_POZIOM * M.KROK - 20, -- spód wszystkich kafelków (-100)
	GRUBOSC_TRAWY = 2, -- zielona warstwa na wierzchu
	GORY = 9, -- o tyle studsów skały gór najwyżej wchodzą na skrajne kafelki
}
M.U = U
local los = Random.new()
local poczatek = U.POCZATEK
local koniec = poczatek + U.N * U.ROZMIAR

-- 1) kształt terenu, 2) rampy (mogą lekko poprawić układ, jeśli jakiegoś kawałka nie da się połączyć)
-- kształt terenu: atrybut "Uklad" na tym skrypcie ("Bloby" albo "Szum"), bez atrybutu losowo jeden z dwóch
local wybor = script:GetAttribute("Uklad")
if wybor ~= "Bloby" and wybor ~= "Szum" then
	wybor = los:NextNumber() < 0.5 and "Bloby" or "Szum"
end
local poziom = require(script["Uklad" .. wybor])(U, los)
local Rampy = require(script.Rampy)
local rampy
rampy, poziom = Rampy.generuj(U, poziom, los)
M.poziom = poziom
M.rampy = rampy

function M.wysokosc(x, z)
	if x < poczatek or z < poczatek or x >= koniec or z >= koniec then
		return 0 -- poza mapą
	end
	local u, v = (x - poczatek) / U.ROZMIAR, (z - poczatek) / U.ROZMIAR
	local i = math.clamp(math.floor(u) + 1, 1, U.N)
	local j = math.clamp(math.floor(v) + 1, 1, U.N)
	local r = rampy[i * 100 + j]
	if r then
		-- na rampie: wysokość rośnie liniowo w stronę wysokiego końca
		local fu, fv = u - (i - 1), v - (j - 1)
		local t = (r[3] == 1 and fu) or (r[3] == -1 and 1 - fu) or (r[4] == 1 and fv) or (1 - fv)
		return r[1] + (r[2] - r[1]) * t
	end
	return poziom[i][j] * U.KROK
end

-- 3) budowa terenu i ozdoby
local stary = workspace:FindFirstChild("Mapa")
if stary then
	stary:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "Mapa"
local uklad = { U = U, poziom = poziom, rampy = rampy, wysokosc = M.wysokosc }
require(script.Budowa)(folder, uklad)
local Ozdoby = require(script.Ozdoby)
local przeszkody = Ozdoby.rozmiesc(folder, uklad, los)
require(script.Gory)(folder, uklad, los)
folder.Parent = workspace

function M.czyWolne(x, z, promien)
	local brzeg = U.GORY + (promien or 0) -- przy samym brzegu stoją skały gór
	if x - brzeg < poczatek or z - brzeg < poczatek or x + brzeg >= koniec or z + brzeg >= koniec then
		return false
	end
	local i = math.floor((x - poczatek) / U.ROZMIAR) + 1
	local j = math.floor((z - poczatek) / U.ROZMIAR) + 1
	if rampy[i * 100 + j] then
		return false
	end
	return Ozdoby.czyWolne(przeszkody, x, z, promien or 0)
end

-- podłoga pod mapą (jeśli jest) schowana pod najniższym poziomem
local podloga = workspace:FindFirstChild("Baseplate")
if podloga then
	podloga.Position = Vector3.new(podloga.Position.X, U.DNO - podloga.Size.Y / 2, podloga.Position.Z)
end

-- start: środek losowego płaskiego kafelka (nie rampy)
local plaskie = {}
for i = 1, U.N do
	for j = 1, U.N do
		if not rampy[i * 100 + j] then
			table.insert(plaskie, { i, j })
		end
	end
end
function M.punktStartu()
	local k = plaskie[los:NextInteger(1, #plaskie)]
	local x = poczatek + (k[1] - 0.5) * U.ROZMIAR
	local z = poczatek + (k[2] - 0.5) * U.ROZMIAR
	return CFrame.new(x, M.wysokosc(x, z) + 5, z)
end

if RunService:IsRunning() then
	local function naWierzch(postac)
		task.defer(function()
			if postac:WaitForChild("HumanoidRootPart", 5) then
				postac:PivotTo(M.punktStartu())
			end
		end)
	end
	local function gracz(g)
		g.CharacterAdded:Connect(naWierzch)
		if g.Character then
			naWierzch(g.Character)
		end
	end
	Players.PlayerAdded:Connect(gracz)
	for _, g in Players:GetPlayers() do
		gracz(g)
	end
	-- kto spadnie z mapy, wraca na nią (na losowy kafelek)
	task.spawn(function()
		while true do
			task.wait(0.2)
			for _, g in Players:GetPlayers() do
				local hrp = g.Character and g.Character:FindFirstChild("HumanoidRootPart")
				if hrp and hrp.Position.Y < U.DNO - 30 then
					hrp.AssemblyLinearVelocity = Vector3.zero
					g.Character:PivotTo(M.punktStartu())
				end
			end
		end
	end)
end

return M
