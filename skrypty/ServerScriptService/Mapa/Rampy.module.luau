-- Mapa.Rampy: rampy między poziomami terenu i sprawdzanie, czy na każdy kafelek da się dojść.
--   Rampy.generuj(U, poziom, los) -> rampy, poziom, staty
--   Rampy.sprawdz(U, poziom, rampy) -> bledy (lista napisów; pusta = wszystko dobrze)
-- Łańcuch rampy to prosta linia 1 kafelka (wznosi się o KROK) albo 2 kafelków (po KROK/2), która
-- wchodzi dokładnie o 1 poziom. Tuż za nim leży płaski kafelek na dolnym poziomie (B), tuż przed nim
-- płaski kafelek na górnym (F). Kafelek-rampa mógł być wcześniej na dolnym albo na górnym poziomie.
-- Graf chodzenia: płaskie kafelki; sąsiedzi na tym samym poziomie są połączeni, a każdy łańcuch łączy
-- swoje B z F (wejście na rampę z boku się nie liczy). Ten graf musi być spójny.
-- rampy[i*100+j] = { nisko, wysoko, di, dj }: cały kafelek to pochylnia rosnąca w stronę (di, dj).
-- Kafelek-rampa dostaje poziom = nisko / KROK. Gdy jakiegoś obszaru nie da się połączyć żadną rampą,
-- obszar przyjmuje poziom sąsiada (naprawa). generuj zmienia tabelę poziom w miejscu i ją zwraca.
-- staty: naprawy, zmienione (kafelki ruszone przez naprawy), krotkie, dlugie, szerokie, kafelki, proby
local Rampy = {}

local KIER = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local SZANSA_DLUGIEJ = 0.5 -- jak często wolimy długą, łagodną rampę (2 kafelki), gdy jest miejsce
local SZANSA_SZEROKIEJ = 0.25 -- jak często próbujemy poszerzyć rampę do 2 kafelków wszerz
local PAR_NA_RAMPE = 7 -- na granicy dwóch obszarów mniej więcej jedna rampa na tyle par kafelków
local MIN_ODSTEP = 3 -- dodatkowe rampy stoją co najmniej tyle kafelków od innych
local PONOWIENIA = 2 -- tyle razy łączymy od nowa (najpierw zablokowane miejsca), zanim coś naprawimy
local MAX_PROB = 40 -- awaryjny limit prób (potem cała mapa na jednym poziomie)

local function tasuj(t, los)
	for n = #t, 2, -1 do
		local m = los:NextInteger(1, n)
		t[n], t[m] = t[m], t[n]
	end
	return t
end

local function parKlucz(r1, r2) -- para obszarów bez względu na kolejność
	return math.min(r1, r2) * 4096 + math.max(r1, r2)
end

