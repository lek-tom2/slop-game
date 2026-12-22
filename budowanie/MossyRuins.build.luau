-- KONSTRUKCJE Z MCHEM (jednorazowy skrypt, tryb edycji): folder WystawaBETA["MOSSY RUINS"], rząd obok workspace.Filar.
-- Poprawki po pierwszym uruchomieniu (podstawa modeli, okruch nad murem, odstep rzedu) dopisane recznie, bez ponownego uruchomienia.
-- Przód każdej konstrukcji to lokalna oś +Z, podstawa w (0, 0, 0). Tylko tekstury, które już są (RuinyPixel, LisciePixel).
local SS = game:GetService("ServerStorage")
local W = workspace.WystawaBETA
local DOKLADNA, PUDELKO = Enum.CollisionFidelity.PreciseConvexDecomposition, Enum.CollisionFidelity.Box
local JASNY, ZWYKLY, CIEMNY = Color3.new(0.92, 0.92, 0.92), Color3.new(0.8, 0.8, 0.82), Color3.new(0.38, 0.38, 0.42)
local los = Random.new(31)
local stary = W:FindFirstChild("MOSSY RUINS")
local folder = Instance.new("Folder")
folder.Name = "MOSSY RUINS"
local rob = Instance.new("WorldModel")
rob.Name, rob.Archivable = "_RuinyRobocze", false
rob.Parent = SS

local function o(a, b, c)
	return CFrame.Angles(math.rad(a), math.rad(b), math.rad(c))
end
local function K(x, y, z, sx, sy, sz, kolor, obrot, ksztalt) -- opis klocka
	return { cf = CFrame.new(x, y, z) * (obrot or CFrame.identity), s = Vector3.new(sx, sy, sz), kolor = kolor or ZWYKLY, ksztalt = ksztalt }
end
local function czesc(k, d) -- d = o ile większy (albo mniejszy) z każdej strony
	local p = Instance.new("Part")
	p.Anchored, p.Material, p.Color = true, Enum.Material.Brick, k.kolor
	if k.ksztalt then
		p.Shape = k.ksztalt
	end
	p.Size, p.CFrame = k.s + Vector3.one * 2 * (d or 0), k.cf
	p.Parent = rob
	return p
end
local function suma(lista, d)
	local c = {}
	for _, k in lista do
		table.insert(c, czesc(k, d))
	end
	if #c == 1 then
		return c[1]
	end
	local u = c[1]:UnionAsync({ table.unpack(c, 2) }, DOKLADNA)
	u.Parent = rob
	return u
end
local function odejmij(b, lista, d)
	local c = {}
	for _, k in lista do
		if not d or math.min(k.s.X, k.s.Y, k.s.Z) > 0.9 then
			table.insert(c, czesc(k, d))
		end
	end
	if #c == 0 then
		return b
	end
	local u = b:SubtractAsync(c, DOKLADNA)
	u.Parent = rob
	return u
end
-- pęknięcie: łamana z cienkich wcięć; sciana = CFrame z osią +Z na zewnątrz, (x, y) = początek na ścianie
local function pekniecie(tnij, sciana, x, y, n)
	local znak = if los:NextNumber() < 0.5 then 1 else -1
	for i = 1, n do
		znak = -znak
		local kat, dl = znak * los:NextNumber(18, 48), los:NextNumber(1.4, 2.2)
		local dx, dy = math.sin(math.rad(kat)) * dl, -math.cos(math.rad(kat)) * dl
		table.insert(tnij, { cf = sciana * CFrame.new(x + dx / 2, y + dy / 2, 0) * o(0, 0, kat), s = Vector3.new(0.36 - i * 0.03, dl + 0.25, 0.8), kolor = CIEMNY })
		x, y = x + dx, y + dy
	end
end
-- znak z kresek wyrytych w ścianie: { x, y, sx, sy }
local function znak(tnij, sciana, x, y, kreski)
	for _, k in kreski do
		table.insert(tnij, { cf = sciana * CFrame.new(x + k[1], y + k[2], 0), s = Vector3.new(k[3], k[4], 0.7), kolor = CIEMNY })
	end
end

