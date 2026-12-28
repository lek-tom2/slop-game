-- StarterPlayerScripts.GolemView: draws the golems for this player.
-- MobyWidok moves an invisible body for every golem (workspace.Moby, attribute "Id" = enemy id). Here each body gets one of the
-- models from ReplicatedStorage.GolemModels, the same one for all players, with the WALK, GROUND SLAM and LEAP SLAM animations.
-- Attacks are started by the server (GolemAttacks, SSS.GolemBrain). Dust and sparks come out where the animation has its
-- "Uderzenie" marker: under a foot or under the fists.
-- The attacks marked `scripted` have no uploaded animation: PreSimulation puts their poses into the joints (Poses), and Waves,
-- Boulder and Spikes draw the rings, the rock and the spikes.
-- Too far behind the fog MobyWidok hides the body and leaves it where it was: the model is not drawn then either.
local ContentProvider = game:GetService("ContentProvider")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not game:IsLoaded() then
	game.Loaded:Wait()
end
local C = require(RS:WaitForChild("GolemConfig"))
local models = RS:WaitForChild("GolemModels")
local attackStarted = RS:WaitForChild("GolemAttacks")
local folder = workspace:WaitForChild("Moby")
local Poses = require(script:WaitForChild("Poses")) :: any
local Waves = require(script:WaitForChild("Waves")) :: any
local Boulder = require(script:WaitForChild("Boulder")) :: any
local Spikes = require(script:WaitForChild("Spikes")) :: any

local FADE = 0.3 -- seconds of blending between walking, standing and attacks
local FLASH = Color3.new(1, 1, 1) -- MobyWidok gives a body this color for a moment when it is hit
local DUST_RANGE = 150 -- no dust and sparks farther than this from the camera
local STEP_DUST, LANDING_DUST, SLAM_DUST = 0.4, 0.7, 1 -- how much of the full burst

local effects = Instance.new("Folder") -- rings, rocks, spikes and red marks
effects.Name = "GolemEffects"
effects.Parent = workspace

local templates = {}
local clips = {} -- [model][attack] = poses of an attack without an uploaded animation
for _, look in C.LOOKS do
	clips[look.model] = {}
	for name, text in require(script:WaitForChild((string.gsub(look.model, " ", "")) .. "Poses")) :: any do
		clips[look.model][name] = Poses.clip(text)
	end
	local model = models:WaitForChild(look.model):Clone()
	model:ScaleTo(C.SCALE) -- the animations scale with the model
	templates[look.model] = model
end
task.spawn(function()
	ContentProvider:PreloadAsync(models:GetDescendants()) -- otherwise the first golem has no texture and starts its first attack late
end)

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { workspace:WaitForChild("Mapa") }

local golems = {} -- [body] = golem
local byId = {} -- [enemy id] = golem

---------------------------------------------------------------- dust and sparks
local LIMBS = { stopaP = { "stopaP" }, stopaL = { "stopaL" }, piesci = { "piescP", "piescL" }, piescP = { "piescP" }, piescL = { "piescL" } }

-- where the limb touches the ground: the middle of a foot or the lowest end of a forearm
local function touchPoint(model, limb)
	if string.sub(limb, 1, 5) == "stopa" then
		return model[limb].Position
	end
	local arm = model["przedramie" .. string.sub(limb, 6)]
	local cf, size = arm.CFrame, arm.Size * 0.36
	local lowest = cf.Position
	for _, reach in { cf.XVector * size.X, cf.YVector * size.Y, cf.ZVector * size.Z } do
		for _, p in { cf.Position + reach, cf.Position - reach } do
			if p.Y < lowest.Y then
				lowest = p
			end
		end
	end
	return lowest
end

local function burst(golem, where, strength)
	if (golem.root.Position - workspace.CurrentCamera.CFrame.Position).Magnitude > DUST_RANGE then
		return
	end
	for _, limb in LIMBS[where] or {} do
		local p = touchPoint(golem.model, limb)
		local ground = workspace:Raycast(p + Vector3.new(0, 4, 0), Vector3.new(0, -9, 0), groundParams)
		if ground then -- nothing under it, for example when the golem climbs a wall
			local attachment = golem.root["Impact_" .. limb]
			attachment.WorldPosition = Vector3.new(p.X, ground.Position.Y + 0.15, p.Z)
			for _, emitter in attachment:GetChildren() do
				emitter:Emit(math.ceil(emitter:GetAttribute("Ile") * strength))
			end
		end
	end
end

