-- Skrypt budujący (tryb edycji, nie gra): propozycje szkieleta, każda to jeden MeshPart z kośćmi (Bone).
-- Każda kończyna ma swoją kość, więc rusza się osobno, a gra dalej przesuwa tylko jedną część na moba.
-- Dostaje opis z tekstury/szkielety_eksport.cs i składa tę samą bryłę, teksturę i ruch bez wgrywania na Roblox.
-- Kształt i ruch liczą się tak samo jak w tekstury/szkielety.cs; twarz jest po stronie -Z.
local AssetService = game:GetService("AssetService")

local M = {}

-- ruch ---------------------------------------------------------------------------------------------------
-- klucze jednego członu: { t, x, y, z }, między nimi gładka krzywa bez przestrzelenia (w ekstremach zwalnia do zera)
local function nachylenie(k, petla, i, c)
	local n = #k
	if not petla and (i == 1 or i == n) then
		return 0
	end
	local p, q = (i - 2) % n + 1, i % n + 1
	local t = k[i][1]
	local a = (k[i][c] - k[p][c]) / (t - k[p][1] + (if i == 1 then 1 else 0))
	local b = (k[q][c] - k[i][c]) / (k[q][1] - t + (if i == n then 1 else 0))
	return if a * b <= 0 then 0 else 2 * a * b / (a + b)
end

local function wartosc(k, petla, t)
	if not k then
		return Vector3.zero
	end
	local n = #k
	local i = n
	while i >= 1 and k[i][1] > t do
		i -= 1
	end
	if n == 1 or (not petla and (i == 0 or i == n)) then
		local w = k[math.max(i, 1)]
		return Vector3.new(w[2], w[3], w[4])
	end
	local a, b = (i - 1) % n + 1, i % n + 1
	local ta, tb = k[a][1] - (if i == 0 then 1 else 0), k[b][1] + (if i == n then 1 else 0)
	local h = tb - ta
	local u = (t - ta) / h
	local u2, u3 = u * u, u * u * u
	local w = {}
	for c = 2, 4 do
		w[c] = (2 * u3 - 3 * u2 + 1) * k[a][c]
			+ (u3 - 2 * u2 + u) * h * nachylenie(k, petla, a, c)
			+ (3 * u2 - 2 * u3) * k[b][c]
			+ (u3 - u2) * h * nachylenie(k, petla, b, c)
	end
	return Vector3.new(w[2], w[3], w[4])
end

-- zapisany tor członu (np. wyrwane żebro): klatki { x, y, z, obrót x, y, z }; skok ponad 15 px to przeniesienie
local function zToru(k, skala, t)
	local n = #k - 1
	local x = t * n
	local i = math.min(n - 1, math.floor(x))
	local a, b = k[i + 1], k[i + 2]
	local function cf(q)
		return CFrame.new(q[1], q[2], q[3]) * CFrame.fromOrientation(math.rad(q[4]), math.rad(q[5]), math.rad(q[6]))
	end
	local ca, cb = cf(a), cf(b)
	local w = if (cb.Position - ca.Position).Magnitude > 15 then ca else ca:Lerp(cb, x - i)
	return w.Rotation + w.Position * skala
end

-- ułożenie wszystkich kości w chwili t (0-1): [0] = biodra (przesunięcie), dalej obrót każdego członu w jego stawie
function M.poza(d, skala: number, ruch: string, t: number)
	local r = d.ruchy[ruch]
	t = if r.petla then t % 1 else math.clamp(t, 0, 1)
	local n = #r.dy
	local x = (if r.petla then t else math.min(t, 1 - 1 / n)) * n
	local i = math.floor(x)
	local dy = r.dy[i % n + 1] * (1 - (x - i)) + r.dy[(i + 1) % n + 1] * (x - i)
	local o = { [0] = CFrame.new((wartosc(r.klucze.biodra, r.petla, t) + Vector3.new(0, dy, 0)) * skala) }
	for nr, c in d.czlony do
		local tor = r.tory and r.tory[c[1]]
		if tor then
			o[nr] = zToru(tor, skala, t)
			continue
		end
		local k = wartosc(r.klucze[c[1]], r.petla, t)
		o[nr] = CFrame.fromOrientation(math.rad(k.X), math.rad(k.Y), math.rad(k.Z))
	end
	return o