local function zbuduj(nazwa, bryly, tnij, gruz, plamy)
	local cegla = odejmij(suma(bryly), tnij)
	if #gruz > 0 then
		local g = {}
		for _, k in gruz do
			table.insert(g, czesc(k))
		end
		cegla = cegla:UnionAsync(g, DOKLADNA)
		cegla.Parent = rob
	end
	-- mech: warstwa 0,15 nad powierzchnią (także nad ubytkami), wycięta kanciastymi plamami
	local mech = odejmij(suma(bryly, 0.15), tnij, -0.15):IntersectAsync({ suma(plamy) }, PUDELKO)
	mech.Parent = rob
	cegla.Name, cegla.Material, cegla.MaterialVariant, cegla.UsePartColor = "Cegla", Enum.Material.Brick, "RuinyPixel", false
	mech.Name, mech.Material, mech.MaterialVariant, mech.UsePartColor = "Mech", Enum.Material.LeafyGrass, "LisciePixel", true
	mech.Color, mech.CanCollide, mech.CanQuery = Color3.new(0.9, 1, 0.88), false, false
	local m = Instance.new("Model")
	m.Name = nazwa
	for _, p in { cegla, mech } do
		p.Anchored, p.CanTouch, p.SmoothingAngle = true, false, 0
		p.Parent = m
	end
	m.PrimaryPart = cegla
	cegla.PivotOffset = cegla.CFrame:Inverse() -- podstawa modelu w (0, 0, 0), a nie w srodku bryly
	m.Parent = folder
	return m
end
local PRZOD, TYL = CFrame.identity, o(0, 180, 0)
local gotowe = {}

do -- 1) złamany filar: kikut z ukośnym przełomem, obok leży górna część z głowicą
	local L = CFrame.new(10.6, 2.75, 2) * o(0, -24, -3)
	local b = {
		K(0, 0.8, 0, 9, 1.6, 9), K(0, 2.2, 0, 8, 1.2, 8, JASNY), K(0, 3.3, 0, 7, 1, 7), K(0, 10.3, 0, 5.6, 13, 5.6), K(0, 10.6, 0, 6.4, 1.2, 6.4, JASNY),
		{ cf = L, s = Vector3.new(9.5, 5.2, 5.2), kolor = ZWYKLY }, { cf = L * CFrame.new(5, 0.3, 0), s = Vector3.new(1, 6.2, 6.2), kolor = JASNY },
		{ cf = L * CFrame.new(6.3, 0.7, 0), s = Vector3.new(1.8, 7.2, 7.2), kolor = ZWYKLY },
	}
	local t = {
		K(-1, 18.2, 0, 14, 6, 14, CIEMNY, o(6, 0, -26)), K(2.4, 17, 2.6, 4, 5, 4, CIEMNY, o(30, 25, 12)), K(-3, 7.4, 3, 1.7, 2.6, 1.7, CIEMNY, o(10, 50, 25)),
		K(4.5, 1.8, -4.4, 2.4, 2.2, 2.4, CIEMNY, o(25, 40, 10)), K(-4.6, 1.4, 4.4, 2, 1.8, 2, CIEMNY, o(20, 30, 15)),
		{ cf = L * CFrame.new(-5.3, 1, 0) * o(10, 15, 28), s = Vector3.new(2.8, 9, 9), kolor = CIEMNY }, { cf = L * CFrame.new(6.8, 3.8, 3.2) * o(30, 20, 35), s = Vector3.new(2.6, 2.6, 2.6), kolor = CIEMNY },
		K(0, 7, 2.8, 2.6, 4, 0.7), K(0, 7, -2.8, 2.6, 4, 0.7), K(2.8, 7, 0, 0.7, 4, 2.6), K(-2.8, 7, 0, 0.7, 4, 2.6),
	}
	pekniecie(t, PRZOD * CFrame.new(0, 0, 2.8), 0.6, 13.5, 5)
	pekniecie(t, o(0, -90, 0) * CFrame.new(0, 0, 2.8), 0.4, 14, 5)
	pekniecie(t, L * CFrame.new(0, 0, 2.6) * o(0, 0, 90), 0.8, 3.6, 4)
	table.insert(gotowe, zbuduj("Broken Pillar", b, t, { K(5.6, 0.6, 6.2, 2, 1.4, 1.7, nil, o(8, 35, 6)), K(-5.8, 0.5, 3.6, 1.5, 1.2, 1.4, JASNY, o(12, 70, 10)), K(3.8, 0.4, 7.6, 1, 0.9, 1, nil, o(20, 10, 30)) }, {
		K(-3.4, 2, 3.2, 5, 4.8, 5.4, nil, o(20, 35, 15)), K(-1.8, 14, -1, 4, 4.4, 4.6, nil, o(12, 20, 10)), K(-2.8, 9, 1.8, 1.6, 6, 2, nil, o(6, 15, 8)),
		{ cf = L * CFrame.new(1.4, 2.4, -0.4) * o(12, 20, 8), s = Vector3.new(5.6, 2.6, 4.2), kolor = ZWYKLY }, { cf = L * CFrame.new(6, 2.6, -2.4) * o(20, 10, 15), s = Vector3.new(3, 4, 3), kolor = ZWYKLY },
	}))
