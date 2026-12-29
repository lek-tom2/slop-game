--!strict
-- StarterPlayerScripts.BoneKings: draws the boss Bone King for this player. Only looks: who is hurt is decided by SSS.BoneKingBrain.
-- MobyWidok moves an invisible body for every king (workspace.Moby, attribute "Id" = enemy id). Here each body gets a copy of
-- RS.BoneKing, and RS.BoneKingMotion says how it stands. The server tells when an animation starts (BoneKingMoves), and players see
-- everything VIEW_DELAY later, like all enemies. Also here: red places before a blow, the wave of the slam, the spikes of BONE WAVE,
-- the earth over him when he goes under the ground (both in BoneKings.Spikes), dust and sounds.
-- When he dies, the body goes away at once and the model stays until he has fallen apart.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not game:IsLoaded() then
	game.Loaded:Wait()
end
local Config = require(RS:WaitForChild("BoneKingConfig")) :: any
local Motion = require(RS:WaitForChild("BoneKingMotion"))
local View = require(RS:WaitForChild("BoneKingView"))
local Sounds = require(RS:WaitForChild("BoneKingSounds"))
local Rising = require(RS:WaitForChild("MobyWychodzenie")) :: any
local Ground = require(script.Parent:WaitForChild("GolemView"):WaitForChild("Ground")) :: any
local MobCollision = require(RS:WaitForChild("MobCollision")) :: any
local Spikes = require(script:WaitForChild("Spikes")) :: any
local pattern = RS:WaitForChild("BoneKing") :: Model
local moves = RS:WaitForChild("BoneKingMoves") :: RemoteEvent
local bodies = workspace:WaitForChild("Moby")
local C = Config.FIGHT

local BLEND = 0.35 -- seconds from one animation to the next
local FLASH = Color3.new(1, 1, 1) -- MobyWidok gives a body this color for a moment when it is hit
local FAR = 120 -- studs from the camera: farther he is drawn every second frame and makes no dust
local GONE = 1.2 -- seconds in which the bones sink into the ground after the animation Death
local WAVE = 0.35 -- seconds of the wave of the slam

local folder = Instance.new("Folder")
folder.Name = "BoneKings"
folder.Parent = workspace
Spikes.load(folder)

type Move = { clip: string, start: number, rate: number, place: Vector3? }
type King = {
	id: number, body: BasePart, view: any, model: Model, scale: number, flash: Highlight,
	hidden: boolean, dead: boolean, ground: CFrame, last: Vector3, speed: number,
	clip: string, start: number, rate: number, told: boolean, -- what he does now; told = the server said so
	from: Motion.Params?, params: Motion.Params?, since: number, -- the pose before, and how long he has been changing it
	seen: number, -- second of the animation drawn last
	place: Vector3?, -- where he jumps out of the ground
	under: boolean, clod: Vector3?, -- under the ground; the last piece of earth he has pushed up
	waiting: { Move }, red: any, wave: any, waveAge: number,
}
local kings: { [BasePart]: King } = {}
local byId: { [number]: King } = {}
local dying: { King } = {}

---------------------------------------------------------------- dust
local cloud = Ground.point("KingDust")
cloud.Parent = folder
local dust: ParticleEmitter? = nil
if Rising.pyl then
	local one = Rising.pyl:Clone() :: ParticleEmitter
	local size = {}
	for _, key in one.Size.Keypoints do
		table.insert(size, NumberSequenceKeypoint.new(key.Time, key.Value * 2.5, key.Envelope * 2.5))
	end
	one.Size = NumberSequence.new(size)
	one.Speed = NumberRange.new(one.Speed.Min * 1.6, one.Speed.Max * 1.6)
	local place = Instance.new("Attachment")
	one.Parent, place.Parent = place, cloud
	dust = one
end