---------------------------------------------------------------- golems
local function add(body)
	if body.Name ~= "Golem" or golems[body] then
		return
	end
	local id = body:GetAttribute("Id") or 0
	local look = C.look(id)
	local scale = body:GetAttribute("Scale") or C.SCALE -- the BALANCE panel can change it during the game (resize in SSS.Moby)
	if math.abs(templates[look.model]:GetScale() - scale) > 0.001 then
		templates[look.model]:ScaleTo(scale)
	end
	local model = templates[look.model]:Clone()
	local root = model.PrimaryPart
	-- body = box standing on the ground, facing +Z like all enemies; the models face -Z
	local offset = CFrame.new(0, C.ROOT_HEIGHT * scale - body.Size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0)
	root.CFrame = body.CFrame * offset
	model.Parent = body

	local flash = Instance.new("Highlight")
	flash.FillColor = FLASH
	flash.FillTransparency = 0.3
	flash.OutlineTransparency = 1
	flash.DepthMode = Enum.HighlightDepthMode.Occluded
	flash.Enabled = false
	flash.Parent = model
	body:GetPropertyChangedSignal("Color"):Connect(function()
		flash.Enabled = body.Color == FLASH
	end)

	local animator = model.AnimationController.Animator
	local function load(name, priority)
		local track = animator:LoadAnimation(model.Animations[name])
		track.Priority = priority
		return track
	end
	-- first pose of GROUND SLAM, held still: a golem that neither walks nor attacks
	load("GROUND SLAM", Enum.AnimationPriority.Idle):Play(0, 1, 0)
	local walk = load("WALK", Enum.AnimationPriority.Movement)
	walk:Play(0, 0.001, 0)

	local parts = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(parts, part)
		end
	end
	local golem = {
		id = id,
		slower = look.slower,
		glow = look.glow,
		model = model,
		parts = parts,
		hidden = false, -- too far behind the fog
		root = root,
		offset = offset,
		last = body.Position,
		speed = 0, -- how fast it moves on the screen
		walk = walk,
		rate = 0, -- speed of the WALK animation, 0 = stands
		stride = model:GetAttribute("PredkoscChodu") * scale * C.STRIDE, -- studs per second at rate 1
		scale = scale,
		poses = Poses.new(model, scale),
		clips = clips[look.model],
		scripted = nil, -- the attack without an uploaded animation that is going on, see startScripted
		attacks = {},
		attack = nil, -- the attack animation that is playing
		tempo = 1, -- and how fast
		number = nil, -- and which one of C.ATTACKS it is
		waiting = nil, -- { number, start }: an attack the server has already started, but this player sees enemies VIEW_DELAY later
	}
	walk:GetMarkerReachedSignal("Uderzenie"):Connect(function(where)
		if golem.rate > 0 then
			burst(golem, where, STEP_DUST)
		end
	end)
	for number, a in C.ATTACKS do
		if a.scripted then
			continue
		end
		local track = load(a.animation, Enum.AnimationPriority.Action)
		track:GetMarkerReachedSignal("Uderzenie"):Connect(function(where)
			burst(golem, where, if where == "piesci" then SLAM_DUST else LANDING_DUST)
		end)
		golem.attacks[number] = track
	end
	golems[body] = golem
	byId[id] = golem
end

local function endScripted(golem)
	local s = golem.scripted
	if s then
		golem.scripted = nil
		golem.poses:stop()
		if s.view then
			s.view:destroy()
		end
	end
end

folder.ChildAdded:Connect(add)
folder.ChildRemoved:Connect(function(body)
	local golem = golems[body]
	if golem then
		golems[body] = nil
		endScripted(golem)
		if byId[golem.id] == golem then
			byId[golem.id] = nil
		end
	end
end)
for _, body in folder:GetChildren() do
	add(body)
end

attackStarted.OnClientEvent:Connect(function(id, number, start, chosen, point, slam)
	local golem = byId[id]
	if not golem then
		return
	end
	if point then -- where the red circle has stopped, or the red circles before a slam
		local s = golem.scripted
		if s and s.start == start and s.view then
			if slam then
				s.view:mark(slam, point)
			else
				s.view.point = point
			end
		elseif golem.waiting and golem.waiting.start == start and not slam then
			golem.waiting.point = point
		end
		return
	end
	golem.waiting = { number = number, start = start, sent = start, chosen = chosen }
end)

local function setWalk(golem, rate)
	if (rate > 0) ~= (golem.rate > 0) then
		golem.walk:AdjustWeight(if rate > 0 then 1 else 0.001, FADE)
	elseif math.abs(rate - golem.rate) < 0.05 then
		return
	end
	golem.rate = rate
	golem.walk:AdjustSpeed(rate)
end

local function stopAttack(golem)
	if golem.attack then
		golem.attack:Stop(FADE)
		golem.attack = nil
	end
end

-- the server carries a leaping golem along the ground and the animation lifts it only a little, so the view adds an arc
local function arcHeight(golem)
	local a = golem.attack and C.ATTACKS[golem.number]
	if not (a and a.arc) then
		return 0
	end
	local u = (golem.attack.TimePosition / golem.slower - a.takeoff) / (a.landing - a.takeoff)
	return if u > 0 and u < 1 then a.arc * 4 * u * (1 - u) else 0
end

