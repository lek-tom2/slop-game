-- Jednorazowy skrypt budujący (tryb edycji, nie gra): propozycje szkieleta jako jeden MeshPart każda.
-- Dostaje opis z tekstury/szkielety.cs (Model.Luau) i składa tę samą bryłę i teksturę bez wgrywania na Roblox.
-- Kształt liczy się tak samo jak w szkielety.cs; twarz jest po stronie -Z.
local AssetService = game:GetService("AssetService")

local function buduj(d, skala: number): MeshPart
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
			table.insert(trojkaty, { s(p), s(q), s(r), g + u, g + w, g + v })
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

	-- siatka: środek w środku pudełka, płaskie cieniowanie
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, t in trojkaty do
		for i = 1, 3 do
			lo, hi = lo:Min(t[i]), hi:Max(t[i])
		end
	end
	local srodek, atlas = (lo + hi) / 2, Vector2.new(d.W, d.H)
	local em = AssetService:CreateEditableMesh()
	for _, t in trojkaty do
		local f = em:AddTriangle(em:AddVertex(t[1] - srodek), em:AddVertex(t[2] - srodek), em:AddVertex(t[3] - srodek))
		local nn = em:AddNormal((t[2] - t[1]):Cross(t[3] - t[1]).Unit)
		em:SetFaceNormals(f, { nn, nn, nn })
		em:SetFaceUVs(f, { em:AddUV(t[4] / atlas), em:AddUV(t[5] / atlas), em:AddUV(t[6] / atlas) })
	end

	-- tekstura: każdy piksel powiększony 8 razy bez rozmycia
	local S = 8
	local W, H = d.W * S, d.H * S
	local buf = buffer.create(W * H * 4)
	for y = 1, d.H do
		local w, suma = d.wiersze[y] or "", 0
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
	p.Size = (hi - lo) * skala
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false -- tak jak obecne moby
	-- punkt między stopami, na ziemi: łatwiej ustawiać
	p.PivotOffset = CFrame.new(-srodek * skala)
	p:SetAttribute("Trojkaty", #trojkaty)
	return p
end

return buduj
