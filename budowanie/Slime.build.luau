-- Jednorazowy skrypt budujący (tryb edycji, nie gra): bryła slime'a jako jeden MeshPart, 92 trójkąty.
-- Kształt i układ tekstury są takie same jak w tekstury/generuj_slime.ps1 (tam powstaje slime_pixel.png);
-- po zmianie kształtu trzeba wkleić tu nową tabelę ODL, którą tamten skrypt wypisuje.
-- Tutaj twarz jest po stronie -Z, ale w bryle wgranej z slime.glb import obrócił ją na +Z (Moby to uwzględnia).
-- Tekstura jest nakładką z przezroczystością: kolor ciała to zwykłe MeshPart.Color (także biały błysk po trafieniu).
-- Próba w Studio 2026-12-22: 500 slime'ów w kadrze = 1 dodatkowy draw call i ok. 25 tys. trójkątów (500 fasolek: ok. 122 tys.).
local AssetService = game:GetService("AssetService")

local Y = { 0, 1, 2.6, 6.2, 9.2, 10.9 } -- wysokość pierścieni (1 = jeden piksel tekstury)
local ODL = { -- odległość ściany od środka: [pierścień][ściana]; ściana 1 = przód (-Z), 3 = +X, 5 = tył
	{ 7.3, 8.4702, 7.2353, 8.2769, 7.1478, 8.4641, 7.1183, 8.4702 },
	{ 7.6, 8.8031, 7.5849, 8.8476, 7.4531, 8.9025, 7.7528, 8.8031 },
	{ 7, 8.1611, 7.0098, 8.3651, 6.9741, 8.0032, 7.1844, 8.1611 },
	{ 6.5, 7.7612, 6.308, 7.6681, 6.6504, 7.676, 6.4005, 7.7612 },
	{ 4.9, 5.7957, 4.9982, 5.7038, 4.9457, 5.5059, 4.8158, 5.7957 },
	{ 2.7, 2.8364, 2.8882, 2.9934, 2.6593, 3.0783, 2.787, 2.8364 },
}
local ATLAS = Vector2.new(64, 32)
local SRODEK_X = { 6, 4, 18, 12, 30, 20, 42, 28 } -- środek pola każdej ściany w atlasie
local GORA_Y = { 2, 18, 2, 18, 2, 18, 2, 18 }

local function siatka(): EditableMesh
	local em = AssetService:CreateEditableMesh()
	local function normalna(k)
		local a = (k - 1) * math.pi / 4
		return Vector3.new(math.sin(a), 0, -math.cos(a))
	end
	-- róg między ścianą k i następną na pierścieniu r
	local wierzch, poz = {}, {}
	for r = 1, 6 do
		wierzch[r], poz[r] = {}, {}
		for k = 1, 8 do
			local a, b = normalna(k), normalna(k % 8 + 1)
			local da, db = ODL[r][k], ODL[r][k % 8 + 1]
			local det = a.X * b.Z - a.Z * b.X
			local p = Vector3.new((da * b.Z - a.Z * db) / det, Y[r], (a.X * db - da * b.X) / det)
			poz[r][k], wierzch[r][k] = p, em:AddVertex(p)
		end
	end
	local function trojkat(rogi) -- rogi: { { r, k, uv w pikselach }, ... } przeciwnie do ruchu wskazówek, patrząc z zewnątrz
		local p, id, uv = {}, {}, {}
		for i, w in rogi do
			p[i], id[i] = poz[w[1]][w[2]], wierzch[w[1]][w[2]]
			uv[i] = em:AddUV(w[3] / ATLAS)
		end
		local f = em:AddTriangle(id[1], id[2], id[3])
		local n = em:AddNormal((p[2] - p[1]):Cross(p[3] - p[1]).Unit) -- płaskie cieniowanie, jak drzewa
		em:SetFaceUVs(f, uv)
		em:SetFaceNormals(f, { n, n, n })
	end
	for k = 1, 8 do
		local a = (k - 1) * math.pi / 4
		local wPrawo = Vector3.new(-math.cos(a), 0, -math.sin(a))
		local v = { [6] = 0 } -- odległość po powierzchni od góry: piksele nigdzie się nie rozciągają
		for r = 5, 1, -1 do
			v[r] = v[r + 1] + math.sqrt((ODL[r][k] - ODL[r + 1][k]) ^ 2 + (Y[r + 1] - Y[r]) ^ 2)
		end
		local kp = (k - 2) % 8 + 1
		local function rog(r, kk)
			return { r, kk, Vector2.new(SRODEK_X[k] + poz[r][kk]:Dot(wPrawo), GORA_Y[k] + v[r]) }
		end
		for r = 1, 5 do
			trojkat({ rog(r, k), rog(r, kp), rog(r + 1, kp) })
			trojkat({ rog(r, k), rog(r + 1, kp), rog(r + 1, k) })
		end
	end
	local function gora(k)
		return { 6, k, Vector2.new(36 + poz[6][k].X, 20 + poz[6][k].Z) }
	end
	local function spod(k)
		return { 1, k, Vector2.new(54 + poz[1][k].X * 0.9, 22 + poz[1][k].Z * 0.9) }
	end
	for k = 2, 7 do
		trojkat({ gora(1), gora(k + 1), gora(k) })
		trojkat({ spod(1), spod(k), spod(k + 1) })
	end
	return em
end

-- gotowa część z siatki i tekstury (Content.fromObject(siatka()) i EditableImage do próby, wgrane zasoby na stałe).
-- Tekstura musi być w SurfaceAppearance: samo MeshPart.TextureContent pomija przezroczystość i nie widać koloru części.
local function slime(siatkaContent: Content, teksturaContent: Content): MeshPart
	local p = AssetService:CreateMeshPartAsync(siatkaContent, { CollisionFidelity = Enum.CollisionFidelity.Box })
	p.Name = "Slime"
	local wyglad = AssetService:CreateSurfaceAppearanceAsync({ ColorMap = teksturaContent })
	wyglad.AlphaMode = Enum.AlphaMode.Overlay
	wyglad.Parent = p
	p.Material = Enum.Material.SmoothPlastic
	p.Color = Color3.fromRGB(122, 186, 84)
	p.Size = p.MeshSize * (3 / p.MeshSize.X) -- 3 studsy szerokości, 1 piksel = ok. 0,2 studsa
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false -- tak jak obecne moby
	return p
end

return { siatka = siatka, slime = slime }