-- on a circle around a place in front of him, in studs of the model
local function puff(king: King, side: number, ahead: number, radius: number, count: number)
	local place = dust and dust.Parent :: Attachment
	if not dust or not place or (king.ground.Position - workspace.CurrentCamera.CFrame.Position).Magnitude > FAR then
		return
	end
	for _ = 1, count do
		local angle, far = math.random() * 2 * math.pi, radius * (0.6 + 0.4 * math.random())
		place.WorldPosition = king.ground * (Vector3.new(side + math.cos(angle) * far, 0.3, -ahead + math.sin(angle) * far) * king.scale)
		dust:Emit(1)
	end
end

local SLAM: any, DIVE: any = nil, nil
local ATTACK: { [string]: any } = {}
for _, a in C.ATTACKS do
	ATTACK[a.clip] = a
	if a.clip == "Slam" then
		SLAM = a
	elseif a.dive then
		DIVE = a
	end
end
-- { second of the animation, side, ahead, radius, how many }
local PUFFS: { [string]: { { number } } } = {
	Emerge = { { 0.5, -10, 6, 3, 5 }, { 1.25, -10, 7, 4, 4 }, { 1.8, 0, 0, 10, 8 }, { 2.6, 0, 0, 11, 8 }, { 3.2, 0, 0, 11, 5 } },
	Slam = { { 1.5, SLAM.side, SLAM.forward, 6, 10 } },
	Death = { { 2, 0, 3, 9, 8 } },
	Wave = { { 1.5, 3, 23, 4, 8 } },
	Dive = { { 0.75, 0, 0, 10, 8 }, { 1.05, 0, 0, 10, 8 }, { 2.82, 0, 0, 9, 10 }, { 2.95, 0, 0, 13, 12 }, { 3.48, -10, 7, 4, 5 } },
	Spin = { { 0.95, 0, 0, 11, 6 }, { 1.4, 0, 0, 12, 6 }, { 1.9, 0, 0, 12, 6 }, { 2.4, 0, 0, 12, 6 }, { 2.9, 0, 0, 12, 6 } },
}
local GRIP = 0.36 * Config.CRAWL_CYCLE -- when the hand grips the ground in every cycle of Crawl

---------------------------------------------------------------- red places and the wave
local function clearRed(king: King)
	if king.red then
		king.red.base:Destroy()
		king.red = nil
	end
end

-- the red strip of BONE WAVE, in pieces that lie on the ground; a piece goes away when the spikes have passed it
local PIECES = 6
local function drawStrip(king: King, a: any, t: number)
	local gone = math.clamp((t - a.hit) * a.speed / a.long, 0, 1)
	if t < a.show or gone >= 1 then
		clearRed(king)
		return
	end
	local wide, long = a.wide * king.scale, a.long * king.scale / PIECES
	local red = king.red
	if not red then
		local base = Instance.new("Folder")
		base.Name = "KingMark"
		red = { base = base, pieces = {} }
		local function height(far: number): Vector3
			local p = king.ground * Vector3.new(0, 0, -far)
			return Vector3.new(p.X, (Ground.at(p.X, p.Y + C.LEVEL, p.Z, 2 * C.LEVEL) or p.Y) + 0.3, p.Z)
		end
		local from = height(a.ahead * king.scale)
		for i = 1, PIECES do
			local to = height(a.ahead * king.scale + i * long)
			local point = Ground.point("KingMark")
			point.CFrame = CFrame.lookAt((from + to) / 2, to)
			point.Parent = base
			local length = (to - from).Magnitude
			local function box(x: number, w: number, transparency: number): BoxHandleAdornment
				local one = Instance.new("BoxHandleAdornment")
				one.Adornee, one.Color3, one.Transparency = point, Ground.RED, transparency
				one.Size, one.CFrame = Vector3.new(w, 0.15, length), CFrame.new(x, 0, 0)
				one.Parent = point
				return one
			end
			red.pieces[i] = { point = point, length = length, inside = box(0, wide, 0.6) }
			box(0, wide, 0.72)
			box(-wide / 2, 0.8, 0.1)
			box(wide / 2, 0.8, 0.1)
			from = to
		end
		base.Parent = folder
		king.red = red
	end
	local full = math.clamp((t - a.show) / (a.hit - a.show), 0, 1)
	for i, piece in red.pieces do
		if piece.point.Parent and gone * PIECES >= i then
			piece.point:Destroy()
		else
			local part = math.clamp(full * PIECES - i + 1, 0.001, 1)
			piece.inside.Size = Vector3.new(wide, 0.15, piece.length * part)
			piece.inside.CFrame = CFrame.new(0, 0, piece.length * (1 - part) / 2)
		end
	end
