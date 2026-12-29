-- lobby/budowanie/LobbyMap: builds workspace.Lobby, run by lobby/zbuduj.luau. Islands in the clouds, chosen by the owner
-- from three looks (29.12.2026). What SSS.Lobby needs: Model Chambers.ChamberN (attribute Number) with Door, Inside, Exit and Sign.
-- Parts with the attribute Glow change color with the state of their chamber. A chamber looks along +Z of its frame.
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
		grass = { "Grass", "TrawaPixel" }, rock = { "Rock", "KamienPixel" }, stone = { "Rock", "SkalaPixel" },
		wood = { "Wood", "DrewnoPixel" }, bark = { "Wood", "KoraPixel" }, gold = { "Metal", "ZlotoPixel" }, blossom = { "LeafyGrass", "PedyPixel" },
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
	local COUNT = 6
	-- what SSS.Lobby needs; f = middle of the threshold, w and h = the doorway, deep = how far inside
	local function chamber(n, f, w, h, deep, color, sign, build)
		local model = Instance.new("Model")
		model.Name = "Chamber" .. n
		model:SetAttribute("Number", n)
		model.Parent = chambers
		into = model
		build()
		local door = box("Door", "neon", color, V(w, h, 0.4), f * CF(0, h / 2, 0), { see = 0.45, ghost = true })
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
		local board = box("Title", "plain", RGB(28, 32, 62), V(44, 9, 1), frame, { see = 1, ghost = true })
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
	local function tree(x, y, z, size, tint)
		local k = size
		box("Trunk", "bark", RGB(170, 120, 82), V(2.2, 11, 2.2) * k, CF(x, y + 5.5 * k, z))
		for i, c in { { 0, 12, 0, 10, 6 }, { 1.6, 16, -1, 7.5, 5 }, { -1, 19.5, 0.8, 4.6, 3.6 }, { -3, 13, 2.6, 6, 4.4 } } do
			box("Leaves", "blossom", tint, V(c[4], c[5], c[4]) * k, CF(x + c[1] * k, y + c[2] * k, z + c[3] * k) * Angles(0, i * 0.5 + x, 0), { ghost = true }).CastShadow = true
		end
	end
	local function rockPile(x, y, z, r, color)
		for i = 1, 3 do
			box("Rock", "stone", color or RGB(215, 220, 235), V(r * 1.5, r * (1.3 - i * 0.2), r * 1.4), CF(x + (i - 2) * r * 0.7, y + r * 0.35, z + (i % 2) * r * 0.5) * Angles(0.1, i * 1.1 + x, 0.12))
		end
	end
	local function torch(frame, color)
		box("Pole", "wood", RGB(190, 160, 130), V(0.7, 4, 0.7), frame * CF(0, 2, 0))
		box("Holder", "gold", RGB(210, 190, 150), V(1.3, 0.6, 1.3), frame * CF(0, 4.1, 0))
		box("Flame", "neon", color, V(0.9, 1.1, 0.9), frame * CF(0, 4.9, 0), { ghost = true })
		local tip = box("Flame", "neon", color:Lerp(WHITE, 0.45), V(0.45, 0.9, 0.45), frame * CF(0.1, 5.8, 0), { ghost = true })
		light(tip, color, 22, 1.6)
	end

	-- islands in the clouds, a crystal chamber on each
	local sky = { top = RGB(74, 66, 160), bottom = RGB(250, 170, 160), ambient = RGB(140, 128, 160), clock = 17.6 }
	local function island(x, y, z, r)
		round_("Grass", "grass", RGB(255, 250, 235), r, 3, CF(x, y - 1.5, z), 3)
		round_("Earth", "rock", WHITE, r * 0.92, 5, CF(x, y - 5.5, z), 3)
		round_("Earth", "rock", RGB(225, 220, 225), r * 0.68, 7, CF(x, y - 11, z), 3)
		round_("Earth", "rock", RGB(200, 195, 205), r * 0.36, 8, CF(x, y - 18, z), 3)
	end
	island(0, 0, 0, 27)
	round_("Yard", "stone", WHITE, 13, 0.6, CF(0, 0, 0), 4)
	start(CF(0, 0.3, 0))
	local COLORS = { RGB(70, 200, 255), RGB(255, 90, 110), RGB(255, 200, 60), RGB(90, 225, 110), RGB(190, 105, 255), RGB(255, 140, 60) }
	for n = 1, COUNT do
		local a = math.rad((n - 3.5) * 34)
		local f = Angles(0, -a, 0) * CF(0, 0, -57)
		local middle = (f * CF(0, 0, -6)).Position
		local color = COLORS[n]
		island(middle.X, 0, middle.Z, 15)
		for i = 0, 8 do
			box("Plank", "wood", RGB(235, 215, 190), V(7, 0.6, 2.4), f * CF(0, 0.1 - math.sin(i / 8 * math.pi) * 0.5, 7 + i * 2.8))
		end
		for _, s in { -1, 1 } do
			box("Rope", "wood", RGB(200, 170, 130), V(0.4, 0.4, 24), f * CF(s * 3.5, 2.6, 18))
			for i = 0, 2 do
				box("Post", "wood", RGB(200, 170, 130), V(0.7, 3.4, 0.7), f * CF(s * 3.5, 1.5, 7 + i * 11))
			end
		end
		chamber(n, f, 9, 11, 13, color, f * CF(0, 14.4, 1.4), function()
			box("Floor", "stone", WHITE, V(15, 0.6, 15), f * CF(0, 0.1, -7))
			for _, s in { -1, 1 } do
				box("Crystal", "neon", color, V(2.6, 15, 2.6), f * CF(s * 6.4, 7, 0) * Angles(0, 0.78, s * -0.06), { see = 0.15 }):SetAttribute("Glow", true)
				box("Foot", "stone", RGB(220, 224, 240), V(4.6, 2.4, 4.6), f * CF(s * 6.4, 1, 0))
				box("Glass", "neon", color, V(0.6, 9, 13), f * CF(s * 7.4, 4.8, -7.4), { see = 0.72 })
				box("Crystal", "neon", color:Lerp(WHITE, 0.25), V(1.8, 9, 1.8), f * CF(s * 7.6, 4, -14) * Angles(0.12, 0.6, s * -0.2), { see = 0.1 })
			end
			box("Glass", "neon", color, V(14, 9, 0.6), f * CF(0, 4.8, -14.2), { see = 0.72 })
			box("Beam", "stone", RGB(230, 232, 245), V(16, 2, 3), f * CF(0, 12.4, 0))
			box("Pad", "gold", RGB(230, 220, 200), V(7, 0.3, 7), f * CF(0, 0.5, -7))
		end)
	end
	title(CF(0, 32, -66), WHITE)
	tree(-22, 0, 9, 0.6, RGB(255, 150, 190))
	tree(22, 0, 12, 0.7, RGB(255, 170, 205))
	rockPile(-20, 0, -4, 2)
	rockPile(21, 0, 2, 2.4)
	for i = 1, 14 do
		local a = i * 0.9
		local r = random.next(95, 150)
		box("Cloud", "plain", RGB(255, 226, 226), V(random.next(24, 44), 5, random.next(12, 22)), CF(math.sin(a) * r, random.next(-34, -14), -math.cos(a) * r), { ghost = true, see = 0.15 })
		box("Cloud", "plain", WHITE, V(16, 5, 11), CF(math.sin(a) * r + 4, random.next(-14, -10), -math.cos(a) * r), { ghost = true, see = 0.15 })
	end
	return root, sky
end
