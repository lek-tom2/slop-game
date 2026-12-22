-- 5) trawa: 10 pól 28x28, na każdym 1-3 kępki (średnio 2) w losowych miejscach, jedno pole = jedna bryła.
-- Źdźbła są schodkowe jak w pixel arcie: z klocków o wymiarach w pikselach tekstury (PX), wyższy jest węższy
-- i jaśniejszy. Klocki zachowują własne kolory (UsePartColor = false), więc na jednym polu są różne odcienie.
los = Random.new(78) -- osobne ziarno: zmiany w drzewach nie zmieniają trawy
wariant("PedyPixel", Enum.Material.LeafyGrass, "KamienPixel", 8)
MS.PedyPixel.ColorMap = "rbxassetid://102784071057168" -- osobny, jasny i neutralny obrazek źdźbeł (pedy_pixel.png)
local PX = 8 / 32 -- bok jednego piksela tekstury PedyPixel
-- kolor klocka mnoży jasny obrazek, więc są jaśniejsze niż to, co widać w grze
local ZIELENIE = { Color3.fromRGB(125, 171, 117), Color3.fromRGB(125, 171, 117), Color3.fromRGB(99, 148, 102), Color3.fromRGB(161, 186, 115), Color3.fromRGB(102, 163, 140) }
local SLOMA = Color3.fromRGB(222, 196, 143)
local function jasnosc(kolor, k)
	return Color3.new(math.min(kolor.R * k, 1), math.min(kolor.G * k, 1), math.min(kolor.B * k, 1))
end
-- źdźbło w kępce cf: obrócone o kat, odsunięte od środka o odl, pochylone na zewnątrz o pochyl.
-- schodki = { { szerokość, wysokość }, ... } od dołu w pikselach; zgiecie = o ile każdy następny pochyla się bardziej
local function zdzblo(lista, cf, kat, odl, pochyl, schodki, kolor, zgiecie)
	local c = cf * CFrame.Angles(0, kat, 0) * CFrame.new(0, -PX, odl) * CFrame.Angles(pochyl, 0, 0)
		* CFrame.Angles(0, los:NextNumber(-0.4, 0.4), 0)
	for k, s in schodki do
		local h = s[2] * PX
		local p = klocek(V(s[1] * PX, h, 0.18), c * CFrame.new(0, h / 2, 0))
		p.Color = jasnosc(kolor, 0.75 + 0.35 * k / #schodki)
		table.insert(lista, p)
		c *= CFrame.new(0, h, 0) * CFrame.Angles(zgiecie or 0, 0, 0)
	end
	return c
end
local function dookola(ile, k) -- kąty równo dookoła, lekko losowe
	return k * 2 * math.pi / ile + los:NextNumber(-0.3, 0.3)
end
local function ile(a, b)
	return los:NextInteger(a, b)
end
local KEPKI = {
	zwykla = function(l, cf, kolor)
		for k = 1, 3 do zdzblo(l, cf, dookola(3, k), 0.3, 0.35, { { 3, ile(2, 4) }, { 2, ile(2, 3) }, { 1, ile(1, 2) } }, kolor) end
	end,
	wysoka = function(l, cf, kolor) -- smukłe, prawie pionowe
		for k = 1, 4 do zdzblo(l, cf, dookola(4, k), 0.32, los:NextNumber(0.08, 0.25), { { 2, ile(4, 7) }, { 1, ile(3, 6) } }, kolor) end
	end,
	niska = function(l, cf, kolor) -- gęsta, rozłożona na boki
		for k = 1, 5 do zdzblo(l, cf, dookola(5, k), 0.38, los:NextNumber(0.6, 0.9), { { 2, ile(3, 4) }, { 1, ile(1, 3) } }, kolor) end
	end,
	szeroka = function(l, cf, kolor) -- szerokie liście
		for k = 1, 3 do zdzblo(l, cf, dookola(3, k), 0.35, 0.5, { { 2, 2 }, { 4, ile(2, 4) }, { 2, 2 } }, kolor) end
	end,
	zgieta = function(l, cf, kolor) -- czubki opadają na boki
		for k = 1, 3 do zdzblo(l, cf, dookola(3, k), 0.3, 0.15, { { 2, ile(4, 7) }, { 2, 3 }, { 1, 2 } }, kolor, 0.55) end
	end,
	klosy = function(l, cf, kolor) -- łodygi ze słomkowym kłosem, pod nimi dwa krótkie źdźbła
		for k = 1, 2 do
			local c = zdzblo(l, cf, dookola(2, k), 0.25, los:NextNumber(0.1, 0.25), { { 1, ile(8, 11) } }, kolor)
			local klos = klocek(V(2 * PX, 3 * PX, 1.6 * PX), c * CFrame.new(0, 1.5 * PX, 0))
			klos.Color = SLOMA
			table.insert(l, klos)
			zdzblo(l, cf, dookola(2, k) + 1.5, 0.4, 0.6, { { 2, 3 }, { 1, 2 } }, kolor)
		end
	end,
	mala = function(l, cf, kolor) -- dwa małe listki
		for k = 1, 2 do zdzblo(l, cf, dookola(2, k), 0.2, 0.45, { { 2, ile(2, 3) }, { 1, ile(1, 2) } }, kolor) end
	end,
}
-- zwykłych i małych najwięcej, wysokie i kłosy rzadziej (trawa ma być lekka). Kępki idą po kolei
-- z potasowanego worka, więc żaden rodzaj nie zniknie, choć kępek jest mało
local WOREK = { "zwykla", "zwykla", "zwykla", "mala", "mala", "niska", "niska", "szeroka", "szeroka", "zgieta", "wysoka", "klosy" }
local worek = {}
local function rodzajKepki()
	if #worek == 0 then
		worek = table.clone(WOREK)
		los:Shuffle(worek)
	end
	return table.remove(worek)
end
for n, ileKepek in { 1, 2, 3, 2, 1, 3, 2, 1, 3, 2 } do
	local zdzbla, miejsca = {}, {}
	for _ = 1, ileKepek do
		local x, z, dobre
		repeat -- losowe miejsce, byle nie tuż obok innej kępki
			x, z, dobre = los:NextNumber(-12.5, 12.5), los:NextNumber(-12.5, 12.5), true
			for _, m in miejsca do
				dobre = dobre and (m[1] - x) ^ 2 + (m[2] - z) ^ 2 > 64
			end
		until dobre
		table.insert(miejsca, { x, z })
		local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, los:NextNumber(0, 6.28), 0)
		KEPKI[rodzajKepki()](zdzbla, cf, ZIELENIE[los:NextInteger(1, #ZIELENIE)])
	end
	local t = suma(zdzbla, PUDELKO)
	gotowe(t, "Trawa" .. n, Enum.Material.LeafyGrass, "PedyPixel", folder)
	t.UsePartColor = false
	t.CanCollide = false
	t.CanQuery = false
	t.CastShadow = false
end

