--!strict
-- StarterPlayerScripts.BossTotemsView: the rune obelisks where SSS.BossTotems has put its invisible totems, and what happens after
-- a click: the runes light up one after another, a blast of light, then the stones float. When and where everything moves is in
-- RS.TotemMotion, the solids are in RS.TotemMeshes (budowanie/TotemMeshes.build.luau). Only a picture: the server knows just that
-- a totem has been clicked (attribute Clicked, server time). Who joins later sees at once how it looks in the end.
-- Nothing runs while no clicked totem is near.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Motion = require(RS:WaitForChild("TotemMotion")) :: any
local MapConfig = require(RS:WaitForChild("MapConfig")) :: any
local meshes = RS:WaitForChild("TotemMeshes") :: any

local OFF, ON, FLASH = Color3.fromHex("24344a"), Color3.fromHex("37d8ff"), Color3.fromHex("dffaff")
local STONES = { Color3.fromHex("7d8290"), Color3.fromHex("474b59") }
local FLOATS = 160 -- studs from the camera: farther ones stand still
local SMALL = 130 -- farther there are no pieces, dust and sparks
local SHAKE_REACH, SHAKE, SHAKE_TIME = 40, 0.35, 0.4 -- studs, studs, seconds
local GRAVITY = 60

type Effect = { age: number, long: number, parts: { BasePart }, draw: (number) -> () }
type Look = {
	ground: CFrame, start: number?, -- when it was clicked, os.clock()
	parts: { BasePart }, middles: { CFrame }, runes: { BasePart }, marks: { BasePart }, base: BasePart, disc: BasePart,
	light: PointLight,
	colors: { [BasePart]: number }, rings: { BasePart }, pillar: BasePart?, blown: boolean, inward: number, sparks: { BasePart },
	connection: RBXScriptConnection,
}
local looks: { [Instance]: Look } = {}
local active: { [Look]: boolean } = {}
local effects: { Effect } = {}
local random = Random.new()

local folder = Instance.new("Folder") -- Fog hides what is here when it is far
folder.Name = "TotemLooks"
folder.Parent = workspace
local air = Instance.new("Folder")
air.Name = "TotemEffects"
air.Parent = workspace

local function half(count: number): number -- fewer things on a phone
	return if UserInputService.PreferredInput == Enum.PreferredInput.Touch then math.ceil(count / 2) else count
end

local function far(ground: CFrame): number
	return (workspace.CurrentCamera.CFrame.Position - ground.Position).Magnitude
end