function Rampy.generuj(U, poziom, los)
	local N, K, MINP, MAXP = U.N, U.KROK, U.MIN_POZIOM, U.MAX_POZIOM
	local NN = N * N
	local staty = { naprawy = 0, poprawki = 0, proby = 0, awarie = 0 }

	-- kafelek (i, j) ma w środku numer id = (i - 1) * N + j
	local function nr(i, j)
		if i >= 1 and i <= N and j >= 1 and j <= N then
			return (i - 1) * N + j
		end
		return nil
	end
	local iOd, jOd, sasiedzi = table.create(NN, 0), table.create(NN, 0), table.create(NN)
	for i = 1, N do
		for j = 1, N do
			local id = (i - 1) * N + j
			iOd[id], jOd[id] = i, j
			local s = {}
			for _, d in KIER do
				local u = nr(i + d[1], j + d[2])
				if u then
					table.insert(s, u)
				end
			end
			sasiedzi[id] = s
		end
	end

	-- poziomy jako liczby całkowite; na wszelki wypadek wymuszamy niezmiennik (obniżamy za wysokie)
	local lv = table.create(NN, 0)
	for id = 1, NN do
		local w = poziom[iOd[id]]
		lv[id] = math.clamp(math.floor((tonumber(w and w[jOd[id]]) or 0) + 0.5), MINP, MAXP)
	end
	local poprawione = {}
	repeat
		local zmiana = false
		for id = 1, NN do
			for _, u in sasiedzi[id] do
				if lv[id] > lv[u] + 1 then
					lv[id] = lv[u] + 1
					poprawione[id] = true
					zmiana = true
				end
			end
		end
	until not zmiana
	for _ in poprawione do
		staty.poprawki += 1
	end
	local lv0 = table.clone(lv) -- do policzenia, ile kafelków zmieniły naprawy

	-- stan jednej próby
	local reg, regIle, regRozm -- obszary: spójne kawałki jednego poziomu, ich liczba i rozmiary
	local kand, kandKlucz, ileKand -- możliwe łańcuchy (zależą tylko od poziomów); ile obsługuje obszar
	local rampa, rez, laczenia, lancuchy -- [id] = nr łańcucha; ile łańcuchów ma tu B/F; połączone kafelki
	local lab, uf, zyw, ileSkl -- składowe grafu chodzenia: etykieta kafelka (rampa: 0), łączenie
	local budzet -- etykiet, żywe kafelki w składowej, liczba składowych; budzet: ile pełnych sprawdzeń
	local pilne -- kafelki, które w tej próbie nie dały się połączyć (ich łańcuchy idą na początek)

	local function liczObszary()
		reg, regIle, regRozm = table.create(NN, 0), 0, {}
		local stos = {}
		for s = 1, NN do
			if reg[s] == 0 then
				regIle += 1
				reg[s] = regIle
				local n, top = 0, 1
				stos[1] = s
				while top > 0 do
					local t = stos[top]
					top -= 1
					n += 1
					for _, u in sasiedzi[t] do
						if reg[u] == 0 and lv[u] == lv[t] then
							reg[u] = regIle
							top += 1
							stos[top] = u
						end
					end
				end
				regRozm[regIle] = n
			end
		end
	end

	local function kKlucz(b, k, L)
		return b * 8 + (k - 1) * 2 + L
	end

	-- każda linia B, T (1 albo 2 kafelki), F: B na poziomie a, F na a+1, kafelki T na a albo a+1
	local function liczKandydatow()
		kand, kandKlucz, ileKand = {}, {}, table.create(regIle, 0)
		for b = 1, NN do
			local i, j, a = iOd[b], jOd[b], lv[b]
			for k, d in KIER do
				local di, dj = d[1], d[2]
				for L = 1, 2 do
					local f = nr(i + (L + 1) * di, j + (L + 1) * dj)
					if f and lv[f] == a + 1 then
						local T = {}
						for s = 1, L do
							local t = (i + s * di - 1) * N + j + s * dj
							if lv[t] == a or lv[t] == a + 1 then
								table.insert(T, t)
							end
						end
						if #T == L then
							-- boki rampy (kafelki obok, prostopadle); kara, gdy bok jest na innym poziomie
							local boki, kara = {}, 0
							for _, t in T do
								for znak = -1, 1, 2 do
									local u = nr(iOd[t] + znak * dj, jOd[t] + znak * di)
									if u then
										table.insert(boki, u)
										if lv[u] < a or lv[u] > a + 1 then
											kara += 1
										end
									end
								end
							end
							if L == 2 and lv[T[1]] > lv[T[2]] then
								kara += 0.5 -- zygzak (góra, dół) też jest dobry, ale wolimy zwykłe
							end
							-- obszary, które łańcuch obsługuje: obszar B, obszar F i obszary, które w całości
							-- staną się rampą (znikną z grafu)
							local obsl, wT = { reg[b], reg[f] }, {}
							for _, t in T do
								local r = reg[t]
								wT[r] = (wT[r] or 0) + 1
								if wT[r] == regRozm[r] then
									table.insert(obsl, r)
								end
							end
							for _, r in obsl do
								ileKand[r] += 1
							end
							local c = {
								B = b, F = f, T = T, L = L, k = k, di = di, dj = dj, a = a, boki = boki, kara = kara,
								si = i + (L + 1) * di / 2, sj = j + (L + 1) * dj / 2, -- środek rampy
								para = parKlucz(reg[b], reg[f]), obsl = obsl,
							}
							table.insert(kand, c)
							kandKlucz[kKlucz(b, k, L)] = c
						end
					end
				end
			end
		end
	end

	-- czy łańcuch można postawić: końce płaskie, kafelki wolne, obok nie stoi cudza rampa
	-- (wyjątek: partner, czyli druga połowa szerokiej rampy)
	local function wolny(c, partner)
		if rampa[c.B] or rampa[c.F] then
			return false
		end
		for _, t in c.T do
			if rampa[t] or rez[t] > 0 then
				return false
			end
		end
		for _, u in c.boki do
			local r = rampa[u]
			if r and r ~= partner then
				return false
			end
		end
		return true
	end

	local function postaw(c, partner)
		local n = #lancuchy + 1
		lancuchy[n] = { c = c, partner = partner }
		for _, t in c.T do
			rampa[t] = n
		end
		rez[c.B] += 1
		rez[c.F] += 1
		table.insert(laczenia[c.B], c.F)
		table.insert(laczenia[c.F], c.B)
		return n
	end

	local function zdejmij(n) -- cofa ostatnio postawiony łańcuch
		local c = lancuchy[n].c
		for _, t in c.T do
			rampa[t] = nil
		end
		rez[c.B] -= 1
		rez[c.F] -= 1
		table.remove(laczenia[c.B])
		table.remove(laczenia[c.F])
		lancuchy[n] = nil
	end

	-- pełne liczenie składowych grafu chodzenia (BFS): etykiety (rampy mają 0), liczba, rozmiary
	local function etykietuj()
		local l, rozm, ile = table.create(NN, 0), {}, 0
		local stos = {}
		for s = 1, NN do
			if l[s] == 0 and not rampa[s] then
				ile += 1
				l[s] = ile
				local n, top = 0, 1
				stos[1] = s
				while top > 0 do
					local t = stos[top]
					top -= 1
					n += 1
					local h = lv[t]
					for _, u in sasiedzi[t] do
						if l[u] == 0 and lv[u] == h and not rampa[u] then
							l[u] = ile
							top += 1
							stos[top] = u
						end
					end
					for _, u in laczenia[t] do
						if l[u] == 0 then
							l[u] = ile
							top += 1
							stos[top] = u
						end
					end
				end
				rozm[ile] = n
			end
		end
		return l, ile, rozm
	end

	local function przyjmij(l, ile, rozm)
		lab, ileSkl, zyw = l, ile, rozm
		uf = table.create(ile, 0)
		for s = 0, ile do
			uf[s] = s
		end
	end

	local function znajdz(s) -- składowa = korzeń etykiety (łączenie zbiorów); rampa: 0
		while uf[s] ~= s do
			uf[s] = uf[uf[s]]
			s = uf[s]
		end
		return s
	end

	local function skladowe() -- kafelki każdej składowej i największa składowa
		local zbiory, korzenie = {}, {}
		for t = 1, NN do
			if lab[t] > 0 then
				local r = znajdz(lab[t])
				if not zbiory[r] then
					zbiory[r] = {}
					table.insert(korzenie, r)
				end
				zbiory[r][t] = true
			end
		end
		local najw = korzenie[1]
		for _, r in korzenie do
			if zyw[r] > zyw[najw] then
				najw = r
			end
		end
		return zbiory, korzenie, najw
	end

	-- szybki test: czy zdjęcie kafelków bloku niczego nie rozetnie. Sąsiedzi bloku z tego samego
	-- poziomu muszą się łączyć ze sobą w oknie 3x3 wokół bloku (bez bloku i bez ramp).
	local function wBloku(blok, u)
		return blok[1] == u or blok[2] == u
	end
	local function calyBlok(blok)
		local h = lv[blok[1]]
		local S = {}
		for _, t in blok do
			for _, u in sasiedzi[t] do
				if lv[u] == h and not rampa[u] and not wBloku(blok, u) then
					table.insert(S, u)
				end
			end
		end
		if #S <= 1 then
			return true
		end
		local byl, stos = { [S[1]] = true }, { S[1] }
		while #stos > 0 do
			local t = table.remove(stos)
			for _, u in sasiedzi[t] do
				if not byl[u] and lv[u] == h and not rampa[u] and not wBloku(blok, u) then
					local wOknie = false
					for _, b in blok do
						if math.abs(iOd[u] - iOd[b]) <= 1 and math.abs(jOd[u] - jOd[b]) <= 1 then
							wOknie = true
						end
					end
					if wOknie then
						byl[u] = true
						table.insert(stos, u)
					end
				end
			end
		end
		for _, u in S do
			if not byl[u] then
				return false
			end
		end
		return true
	end
	local function lokalnie(c)
		local T = c.T
		if T[2] and lv[T[1]] == lv[T[2]] then
			return calyBlok(T)
		end
		for _, t in T do
			if not calyBlok({ t }) then
				return false
			end
		end
		return true
	end

	-- stawia łańcuch, jeśli niczego nie rozcina: szybki test w otoczeniu, a gdy ten nie wystarczy,
	-- pełne liczenie składowych (najwyżej "budzet" razy); zwraca nr łańcucha albo nil
	local function sprobuj(c, partner)
		if lokalnie(c) then
			local n = postaw(c, partner)
			for _, t in c.T do
				local r = znajdz(lab[t])
				zyw[r] -= 1
				if zyw[r] == 0 then
					ileSkl -= 1 -- cała składowa stała się rampą
				end
				lab[t] = 0
			end
			local rb, rf = znajdz(lab[c.B]), znajdz(lab[c.F])
			if rb ~= rf then
				uf[rb] = rf
				zyw[rf] += zyw[rb]
				ileSkl -= 1
			end
			return n
		end
		if budzet <= 0 then
			return nil
		end
		budzet -= 1
		-- liczba składowych ma spaść dokładnie o to, co łańcuch połączył (i o składowe, które w całości
		-- stały się rampą); więcej składowych = coś się rozpadło
		local oczek, ubytek = ileSkl, {}
		if znajdz(lab[c.B]) ~= znajdz(lab[c.F]) then
			oczek -= 1
		end
		for _, t in c.T do
			local r = znajdz(lab[t])
			ubytek[r] = (ubytek[r] or 0) + 1
		end
		for r, u in ubytek do
			if zyw[r] == u then
				oczek -= 1
			end
		end
		local n = postaw(c, partner)
		local l2, ile2, rozm2 = etykietuj()
		if ile2 == oczek then
			przyjmij(l2, ile2, rozm2)
			return n
		end
		zdejmij(n)
		return nil
	end

	local function eliminuje(c) -- czy kafelki rampy pokryją całą składową (zniknie z grafu)
		local r1, t2 = znajdz(lab[c.T[1]]), c.T[2]
		if not t2 then
			return zyw[r1] == 1
		end
		local r2 = znajdz(lab[t2])
		if r1 == r2 then
			return zyw[r1] == 2
		end
		return zyw[r1] == 1 or zyw[r2] == 1
	end

	-- łączenie składowych (jak w algorytmie Kruskala): najpierw łańcuchy kafelków pilnych, potem obszarów,
	-- które mają najmniej możliwości, w losowej kolejności (wylosowana długość i równe boki na przód).
	-- Zostaje każdy łańcuch, który łączy dwie składowe albo usuwa całą, i niczego nie rozcina.
	-- Zwraca liczbę składowych.
	local function lacz()
		rampa, rez, lancuchy, laczenia = {}, table.create(NN, 0), {}, table.create(NN)
		for id = 1, NN do
			laczenia[id] = {}
		end
		local pilnyObszar, chceL = {}, {}
		for t in pilne do
			pilnyObszar[reg[t]] = true
		end
		for r = 1, regIle do
			chceL[r] = los:NextNumber() < SZANSA_DLUGIEJ and 2 or 1
		end
		local klucz, kolejnosc = {}, table.create(#kand)
		for n, c in kand do
			local r, pilnych = c.obsl[1], 0
			for _, r2 in c.obsl do
				if ileKand[r2] < ileKand[r] then
					r = r2
				end
				if pilnyObszar[r2] then
					pilnych += 1
				end
			end
			klucz[c] = ileKand[r] * 10 - pilnych * 1000 + (c.L == chceL[r] and 0 or 4) + math.min(c.kara, 3)
				+ los:NextNumber() * 2
			kolejnosc[n] = c
		end
		table.sort(kolejnosc, function(x, y)
			return klucz[x] < klucz[y]
		end)
		przyjmij(etykietuj())
		budzet = 2 * N
		for _ = 1, 2 do -- w drugim przejściu łańcuch, który wcześniej coś rozcinał, może już przejść
			for _, c in kolejnosc do
				if ileSkl == 1 then
					return 1
				end
				if (znajdz(lab[c.B]) ~= znajdz(lab[c.F]) or eliminuje(c)) and wolny(c, nil) then
					sprobuj(c, nil)
				end
			end
		end
		return ileSkl
	end

	local function odstep(c) -- odległość (w kafelkach) od najbliższej postawionej rampy
		local m = 99
		for _, l in lancuchy do
			local o = math.max(math.abs(l.c.si - c.si), math.abs(l.c.sj - c.sj))
			if o < m then
				m = o
			end
		end
		return m
	end

	-- wybiera z listy najlepszego kandydata (losowo; wolimy wylosowaną długość, odstęp od innych ramp
	-- i równe boki) i stawia go, jeśli nic się nie rozpada; zwraca nr łańcucha albo nil
	local function wybierzIPostaw(lista, minOdstep)
		local chceL = los:NextNumber() < SZANSA_DLUGIEJ and 2 or 1
		local zostalo, pkt = {}, {}
		for _, c in lista do
			local o = odstep(c)
			if o >= minOdstep then
				table.insert(zostalo, c)
				table.insert(pkt, (c.L == chceL and 10 or 0) + math.min(o, 6) * 0.5 - c.kara + los:NextNumber() * 2)
			end
		end
		while #zostalo > 0 do
			local best = 1
			for n = 2, #zostalo do
				if pkt[n] > pkt[best] then
					best = n
				end
			end
			local n = sprobuj(zostalo[best], nil)
			if n then
				return n
			end
			local ost = #zostalo
			zostalo[best], pkt[best] = zostalo[ost], pkt[ost]
			zostalo[ost], pkt[ost] = nil, nil
		end
		return nil
	end

	-- naprawa: kafelki z listy dostają poziom h, a reszta tylko tyle, ile trzeba, żeby sąsiedzi dalej
	-- różnili się najwyżej o 1 (|poziom - h| <= odległość od listy); zwraca liczbę zmienionych kafelków
	local function stozek(lista, h, zastosuj)
		local odl = table.create(NN, -1)
		local kolejka = table.clone(lista)
		for _, t in lista do
			odl[t] = 0
		end
		local g = 1
		while g <= #kolejka do
			local t = kolejka[g]
			g += 1
			for _, u in sasiedzi[t] do
				if odl[u] < 0 then
					odl[u] = odl[t] + 1
					table.insert(kolejka, u)
				end
			end
		end
		local zmian = 0
		for t = 1, NN do
			local v = math.clamp(lv[t], h - odl[t], h + odl[t])
			if v ~= lv[t] then
				zmian += 1
				if zastosuj then
					lv[t] = v
				end
			end
		end
		return zmian
	end

	-- składowa (albo obszar), której nie da się połączyć: jeden z jej obszarów przyjmuje poziom
	-- sąsiedniego obszaru spoza niej; wybieramy zmianę, która rusza najmniej kafelków
	local function napraw(w) -- w[id] = true dla kafelków składowej
		local obszary = {}
		for t in w do
			obszary[reg[t]] = true
		end
		local najLista, najH, najKoszt = nil, nil, math.huge
		for r = 1, regIle do
			if obszary[r] then
				local lista, poziomy = {}, {}
				for t = 1, NN do
					if reg[t] == r then
						table.insert(lista, t)
						for _, u in sasiedzi[t] do
							if not obszary[reg[u]] then
								poziomy[lv[u]] = true
							end
						end
					end
				end
				for h = MINP, MAXP do
					if poziomy[h] and h ~= lv[lista[1]] then
						local koszt = stozek(lista, h, false) + los:NextNumber() * 0.5
						if koszt < najKoszt then
							najLista, najH, najKoszt = lista, h, koszt
						end
					end
				end
			end
		end
		if najLista then
			stozek(najLista, najH, true)
			staty.naprawy += 1
		end
	end

	local function naprawWiele(zbiory) -- pomija zbiory, które ruszyła już wcześniejsza naprawa
		local przed = table.clone(lv)
		for _, w in zbiory do
			local ruszony = false
			for t in w do
				if lv[t] ~= przed[t] then
					ruszony = true
					break
				end
			end
			if not ruszony then
				napraw(w)
			end
		end
	end

	local function zapisz(rampy) -- poziomy (po naprawach) i rampy z powrotem do tabeli poziom
		for id = 1, NN do
			local i = iOd[id]
			poziom[i] = poziom[i] or {}
			poziom[i][jOd[id]] = lv[id]
		end
		for klucz, r in rampy do
			poziom[klucz // 100][klucz % 100] = r[1] / K
		end
		staty.zmienione = 0
		for id = 1, NN do
			if lv[id] ~= lv0[id] then
				staty.zmienione += 1
			end
		end
	end

	for proba = 1, MAX_PROB do
		staty.proby = proba
		liczObszary()
		liczKandydatow()

		-- 1) obszar, którego nie obsługuje żaden możliwy łańcuch: naprawa i następna próba
		if regIle > 1 then
			local ma, zle = {}, {}
			for _, c in kand do
				for _, r in c.obsl do
					ma[r] = true
				end
			end
			for r = 1, regIle do
				if not ma[r] then
					local w = {}
					for t = 1, NN do
						if reg[t] == r then
							w[t] = true
						end
					end
					table.insert(zle, w)
				end
			end
			if #zle > 0 then
				naprawWiele(zle)
				continue
			end
		end

		-- 2) łączenie; gdy osobno zostają 1-2 kawałki, ich kafelki stają się pilne i łączymy od nowa
		-- (przy większej liczbie to zwykle zły teren, a ponawianie tylko kosztuje czas)
		pilne = {}
		local skl = lacz()
		for _ = 1, PONOWIENIA do
			if skl == 1 or skl > 3 then
				break
			end
			local zbiory, korzenie, najw = skladowe()
			for _, r in korzenie do
				if r ~= najw then
					for t in zbiory[r] do
						pilne[t] = true
					end
				end
			end
			skl = lacz()
		end
		if skl > 1 then
			-- zostały składowe nie do połączenia. Naprawiamy każdą (poza największą), która nie ma już
			-- żadnego łańcucha albo której łańcuchy do największej coś rozcinają; składowa, której
			-- zostały tylko łańcuchy do innych zablokowanych, czeka do następnej próby
			local zbiory, korzenie, najw = skladowe()
			local doNajw, doInnych = {}, {}
			for _, c in kand do
				local rb, rf = znajdz(lab[c.B]), znajdz(lab[c.F])
				if rb ~= rf and rb > 0 and rf > 0 and wolny(c, nil) then
					if rf == najw then
						doNajw[rb] = true
					else
						doInnych[rb] = true
					end
					if rb == najw then
						doNajw[rf] = true
					else
						doInnych[rf] = true
					end
				end
			end
			local doNaprawy, najm = {}, nil
			for _, r in korzenie do
				if r ~= najw then
					if doNajw[r] or not doInnych[r] then
						table.insert(doNaprawy, zbiory[r])
					end
					if not najm or zyw[r] < zyw[najm] then
						najm = r
					end
				end
			end
			naprawWiele(#doNaprawy > 0 and doNaprawy or { zbiory[najm] })
			continue
		end

		-- 3) dodatkowe rampy: na granicy dwóch obszarów mniej więcej jedna na PAR_NA_RAMPE par kafelków,
		-- z dala od innych ramp; graf musi zostać spójny
		budzet = N
		local granica = {}
		for t = 1, NN do
			for _, u in sasiedzi[t] do
				if u > t and reg[u] ~= reg[t] then
					local p = parKlucz(reg[t], reg[u])
					granica[p] = (granica[p] or 0) + 1
				end
			end
		end
		local kandPara = {}
		for _, c in kand do
			if granica[c.para] then
				kandPara[c.para] = kandPara[c.para] or {}
				table.insert(kandPara[c.para], c)
			end
		end
		local pary, cel, jest = {}, {}, {}
		for p in granica do
			table.insert(pary, p)
		end
		table.sort(pary)
		for _, p in pary do
			cel[p] = math.floor(granica[p] / PAR_NA_RAMPE + los:NextNumber())
			jest[p] = 0
		end
		for _, l in lancuchy do
			if jest[l.c.para] then
				jest[l.c.para] += 1
			end
		end
		local postep = true
		while postep do
			postep = false
			tasuj(pary, los)
			for _, p in pary do
				if jest[p] < cel[p] and kandPara[p] then
					local lista = {}
					for _, c in kandPara[p] do
						if wolny(c, nil) then
							table.insert(lista, c)
						end
					end
					if wybierzIPostaw(lista, MIN_ODSTEP) then
						jest[p] += 1
						postep = true
					end
				end
			end
		end

		-- 4) poszerzanie: równoległy łańcuch tuż obok (ten sam kierunek i wysokości) = szeroka rampa
		local kolej = {}
		for n = 1, #lancuchy do
			kolej[n] = n
		end
		tasuj(kolej, los)
		for _, n in kolej do
			local l = lancuchy[n]
			if not l.partner and los:NextNumber() < SZANSA_SZEROKIEJ then
				local c = l.c
				local znak = los:NextNumber() < 0.5 and 1 or -1
				for _ = 1, 2 do
					local b2 = nr(iOd[c.B] + znak * c.dj, jOd[c.B] + znak * c.di)
					local c2 = b2 and kandKlucz[kKlucz(b2, c.k, c.L)]
					if c2 and c2.a == c.a and wolny(c2, n) then
						local n2 = sprobuj(c2, n)
						if n2 then
							l.partner = n2
							break
						end
					end
					znak = -znak
				end
			end
		end

		-- 5) wynik (na koniec jeszcze pełny walidator; błąd = usterka generatora, wtedy nowa próba)
		local rampy = {}
		local krotkie, dlugie, szerokie, kafelki = 0, 0, 0, 0
		for n, l in lancuchy do
			local c = l.c
			local dh = K / c.L
			for s, t in c.T do
				local nisko = c.a * K + (s - 1) * dh
				rampy[iOd[t] * 100 + jOd[t]] = { nisko, nisko + dh, c.di, c.dj }
			end
			kafelki += c.L
			if not l.partner or l.partner > n then -- szeroka rampa liczy się raz
				if c.L == 1 then
					krotkie += 1
				else
					dlugie += 1
				end
				if l.partner then
					szerokie += 1
				end
			end
		end
		staty.krotkie, staty.dlugie, staty.szerokie, staty.kafelki = krotkie, dlugie, szerokie, kafelki
		staty.lancuchy = #lancuchy
		zapisz(rampy)
		local bledy = Rampy.sprawdz(U, poziom, rampy)
		if #bledy == 0 then
			return rampy, poziom, staty
		end
		staty.awarie += 1
		warn("Rampy: " .. bledy[1])
	end

	-- awaryjnie (nie powinno się zdarzać): cała mapa na najczęstszym poziomie, bez ramp
	local ile = {}
	for id = 1, NN do
		ile[lv[id]] = (ile[lv[id]] or 0) + 1
	end
	local najH = MINP
	for h = MINP, MAXP do
		if (ile[h] or 0) > (ile[najH] or 0) then
			najH = h
		end
	end
	for id = 1, NN do
		lv[id] = najH
	end
	staty.naprawy += 1
	staty.splaszczona = true
	staty.krotkie, staty.dlugie, staty.szerokie, staty.kafelki, staty.lancuchy = 0, 0, 0, 0, 0
	local rampy = {}
	zapisz(rampy)
	return rampy, poziom, staty