end

do -- 2) łuk na dwóch filarach, z kluczem i wyszczerbionym gzymsem
	local b = { K(0, 18.75, 0, 18.5, 7.5, 4), K(0, 20.4, 0, 2.4, 3.6, 4.9, JASNY), K(0, 23, 0, 20, 1.1, 5.4, JASNY), K(-3.5, 24.1, 0, 9, 1.3, 3.6) }
	local t = { { cf = CFrame.new(0, 15, 0) * o(0, 90, 0), s = Vector3.new(12, 9.5, 9.5), kolor = CIEMNY, ksztalt = Enum.PartType.Cylinder } }
	for _, s in { -1, 1 } do
		for _, k in { K(7 * s, 0.8, 0, 7, 1.6, 7), K(7 * s, 2, 0, 5.8, 1, 5.8, JASNY), K(7 * s, 8, 0, 4.5, 14, 4.5), K(7 * s, 14.4, 0, 5.6, 1.4, 5.6, JASNY) } do
			table.insert(b, k)
		end
		for _, z in { 2.25, -2.25 } do
			table.insert(t, K(7 * s, 8, z, 2, 7.6, 0.6))
		end
	end
	for _, kat in { -70, -46, -23, 23, 46, 70 } do -- spoiny między klinami łuku
		for _, z in { 2, -2 } do
			table.insert(t, { cf = CFrame.new(0, 15, z) * o(0, 0, kat) * CFrame.new(0, 6.3, 0), s = Vector3.new(0.28, 3, 0.6), kolor = CIEMNY })
		end
	end
	for _, k in { K(9.6, 23, 1.4, 4.4, 4, 5, CIEMNY, o(20, 25, 32)), K(-9.8, 23.6, -2.6, 2.6, 2.4, 2.6, CIEMNY, o(30, 20, 15)), K(1.4, 24.9, 1.6, 2.6, 2, 3, CIEMNY, o(15, 30, 25)),
		K(9.4, 9.5, 2.3, 1.7, 3, 1.7, CIEMNY, o(15, 40, 12)), K(-4.7, 5.4, 2.4, 1.5, 2.2, 1.5, CIEMNY, o(20, 30, 20)), K(-10.4, 1.2, 3.4, 2, 1.9, 2, CIEMNY, o(25, 35, 10)) } do
		table.insert(t, k)
	end
	pekniecie(t, CFrame.new(-7, 0, 2.25), 0.6, 13, 5)
	pekniecie(t, CFrame.new(6.6, 0, 2), 0.4, 22, 4)
	pekniecie(t, CFrame.new(7, 0, -2.25) * TYL, 0.2, 12, 5)
	table.insert(gotowe, zbuduj("Mossy Arch", b, t, { K(11.6, 0.8, 3, 2.6, 1.9, 2, nil, o(8, 30, 8)), K(10, 0.5, 5.4, 1.5, 1.2, 1.4, JASNY, o(14, 60, 10)), K(2.6, 0.4, 2.8, 1.2, 0.9, 1.1, nil, o(16, 20, 24)) }, {
		K(-5.4, 23.8, 0.6, 7, 3.4, 5.6, nil, o(8, 14, 6)), K(-3.6, 20.6, 2.2, 2, 6, 2, nil, o(5, 10, 10)), K(4.6, 23.6, -1.4, 4, 2.2, 4, nil, o(10, 25, 8)),
		K(-8.6, 2.2, 2.4, 4.4, 5, 5, nil, o(18, 30, 12)), K(-8.8, 7, 1.8, 1.6, 7, 2, nil, o(6, 12, 8)), K(8.4, 1.6, 2.6, 4.6, 3, 4, nil, o(15, 25, 18)), K(8.8, 14.6, 1.8, 2.4, 2.6, 3.6, nil, o(12, 18, 8)),
	}))