end

-- gotowe klatki całego ruchu, żeby w grze tylko przepisywać
function M.klatki(d, skala: number, ruch: string, ile: number)
	local o = table.create(ile)
	for i = 1, ile do
		o[i] = M.poza(d, skala, ruch, if d.ruchy[ruch].petla then (i - 1) / ile else (i - 1) / (ile - 1))
	end
	return o
end

function M.kosci(p: MeshPart, d)
	local o = { [0] = p:FindFirstChild("biodra") }
	for nr, c in d.czlony do
		o[nr] = p:FindFirstChild(c[1], true)
	end
	return o
end

function M.ustaw(kosci, poza)
	for nr, k in kosci do
		k.Transform = poza[nr]
	end
end

local function sprawdz(d)
	local s = 0
	for _, c in d.czlony do
		s += math.round(c[3] * 1000) + math.round(c[4] * 1000) + math.round(c[5] * 1000)
	end
	assert(s == d.sumaCzlonow, `{d.nazwa}: zła suma członów {s}`)
	for nazwa, r in d.ruchy do
		s = 0
		for _, q in r.dy do
			s += math.round(q * 1000)
		end
		for _, k in r.klucze do
			for _, w in k do
				for _, q in w do
					s += math.round(q * 1000)
				end
			end
		end
		for _, k in r.tory or {} do
			for _, w in k do
				for _, q in w do
					s += math.round(q * 1000)
				end
			end
		end
		assert(s == r.suma, `{d.nazwa}: zła suma ruchu {nazwa}: {s}`)
	end
	-- to samo miejsce punktu (1, 2, 3) od stawu co w C#
	local blad = 0
	for _, pr in d.proba do
		local lok, swiat = M.poza(d, 1, pr[1], pr[2]), {}
		swiat[0] = lok[0]
		for nr, c in d.czlony do
			local os = CFrame.new(c[3], c[4], c[5])
			swiat[nr] = swiat[c[2]] * os * lok[nr] * os:Inverse()
			local p = swiat[nr] * Vector3.new(c[3] + 1, c[4] + 2, c[5] + 3)
			blad = math.max(blad, (p - Vector3.new(pr[3][nr * 3 - 2], pr[3][nr * 3 - 1], pr[3][nr * 3])).Magnitude)
		end
	end
	assert(blad < 0.01, `{d.nazwa}: ruch liczy się inaczej niż w C#, różnica {blad} px`)
	return blad
end

-- wiersz tekstury zapisany krócej: 5a3bc = aaaaabbbc
local function rozwin(w)
	return (string.gsub(w, "(%d+)(%D)", function(ile, znak)
		return string.rep(znak, tonumber(ile))
	end))
end