end

-- walidator: zapis ramp, łańcuchy, niezmiennik na płaskich kafelkach, rampy obok siebie, dojście
function Rampy.sprawdz(U, poziom, rampy)
	local N, K, MINP, MAXP = U.N, U.KROK, U.MIN_POZIOM, U.MAX_POZIOM
	local bledy = {}
	local function blad(s)
		if #bledy < 50 then
			table.insert(bledy, s)
		end
	end
	local function wMapie(i, j)
		return i >= 1 and i <= N and j >= 1 and j <= N
	end
	local function gdzie(i, j)
		return "(" .. i .. "," .. j .. ")"
	end
	local function poz(i, j)
		local w = poziom[i]
		return w and w[j]
	end
	rampy = rampy or {}

	-- 1) pojedyncze wpisy
	local dobre = {} -- [klucz] = rampa z poprawnym zapisem
	for klucz, r in rampy do
		if type(klucz) ~= "number" or type(r) ~= "table" then
			blad("zly wpis w rampy: " .. tostring(klucz))
			continue
		end
		local i, j = klucz // 100, klucz % 100
		local nisko, wysoko, di, dj = r[1], r[2], r[3], r[4]
		if not wMapie(i, j) then
			blad("rampa poza mapa: " .. klucz)
		elseif type(nisko) ~= "number" or type(wysoko) ~= "number" or type(di) ~= "number" or type(dj) ~= "number" then
			blad("rampa " .. gdzie(i, j) .. ": brak liczb")
		elseif not ((di == 0) ~= (dj == 0) and math.abs(di + dj) == 1) then
			blad("rampa " .. gdzie(i, j) .. ": zly kierunek")
		elseif wysoko - nisko ~= K and wysoko - nisko ~= K / 2 then
			blad("rampa " .. gdzie(i, j) .. ": zly wzrost " .. (wysoko - nisko))
		else
			dobre[klucz] = r
			local p = poz(i, j)
			if type(p) ~= "number" or math.abs(p - nisko / K) > 1e-6 then
				blad("rampa " .. gdzie(i, j) .. ": poziom powinien byc " .. nisko / K)
			end
		end
	end

	-- 2) łańcuchy: kolejne rampy w jednej linii, ten sam kierunek, wysokości się stykają
	local function rampaW(i, j)
		return wMapie(i, j) and dobre[i * 100 + j] or nil
	end
	local wLancuchu, lancuchy = {}, {}
	for klucz, r in dobre do
		local i, j = klucz // 100, klucz % 100
		local di, dj = r[3], r[4]
		local p = rampaW(i - di, j - dj)
		if p and p[3] == di and p[4] == dj and p[2] == r[1] then
			continue -- to nie początek łańcucha
		end
		local kafle, ci, cj, ost = { klucz }, i, j, r
		while true do
			local n = rampaW(ci + di, cj + dj)
			if not (n and n[3] == di and n[4] == dj and n[1] == ost[2]) then
				break
			end
			ci, cj, ost = ci + di, cj + dj, n
			table.insert(kafle, ci * 100 + cj)
		end
		local L, a = #kafle, r[1] / K
		local bi, bj, fi, fj = i - di, j - dj, ci + di, cj + dj
		local ok = true
		local function zle(s)
			blad("lancuch od " .. gdzie(i, j) .. ": " .. s)
			ok = false
		end
		if L > 2 then
			zle("za dlugi (" .. L .. " kafelki)")
		elseif ost[2] - r[1] ~= K then
			zle("nie wchodzi dokladnie o 1 poziom")
		elseif a % 1 ~= 0 or a < MINP or a >= MAXP then
			zle("zla wysokosc dolu " .. r[1])
		else
			if not wMapie(bi, bj) or rampy[bi * 100 + bj] then
				zle("za rampa nie ma plaskiego kafelka")
			elseif poz(bi, bj) ~= a then
				zle("kafelek za rampa ma zly poziom")
			end
			if not wMapie(fi, fj) or rampy[fi * 100 + fj] then
				zle("przed rampa nie ma plaskiego kafelka")
			elseif poz(fi, fj) ~= a + 1 then
				zle("kafelek przed rampa ma zly poziom")
			end
		end
		local lan = { i = i, j = j, di = di, dj = dj, L = L, a = a, ok = ok, B = bi * 100 + bj, F = fi * 100 + fj }
		table.insert(lancuchy, lan)
		for _, kk in kafle do
			wLancuchu[kk] = lan
		end
	end

	-- 3) rampy obok siebie: wolno tylko jako szeroka rampa (równoległe łańcuchy, te same wysokości)
	for klucz, lan in wLancuchu do
		local i, j = klucz // 100, klucz % 100
		for n = 1, 3, 2 do -- sąsiad w +X i w +Z
			local i2, j2 = i + KIER[n][1], j + KIER[n][2]
			local lan2 = wMapie(i2, j2) and wLancuchu[i2 * 100 + j2]
			if lan2 and lan2 ~= lan then
				local obok = math.abs(lan.i - lan2.i) + math.abs(lan.j - lan2.j) == 1
					and (lan.i - lan2.i) * lan.di + (lan.j - lan2.j) * lan.dj == 0
				if not (obok and lan.di == lan2.di and lan.dj == lan2.dj and lan.L == lan2.L and lan.a == lan2.a) then
					blad("rampy obok siebie: " .. gdzie(i, j) .. " i " .. gdzie(i2, j2))
				end
			end
		end
	end

	-- 4) płaskie kafelki: poziom całkowity w zakresie, sąsiedzi różnią się najwyżej o 1
	local plaskie = 0
	for i = 1, N do
		for j = 1, N do
			if not rampy[i * 100 + j] then
				plaskie += 1
				local h = poz(i, j)
				if type(h) ~= "number" or h % 1 ~= 0 or h < MINP or h > MAXP then
					blad("kafelek " .. gdzie(i, j) .. ": zly poziom " .. tostring(h))
				else
					for n = 1, 3, 2 do
						local i2, j2 = i + KIER[n][1], j + KIER[n][2]
						local h2 = wMapie(i2, j2) and not rampy[i2 * 100 + j2] and poz(i2, j2)
						if type(h2) == "number" and math.abs(h2 - h) > 1 then
							blad("klif wyzszy niz 1 poziom: " .. gdzie(i, j) .. " i " .. gdzie(i2, j2))
						end
					end
				end
			end
		end
	end

	-- 5) dojście: z pierwszego płaskiego kafelka na każdy inny (ten sam poziom obok + łańcuchy)
	local laczenia = {}
	for _, lan in lancuchy do
		if lan.ok then
			laczenia[lan.B] = laczenia[lan.B] or {}
			laczenia[lan.F] = laczenia[lan.F] or {}
			table.insert(laczenia[lan.B], lan.F)
			table.insert(laczenia[lan.F], lan.B)
		end
	end
	local start
	for k = 101, N * 100 + N do
		if not start and wMapie(k // 100, k % 100) and not rampy[k] then
			start = k
		end
	end
	if start then
		local byl, kolejka, g = { [start] = true }, { start }, 1
		while g <= #kolejka do
			local k = kolejka[g]
			g += 1
			local i, j = k // 100, k % 100
			local h = poz(i, j)
			for _, d in KIER do
				local i2, j2 = i + d[1], j + d[2]
				local k2 = i2 * 100 + j2
				if wMapie(i2, j2) and not byl[k2] and not rampy[k2] and poz(i2, j2) == h then
					byl[k2] = true
					table.insert(kolejka, k2)
				end
			end
			for _, k2 in laczenia[k] or {} do
				if not byl[k2] then
					byl[k2] = true
					table.insert(kolejka, k2)
				end
			end
		end
		if #kolejka < plaskie then
			local przyklad = "?"
			for k = N * 100 + N, 101, -1 do
				if wMapie(k // 100, k % 100) and not rampy[k] and not byl[k] then
					przyklad = gdzie(k // 100, k % 100)
				end
			end
			blad("nie da sie dojsc do " .. (plaskie - #kolejka) .. " z " .. plaskie .. " plaskich kafelkow, np. " .. przyklad)
		end
	end
	return bledy
end

return Rampy