end

local function drawRed(king: King, a: any, t: number)
	if a and a.long then
		drawStrip(king, a, t)
		return
	elseif a and a.dive and not king.place then
		return -- the server has not said yet where he comes out
	end
	if not a or not a.show or t < a.show or t >= (a.stop or a.hit) then -- a spin stays red as long as it hurts
		clearRed(king)
		return
	end
	local red = king.red
	if not red then
		local base = Ground.point("KingMark")
		base.Parent = folder
		red = { base = base, all = Ground.ring(base, Ground.RED, 0.72), inside = Ground.ring(base, Ground.RED, 0.6), edge = Ground.ring(base, Ground.RED, 0.1) }
		king.red = red
	end
	local radius = a.radius * king.scale
	local place = if a.dive then king.place :: Vector3 else king.ground * (Vector3.new(a.side or 0, 0, -(a.forward or 0)) * king.scale)
	local y, up = Ground.at(place.X, place.Y + 8, place.Z, 24)
	red.base.CFrame = CFrame.new(place.X, (y or place.Y) + 0.35, place.Z) * CFrame.fromRotationBetweenVectors(Vector3.yAxis, up) * king.ground.Rotation
	local angle = math.min(a.angle or 360, 360)
	for _, ring in { red.all, red.inside, red.edge } do
		ring.Angle = angle
		-- the piece goes clockwise (seen from above) from the right hand side of the ring; its middle has to be in front of him
		ring.CFrame = CFrame.Angles(0, math.rad(90 + angle / 2), 0) * CFrame.Angles(math.pi / 2, 0, 0)
	end
	red.all.Radius = radius
	red.inside.Radius = math.max(0.1, radius * math.clamp((t - a.show) / (a.hit - a.show), 0, 1))
	red.edge.Radius, red.edge.InnerRadius = radius, radius - 0.8
end

local function endWave(king: King)
	if king.wave then
		king.wave.base:Destroy()
		king.wave = nil
	end
end

local function startWave(king: King, a: any)
	endWave(king)
	local base = Ground.point("KingWave")
	base.CFrame = CFrame.new(king.ground * (Vector3.new(a.side, 0.4, -a.forward) * king.scale))
	base.Parent = folder
	king.wave = { base = base, ring = Ground.ring(base, Color3.fromRGB(226, 208, 164), 0.25), reach = a.radius * king.scale }
	king.waveAge = 0
end

local function drawWave(king: King, dt: number)
	local wave = king.wave
	if not wave then
		return
	end
	king.waveAge += dt
	local u = king.waveAge / WAVE
	if u >= 1 then
		endWave(king)
		return
	end
	wave.ring.Radius = 3 + (wave.reach - 3) * u
	wave.ring.InnerRadius = math.max(0, wave.ring.Radius - 2.5 * (1 - u) - 0.3)
	wave.ring.Transparency = 0.25 + 0.7 * u
end

---------------------------------------------------------------- kings
local function change(king: King, clip: string, start: number, rate: number, told: boolean)
	king.from = king.params
	king.clip, king.start, king.rate, king.told, king.since, king.seen = clip, start, rate, told, 0, -1
	king.place, king.clod = nil, nil
	clearRed(king)
end

local function remove(king: King)
	clearRed(king)
	endWave(king)
	king.model:Destroy()
end

