-- ReplicatedStorage.Karty: lista kart i rzadkości (wspólna dla serwera i klienta)
local M = {}

M.Rzadkosci = {
	{ nazwa = "Common", szansa = 55, kolor = Color3.fromRGB(180, 180, 180) },
	{ nazwa = "Rare", szansa = 27, kolor = Color3.fromRGB(70, 140, 255) },
	{ nazwa = "Epic", szansa = 12, kolor = Color3.fromRGB(170, 70, 255) },
	{ nazwa = "Legendary", szansa = 5, kolor = Color3.fromRGB(255, 170, 0) },
	{ nazwa = "Mythic", szansa = 1, kolor = Color3.fromRGB(255, 60, 120) },
}

-- id, imię, opis, rzadkość; opcjonalnie obraz = <id wgranego obrazka> pokaże portret na karcie
M.Lista = {
	{ id = "hana", imie = "Hana", opis = "Market flower seller", rzadkosc = "Common" },
	{ id = "mei", imie = "Mei", opis = "Cafe waitress", rzadkosc = "Common" },
	{ id = "rin", imie = "Rin", opis = "Running club captain", rzadkosc = "Common" },
	{ id = "aoi", imie = "Aoi", opis = "School librarian", rzadkosc = "Common" },
	{ id = "kaede", imie = "Kaede", opis = "Maple forest archer", rzadkosc = "Rare" },
	{ id = "nori", imie = "Nori", opis = "Robot mechanic", rzadkosc = "Rare" },
	{ id = "tsubasa", imie = "Tsubasa", opis = "Glider pilot", rzadkosc = "Rare" },
	{ id = "akane", imie = "Akane", opis = "Red blade fencer", rzadkosc = "Epic" },
	{ id = "hikari", imie = "Hikari", opis = "Priestess of light", rzadkosc = "Epic" },
	{ id = "seira", imie = "Seira", opis = "Storm cloud queen", rzadkosc = "Legendary" },
	{ id = "mizuki", imie = "Mizuki", opis = "Guardian of the deep", rzadkosc = "Legendary" },
	{ id = "tsukiko", imie = "Tsukiko", opis = "Moon witch", rzadkosc = "Mythic" },
}

function M.kolorRzadkosci(nazwa)
	for _, r in M.Rzadkosci do
		if r.nazwa == nazwa then
			return r.kolor
		end
	end
	return Color3.new(1, 1, 1)
end

function M.losuj()
	local suma = 0
	for _, r in M.Rzadkosci do
		suma += r.szansa
	end
	local x = math.random() * suma
	local wybrana = M.Rzadkosci[1].nazwa
	for _, r in M.Rzadkosci do
		x -= r.szansa
		if x <= 0 then
			wybrana = r.nazwa
			break
		end
	end
	local pula = {}
	for _, k in M.Lista do
		if k.rzadkosc == wybrana then
			table.insert(pula, k)
		end
	end
	return pula[math.random(1, #pula)]
end

return M
