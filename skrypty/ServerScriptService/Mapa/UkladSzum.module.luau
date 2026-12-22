-- Układ B ("szum"): poziomy kafelków z ciągłego pola (3 oktawy math.noise z zawirowaniem
-- + kilka szerokich wzgórz i dolin o prostych ścianach), pocięte percentylami, a potem
-- poprawione tak, żeby sąsiednie kafelki różniły się najwyżej o 1 poziom.
--   require(UkladSzum)(U, los) -> poziom[i][j]  (1 <= i, j <= U.N)
-- Losowość tylko z podanego obiektu Random (los).
return function(U, los)
	local N, MIN, MAX = U.N, U.MIN_POZIOM, U.MAX_POZIOM
	local NN = N * N
	-- kafelki trzymamy w płaskiej tablicy: t = (i - 1) * N + j
	local function nr(i, j)
		return (i - 1) * N + j
	end

	-- 1) docelowe udziały poziomów (0 najwięcej, im dalej od 0, tym mniej), lekko losowe
	local cel, suma = {}, 0
	for L = MIN, MAX do
		local w = if L == 0 then 0.46 elseif L > 0 then 0.26 * 0.3 ^ (L - 1) else 0.15 * 0.33 ^ (-L - 1)
		cel[L] = w * los:NextNumber(0.85, 1.15)
		suma += cel[L]
	end
	for L = MIN, MAX do
		cel[L] /= suma
	end

	-- 2) pole ciągłe: 3 oktawy szumu z zawirowaniem (współrzędne w kafelkach)
	local o = {} -- losowe przesunięcia szumu
	for k = 1, 10 do
		o[k] = los:NextNumber(0, 500)
	end
	local czest = los:NextNumber(0.085, 0.115) -- jedna "fala" na ~9-12 kafelków
	local wir = los:NextNumber(1.5, 2.5) -- siła zawirowania (w kafelkach)
	local pole = table.create(NN, 0)
	for i = 1, N do
		for j = 1, N do
			local x = i + math.noise(i * 0.15 + o[1], j * 0.15 + o[2]) * wir
			local y = j + math.noise(i * 0.15 + o[3], j * 0.15 + o[4]) * wir
			pole[nr(i, j)] = math.noise(x * czest + o[5], y * czest + o[6])
				+ 0.5 * math.noise(x * czest * 2 + o[7], y * czest * 2 + o[8])
				+ 0.2 * math.noise(x * czest * 4 + o[9], y * czest * 4 + o[10])
		end
	end
	-- szerokie garby (wzgórza) i dołki (doliny): zaokrąglone prostokąty bez zawirowania (proste
	-- ściany), z dala od siebie i od brzegu; pierwszy to zawsze wzgórze, drugi dolina
	local garby = {}
	local brzeg = math.min(3, (N + 1) / 2)
	for g = 1, math.max(2, math.round(NN / 64)) do
		local cx, cy
		for _ = 1, 30 do
			cx, cy = los:NextNumber(brzeg, N + 1 - brzeg), los:NextNumber(brzeg, N + 1 - brzeg)
			local daleko = true
			for _, b in garby do
				if (b[1] - cx) ^ 2 + (b[2] - cy) ^ 2 < 36 then
					daleko = false
					break
				end
			end
			if daleko then
				break
			end
		end
		local znak = if g == 1 then 1 elseif g == 2 then -1 elseif los:NextNumber() < 0.6 then 1 else -1
		table.insert(garby, { cx, cy, los:NextNumber(2, 3.5), los:NextNumber(2, 3.5), znak * los:NextNumber(0.6, 0.9) })
	end
	for i = 1, N do
		for j = 1, N do
			for _, b in garby do
				local r = ((math.abs(i - b[1]) / b[3]) ^ 4 + (math.abs(j - b[2]) / b[4]) ^ 4) ^ 0.25
				if r < 1 then
					pole[nr(i, j)] += b[5] * math.min(1, 1.6 * (1 - r)) -- płaski wierzch, potem spadek
				end
			end
		end
	end

	-- kafelki od najniższego pola
	local kolej = table.create(NN)
	for t = 1, NN do
		kolej[t] = t
	end
	table.sort(kolej, function(a, b)
		return pole[a] < pole[b]
	end)

	-- 3) cięcie percentylami: q = poziom, c = "ciągły poziom" (L-0.5..L+0.5 wg miejsca w paśmie)
	local function kwantyzuj(udz)
		local q, c = table.create(NN, 0), table.create(NN, 0)
		local L, pocz, kon = MIN, 0, udz[MIN] * NN
		for r = 1, NN do
			while L < MAX and r - 0.5 > kon do
				L += 1
				pocz, kon = kon, kon + udz[L] * NN
			end
			local t = kolej[r]
			q[t] = L
			c[t] = L - 0.5 + (r - 0.5 - pocz) / math.max(kon - pocz, 1)
		end
		return q, c
	end

	-- 4) wymuszenie zasady sąsiadów: kafelki od najbardziej skrajnych (szczyty, dna) dostają swój
	-- poziom, a każdy kolejny najbliższy pasujący do już ustalonych (różnica <= odległość, także po
	-- skosie). Szczyty i dna zostają, a wokół nich robią się pełne pierścienie tarasów.
	local ZASIEG = math.max(MAX - MIN - 1, 0) -- dalej ograniczenie i tak nic nie zmienia
	local function wymus(q, c)
		local dolna, gorna, v = table.create(NN, MIN), table.create(NN, MAX), table.create(NN, 0)
		local porz = table.create(NN)
		for t = 1, NN do
			porz[t] = t
		end
		table.sort(porz, function(a, b)
			return math.abs(c[a]) > math.abs(c[b])
		end)
		for _, t in porz do
			local h = math.clamp(q[t], dolna[t], gorna[t])
			v[t] = h
			local ti, tj = (t - 1) // N + 1, (t - 1) % N + 1
			for i = math.max(1, ti - ZASIEG), math.min(N, ti + ZASIEG) do
				local di = math.abs(i - ti)
				for j = math.max(1, tj - ZASIEG), math.min(N, tj + ZASIEG) do
					local d = math.max(di, math.abs(j - tj))
					local s = (i - 1) * N + j
					if h - d > dolna[s] then
						dolna[s] = h - d
					end
					if h + d < gorna[s] then
						gorna[s] = h + d
					end
				end
			end
		end
		return v
	end

	-- 5) wygładzanie: zatoczki i wąskie kanały się zapełniają, cyple i wąskie grzbiety ścinają
	-- (tylko gdy żaden sąsiad nie jest po drugiej stronie, więc zasada sąsiadów zostaje)
	local function wygladz(v)
		for _ = 1, 10 do
			local zmiana = false
			for i = 1, N do
				for j = 1, N do
					local t = nr(i, j)
					local L = v[t]
					-- sąsiedzi; za brzegiem mapy odbicie lustrzane (pasek wzdłuż brzegu też jest wąski)
					local g, dl = if i > 1 then v[t - N] else nil, if i < N then v[t + N] else nil
					local l, p = if j > 1 then v[t - 1] else nil, if j < N then v[t + 1] else nil
					local a, b = (g or dl or L) - L, (dl or g or L) - L
					local c, d = (l or p or L) - L, (p or l or L) - L
					local wyz = (if a > 0 then 1 else 0) + (if b > 0 then 1 else 0) + (if c > 0 then 1 else 0) + (if d > 0 then 1 else 0)
					local niz = (if a < 0 then 1 else 0) + (if b < 0 then 1 else 0) + (if c < 0 then 1 else 0) + (if d < 0 then 1 else 0)
					if niz == 0 and wyz > 0 and (wyz >= 3 or (a > 0 and b > 0) or (c > 0 and d > 0)) then
						v[t] = L + 1
						zmiana = true
					elseif wyz == 0 and niz > 0 and (niz >= 3 or (a < 0 and b < 0) or (c < 0 and d < 0)) then
						v[t] = L - 1
						zmiana = true
					end
				end
			end
			if not zmiana then
				break
			end
		end
	end

	-- 6) małe plamki (regiony < 3 kafelków) wtapiamy w sąsiedni poziom, jeśli wszyscy ich
	-- sąsiedzi są po tej samej stronie (inaczej plamka jest potrzebnym stopniem i zostaje)
	local function plamki(v)
		local byl = table.create(NN, false)
		for t0 = 1, NN do
			if not byl[t0] then
				local L, lista, k, wyz, niz = v[t0], { t0 }, 1, false, false
				byl[t0] = true
				while lista[k] do
					local t = lista[k]
					k += 1
					local i, j = (t - 1) // N + 1, (t - 1) % N + 1
					for _, s in { if i > 1 then t - N else 0, if i < N then t + N else 0, if j > 1 then t - 1 else 0, if j < N then t + 1 else 0 } do
						if s > 0 then
							if v[s] == L then
								if not byl[s] then
									byl[s] = true
									table.insert(lista, s)
								end
							elseif v[s] > L then
								wyz = true
							else
								niz = true
							end
						end
					end
				end
				if #lista < 3 and wyz ~= niz then
					for _, t in lista do
						v[t] = if wyz then L + 1 else L - 1
					end
				end
			end
		end
	end

	-- 7) trzy próby: po każdej poprawiamy udziały wejściowe tak, żeby wynik był bliżej celu;
	-- zostaje próba z najmniejszym błędem (liczonym jako stosunek, więc brak całego poziomu,
	-- np. bez żadnego dołu, liczy się jako duży błąd)
	local udz = table.clone(cel)
	local najlepszy, najBlad = nil, math.huge
	for _ = 1, 3 do
		local v = wymus(kwantyzuj(udz))
		wygladz(v)
		plamki(v)
		local ile = {}
		for L = MIN, MAX do
			ile[L] = 0
		end
		for t = 1, NN do
			ile[v[t]] += 1
		end
		local blad, s = 0, 0
		for L = MIN, MAX do
			local r = ile[L] / NN
			blad += math.abs(math.log((ile[L] + 1) / (cel[L] * NN + 1)))
			udz[L] = math.max(0.002, udz[L] + (cel[L] - r))
			s += udz[L]
		end
		for L = MIN, MAX do
			udz[L] /= s
		end
		if blad < najBlad then
			najlepszy, najBlad = v, blad
		end
	end

	-- 8) wynik; na wszelki wypadek (normalnie nic nie zmienia) podnosimy kafelki, które byłyby
	-- więcej niż 1 poziom poniżej sąsiada (dwa przejścia: w przód i w tył)
	local poziom = {}
	for i = 1, N do
		poziom[i] = {}
		for j = 1, N do
			poziom[i][j] = math.clamp(najlepszy[nr(i, j)], MIN, MAX)
		end
	end
	for _, k in { 1, -1 } do
		local a, b = if k == 1 then 1 else N, if k == 1 then N else 1
		for i = a, b, k do
			for j = a, b, k do
				if poziom[i - k] then
					poziom[i][j] = math.max(poziom[i][j], poziom[i - k][j] - 1)
				end
				if poziom[i][j - k] then
					poziom[i][j] = math.max(poziom[i][j], poziom[i][j - k] - 1)
				end
			end
		end
	end
	return poziom
end