-- which fists hit the ground in a scripted attack, and when: { second, limb, strength }
local function slams(a)
	local list = {}
	for _, w in a.waves or a.volleys or a.slams or {} do
		table.insert(list, { w.at, if w.side > 0 then "piescP" elseif w.side < 0 then "piescL" else "piesci", SLAM_DUST })
	end
	if a.follow then
		table.insert(list, { 0.7, "piesci", LANDING_DUST }) -- digs the fists in
		table.insert(list, { 1.66, "piesci", SLAM_DUST }) -- tears the rock out
	end
	return list
end

local function startScripted(golem, a, waiting, late)
	local clip = golem.clips[a.animation]
	golem.scripted = {
		a = a,
		clip = clip,
		start = waiting.sent,
		stretch = golem.slower / C.ATTACK_SPEED,
		time = late, -- seconds in the poses
		drawn = late, -- the same, of the pose that is on the screen
		slams = slams(a),
		view = if a.waves
			then Waves.new(effects, a, golem)
			elseif a.follow then Boulder.new(effects, a, waiting.chosen, golem.root.Impact_piescP)
			else Spikes.new(effects, a),
	}
	if waiting.point then
		golem.scripted.view.point = waiting.point
	end
end

local function updateScripted(golem, dt)
	local s = golem.scripted
	s.time += dt / s.stretch
	local ground = golem.root.CFrame * CFrame.new(0, -C.ROOT_HEIGHT * golem.scale, 0)
	while s.slams[1] and s.drawn >= s.slams[1][1] do
		local slam = table.remove(s.slams, 1)
		if s.drawn - slam[1] < 0.3 then
			burst(golem, slam[2], slam[3])
		end
	end
	if s.a.follow then
		s.view:update(dt, s.time, ground * golem.poses:grip(s.clip, s.drawn))
	else
		s.view:update(dt, s.time, s.stretch, ground)
	end
	if s.time >= s.clip.length and not s.view:busy() then
		endScripted(golem)
	end
end

-- the Animator writes its poses between PreAnimation and PreSimulation, so this comes after it
RunService.PreSimulation:Connect(function()
	for _, golem in golems do
		local s = golem.scripted
		if s and not golem.hidden then
			s.drawn = math.min(s.time, s.clip.length)
			-- FADE is in seconds and the time of the poses is stretched
			local fade = FADE / s.stretch
			golem.poses:apply(s.clip, s.drawn, math.clamp(math.min(s.drawn, s.clip.length - s.drawn) / fade, 0, 1))
		end
	end
end)

local function startAttack(golem, waiting, late)
	stopAttack(golem)
	endScripted(golem)
	local number = waiting.number
	if C.ATTACKS[number].scripted then
		startScripted(golem, C.ATTACKS[number], waiting, late / golem.slower)
		return
	end
	local track = golem.attacks[number]
	if track.Length > 0 and late >= track.Length then
		return
	end
	track:Play(FADE, 1, C.ATTACK_SPEED)
	if late > 0.05 then
		track.TimePosition = late
	end
	golem.attack, golem.number, golem.tempo = track, number, C.ATTACK_SPEED
end

local wasPaused = false
RunService.PreRender:Connect(function(dt)
	local paused = workspace:GetAttribute("MobyPauza") == true
	local seen = workspace:GetServerTimeNow() - C.VIEW_DELAY -- the moment of the server this player is looking at
	for body, golem in golems do
		local position = body.Position
		local hidden = body.LocalTransparencyModifier == 1
		if hidden ~= golem.hidden then
			golem.hidden = hidden
			for _, part in golem.parts do
				part.LocalTransparencyModifier = if hidden then 1 else 0
			end
			golem.last = position -- it comes back where it is now: that jump is not walking
		end
		if not hidden then
			golem.root.CFrame = body.CFrame * golem.offset + Vector3.new(0, arcHeight(golem), 0)
		end
		local way = ((position - golem.last) * Vector3.new(1, 0, 1)).Magnitude
		if body:GetAttribute("Wychodzi") then
			way = 0 -- still coming out of the ground (MobyWidok): the shake to the sides is not walking
		end
		golem.last = position

		local attack, waiting = golem.attack, golem.waiting
		if paused ~= wasPaused then
			golem.walk:AdjustSpeed(if paused then 0 else golem.rate)
			if attack then
				attack:AdjustSpeed(if paused then 0 else golem.tempo)
			end
		end
		if paused then
			if waiting then
				waiting.start += dt -- the server does not count this time either
			end
			continue
		end

		if attack and attack.Length > 0 and (not attack.IsPlaying or attack.TimePosition >= attack.Length - FADE) then
			stopAttack(golem)
		end
		if waiting and seen >= waiting.start then
			golem.waiting = nil
			startAttack(golem, waiting, (seen - waiting.start) * C.ATTACK_SPEED)
		end
		if golem.scripted then
			updateScripted(golem, dt)
		end
		golem.speed += (way / dt - golem.speed) * math.min(1, dt * 6)
		setWalk(golem, if golem.attack or golem.scripted or golem.speed < 0.5 then 0 else golem.speed / golem.stride)
	end
	wasPaused = paused
end)