end

do -- 3) mur z łukowym oknem, przyporami i schodkowo rozpadniętą górą
	local b = { K(0, 0.9, 0, 23, 1.8, 5), K(0, 2.2, 0, 22, 0.9, 4.2, JASNY), K(0, 8.8, 0, 21, 13, 3), K(-7.6, 15.9, 0, 6.8, 1.2, 4, JASNY), K(-9.4, 17.2, 0, 2.2, 1.8, 3), K(-5.8, 17.2, 0, 2.2, 1.8, 3),
		K(-9.8, 7.4, 0, 2.6, 10, 4.6), K(-9.8, 12.8, 0, 3.2, 0.9, 5.2, JASNY), K(3.8, 5.4, 0, 2.6, 6, 4.6), K(3.8, 8.7, 0, 3.2, 0.9, 5.2, JASNY), K(-3.2, 5.1, 0, 6, 0.8, 4.2, JASNY) }
	local t = { K(-3.2, 7.8, 0, 4, 4.6, 8, CIEMNY), { cf = CFrame.new(-3.2, 10.1, 0) * o(0, 90, 0), s = Vector3.new(8, 4, 4), kolor = CIEMNY, ksztalt = Enum.PartType.Cylinder },
		K(3.4, 15.4, 0, 8, 3, 8, CIEMNY, o(0, 0, -7)), K(7.4, 13, 0, 7.6, 4.4, 8, CIEMNY, o(4, 0, 6)), K(9.9, 15.4, 0, 7, 5.5, 8, CIEMNY), K(10, 9.4, 0, 4.4, 6, 8, CIEMNY, o(0, 6, -9)), K(-1.6, 15.8, 0, 3.4, 1.9, 8, CIEMNY, o(0, 0, 12)),
		K(-11, 17.6, 1.4, 1.9, 2, 1.9, CIEMNY, o(25, 30, 20)), K(-4.4, 15.6, 2.2, 1.8, 1.7, 1.8, CIEMNY, o(20, 40, 30)), K(-11.2, 9, 2.4, 1.5, 2.6, 1.5, CIEMNY, o(15, 35, 10)), K(11.3, 1.4, 2.4, 2.4, 2, 2.2, CIEMNY, o(25, 30, 15)) }
	-- pojedyncze wypadnięte cegły
	for _, k in { { -7, 6.2 }, { 0.6, 11.6 }, { 7.4, 5.2 }, { 1, 4.4 }, { -6.6, 12.6 }, { 6.4, 8.4 } } do
		for _, z in { 1.5, -1.5 } do
			table.insert(t, K(k[1], k[2], z, 1.7, 0.9, 0.8, CIEMNY))
		end
	end
	pekniecie(t, CFrame.new(0, 0, 1.5), 1, 13.4, 5)
	pekniecie(t, CFrame.new(0, 0, 1.5), 7.4, 10, 4)
	pekniecie(t, CFrame.new(0, 0, -1.5) * TYL, 7.4, 13.6, 5)
	table.insert(gotowe, zbuduj("Mossy Wall", b, t, { K(9.4, 0.9, 4.6, 3, 2, 2.2, nil, o(8, 25, 6)), K(6.4, 0.6, 4.4, 1.8, 1.4, 1.5, JASNY, o(12, 60, 10)), K(12.8, 0.7, 1, 1.9, 1.6, 2.2, nil, o(10, 15, 16)), K(10.6, 0.4, 6.8, 1.1, 0.9, 1, nil, o(20, 35, 20)), K(-5.4, 0.4, 3.8, 1.2, 1, 1.1, nil, o(14, 40, 12)) }, {
		K(-8, 16.6, 0.8, 6, 3.6, 4, nil, o(10, 15, 8)), K(-9.6, 13.4, 2, 2, 7, 2, nil, o(6, 14, 6)), K(4.6, 13.2, 0.4, 6.4, 3.4, 3.4, nil, o(6, 12, -8)), K(2.4, 10.4, 1.4, 1.4, 5, 1.4, nil, o(4, 10, 9)),
		K(-9.6, 2.4, 2, 5, 5, 3.6, nil, o(16, 20, 14)), K(6.8, 2.2, 2, 6.4, 4, 3.4, nil, o(12, 14, 10)), K(-3, 5.4, 1.8, 3.4, 1.8, 2, nil, o(8, 12, 6)), K(9.4, 6.4, -1, 3.4, 3, 3.4, nil, o(15, 20, 10)),
	}))
