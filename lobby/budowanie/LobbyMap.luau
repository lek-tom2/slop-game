-- lobby/budowanie/LobbyMap: builds workspace.Lobby, run by lobby/zbuduj.luau. A town square; every chamber is a house. The owner
-- chose it from five looks (29.12.2026). What SSS.Lobby needs: Model Chambers.ChamberN (attribute Number) with Door, Inside, Exit
-- and Sign. Parts with the attribute Glow change color with the state of their chamber. A chamber looks along +Z of its frame.
-- WheelSpot, ShopSpot and ClassSpot: invisible parts on the floor, front to the players, for the wheel, the shop and the classes.
-- Models that only show the size of these places. Set one to false when the real one is in the lobby.
local PLACEHOLDER = { Wheel = false, Shop = true, Class = true }
return function(R)
	local V, CF, RGB = R.Vector3.new, R.CFrame.new, R.Color3.fromRGB
	local Angles, Instance, Enum = R.CFrame.Angles, R.Instance, R.Enum
	local WHITE = RGB(255, 255, 255)
	local random = { seed = 11 }
	function random.next(a, b)
		random.seed = (random.seed * 16807) % 2147483647
		return a + (b - a) * random.seed / 2147483647
	end

	local root = Instance.new("Folder")
	root.Name = "Lobby"
	local into = root
	local MATERIAL = {
		grass = { "Grass", "TrawaPixel" }, stone = { "Rock", "SkalaPixel" }, brick = { "Brick", "RuinyPixel" },
		wood = { "Wood", "DrewnoPixel" }, bark = { "Wood", "KoraPixel" }, gold = { "Metal", "ZlotoPixel" }, leaves = { "LeafyGrass", "LisciePixel" },
		neon = { "Neon", "" }, plain = { "SmoothPlastic", "" },
	}
	local function box(name, material, color, size, frame, options)
		options = options or {}
		local p = Instance.new(options.class or "Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = frame
		p.Material = Enum.Material[MATERIAL[material][1]]
		p.MaterialVariant = MATERIAL[material][2]
		p.Color = color
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Transparency = options.see or 0
		p.CanCollide = not options.ghost
		p.CanTouch = false
		p.CanQuery = not options.ghost
		p.CastShadow = not options.ghost
		p.Parent = into
		return p
	end
	local function light(part, color, range, brightness)
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = color, range, brightness, false
		l.Parent = part
	end
	local function text(parent, name, words, color, y, height)
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.FontFace = R.Font.new("rbxasset://fonts/families/PressStart2P.json") -- Enum.Font.Arcade
		t.Text = words
		t.TextColor3 = color
		t.TextScaled = true
		t.Size = R.UDim2.fromScale(0.94, height)
		t.Position = R.UDim2.fromScale(0.03, y)
		t.Parent = parent
	end
	local function screen(part, face)
		local s = Instance.new("SurfaceGui")
		s.Name = "Screen"
		s.Face = Enum.NormalId[face or "Back"] -- Back is +Z
		s.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		s.PixelsPerStud = 40
		s.LightInfluence = 0
		s.Parent = part
		return s
	end

	local chambers = Instance.new("Folder")
	chambers.Name = "Chambers"
	chambers.Parent = root
	local COUNT = 8
	-- what SSS.Lobby needs; f = middle of the threshold, w and h = the doorway, deep = how far inside
	local function chamber(n, f, w, h, deep, color, sign, build)
		local model = Instance.new("Model")
		model.Name = "Chamber" .. n
		model:SetAttribute("Number", n)
		model.Parent = chambers
		into = model
		build()
		local door = box("Door", "neon", color, V(w, h, 0.4), f * CF(0, h / 2, 0), { see = 0.7, ghost = true })
		door.CanCollide = true
		door:SetAttribute("Glow", true)
		light(door, color, 11, 0.6)
		box("Inside", "plain", WHITE, V(1, 1, 1), f * CF(0, 3.5, -deep / 2) * Angles(0, math.pi, 0), { see = 1, ghost = true })
		box("Exit", "plain", WHITE, V(1, 1, 1), f * CF(0, 3.5, 9) * Angles(0, math.pi, 0), { see = 1, ghost = true })
		box("Roof", "plain", WHITE, V(w + 8, 1, deep + 4), f * CF(0, 22, -deep / 2), { see = 1, ghost = true }).CanCollide = true
		for _, s in { -1, 1 } do -- so that nobody jumps out over a wall
			box("Side", "plain", WHITE, V(1, 22, deep + 4), f * CF(s * (w / 2 + 3.6), 11, -deep / 2), { see = 1, ghost = true }).CanCollide = true
			box("End", "plain", WHITE, V(w + 8, 22, 1), f * CF(0, 11, if s < 0 then -deep - 1 else -0.3), { see = 1, ghost = true }).CanCollide = true
		end
		local board = box("Sign", "plain", RGB(28, 32, 62), V(10, 4.6, 0.5), sign)
		local s = screen(board)
		text(s, "Name", "CHAMBER " .. n, RGB(255, 205, 50), 0.06, 0.24)
		text(s, "Count", "0/4", WHITE, 0.32, 0.36)
		text(s, "Status", "WALK IN", RGB(150, 235, 160), 0.71, 0.22)
		into = root
	end
	-- players appear anywhere on the SpawnLocation, so it is small and at the back: from there the whole title can be seen
	local function start(frame)
		box("StartFloor", "stone", WHITE, V(14, 1, 14), frame)
		local p = box("Start", "stone", WHITE, V(4, 1, 4), frame * CF(0, 0.02, 3), { class = "SpawnLocation" })
		p.Neutral, p.Duration = true, 0
		return p
	end
	-- a circle out of n blocks turned against each other
	local function round_(name, material, color, radius, height, frame, n)
		n = n or 4
		local side = 2 * radius * math.tan(math.pi / (4 * n)) * 1.002
		for i = 0, n * 2 - 1 do
			box(name, material, color, V(2 * radius, height, side), frame * CF(0, (i % 2) * 0.02, 0) * Angles(0, i * math.pi / (2 * n), 0))
		end
	end
	-- a small detail: nobody bumps into it and it throws no shadow
	local function bit(name, material, color, size, frame, see)
		return box(name, material, color, size, frame, { ghost = true, see = see })
	end
	local function shade(color, k) -- a little darker or lighter
		return if k < 0 then color:Lerp(RGB(0, 0, 0), -k) else color:Lerp(WHITE, k)
	end
	local function tree(x, y, z, size, tint, far)
		local k = size
		local at = CF(x, y, z) * Angles(0, x * 3 + z, 0)
		local green = tint or RGB(140, 235, 120)
		box("Trunk", "bark", RGB(170, 120, 82), V(2.2, 11, 2.2) * k, at * CF(0, 5.5 * k, 0))
		if not far then
			for i = 0, 3 do
				bit("Root", "bark", RGB(170, 120, 82), V(1.1, 1.2, 2.6) * k, at * Angles(0, i * 1.57 + 0.5, 0) * CF(0, 0.4 * k, -1.6 * k) * Angles(-0.3, 0, 0))
			end
			bit("Branch", "bark", RGB(170, 120, 82), V(0.8, 4.4, 0.8) * k, at * CF(-1.7 * k, 9.4 * k, 1.2 * k) * Angles(0.4, 0, 0.7))
			bit("Branch", "bark", RGB(170, 120, 82), V(0.8, 4, 0.8) * k, at * CF(1.6 * k, 10 * k, -0.6 * k) * Angles(-0.2, 0, -0.8))
		end
		for i, c in { { 0, 13, 0, 9.4, 5.6 }, { 2.4, 16.4, -1.4, 7, 5 }, { -1, 20, 0.8, 5, 3.8 }, { -3.4, 13.6, 2.8, 6, 4.6 }, { 3.2, 12.8, 2.8, 5, 4 }, { -2.8, 17, -2, 4.6, 3.6 } } do
			if not far or i < 5 then
				local f = at * CF(c[1] * k, c[2] * k, c[3] * k) * Angles(0, i * 0.5, 0)
				bit("Leaves", "leaves", shade(green, i % 3 * 0.12 - 0.1), V(c[4], c[5], c[4]) * k, f).CastShadow = true
				if not far then
					bit("Leaves", "leaves", shade(green, 0.2), V(c[4] * 0.5, c[5] * 0.4, c[4] * 0.5) * k, f * CF(c[4] * 0.2 * k, c[5] * 0.42 * k, c[4] * 0.16 * k))
					bit("Apple", "plain", RGB(230, 50, 56), V(0.8, 0.8, 0.8) * k, f * CF(c[4] * 0.36 * k, -c[5] * 0.4 * k, c[4] * 0.5 * k))
				end
			end
		end
	end
	local function torch(frame, color)
		box("Pole", "wood", RGB(190, 160, 130), V(0.7, 4, 0.7), frame * CF(0, 2, 0))
		box("Holder", "gold", RGB(210, 190, 150), V(1.3, 0.6, 1.3), frame * CF(0, 4.1, 0))
		box("Flame", "neon", color, V(0.9, 1.1, 0.9), frame * CF(0, 4.9, 0), { ghost = true })
		local tip = box("Flame", "neon", color:Lerp(WHITE, 0.45), V(0.45, 0.9, 0.45), frame * CF(0.1, 5.8, 0), { ghost = true })
		light(tip, color, 22, 1.6)
	end
	local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
	local function at(angle, distance, y) -- degrees from the north, +Z looks at the middle
		return Angles(0, -rad(angle), 0) * CF(0, y or 0, -distance)
	end
	-- a wedge whose slope looks along -Z of its frame
	local function wedge(name, material, color, size, frame)
		return box(name, material, color, size, frame, { class = "WedgePart" })
	end
	-- a roof out of rows of tiles with its triangle to the front (+Z); w wide, h high, d deep, frame = middle of its bottom
	local function gable(color, wall, w, h, d, frame, over, rows)
		local long, tilt = math.sqrt(h * h + w * w / 4) + over * 1.6, math.atan2(h, w / 2)
		local step = long / rows
		for _, s in { -1, 1 } do
			wedge("Gable", "plain", wall, V(d, h, w / 2), frame * CF(s * w / 4, h / 2, 0) * Angles(0, s * -pi / 2, 0))
			local slope = frame * CF(s * (w / 4 + 0.5), h / 2 - 0.1, 0) * Angles(0, 0, -s * tilt)
			box("Roof", "plain", shade(color, -0.25), V(long, 0.6, d + over * 2 - 0.4), slope * CF(0, 0.3, 0))
			for i = 0, rows - 1 do
				local row = slope * CF(s * (-long / 2 + (i + 0.5) * step), 0.8, 0) * Angles(0, 0, s * 0.07)
				bit("Tiles", "plain", shade(color, if i % 2 == 0 then 0.05 else -0.08), V(step + 0.4, 0.6, d + over * 2), row).CastShadow = true
				for k = 1, if rows > 5 then 3 else 0 do -- single tiles of another shade
					bit("Tile", "plain", shade(color, if k % 2 == 0 then -0.2 else 0.18), V(step * 0.92, 0.3, 1.5), row * CF(0, 0.24 + k * 0.05, random.next(-d / 2, d / 2)))
				end
			end
			for _, z in { -1, 1 } do
				bit("Barge", "wood", RGB(205, 150, 110), V(long + 0.4, 1.5, 0.5), slope * CF(0, 0.1, z * (d / 2 + over + 0.1)))
			end
		end
		box("Ridge", "plain", shade(color, -0.3), V(1.8, 1.2, d + over * 2 + 0.6), frame * CF(0, h + 1.4, 0))
		for i = 0, 5 do
			bit("Ridge", "plain", shade(color, 0.1), V(2.2, 0.6, 1.2), frame * CF(0, h + 1.9, (i - 2.5) * (d + over) / 5.4))
		end
	end
	-- a pointed roof out of steps
	local function cone(material, color, r, h, frame, steps)
		steps = steps or 7
		for i = 0, steps - 1 do
			round_("Roof", material, color, r * (1 - i / steps), h / steps, frame * CF(0, (i + 0.5) * h / steps, 0), 3)
		end
	end
	local IRON = RGB(66, 68, 84)
	-- a lantern in an iron cage
	local function lantern(frame, color, k)
		local l = bit("Lamp", "neon", color, V(1.1, 1.5, 1.1) * k, frame)
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				bit("Cage", "plain", IRON, V(0.18, 1.7, 0.18) * k, frame * CF(x * 0.62 * k, 0, z * 0.62 * k))
			end
		end
		bit("Cage", "plain", IRON, V(1.7, 0.3, 1.7) * k, frame * CF(0, 0.95 * k, 0))
		bit("Cage", "plain", IRON, V(1, 0.4, 1) * k, frame * CF(0, 1.3 * k, 0))
		bit("Cage", "plain", IRON, V(1.5, 0.25, 1.5) * k, frame * CF(0, -0.9 * k, 0))
		return l
	end
	local function lamp(frame, color, h)
		box("Foot", "stone", RGB(225, 225, 235), V(3, 0.8, 3), frame * CF(0, 0.4, 0))
		box("Foot", "stone", RGB(200, 200, 210), V(2.1, 1, 2.1), frame * CF(0, 1.2, 0))
		box("Post", "wood", RGB(190, 140, 105), V(0.9, h, 0.9), frame * CF(0, h / 2, 0))
		bit("Ring", "plain", IRON, V(1.2, 0.4, 1.2), frame * CF(0, 3, 0))
		bit("Ring", "plain", IRON, V(1.2, 0.4, 1.2), frame * CF(0, h - 2.6, 0))
		bit("Top", "gold", RGB(255, 226, 150), V(1.2, 1.2, 1.2), frame * CF(0, h + 0.5, 0) * Angles(0, 0.78, 0))
		for _, s in { -1, 1 } do
			bit("Arm", "wood", RGB(190, 140, 105), V(0.5, 0.5, 2.8), frame * CF(0, h - 0.8, s * 1.4))
			bit("Brace", "wood", RGB(190, 140, 105), V(0.35, 0.35, 2.2), frame * CF(0, h - 1.7, s * 0.9) * Angles(s * -0.75, 0, 0))
		end
		light(lantern(frame * CF(0, h - 2.4, 2.4), color, 1.15), color, 26, 1.4)
		-- a basket with flowers on the other arm
		bit("Basket", "wood", RGB(220, 160, 110), V(2, 1, 2), frame * CF(0, h - 3, -2.4))
		bit("Rope", "plain", RGB(120, 90, 70), V(0.12, 1.6, 0.12), frame * CF(0, h - 1.7, -2.4))
		bit("Green", "leaves", RGB(150, 240, 130), V(2.6, 0.9, 2.6), frame * CF(0, h - 2.3, -2.4))
		for i, c in { RGB(255, 95, 120), RGB(255, 215, 80), WHITE, RGB(190, 130, 255) } do
			bit("Flower", "plain", c, V(0.7, 0.6, 0.7), frame * CF(0, h - 1.8, -2.4) * Angles(0, i * 1.57, 0) * CF(0.6, 0, 0.6))
		end
	end
	local function crate(frame, k)
		k = k or 1
		box("Crate", "wood", RGB(255, 224, 184), V(2.8, 2.8, 2.8) * k, frame * CF(0, 1.5 * k, 0))
		for _, s in { -1, 1 } do
			for _, r in { 0, 1 } do
				bit("Edge", "wood", RGB(190, 140, 100), V(3.1, 0.5, 3.1) * k, frame * CF(0, (1.5 + s * 1.25) * k, 0))
				bit("Edge", "wood", RGB(190, 140, 100), V(0.5, 3, 0.5) * k, frame * Angles(0, r * pi / 2, 0) * CF(s * 1.33 * k, 1.5 * k, 1.33 * k))
			end
		end
		bit("Plank", "wood", RGB(190, 140, 100), V(0.5, 3.5, 0.2) * k, frame * CF(0, 1.5 * k, 1.42 * k) * Angles(0, 0, 0.78))
	end
	local function barrel(frame, fill)
		round_("Barrel", "wood", RGB(230, 175, 130), 1.25, 3.6, frame * CF(0, 1.8, 0), 2)
		round_("Barrel", "wood", RGB(245, 190, 140), 1.45, 2, frame * CF(0, 1.8, 0), 2)
		round_("Hoop", "plain", IRON, 1.4, 0.35, frame * CF(0, 0.6, 0), 2)
		round_("Hoop", "plain", IRON, 1.4, 0.35, frame * CF(0, 3, 0), 2)
		if fill then
			for i = 0, 4 do
				bit("Fill", "plain", shade(fill, i % 3 * 0.12), V(1, 0.9, 1), frame * Angles(0, i * 1.26, 0) * CF(0.6, 3.8, 0))
			end
		end
	end
	local function sack(frame, color)
		box("Sack", "plain", color, V(2.4, 2, 2), frame * CF(0, 1, 0))
		bit("Sack", "plain", shade(color, 0.12), V(1.8, 0.8, 1.6), frame * CF(0, 2.3, 0))
		bit("Rope", "plain", RGB(150, 105, 70), V(1.2, 0.3, 1.1), frame * CF(0, 2.8, 0))
		bit("Sack", "plain", color, V(1.5, 0.6, 1.3), frame * CF(0, 3.2, 0))
	end
	-- flat pictures out of pixels; a row of equal pixels is one part
	local INK = { r = RGB(225, 60, 66), o = RGB(255, 150, 50), y = RGB(255, 214, 80), g = RGB(90, 205, 100), b = RGB(80, 160, 255), p = RGB(180, 105, 250), k = RGB(44, 40, 62), w = RGB(255, 250, 240), s = RGB(178, 192, 214), n = RGB(160, 100, 62), t = RGB(236, 186, 120) }
	local function picture(rows, pixel, frame)
		for y, row in rows do
			local x = 1
			while x <= #row do
				local c, from = string.sub(row, x, x), x
				while string.sub(row, x + 1, x + 1) == c do
					x += 1
				end
				if INK[c] then
					bit("Pixel", "plain", INK[c], V((x - from + 1) * pixel, pixel, 0.25), frame * CF(((from + x) / 2 - #row / 2 - 0.5) * pixel, (#rows / 2 - y + 0.5) * pixel, 0))
				end
				x += 1
			end
		end
	end
	-- people, 5 studs high
	local function person(frame, shirt, trousers, skin, hat)
		for _, s in { -1, 1 } do
			bit("Leg", "plain", trousers, V(0.95, 2, 1), frame * CF(s * 0.5, 1, 0))
			bit("Boot", "plain", RGB(80, 56, 46), V(1, 0.6, 1.2), frame * CF(s * 0.5, 0.3, 0.1))
			bit("Arm", "plain", shirt, V(0.9, 1.3, 1), frame * CF(s * 1.48, 3.35, 0))
			bit("Hand", "plain", skin, V(0.85, 0.7, 0.95), frame * CF(s * 1.48, 2.4, 0))
			bit("Eye", "plain", RGB(40, 32, 44), V(0.2, 0.36, 0.1), frame * CF(s * 0.28, 4.7, 0.62))
		end
		bit("Body", "plain", shirt, V(2, 2, 1), frame * CF(0, 3, 0)).CastShadow = true
		bit("Belt", "plain", RGB(90, 62, 48), V(2.06, 0.35, 1.06), frame * CF(0, 2.2, 0))
		bit("Head", "plain", skin, V(1.2, 1.2, 1.2), frame * CF(0, 4.6, 0)).CastShadow = true
		bit("Hat", "plain", hat, V(1.9, 0.3, 1.9), frame * CF(0, 5.25, 0))
		bit("Hat", "plain", hat, V(1.3, 0.8, 1.3), frame * CF(0, 5.7, 0))
	end
	local function banner(frame, color, w, h, mark)
		box("Pole", "gold", RGB(230, 205, 150), V(w + 1.4, 0.5, 0.5), frame * CF(0, 0, 0.1))
		box("Cloth", "plain", color, V(w, h, 0.25), frame * CF(0, -h / 2, 0))
		for _, s in { -1, 1 } do
			box("Cloth", "plain", color, V(w * 0.36, h * 0.16, 0.25), frame * CF(s * w * 0.32, -h * 1.08, 0))
		end
		box("Trim", "plain", RGB(255, 214, 90), V(w, 0.5, 0.3), frame * CF(0, -1, 0.04))
		if mark ~= false then
			box("Mark", "plain", RGB(255, 240, 200), V(w * 0.44, w * 0.44, 0.3), frame * CF(0, -h * 0.5, 0.06) * Angles(0, 0, pi / 4))
			box("Mark", "plain", color, V(w * 0.2, w * 0.2, 0.34), frame * CF(0, -h * 0.5, 0.08) * Angles(0, 0, pi / 4))
		end
	end
	local function flowers(x, y, z, n, spread, colors)
		for i = 1, n do
			local px, pz = x + random.next(-spread, spread), z + random.next(-spread, spread)
			box("Stalk", "plain", RGB(70, 160, 70), V(0.25, 1.2, 0.25), CF(px, y + 0.6, pz), { ghost = true })
			box("Flower", "plain", colors[i % #colors + 1], V(0.9, 0.6, 0.9), CF(px, y + 1.4, pz) * Angles(0, i, 0), { ghost = true })
		end
	end
	local function bush(x, y, z, k, tint)
		local green = tint or RGB(150, 240, 130)
		for i, c in { { 0, 1.6, 0, 5, 3.4 }, { 1.6, 3.2, 0.6, 3.4, 2.4 }, { -1.9, 1.3, 1.4, 3, 2.6 }, { 1.8, 1.2, -1.6, 3.2, 2.4 } } do
			box("Bush", "leaves", shade(green, i % 3 * 0.12 - 0.08), V(c[4], c[5], c[4] * 0.9) * k, CF(x, y, z) * Angles(0, x, 0) * CF(c[1] * k, c[2] * k, c[3] * k) * Angles(0, i, 0))
		end
		for i = 0, 2 do
			bit("Berry", "plain", if x > 0 then RGB(255, 120, 160) else RGB(255, 235, 140), V(0.5, 0.5, 0.5) * k, CF(x, y, z) * Angles(0, i * 2.1, 0) * CF(0, (1.4 + i % 3 * 0.8) * k, (2.5 - i % 3 * 0.3) * k))
		end
	end
	local COLORS = { RGB(70, 170, 255), RGB(235, 70, 80), RGB(255, 190, 50), RGB(80, 210, 100), RGB(180, 95, 250), RGB(255, 125, 45), RGB(60, 215, 210), RGB(250, 110, 180) }
	local WARM = RGB(255, 190, 90)

	-- places for the wheel of fortune, the shop and the classes.
	-- f = middle of the floor, +Z looks at the players; the Part <Name>Spot has its front (-Z) there
	local function spot(name, f)
		box(name .. "Spot", "plain", WHITE, V(2, 1, 2), f * Angles(0, pi, 0), { see = 1, ghost = true })
	end
	local function label(words, color, w, h, frame)
		box("Frame", "gold", RGB(255, 226, 150), V(w + 1, h + 1, 0.6), frame * CF(0, 0, -0.2))
		local board = box("Board", "plain", RGB(28, 32, 62), V(w, h, 0.6), frame)
		text(screen(board), "Name", words, color, 0.16, 0.7)
	end
	local function wheel(f)
		spot("Wheel", f)
		if not PLACEHOLDER.Wheel then return end
		round_("Base", "stone", WHITE, 11, 0.8, f * CF(0, 0.2, 2), 5)
		round_("Base", "gold", RGB(255, 226, 150), 9.6, 0.4, f * CF(0, 0.5, 2), 5)
		for _, s in { -1, 1 } do
			box("Leg", "wood", RGB(170, 115, 80), V(1.8, 13, 2), f * CF(s * 3.6, 5.6, -1.6) * Angles(0, 0, s * 0.42))
		end
		local c = f * CF(0, 9.6, 0)
		round_("Rim", "gold", RGB(255, 226, 150), 7.9, 1.2, c * CF(0, 0, -0.3) * Angles(pi / 2, 0, 0), 6)
		local N, r = 12, 7
		for i = 0, N - 1 do
			local q = c * Angles(0, 0, i * 2 * pi / N) * CF(0, 0, 0.4)
			local A, H = r * cos(pi / N), r * sin(pi / N)
			for _, s in { -1, 1 } do
				-- the right angle is at the rim: +Z of the wedge goes out, +Y goes along the rim
				box("Field", "plain", COLORS[(i * 3) % 8 + 1], V(0.8, H, A), q * R.CFrame.fromMatrix(V(s * H / 2, A / 2, 0), V(0, 0, s), V(s, 0, 0)), { class = "WedgePart" })
			end
			box("Bulb", "neon", if i % 2 == 0 then RGB(255, 240, 170) else WHITE, V(0.9, 0.9, 0.9), q * CF(0, 7.5, 0.2), { ghost = true })
			box("Prize", "gold", RGB(255, 236, 170), V(1.1, 1.1, 0.4), q * CF(0, 5, 0.5) * Angles(0, 0, pi / 4))
		end
		round_("Hub", "gold", RGB(255, 226, 150), 1.7, 1.2, c * CF(0, 0, 0.8) * Angles(pi / 2, 0, 0), 4)
		box("Pointer", "plain", RGB(235, 50, 60), V(1.6, 2.6, 0.8), c * CF(0, 7.6, 1.4))
		label("LUCKY WHEEL", RGB(255, 205, 50), 15, 2.6, f * CF(0, 19.6, 0))
		light(box("Shine", "neon", WHITE, V(1, 1, 1), c * CF(0, 0, 5), { see = 1, ghost = true }), RGB(255, 220, 140), 24, 0.9)
	end
	local function shop(f, color)
		spot("Shop", f)
		if not PLACEHOLDER.Shop then return end
		local WOOD = RGB(225, 180, 135)
		box("Floor", "wood", WOOD, V(24, 0.8, 17), f * CF(0, 0.2, -3))
		box("Back", "wood", RGB(205, 155, 115), V(23, 13, 1), f * CF(0, 6.5, -10.5))
		for _, s in { -1, 1 } do
			box("Side", "wood", RGB(205, 155, 115), V(1, 13, 11), f * CF(s * 11, 6.5, -5.5))
			box("Post", "wood", RGB(130, 90, 65), V(1.4, 13, 1.4), f * CF(s * 11, 6.5, 3))
			barrel(f * CF(s * 14, 0, 1))
			crate(f * CF(s * 14.4, 0, -3.6) * Angles(0, 0.3, 0))
		end
		box("Counter", "wood", WOOD, V(18, 3.4, 3), f * CF(0, 2, 1))
		box("CounterTop", "gold", RGB(255, 226, 150), V(19, 0.5, 3.8), f * CF(0, 3.9, 1))
		for i = 0, 8 do
			local c = if i % 2 == 0 then color else WHITE
			box("Awning", "plain", c, V(2.8, 0.6, 9), f * CF((i - 4) * 2.8, 13.2, 2.6) * Angles(0.32, 0, 0))
			box("Awning", "plain", c, V(2.8, 1.8, 0.5), f * CF((i - 4) * 2.8, 10.9, 6.8))
		end
		box("Roof", "wood", RGB(130, 90, 65), V(25, 1, 11), f * CF(0, 14.2, -5.6))
		for y = 0, 1 do
			box("Shelf", "wood", WOOD, V(20, 0.5, 2.6), f * CF(0, 5.4 + y * 3.4, -9))
			for i = 0, 6 do
				local c = COLORS[(i * 3 + y) % 8 + 1]
				box("Potion", "plain", c, V(1.5, 1.6, 1.5), f * CF(-7.8 + i * 2.6, 6.5 + y * 3.4, -8.8))
				box("Cork", "wood", WOOD, V(0.6, 0.8, 0.6), f * CF(-7.8 + i * 2.6, 7.6 + y * 3.4, -8.8))
			end
		end
		for i = 0, 3 do
			box("Gem", "neon", COLORS[i * 2 + 1], V(1.2, 1.2, 1.2), f * CF(-6 + i * 4, 5.1, 1) * Angles(0.6, i, 0.7), { ghost = true })
		end
		-- the keeper
		box("Keeper", "plain", RGB(120, 60, 150), V(2.6, 3, 1.6), f * CF(0, 5, -3))
		box("Keeper", "plain", RGB(246, 238, 216), V(2, 2, 2), f * CF(0, 7.4, -3))
		box("Eyes", "plain", RGB(40, 24, 40), V(1.4, 0.5, 0.1), f * CF(0, 7.5, -1.95))
		box("Hat", "plain", RGB(80, 40, 110), V(3.4, 0.5, 3.4), f * CF(0, 8.6, -3))
		box("Hat", "plain", RGB(80, 40, 110), V(1.8, 1.6, 1.8), f * CF(0, 9.5, -3))
		label("SHOP", RGB(255, 205, 50), 11, 3, f * CF(0, 17, 2))
		light(box("Lamp", "neon", WARM, V(1, 1.4, 1), f * CF(0, 11.4, -2), { ghost = true }), WARM, 24, 1.2)
	end
	local function classes(f)
		spot("Class", f)
		if not PLACEHOLDER.Class then return end
		round_("Stage", "stone", WHITE, 18, 1, f * CF(0, 0.3, 0), 6)
		round_("Stage", "plain", RGB(70, 76, 120), 16.6, 0.4, f * CF(0, 0.7, 0), 6)
		round_("Stage", "gold", RGB(255, 226, 150), 6, 0.3, f * CF(0, 0.85, 0), 5)
		for i = 1, 9 do -- grey figures: the classes are not chosen yet
			local q = f * CF(0, 0.9, 0) * Angles(0, (5 - i) * 0.37, 0) * CF(0, 0, -14)
			local color = COLORS[(i - 1) % 8 + 1]
			round_("Pedestal", "plain", RGB(236, 232, 244), 2.3, 1.8, q * CF(0, 0.9, 0), 3)
			round_("Pedestal", "neon", color, 2.42, 0.4, q * CF(0, 1.5, 0), 3)
			local k, GREY = q * CF(0, 1.8, 0), RGB(150, 156, 180)
			for _, s in { -1, 1 } do
				box("Leg", "plain", RGB(112, 118, 142), V(0.95, 2, 1), k * CF(s * 0.5, 1, 0))
				box("Arm", "plain", GREY, V(0.95, 2, 1), k * CF(s * 1.5, 3, 0))
			end
			box("Body", "plain", color:Lerp(GREY, 0.45), V(2, 2, 1), k * CF(0, 3, 0))
			box("Head", "plain", RGB(190, 194, 210), V(1.2, 1.2, 1.2), k * CF(0, 4.6, 0))
		end
		for _, s in { -1, 1 } do
			box("Post", "wood", RGB(130, 90, 65), V(1.2, 15, 1.2), f * CF(s * 8, 7, -17))
		end
		label("CLASSES", RGB(255, 205, 50), 16, 3.4, f * CF(0, 13.4, -16.4))
	end

	local sky = { top = RGB(64, 140, 228), bottom = RGB(188, 216, 244), ambient = RGB(172, 166, 176), clock = 16, sun = RGB(255, 226, 180), far = 900 }
	local PLASTER = { RGB(226, 208, 172), RGB(222, 190, 160), RGB(204, 208, 216), RGB(228, 198, 146) }
	local BEAM = RGB(205, 145, 105)
	local PETALS = { RGB(255, 95, 120), RGB(255, 215, 80), WHITE, RGB(190, 130, 255) }
	local GLASS = RGB(255, 214, 120)

	------------------------------------------------------------------------ the ground
	box("Grass", "grass", WHITE, V(580, 6, 580), CF(0, -3.4, 0)) -- up to the mountains (lobby/budowanie/Mountains)
	round_("Square", "brick", RGB(255, 246, 232), 86, 1, CF(0, -0.5, 0), 7)
	round_("Ring", "stone", RGB(255, 245, 225), 34, 0.3, CF(0, 0.05, 0), 6)
	round_("Ring", "brick", RGB(214, 200, 190), 31, 0.4, CF(0, 0.08, 0), 6)
	for i = 0, 71 do -- the kerb
		bit("Kerb", "stone", if i % 2 == 0 then RGB(255, 250, 240) else RGB(222, 218, 224), V(7.2, 0.9, 1.8), at(i * 5, 86.4, 0.1))
	end
	for i = 0, 47 do -- a ring of light stones with coloured ones between them
		bit("Mosaic", "stone", if i % 2 == 0 then WHITE else RGB(224, 216, 220), V(6.6, 0.16, 2.6), at(i * 7.5, 50, 0.06))
		if i % 6 == 3 then bit("Mosaic", "plain", COLORS[(i - 3) / 6 % 8 + 1]:Lerp(RGB(90, 80, 90), 0.25), V(1.6, 0.16, 1.6), at(i * 7.5, 50, 0.1) * Angles(0, pi / 4, 0)) end
	end
	for i = 0, 15 do -- a star around the fountain
		bit("Star", "plain", if i % 2 == 0 then RGB(84, 110, 190) else RGB(196, 170, 136), V(1.6, 0.16, if i % 2 == 0 then 13 else 9), at(i * 22.5, if i % 2 == 0 then 22 else 20, 0.32))
	end
	for i = 1, 110 do -- stones of other shades
		bit("Cobble", "stone", if i % 3 == 0 then RGB(255, 250, 240) elseif i % 3 == 1 then RGB(196, 190, 200) else RGB(236, 214, 190), V(random.next(1.4, 3.4), 0.12, random.next(1, 1.8)), at(i * 47, random.next(36, 84), 0.03))
	end
	for i = 0, 5 do -- drains
		local f = at(i * 60 + 10, 45, 0.05)
		bit("Drain", "plain", RGB(46, 48, 60), V(3, 0.14, 2), f)
		for k = -2, 2 do
			bit("Drain", "plain", RGB(120, 124, 140), V(0.25, 0.2, 2), f * CF(k * 0.6, 0.02, 0))
		end
	end

	------------------------------------------------------------------------ the fountain with a golden slime
	round_("Basin", "stone", RGB(214, 214, 226), 14.4, 0.8, CF(0, 0.4, 0), 5)
	round_("Basin", "stone", RGB(240, 240, 250), 13, 2.6, CF(0, 1.3, 0), 5)
	for i = 0, 23 do
		bit("Rim", "stone", if i % 2 == 0 then WHITE else RGB(224, 224, 236), V(3.5, 0.8, 2), at(i * 15, 12.5, 2.9))
	end
	round_("Water", "plain", RGB(58, 156, 228), 11.6, 0.3, CF(0, 2.6, 0), 5)
	for i = 0, 13 do
		bit("Ripple", "plain", RGB(150, 218, 255), V(random.next(1.4, 3.2), 0.1, 0.35), at(i * 51, random.next(4.4, 10.4), 2.8))
		if i < 9 then bit("Coin", "gold", RGB(255, 226, 150), V(0.6, 0.12, 0.6), at(i * 77, random.next(5, 10.6), 2.8)) end
	end
	for i = 0, 4 do
		bit("Lily", "plain", RGB(90, 205, 110), V(1.8, 0.16, 1.8), at(i * 72 + 20, 10, 2.84) * Angles(0, i, 0))
		bit("Flower", "plain", RGB(255, 170, 215), V(0.7, 0.5, 0.7), at(i * 72 + 20, 10, 3.1))
	end
	round_("Bowl", "stone", RGB(240, 240, 250), 2.6, 8, CF(0, 4, 0), 4)
	round_("Bowl", "stone", RGB(214, 214, 226), 3.4, 1, CF(0, 3, 0), 4)
	round_("Bowl", "stone", RGB(224, 224, 236), 4.6, 0.9, CF(0, 7.1, 0), 4)
	round_("Bowl", "stone", RGB(250, 250, 255), 6.4, 1.2, CF(0, 8, 0), 4)
	round_("Water", "plain", RGB(120, 205, 250), 5.6, 0.3, CF(0, 8.6, 0), 4)
	round_("Bowl", "stone", RGB(240, 240, 250), 1.4, 3.6, CF(0, 10.4, 0), 3)
	round_("Bowl", "stone", RGB(250, 250, 255), 3, 0.8, CF(0, 12.2, 0), 4)
	for i = 0, 7 do
		local f = Angles(0, i * pi / 4, 0)
		bit("Jet", "plain", RGB(190, 232, 255), V(0.7, 5.6, 0.7), f * CF(0, 5.6, -6.6) * Angles(-0.14, 0, 0), 0.25)
		bit("Jet", "plain", WHITE, V(0.3, 5, 0.3), f * CF(0, 5.6, -6.8) * Angles(-0.14, 0, 0), 0.2)
		bit("Splash", "plain", WHITE, V(1.5, 0.4, 1.5), f * CF(0, 2.95, -7.1) * Angles(0, 0.6, 0), 0.15)
		bit("Spout", "gold", RGB(255, 226, 150), V(1, 0.8, 1), f * CF(0, 8.3, -6.3))
	end
	box("Slime", "gold", RGB(255, 226, 140), V(4.6, 2.6, 4.2), CF(0, 13.9, 0))
	box("Slime", "gold", RGB(255, 236, 160), V(3.8, 1.2, 3.4), CF(0, 15.7, 0))
	for _, s in { -1, 1 } do
		bit("Eye", "plain", RGB(60, 42, 40), V(0.7, 1.1, 0.2), CF(s * 0.95, 14.4, 2.12))
		bit("Eye", "plain", WHITE, V(0.3, 0.3, 0.24), CF(s * 0.95 + 0.16, 14.7, 2.14))
	end
	bit("Mouth", "plain", RGB(60, 42, 40), V(1.1, 0.35, 0.2), CF(0, 13.4, 2.12))
	bit("Crown", "plain", RGB(230, 60, 70), V(2.4, 0.7, 2.4), CF(0, 16.6, 0))
	for i = 0, 3 do
		bit("Crown", "gold", RGB(255, 240, 170), V(0.55, 0.9, 0.55), Angles(0, i * pi / 2, 0) * CF(1, 17.2, 1))
		bit("Crown", "gold", RGB(255, 240, 170), V(0.55, 1.4, 0.55), Angles(0, i * pi / 2, 0) * CF(0, 17.4, 1))
	end

	start(CF(0, 0, 74))
	for i = 0, 3 do -- a frame around the start
		bit("StartEdge", "gold", RGB(255, 226, 150), V(15, 0.5, 0.8), CF(0, 0.32, 74) * Angles(0, i * pi / 2, 0) * CF(0, 0, 7.2))
	end
	wheel(at(-84, 60))
	shop(at(84, 60), COLORS[2])
	classes(at(128, 62))

	------------------------------------------------------------------------ houses
	local function window(f, w, h, shutter, garden, far)
		bit("Glass", "neon", GLASS, V(w, h, 0.2), f)
		bit("Cross", "wood", BEAM, V(0.25, h, 0.35), f * CF(0, 0, 0.08))
		bit("Cross", "wood", BEAM, V(w, 0.25, 0.35), f * CF(0, h * 0.1, 0.08))
		for _, s in { -1, 1 } do
			bit("Frame", "wood", BEAM, V(0.45, h + 0.8, 0.6), f * CF(s * (w / 2 + 0.2), 0, 0.1))
			if shutter then
				local d = f * CF(s * (w / 2 + 0.5 + w * 0.24), 0, 0.2)
				bit("Shutter", "plain", shutter, V(w * 0.44, h + 0.4, 0.3), d)
				for k = -1, if far then -2 else 1 do
					bit("Slat", "plain", shade(shutter, -0.22), V(w * 0.32, 0.25, 0.36), d * CF(0, k * h * 0.28, 0.03))
				end
			end
		end
		bit("Frame", "wood", BEAM, V(w + 1.2, 0.5, 0.8), f * CF(0, h / 2 + 0.3, 0.15))
		bit("Sill", "stone", WHITE, V(w + 1.6, 0.4, 1.2), f * CF(0, -h / 2 - 0.3, 0.4))
		if garden then
			bit("FlowerBox", "wood", RGB(225, 165, 120), V(w + 1, 0.9, 1.2), f * CF(0, -h / 2 - 0.9, 0.8))
			bit("Green", "leaves", RGB(150, 240, 130), V(w + 0.9, 0.6, 1.4), f * CF(0, -h / 2 - 0.3, 0.9))
			for i = 0, 4 do
				bit("Flower", "plain", PETALS[i % 4 + 1], V(0.55, 0.55, 0.55), f * CF((i / 4 - 0.5) * w, -h / 2 + 0.15, 1 + i % 2 * 0.4) * Angles(0, i, 0))
			end
		end
	end
	local function chimney(f, h)
		box("Chimney", "brick", RGB(236, 196, 180), V(3.2, h, 3.2), f * CF(0, h / 2, 0))
		box("Chimney", "stone", RGB(235, 230, 235), V(4, 0.8, 4), f * CF(0, h, 0))
		for _, s in { -1, 1 } do
			bit("Pot", "plain", RGB(205, 110, 80), V(1.1, 1.6, 1.1), f * CF(s * 0.9, h + 1.1, 0))
		end
		for i = 0, 3 do
			bit("Smoke", "plain", WHITE, V(1.6 + i * 0.6, 1.4 + i * 0.4, 1.6 + i * 0.6), f * CF(0.9 + i * 0.9, h + 3.2 + i * 2.4, i * 0.4) * Angles(0, i, 0), 0.35 + i * 0.14)
		end
	end
	local function ivy(f, w, h, n) -- on a wall, f = middle of its bottom
		for i = 1, n do
			local y = random.next(0, h)
			bit("Ivy", "leaves", shade(RGB(140, 235, 120), i % 3 * 0.13 - 0.12), V(random.next(1.2, 2.6), random.next(1, 2.2), 0.5), f * CF(random.next(-w / 2, w / 2) * (1 - y / h * 0.6), y, 0.1 + i % 3 * 0.12))
		end
	end
	-- what is sold in every house: its picture hangs next to the door
	local TRADES = {
		{ "...nn...", "...ww...", "..wbbw..", ".wbbbbw.", ".wbwbbw.", ".wbbbbw.", "..wwww..", "........" }, -- potions
		{ "......ss", ".....sss", "....sss.", "...sss..", "y.sss...", ".yss....", ".nyy....", "n...y..." }, -- swords
		{ "........", "..tttt..", ".tntntt.", "tttttttt", "tntntntt", "tttttttt", ".nnnnnn.", "........" }, -- bread
		{ "...gg...", "..gggg..", ".gggggg.", "gggwgggg", "gggwgggg", ".gggggg.", "...nn...", "...nn..." }, -- herbs
		{ ".pppppp.", ".pwwwwp.", ".ppppppp", ".pyyppp.", ".pyyppp.", ".pppppp.", ".wwwwww.", ".pppppp." }, -- books
		{ "........", "ssssss..", "sssssssk", ".sssss..", "...ss...", "..ssss..", ".ssssss.", "........" }, -- anvil
		{ "........", "..bbb..b", ".bbbbbbb", "bkbbbbb.", "bbbbbbb.", ".bbbbbbb", "..bbb..b", "........" }, -- fish
		{ "........", "y..yy..y", "y..yy..y", "yy.yy.yy", "yyyyyyyy", "yryyyyry", "yyyyyyyy", "........" }, -- crowns
	}
	for n = 1, COUNT do
		local f = at((n - 4.5) * 27 + (if n > 4 then 8 else -8), 98)
		local color, plaster = COLORS[n], PLASTER[n % 4 + 1]
		local dark = color:Lerp(RGB(110, 60, 60), 0.3)
		local tall = 9 + n % 3 * 2
		box("Path", "brick", RGB(214, 200, 190), V(10, 0.8, 18), f * CF(0, -0.3, 8))
		for i = 0, 6 do
			for _, s in { -1, 1 } do
				bit("PathEdge", "stone", if i % 2 == 0 then WHITE else RGB(216, 212, 222), V(1.2, 0.7, 2.3), f * CF(s * 5.4, 0, 1.8 + i * 2.5))
			end
		end
		chamber(n, f, 9, 11, 14, color, f * CF(0, 14.6, 2.7), function()
			box("Floor", "wood", RGB(235, 205, 170), V(24, 0.6, 19), f * CF(0, 0, -9))
			box("Back", "brick", RGB(225, 222, 228), V(24, 12, 1.6), f * CF(0, 6, -17.6))
			for _, s in { -1, 1 } do
				local side = f * CF(s * 8.75, 0, 0.6)
				box("Front", "brick", RGB(240, 236, 240), V(8.3, 12, 2), f * CF(s * 8.7, 6, -0.4))
				box("Wall", "brick", RGB(225, 222, 228), V(2, 12, 18), f * CF(s * 12, 6, -9))
				box("Pillar", "wood", BEAM, V(1.4, 12, 1.4), f * CF(s * 5, 6, 0.9))
				bit("Plinth", "stone", RGB(236, 232, 240), V(8.8, 1.5, 0.9), side * CF(0, 0.7, 0.2))
				bit("Plinth", "stone", RGB(236, 232, 240), V(0.9, 1.5, 18), f * CF(s * 13.1, 0.7, -9))
				for i = 0, 5 do -- corner stones and single stones in the wall
					bit("Corner", "stone", if i % 2 == 0 then WHITE else RGB(220, 216, 226), V(if i % 2 == 0 then 2.4 else 1.6, 1.8, 0.5), f * CF(s * (13.1 - (if i % 2 == 0 then 1.2 else 0.8)), 2.4 + i * 1.85, 0.8))
					bit("Stone", "stone", if i % 2 == 0 then RGB(255, 244, 226) else RGB(206, 200, 214), V(1.3, 0.8, 0.3), side * CF(random.next(-3, 3), if i < 3 then 2 + i * 0.5 else 10 + i * 0.3, 0.1))
				end
				window(side * CF(0, 6.4, 0.15), 2.8, 3.6, dark, true)
				light(lantern(f * CF(s * 5, 9.4, 2.4), WARM, 0.8), WARM, 9, 0.6)
				bit("Hook", "plain", IRON, V(0.25, 0.25, 1.2), f * CF(s * 5, 10.7, 2))
				-- a pot with a small tree next to the door
				box("Pot", "plain", RGB(205, 110, 80), V(1.9, 1.7, 1.9), f * CF(s * 6.9, 0.85, 3.2))
				bit("Pot", "plain", RGB(225, 135, 100), V(2.3, 0.5, 2.3), f * CF(s * 6.9, 1.7, 3.2))
				bit("Stem", "bark", RGB(170, 120, 82), V(0.4, 1.4, 0.4), f * CF(s * 6.9, 2.6, 3.2))
				bit("Green", "leaves", RGB(150, 240, 130), V(2.2, 2, 2.2), f * CF(s * 6.9, 4, 3.2))
				bit("Green", "leaves", RGB(180, 250, 150), V(1.4, 1.2, 1.4), f * CF(s * 6.9, 5.4, 3.2) * Angles(0, 0.6, 0))
				-- the upper floor
				window(f * CF(s * 9.1, 17.8, 1.1), 2.6, 3.4, dark, n % 2 == 0)
				bit("Beam", "wood", BEAM, V(0.7, 4.6, 0.5), f * CF(s * 6.2 + s * 3.1, 13.2 + tall - 2, 0.95) * Angles(0, 0, s * 1.05))
				for _, z in { -4, -13 } do
					window(f * CF(s * 12.6, 18, z) * Angles(0, s * pi / 2, 0), 2.6, 3.4, dark, false, true)
					bit("Beam", "wood", BEAM, V(0.6, tall, 0.9), f * CF(s * 12.6, 13.2 + tall / 2, z + 4.4))
				end
				-- a shelf inside, along the wall
				for y = 0, 1 do
					bit("Shelf", "wood", RGB(235, 180, 130), V(1.6, 0.3, 11), f * CF(s * 10.2, 4 + y * 3, -8))
					for i = 0, 5, 2 do
						bit("Ware", "plain", COLORS[(i * 3 + n + y) % 8 + 1], V(0.9, 0.8 + i % 3 * 0.4, 2), f * CF(s * 10.2, 4.7 + y * 3 + i % 3 * 0.2, -12.6 + i * 1.8))
					end
				end
			end
			-- stones around the door
			for i = 0, 6 do
				bit("Arch", "stone", if i % 2 == 0 then WHITE else RGB(220, 216, 226), V(1.45, 1.1, 0.7), f * CF((i - 3) * 1.45, 11.4, 1.1))
			end
			for i = 0, 10 do -- ends of the beams under the upper floor
				bit("BeamEnd", "wood", RGB(235, 175, 130), V(1, 1, 1.6), f * CF((i - 5) * 2.5, 11.9, 1.4))
			end
			box("Lintel", "wood", BEAM, V(27, 1.6, 21), f * CF(0, 12.9, -8.4))
			box("Upper", "plain", plaster, V(25, tall, 19), f * CF(0, 13.2 + tall / 2, -8.6))
			for _, x in { -12.4, -5.9, 5.9, 12.4 } do
				box("Beam", "wood", BEAM, V(1, tall, 0.6), f * CF(x, 13.2 + tall / 2, 1.1))
			end
			box("Beam", "wood", BEAM, V(26, 1.2, 0.8), f * CF(0, 13 + tall, 1.1))
			for i = 1, 9 do -- cracks and bricks under the plaster
				bit("Plaster", if i % 3 == 0 then "brick" else "plain", if i % 3 == 0 then RGB(240, 200, 180) else shade(plaster, -0.07), V(random.next(0.8, 2), random.next(0.4, 0.9), 0.12), f * CF(random.next(-12, 12), 14 + random.next(0, tall - 1.6), 0.93))
			end
			-- the roof with an attic, windows in the slopes and a weathercock
			local top = f * CF(0, 13.4 + tall, -8.6)
			gable(dark, plaster, 26, 14, 20, top, 2, 8)
			window(f * CF(0, 18.2 + tall, 1.5), 3, 3.6, dark, true)
			for _, s in { -1, 1 } do
				bit("Beam", "wood", BEAM, V(0.7, 9.4, 0.5), f * CF(s * 5.4, 17.8 + tall, 1.45) * Angles(0, 0, s * 0.35))
				local slope = top * CF(s * 7, 7, 1) * Angles(0, 0, -s * math.atan2(14, 13))
				bit("RoofWindow", "wood", BEAM, V(4.4, 0.9, 4), slope * CF(0, 1.1, 0))
				bit("RoofWindow", "neon", GLASS, V(3.4, 1, 3), slope * CF(0, 1.15, 0))
				bit("RoofWindow", "wood", BEAM, V(3.4, 1.1, 0.3), slope * CF(0, 1.16, 0))
			end
			bit("Beam", "wood", BEAM, V(13, 0.7, 0.5), f * CF(0, 21.2 + tall, 1.4))
			chimney(f * CF(if n % 2 == 0 then 7.6 else -7.6, 15 + tall, -13), 12)
			if n % 2 == 1 then
				local v = top * CF(0, 15.4, 9)
				bit("Vane", "plain", IRON, V(0.3, 5, 0.3), v * CF(0, 2, 0))
				bit("Vane", "plain", IRON, V(3.4, 0.25, 0.25), v * CF(0, 2.6, 0))
				bit("Vane", "gold", RGB(255, 226, 150), V(2.2, 1.3, 0.3), v * CF(0, 4.8, 0))
				bit("Vane", "gold", RGB(255, 226, 150), V(0.8, 1.6, 0.3), v * CF(1.2, 5.7, 0))
				bit("Vane", "plain", RGB(225, 60, 66), V(0.5, 0.5, 0.34), v * CF(1.2, 6.7, 0))
			end
			-- the sign of the trade on an iron arm
			local s = if n > 4 then 1 else -1
			local sign = f * CF(s * 16.4, 13, 1.6)
			bit("Arm", "plain", IRON, V(6.4, 0.4, 0.4), sign * CF(-s * 0.4, 3.6, 0))
			bit("Arm", "plain", IRON, V(3.4, 0.3, 0.3), sign * CF(-s * 2.2, 4.6, 0) * Angles(0, 0, -s * 0.6))
			for _, x in { -1.6, 1.6 } do
				bit("Chain", "plain", IRON, V(0.18, 1, 0.18), sign * CF(x, 3, 0))
			end
			bit("Board", "wood", BEAM, V(5.4, 5.4, 0.5), sign)
			bit("Board", "plain", RGB(250, 236, 205), V(4.6, 4.6, 0.6), sign)
			picture(TRADES[n], 0.5, sign * CF(0, 0, 0.4))
			-- inside: a rug, a table and pictures
			bit("Rug", "plain", color, V(7, 0.2, 10), f * CF(0, 0.4, -7))
			bit("Rug", "plain", RGB(255, 236, 190), V(5.8, 0.24, 8.8), f * CF(0, 0.4, -7))
			bit("Rug", "plain", color, V(5, 0.28, 8), f * CF(0, 0.4, -7))
			picture(TRADES[n], 0.7, f * CF(0, 7, -16.5))
			ivy(f * CF(-s * 11.4, 0.6, 0.7), 3.4, 11, 9)
		end)
		-- things in front of the house
		local s = if n % 2 == 0 then 1 else -1
		barrel(f * CF(s * 11.4, 0, 3.4), if n % 3 == 0 then RGB(230, 60, 60) elseif n % 3 == 1 then RGB(120, 210, 90) else nil)
		crate(f * CF(-s * 11.4, 0, 3.6) * Angles(0, 0.3, 0), 0.9)
		sack(f * CF(-s * 14.2, 0, 3.2) * Angles(0, 1, 0), RGB(226, 200, 156))
	end

	------------------------------------------------------------------------ the clock tower between the houses
	local BRICK = RGB(244, 238, 240)
	local t = at(0, 116)
	box("Tower", "brick", BRICK, V(20, 58, 20), t * CF(0, 29, 0))
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			box("Corner", "stone", RGB(220, 214, 220), V(3.4, 60, 3.4), t * CF(x * 9.6, 30, z * 9.6))
			box("Buttress", "stone", RGB(236, 232, 240), V(5, 14, 5), t * CF(x * 10, 7, z * 10))
			box("Buttress", "stone", WHITE, V(5.6, 1, 5.6), t * CF(x * 10, 14, z * 10))
			box("Pinnacle", "stone", WHITE, V(3, 5, 3), t * CF(x * 10.4, 62.6, z * 10.4))
			bit("Pinnacle", "gold", RGB(255, 226, 150), V(1.4, 1.8, 1.4), t * CF(x * 10.4, 65.8, z * 10.4) * Angles(0, 0.78, 0))
			box("Belfry", "stone", RGB(236, 232, 240), V(2.6, 13, 2.6), t * CF(x * 7, 66, z * 7))
		end
	end
	for i = 1, 40 do
		bit("Stone", "stone", if i % 2 == 0 then RGB(255, 244, 226) else RGB(206, 200, 214), V(random.next(1.4, 2.6), 1, 0.4), t * CF(random.next(-7, 7), random.next(18, 57), 10))
	end
	for _, c in { { 23, 36 }, { 22.4, 20 }, { 24, 59 }, { 21, 72.6 } } do
		box("Belt", "stone", WHITE, V(c[1], 2, c[1]), t * CF(0, c[2], 0))
	end
	for i = 0, 8 do
		bit("Tooth", "stone", RGB(226, 222, 232), V(1.4, 1.4, 1), t * CF((i - 4) * 2.5, 57.2, 11))
	end
	round_("Clock", "gold", RGB(255, 226, 150), 7.4, 0.8, t * CF(0, 47.5, 10.5) * Angles(pi / 2, 0, 0), 5)
	round_("Clock", "plain", RGB(255, 250, 232), 6.4, 0.8, t * CF(0, 47.5, 10.8) * Angles(pi / 2, 0, 0), 5)
	for i = 0, 11 do
		bit("Mark", "plain", RGB(40, 36, 60), V(if i % 3 == 0 then 0.8 else 0.4, if i % 3 == 0 then 1.4 else 0.9, 0.3), t * CF(0, 47.5, 11.3) * Angles(0, 0, i * pi / 6) * CF(0, 5.2, 0))
	end
	bit("Hand", "plain", RGB(40, 36, 60), V(0.7, 4.6, 0.4), t * CF(0, 49.5, 11.5))
	bit("Hand", "plain", RGB(40, 36, 60), V(3.4, 0.8, 0.4), t * CF(1.6, 47.5, 11.5))
	bit("Hand", "gold", RGB(255, 226, 150), V(1.2, 1.2, 0.6), t * CF(0, 47.5, 11.5))
	-- the bell
	round_("Bell", "gold", RGB(255, 226, 150), 3.6, 1.2, t * CF(0, 63.6, 0), 4)
	round_("Bell", "gold", RGB(255, 236, 170), 2.8, 4, t * CF(0, 66, 0), 4)
	round_("Bell", "gold", RGB(255, 226, 150), 1.6, 1.4, t * CF(0, 68.6, 0), 4)
	bit("Bell", "wood", BEAM, V(15, 1.2, 1.2), t * CF(0, 70, 0))
	cone("plain", RGB(90, 120, 200), 15, 26, t * CF(0, 73.4, 0), 11)
	bit("Top", "gold", RGB(255, 226, 150), V(1, 8, 1), t * CF(0, 102, 0))
	bit("Flag", "plain", COLORS[2], V(6, 3.4, 0.3), t * CF(3.4, 104, 0))
	for _, s in { -1, 1 } do
		window(t * CF(s * 5.4, 28.6, 10.2), 2.4, 5, RGB(80, 110, 190), true)
		light(lantern(t * CF(s * 6.6, 12, 11.4), WARM, 1.3), WARM, 20, 1.2)
		ivy(t * CF(s * 7, 14, 10.1), 4, 18, 14)
		bush((t * CF(s * 9, 0, 16)).X, -0.4, (t * CF(0, 0, 16)).Z, 1.1)
	end
	box("Gate", "wood", RGB(235, 165, 115), V(9, 14, 1), t * CF(0, 8.4, 10.2))
	for i = 0, 3 do
		box("Stair", "stone", if i % 2 == 0 then WHITE else RGB(226, 222, 232), V(15 - i * 1.4, 0.5, 1.6), t * CF(0, i * 0.5, 16 - i * 1.5))
		bit("Plank", "plain", RGB(90, 56, 40), V(0.2, 14, 0.2), t * CF((i - 1.5) * 2.2, 8.4, 10.7))
	end
	for i = 0, 6 do
		bit("Arch", "stone", if i % 2 == 0 then WHITE else RGB(216, 212, 222), V(2.6, 2, 1.4), t * CF(0, 10.4, 10.6) * Angles(0, 0, (i - 3) * 0.5) * CF(0, 6, 0))
	end
	for _, y in { 5, 12 } do
		bit("Hinge", "plain", IRON, V(8.4, 0.7, 0.4), t * CF(0, y, 10.8))
	end
	bit("Knob", "gold", RGB(255, 226, 150), V(0.8, 0.8, 0.8), t * CF(2.6, 8, 11))

	------------------------------------------------------------------------ the market
	for i, a in { -116, -142 } do
		local f = at(a, 66)
		local c = COLORS[i]
		box("Table", "wood", RGB(245, 205, 160), V(14, 0.6, 5.4), f * CF(0, 3, 0))
		for k = 0, 6 do
			bit("Cloth", "plain", if k % 2 == 0 then c else WHITE, V(2, 2.4, 0.2), f * CF(-6 + k * 2, 1.7, 2.7))
			bit("Fringe", "plain", RGB(255, 226, 150), V(2, 0.3, 0.26), f * CF(-6 + k * 2, 0.6, 2.72))
		end
		for _, x in { -1, 1 } do
			box("Leg", "wood", BEAM, V(0.8, 3, 4.6), f * CF(x * 6.4, 1.5, 0))
			box("Post", "wood", BEAM, V(0.7, 10, 0.7), f * CF(x * 7.2, 5, 3))
			box("Post", "wood", BEAM, V(0.7, 12, 0.7), f * CF(x * 7.2, 6, -3.4))
			bit("Brace", "wood", BEAM, V(0.4, 3, 0.4), f * CF(x * 6.4, 9, 3) * Angles(0, 0, x * -0.8))
		end
		for k = 0, 7 do
			local stripe = if k % 2 == 0 then c else WHITE
			bit("Awning", "plain", stripe, V(2, 0.5, 9.4), f * CF(-7 + k * 2, 11, 0.4) * Angles(0.24, 0, 0)).CastShadow = true
			bit("Awning", "plain", shade(stripe, -0.08), V(2, 1.1, 0.4), f * CF(-7 + k * 2, 9.4, 5))
			bit("Awning", "plain", shade(stripe, -0.08), V(1, 0.5, 0.4), f * CF(-7 + k * 2, 8.7, 5))
		end
		-- boxes with fruit, bread or fish
		for k = 0, 3 do
			local tray = f * CF(-5.1 + k * 3.4, 3.7, 0.6) * Angles(0.22, 0, 0)
			local fruit = ({ RGB(230, 56, 60), RGB(255, 160, 50), RGB(120, 210, 80), RGB(255, 220, 90), RGB(160, 90, 210), RGB(222, 160, 96) })[(k + i * 2) % 6 + 1]
			bit("Tray", "wood", RGB(215, 160, 115), V(3, 0.9, 3.4), tray)
			for m = 0, 8 do
				bit("Fruit", "plain", shade(fruit, m % 3 * 0.12 - 0.08), V(0.8, 0.8, 0.8), tray * CF((m % 3 - 1) * 0.9, 0.7, (m // 3 - 1) * 1) * Angles(0, m, 0))
				if m % 2 == 0 then bit("Leaf", "plain", RGB(80, 170, 80), V(0.25, 0.3, 0.25), tray * CF((m % 3 - 1) * 0.9, 1.2, (m // 3 - 1) * 1)) end
			end
		end
		for k = 0, 4 do -- things on strings under the roof
			local h = f * CF(-4.8 + k * 2.4, 9, -2.4)
			bit("String", "plain", RGB(150, 105, 70), V(0.12, 1.6, 0.12), h * CF(0, 0.9, 0))
			bit("Hanging", "plain", if i == 1 then RGB(196, 84, 66) else RGB(255, 236, 160), V(0.8, 1.8, 0.8), h * CF(0, -0.8, 0))
		end
		person(f * CF(0.6, 0, -2.8), if i == 1 then RGB(90, 150, 90) else RGB(180, 90, 80), RGB(90, 76, 96), RGB(240, 196, 154), RGB(236, 200, 120))
		crate(f * CF(10, 0, 0) * Angles(0, 0.4, 0))
		crate(f * CF(10.4, 3, 0.2) * Angles(0, 0.9, 0), 0.7)
		barrel(f * CF(-10, 0, 1), if i == 1 then RGB(255, 160, 50) else RGB(150, 190, 230))
		sack(f * CF(-10.4, 0, -2.4), RGB(226, 200, 156))
		sack(f * CF(8.6, 0, 3.4) * Angles(0, 0.7, 0), RGB(240, 218, 176))
	end
	for i = 0, 7 do
		local a = i * 45 + 22.5
		lamp(at(a, 40) * Angles(0, pi, 0), WARM, 17)
		local p, q = at(a, 40, 17).Position, at(a + 45, 40, 17).Position
		local last = p
		for k = 1, 12 do
			local u = k / 12
			local m = p:Lerp(q, u) - V(0, sin(u * pi) * 3, 0)
			local turn = Angles(0, -rad(a + 22.5), 0)
			local middle = (m + last) / 2
			bit("Rope", "plain", RGB(150, 110, 80), V((m - last).Magnitude + 0.05, 0.14, 0.14), CF(middle.X, middle.Y + 1.05, middle.Z) * turn * Angles(0, 0, math.atan2(m.Y - last.Y, V(m.X - last.X, 0, m.Z - last.Z).Magnitude)))
			if k < 12 then
				local c = COLORS[(k + i) % 8 + 1]
				bit("Flag", "plain", c, V(1.6, 1.2, 0.15), CF(m.X, m.Y + 0.4, m.Z) * turn)
				bit("Flag", "plain", c, V(0.8, 0.8, 0.15), CF(m.X, m.Y - 0.6, m.Z) * turn)
			end
			last = m
		end
	end
	for i = 0, 3 do -- benches
		local f = at(i * 90 + 45, 24)
		for k = 0, 2 do
			box("Bench", "wood", if k == 1 then RGB(235, 190, 145) else RGB(250, 208, 164), V(9, 0.5, 0.8), f * CF(0, 2, (k - 1) * 0.95))
			box("Bench", "wood", if k == 1 then RGB(235, 190, 145) else RGB(250, 208, 164), V(9, 0.7, 0.35), f * CF(0, 2.8 + k * 0.9, 1.6 + k * 0.12))
		end
		for _, s in { -1, 1 } do
			box("BenchLeg", "plain", IRON, V(0.5, 1.8, 2.6), f * CF(s * 3.6, 0.9, 0))
			bit("BenchArm", "plain", IRON, V(0.5, 0.4, 2.8), f * CF(s * 4.6, 3.2, 0.2))
			bit("BenchArm", "plain", IRON, V(0.4, 1.4, 0.4), f * CF(s * 4.6, 2.5, -1))
		end
	end
	do -- a cat sleeps on one of them
		local f = at(135, 24) * CF(2.4, 2.3, 0)
		bit("Cat", "plain", RGB(240, 150, 70), V(2.2, 0.9, 1.3), f * CF(0, 0.4, 0))
		bit("Cat", "plain", RGB(240, 150, 70), V(0.95, 0.9, 0.95), f * CF(1.3, 0.7, -0.2))
		bit("Cat", "plain", RGB(250, 226, 190), V(1.4, 0.3, 0.3), f * CF(-0.6, 0.3, -0.8))
		for _, s in { -1, 1 } do
			bit("Cat", "plain", RGB(210, 120, 50), V(0.25, 0.35, 0.25), f * CF(1.3 + s * 0.3, 1.3, -0.2))
		end
	end
	do -- a well
		local f = at(-35, 66)
		round_("Well", "stone", RGB(236, 234, 244), 4, 3, f * CF(0, 1.5, 0), 4)
		for i = 0, 11 do
			bit("Well", "stone", if i % 2 == 0 then WHITE else RGB(214, 210, 222), V(2.2, 0.8, 1.4), f * Angles(0, i * pi / 6, 0) * CF(0, 3.2, -3.6))
		end
		round_("Water", "plain", RGB(40, 110, 180), 2.9, 0.2, f * CF(0, 3.06, 0), 3)
		for _, s in { -1, 1 } do
			box("Post", "wood", BEAM, V(0.8, 8, 0.8), f * CF(s * 3.8, 6, 0))
		end
		box("Roller", "wood", RGB(250, 208, 164), V(8.4, 0.9, 0.9), f * CF(0, 8, 0))
		bit("Rope", "plain", RGB(236, 208, 160), V(0.2, 3, 0.2), f * CF(0, 6.4, 0.4))
		bit("Bucket", "wood", RGB(235, 180, 130), V(1.5, 1.5, 1.5), f * CF(0, 4.4, 0.4))
		bit("Bucket", "plain", IRON, V(1.6, 0.25, 1.6), f * CF(0, 4.6, 0.4))
		bit("Crank", "plain", IRON, V(0.3, 2, 0.3), f * CF(4.7, 7.2, 0))
		gable(COLORS[2]:Lerp(RGB(110, 60, 60), 0.3), RGB(250, 226, 180), 7, 3.4, 8, f * CF(0, 9.8, 0) * Angles(0, pi / 2, 0), 0.8, 4)
	end
	do -- a cart with hay
		local f = at(36, 66) * Angles(0, 0.5, 0)
		box("Cart", "wood", RGB(245, 200, 155), V(6, 0.6, 9), f * CF(0, 3, 0))
		for _, s in { -1, 1 } do
			box("Cart", "wood", RGB(225, 170, 125), V(0.4, 1.8, 9), f * CF(s * 3, 4, 0))
			bit("Shaft", "wood", BEAM, V(0.5, 0.5, 6), f * CF(s * 1.6, 2.2, 7) * Angles(0.24, 0, 0))
			local w = f * CF(s * 3.6, 2.2, -0.6) * Angles(0, 0, pi / 2)
			round_("Wheel", "wood", RGB(190, 130, 90), 2.3, 0.5, w, 4)
			round_("Wheel", "plain", RGB(236, 200, 150), 1.7, 0.56, w, 4)
			for i = 0, 3 do
				bit("Spoke", "wood", RGB(190, 130, 90), V(3.8, 0.62, 0.3), w * Angles(0, i * pi / 4, 0))
			end
			round_("Wheel", "plain", IRON, 0.5, 0.8, w, 2)
		end
		for i = 0, 9 do
			bit("Hay", "plain", shade(RGB(240, 204, 96), i % 3 * 0.1 - 0.1), V(random.next(2, 3.6), 1.6, random.next(2, 3.6)), f * CF(random.next(-1.4, 1.4), 4 + i * 0.22, random.next(-3, 3)) * Angles(0, i, random.next(-0.2, 0.2)))
		end
		bit("Fork", "wood", RGB(250, 208, 164), V(0.3, 7, 0.3), f * CF(1, 7.4, -1) * Angles(0.3, 0, 0.3))
		for i = 0, 2 do
			box("Bale", "plain", RGB(236, 198, 92), V(3.4, 2.4, 2.4), f * CF(-7 + i % 2 * 0.8, 1.2 + i // 2 * 2.4, -2 + i % 2 * 3) * Angles(0, i * 0.3, 0))
			bit("Bale", "plain", RGB(170, 110, 70), V(0.3, 2.5, 2.5), f * CF(-7 + i % 2 * 0.8, 1.2 + i // 2 * 2.4, -2 + i % 2 * 3) * Angles(0, i * 0.3, 0))
		end
	end
	do -- a board with notes under the clock
		local f = at(0, 80)
		for _, s in { -1, 1 } do
			box("Post", "wood", BEAM, V(0.9, 8, 0.9), f * CF(s * 5, 4, 0))
		end
		box("NoteBoard", "wood", RGB(250, 208, 164), V(10, 5, 0.5), f * CF(0, 5, 0))
		bit("NoteRoof", "plain", RGB(200, 80, 70), V(12, 0.6, 2.4), f * CF(0, 8.1, 0.4) * Angles(0.3, 0, 0))
		for i, c in { { -3.4, 5.8, 2.2, 2.4 }, { -0.6, 5.2, 2.4, 3 }, { 2, 6.2, 1.8, 1.6 }, { 3.6, 4.6, 1.8, 2.4 }, { 1.6, 3.8, 1.6, 1.4 }, { -3.2, 3.6, 1.8, 1.4 } } do
			local note = f * CF(c[1], c[2], 0.32) * Angles(0, 0, (i % 3 - 1) * 0.07)
			bit("Note", "plain", if i % 2 == 0 then WHITE else RGB(255, 236, 180), V(c[3], c[4], 0.1), note)
			bit("Pin", "plain", COLORS[i], V(0.3, 0.3, 0.2), note * CF(0, c[4] / 2 - 0.3, 0.06))
			for k = 1, 3 do
				bit("Line", "plain", RGB(110, 96, 110), V(c[3] * 0.7, 0.14, 0.12), note * CF(0, c[4] / 2 - 0.5 - k * c[4] * 0.2, 0.02))
			end
		end
	end
	do -- an arch over the way from the start; the clock and the houses can be seen under it
		local f = CF(0, 0, 44)
		for _, s in { -1, 1 } do
			box("Post", "wood", BEAM, V(1.4, 24, 1.4), f * CF(s * 18, 12, 0))
			box("Foot", "stone", RGB(236, 234, 244), V(3.4, 1.8, 3.4), f * CF(s * 18, 0.9, 0))
			bit("Brace", "wood", BEAM, V(0.8, 5.4, 0.8), f * CF(s * 16.3, 16.9, 0) * Angles(0, 0, s * -0.8))
			bit("Top", "gold", RGB(255, 226, 150), V(1.8, 1.8, 1.8), f * CF(s * 18, 25, 0) * Angles(0, 0.78, 0))
		end
		box("Beam", "wood", BEAM, V(39, 1, 1), f * CF(0, 18.5, 0))
		box("Beam", "wood", BEAM, V(39, 1, 1), f * CF(0, 24.1, 0))
		bit("Frame", "gold", RGB(255, 226, 150), V(33, 5.4, 0.9), f * CF(0, 21.3, 0))
		local board = bit("Title", "plain", RGB(28, 32, 62), V(32, 4.6, 1.2), f * CF(0, 21.3, 0))
		for _, face in { "Back", "Front" } do
			local s = screen(board, face)
			text(s, "Name", "CHOOSE A CHAMBER", RGB(255, 205, 50), 0.08, 0.5)
			text(s, "Hint", "WALK IN AND PICK 1-4 PLAYERS", WHITE, 0.64, 0.24)
		end
	end
	do -- a signpost at the start
		local f = CF(-10, 0, 56)
		box("Post", "wood", BEAM, V(0.9, 11, 0.9), f * CF(0, 5.5, 0))
		round_("Foot", "stone", RGB(236, 234, 244), 1.8, 0.8, f * CF(0, 0.4, 0), 3)
		bit("Top", "gold", RGB(255, 226, 150), V(1.3, 1.3, 1.3), f * CF(0, 11.3, 0) * Angles(0, 0.78, 0))
		for i, c in { { "CHAMBERS", 1 }, { "WHEEL", -1 }, { "SHOP", 1 }, { "CLASSES", 1 } } do
			local b = f * CF(if i == 1 then 0 else c[2] * 1.6, 10.8 - i * 1.75, 0.6)
			local board = bit("Arrow", "plain", RGB(120, 76, 52), V(7, 1.5, 0.4), b)
			text(screen(board), "Name", c[1], RGB(255, 236, 190), 0.2, 0.6)
			for _, side in { -1, 1 } do -- the chambers are on both sides
				if i == 1 or side == c[2] then bit("Arrow", "plain", RGB(120, 76, 52), V(1.06, 1.06, 0.38), b * CF(side * 3.5, 0, 0) * Angles(0, 0, pi / 4)) end
			end
		end
	end
	for i, a in { 152, 162 } do -- dummies to practise on
		local f = at(a, 84)
		box("Dummy", "wood", BEAM, V(0.8, 6, 0.8), f * CF(0, 3, 0))
		bit("Dummy", "wood", BEAM, V(5, 0.6, 0.6), f * CF(0, 4, 0))
		bit("Dummy", "plain", RGB(236, 198, 110), V(2.4, 2.6, 1.6), f * CF(0, 3.6, 0))
		bit("Dummy", "plain", RGB(246, 214, 140), V(1.6, 1.5, 1.5), f * CF(0, 5.8, 0))
		bit("Dummy", "plain", RGB(225, 60, 66), V(1.3, 1.3, 0.2), f * CF(0, 3.7, 0.84))
		bit("Dummy", "plain", WHITE, V(0.7, 0.7, 0.24), f * CF(0, 3.7, 0.86))
		bit("Dummy", "plain", RGB(150, 105, 70), V(2.5, 0.3, 1.7), f * CF(0, 2.8, 0))
	end
	do -- a rack with weapons
		local f = at(-164, 84)
		for _, s in { -1, 1 } do
			box("Rack", "wood", BEAM, V(0.7, 5, 1.4), f * CF(s * 4.4, 2.5, 0))
		end
		for _, y in { 1.4, 4.2 } do
			box("Rack", "wood", RGB(250, 208, 164), V(9.4, 0.5, 0.7), f * CF(0, y, 0))
		end
		for i = 0, 4 do
			local w = f * CF(-3.2 + i * 1.6, 3.2, 0.6) * Angles(-0.1, 0, 0)
			bit("Handle", "wood", RGB(190, 130, 90), V(0.35, 6, 0.35), w)
			if i % 2 == 0 then
				bit("Blade", "plain", RGB(214, 224, 240), V(1.7, 1.6, 0.25), w * CF(0.6, 2.6, 0))
			else
				bit("Blade", "plain", RGB(214, 224, 240), V(0.7, 2.4, 0.25), w * CF(0, 3.8, 0))
			end
		end
	end
	for i = 0, 10 do -- pigeons
		local f = at(i * 97, random.next(28, 48), 0.3) * Angles(0, i * 1.7, 0)
		local c = if i % 3 == 0 then WHITE else RGB(150, 160, 186)
		bit("Pigeon", "plain", c, V(0.7, 0.7, 1.2), f * CF(0, 0.5, 0))
		bit("Pigeon", "plain", shade(c, -0.2), V(0.5, 0.6, 0.5), f * CF(0, 1, 0.6))
		bit("Beak", "plain", RGB(255, 170, 60), V(0.16, 0.16, 0.3), f * CF(0, 1, 0.95))
		bit("Pigeon", "plain", shade(c, -0.3), V(0.5, 0.2, 0.6), f * CF(0, 0.6, -0.8))
	end

	------------------------------------------------------------------------ a second row of houses, nobody goes there
	local function house(f, w, d, h, color, plaster)
		box("Wall", "brick", RGB(240, 236, 240), V(w, 9, d), f * CF(0, 4.5, 0))
		box("Upper", "plain", plaster, V(w + 1.4, h, d + 1.4), f * CF(0, 9 + h / 2, 0))
		box("Beam", "wood", BEAM, V(w + 2, 1, d + 2), f * CF(0, 9.4, 0))
		box("Beam", "wood", BEAM, V(w + 2, 1, d + 2), f * CF(0, 9 + h, 0))
		local dark = color:Lerp(RGB(110, 60, 60), 0.35)
		for _, s in { -1, 1 } do
			for _, x in { 0.5, 0.17 } do
				bit("Beam", "wood", BEAM, V(0.9, h, 0.5), f * CF(s * w * x, 9 + h / 2, d / 2 + 0.9))
			end
			window(f * CF(s * w * 0.33, 9.6 + h / 2, d / 2 + 0.8), 2.4, 3.4, dark, false, true)
			window(f * CF(s * w * 0.3, 5, d / 2 + 0.1), 2.6, 3.4, nil, false, true)
		end
		gable(dark, plaster, w + 2, w * 0.55, d + 2, f * CF(0, 9.4 + h, 0), 1.6, 5)
		window(f * CF(0, 12 + h + w * 0.1, d / 2 + 1.1), 2.6, 3, nil, false)
		chimney(f * CF(w * 0.28, 9 + h, -d * 0.25), 6 + w * 0.36)
	end
	for i = 0, 12 do
		if i ~= 6 then
			house(at((i - 6) * 19.5, 142 + i % 2 * 7, -0.4) * Angles(0, random.next(-0.2, 0.2), 0), random.next(22, 28), 20, 9 + i % 3 * 4, COLORS[(i * 3) % 8 + 1], PLASTER[i % 4 + 1])
		end
	end
	do -- a windmill behind the roofs
		local f = at(34, 196)
		for i = 0, 6 do
			round_("Mill", if i < 2 then "brick" else "plain", if i < 2 then WHITE else shade(RGB(252, 240, 216), -i % 2 * 0.05), 12 - i * 0.8, 8, f * CF(0, 4 + i * 8, 0), 4)
		end
		cone("plain", RGB(205, 90, 74), 9, 12, f * CF(0, 56, 0), 6)
		round_("Hub", "wood", BEAM, 1.8, 5, f * CF(0, 52, 9) * Angles(pi / 2, 0, 0), 3)
		for i = 0, 3 do
			local b = f * CF(0, 52, 11.4) * Angles(0, 0, i * pi / 2 + 0.5)
			bit("Blade", "wood", BEAM, V(1, 30, 0.8), b * CF(0, 15, 0))
			bit("Blade", "plain", RGB(255, 248, 232), V(5.4, 24, 0.3), b * CF(3, 17, 0)).CastShadow = true
			for k = 0, 5 do
				bit("Blade", "wood", BEAM, V(6, 0.5, 0.5), b * CF(2.8, 6 + k * 4.4, 0.1))
			end
		end
		window(f * CF(0, 30, 10), 3.4, 5, nil, false)
	end

	------------------------------------------------------------------------ gardens between the houses
	for n = 1, COUNT - 1 do
		if n ~= 4 then
			local a = (n - 4) * 27 + (if n > 4 then 8 else -8)
			local f = at(a, 100, -0.4)
			local p = f.Position
			bush(p.X, -0.4, p.Z, 1.9)
			bush(p.X * 0.95, -0.4, p.Z * 0.95, 1.1, RGB(190, 245, 120))
			for i = 0, 6 do -- a white fence
				local q = f * CF((i - 3) * 1.6, 0, 11)
				bit("Picket", "plain", RGB(255, 250, 240), V(0.8, 2.8, 0.3), q * CF(0, 1.4, 0))
				bit("Picket", "plain", RGB(255, 250, 240), V(0.56, 0.56, 0.28), q * CF(0, 2.8, 0) * Angles(0, 0, pi / 4))
			end
			for _, y in { 0.9, 2.1 } do
				bit("Rail", "plain", RGB(236, 226, 214), V(11, 0.4, 0.3), f * CF(0, y, 10.8))
			end
			for i = 0, 11 do -- a bed with rows
				local q = f * CF((i % 6 - 2.5) * 1.6, 0, 7.4 + i // 6 * 1.8)
				if i % 6 == 0 then bit("Soil", "plain", RGB(120, 80, 58), V(10, 0.4, 1.2), q * CF(4, 0.2, 0)) end
				if n % 2 == 0 then
					bit("Pumpkin", "plain", if i % 2 == 0 then RGB(250, 140, 46) else RGB(236, 118, 40), V(1.2, 1, 1.2), q * CF(0, 0.8, 0) * Angles(0, i, 0))
					bit("Stalk", "plain", RGB(80, 150, 70), V(0.25, 0.5, 0.25), q * CF(0, 1.5, 0))
				else
					bit("Stalk", "plain", RGB(70, 160, 70), V(0.25, 1.4, 0.25), q * CF(0, 0.9, 0))
					bit("Tulip", "plain", PETALS[i % 4 + 1], V(0.8, 0.9, 0.8), q * CF(0, 1.9, 0))
				end
			end
		end
	end

	------------------------------------------------------------------------ the town wall with a gate behind the start
	for i = -4, 4 do
		local f = at(180 + i * 13, 104)
		if i ~= 0 then
			box("TownWall", "brick", RGB(240, 236, 240), V(24.4, 17, 5), f * CF(0, 8, 0))
			box("WallTop", "stone", RGB(255, 250, 240), V(24.8, 1.4, 7), f * CF(0, 17, 0))
			bit("WallFoot", "stone", RGB(232, 228, 236), V(24.4, 2, 6), f * CF(0, 0.8, 0))
			for k = -1, 1 do
				box("Merlon", "brick", RGB(240, 236, 240), V(4, 3.6, 2), f * CF(k * 8, 19, 2.4))
				bit("Merlon", "stone", WHITE, V(4.6, 0.7, 2.6), f * CF(k * 8, 21, 2.4))
				bit("Tooth", "stone", RGB(220, 216, 226), V(1.4, 1.2, 1), f * CF(k * 4, 15.8, 2.9))
			end
			for k = 1, 9 do
				bit("Stone", "stone", if k % 2 == 0 then RGB(255, 244, 226) else RGB(206, 200, 214), V(random.next(1.4, 2.8), 1, 0.4), f * CF(random.next(-10, 10), random.next(3, 14), 2.5))
			end
			for _, s in { -1, 1 } do
				bit("Slit", "plain", RGB(44, 40, 58), V(0.7, 3.4, 0.3), f * CF(s * 7, 10, 2.5))
				bit("Slit", "stone", WHITE, V(1.8, 0.6, 0.5), f * CF(s * 7, 8, 2.6))
			end
			box("Buttress", "stone", RGB(236, 232, 240), V(2.6, 13, 2.4), f * CF(12, 6.5, 3.4))
			if i % 2 == 0 then
				banner(f * CF(0, 14.4, 2.8), COLORS[(i + 8) % 8 + 1], 5, 9)
			else
				ivy(f * CF(0, 0, 2.6), 9, 14, 16)
			end
		end
	end
	for _, s in { -1, 1 } do
		local f = at(180, 103) * CF(s * 13, 0, 0)
		round_("GateTower", "brick", BRICK, 6, 27, f * CF(0, 13.5, 0), 4)
		round_("GateFoot", "stone", RGB(236, 232, 240), 6.8, 2.4, f * CF(0, 1.2, 0), 4)
		round_("GateBelt", "stone", WHITE, 6.5, 1, f * CF(0, 14, 0), 4)
		round_("GateTop", "stone", RGB(255, 250, 240), 7, 2, f * CF(0, 27.6, 0), 4)
		cone("plain", RGB(90, 120, 200), 7.4, 14, f * CF(0, 28.6, 0), 9)
		bit("Mast", "gold", RGB(255, 226, 150), V(0.5, 6, 0.5), f * CF(0, 44, 0))
		bit("Flag", "plain", COLORS[2], V(4, 2.4, 0.3), f * CF(2.2, 45.6, 0))
		window(f * CF(0, 19, 6), 2, 4, nil, false)
		banner(f * CF(0, 13, 6.3), COLORS[2], 4, 7)
		torch(f * CF(-s * 2, 0, 10), RGB(255, 150, 50))
		-- a guard
		local g = f * CF(-s * 5.4, 0, 9)
		person(g, RGB(176, 188, 206), RGB(90, 96, 116), RGB(240, 196, 154), RGB(150, 162, 184))
		bit("Plume", "plain", COLORS[2], V(0.4, 1.4, 1), g * CF(0, 6.5, -0.2))
		bit("Spear", "wood", RGB(235, 180, 130), V(0.3, 9, 0.3), g * CF(s * 2.2, 4.5, 0.4))
		bit("Spear", "plain", RGB(225, 235, 250), V(0.8, 1.6, 0.3), g * CF(s * 2.2, 9.6, 0.4))
		bit("Shield", "plain", COLORS[1], V(1.8, 2.2, 0.3), g * CF(-s * 1.5, 2.6, 0.8))
		bit("Shield", "gold", RGB(255, 226, 150), V(0.7, 0.7, 0.36), g * CF(-s * 1.5, 2.7, 0.84) * Angles(0, 0, pi / 4))
	end
	local gate = at(180, 104)
	box("Gate", "wood", RGB(235, 165, 115), V(16, 17, 2), gate * CF(0, 8.5, 0))
	box("GateTop", "brick", RGB(240, 236, 240), V(17, 6, 6), gate * CF(0, 20, 0))
	box("GateTop", "stone", WHITE, V(18, 1.2, 7), gate * CF(0, 23.4, 0))
	for i = 0, 6 do
		bit("Plank", "plain", RGB(90, 56, 40), V(0.2, 17, 0.2), gate * CF((i - 3) * 2.3, 8.5, 1.02))
		bit("Bar", "plain", IRON, V(0.6, 3.4, 0.5), gate * CF((i - 3) * 2.3, 15.4, 1.6))
		bit("Bar", "plain", IRON, V(0.44, 0.44, 0.5), gate * CF((i - 3) * 2.3, 13.6, 1.6) * Angles(0, 0, pi / 4))
		bit("Arch", "stone", if i % 2 == 0 then WHITE else RGB(216, 212, 222), V(2.6, 1.8, 1.2), gate * CF((i - 3) * 2.5, 17.6, 3))
	end
	for _, y in { 4, 11 } do
		bit("Hinge", "plain", IRON, V(16, 0.9, 0.4), gate * CF(0, y, 1.2))
		for i = 0, 7 do
			bit("Stud", "gold", RGB(255, 226, 150), V(0.5, 0.5, 0.3), gate * CF((i - 3.5) * 2, y, 1.5))
		end
	end

	------------------------------------------------------------------------ green
	for _, a in { -52, 52 } do -- trees in beds on the square
		local f = at(a, 66)
		round_("Bed", "stone", RGB(255, 250, 240), 6, 1.6, f * CF(0, 0.6, 0), 4)
		for i = 0, 15 do
			bit("BedRim", "stone", if i % 2 == 0 then WHITE else RGB(216, 212, 222), V(2.4, 0.6, 1.2), f * Angles(0, i * pi / 8, 0) * CF(0, 1.5, -5.6))
		end
		round_("Bed", "grass", WHITE, 5.2, 0.4, f * CF(0, 1.4, 0), 4)
		tree(f.X, 1.4, f.Z, 0.95, RGB(170, 245, 120))
		flowers(f.X, 1.4, f.Z, 14, 3.4, PETALS)
	end
	for i = 0, 35 do
		local p = at(i * 10 + 4, random.next(172, 205)).Position
		tree(p.X, -0.4, p.Z, random.next(1.6, 2.6), if i % 3 == 0 then RGB(180, 240, 110) else nil, true)
	end
	for i = 0, 5 do
		local p = at(if i < 3 then 112 + i * 9 else -112 - (i - 3) * 9, 96).Position
		bush(p.X, -0.4, p.Z, 1.4)
		flowers(p.X * 0.94, -0.4, p.Z * 0.94, 5, 3, PETALS)
	end
	local function atHouse(angle, room) -- is this direction (degrees from the north) at a house with a chamber
		for n = 1, COUNT do
			local d = angle - (n - 4.5) * 27 - (if n > 4 then 8 else -8)
			if math.abs((d + 180) % 360 - 180) < room then
				return true
			end
		end
		return false
	end
	for i = 1, 170 do -- grass, pebbles and mushrooms on the lawns
		local f = at(i * 39.7, random.next(88, 103), -0.4)
		if atHouse(i * 39.7, 9) then
			continue
		end
		if i % 9 == 0 then
			bit("Mushroom", "plain", WHITE, V(0.4, 0.9, 0.4), f * CF(0, 0.4, 0))
			bit("Mushroom", "plain", RGB(230, 60, 60), V(1.2, 0.5, 1.2), f * CF(0, 1, 0))
			bit("Mushroom", "plain", WHITE, V(0.4, 0.54, 0.4), f * CF(0.2, 1.02, 0.2))
		elseif i % 5 == 0 then
			bit("Pebble", "stone", RGB(225, 222, 232), V(random.next(0.8, 1.8), 0.7, random.next(0.8, 1.6)), f * CF(0, 0.2, 0) * Angles(0, i, 0))
		else
			for k = 0, 1 do
				bit("Blade", "plain", shade(RGB(92, 172, 72), k * 0.14), V(0.3, 1.5 + k * 0.3, 0.3), f * CF(k * 0.4, 0.6, k % 2 * 0.3) * Angles(0, 0, -k * 0.24))
			end
		end
	end
	for i = 0, 6 do -- clouds
		local f = at(i * 51, random.next(150, 210), random.next(130, 165))
		for k = 0, 2 do
			bit("Cloud", "plain", WHITE, V(44 - k * 10, 8, 22 - k * 4), f * CF((k - 1) * 13, k % 2 * 6, k * 3), 0.1)
		end
	end
	-- an invisible wall all around the square, nobody leaves it: between the houses and in the town wall from the ground, over the
	-- houses from their first floor, because the chambers are closed boxes. lobby/testy/Walls.test.luau looks for holes in it
	for i = 0, 119 do
		local bottom = if atHouse(i * 3, 7.4) then 18 else -1
		bit("InvisibleWall", "plain", WHITE, V(6.4, 220 - bottom, 4), at(i * 3, 105.5) * CF(0, (220 + bottom) / 2, 0), 1).CanCollide = true
	end
	return root, sky
end
