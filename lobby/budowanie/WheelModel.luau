-- lobby/budowanie/WheelModel: builds workspace.Wheel, the wheel of fortune, run by lobby/zbuduj.luau.
-- The owner chose a wooden one like at a fair (29.12.2026) and then wanted it nicer: now it is made like the chest of the game, out of its
-- textures (planks, golden fittings with nails, iron, bricks of the ruins). The painted fields are pixel art as big as in the textures.
-- build(R, frame, prizes, silver): silver = RS.SilverIcon, frame = middle of the floor under the wheel, its LookVector points at the players.
-- What the scripts need: Rotor with Hub (WheelWindow turns the Rotor around its Hub), Sign.Screen.Status and Hub.Prompt.
local RADIUS, HEIGHT = 6, 9 -- of the painted disc and of the hub over the floor
local PIXELS = 48 -- across the disc: 4 per stud, like the textures

local function build(R, frame, prizes, silver)
	local V, CF, RGB = R.Vector3.new, R.CFrame.new, R.Color3.fromRGB
	local Angles, Instance, Enum = R.CFrame.Angles, R.Instance, R.Enum
	local pi, WHITE, BLACK = math.pi, RGB(255, 255, 255), RGB(0, 0, 0)
	-- material, texture, color
	local LOOK = {
		plank1 = { "Wood", "DrewnoPixel", WHITE }, plank2 = { "Wood", "DrewnoPixel", RGB(214, 208, 204) }, plank3 = { "Wood", "DrewnoPixel", RGB(236, 232, 228) },
		beam = { "Wood", "DrewnoPixel", RGB(165, 158, 156) }, dark = { "Wood", "DrewnoPixel", RGB(105, 98, 98) },
		gold = { "Metal", "ZlotoPixel", WHITE }, iron = { "Metal", "ZelazoPixel", RGB(205, 210, 228) },
		brick = { "Brick", "RuinyPixel", RGB(235, 232, 236) }, brick2 = { "Brick", "RuinyPixel", RGB(200, 198, 206) },
		nail = { "SmoothPlastic", "", RGB(240, 205, 110) }, red = { "SmoothPlastic", "", RGB(178, 42, 50) }, board = { "SmoothPlastic", "", RGB(28, 32, 62) },
		fire = { "Neon", "", RGB(255, 140, 50) }, none = { "SmoothPlastic", "", WHITE },
	}
	local SMALL = { nail = true, iron = true, fire = true, none = true } -- without a shadow and collisions
	local model = Instance.new("Model")
	model.Name = "Wheel"
	local into = model
	local function box(name, look, size, at, class)
		local p = Instance.new(class or "Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = at
		p.Material = Enum.Material[LOOK[look][1]]
		p.MaterialVariant = LOOK[look][2]
		p.Color = LOOK[look][3]
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Transparency = if look == "none" then 1 else 0
		local solid = into == model and not SMALL[look]
		p.CanCollide, p.CanQuery, p.CanTouch = solid, solid, false
		p.CastShadow = not SMALL[look]
		p.Parent = into
		return p
	end
	local function screen(part)
		local s = Instance.new("SurfaceGui")
		s.Name = "Screen"
		s.Face = Enum.NormalId.Front
		s.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		s.PixelsPerStud = 40
		s.LightInfluence = 0
		s.Parent = part
		return s
	end
	local function text(s, name, words, color, y, height, edge)
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.FontFace = R.Font.new("rbxasset://fonts/families/PressStart2P.json") -- Enum.Font.Arcade
		t.Text = words
		t.TextColor3 = color
		t.TextScaled = true
		t.Size = R.UDim2.fromScale(0.94, height)
		t.Position = R.UDim2.fromScale(0.03, y)
		t.ZIndex = 3
		t.Parent = s
		if edge then
			local stroke = Instance.new("UIStroke")
			stroke.Color, stroke.Thickness = RGB(24, 18, 28), edge
			stroke.Parent = t
		end
	end
	local f, hub = frame, frame * CF(0, HEIGHT, 0)

	---------------------------------------------------------------- what stands
	box("Step", "brick2", V(17, 0.7, 7), f * CF(0, 0.35, 0))
	box("Step", "brick", V(15.6, 0.7, 5.4), f * CF(0, 1.05, 0.2))
	for i = 0, 6 do -- a wall of planks behind the wheel
		box("Plank", "plank" .. i % 3 + 1, V(1.86, 13.6, 0.5), f * CF((i - 3) * 1.9, 8.2, 2))
	end
	box("Gap", "dark", V(13, 13.4, 0.2), f * CF(0, 8.1, 2.2))
	for _, y in { 3.4, 14 } do
		box("Rail", "beam", V(13, 0.9, 0.5), f * CF(0, y, 1.75))
	end
	for _, s in { -1, 1 } do
		box("Foot", "brick2", V(2.4, 1.6, 2.6), f * CF(s * 7.3, 2, 1))
		box("Post", "beam", V(1.5, 13.4, 1.5), f * CF(s * 7.3, 8.8, 1))
		for _, y in { 3.3, 8.2, 14.4 } do
			box("Band", "gold", V(1.72, 0.9, 1.72), f * CF(s * 7.3, y, 1))
			for _, x in { -0.5, 0.5 } do
				box("Nail", "nail", V(0.24, 0.24, 0.1), f * CF(s * 7.3 + x, y, 0.1))
			end
		end
		-- a lantern on an iron arm
		box("Arm", "iron", V(0.3, 0.3, 1.5), f * CF(s * 7.3, 12.6, -0.4))
		box("Chain", "iron", V(0.16, 0.7, 0.16), f * CF(s * 7.3, 12.2, -1))
		box("Lantern", "iron", V(1.1, 0.24, 1.1), f * CF(s * 7.3, 11.8, -1))
		box("Lantern", "iron", V(1.1, 0.24, 1.1), f * CF(s * 7.3, 10.5, -1))
		local fire = box("Flame", "fire", V(0.66, 1.1, 0.66), f * CF(s * 7.3, 11.15, -1))
		for _, x in { -0.42, 0.42 } do
			for _, z in { -0.42, 0.42 } do
				box("Lantern", "iron", V(0.14, 1.1, 0.14), f * CF(s * 7.3 + x, 11.15, z - 1))
			end
		end
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = RGB(255, 200, 120), 14, 0.9, false
		light.Parent = fire
	end
	box("Beam", "beam", V(17.4, 1.2, 1.7), f * CF(0, 15.6, 1))
	-- a roof of planks that lie on each other, and a big silver coin in its front
	local slope = 0.42
	for _, s in { -1, 1 } do
		for i = 0, 2 do
			local along = 1.6 + i * 2.95 -- from the ridge
			box("Roof", "plank" .. (i + (if s > 0 then 0 else 1)) % 3 + 1, V(3.3, 0.42, 5.6),
				f * CF(s * along * math.cos(slope), 19.75 - along * math.sin(slope) - i * 0.12, 0.3) * Angles(0, 0, -s * slope))
		end
		box("Edge", "gold", V(9.7, 0.5, 0.5), f * CF(s * 4.55 * math.cos(slope), 19.62 - 4.55 * math.sin(slope) - 0.1, -2.6) * Angles(0, 0, -s * slope))
		box("Gable", "plank3", V(0.6, 3.2, 7.3), f * CF(s * 3.65, 17.75, 0.6) * Angles(0, -s * pi / 2, 0), "WedgePart")
	end
	box("Ridge", "gold", V(1.1, 0.8, 6), f * CF(0, 19.9, 0.3))
	local coin = box("Coin", "none", V(3, 3, 0.1), f * CF(0, 17.75, 0.2))
	silver.draw(screen(coin), 0, 0, 10)
	-- the pointer: an iron plate and a red tooth
	box("Holder", "gold", V(1.9, 1.3, 1), f * CF(0, 15.6, -0.3))
	box("Nail", "nail", V(0.5, 0.5, 0.1), f * CF(0, 15.7, -0.84) * Angles(0, 0, pi / 4))
	for _, s in { -1, 1 } do
		box("Pointer", "red", V(0.7, 1.4, 0.75), f * CF(s * 0.375, 14.4, -0.75) * R.CFrame.fromMatrix(V(0, 0, 0), V(0, 0, -s), V(0, -1, 0), V(-s, 0, 0)), "WedgePart")
	end

	---------------------------------------------------------------- what turns
	local rotor = Instance.new("Model")
	rotor.Name = "Rotor"
	rotor.Parent = model
	into = rotor
	local middle = box("Hub", "gold", V(2.3, 2.3, 1.3), hub)
	rotor.PrimaryPart = middle
	box("HubEdge", "gold", V(2.3, 2.3, 1.26), hub * Angles(0, 0, pi / 4))
	box("HubPlate", "iron", V(1.4, 1.4, 0.2), hub * CF(0, 0, -0.7) * Angles(0, 0, pi / 4))
	box("HubNail", "nail", V(0.7, 0.7, 0.2), hub * CF(0, 0, -0.8))
	for i = 0, 3 do
		box("Back", "beam", V(2 * RADIUS, 2 * RADIUS * math.tan(pi / 8) * 1.02, 0.5 + i * 0.02), hub * CF(0, 0, 0.45) * Angles(0, 0, i * pi / 4))
	end
	local count = #prizes
	local RIM = count * 2
	for i = 0, RIM - 1 do
		local at = hub * Angles(0, 0, (i + 0.5) * 2 * pi / RIM)
		box("Rim", if i % 2 == 0 then "plank1" else "plank2", V(2 * (RADIUS + 0.85) * math.tan(pi / RIM), 1, 1.3), at * CF(0, RADIUS + 0.35, 0))
		-- a golden fitting where two fields meet, a nail in the middle of a field
		local joint = hub * Angles(0, 0, i * 2 * pi / RIM) * CF(0, RADIUS + 0.38, 0)
		if i % 2 == 1 then
			box("Fitting", "gold", V(0.8, 1.2, 1.5), joint)
			box("Peg", "nail", V(0.36, 0.36, 0.3), joint * CF(0, 0, -0.85))
		else
			box("Nail", "nail", V(0.26, 0.26, 0.1), joint * CF(0, 0, -0.68))
		end
	end

	-- the painted disc: every pixel gets its field, its shade from slow noise and a dark line between the fields
	local best = prizes[1]
	for _, prize in prizes do
		if prize.gems > best.gems then
			best = prize
		end
	end
	local PAINT = { RGB(172, 46, 52), RGB(224, 208, 172), RGB(66, 94, 152), RGB(226, 208, 168) }
	local function noise(x, y)
		local n = math.sin(x * 127.1 + y * 311.7) * 43758.5453
		return n - math.floor(n)
	end
	local colors, picture = {}, {}
	for y = 0, PIXELS - 1 do
		picture[y] = {}
		for x = 0, PIXELS - 1 do
			local dx, dy = x + 0.5 - PIXELS / 2, y + 0.5 - PIXELS / 2
			local far = math.sqrt(dx * dx + dy * dy)
			if far <= PIXELS / 2 then
				local turn = math.atan2(dx, -dy) / (2 * pi) * count -- in fields, clockwise from the top
				local field = math.floor(turn + 0.5) % count + 1
				local edge = (0.5 - math.abs(turn - math.floor(turn + 0.5))) * 2 * pi / count * far -- pixels to the next field
				local shade = noise(x // 4, y // 2) * 0.6 + noise(x // 2, y) * 0.4
				local tone = if edge < 0.55 then "line" elseif edge < 1.6 or far > PIXELS / 2 - 1.5 or far < 6.5 then "dark"
					elseif shade > 0.66 then "light" elseif shade < 0.3 then "dim" else "base"
				local key = if tone == "line" then "line" else field .. tone
				if not colors[key] then
					local base = if prizes[field] == best then RGB(238, 184, 52) else PAINT[(field - 1) % #PAINT + 1]
					colors[key] = if tone == "line" then RGB(58, 36, 28) elseif tone == "dark" then base:Lerp(BLACK, 0.26)
						elseif tone == "dim" then base:Lerp(BLACK, 0.09) elseif tone == "light" then base:Lerp(WHITE, 0.13) else base
				end
				picture[y][x] = key
			end
		end
	end
	local disc = box("Disc", "none", V(2 * RADIUS, 2 * RADIUS, 0.1), hub * CF(0, 0, 0.14))
	local canvas = screen(disc)
	canvas.LightInfluence = 1
	local size = 2 * RADIUS * 40 / PIXELS
	for y = 0, PIXELS - 1 do
		for x = 0, PIXELS - 1 do
			local key = picture[y][x]
			if key then -- the biggest box of this color that starts here
				local wide, tall = 1, 1
				while picture[y][x + wide] == key do
					wide += 1
				end
				local fits = true
				while fits and picture[y + tall] do
					for i = x, x + wide - 1 do
						fits = fits and picture[y + tall][i] == key
					end
					tall += if fits then 1 else 0
				end
				for row = y, y + tall - 1 do
					for i = x, x + wide - 1 do
						picture[row][i] = nil
					end
				end
				local pixel = Instance.new("Frame")
				pixel.Name = "Paint"
				pixel.BorderSizePixel = 0
				pixel.BackgroundColor3 = colors[key]
				pixel.Position = R.UDim2.fromOffset(x * size, y * size)
				pixel.Size = R.UDim2.fromOffset(wide * size, tall * size)
				pixel.Parent = canvas
			end
		end
	end
	-- the prizes lie on the same picture, turned with their fields: separate pictures one over another could flicker
	local side, reach = 128, 3.75 * 40
	for i, prize in prizes do
		local turn = (i - 1) * 2 * pi / count
		local plate = Instance.new("Frame")
		plate.Name = "Prize" .. i
		plate.BackgroundTransparency = 1
		plate.Size = R.UDim2.fromOffset(side, 108)
		plate.AnchorPoint = R.Vector2.new(0.5, 0.5)
		plate.Position = R.UDim2.fromOffset(math.round(RADIUS * 40 + reach * math.sin(turn)), math.round(RADIUS * 40 - reach * math.cos(turn)))
		plate.Rotation = math.deg(turn)
		plate.ZIndex = 2
		plate.Parent = canvas
		text(plate, "Silver", tostring(prize.gems), if prize == best then RGB(255, 246, 200) else WHITE, 0, 0.5, 5)
		silver.draw(plate, 40, 56, 4)
	end

	---------------------------------------------------------------- the sign
	into = model
	local at = f * CF(0, 1.95, -3.2)
	box("SignFrame", "beam", V(10.2, 2.7, 0.5), at * CF(0, 0, 0.15))
	for _, x in { -1, 1 } do
		box("SignLeg", "beam", V(0.6, 1.6, 0.6), f * CF(x * 4.2, 0.9, -2.9))
		for _, y in { -1, 1 } do
			box("Corner", "gold", V(0.8, 0.8, 0.7), at * CF(x * 4.8, y * 1.05, 0.1))
			box("Nail", "nail", V(0.24, 0.24, 0.1), at * CF(x * 4.8, y * 1.05, -0.28))
		end
	end
	local sign = box("Sign", "board", V(9, 1.9, 0.3), at)
	local words = screen(sign)
	text(words, "Name", "LUCKY WHEEL", RGB(255, 205, 50), 0.1, 0.4)
	text(words, "Status", "FREE SPIN EVERY 3 HOURS", RGB(150, 235, 160), 0.6, 0.27)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Prompt"
	prompt.ActionText = "Open"
	prompt.ObjectText = "Lucky Wheel"
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = middle
	return model
end

return { build = build }