end

do -- 4) obelisk: zwężający się słup z ostrym czubkiem i wyrytymi znakami
	local b = { K(0, 0.8, 0, 11, 1.6, 11), K(0, 2.3, 0, 9.2, 1.4, 9.2, JASNY), K(0, 3.8, 0, 7.6, 1.6, 7.6), K(0, 16.8, 0, 6.4, 25, 6.4), K(0, 5.2, 0, 6.9, 0.8, 6.9, JASNY) }
	local t = {}
	for k = 0, 3 do
		local r = o(0, k * 90, 0)
		table.insert(t, { cf = r * CFrame.new(0, 5.6, 3.2) * o(-4.2, 0, 0) * CFrame.new(0, 14, 3), s = Vector3.new(14, 28, 6), kolor = ZWYKLY }) -- zbieżność ścian
		table.insert(t, { cf = r * CFrame.new(0, 25.4, 1.95) * o(-28, 0, 0) * CFrame.new(0, 6, 3), s = Vector3.new(14, 12, 6), kolor = JASNY }) -- czubek
		local sc = r * CFrame.new(0, 5.6, 3.2) * o(-4.2, 0, 0)
		znak(t, sc, 0, 4, { { -0.9, 0, 0.4, 2.6 }, { 0.9, 0, 0.4, 2.6 }, { 0, 1.1, 1.4, 0.4 }, { 0, 0, 0.5, 0.5 } })
		znak(t, sc, 0, 8.4, if k % 2 == 0 then { { 0, 0, 0.4, 2.8 }, { -0.7, 0.7, 1, 0.4 }, { 0.7, -0.5, 1, 0.4 } } else { { 0, 1, 2, 0.4 }, { 0, -1, 2, 0.4 }, { -0.8, 0, 0.4, 1.6 }, { 0.3, 0, 0.5, 0.5 } })
		znak(t, sc, 0, 12.6, { { 0, 0.8, 1.6, 0.4 }, { 0, -0.4, 0.4, 2 }, { 0, -1.3, 1.2, 0.4 } })
	end
	for _, k in { K(-2.9, 13.4, 2.9, 1.9, 3.4, 1.9, CIEMNY, o(15, 40, 12)), K(2.7, 20.4, 2.4, 1.6, 2.8, 1.6, CIEMNY, o(12, 35, 16)), K(2.9, 9, -3, 1.7, 2.6, 1.7, CIEMNY, o(20, 30, 10)), K(5.4, 1.4, 5, 2.8, 2.2, 2.6, CIEMNY, o(25, 35, 12)),
		K(-5.4, 1.6, -4.4, 2, 2, 2.8, CIEMNY, o(15, 25, 30)), K(3.6, 4, 3.8, 1.7, 1.7, 1.7, CIEMNY, o(30, 40, 20)), K(1.4, 29, 0.6, 2, 2, 3, CIEMNY, o(10, 20, 35)) } do
		table.insert(t, k)
	end
	pekniecie(t, CFrame.new(0, 5.6, 3.2) * o(-4.2, 0, 0), 1.5, 18.4, 4)
	pekniecie(t, o(0, -90, 0) * CFrame.new(0, 5.6, 3.2) * o(-4.2, 0, 0), -1.5, 11, 5)
	table.insert(gotowe, zbuduj("Mossy Obelisk", b, t, { K(6.8, 0.6, 4.4, 2, 1.5, 1.8, nil, o(10, 30, 8)), K(5, 0.5, 7, 1.5, 1.1, 1.3, JASNY, o(12, 65, 14)), K(-6.8, 0.4, 3.4, 1.3, 1, 1.2, nil, o(16, 25, 20)) }, {
		K(-4, 2.4, 4, 6, 5, 5, nil, o(18, 35, 14)), K(-2.8, 8.4, 2.6, 2, 8, 2.2, nil, o(6, 18, 8)), K(4, 3, -3.4, 4.6, 4.4, 5, nil, o(14, 25, 18)), K(2.6, 17, -1.4, 1.8, 6, 3, nil, o(8, 14, 6)), K(-1.4, 25.6, 0.8, 2.4, 3.4, 2.8, nil, o(14, 20, 12)), K(3.6, 1.4, 4.6, 3, 2, 2.6, nil, o(10, 30, 12)),
	}))