local function add(thing: Instance)
	local body = thing :: BasePart
	if body.Name ~= "BoneKing" or kings[body] then
		return
	end
	local id: number, scale: number = body:GetAttribute("Id") or 0, body:GetAttribute("Scale") or 1
	local model = pattern:Clone()
	local view = View.new(model, scale)
	if not view then
		warn("BoneKings: a piece of ReplicatedStorage.BoneKing is missing (budowanie/BoneKing.build.luau)")
		return
	end
	local flash = Instance.new("Highlight")
	flash.FillColor, flash.FillTransparency, flash.OutlineTransparency = FLASH, 0.3, 1
	flash.DepthMode, flash.Enabled = Enum.HighlightDepthMode.Occluded, false
	flash.Parent = model
	model.Parent = folder
	local emerging = body:GetAttribute("EmergeFrom")
	local king: King = {
		id = id, body = body, view = view, model = model, scale = scale, flash = flash,
		hidden = false, dead = false, ground = body.CFrame, last = body.Position, speed = 0,
		clip = if emerging then "Emerge" else "Idle", start = emerging or workspace:GetServerTimeNow(), rate = 1, told = emerging ~= nil,
		from = nil, params = nil, since = BLEND, seen = -1,
		waiting = {}, red = nil, wave = nil, waveAge = 0,
		place = nil, under = false, clod = nil,
	}
	body:GetPropertyChangedSignal("Color"):Connect(function()
		flash.Enabled = body.Color == FLASH
		if flash.Enabled then
			Sounds.play("Hit", view.parts[1])
		end
	end)
	local before = byId[id] -- the same king with a new body (a new size from the BALANCE panel): he goes on with what he did
	if before and not emerging and not before.dead then
		king.clip, king.start, king.rate, king.told, king.waiting = before.clip, before.start, before.rate, before.told, before.waiting
		king.place = before.place
	end
	kings[body], byId[id] = king, king
end

bodies.ChildAdded:Connect(add)
bodies.ChildRemoved:Connect(function(thing)
	local king = kings[thing :: BasePart]
	if not king then
		return
	end
	kings[king.body] = nil
	if king.dead then
		table.insert(dying, king)
	else
		remove(king)
		if byId[king.id] == king then
			task.defer(function() -- a new body with the same id may come in this moment
				if byId[king.id] == king then
					byId[king.id] = nil
				end
			end)
		end
	end
end)
for _, body in bodies:GetChildren() do
	add(body)
end

moves.OnClientEvent:Connect(function(id: number, clip: string, start: number, rate: number, place: Vector3?)
	local king = byId[id]
	if not king or king.dead then
		return
	end
	if clip == "Death" then -- now, because the body goes away now
		king.dead = true
		byId[id] = nil
		king.flash.Enabled = false
		Sounds.play("Death", king.view.parts[1])
		change(king, clip, workspace:GetServerTimeNow() - C.VIEW_DELAY, 1, true)
	else
		table.insert(king.waiting, { clip = clip, start = start, rate = rate, place = place })
	end
end)

local function passed(king: King, t: number, moment: number): boolean
	return king.seen < moment and t >= moment and t - moment < 0.4
end

local function draw(king: King, now: number, dt: number)
	local t = math.max(0, (now - king.start) * king.rate)
	king.since += dt
	local pose, o = Motion.pose(king.clip, t, king.from, math.min(1, king.since / BLEND))
	king.params = o
	king.view:show(if king.under then king.ground * CFrame.new(0, -40 * king.scale, 0) else king.ground, pose, o) -- deeper than any valley
	drawRed(king, ATTACK[king.clip], t)
	for _, p in PUFFS[king.clip] or {} do
		if passed(king, t, p[1]) then
			puff(king, p[2], p[3], p[4], p[5])
		end
	end
	if king.clip == "Wave" then
		local a = ATTACK.Wave
		Spikes.wave(king.ground, king.scale, a, math.max(0, king.seen - a.hit) * a.speed, (t - a.hit) * a.speed)
	elseif king.clip == "Dive" then
		if king.under then
			king.clod = Spikes.trail(king.ground.Position, king.clod, king.scale)
		end
		if passed(king, t, DIVE.hit - 0.1) then
			Spikes.burst(king.ground.Position, 9 * king.scale)
			Sounds.play("DiveOut", king.view.parts[1])
		end
	end
	if king.clip == "Slam" and passed(king, t, SLAM.hit) then
		startWave(king, SLAM)
	elseif king.clip == "Crawl" then
		local n = math.floor(t / Config.CRAWL_CYCLE)
		if passed(king, t, n * Config.CRAWL_CYCLE + GRIP) then
			puff(king, -9, 14, 2, 3)
			Sounds.play("Crawl", king.view.parts[1])
		end
	end
	local sound = Sounds.SOUNDS[king.clip]
	if sound and sound.at and passed(king, t, sound.at) then
		Sounds.play(king.clip, king.view.parts[1])
	elseif king.clip == "Spin" then
		for i = 0, Config.SPIN.turns - 1 do
			if passed(king, t, Config.SPIN.from + i * Config.SPIN.turn) then
				Sounds.play("Spin", king.view.parts[1])
			end
		end
	end
	king.seen = t