local function piece(size: Vector3, color: Color3, neon: boolean, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Shape = shape or Enum.PartType.Block
	part.Size, part.Color = size, color
	return part
end

---------------------------------------------------------------- effects
local function add(long: number, parts: { BasePart }, draw: (number) -> ())
	draw(0)
	for _, part in parts do
		part.Parent = air
	end
	table.insert(effects, { age = 0, long = long, parts = parts, draw = draw })
end

local function shards(ground: CFrame)
	for i = 1, half(20) do
		local size = Vector3.new(random:NextNumber(0.2, 0.55), random:NextNumber(0.2, 0.5), random:NextNumber(0.2, 0.5))
		local part = piece(size, STONES[i % 2 + 1], false)
		local angle = random:NextNumber(0, 2 * math.pi)
		local away = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local from = ground.Position + away * 1.4 + Vector3.new(0, random:NextNumber(1, 8), 0)
		local speed = away * random:NextNumber(6, 15) + Vector3.new(0, random:NextNumber(6, 18), 0)
		local axis, spin = random:NextUnitVector(), random:NextNumber(6, 16)
		local high = from.Y - ground.Y - size.Y / 2
		local lands = (speed.Y + math.sqrt(speed.Y ^ 2 + 2 * GRAVITY * high)) / GRAVITY
		add(lands + 0.6, { part }, function(age)
			local t = math.min(age, lands)
			part.Size = size * math.clamp((lands + 0.6 - age) / 0.3, 0.05, 1)
			part.CFrame = CFrame.new(from + speed * t - Vector3.new(0, GRAVITY / 2 * t * t, 0)) * CFrame.fromAxisAngle(axis, spin * t)
		end)
	end
end

local function dust(ground: CFrame)
	local pattern = RS:FindFirstChild("MobyWychodzenie")
	pattern = pattern and pattern:FindFirstChild("Pyl")
	if not pattern then
		return
	end
	local part = piece(Vector3.new(5, 0.4, 5), OFF, false)
	part.Transparency = 1
	part.CFrame = ground + Vector3.new(0, 0.5, 0)
	local emitter = pattern:Clone() :: ParticleEmitter
	emitter.Enabled = false
	emitter.Lifetime = NumberRange.new(0.6, 0.95)
	emitter.Speed = NumberRange.new(6, 14)
	emitter.SpreadAngle = Vector2.new(80, 80)
	emitter.Parent = part
	add(1.1, { part }, function() end)
	emitter:Emit(half(22))
end

-- a spark that flies into the obelisk
local function inward(ground: CFrame)
	local angle, y = random:NextNumber(0, 2 * math.pi), random:NextNumber(0.5, 9.5)
	local from = ground.Position + Vector3.new(math.cos(angle) * 5.5, y, math.sin(angle) * 5.5)
	local to = ground.Position + Vector3.new(0, 2 + y * 0.6, 0)
	local part = piece(Vector3.one * 0.2, ON, true)
	add(0.4, { part }, function(age)
		part.CFrame = CFrame.new(from:Lerp(to, math.min(age / 0.4, 1) ^ 2)) * CFrame.Angles(age * 9, age * 7, 0)
	end)
end

local shaking = 0 -- os.clock() of its end
local function shake(ground: CFrame)
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local near = if root then 1 - (root.Position - ground.Position).Magnitude / SHAKE_REACH else 0
	if near <= 0 then
		return
	end
	shaking = os.clock() + SHAKE_TIME
	-- after the other camera scripts. It only moves to the sides: a turn would stay, because Roblox's camera starts from it
	RunService:BindToRenderStep("TotemShake", Enum.RenderPriority.Camera.Value + 3, function()
		local left = shaking - os.clock()
		if left <= 0 then
			RunService:UnbindFromRenderStep("TotemShake")
			return
		end
		local much = SHAKE * near * (left / SHAKE_TIME) ^ 2
		workspace.CurrentCamera.CFrame *= CFrame.new(much * math.sin(left * 90), much * math.sin(left * 113 + 1), 0)
	end)
end

local function blast(look: Look)
	local ground, distance = look.ground, far(look.ground)
	local ball = piece(Vector3.one, FLASH, true, Enum.PartType.Ball)
	add(0.5, { ball }, function(age)
		local u = math.min(age / 0.5, 1)
		ball.Size = Vector3.one * (3 + 8 * (1 - (1 - u) ^ 3))
		ball.Transparency = 0.35 + 0.65 * u
		ball.CFrame = ground * CFrame.new(0, 5, 0)
	end)
	if distance < SMALL then
		shards(ground)
		dust(ground)
		shake(ground)
	end
end

local function sound(ground: CFrame)
	if Motion.SOUND_ID == "" then
		return
	end
	local part = piece(Vector3.one, OFF, false)
	part.Transparency = 1
	part.CFrame = ground * CFrame.new(0, 5, 0)
	local noise = Instance.new("Sound")
	noise.SoundId = "rbxassetid://" .. Motion.SOUND_ID
	noise.Volume = Motion.VOLUME
	noise.RollOffMaxDistance = 250
	noise.Parent = part
	part.Parent = air
	noise.Ended:Once(function()
		part:Destroy()
	end)
	task.delay(15, part.Destroy, part) -- also when it could not be loaded
	noise:Play()
end

---------------------------------------------------------------- one obelisk
local function shine(look: Look, part: BasePart, at: number, t: number?)
	local on, flash = Motion.light(at, t)
	local state = if on then 1 + math.ceil(flash * 12) else 0
	if look.colors[part] == state then
		return
	end
	look.colors[part] = state
	part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Color = if on then ON:Lerp(FLASH, (state - 1) / 12) else OFF
end

-- everything as it is t seconds after the click, nil = before it
local function draw(look: Look, t: number?)
	local frames = table.create(#look.parts)
	for i = 1, 4 do
		local frame = look.ground * Motion.segment(i, t)
		frames[i] = frame * look.middles[i]
		if i < 4 then
			frames[i + 4] = frame * look.middles[i + 4]
			shine(look, look.runes[i], Motion.LIGHTS[i], t)
		end
	end
	for i = 1, 4 do
		local frame = look.ground * Motion.stone(i, t)
		frames[7 + i] = frame * look.middles[7 + i]
		frames[11 + i] = frame * look.middles[11 + i]
		shine(look, look.marks[i], Motion.STONE_LIGHTS[i], t)
	end
	workspace:BulkMoveTo(look.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	look.disc.Transparency = if t and t >= Motion.BLAST then 0.2 else 1
	look.light.Brightness, look.light.Range = Motion.glow(t)
end

-- the parts of the blast that change in every frame
local function drawBlast(look: Look, t: number)
	for i = 1, 2 do
		local radius, clear = Motion.ring(i, t)
		local ring = look.rings[i]
		if radius then
			if not ring then
				ring = meshes.Ring:Clone()
				ring.Material, ring.Color = Enum.Material.Neon, ON
				ring.Parent = air
				look.rings[i] = ring
			end
			ring.Size = Vector3.new(0.25, radius * 2, radius * 2) -- it lies: its X is up
			ring.CFrame = look.ground * CFrame.new(0, 0.25, 0) * (ring:GetAttribute("Middle") :: CFrame)
			ring.Transparency = clear
		elseif ring then
			ring.Transparency = 1
		end
	end
	local radius, clear = Motion.pillar(t)
	local pillar = look.pillar
	if radius then
		if not pillar then
			pillar = piece(Vector3.new(200, 1, 1), FLASH, true, Enum.PartType.Cylinder)
			pillar.Parent = air
			look.pillar = pillar
		end
		local part = pillar :: BasePart
		part.Size = Vector3.new(200, radius * 2, radius * 2)
		part.CFrame = look.ground * CFrame.new(0, 101, 0) * CFrame.Angles(0, 0, math.pi / 2)
		part.Transparency = clear
	elseif pillar then
		pillar.Transparency = 1
	end
end

local function clean(look: Look)
	for _, part in look.rings do
		part:Destroy()
	end
	table.clear(look.rings)
	if look.pillar then
		look.pillar:Destroy()
		look.pillar = nil
	end
	for _, part in look.sparks do
		part:Destroy()
	end
	table.clear(look.sparks)
end

local function drawSparks(look: Look, t: number) -- a few always go up
	if #look.sparks == 0 then
		for i = 1, half(8) do
			local part = piece(Vector3.one * 0.16, ON, true)
			part.Parent = air
			look.sparks[i] = part
		end
	end
	for i, part in look.sparks do
		local u = (t * 0.22 + i * 0.381) % 1
		local angle, wide = i * 2.4 + t * 0.4, 1.5 + (i % 3) * 0.5
		part.CFrame = look.ground * CFrame.new(math.cos(angle) * wide, 1 + 10.5 * u, math.sin(angle) * wide) * CFrame.Angles(t, t * 1.3, 0)
		part.Transparency = 0.1 + 0.9 * u * u
	end
end

---------------------------------------------------------------- time
local moving: RBXScriptConnection? = nil
local function step(dt: number)
	for i = #effects, 1, -1 do
		local effect = effects[i]
		effect.age += dt
		if effect.age >= effect.long then
			for _, part in effect.parts do
				part:Destroy()
			end
			table.remove(effects, i)
		else
			effect.draw(effect.age)
		end
	end
	for look in active do
		local t = os.clock() - look.start :: number
		draw(look, t)
		if t < Motion.BLAST then
			-- one every 0.05 s, half as often on a phone
			if t > 0.45 and t < 1.1 and t > look.inward and far(look.ground) < SMALL then
				look.inward = t + 0.05 * 14 / half(14)
				inward(look.ground)
			end
		elseif not look.blown then
			look.blown = true
			blast(look)
		end
		if t >= Motion.BLAST and t < Motion.CALM then
			drawBlast(look, t)
		elseif t >= Motion.CALM then
			if look.pillar then
				clean(look)
			end
			if far(look.ground) > FLOATS then
				clean(look)
				active[look] = nil
				continue
			end
		end
		if t > Motion.DONE then
			drawSparks(look, t)
		end
	end
	if moving and not next(active) and #effects == 0 then
		moving:Disconnect()
		moving = nil
	end
end
local function wake(look: Look)
	active[look] = true
	moving = moving or RunService.PreRender:Connect(step)
end

local function clicked(look: Look, ago: number)
	look.start = os.clock() - ago
	look.blown = ago >= Motion.BLAST
	if ago > Motion.CALM or far(look.ground) > MapConfig.FOG_FULL then
		look.blown = true
		look.start = math.min(look.start :: number, os.clock() - Motion.CALM)
		draw(look, os.clock() - look.start :: number)
		return -- the loop below wakes it when the player is near
	end
	sound(look.ground)
	wake(look)
end

local function remove(totem: Instance)
	local look = looks[totem]
	if look then
		looks[totem] = nil
		active[look] = nil
		look.connection:Disconnect()
		clean(look)
		for _, part in look.parts do
			part:Destroy()
		end
		look.disc:Destroy()
		look.base:Destroy()
	end
end

local function put(totem: Instance)
	if not totem:IsA("BasePart") or looks[totem] then
		return
	end
	local ground = totem.CFrame * CFrame.new(0, -totem.Size.Y / 2, 0)
	local parts: { BasePart }, middles: { CFrame } = {}, {}
	local function copy(name: string): BasePart
		return meshes[name]:Clone()
	end
	for _, name in { "Segment1", "Segment2", "Segment3", "Tip", "Runes1", "Runes2", "Runes3", "Stone", "Stone", "Stone", "Stone", "Marks", "Marks", "Marks", "Marks" } do
		local part = copy(name)
		table.insert(parts, part)
		table.insert(middles, part:GetAttribute("Middle") :: CFrame)
	end
	local base, disc = copy("Base"), copy("Disc")
	base.CFrame = ground * (base:GetAttribute("Middle") :: CFrame)
	disc.CFrame = ground * (disc:GetAttribute("Middle") :: CFrame)
	disc.Material, disc.Color = Enum.Material.Neon, ON
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Shadows = ON, 0, false
	light.Parent = parts[2]
	local look: Look
	look = {
		ground = ground, parts = parts, middles = middles, runes = { parts[5], parts[6], parts[7] },
		marks = { parts[12], parts[13], parts[14], parts[15] }, base = base, disc = disc, light = light, colors = {}, rings = {},
		blown = false, inward = 0, sparks = {},
		connection = totem:GetAttributeChangedSignal("Clicked"):Connect(function()
			if not look.start and totem:GetAttribute("Clicked") then
				clicked(look, 0)
			end
		end),
	}
	looks[totem] = look
	draw(look, nil)
	for _, part in parts do -- after they stand in their places, Fog remembers where they are
		part.Parent = folder
	end
	base.Parent, disc.Parent = folder, folder
	local at = totem:GetAttribute("Clicked") :: number?
	if at then
		clicked(look, math.max(workspace:GetServerTimeNow() - at, 0))
	end
end

local totems = workspace:WaitForChild("Totems")
totems.ChildAdded:Connect(put) -- they come and go, because the place uses streaming
totems.ChildRemoved:Connect(remove)
for _, totem in totems:GetChildren() do
	put(totem)
end

while true do
	task.wait(0.5)
	for _, look in looks do
		if look.start and not active[look] and far(look.ground) < FLOATS - 10 then
			wake(look)
		end
	end
end