end

do -- 5) ołtarz na schodkach, za nim płyta ze znakiem, po bokach dwa słupki (jeden złamany)
	local b = { K(0, 0.6, 0, 20, 1.2, 16), K(0, 1.8, -0.8, 16.6, 1.2, 12.6, JASNY), K(0, 3, -1.6, 13.2, 1.2, 9.2), K(0, 3.9, -0.4, 7.4, 0.8, 4.4, JASNY), K(0, 5.7, -0.4, 6.4, 3.2, 3.4), K(0, 7.7, -0.4, 8.4, 0.9, 5, JASNY),
		K(0, 9, -4.8, 7, 11, 1.8), K(0, 14.9, -4.8, 8.2, 1.1, 2.8, JASNY), K(0, 15.9, -4.8, 5, 1.1, 1.8) }
	local t = {}
	for _, s in { -1, 1 } do
		for _, k in { K(7 * s, 3.4, 3.4, 3.4, 2, 3.4), K(7 * s, 7.6, 3.4, 2.2, 7.6, 2.2), K(7 * s, 11.6, 3.4, 3.2, 0.9, 3.2, JASNY), K(7 * s, 12.5, 3.4, 2.2, 1, 2.2) } do
			table.insert(b, k)
		end
	end
	local plyta = CFrame.new(0, 0, -3.9)
	znak(t, plyta, 0, 11.4, { { 0, 1.7, 3, 0.45 }, { 0, -1.7, 3, 0.45 }, { -1.7, 0, 0.45, 3 }, { 1.7, 0, 0.45, 3 }, { 0, 0, 1.1, 1.1 }, { 0, 2.5, 0.45, 0.8 }, { -2.5, 0, 0.8, 0.45 }, { 2.5, 0, 0.8, 0.45 } })
	znak(t, CFrame.new(0, 0, 1.3), 0, 5.7, { { -1.9, 0, 1.5, 1.7 }, { 0, 0, 1.5, 1.7 }, { 1.9, 0, 1.5, 1.7 } })
	for _, k in { K(7.4, 12, 3.4, 6, 5.6, 6, CIEMNY, o(12, 10, 24)), K(3.9, 15.6, -4.6, 3, 3.4, 4, CIEMNY, o(10, 15, 34)), K(-3.7, 8.4, -3.8, 1.3, 2.6, 1.5, CIEMNY, o(10, 20, 14)), K(4.2, 8, 2, 1.9, 1.7, 1.9, CIEMNY, o(25, 35, 20)),
		K(-9.8, 1, 7.6, 2.8, 2, 2.6, CIEMNY, o(20, 35, 14)), K(3, 2.2, 5.6, 2.6, 1.4, 1.4, CIEMNY, o(18, 12, 10)), K(9.8, 0.9, -4, 1.8, 1.9, 3, CIEMNY, o(15, 20, 25)), K(-3, 1, 7.9, 2.2, 1.2, 1.4, CIEMNY, o(20, 15, 8)), K(-6, 9.4, 4.4, 1.2, 2, 1.2, CIEMNY, o(15, 40, 10)) } do
		table.insert(t, k)
	end
	pekniecie(t, plyta, -2.7, 14, 4)
	pekniecie(t, CFrame.new(-7, 0, 4.5), 0.3, 10.8, 3)
	pekniecie(t, CFrame.new(0, 0, -5.7) * TYL, 1, 13.6, 6)
	table.insert(gotowe, zbuduj("Mossy Altar", b, t, { K(8.8, 1.7, 6, 2.2, 1.5, 1.8, nil, o(10, 35, 8)), K(11, 0.6, 5.4, 1.9, 1.4, 1.6, JASNY, o(12, 20, 14)), K(5, 3, 3.6, 1.2, 1, 1.1, nil, o(16, 45, 12)), K(-10.6, 0.4, 5, 1.2, 1, 1.1, nil, o(14, 30, 20)) }, {
		K(-7.6, 2, 5, 6, 4, 5, nil, o(14, 30, 10)), K(-7, 11.8, 3, 2.6, 3.4, 2.4, nil, o(12, 20, 10)), K(-2.6, 15.4, -4.6, 4.6, 3, 4, nil, o(8, 14, 12)), K(-3.2, 11.6, -4.2, 1.6, 6, 2, nil, o(4, 10, 6)), K(-3, 7.6, 1, 3.6, 2.6, 3.4, nil, o(12, 18, 10)),
		K(6.6, 1.8, -4.4, 6, 4.2, 6, nil, o(12, 25, 14)), K(4.6, 1.4, 6, 5, 1.9, 3, nil, o(8, 15, 8)), K(7, 8.6, 3.4, 2.6, 2.4, 2.6, nil, o(12, 15, 20)),
	}))