end

local frame = 0
RunService.PreRender:Connect(function(dt)
	frame += 1
	local paused = workspace:GetAttribute("MobyPauza") == true
	local now = workspace:GetServerTimeNow() - C.VIEW_DELAY -- the moment of the server this player is looking at
	local camera = workspace.CurrentCamera.CFrame.Position
	for body, king in kings do
		if paused then -- the server does not count this time either
			king.start += dt
			for _, move in king.waiting do
				move.start += dt
			end
			continue
		end
		if king.dead then
			continue -- the body goes away in a moment
		end
		local position = body.Position
		king.ground = body.CFrame * CFrame.new(0, -body.Size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0)
		king.speed += (((position - king.last) * Vector3.new(1, 0, 1)).Magnitude / dt - king.speed) * math.min(1, dt * 4)
		king.last = position
		while king.waiting[1] and now >= king.waiting[1].start do
			local move = table.remove(king.waiting, 1) :: Move
			if move.place then -- only more about the animation he does already
				king.place = if king.clip == move.clip then move.place else nil
			else
				change(king, move.clip, move.start, move.rate, true)
			end
		end
		if king.clip == "Emerge" and now - king.start >= C.EMERGE then
			change(king, "Idle", now, 1, true)
		elseif not king.told and king.speed > 1 ~= (king.clip == "Crawl") then
			change(king, if king.speed > 1 then "Crawl" else "Idle", now, 1, false) -- he was here before this player
		end
		local second = (now - king.start) * king.rate
		king.under = king.clip == "Dive" and second >= DIVE.dive and second < DIVE.arrive
		local mob = MobCollision.mobs[king.id]
		if mob then
			mob.under = king.clip == "Dive" and second >= DIVE.dive and second < DIVE.rise or nil -- the player can walk over him
		end
		local hidden = body.LocalTransparencyModifier == 1 -- too far behind the fog
		if hidden ~= king.hidden then
			king.hidden = hidden
			for _, part in king.view.parts do
				part.LocalTransparencyModifier = if hidden then 1 else 0
			end
			if hidden then
				clearRed(king)
				endWave(king)
				if king.view.light then
					king.view.light.Enabled = false
				end
			end
		end
		if not hidden then
			drawWave(king, dt)
			if (position - camera).Magnitude < FAR then
				draw(king, now, dt)
			elseif (frame + king.id) % 2 == 0 then
				draw(king, now, 2 * dt)
			end
		end
	end
	if not paused then
		Spikes.update(dt)
	end
	for i = #dying, 1, -1 do
		local king = dying[i]
		if paused then
			king.start += dt
			continue
		end
		local after = now - king.start - Motion.length("Death")
		if after >= GONE or king.hidden then
			remove(king)
			table.remove(dying, i)
			continue
		end
		local place = king.ground
		if after > 0 then
			king.ground = place * CFrame.new(0, -7 * king.scale * (after / GONE) ^ 2, 0)
		end
		drawWave(king, dt)
		draw(king, now, dt)
		king.ground = place
	end
end)
