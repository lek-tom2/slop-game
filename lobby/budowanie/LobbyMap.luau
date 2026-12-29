-- lobby/budowanie/LobbyMap: builds workspace.Lobby: the yard of a castle, teleports on both sides of its gate, shops and the wheel of
-- fortune by the west wall. The owner asked for it on 29.12.2026. North = -Z = the gate.
--   build(R, models) -> Folder. Walls, square towers, arches, trees, bushes, rocks and grass are the models of the game. They exist
--   only in its place file, so the real map is built in Roblox Studio: models = a folder with Wzory, WeaponMeshes, VaseMeshes and
--   Moby of the game, R = { Instance = Instance, CFrame = CFrame, ... }. Without models (tests outside of Studio) an invisible part
--   stands for each of them, with the attributes Model and Scale.
-- What SSS.Lobby needs: Model Chambers.ChamberN (attribute Number) with Door, Inside, Exit and Sign. Parts with the attribute Glow
-- change color with the state of their chamber. A chamber looks along +Z of its frame, like all pieces here.
-- WheelSpot, ShopSpot and ClassSpot: invisible parts on the floor, front to the players, for the wheel, the shop and the classes.
return function(R, models)
	local V, CF, RGB, C = R.Vector3.new, R.CFrame.new, R.Color3.fromRGB, R.Color3.new
	local Instance, Enum, pi, rad = R.Instance, R.Enum, math.pi, math.rad
	local function yaw(degrees)
		return R.CFrame.Angles(0, rad(degrees), 0)
	end
	local Angles = R.CFrame.Angles
	local WHITE = RGB(255, 255, 255)
	local STONE, LIGHT, DARK = RGB(206, 206, 210), RGB(236, 236, 236), RGB(97, 97, 107) -- like in the walls of the game
	local ROOF, CRIMSON, CREAM, GOLD = RGB(110, 150, 255), RGB(235, 50, 64), RGB(255, 246, 222), RGB(255, 226, 150)
	local WOOD, IRON, PORTAL, FIRE = RGB(235, 215, 200), RGB(150, 150, 165), RGB(116, 82, 255), RGB(255, 170, 60)
	local seed = 11
	local function random(a, b) -- always the same castle
		seed = (seed * 16807) % 2147483647
		return a + (b - a) * seed / 2147483647
	end

	local root = Instance.new("Folder")
	root.Name = "Lobby"
	local into = root
	local function group(name)
		into = Instance.new("Model")
		into.Name = name
		into.Parent = root
	end
	local MATERIAL = {
		grass = { "Grass", "TrawaPixel" }, stone = { "Rock", "SkalaPixel" }, brick = { "Brick", "RuinyPixel" },
		wood = { "Wood", "DrewnoPixel" }, gold = { "Metal", "ZlotoPixel" }, iron = { "Metal", "ZelazoPixel" },
		cloth = { "LeafyGrass", "PedyPixel" }, neon = { "Neon", "" }, plain = { "SmoothPlastic", "" },
	}
	local function box(name, material, color, size, frame, options)
		local o = options or {}
		local p = Instance.new(o.class or "Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = frame
		p.Material = Enum.Material[MATERIAL[material][1]]
		p.MaterialVariant = MATERIAL[material][2]
		p.Color = color
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Transparency = o.see or 0
		p.CanCollide = not o.ghost
		p.CanTouch = false
		p.CanQuery = not o.ghost
		p.CastShadow = not o.ghost
		p.Parent = into
		return p
	end
	local function bit(name, material, color, size, frame, see) -- a detail: nobody bumps into it and it throws no shadow
		return box(name, material, color, size, frame, { ghost = true, see = see })
	end
	local function barrier(name, size, frame) -- invisible, but nobody gets through; the camera does not see it
		local p = box(name, "plain", WHITE, size, frame, { see = 1, ghost = true })
		p.CanCollide = true
		return p
	end
	local function light(part, color, range, brightness)
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = color, range, brightness, false
		l.Parent = part
	end
	-- y = the middle of the line from the top (0 to 1), letter = width of a letter in studs
	local function text(screen, name, words, color, y, letter)
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.FontFace = R.Font.new("rbxasset://fonts/families/PressStart2P.json") -- Enum.Font.Arcade
		t.Text = words
		t.TextColor3 = color
		t.TextSize = math.min(100, math.floor(letter * screen.PixelsPerStud / 0.55 + 0.5)) -- measured: a letter of this font is 0.55 TextSize wide
		t.Size = R.UDim2.new(1, 0, 0, t.TextSize)
		t.AnchorPoint = R.Vector2.new(0, 0.5)
		t.Position = R.UDim2.new(0, 0, y, -math.floor(t.TextSize * 0.06)) -- and stands a little too low in its line
		t.Parent = screen
	end
	-- a dark board in a golden frame; returns the SurfaceGui on its front. pixels = per stud, so many that no TextSize is over 100
	local function board(name, size, frame, pixels)
		bit("Frame", "gold", GOLD, V(size.X + 0.8, size.Y + 0.8, size.Z * 0.8), frame).CastShadow = true
		local s = Instance.new("SurfaceGui")
		s.Name = "Screen"
		s.Face = Enum.NormalId.Back -- +Z
		s.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		s.PixelsPerStud = pixels
		s.LightInfluence = 0
		s.Parent = bit(name, "plain", RGB(28, 30, 54), size, frame * CF(0, 0, 0.1))
		return s
	end

	------------------------------------------------------------------------ models of the game
	local LEAVES = { C(0.9, 1, 0.88), C(1, 1, 0.9), C(0.82, 0.95, 0.92), C(1, 0.96, 0.8) } -- the same tints as in SSS.Mapa.Ozdoby
	local BARK = { C(0.95, 0.6, 0.5), C(0.85, 0.52, 0.45), C(1, 0.68, 0.55) }
	local SOFT = { Korona = "leaves", Liscie = "leaves", Mech = "leaves", Galezie = "bark" } -- players walk through these parts
	-- a model of Mapa.Wzory standing on frame; its front looks along -Z of the frame; scale = number or Vector3
	local function put(name, scale, frame, options)
		local o = options or {}
		local k = if type(scale) == "number" then V(scale, scale, scale) else scale
		local tint = { leaves = LEAVES[math.floor(random(1, 4.99))], bark = BARK[math.floor(random(1, 3.99))] }
		if not models then
			local p = bit(name, "plain", WHITE, V(1, 1, 1), frame, 1)
			p:SetAttribute("Model", name)
			p:SetAttribute("Scale", k)
			p:SetAttribute("Leaves", tint.leaves)
			p:SetAttribute("Bark", tint.bark)
			return
		end
		local template = models.Wzory[name]
		for _, part in if template:IsA("BasePart") then { template } else template:GetChildren() do
			local middle = part:GetAttribute("Srodek")
			local turn = middle.Rotation
			local function along(axis)
				return math.abs(axis.X) * k.X + math.abs(axis.Y) * k.Y + math.abs(axis.Z) * k.Z
			end
			local p = part:Clone()
			p.Size = part.Size * V(along(turn.RightVector), along(turn.UpVector), along(turn.LookVector))
			p.CFrame = frame * CF(middle.Position * k) * turn
			local soft = SOFT[part.Name]
			if soft or part.Name == "Pien" then
				p.Color = tint[soft or "bark"]
			end
			local ghost = soft ~= nil or string.sub(name, 1, 5) == "Trawa"
			p.Anchored, p.CanTouch = true, false
			p.CanCollide, p.CanQuery = not ghost, not ghost
			if o.flat then
				p.CastShadow = false
			end
			p.Parent = into
		end
	end
	-- another thing of the game (a weapon, a vase, an enemy) with its bottom on frame; nobody bumps into it
	local function prop(folder, name, scale, frame, size)
		if not models then
			local p = bit(name, "stone", RGB(255, 190, 150), size * scale, frame * CF(0, size.Y * scale / 2, 0))
			p:SetAttribute("Prop", folder)
			return
		end
		local thing = models[folder][name]:Clone()
		if thing:IsA("Model") then
			thing:ScaleTo(scale)
			local middle, whole = thing:GetBoundingBox()
			thing:PivotTo(frame * CF(0, whole.Y / 2, 0) * middle:ToObjectSpace(thing:GetPivot()))
		else
			thing.Size *= scale
			thing.CFrame = frame * CF(0, thing.Size.Y / 2, 0)
		end
		for _, p in { thing, table.unpack(thing:GetDescendants()) } do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
			elseif p:IsA("BaseScript") then
				p:Destroy()
			end
		end
		thing.Parent = into
	end

	------------------------------------------------------------------------ pieces of the castle that the game does not have
	local SIDE = 2 * math.tan(pi / 12)
	local function ring(name, material, color, radius, height, frame) -- a round block with 12 sides, standing on frame
		for i = 0, 5 do
			local h = height + i * 0.012 -- or the tops would flicker
			box(name, material, color, V(2 * radius, h, radius * SIDE), frame * CF(0, h / 2, 0) * yaw(i * 30))
		end
	end
	local function cone(name, material, color, radius, height, frame, sides) -- a pointed roof, frame = the middle of its lower edge
		local n = sides or 12
		local half = radius * math.tan(pi / n)
		for i = 0, n - 1 do
			local a = i * 2 * pi / n
			local out, across = V(math.sin(a), 0, math.cos(a)), V(math.cos(a), 0, -math.sin(a))
			local up = V(0, height, 0) - out * radius
			local long = up.Magnitude
			up /= long
			local normal = across:Cross(up)
			for _, s in { -1, 1 } do -- every side out of two triangles
				local z = across * -s
				local p = out * radius + up * (long / 2) + across * (s * half / 2) - normal * 0.4
				box(name, material, color, V(0.8, long, half), frame * R.CFrame.fromMatrix(p, up:Cross(z), up, z), { class = "WedgePart" })
			end
		end
	end
	local function flag(frame, color) -- on a pole
		bit("Pole", "wood", WOOD, V(0.5, 11, 0.5), frame * CF(0, 5.5, 0))
		bit("Knob", "gold", GOLD, V(1, 1, 1), frame * CF(0, 11.2, 0))
		for i, h in { 3.6, 2.7, 1.7 } do
			bit("Flag", "cloth", color, V(2.4, h, 0.25), frame * CF(i * 2.2 - 0.9, 8.8, 0)):SetAttribute("Order", i) -- LobbyMotion waves it
		end
	end
	local function banner(frame, width, height, color) -- hangs down from frame
		bit("Rod", "gold", GOLD, V(width + 1.2, 0.6, 0.6), frame * CF(0, 0, 0.2))
		bit("Banner", "cloth", color, V(width, height, 0.3), frame * CF(0, -height / 2, 0.1)).CastShadow = true
		for _, s in { -1, 1 } do
			bit("Edge", "gold", GOLD, V(0.5, height, 0.36), frame * CF(s * (width / 2 - 0.6), -height / 2, 0.12))
			box("Banner", "cloth", color, V(0.3, width / 2, width / 2), frame * CF(s * width / 4, -height - width / 4, 0.1) * yaw(-s * 90) * Angles(pi, 0, 0),
				{ class = "WedgePart", ghost = true })
		end
		bit("Emblem", "gold", GOLD, V(width * 0.34, width * 0.34, 0.4), frame * CF(0, -height * 0.42, 0.14) * Angles(0, 0, pi / 4))
		bit("Emblem", "cloth", color, V(width * 0.16, width * 0.16, 0.44), frame * CF(0, -height * 0.42, 0.14) * Angles(0, 0, pi / 4))
	end
	local function torch(frame) -- on a wall
		bit("Holder", "iron", IRON, V(0.7, 0.7, 1.4), frame * CF(0, 0, 0.5))
		bit("Holder", "iron", IRON, V(1.3, 0.8, 1.3), frame * CF(0, 0.7, 1.1))
		bit("Stick", "wood", WOOD, V(0.6, 2.4, 0.6), frame * CF(0, -0.2, 1.1))
		bit("Flame", "neon", RGB(255, 104, 28), V(1.05, 1.1, 1.05), frame * CF(0, 1.6, 1.1))
		local flame = bit("Flame", "neon", RGB(255, 168, 80), V(0.6, 1, 0.6), frame * CF(0.1, 2.5, 1.1))
		light(flame, FIRE, 12, 0.5)
	end
	local function slit(frame) -- a narrow dark window
		bit("Window", "brick", DARK, V(1.1, 4, 0.3), frame)
		bit("Sill", "brick", LIGHT, V(2.4, 0.6, 1), frame * CF(0, -2.2, 0.2))
		bit("Sill", "brick", LIGHT, V(2, 0.6, 0.8), frame * CF(0, 2.2, 0.15))
	end
	local function window(frame, width, height) -- high, round at the top, light inside
		local function pane(material, color, w, h, deep)
			bit("Window", material, color, V(w, h, deep), frame)
			local top = bit("Window", material, color, V(deep, w, w), frame * CF(0, h / 2, 0) * yaw(90))
			top.Shape = Enum.PartType.Cylinder
		end
		pane("brick", LIGHT, width + 1.4, height + 0.8, 0.7)
		pane("neon", RGB(238, 142, 70), width, height, 1)
		bit("Bar", "wood", WOOD, V(0.35, height + width / 2, 1.2), frame * CF(0, width / 4, 0))
		for i = 0, 2 do
			bit("Bar", "wood", WOOD, V(width, 0.35, 1.2), frame * CF(0, height * (i / 3 - 0.18), 0))
		end
		bit("Sill", "brick", LIGHT, V(width + 2.4, 0.8, 1.8), frame * CF(0, -height / 2 - 0.6, 0.3))
	end
	-- a round tower: r = radius, h = height up to its walk; o.roof = height of the roof (nil = none), o.slits = { { degrees, y }, ... }
	local function tower(frame, r, h, o)
		ring("Tower", "brick", STONE, r + 1.2, 2.4, frame)
		ring("Tower", "brick", LIGHT, r + 0.8, 1, frame * CF(0, 2.4, 0))
		ring("Tower", "brick", STONE, r, h, frame)
		ring("Tower", "brick", LIGHT, r + 0.5, 1.1, frame * CF(0, h * 0.52, 0))
		ring("Tower", "brick", LIGHT, r + 0.7, 1, frame * CF(0, h - 3, 0))
		for i = 0, 11 do
			local side = frame * yaw(i * 30)
			box("Bracket", "brick", LIGHT, V(1.4, 1.8, 1.8), side * CF(0, h - 1.1, r + 0.6))
			box("Battlement", "brick", STONE, V((r + 1.7) * SIDE * 0.56, 2.6, 1.6), side * CF(0, h + 4.2, r + 0.9))
			box("Battlement", "brick", LIGHT, V((r + 1.7) * SIDE * 0.56 + 0.5, 0.6, 2), side * CF(0, h + 5.7, r + 0.9))
		end
		ring("Tower", "brick", STONE, r + 1.7, 3.2, frame * CF(0, h - 0.2, 0))
		for _, s in o.slits or {} do
			slit(frame * yaw(s[1]) * CF(0, s[2], r + 0.1))
		end
		if o.roof then
			ring("Tower", "brick", STONE, r - 1.4, 5, frame * CF(0, h + 3, 0))
			cone("Roof", "brick", ROOF, r - 0.1, o.roof, frame * CF(0, h + 7, 0))
			bit("Knob", "gold", GOLD, V(1.6, 1.6, 1.6), frame * CF(0, h + 7 + o.roof, 0) * yaw(45))
			if o.flag then
				flag(frame * CF(0, h + 7 + o.roof, 0) * yaw(o.flag), CRIMSON)
			end
		end
	end
	-- the wall of the game from one tower to the next one, its battlements outside
	local function wall(ax, az, bx, bz, y)
		local a, b = V(ax, y or 0, az), V(bx, y or 0, bz)
		local long = (b - a).Magnitude
		local n = math.max(1, math.round(long / 25))
		local middle = (a + b) / 2
		local out = (b - a):Cross(V(0, 1, 0)).Unit
		if out:Dot(V(middle.X, 0, middle.Z)) < 0 then
			out = -out
		end
		for i = 1, n do
			local p = a:Lerp(b, (i - 0.5) / n)
			put("MurObronny1", V(long / n / 13, 2, 2), R.CFrame.lookAt(p, p + out))
		end
		bit("Dark", "brick", DARK, V(0.4, 7, long), R.CFrame.lookAt(middle, b) * CF(0, 10, 0)) -- or the sky shines through the loopholes
	end
	local function spot(name, frame) -- frame looks at the players along +Z
		bit(name .. "Spot", "plain", WHITE, V(2, 1, 2), frame * yaw(180), 1)
	end

	------------------------------------------------------------------------ ground
	box("Grass", "grass", WHITE, V(580, 6, 580), CF(0, -3, 0)) -- up to the mountains (lobby/budowanie/Mountains)
	local function pave(frame, columns, rows, side) -- flat stones: columns along X and rows along Z, frame = the middle
		for i = 1, columns do
			for j = 1, rows do
				local edge = i == 1 or i == columns or j == 1 or j == rows
				if not edge or random(0, 1) < 0.9 then
					local shade = random(0.8, 1)
					local f = frame * CF((i - (columns + 1) / 2) * side + random(-0.2, 0.2), random(0, 0.05), (j - (rows + 1) / 2) * side + random(-0.2, 0.2))
					bit("Slab", "stone", C(shade * 0.88, shade * 0.93, shade), V(side * random(0.84, 0.95), 0.36, side * random(0.84, 0.95)), f * yaw(random(-4, 4)))
				end
			end
		end
	end

	------------------------------------------------------------------------ the gate
	group("Gate")
	local GATE_Z = -71
	for _, s in { -1, 1 } do
		local f = CF(s * 19, 0, GATE_Z)
		tower(f, 9.5, 35, { roof = 21, flag = 20, slits = { { -s * 30, 13 }, { s * 30, 24 }, { -s * 60, 26 } } })
		banner(f * CF(0, 33, 9.9), 5.6, 15, CRIMSON)
		torch(f * yaw(-s * 30) * CF(0, 7, 9.6))
	end
	put("Przeslo1", V(1.45, 1.5, 1.9), CF(0, 0, -67) * yaw(180))
	box("GateHouse", "brick", STONE, V(20, 13, 9), CF(0, 28.9, -67.5))
	box("GateHouse", "brick", LIGHT, V(20, 1, 10.4), CF(0, 22.9, -67.5))
	box("GateHouse", "brick", LIGHT, V(20, 1.2, 10.8), CF(0, 36, -67.5))
	for i = -2, 2 do
		box("Battlement", "brick", STONE, V(2.4, 2.6, 1.6), CF(i * 4, 37.9, -63.2))
		box("Battlement", "brick", LIGHT, V(2.9, 0.6, 2), CF(i * 4, 39.4, -63.2))
	end
	for _, s in { -1, 1 } do -- the passage behind the arch
		box("GateHouse", "brick", STONE, V(12, 34, 20), CF(s * 13, 17, -82))
	end
	box("GateHouse", "brick", STONE, V(16, 14, 20), CF(0, 27, -82))
	do
		local s = board("Title", V(17.4, 6.4, 0.6), CF(0, 29.4, -62.8), 28)
		text(s, "Name", "TELEPORTS", RGB(255, 205, 50), 0.33, 1.8)
		text(s, "Players", "1-4 PLAYERS", WHITE, 0.73, 1.3)
	end
	for i = -3, 3 do -- the portcullis is down
		bit("Portcullis", "iron", IRON, V(0.8, 18, 0.8), CF(i * 2.1, 9, -73)).CastShadow = true
	end
	for i = 0, 5 do
		bit("Portcullis", "iron", IRON, V(14, 0.7, 0.6), CF(0, 2.2 + i * 2.9, -73)).CastShadow = true
	end

	------------------------------------------------------------------------ teleports
	local chambers = Instance.new("Folder")
	chambers.Name = "Chambers"
	chambers.Parent = root
	local ARCH, DEEP = 1.1, 14 -- scale of the arches, the room behind an arch
	local WIDE = 14 * ARCH
	-- f = middle of the threshold
	local function chamber(n, f)
		local model = Instance.new("Model")
		model.Name = "Chamber" .. n
		model:SetAttribute("Number", n)
		model.Parent = chambers
		into = model
		put("Przeslo1", ARCH, f * yaw(180))
		local w, h = 9.8, 12.6
		local door = box("Door", "neon", PORTAL, V(w, h, 0.4), f * CF(0, h / 2, 0), { see = 0.45, ghost = true })
		door.CanCollide = true
		door:SetAttribute("Glow", true)
		light(door, PORTAL, 12, 0.5)
		for i = 0, 19 do -- a spiral with two arms in front of it, LobbyMotion turns it
			local a, r = i % 2 * pi + i * 0.21, 0.5 + i * 0.2
			local size = 1.35 - i * 0.04
			bit("Swirl", "neon", RGB(226, 214, 255), V(size, size, 0.2), f * CF(0, h / 2, 0.35) * Angles(0, 0, a) * CF(r, 0, 0) * Angles(0, 0, 0.5), 0.35)
		end
		box("Floor", "stone", RGB(214, 214, 224), V(WIDE, 0.6, DEEP + 2), f * CF(0, -0.1, -DEEP / 2 - 1))
		box("Back", "brick", STONE, V(WIDE, 15, 1), f * CF(0, 7.5, -DEEP - 1.5))
		box("Ceiling", "wood", WOOD, V(WIDE, 0.6, DEEP + 1), f * CF(0, 14.4, -DEEP / 2 - 1.5))
		barrier("Inside", V(1, 1, 1), f * CF(0, 3.5, -DEEP / 2) * yaw(180)).CanCollide = false
		barrier("Exit", V(1, 1, 1), f * CF(0, 3.5, 9) * yaw(180)).CanCollide = false
		barrier("Roof", V(WIDE, 1, DEEP + 3), f * CF(0, 14, -DEEP / 2))
		for _, s in { -1, 1 } do
			barrier("Side", V(1, 15, DEEP + 3), f * CF(s * 6.2, 7.5, -DEEP / 2))
			barrier("End", V(WIDE, 15, 1), f * CF(0, 7.5, if s < 0 then -DEEP - 0.8 else -0.6))
		end
		local s = board("Sign", V(10.4, 4.6, 0.5), f * CF(0, 15.5, 4.3), 32)
		text(s, "Name", "TELEPORT " .. n, RGB(255, 205, 50), 0.18, 0.98)
		text(s, "Count", "0/4", WHITE, 0.5, 1.6)
		text(s, "Status", "WALK IN", RGB(150, 235, 160), 0.83, 0.84)
		into = root
	end
	local BEND, LONG = 14, 4 * WIDE
	for _, s in { -1, 1 } do
		local wing = CF(s * 29, 0, -69.5) * yaw(-s * BEND) -- x = along the arches (s * x goes away from the gate), +Z = into the yard
		for i = 0, 3 do
			chamber(if s < 0 then 4 - i else 5 + i, wing * CF(s * (i + 0.5) * WIDE, 0.2, 0))
		end
		group("Teleports")
		for i = 0, 4 do
			local f = wing * CF(s * i * WIDE, 0, 0)
			box("Pillar", "brick", STONE, V(3, 15, DEEP + 2), f * CF(0, 7.5, -DEEP / 2 - 2))
			torch(f * CF(0, 8.6, 2.2))
		end
		-- a roof over the rooms, up to the high wall behind them
		local low, high, back = 16.6, 25.6, -17.4
		local front = 3.4
		local slope = math.atan2(high - low, front - back)
		local middle = wing * CF(s * LONG / 2, (low + high) / 2, (front + back) / 2)
		box("Roof", "brick", ROOF, V(LONG + 2, 0.9, (front - back) / math.cos(slope)), middle * Angles(slope, 0, 0))
		box("Eaves", "wood", WOOD, V(LONG + 2, 0.7, 0.9), wing * CF(s * LONG / 2, low - 0.2, front))
		box("WallFoot", "brick", STONE, V(LONG + 8, 7.4, 8.4), wing * CF(s * LONG / 2, 3.7, -21))
		for i = 0, 2 do
			put("MurObronny1", V((LONG + 6) / 3 / 13, 2, 2), wing * CF(s * ((i + 0.5) * (LONG + 6) / 3 - 3), 7.4, -21))
		end
	end

	------------------------------------------------------------------------ walls and towers around the yard
	group("Walls")
	local WEST = { { -100, -64 }, { -115, -16 }, { -108, 34 }, { -76, 72 } }
	local EAST = { { 100, -64 }, { 112, -18 }, { 104, 30 }, { 74, 70 } }
	tower(CF(-100, 0, -64), 11, 31, { roof = 20, slits = { { 40, 18 }, { 70, 9 } } })
	tower(CF(100, 0, -64), 11, 39, { roof = 24, flag = -30, slits = { { -40, 18 }, { -70, 9 }, { -40, 30 } } })
	put("Wieza1", V(2.1, 2.1, 2.1), CF(-115, 0, -16) * yaw(-86))
	tower(CF(-108, 0, 34), 9, 30, { roof = 18, slits = { { 100, 19 } } })
	put("Wieza1", V(2, 1.9, 2), CF(-76, 0, 72) * yaw(-140))
	tower(CF(112, 0, -18), 9, 28, { roof = 18, slits = { { -90, 18 } } })
	put("Wieza1", V(2.1, 2.2, 2.1), CF(104, 0, 30) * yaw(100))
	tower(CF(74, 0, 70), 9, 32, { roof = 19, slits = { { -140, 20 } } })
	for _, side in { WEST, EAST } do
		for i = 1, 3 do
			wall(side[i][1], side[i][2], side[i + 1][1], side[i + 1][2])
		end
	end
	wall(-76, 72, -28, 80)
	wall(74, 70, 28, 80)

	------------------------------------------------------------------------ the keep behind the start
	group("Keep")
	local K = CF(0, 5, 66) * yaw(180) -- the middle of its front on the terrace, +Z looks at the yard
	box("Hall", "brick", STONE, V(42, 38, 28), K * CF(0, 14, -14))
	box("Hall", "brick", LIGHT, V(43.4, 1.4, 29.4), K * CF(0, 16.4, -14))
	box("Hall", "brick", LIGHT, V(44, 1.6, 30), K * CF(0, 32.6, -14))
	for _, s in { -1, 1 } do
		-- so steep that the sun behind the keep does not shine white on the side that the yard sees
		box("Roof", "brick", ROOF, V(44, 23, 12), K * CF(0, 44.6, -14 + s * 6) * yaw(if s > 0 then 180 else 0), { class = "WedgePart" })
		tower(K * CF(s * 25, -5, -3), 8, 44, { roof = 20, flag = 200, slits = { { s * 20, 15 }, { -s * 20, 29 }, { s * 20, 38 } } })
		for _, x in { 7, 15 } do
			window(K * CF(s * x, 24.6, 0.1), 3.4, 7)
		end
		window(K * CF(s * 14, 8, 0.1), 3.4, 6.4)
	end
	tower(K * CF(-10, -5, -33), 10, 68, { roof = 27, flag = 160, slits = { { 0, 56 }, { 30, 62 }, { -30, 50 } } })
	tower(K * CF(14, -5, -28), 6.5, 52, { roof = 18, slits = { { 0, 46 } } })
	put("Przeslo1", V(1.15, 1.15, 1.2), K * CF(0, 0, 2.4) * yaw(180))
	banner(K * CF(0, 31, 0.5), 6, 11, CRIMSON)
<<<<<<< HEAD
=======
	box("KeepDoor", "wood", RGB(52, 34, 24), V(10.4, 13.4, 0.4), K * CF(0, 6.7, 0.1)) -- or the camera goes through between the two leaves
>>>>>>> d21e762
	for _, s in { -1, 1 } do
		box("KeepDoor", "wood", WOOD, V(5.2, 13.4, 0.8), K * CF(s * 2.65, 6.7, 0.6))
		for _, y in { 2.4, 6, 9.6 } do
			bit("Hinge", "iron", IRON, V(4.8, 0.6, 0.3), K * CF(s * 2.6, y, 1.1))
		end
		bit("Handle", "gold", GOLD, V(0.5, 1.4, 0.5), K * CF(s * 0.8, 5, 1.3))
		torch(K * CF(s * 7.6, 5, 2.4))
	end
	do -- the sun is behind the keep, so a soft light from the yard shows its front
		local l = Instance.new("SpotLight")
		l.Face, l.Angle, l.Range, l.Brightness, l.Color, l.Shadows = Enum.NormalId.Front, 120, 60, 0.9, RGB(255, 236, 210), false
		l.Parent = bit("KeepLight", "plain", WHITE, V(1, 1, 1), K * CF(0, 14, 40), 1)
	end
	-- the terrace with the start and its stairs
	local TX, TZ, STEPS = 27, 26, 8
	box("Terrace", "brick", STONE, V(TX * 2, 5, TZ), K * CF(0, -2.5, TZ / 2))
	pave(K * CF(0, -0.12, TZ / 2), 14, 7, 3.7)
	for _, s in { -1, 1 } do
		box("Parapet", "brick", STONE, V(TX - 11, 2.4, 1.6), K * CF(s * (TX + 11) / 2, 1.1, TZ - 0.8))
		box("Parapet", "brick", LIGHT, V(TX - 10.6, 0.6, 2.2), K * CF(s * (TX + 11) / 2, 2.6, TZ - 0.8))
		box("Parapet", "brick", STONE, V(1.6, 2.4, TZ - 8), K * CF(s * (TX - 0.8), 1.1, TZ / 2 + 4))
		box("Parapet", "brick", LIGHT, V(2.2, 0.6, TZ - 8), K * CF(s * (TX - 0.8), 2.6, TZ / 2 + 4))
		-- a block with fire on each side of the stairs
		box("Block", "brick", STONE, V(3.4, 5.6, 12), K * CF(s * 12.7, -2.6, TZ + 5.4))
		box("Block", "brick", LIGHT, V(4, 0.7, 12.6), K * CF(s * 12.7, 0.5, TZ + 5.4))
		box("Bowl", "iron", IRON, V(2.8, 1.2, 2.8), K * CF(s * 12.7, 1.4, TZ + 9.2))
		bit("Flame", "neon", RGB(255, 104, 28), V(2, 1.6, 2), K * CF(s * 12.7, 2.6, TZ + 9.2))
		light(bit("Flame", "neon", RGB(255, 168, 80), V(1.1, 1.8, 1.1), K * CF(s * 12.7, 3.7, TZ + 9.2)), FIRE, 16, 0.5)
	end
	local function carpet(frame, long) -- red with golden edges, frame = the middle on the floor
		bit("Carpet", "cloth", CRIMSON, V(8, 0.3, long), frame)
		for _, s in { -1, 1 } do
			bit("Carpet", "gold", GOLD, V(0.6, 0.34, long), frame * CF(s * 3.6, 0, 0))
		end
	end
	carpet(K * CF(0, 0.08, TZ / 2 + 1), TZ - 2)
	for i = 1, STEPS do
		local y = -i * 5 / (STEPS + 1)
		local f = K * CF(0, y, TZ + (i - 0.5) * 1.5)
		box("Step", "stone", if i % 2 == 0 then RGB(228, 238, 252) else RGB(206, 216, 232), V(22, 5 + y, 1.5), f * CF(0, -(5 + y) / 2, 0))
		carpet(f, 1.5)
		carpet(f * CF(0, 0.28, -0.75) * Angles(pi / 2, 0, 0), 0.7)
	end
	carpet(K * CF(0, -0.28, TZ) * Angles(pi / 2, 0, 0), 0.7)
	local start = box("Start", "stone", RGB(240, 240, 250), V(4, 1, 4), K * CF(0, -0.42, TZ - 5) * yaw(180), { class = "SpawnLocation" })
	start.Neutral, start.Duration = true, 0
	into = root

	------------------------------------------------------------------------ shops and the wheel
	group("Shops")
	local shop = CF(-93.4, 0, 7) * yaw(97) -- the middle of the front, +Z = to the yard
	pave(shop * CF(0, 0.02, 6), 12, 4, 3.6)
	box("Floor", "stone", RGB(214, 214, 224), V(41, 0.8, 13.5), shop * CF(0, 0.2, -6))
	box("Back", "wood", WOOD, V(40, 14, 0.8), shop * CF(0, 7, -12.4))
	for i = 0, 3 do
		local x = (i - 1.5) * 13
		box("Post", "wood", WOOD, V(1.3, 11.4, 1.3), shop * CF(x, 5.7, 0.4))
		box("Beam", "wood", WOOD, V(1, 1, 13.4), shop * CF(x, 12.6, -6) * Angles(rad(17), 0, 0))
	end
	box("Beam", "wood", WOOD, V(41.6, 1.2, 1.4), shop * CF(0, 11.6, 0.4))
	box("Roof", "brick", ROOF, V(43.6, 0.8, 17), shop * CF(0, 14, -5.6) * Angles(rad(17), 0, 0))
	for bay = -1, 1 do
		local f = shop * CF(bay * 13, 0, 0)
		local stripe = ({ RGB(70, 110, 230), CRIMSON, RGB(70, 110, 230) })[bay + 2]
		for i = 0, 7 do -- a striped awning
			local color = if i % 2 == 0 then stripe else CREAM
			local x = (i - 3.5) * 1.46
			bit("Awning", "cloth", color, V(1.46, 0.3, 5), f * CF(x, 9.7, 2.8) * Angles(rad(27), 0, 0)).CastShadow = true
			bit("Awning", "cloth", color, V(1.46, 1.2, 0.3), f * CF(x, 8.1, 5))
		end
		box("Counter", "wood", WOOD, V(11, 3.2, 2.4), f * CF(0, 1.8, -0.6))
		box("Counter", "wood", RGB(255, 246, 236), V(11.8, 0.5, 3.2), f * CF(0, 3.6, -0.6))
		box("Shelf", "wood", WOOD, V(11, 0.5, 2), f * CF(0, 6, -11.2))
	end
	do
		local s = board("ShopSign", V(11, 4, 0.6), shop * CF(0, 14.6, 2), 22)
		text(s, "Name", "SHOP", RGB(255, 205, 50), 0.5, 2.4)
		local counter = 3.85
		prop("Moby", "Szkielet", 1.15, shop * CF(0, 1.6, -4), V(3.7, 6.5, 3.6))
		for _, x in { -13, 0, 13 } do
			bit("Chain", "iron", IRON, V(0.2, 4.5, 0.2), shop * CF(x, 11.55, -6))
			light(bit("Lamp", "neon", RGB(255, 168, 80), V(1, 1.2, 1), shop * CF(x, 8.8, -6)), FIRE, 16, 1.1)
		end
		prop("WeaponMeshes", "Scythe", 0.75, shop * CF(-15.6, 1.4, -11.4), V(11.8, 15.7, 1.5))
		prop("WeaponMeshes", "Spear", 0.75, shop * CF(-9.6, 0.8, -11.4), V(5.1, 17, 2))
		prop("WeaponMeshes", "Revolver", 0.6, shop * CF(-15.6, counter, -0.6) * yaw(90), V(1.3, 4.7, 6.9))
		prop("WeaponMeshes", "Shuriken", 0.6, shop * CF(-11, counter, -0.6), V(5.2, 0.9, 5.2))
		for i = 0, 2 do
			if i ~= 1 then
				prop("WeaponMeshes", "Flask", 0.7, shop * CF(-4 + i * 4, counter, -0.6), V(2.9, 4.6, 3.2))
			end
			prop("WeaponMeshes", "Flask", 0.7, shop * CF(-4 + i * 4, 6.25, -11.2), V(2.9, 4.6, 3.2))
			prop("VaseMeshes", if i == 1 then "MossyVase" else "ClayVase", 2, shop * CF(9 + i * 4, counter, -0.6), V(1.3, 1.8, 1.2))
			prop("VaseMeshes", if i == 1 then "ClayVase" else "MossyVase", 2, shop * CF(9 + i * 4, 6.25, -11.2), V(1.3, 1.8, 1.2))
		end
		prop("WeaponMeshes", "Boulder", 1, shop * CF(17.6, 0.2, 4.4), V(4.1, 3.8, 4))
	end
	local wheel = CF(-97.1, 0, -36.9) * yaw(72.7)
	pave(wheel * CF(0, 0.02, 8), 6, 5, 3.6)
	into = root
	spot("Shop", shop * CF(0, 0.5, -0.6))
	spot("Wheel", wheel * CF(0, 0.5, 0))
	spot("Class", CF(82, 0.5, -4) * yaw(-90))

	------------------------------------------------------------------------ paths, trees, bushes, rocks and grass
	group("Garden")
	pave(CF(0, 0.02, -13), 4, 26, 3.6)
	pave(CF(-45, 0.02, 5) * yaw(-1), 21, 3, 3.6)
	for _, s in { -1, 1 } do
		pave(CF(s * 29, 0.02, -69.5) * yaw(-s * BEND) * CF(s * 31, 0, 8), 18, 3, 3.6)
	end
	for _, t in {
		{ 1, 64, 36, 1.25, 40 }, { 4, 86, 42, 1.2, 200 }, { 3, 88, -36, 1.2, 100 }, { 1, 45, 57, 1, 160 },
		{ 4, -50, 58, 1.1, 20 }, { 1, -74, 52, 1.2, 130 }, { 3, -92, 44, 1.1, 250 },
	} do
		put("Drzewo" .. t[1], t[4], CF(t[2], 0, t[3]) * yaw(t[5]))
	end
	for _, b in {
		{ 2, 54, 36, 1.2 }, { 1, 70, 40, 1.3 }, { 3, 92, 26, 1.2 }, { 2, 97, -40, 1.3 }, { 1, 94, -46, 1.2 }, { 4, 100, 6, 1.2 },
		{ 2, 34, 46, 1.2 }, { 1, 33, 40, 1 }, { 2, -34, 45, 1.2 }, { 3, -33, 39, 1 }, { 1, -62, 50, 1.3 }, { 2, -84, 50, 1.4 },
		{ 1, -96, 32, 1.1 }, { 4, -90, -17, 1.1 }, { 2, 60, 60, 1.4 }, { 1, -60, 62, 1.4 },
	} do
		put("Krzak" .. b[1], b[4], CF(b[2], 0, b[3]) * yaw(b[2] * 7))
	end
	for _, s in { { 5, 90, 46, 1.4 }, { 1, 98, -28, 1.3 }, { 6, 50, 58, 1.3 }, { 3, -70, 58, 1.3 }, { 8, 101, 14, 1.3 }, { 7, -46, 52, 1.2 } } do
		put("Skala" .. s[1], s[4], CF(s[2], 0, s[3]) * yaw(s[3] * 5))
	end
	local GRASS = { 1, 2, 4, 5, 7, 8, 10 } -- the others are higher than a player
	for i = -3, 3 do
		for j = -2, 2 do
			if i ~= 0 and (i > -3 or j == -2 or j == 2) then -- not through the stones at the shop and the wheel
				put("Trawa" .. GRASS[(i * 3 + j * 5 + 40) % #GRASS + 1], 0.85, CF(i * 27, 0, j * 25 - 4) * yaw((i + j) * 90), { flat = true })
			end
		end
	end
	-- outside: the road from the gate and a forest up to the mountains
	pave(CF(0, 0.02, -132), 4, 26, 3.6)
	for i = 1, 46 do
		local a, far = i * 137.5, random(142, 205)
		local x, z = math.sin(rad(a)) * far, -math.cos(rad(a)) * far
		if math.abs(x) > 17 or z > 0 then
			local tall = i % 3 ~= 0
			put("Drzewo" .. (if tall then 5 + i % 2 else 1 + i % 4), if tall then random(1, 1.35) else 1.5, CF(x, 0, z) * yaw(a * 3), { flat = true })
		end
	end

	------------------------------------------------------------------------ nobody leaves the yard
	-- An invisible wall without a hole, up to the sky, behind the doors of the teleports. lobby/testy/Walls.test.luau looks for holes
	group("InvisibleWall")
	local fence = { { 0, -72 }, { 29, -70.5 }, { 88.6, -55.6 } }
	for _, p in { { 95, -56 }, { 106.6, -16 }, { 99, 28 }, { 70, 64 }, { 27, 72 }, { 0, 67 } } do
		table.insert(fence, p)
	end
	for _, p in { { -27, 72 }, { -72, 66 }, { -102.6, 32 }, { -109.4, -16 }, { -95, -56 }, { -88.6, -55.6 }, { -29, -70.5 }, { 0, -72 } } do
		table.insert(fence, p)
	end
	for i = 2, #fence do
		local a, b = V(fence[i - 1][1], 0, fence[i - 1][2]), V(fence[i][1], 0, fence[i][2])
		barrier("InvisibleWall", V(1, 222, (b - a).Magnitude + 1), R.CFrame.lookAt((a + b) / 2, b) * CF(0, 110, 0))
	end
	return root
end