end

-- filar z mchem: dokładna kopia dotychczasowego; w workspace.Filar zostaje wersja bez mchu
local filar = workspace.Filar
local zMchem
if filar:FindFirstChild("Mech") then
	zMchem = filar:Clone()
elseif stary then
	zMchem = stary["Mossy Pillar"]:Clone()
	local p = zMchem.PrimaryPart:FindFirstChildWhichIsA("Attachment", true)
	if p then p:Destroy() end
end
zMchem.Name = "Mossy Pillar"
zMchem:PivotTo(CFrame.identity)
zMchem.Parent = folder
table.insert(gotowe, 1, zMchem)

-- rząd wzdłuż osi Z, przodem do oglądającego (-X), podpisy takie jak na wystawie
local PODPIS = W.STRUCTURES.Column:FindFirstChildWhichIsA("BillboardGui", true).Parent
local function podpisz(m, tekst, z)
	local a = PODPIS:Clone()
	a.Name = tekst
	local g = a:FindFirstChildWhichIsA("BillboardGui")
	g.Size = UDim2.fromScale((#tekst * 0.75 + 1) * 1.8, 2.7)
	g.MaxDistance = 220
	g:FindFirstChildWhichIsA("TextLabel", true).Text = tekst
	a.Parent = m.PrimaryPart
	local cf, s = m:GetBoundingBox()
	a.WorldCFrame = CFrame.new(z)
end
local srodek = filar.WorldPivot.Position
local z = srodek.Z + 69
local opis = {}
for _, m in gotowe do
	m:PivotTo(CFrame.Angles(0, -math.pi / 2, 0))
	local cf, s = m:GetBoundingBox()
	local szer = select(2, m.PrimaryPart.CFrame, m.PrimaryPart.Size)
	local mn, mx = math.huge, -math.huge
	local c, v = m.PrimaryPart.CFrame, m.PrimaryPart.Size / 2
	local ez = math.abs(c.RightVector.Z) * v.X + math.abs(c.UpVector.Z) * v.Y + math.abs(c.LookVector.Z) * v.Z
	local ex = math.abs(c.RightVector.X) * v.X + math.abs(c.UpVector.X) * v.Y + math.abs(c.LookVector.X) * v.Z
	mn, mx = c.Z - ez, c.Z + ez
	m:PivotTo(CFrame.new(srodek.X, 0, z - mn) * CFrame.Angles(0, -math.pi / 2, 0))
	podpisz(m, m.Name, Vector3.new(srodek.X - ex - 3, -2.5, z + ez))
	table.insert(opis, string.format("%s z %.0f..%.0f wys %.1f trojkaty %d+%d", m.Name, z, z + 2 * ez, s.Y, m.PrimaryPart.TriangleCount, m.Mech.TriangleCount))
	z += 2 * ez + 8
end
if stary then
	stary:Destroy()
end
folder.Parent = W
if filar:FindFirstChild("Mech") then
	filar.Mech:Destroy()
end
rob:Destroy()
return table.concat(opis, "\n")