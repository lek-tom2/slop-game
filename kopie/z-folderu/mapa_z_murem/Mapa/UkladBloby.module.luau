-- UkladBloby: układ mapy "stemplowane kształty" (generator A).
-- Mapa zaczyna płaska (poziom 0). Najpierw rezerwujemy polanę (duży równy kwadrat), potem
-- w losowych miejscach, z odstępami, stemplujemy kształty:
--  * wzgórze tarasowe: rdzeń +2, wokół niego pierścień +1 (szeroki na >= 1 kafelek) i dalsza plama +1,
--  * mesa: suma 2-3 nachodzących prostokątów +1 (proste ściany), czasem blok +2 na wierzchu,
--  * dolina albo dół: tak samo jak wzgórze, tylko w dół (-1, zwykle z rdzeniem -2),
--  * czasem grzbiet (+1) albo kanion (-1): kręta linia szeroka na 1-2 kafelki.
-- Kształty z jednej grupy mogą się stykać (masywy), z różnych grup dzielą je >= 2 kafelki poziomu 0.
-- Potem porządki: zakres poziomów, sąsiedzi różnią się najwyżej o 1, zalepione szczeliny,
-- bez pojedynczych kropek (najwyżej 2 celowe słupy/dziury) i każdy obszar da się połączyć rampą
-- (tył, rampa, przód w jednej linii, przód o poziom wyżej niż tył).
--   require(UkladBloby)(U, los) -> poziom (poziom[i][j] dla 1 <= i, j <= U.N)

local KIER = { { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } } -- co 90 stopni

