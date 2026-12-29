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
		light(door, color, 18, 1.4)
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
	local function start(frame)
		local p = box("Start", "stone", WHITE, V(14, 1, 14), frame, { class = "SpawnLocation" })
		p.Neutral, p.Duration = true, 0
		return p
	end
	-- a title over everything
	local function title(frame, color)
		local board = box("Title", "plain", RGB(28, 32, 62), V(44, 9, 1), frame, { see = 0.2, ghost = true })
		local s = screen(board)
		s.PixelsPerStud = 25
		text(s, "Name", "CHOOSE A CHAMBER", color, 0.05, 0.5)
		text(s, "Hint", "WALK IN AND PICK 1-4 PLAYERS", WHITE, 0.62, 0.28)
	end
	-- a circle out of n blocks turned against each other
	local function round_(name, material, color, radius, height, frame, n)
		n = n or 4
		local side = 2 * radius * math.tan(math.pi / (4 * n)) * 1.002
		for i = 0, n * 2 - 1 do
			box(name, material, color, V(2 * radius, height, side), frame * CF(0, (i % 2) * 0.02, 0) * Angles(0, i * math.pi / (2 * n), 0))
		end
	end
	local function tree(x, y, z, size, tint, material)
		local k = size
		box("Trunk", "bark", RGB(170, 120, 82), V(2.2, 11, 2.2) * k, CF(x, y + 5.5 * k, z))
		for i, c in { { 0, 12, 0, 10, 6 }, { 1.6, 16, -1, 7.5, 5 }, { -1, 19.5, 0.8, 4.6, 3.6 }, { -3, 13, 2.6, 6, 4.4 } } do
			box("Leaves", material or "leaves", tint or RGB(140, 235, 120), V(c[4], c[5], c[4]) * k, CF(x + c[1] * k, y + c[2] * k, z + c[3] * k) * Angles(0, i * 0.5 + x, 0), { ghost = true }).CastShadow = true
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
	-- a roof with its triangle to the front (+Z); w wide, h high, d deep, frame = middle of its bottom
	local function gable(material, color, wall, w, h, d, frame, over)
		over = over or 1.5
		for _, s in { -1, 1 } do
			wedge("Gable", wall[1], wall[2], V(d, h, w / 2), frame * CF(s * w / 4, h / 2, 0) * Angles(0, s * -pi / 2, 0))
			local long = math.sqrt(h * h + w * w / 4) + over * 1.6
			local tilt = math.atan2(h, w / 2)
			box("Roof", material, color, V(long, 1.1, d + over * 2), frame * CF(s * (w / 4 + 0.5), h / 2 - 0.1, 0) * Angles(0, 0, -s * tilt) * CF(0, 0.55, 0))
		end
		box("Ridge", "wood", RGB(150, 110, 80), V(1.6, 1.2, d + over * 2 + 0.6), frame * CF(0, h + 1, 0))
	end
	-- a pointed roof out of steps
	local function cone(material, color, r, h, frame, steps)
		steps = steps or 7
		for i = 0, steps - 1 do
			round_("Roof", material, color, r * (1 - i / steps), h / steps, frame * CF(0, (i + 0.5) * h / steps, 0), 3)
		end
	end
	local function lamp(frame, color, h)
		h = h or 10
		box("Foot", "stone", RGB(200, 200, 210), V(2, 1, 2), frame * CF(0, 0.5, 0))
		box("Post", "wood", RGB(130, 95, 70), V(0.8, h, 0.8), frame * CF(0, h / 2, 0))
		box("Arm", "wood", RGB(130, 95, 70), V(0.6, 0.6, 3), frame * CF(0, h, 1.2))
		local l = box("Lamp", "neon", color, V(1.3, 1.7, 1.3), frame * CF(0, h - 1.5, 2.3), { ghost = true })
		light(l, color, 26, 1.4)
		box("LampTop", "wood", RGB(90, 65, 50), V(1.8, 0.4, 1.8), frame * CF(0, h - 0.5, 2.3))
	end
	local function crate(frame, k)
		box("Crate", "wood", RGB(235, 200, 160), V(3, 3, 3) * (k or 1), frame * CF(0, 1.5 * (k or 1), 0))
	end
	local function barrel(frame)
		round_("Barrel", "wood", RGB(200, 150, 110), 1.4, 3.6, frame * CF(0, 1.8, 0), 2)
		round_("Hoop", "plain", RGB(70, 72, 84), 1.5, 0.4, frame * CF(0, 1, 0), 2)
		round_("Hoop", "plain", RGB(70, 72, 84), 1.5, 0.4, frame * CF(0, 2.7, 0), 2)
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
		box("Bush", "leaves", tint or RGB(150, 240, 130), V(5, 3.4, 4.4) * k, CF(x, y + 1.6 * k, z) * Angles(0, x, 0))
		box("Bush", "leaves", tint or RGB(150, 240, 130), V(3.4, 2.4, 3.6) * k, CF(x + 1.6 * k, y + 3.4 * k, z + 0.6 * k) * Angles(0, x + 1, 0))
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

	local sky = { top = RGB(64, 140, 228), bottom = RGB(255, 226, 190), ambient = RGB(172, 166, 176), clock = 16, sun = RGB(255, 226, 180), far = 700 }
	round_("Grass", "grass", WHITE, 230, 6, CF(0, -3.4, 0), 7)
	round_("Square", "brick", RGB(255, 246, 232), 86, 1, CF(0, -0.5, 0), 7)
	round_("Ring", "stone", RGB(255, 245, 225), 34, 0.3, CF(0, 0.05, 0), 6)
	round_("Ring", "brick", RGB(214, 200, 190), 31, 0.4, CF(0, 0.08, 0), 6)
	-- the fountain
	round_("Basin", "stone", RGB(240, 240, 250), 13, 2.6, CF(0, 1.3, 0), 5)
	round_("Water", "plain", RGB(70, 170, 235), 11.6, 0.3, CF(0, 2.55, 0), 5)
	round_("Bowl", "stone", RGB(240, 240, 250), 2.6, 8, CF(0, 4, 0), 4)
	round_("Bowl", "stone", RGB(250, 250, 255), 6.4, 1.2, CF(0, 8, 0), 4)
	round_("Water", "plain", RGB(120, 205, 250), 5.6, 0.3, CF(0, 8.6, 0), 4)
	round_("Bowl", "stone", RGB(240, 240, 250), 1.4, 5, CF(0, 11, 0), 3)
	box("Gem", "neon", RGB(120, 225, 255), V(3, 3, 3), CF(0, 15.6, 0) * Angles(0.78, 0.5, 0.6), { ghost = true })
	for i = 0, 7 do
		box("Jet", "plain", RGB(190, 232, 255), V(0.7, 5.6, 0.7), Angles(0, i * pi / 4, 0) * CF(0, 5.6, -6.6) * Angles(-0.14, 0, 0), { ghost = true, see = 0.25 })
	end
	start(CF(0, 0, 64))
	wheel(at(-84, 60))
	shop(at(84, 60), COLORS[2])
	classes(at(128, 62))
	local PLASTER = { RGB(250, 236, 205), RGB(240, 214, 190), RGB(226, 232, 238), RGB(250, 226, 180) }
	local BEAM = RGB(120, 80, 56)
	for n = 1, COUNT do
		local angle = (n - 4.5) * 27 + (if n > 4 then 8 else -8)
		local f = at(angle, 98)
		local color, plaster = COLORS[n], PLASTER[n % 4 + 1]
		local tall = 9 + n % 3 * 2
		box("Path", "brick", RGB(214, 200, 190), V(10, 0.8, 18), f * CF(0, -0.3, 8))
		chamber(n, f, 9, 11, 14, color, f * CF(0, 14.6, 2.7), function()
			box("Floor", "wood", RGB(235, 205, 170), V(24, 0.6, 19), f * CF(0, 0, -9))
			for _, s in { -1, 1 } do
				box("Front", "brick", RGB(240, 236, 240), V(8.5, 12, 2), f * CF(s * 8.75, 6, -0.4))
				box("Wall", "brick", RGB(225, 222, 228), V(2, 12, 18), f * CF(s * 12, 6, -9))
				box("Pillar", "wood", BEAM, V(1.4, 12, 1.4), f * CF(s * 5, 6, 0.9))
				box("Step", "wood", BEAM, V(4.4, 0.5, 1.6), f * CF(s * 8.8, 3.6, 1.2))
				flowers((f * CF(s * 8.8, 0, 1.3)).X, 3.6, (f * CF(s * 8.8, 0, 1.3)).Z, 4, 1, { RGB(255, 95, 120), RGB(255, 215, 80), WHITE })
				box("Window", "neon", RGB(255, 214, 120), V(3, 3.6, 0.3), f * CF(s * 8.8, 6.4, 0.7), { ghost = true })
				box("Cross", "wood", BEAM, V(0.4, 3.8, 0.5), f * CF(s * 8.8, 6.4, 0.75))
				box("Cross", "wood", BEAM, V(3.4, 0.4, 0.5), f * CF(s * 8.8, 6.4, 0.75))
			end
			box("Back", "brick", RGB(225, 222, 228), V(24, 12, 1.6), f * CF(0, 6, -17.6))
			box("Lintel", "wood", BEAM, V(27, 1.6, 21), f * CF(0, 12.5, -8.4))
			box("Upper", "plain", plaster, V(25, tall, 19), f * CF(0, 13.2 + tall / 2, -8.6))
			for _, x in { -12.4, -6.2, 6.2, 12.4 } do
				box("Beam", "wood", BEAM, V(1, tall, 0.6), f * CF(x, 13.2 + tall / 2, 1.1))
			end
			for _, s in { -1, 1 } do
				box("Beam", "wood", BEAM, V(0.8, tall * 1.1, 0.5), f * CF(s * 9.3, 13.2 + tall / 2, 1) * Angles(0, 0, s * 0.62))
			end
			box("Beam", "wood", BEAM, V(26, 1.2, 0.8), f * CF(0, 13 + tall, 1.1))
			gable("plain", color:Lerp(RGB(110, 60, 60), 0.42), { "plain", plaster }, 26, 14, 20, f * CF(0, 13.4 + tall, -8.6), 2)
			box("Attic", "neon", RGB(255, 214, 120), V(3.6, 3.6, 0.4), f * CF(0, 18.6 + tall, 1.4), { ghost = true })
			box("Cross", "wood", BEAM, V(0.4, 4, 0.6), f * CF(0, 18.6 + tall, 1.5))
			box("Cross", "wood", BEAM, V(4, 0.4, 0.6), f * CF(0, 18.6 + tall, 1.5))
			box("Chimney", "brick", RGB(230, 190, 175), V(3.4, 13, 3.4), f * CF(7.6, 20 + tall, -13))
			box("Rug", "plain", color, V(7, 0.2, 10), f * CF(0, 0.4, -7))
		end)
	end
	-- the clock tower between the houses
	local t = at(0, 116)
	box("Tower", "brick", RGB(244, 238, 240), V(20, 58, 20), t * CF(0, 29, 0))
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			box("Corner", "stone", RGB(220, 214, 220), V(3.4, 60, 3.4), t * CF(x * 9.6, 30, z * 9.6))
		end
	end
	box("Belt", "stone", WHITE, V(23, 2, 23), t * CF(0, 36, 0))
	box("Belt", "stone", WHITE, V(24, 2.4, 24), t * CF(0, 59, 0))
	round_("Clock", "gold", RGB(255, 226, 150), 7.4, 0.8, t * CF(0, 47.5, 10.5) * Angles(pi / 2, 0, 0), 5)
	round_("Clock", "plain", RGB(255, 250, 232), 6.4, 0.8, t * CF(0, 47.5, 10.8) * Angles(pi / 2, 0, 0), 5)
	box("Hand", "plain", RGB(40, 36, 60), V(0.8, 5, 0.4), t * CF(0, 49.5, 11.4))
	box("Hand", "plain", RGB(40, 36, 60), V(3.6, 0.8, 0.4), t * CF(1.6, 47.5, 11.4))
	cone("plain", RGB(90, 120, 200), 16, 26, t * CF(0, 60, 0), 9)
	box("Top", "gold", RGB(255, 226, 150), V(1, 8, 1), t * CF(0, 88, 0))
	box("Gate", "wood", RGB(150, 100, 70), V(10, 15, 1), t * CF(0, 7.5, 10.2))
	banner(t * CF(0, 33, 10.6), RGB(60, 90, 190), 6, 13)
	-- market stalls, lamps and strings of flags
	for i, a in { -116, -142 } do
		local f = at(a, 66)
		local c = COLORS[i]
		box("Table", "wood", RGB(225, 185, 140), V(14, 3, 5), f * CF(0, 1.5, 0))
		for _, x in { -1, 1 } do
			box("Post", "wood", BEAM, V(0.7, 10, 0.7), f * CF(x * 7, 5, 3))
			box("Post", "wood", BEAM, V(0.7, 12, 0.7), f * CF(x * 7, 6, -3.4))
		end
		for k = 0, 6 do
			box("Awning", "plain", if k % 2 == 0 then c else WHITE, V(2.3, 0.5, 9.4), f * CF(-6.9 + k * 2.3, 11, 0.4) * Angles(0.24, 0, 0))
		end
		for k = 0, 5 do
			box("Goods", "plain", COLORS[(k + i) % 8 + 1], V(1.4, 1.4, 1.4), f * CF(-5.5 + k * 2.2, 3.6, 0.6 + k % 2) * Angles(0, k, 0))
		end
		crate(f * CF(10, 0, 0) * Angles(0, 0.4, 0))
		barrel(f * CF(-10, 0, 1))
	end
	for i = 0, 7 do
		local a = i * 45 + 22.5
		lamp(at(a, 40) * Angles(0, pi, 0), WARM, 17)
		local p, q = at(a, 40, 17).Position, at(a + 45, 40, 17).Position
		for k = 1, 9 do
			local u = k / 10
			local m = p:Lerp(q, u) - V(0, sin(u * pi) * 3, 0)
			box("Flag", "plain", COLORS[(k + i) % 8 + 1], V(1.6, 2, 0.15), CF(m.X, m.Y, m.Z) * Angles(0, -rad(a + 22.5), 0), { ghost = true })
		end
	end
	-- a second row of houses, so that the square is inside a town; nobody goes there
	local function house(f, w, d, h, color, plaster)
		box("Wall", "brick", RGB(240, 236, 240), V(w, 9, d), f * CF(0, 4.5, 0))
		box("Upper", "plain", plaster, V(w + 1.4, h, d + 1.4), f * CF(0, 9 + h / 2, 0))
		box("Beam", "wood", BEAM, V(w + 2, 1, d + 2), f * CF(0, 9.4, 0))
		box("Beam", "wood", BEAM, V(w + 2, 1, d + 2), f * CF(0, 9 + h, 0))
		for _, s in { -1, 1 } do
			for _, x in { 0.5, 0.17 } do
				box("Beam", "wood", BEAM, V(0.9, h, 0.5), f * CF(s * w * x, 9 + h / 2, d / 2 + 0.9))
			end
			box("Window", "neon", RGB(255, 214, 120), V(2.8, 3.4, 0.3), f * CF(s * w * 0.33, 9.6 + h / 2, d / 2 + 0.8), { ghost = true })
		end
		gable("plain", color:Lerp(RGB(110, 60, 60), 0.5), { "plain", plaster }, w + 2, w * 0.55, d + 2, f * CF(0, 9.4 + h, 0), 1.6)
		box("Chimney", "brick", RGB(230, 190, 175), V(3, 10, 3), f * CF(w * 0.28, 12 + h + w * 0.3, -d * 0.25))
	end
	for i = 0, 12 do
		local a = (i - 6) * 19.5
		if i ~= 6 then
			house(at(a, 142 + i % 2 * 7, -0.4) * Angles(0, random.next(-0.2, 0.2), 0), random.next(22, 28), 20, 9 + i % 3 * 4, COLORS[(i * 3) % 8 + 1], PLASTER[i % 4 + 1])
		end
	end
	for n = 1, COUNT - 1 do -- hedges between the houses with chambers
		if n ~= 4 then
			local a = (n - 4) * 27 + (if n > 4 then 8 else -8)
			local p = at(a, 100).Position
			bush(p.X, -0.4, p.Z, 1.9)
			bush(p.X * 0.93, -0.4, p.Z * 0.93, 1.2, RGB(190, 245, 120))
			flowers(p.X * 0.86, -0.2, p.Z * 0.86, 7, 4, { RGB(255, 95, 120), RGB(255, 215, 80), WHITE })
		end
	end
	-- the town wall with a gate behind the start
	for i = -4, 4 do
		local f = at(180 + i * 13, 104)
		if i ~= 0 then
			box("TownWall", "brick", RGB(240, 236, 240), V(24.4, 17, 5), f * CF(0, 8, 0))
			box("WallTop", "stone", RGB(255, 250, 240), V(24.8, 1.4, 7), f * CF(0, 17, 0))
			for k = -1, 1 do
				box("Merlon", "brick", RGB(240, 236, 240), V(4, 3.6, 2), f * CF(k * 8, 19, 2.4))
			end
			if i % 2 == 0 then banner(f * CF(0, 14.4, 2.8), COLORS[(i + 8) % 8 + 1], 5, 9) end
		end
	end
	for _, s in { -1, 1 } do
		local f = at(180, 103) * CF(s * 13, 0, 0)
		round_("GateTower", "brick", RGB(244, 238, 240), 6, 27, f * CF(0, 13.5, 0), 4)
		round_("GateTop", "stone", RGB(255, 250, 240), 7, 2, f * CF(0, 27.6, 0), 4)
		cone("plain", RGB(90, 120, 200), 7.4, 14, f * CF(0, 28.6, 0), 7)
		box("Window", "neon", RGB(255, 214, 120), V(1.8, 4, 0.6), f * CF(0, 18, 6), { ghost = true })
		torch(f * CF(0, 0, 9), RGB(255, 150, 50))
	end
	box("Gate", "wood", RGB(170, 112, 76), V(16, 17, 2), at(180, 104) * CF(0, 8.5, 0))
	box("GateTop", "brick", RGB(240, 236, 240), V(17, 6, 6), at(180, 104) * CF(0, 20, 0))
	-- trees in beds on the square, benches around the fountain
	for _, a in { -52, 52 } do
		local f = at(a, 66)
		round_("Bed", "stone", RGB(255, 250, 240), 6, 1.6, f * CF(0, 0.6, 0), 4)
		round_("Bed", "grass", WHITE, 5.2, 0.4, f * CF(0, 1.4, 0), 4)
		tree(f.X, 1.4, f.Z, 0.95, RGB(170, 245, 120))
		flowers(f.X, 1.4, f.Z, 8, 3.4, { RGB(255, 95, 120), RGB(255, 215, 80), WHITE, RGB(190, 130, 255) })
	end
	for i = 0, 3 do
		local f = at(i * 90 + 45, 24)
		box("Bench", "wood", RGB(235, 190, 145), V(9, 0.7, 2.6), f * CF(0, 2, 0))
		box("Bench", "wood", RGB(235, 190, 145), V(9, 2, 0.5), f * CF(0, 3.6, 1.3))
		for _, s in { -1, 1 } do
			box("BenchLeg", "stone", RGB(220, 220, 230), V(1, 1.8, 2.4), f * CF(s * 3.4, 0.9, 0))
		end
	end
	for i = 0, 35 do
		local p = at(i * 10 + 4, random.next(172, 205)).Position
		tree(p.X, -0.4, p.Z, random.next(1.6, 2.6), if i % 3 == 0 then RGB(180, 240, 110) else nil)
	end
	for i = 0, 5 do
		local p = at(if i < 3 then 112 + i * 9 else -112 - (i - 3) * 9, 103).Position
		bush(p.X, -0.4, p.Z, 2)
	end
	-- an invisible fence around the town
	for i = 0, 31 do
		box("Fence", "plain", WHITE, V(24, 44, 1), at(i * 11.25, 118) * CF(0, 21, 0), { see = 1, ghost = true }).CanCollide = true
	end
	title(CF(0, 27, -34), RGB(255, 205, 50))
	return root, sky
end