-- bryła --------------------------------------------------------------------------------------------------
function M.buduj(d, skala: number): MeshPart
	local bladRuchu = sprawdz(d)
	local trojkaty = {}
	for nr, b in d.bryly do
		local o, R, at, usun = b[1], b[2], b[3], b[4]
		local suma, N = 0, 4
		local function dodaj(t)
			for _, q in t do
				suma += math.round(q * 1000)
			end
		end
		dodaj(o)
		for _, r in R do
			dodaj(r)
			if (r[4] or 0) > 0 then
				N = 8
			end
		end
		dodaj(at)
		dodaj(usun)
		assert(suma == b[5], `{d.nazwa}: zła suma bryły {nr}: {suma}`)
		local O = Vector3.new(o[1], o[2], o[3])
		local X, Y = Vector3.new(o[4], o[5], o[6]).Unit, Vector3.new(o[7], o[8], o[9]).Unit
		local Z = X:Cross(Y)
		local m = #R
		local function rog(i, k)
			local q = R[i]
			local hx, hz, c = q[2], q[3], q[4] or 0
			k %= N
			local x, z
			if N == 4 then
				x = if k < 2 then hx else -hx
				z = if k == 1 or k == 2 then hz else -hz
			else
				x = if k == 1 or k == 2 then hx elseif k == 0 or k == 3 then hx - c elseif k == 4 or k == 7 then c - hx else -hx
				z = if k == 3 or k == 4 then hz elseif k == 2 or k == 5 then hz - c elseif k == 1 or k == 6 then c - hz else -hz
			end
			return Vector3.new(x + (q[5] or 0), q[1], z + (q[6] or 0))
		end
		local n = 0
		local function trojkat(gx, gy, p, u, q, w, r, v)
			n += 1
			if table.find(usun, n) then
				return
			end
			local g = Vector2.new(gx, gy)
			local function s(l)
				return O + X * l.X + Y * l.Y + Z * l.Z
			end
			table.insert(trojkaty, { s(p), s(q), s(r), g + u, g + w, g + v, b[6] })
		end
		for k = 0, N - 1 do
			local a = k * 2 * math.pi / N
			local norm, T = Vector3.new(math.sin(a), 0, -math.cos(a)), Vector3.new(-math.cos(a), 0, -math.sin(a))
			local lo, hi, V = math.huge, -math.huge, { [m] = 0 }
			local function odl(i)
				return ((rog(i, k) + rog(i, k - 1)) * 0.5):Dot(norm)
			end
			for i = m, 1, -1 do
				local e, f = rog(i, k):Dot(T), rog(i, k - 1):Dot(T)
				lo, hi = math.min(lo, e, f), math.max(hi, e, f)
				if i < m then
					V[i] = V[i + 1] + math.sqrt((odl(i) - odl(i + 1)) ^ 2 + (R[i + 1][1] - R[i][1]) ^ 2)
				end
			end
			local przes = math.max(1, math.ceil(hi - lo - 0.02)) / 2 - (lo + hi) / 2
			local function uv(i, p)
				return Vector2.new(p:Dot(T) + przes, V[i])
			end
			local gx, gy = at[2 * k + 1], at[2 * k + 2]
			for i = 1, m - 1 do
				local lb, rb, lt, rt = rog(i, k), rog(i, k - 1), rog(i + 1, k), rog(i + 1, k - 1)
				trojkat(gx, gy, lb, uv(i, lb), rb, uv(i, rb), rt, uv(i + 1, rt))
				trojkat(gx, gy, lb, uv(i, lb), rt, uv(i + 1, rt), lt, uv(i + 1, lt))
			end
		end
		local function dekiel(i, p)
			local q = R[i]
			return Vector2.new(
				p.X - (q[5] or 0) + math.max(1, math.ceil(2 * q[2] - 0.02)) / 2,
				p.Z - (q[6] or 0) + math.max(1, math.ceil(2 * q[3] - 0.02)) / 2
			)
		end
		for k = 1, N - 2 do
			local a, c, e = rog(m, 0), rog(m, k), rog(m, k + 1)
			trojkat(at[2 * N + 3], at[2 * N + 4], a, dekiel(m, a), e, dekiel(m, e), c, dekiel(m, c))
			a, c, e = rog(1, 0), rog(1, k), rog(1, k + 1)
			trojkat(at[2 * N + 1], at[2 * N + 2], a, dekiel(1, a), c, dekiel(1, c), e, dekiel(1, e))
		end
	end

	-- siatka od razu w docelowej wielkości: środek w środku pudełka, płaskie cieniowanie, każdy róg należy do jednej kości
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, t in trojkaty do
		for i = 1, 3 do
			lo, hi = lo:Min(t[i]), hi:Max(t[i])
		end
	end
	local srodek, atlas = (lo + hi) / 2, Vector2.new(d.W, d.H)
	local em = AssetService:CreateEditableMesh()
	local kosc = { [0] = em:AddBone({ Name = "biodra", CFrame = CFrame.new(-srodek * skala), Virtual = false }) }
	for nr, c in d.czlony do
		local os = Vector3.new(c[3], c[4], c[5])
		kosc[nr] = em:AddBone({ Name = c[1], ParentId = kosc[c[2]], CFrame = CFrame.new((os - srodek) * skala), Virtual = false })
	end
	for _, t in trojkaty do
		local v = {}
		for i = 1, 3 do
			v[i] = em:AddVertex((t[i] - srodek) * skala)
			em:SetVertexBones(v[i], { kosc[t[7]] })
			em:SetVertexBoneWeights(v[i], { 1 })
		end
		local f = em:AddTriangle(v[1], v[2], v[3])
		local nn = em:AddNormal((t[2] - t[1]):Cross(t[3] - t[1]).Unit)
		em:SetFaceNormals(f, { nn, nn, nn })
		em:SetFaceUVs(f, { em:AddUV(t[4] / atlas), em:AddUV(t[5] / atlas), em:AddUV(t[6] / atlas) })
	end

	-- tekstura: każdy piksel powiększony 8 razy bez rozmycia
	local S = 8
	local W, H = d.W * S, d.H * S
	local buf = buffer.create(W * H * 4)
	for y = 1, d.H do
		local w, suma = rozwin(d.wiersze[y] or ""), 0
		local pocz = (y - 1) * S * W * 4
		for x = 1, d.W do
			local kolor = 0x382A2C2E
			if x <= #w then
				suma = (suma + x * string.byte(w, x)) % 99991
				kolor = d.paleta[string.sub(w, x, x)]
			end
			for i = 0, S - 1 do
				buffer.writeu32(buf, pocz + ((x - 1) * S + i) * 4, bit32.byteswap(kolor))
			end
		end
		assert(w == "" or suma == d.sumy[y], `{d.nazwa}: zła suma wiersza {y}: {suma}`)
		for i = 1, S - 1 do
			buffer.copy(buf, pocz + i * W * 4, buf, pocz, W * 4)
		end
	end
	local obraz = AssetService:CreateEditableImage({ Size = Vector2.new(W, H) })
	obraz:WritePixelsBuffer(Vector2.zero, Vector2.new(W, H), buf)

	local p = AssetService:CreateMeshPartAsync(Content.fromObject(em), { CollisionFidelity = Enum.CollisionFidelity.Box })
	p.Name = d.nazwa
	local wyglad = AssetService:CreateSurfaceAppearanceAsync({ ColorMap = Content.fromObject(obraz) })
	wyglad.AlphaMode = Enum.AlphaMode.Overlay
	wyglad.Parent = p
	p.Material = Enum.Material.SmoothPlastic
	p.Color = Color3.fromRGB(d.baza[1], d.baza[2], d.baza[3])
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false -- tak jak obecne moby
	-- punkt między stopami, na ziemi: łatwiej ustawiać
	p.PivotOffset = CFrame.new(-srodek * skala)
	-- kości: siatka sama ich nie tworzy, liczy się nazwa i miejsce
	local b = {}
	for nr = 0, #d.czlony do
		local c = d.czlony[nr]
		local k = Instance.new("Bone")
		k.Name = if c then c[1] else "biodra"
		local os = if c then Vector3.new(c[3], c[4], c[5]) else srodek * 0
		local r = if c then c[2] else nil
		local osR = if r == nil then srodek elseif r == 0 then Vector3.zero else Vector3.new(d.czlony[r][3], d.czlony[r][4], d.czlony[r][5])
		k.CFrame = CFrame.new((os - osR) * skala)
		k.Parent = if r == nil then p else b[r]
		b[nr] = k
	end
	p:SetAttribute("Trojkaty", #trojkaty)
	p:SetAttribute("BladRuchu", bladRuchu)
	return p
end

return M
