-- lobby/budowanie/WheelModel: builds workspace.Wheel, the wheel of fortune, run by lobby/zbuduj.luau.
-- build(R, frame, look, prizes): frame = middle of the floor under the wheel, its LookVector points at the players.
-- What the scripts need: Rotor with Hub (WheelWindow turns the Rotor around its Hub), Sign.Screen.Status and Hub.Prompt.
local LOOKS = {}
local RADIUS, HEIGHT = 6, 9.4 -- of the colored fields and of the hub over the floor
local WIDTH = 16

local function build(R, frame, look, prizes)
	local V, CF, RGB = R.Vector3.new, R.CFrame.new, R.Color3.fromRGB
	local Angles, Instance, Enum = R.CFrame.Angles, R.Instance, R.Enum
	local MATERIAL = {
		stone = { "Rock", "SkalaPixel" }, wood = { "Wood", "DrewnoPixel" }, gold = { "Metal", "ZlotoPixel" },
		neon = { "Neon", "" }, plain = { "SmoothPlastic", "" },
	}
	local model = Instance.new("Model")
	model.Name = "Wheel"
	local into = model
	local function box(name, material, color, size, at, options)
		options = options or {}
		local p = Instance.new(options.class or "Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = at
		p.Material = Enum.Material[MATERIAL[material][1]]
		p.MaterialVariant = MATERIAL[material][2]
		p.Color = color
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Transparency = options.see or 0
		p.CanCollide = not options.ghost
		p.CanQuery = not options.ghost
		p.CanTouch = false
		p.CastShadow = not options.ghost
		p.Parent = into
		return p
	end
	local function text(part, name, words, color, y, height)
		local s = part:FindFirstChild("Screen")
		if not s then
			s = Instance.new("SurfaceGui")
			s.Name = "Screen"
			s.Face = Enum.NormalId.Front
			s.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			s.PixelsPerStud = 40
			s.LightInfluence = 0
			s.Parent = part
		end
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.FontFace = R.Font.new("rbxasset://fonts/families/PressStart2P.json") -- Enum.Font.Arcade
		t.Text = words
		t.TextColor3 = color
		t.TextScaled = true
		t.Size = R.UDim2.fromScale(0.94, height)
		t.Position = R.UDim2.fromScale(0.03, y)
		t.Parent = s
	end
	local function light(part, color, range, brightness)
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = color, range, brightness, false
		l.Parent = part
	end
	local tools = { V = V, CF = CF, RGB = RGB, Angles = Angles, box = box, light = light, frame = frame, hub = frame * CF(0, HEIGHT, 0), R = RADIUS }
	local style = LOOKS[look](tools)

	-- everything that turns
	local rotor = Instance.new("Model")
	rotor.Name = "Rotor"
	rotor.Parent = model
	into = rotor
	local hub = box("Hub", style.hub[1], style.hub[2], V(2.2, 2.2, 1.6), tools.hub, { ghost = true })
	rotor.PrimaryPart = hub
	local count = #prizes
	local half = math.pi / count
	local best = prizes[1]
	for _, prize in prizes do
		if prize.gems > best.gems then
			best = prize
		end
	end
	local h, w = RADIUS * math.cos(half), RADIUS * math.sin(half)
	for i, prize in prizes do
		local field = tools.hub * Angles(0, 0, (i - 1) * 2 * half) -- its +Y goes from the hub through the middle of the field
		local color = style.fields[(i - 1) % #style.fields + 1]
		if prize == best then
			color = style.best
		end
		for _, side in { -1, 1 } do -- a triangle out of two wedges, with their right angles in the middle of the rim
			local x, y = V(-side, 0, 0), V(0, -1, 0)
			local turn = R.CFrame.fromMatrix(V(side * w / 2, h / 2, 0), V(0, 0, -side), y, x)
			box("Field", style.material, color, V(0.6, h, w), field * turn, { class = "WedgePart", ghost = true })
		end
		box("Rim", style.rim[1], style.rim[2], V(2 * w + 0.5, 0.8, 1.1), field * CF(0, h + 0.3, 0), { ghost = true })
		box("Peg", style.peg[1], style.peg[2], V(0.6, 0.6, 1.5), tools.hub * Angles(0, 0, (i - 0.5) * 2 * half) * CF(0, RADIUS + 0.1, 0) * Angles(0, 0, 0.785), { ghost = true })
		box("Line", style.rim[1], style.rim[2], V(0.18, RADIUS, 0.7), tools.hub * Angles(0, 0, (i - 0.5) * 2 * half) * CF(0, RADIUS / 2, 0), { ghost = true })
		local plate = box("Prize", "plain", color, V(3, 1.3, 0.1), field * CF(0, 4.35, -0.36), { see = 1, ghost = true })
		text(plate, "Gems", tostring(prize.gems), if color == style.best then style.bestText else style.text, 0, 1)
		-- a little gem under the number
		box("Gem", "neon", RGB(60, 220, 120), V(0.55, 0.55, 0.2), field * CF(0, 3.1, -0.36) * Angles(0, 0, 0.785), { ghost = true })
	end
	box("Cap", style.peg[1], style.peg[2], V(1.2, 1.2, 0.4), tools.hub * CF(0, 0, -0.9) * Angles(0, 0, 0.785), { ghost = true })

	into = model
	local sign = box("Sign", "plain", RGB(28, 32, 62), V(9, 1.9, 0.4), frame * CF(0, 2, -3.5))
	text(sign, "Name", "LUCKY WHEEL", RGB(255, 205, 50), 0.1, 0.4)
	text(sign, "Status", "FREE SPIN EVERY 3 HOURS", RGB(150, 235, 160), 0.6, 0.27)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Prompt"
	prompt.ActionText = "Open"
	prompt.ObjectText = "Lucky Wheel"
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = hub
	return model
end

LOOKS.fair = function(t)
	local V, CF, RGB, box, f, hub = t.V, t.CF, t.RGB, t.box, t.frame, t.hub
	local WOOD, GOLD = RGB(205, 160, 115), RGB(255, 225, 150)
	box("Base", "wood", WOOD, V(WIDTH, 1, 5), f * CF(0, 0.5, 0))
	box("Step", "wood", RGB(170, 125, 85), V(WIDTH - 3, 0.5, 6.4), f * CF(0, 0.25, 0))
	for _, s in { -1, 1 } do
		box("Post", "wood", WOOD, V(1.2, 17, 1.4), f * CF(s * 7.4, 9, 1.2))
		box("Brace", "wood", RGB(170, 125, 85), V(0.9, 9.5, 0.9), f * CF(s * 4.1, 5, 1.6) * t.Angles(0, 0, s * 0.72))
		box("Ball", "gold", GOLD, V(1.9, 1.9, 1.9), f * CF(s * 7.4, 18, 1.2))
		for i = 0, 3 do
			local bulb = box("Bulb", "neon", if i % 2 == 0 then RGB(255, 225, 120) else RGB(255, 120, 90), V(0.7, 0.7, 0.4), f * CF(s * 7.4, 4 + i * 3.6, 0.4), { ghost = true })
			if i == 2 then
				t.light(bulb, RGB(255, 210, 130), 14, 1)
			end
		end
	end
	box("Axle", "wood", RGB(150, 105, 70), V(15, 1.2, 0.8), hub * CF(0, 0, 1.6))
	box("Beam", "wood", WOOD, V(WIDTH + 1, 1.2, 1.4), f * CF(0, 16.9, 1.2))
	-- a striped roof over it
	for i = 0, 7 do
		box("Stripe", "plain", if i % 2 == 0 then RGB(214, 60, 52) else RGB(250, 240, 220), V(2.2, 0.5, 4.4), f * CF((i - 3.5) * 2.2, 17.9, 0) * t.Angles(-0.25, 0, 0))
	end
	box("Pointer", "gold", GOLD, V(1.5, 1.5, 0.8), hub * CF(0, 7.25, -0.6) * t.Angles(0, 0, 0.785), { ghost = true })
	return {
		material = "plain", hub = { "gold", GOLD }, rim = { "wood", RGB(235, 190, 140) }, peg = { "gold", GOLD },
		fields = { RGB(214, 70, 60), RGB(245, 235, 215), RGB(60, 120, 200), RGB(245, 235, 215) },
		best = RGB(255, 205, 50), text = RGB(35, 30, 50), bestText = RGB(35, 30, 50),
	}
end

LOOKS.crystal = function(t)
	local V, CF, RGB, box, f, hub = t.V, t.CF, t.RGB, t.box, t.frame, t.hub
	local STONE = RGB(215, 218, 240)
	box("Base", "stone", STONE, V(14, 1, 6), f * CF(0, 0.5, 0))
	box("Base", "stone", RGB(190, 192, 220), V(10, 1.2, 4.4), f * CF(0, 1.4, 0.4))
	for i, c in { RGB(70, 200, 255), RGB(190, 105, 255) } do
		local s = i * 2 - 3
		for k, v in { { 7.2, 6, 1.7, 13, 0.1 }, { 8.3, 3, 1.2, 7, 0.28 }, { 5.7, 2.4, 1.1, 5, -0.12 } } do
			local crystal = box("Crystal", "neon", c:Lerp(RGB(255, 255, 255), (k - 1) * 0.2), V(v[3], v[4], v[3]), f * CF(s * v[1], v[2], 1.4) * t.Angles(0, 0.78, -s * v[5]), { see = 0.12 })
			if k == 1 then
				t.light(crystal, c, 20, 1.4)
			end
		end
	end
	-- a ring of crystals behind the wheel, like rays
	for i = 0, 15 do
		local long = i % 2 == 0
		box("Ray", "neon", if long then RGB(120, 220, 255) else RGB(215, 150, 255), V(0.8, if long then 3 else 1.9, 0.5), hub * t.Angles(0, 0, i * math.pi / 8) * CF(0, if long then 7.6 else 7.1, 0.9), { ghost = true, see = 0.1 })
	end
	box("Back", "stone", RGB(70, 66, 120), V(2, 8, 1), f * CF(0, 5.5, 1.6))
	box("Pointer", "neon", RGB(255, 255, 255), V(1.3, 1.3, 0.7), hub * CF(0, 7.2, -0.6) * t.Angles(0, 0, 0.785), { ghost = true })
	return {
		material = "plain", hub = { "neon", RGB(235, 240, 255) }, rim = { "stone", STONE }, peg = { "neon", RGB(150, 230, 255) },
		fields = { RGB(52, 60, 130), RGB(105, 70, 170), RGB(45, 105, 165), RGB(130, 62, 145) },
		best = RGB(255, 205, 70), text = RGB(255, 255, 255), bestText = RGB(40, 30, 70),
	}
end

LOOKS.bone = function(t)
	local V, CF, RGB, box, f, hub = t.V, t.CF, t.RGB, t.box, t.frame, t.hub
	local BONE, DARK = RGB(232, 224, 200), RGB(105, 102, 120)
	box("Base", "stone", DARK, V(WIDTH, 1.2, 6), f * CF(0, 0.6, 0))
	box("Base", "stone", RGB(85, 82, 100), V(12, 1, 4.4), f * CF(0, 1.6, 0.6))
	for _, s in { -1, 1 } do
		-- ribs that hold the wheel from both sides
		for i, v in { { 7.6, 5, 0.12 }, { 8, 9.4, -0.1 }, { 7.1, 13.4, -0.45 }, { 4.9, 16.4, -1 } } do
			box("Rib", "plain", BONE:Lerp(RGB(150, 140, 120), (i % 2) * 0.12), V(1.3 - i * 0.1, 4.8, 1.3 - i * 0.1), f * CF(s * v[1], v[2], 1) * t.Angles(0, 0, -s * v[3]))
		end
		box("Knuckle", "plain", BONE, V(1.9, 1.3, 1.9), f * CF(s * 7.4, 2.4, 1))
		box("Brazier", "stone", DARK, V(1.8, 1.4, 1.8), f * CF(s * 7, 1.9, -2))
		local flame = box("Flame", "neon", RGB(70, 230, 120), V(1.1, 1.5, 1.1), f * CF(s * 7, 3.2, -2), { ghost = true })
		box("Flame", "neon", RGB(190, 255, 190), V(0.55, 1.1, 0.55), f * CF(s * 7, 4.3, -2), { ghost = true })
		t.light(flame, RGB(70, 230, 120), 18, 1.6)
	end
	box("Back", "stone", DARK, V(2.4, 9, 1), f * CF(0, 5.5, 1.6))
	-- the skull over the wheel; its tooth is the pointer
	local skull = hub * CF(0, 8.7, -0.1)
	box("Skull", "plain", BONE, V(3.4, 2.4, 2.4), skull * CF(0, 0.5, 0))
	box("Jaw", "plain", RGB(215, 206, 182), V(2.2, 0.9, 1.9), skull * CF(0, -0.95, -0.1))
	for _, s in { -1, 1 } do
		box("Eye", "plain", RGB(25, 22, 35), V(0.9, 0.9, 0.2), skull * CF(s * 0.8, 0.3, -1.2), { ghost = true })
		box("Pupil", "neon", RGB(70, 230, 120), V(0.4, 0.4, 0.2), skull * CF(s * 0.8, 0.25, -1.28), { ghost = true })
	end
	box("Pointer", "plain", RGB(255, 250, 235), V(0.9, 0.9, 0.7), hub * CF(0, 7.1, -0.7) * t.Angles(0, 0, 0.785), { ghost = true })
	return {
		material = "plain", hub = { "plain", BONE }, rim = { "plain", BONE }, peg = { "stone", RGB(150, 146, 165) },
		fields = { RGB(58, 52, 78), RGB(128, 38, 46) }, best = RGB(60, 190, 100), text = RGB(240, 232, 210), bestText = RGB(20, 30, 25),
	}
end

return { build = build, LOOKS = LOOKS }