return function(U, los)
	local N, MIN, MAX = U.N, U.MIN_POZIOM, U.MAX_POZIOM
	local s = N / 16 -- skala długości (1 dla mapy 16x16)
	local PAS = 2 -- tyle kafelków poziomu 0 zostaje między kształtami z różnych grup

	local function wMapie(i, j)
		return i >= 1 and i <= N and j >= 1 and j <= N
	end
	local function ile(a, b) -- losowa liczba z [a, b], przeskalowana do rozmiaru mapy
		return math.max(1, math.floor(los:NextNumber(a, b + 1) * s))
	end
	local function szansa(p)
		return los:NextNumber() < p
	end

	-- stemple: wl[i][j] = numer kształtu (0 = wolne), st[i][j] = poziom nadany przez kształt
	local wl, st = {}, {}
	for i = 1, N do
		wl[i] = table.create(N, 0)
		st[i] = table.create(N, 0)
	end
	local grupa, kafelki = {}, {} -- [nr] = grupa (kształty jednej grupy mogą się stykać), lista kafelków
	local polana = {} -- [i*100+j] = true: zarezerwowana duża równa łąka, kształty jej nie zajmują
	local function nowy(g)
		local nr = #grupa + 1
		grupa[nr] = g or nr
		kafelki[nr] = {}
		return nr
	end
	-- czy kafelek może dołączyć do kształtu nr: wolny, poza polaną i z dala od kształtów z innych grup
	local function wolny(nr, i, j)
		if not wMapie(i, j) or wl[i][j] ~= 0 or polana[i * 100 + j] then
			return false
		end
		for a = math.max(1, i - PAS), math.min(N, i + PAS) do
			for b = math.max(1, j - PAS), math.min(N, j + PAS) do
				local inny = wl[a][b]
				if inny ~= 0 and grupa[inny] ~= grupa[nr] then
					return false
				end
			end
		end
		return true
	end
	local function zajmij(nr, lista, p)
		for _, t in lista do
			wl[t[1]][t[2]] = nr
			st[t[1]][t[2]] = p
			table.insert(kafelki[nr], t)
		end
	end

	-- miejsce startu: losowy kafelek z wolnym kwadratem wokół (promień r);
	-- obok = kafelki kształtu, do którego nowy się dokleja (start r + 1 kafelków od niego)
	local function miejsce(nr, r, obok, wolno)
		wolno = wolno or function(a, b)
			return wolny(nr, a, b)
		end
		for _ = 1, 40 do
			local i, j
			if obok then
				local t = obok[los:NextInteger(1, #obok)]
				local d = KIER[los:NextInteger(1, 4)]
				i, j = t[1] + d[1] * (r + 1), t[2] + d[2] * (r + 1)
			else
				i, j = los:NextInteger(1 + r, N - r), los:NextInteger(1 + r, N - r)
			end
			local ok = true
			for a = i - r, i + r do
				for b = j - r, j + r do
					ok = ok and wolno(a, b)
				end
			end
			if ok then
				return i, j
			end
		end
		return nil
	end
	-- start kształtu z rdzeniem: najchętniej z wolnym kwadratem 5x5 (rdzeń ma gdzie urosnąć)
	local function miejsceNaTaras(nr, obok)
		local i, j = miejsce(nr, 2, obok)
		if not i then
			i, j = miejsce(nr, 1, obok)
		end
		return i, j
	end

	-- kręta ścieżka od (i, j): idzie prosto, czasem skręca o 90 stopni, tylko tam, gdzie wolno
	local function sciezka(i, j, dlugosc, skret, wolno)
		local lista, byl = { { i, j } }, { [i * 100 + j] = true }
		local d = los:NextInteger(1, 4)
		while #lista < dlugosc do
			local prawo, lewo = d % 4 + 1, (d + 2) % 4 + 1
			if szansa(0.5) then
				prawo, lewo = lewo, prawo
			end
			local dalej = false
			for _, d2 in (szansa(skret) and { prawo, d, lewo } or { d, prawo, lewo }) do
				local a, b = i + KIER[d2][1], j + KIER[d2][2]
				if not byl[a * 100 + b] and wolno(a, b) then
					i, j, d, dalej = a, b, d2, true
					break
				end
			end
			if not dalej then
				break
			end
			byl[i * 100 + j] = true
			table.insert(lista, { i, j })
		end
		return lista, byl
	end

	-- plama: losowy, zwarty i kanciasty kształt rosnący od kafelków startowych. Chętniej dokłada
	-- kafelki z wieloma sąsiadami w plamie (większa zwartość = mniej postrzępiona).
	-- Zwraca listę kafelków {i, j} i zbiór [i*100+j] = true.
	local function plama(start, rozmiar, zwartosc, wolno)
		local w, lista = {}, {}
		local kand, sas, poz = {}, {}, {} -- kandydaci, ich sąsiedzi w plamie, miejsce na liście
		local waga = { 1, zwartosc, zwartosc ^ 2, zwartosc ^ 3 }
		local function dodaj(i, j)
			local k = i * 100 + j
			w[k] = true
			table.insert(lista, { i, j })
			local p = poz[k]
			if p then -- wyjmij z kandydatów (zamiana z ostatnim)
				local ost = kand[#kand]
				kand[p], poz[ost] = ost, p
				kand[#kand], poz[k] = nil, nil
			end
			for _, d in KIER do
				local a, b = i + d[1], j + d[2]
				local k2 = a * 100 + b
				if poz[k2] then
					sas[k2] += 1
				elseif not w[k2] and wMapie(a, b) and wolno(a, b) then
					table.insert(kand, k2)
					poz[k2], sas[k2] = #kand, 1
				end
			end
		end
		for _, t in start do
			if not w[t[1] * 100 + t[2]] then
				dodaj(t[1], t[2])
			end
		end
		while #lista < rozmiar and #kand > 0 do
			local suma = 0
			for _, k in kand do
				suma += waga[sas[k]]
			end
			local r = los:NextNumber() * suma
			local wybor = kand[#kand]
			for _, k in kand do
				r -= waga[sas[k]]
				if r < 0 then
					wybor = k
					break
				end
			end
			dodaj(wybor // 100, wybor % 100)
		end
		return lista, w
	end

	-- wnętrze kształtu: kafelki, których 4 sąsiedzi też należą do kształtu
	local function wnetrze(lista, w)
		local l2, w2 = {}, {}
		for _, t in lista do
			local i, j = t[1], t[2]
			if w[(i + 1) * 100 + j] and w[(i - 1) * 100 + j] and w[i * 100 + j + 1] and w[i * 100 + j - 1] then
				table.insert(l2, t)
				w2[i * 100 + j] = true
			end
		end
		return l2, w2
	end
	-- rdzeń bez samotnych schodków: kafelek obrzeża (w kształcie, poza rdzeniem) bez sąsiada z obrzeża
	-- byłby pojedynczym stopniem; dziura w rdzeniu dołącza do rdzenia, a w innym razie rdzeń się cofa.
	-- r = zbiór kafelków rdzenia; zwraca listę kafelków rdzenia (pustą, gdy zostało mniej niż 2)
	local function wygladz(lista, w, r)
		local zmiana = true
		while zmiana do
			zmiana = false
			for _, t in lista do
				local k = t[1] * 100 + t[2]
				if not r[k] then
					local obrzeze, wRdzeniu = false, {}
					for _, d in KIER do
						local k2 = (t[1] + d[1]) * 100 + t[2] + d[2]
						if r[k2] then
							table.insert(wRdzeniu, k2)
						elseif w[k2] then
							obrzeze = true
						end
					end
					if not obrzeze and #wRdzeniu > 0 then
						if #wRdzeniu == 4 then
							r[k] = true
						else
							for _, k2 in wRdzeniu do
								r[k2] = nil
							end
						end
						zmiana = true
					end
				end
			end
		end
		local wynik = {}
		for _, t in lista do
			if r[t[1] * 100 + t[2]] then
				table.insert(wynik, t)
			end
		end
		return #wynik >= 2 and wynik or {}
	end
	-- kształt tarasowy: rdzeń (o poziom dalej od zera) otoczony pierścieniem szerokim na >= 1 kafelek.
	-- Rdzeń (rdzen kafelków) rośnie od szkieletu tylko tam, gdzie wokół, także po skosie, jest miejsce
	-- na pierścień; potem cały kształt rośnie o "dodatek" kafelków. Bez rdzenia to zwykła plama.
	-- Zwraca listę kafelków kształtu i listę kafelków rdzenia.
	local function taras(nr, szk, rdzen, dodatek, zwartosc)
		local function wolno(a, b)
			return wolny(nr, a, b)
		end
		local function zPierscieniem(a, b)
			for x = a - 1, a + 1 do
				for y = b - 1, b + 1 do
					if not wolny(nr, x, y) then
						return false
					end
				end
			end
			return true
		end
		local start = {}
		for _, t in szk do
			if not zPierscieniem(t[1], t[2]) then
				break
			end
			table.insert(start, t)
		end
		if rdzen < 2 or #start == 0 then
			return plama(szk, 3 * math.max(rdzen, 2) + 6 + dodatek, zwartosc, wolno), {}
		end
		local rdz, rw = plama(start, rdzen, 3, zPierscieniem)
		local byl, wokol = {}, {}
		for _, t in rdz do
			for x = t[1] - 1, t[1] + 1 do
				for y = t[2] - 1, t[2] + 1 do
					if not byl[x * 100 + y] then
						byl[x * 100 + y] = true
						table.insert(wokol, { x, y })
					end
				end
			end
		end
		local lista, w = plama(wokol, #wokol + dodatek, zwartosc, wolno)
		return lista, wygladz(lista, w, rw)
	end

	-- wzgórze tarasowe: plama +1, a w niej mniejsza plama +2
	local function wzgorze(obok, g)
		local nr = nowy(g)
		local i, j = miejsceNaTaras(nr, obok)
		if not i then
			return nil
		end
		local szk = sciezka(i, j, los:NextInteger(1, 3), 0.3, function(a, b)
			return wolny(nr, a, b)
		end)
		local lista, rdz = taras(nr, szk, szansa(0.9) and ile(5, 12) or 0, ile(1, 8), los:NextNumber(2.5, 5))
		if #lista < 5 then
			return nil
		end
		zajmij(nr, lista, 1)
		for _, t in rdz do
			st[t[1]][t[2]] = 2
		end
		return nr
	end

	-- dolina (wydłużona) albo dół (okrągły): plama -1, zwykle z rdzeniem -2
	local function dolina(obok, g)
		local nr = nowy(g)
		local i, j = miejsceNaTaras(nr, obok)
		if not i then
			return nil
		end
		local dol = szansa(0.45)
		local szk = sciezka(i, j, dol and 1 or ile(2, 4), 0.25, function(a, b)
			return wolny(nr, a, b)
		end)
		local rdzen = dol and (szansa(0.95) and ile(4, 8) or 0) or (szansa(0.85) and ile(5, 10) or 0)
		local lista, rdz = taras(nr, szk, rdzen, dol and ile(1, 5) or ile(2, 7), los:NextNumber(3, 6))
		if #lista < 4 then
			return nil
		end
		zajmij(nr, lista, -1)
		for _, t in rdz do
			st[t[1]][t[2]] = -2
		end
		return nr
	end

	-- mesa: suma 2-3 nachodzących prostokątów +1, czasem prostokątny blok +2 we wnętrzu
	local function mesa(obok, g)
		local nr = nowy(g)
		local i0, j0 = miejsce(nr, 2, obok)
		if not i0 then
			return nil
		end
		local w, lista = {}, {}
		-- dokłada prostokąt a x b od (i1, j1), jeśli cały jest wolny i daje co najmniej "min" nowych kafelków
		local function prostokat(i1, j1, a, b, min)
			local nowe = 0
			for x = i1, i1 + a - 1 do
				for y = j1, j1 + b - 1 do
					if not w[x * 100 + y] then
						if not wolny(nr, x, y) then
							return false
						end
						nowe += 1
					end
				end
			end
			if nowe < min then
				return false
			end
			for x = i1, i1 + a - 1 do
				for y = j1, j1 + b - 1 do
					if not w[x * 100 + y] then
						w[x * 100 + y] = true
						table.insert(lista, { x, y })
					end
				end
			end
			return true
		end
		for _ = 1, 10 do
			local a, b = ile(4, 7), ile(3, 6)
			if szansa(0.5) then
				a, b = b, a
			end
			if prostokat(i0 - los:NextInteger(0, a - 1), j0 - los:NextInteger(0, b - 1), a, b, 1) then
				break
			end
		end
		if #lista == 0 then
			return nil
		end
		for _ = 1, los:NextInteger(1, 2) do
			for _ = 1, 12 do
				local t = lista[los:NextInteger(1, #lista)]
				local a, b = ile(2, 5), ile(3, 6)
				if szansa(0.5) then
					a, b = b, a
				end
				if prostokat(t[1] - los:NextInteger(0, a - 1), t[2] - los:NextInteger(0, b - 1), a, b, 2) then
					break
				end
			end
		end
		zajmij(nr, lista, 1)
		if szansa(0.8) then
			local wn, wnw = wnetrze(lista, w)
			for _ = 1, (#wn >= 2 and 20 or 0) do
				local t = wn[los:NextInteger(1, #wn)]
				local a, b = ile(2, 5), ile(2, 5)
				if szansa(0.5) then
					a, b = b, a
				end
				local i1, j1 = t[1] - los:NextInteger(0, a - 1), t[2] - los:NextInteger(0, b - 1)
				local r, ok = {}, true
				for x = i1, i1 + a - 1 do
					for y = j1, j1 + b - 1 do
						ok = ok and wnw[x * 100 + y] == true
						r[x * 100 + y] = true
					end
				end
				if ok then
					for _, t2 in wygladz(lista, w, r) do
						st[t2[1]][t2[2]] = 2
					end
					break
				end
			end
		end
		return nr
	end

	-- grzbiet (+1) albo kanion (-1): kręta linia szeroka na 1-2 kafelki
	local function linia(z, obok, g)
		local nr = nowy(g)
		local function wolno(a, b) -- linia nie idzie brzegiem mapy
			return a > 1 and a < N and b > 1 and b < N and wolny(nr, a, b)
		end
		local i, j = miejsce(nr, 0, obok, wolno)
		if not i then
			return nil
		end
		local lista, byl = sciezka(i, j, ile(6, 13), 0.3, wolno)
		if #lista < 4 then
			return nil
		end
		if szansa(0.5) then -- druga warstwa z lewej strony linii
			local bok = {}
			for k = 1, #lista - 1 do
				local a, b = lista[k], lista[k + 1]
				local x, y = a[1] - (b[2] - a[2]), a[2] + (b[1] - a[1])
				if not byl[x * 100 + y] and wolno(x, y) then
					byl[x * 100 + y] = true
					table.insert(bok, { x, y })
				end
			end
			for _, t in bok do
				table.insert(lista, t)
			end
		end
		zajmij(nr, lista, z)
		return nr
	end

	-- przepis tej mapy (każda trochę inna): ile mes, wzgórz i dolin
	local styl = los:NextInteger(1, 4)
	local mes, wzg, dol
	if styl == 1 then -- wyżyna
		mes, wzg, dol = 2, 1, 2
	elseif styl == 2 then -- wzgórza
		mes, wzg, dol = los:NextInteger(0, 1), 3, 2
	elseif styl == 3 then -- doliny
		mes, wzg, dol = 1, 1, 3
	else -- mieszanka
		mes, wzg, dol = 1, 2, 2
	end
	local talia = {} -- rodzaje kształtów tej mapy (z powtórzeniami)
	for _ = 1, mes do
		table.insert(talia, "mesa")
	end
	for _ = 1, wzg do
		table.insert(talia, "wzgorze")
	end
	for _ = 1, dol do
		table.insert(talia, "dolina")
	end
	local function razy(n) -- więcej kształtów na większej mapie
		return math.floor(n * s + los:NextNumber())
	end
	-- kolejka: najpierw mesy (potrzebują miejsca na prostokąty), reszta w losowej kolejności
	local kolejka = {}
	for _ = 1, razy(wzg) do
		table.insert(kolejka, "wzgorze")
	end
	for _ = 1, razy(dol) do
		table.insert(kolejka, "dolina")
	end
	if szansa(0.45) then
		table.insert(kolejka, szansa(0.5) and "grzbiet" or "kanion")
	end
	for k = #kolejka, 2, -1 do
		local m = los:NextInteger(1, k)
		kolejka[k], kolejka[m] = kolejka[m], kolejka[k]
	end
	for _ = 1, razy(mes) do
		table.insert(kolejka, 1, "mesa")
	end
	local gore, dolu = {}, {} -- postawione kształty (do doklejania)
	-- stawia kształt; z szansą "doklej" przykleja go do już stojącego kształtu z tej samej listy
	local function postaw(f, lista, doklej)
		local obok, g
		if #lista > 0 and szansa(doklej) then
			local inny = lista[los:NextInteger(1, #lista)]
			obok, g = kafelki[inny], grupa[inny]
		end
		local nr = f(obok, g)
		if nr then
			table.insert(lista, nr)
		end
	end
	local function stawiaj(typ)
		if typ == "mesa" then
			postaw(mesa, gore, 0.2)
		elseif typ == "wzgorze" then
			postaw(wzgorze, gore, 0.45)
		elseif typ == "dolina" then
			postaw(dolina, dolu, 0.35)
		else
			local z = typ == "grzbiet" and 1 or -1
			postaw(function(obok, g)
				return linia(z, obok, g)
			end, z > 0 and gore or dolu, 0.6)
		end
	end
	-- polany: kwadraty równego terenu, żeby zawsze było gdzie biegać z hordą za plecami
	for _ = 1, razy(1) do
		local bok = ile(4, 6)
		local i0, j0 = los:NextInteger(3, N - bok - 1), los:NextInteger(3, N - bok - 1)
		for x = i0, i0 + bok - 1 do
			for y = j0, j0 + bok - 1 do
				polana[x * 100 + y] = true
			end
		end
	end
	for _, typ in kolejka do
		stawiaj(typ)
	end
	-- dokładanie kształtów z talii, aż kształty zajmą wylosowaną część mapy
	local cel = N * N * los:NextNumber(0.5, 0.6)
	for _ = 1, 8 do
		local zajete = 0
		for i = 1, N do
			for j = 1, N do
				zajete += wl[i][j] ~= 0 and 1 or 0
			end
		end
		if zajete >= cel then
			break
		end
		stawiaj(talia[los:NextInteger(1, #talia)])
	end

	local poziom = {}
	for i = 1, N do
		poziom[i] = table.clone(st[i])
	end

	-- zasady: poziom w zakresie, 4-sąsiedzi różnią się najwyżej o 1 (zmienia się ten dalszy od zera)
	local function napraw()
		for i = 1, N do
			for j = 1, N do
				poziom[i][j] = math.clamp(poziom[i][j], MIN, MAX)
			end
		end
		local zmiana = true
		while zmiana do
			zmiana = false
			for i = 1, N do
				for j = 1, N do
					for d = 1, 2 do
						local a, b = i + KIER[d][1], j + KIER[d][2]
						local p = poziom[i][j]
						if wMapie(a, b) and math.abs(p - poziom[a][b]) > 1 then
							local q = poziom[a][b]
							if math.abs(p) >= math.abs(q) then
								poziom[i][j] = p - math.sign(p)
							end
							if math.abs(q) >= math.abs(p) then
								poziom[a][b] = q - math.sign(q)
							end
							zmiana = true
						end
					end
				end
			end
		end
	end
	-- czy poziom p na (i, j) zgadza się z 4 sąsiadami
	local function pasuje(i, j, p)
		for _, d in KIER do
			local a, b = i + d[1], j + d[2]
			if wMapie(a, b) and math.abs(poziom[a][b] - p) > 1 then
				return false
			end
		end
		return true
	end
	-- szczeliny: kafelek ściśnięty z dwóch stron (lewo-prawo albo góra-dół) kafelkami o poziom dalej
	-- od zera dostaje ich poziom (o ile pasuje); kształty się sklejają zamiast cienkich pasków
	local function zalep()
		for i = 1, N do
			for j = 1, N do
				local p = poziom[i][j]
				for d = 1, 2 do
					local a1, b1, a2, b2 = i - KIER[d][1], j - KIER[d][2], i + KIER[d][1], j + KIER[d][2]
					if wMapie(a1, b1) and wMapie(a2, b2) then
						local q = poziom[a1][b1]
						if q == poziom[a2][b2] and math.abs(q) > math.abs(p) and math.abs(q - p) == 1 and pasuje(i, j, q) then
							poziom[i][j] = q
							break
						end
					end
				end
			end
		end
	end
	-- kropki: kafelek inny niż wszyscy sąsiedzi. Gdy sąsiedzi są równi, dostaje ich poziom;
	-- gdy to samotny schodek (sąsiedzi i wyżej, i niżej), sąsiedzi dalsi od zera schodzą do niego
	local function bezKropek(zostaw)
		for i = 1, N do
			for j = 1, N do
				if not zostaw[i * 100 + j] then
					local p, q, rozni, kropka, dalsi = poziom[i][j], nil, false, true, {}
					for _, d in KIER do
						local a, b = i + d[1], j + d[2]
						if wMapie(a, b) then
							local r = poziom[a][b]
							if r == p then
								kropka = false
								break
							end
							rozni = rozni or (q ~= nil and r ~= q)
							q = r
							if math.abs(r) > math.abs(p) then
								table.insert(dalsi, { a, b })
							end
						end
					end
					if kropka and q ~= nil and not rozni then
						poziom[i][j] = q
					elseif kropka and rozni and p ~= 0 then
						local ok = true
						for _, t in dalsi do
							ok = ok and pasuje(t[1], t[2], p)
						end
						for _, t in (ok and dalsi or {}) do
							poziom[t[1]][t[2]] = p
						end
					end
				end
			end
		end
	end

	napraw()
	zalep()
	zalep()
	bezKropek({})
	bezKropek({})

	-- celowe słupy i dziury (0-2 na mapę): pojedynczy kafelek w środku równego terenu
	local celowe = {}
	for _ = 1, los:NextInteger(0, 2) do
		for _ = 1, 30 do
			local i, j = los:NextInteger(3, N - 2), los:NextInteger(3, N - 2)
			local p, rowno = poziom[i][j], true
			for a = i - 2, i + 2 do
				for b = j - 2, j + 2 do
					rowno = rowno and poziom[a][b] == p
				end
			end
			local q = p + ((p > 0 or (p == 0 and szansa(0.6))) and 1 or -1)
			if rowno and not polana[i * 100 + j] and math.abs(q) > math.abs(p) and q >= MIN and q <= MAX then
				poziom[i][j] = q
				celowe[i * 100 + j] = true
				break
			end
		end
	end

	-- rampy: każdy obszar (spójny kawałek jednego poziomu) musi się dać połączyć z resztą rampą
	-- (tył, rampa, przód w linii; przód o 1 wyżej niż tył, rampa na poziomie tyłu albo przodu)
	local function odciete()
		local nr, rozm, ileOb = {}, {}, 0
		for i = 1, N do
			nr[i] = table.create(N, 0)
		end
		for i = 1, N do
			for j = 1, N do
				if nr[i][j] == 0 then
					ileOb += 1
					nr[i][j] = ileOb
					local stos, n = { { i, j } }, 0
					while #stos > 0 do
						local t = table.remove(stos)
						n += 1
						for _, d in KIER do
							local a, b = t[1] + d[1], t[2] + d[2]
							if wMapie(a, b) and nr[a][b] == 0 and poziom[a][b] == poziom[i][j] then
								nr[a][b] = ileOb
								table.insert(stos, { a, b })
							end
						end
					end
					rozm[ileOb] = n
				end
			end
		end
		local ojciec = {}
		for r = 1, ileOb do
			ojciec[r] = r
		end
		local function korzen(x)
			while ojciec[x] ~= x do
				ojciec[x] = ojciec[ojciec[x]]
				x = ojciec[x]
			end
			return x
		end
		for i = 1, N do
			for j = 1, N do
				for _, d in KIER do
					local bi, bj, fi, fj = i - d[1], j - d[2], i + d[1], j + d[2]
					if wMapie(bi, bj) and wMapie(fi, fj) then
						local pb, pf, pr = poziom[bi][bj], poziom[fi][fj], poziom[i][j]
						if pf == pb + 1 and (pr == pb or pr == pf) then
							local x, y = korzen(nr[bi][bj]), korzen(nr[fi][fj])
							if x ~= y then
								ojciec[x] = y
							end
						end
					end
				end
			end
		end
		local glowny = 1
		for r = 2, ileOb do
			if rozm[r] > rozm[glowny] then
				glowny = r
			end
		end
		glowny = korzen(glowny)
		local zle = {}
		for i = 1, N do
			for j = 1, N do
				if korzen(nr[i][j]) ~= glowny then
					table.insert(zle, { i, j })
				end
			end
		end
		return zle
	end
	-- odcięty obszar schodzi o poziom bliżej zera (odcięte 0 przyjmuje poziom sąsiada), aż wszystko się łączy
	for _ = 1, 12 do
		bezKropek(celowe)
		napraw()
		local zle = odciete()
		if #zle == 0 then
			break
		end
		local nowe = {}
		for k, t in zle do
			local p = poziom[t[1]][t[2]]
			nowe[k] = p - math.sign(p)
			if p == 0 then
				for _, d in KIER do
					local a, b = t[1] + d[1], t[2] + d[2]
					if wMapie(a, b) and poziom[a][b] ~= 0 then
						nowe[k] = poziom[a][b]
					end
				end
			end
		end
		for k, t in zle do
			poziom[t[1]][t[2]] = nowe[k]
		end
		napraw()
	end
	napraw()
	return poziom
end
