--!strict
-- StarterPlayerScripts.Movement: movement like in Megabonk: slide (Ctrl or C, B on a gamepad, SLIDE button on touch
-- screens), bunny hop on timing, speed from turning the camera in the air, extra jumps.
-- The rules are in ReplicatedStorage.MovementModel, the numbers in ReplicatedStorage.MovementConfig.
-- The velocity of the body is ours, written every frame before the physics. The Humanoid is told the same speed and
-- direction, so it corrects nothing and only keeps the standing height, the states, animations and sounds.
-- Enemies are solid for the player: the rules are in ReplicatedStorage.MobCollision.
-- From the server (SSS.Ataki), player attributes: MoveSpeed, ExtraJumps, Choosing (card or chest window open).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local C = require(RS:WaitForChild("MovementConfig")) :: any
local Model = require(RS:WaitForChild("MovementModel")) :: any
local MobCollision = require(RS:WaitForChild("MobCollision")) :: any
local Piksele = require(RS:WaitForChild("Piksele")) :: any

-- longer jumps, only for this client's own character: the server and the mobs keep the normal gravity
workspace.Gravity = Model.GRAVITY

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Roblox's own move action (keyboard, stick, touch thumbstick). With the Input Action System the default scripts are in
-- StarterPlayer.PlayerModule and have no GetControls() any more.
local moveAction: InputAction? = nil
local function findMoveAction(): InputAction?
	if not moveAction then
		local found: Instance? = StarterPlayer
		for _, name in { "PlayerModule", "InputContexts", "CharacterContext", "MoveAction" } do
			found = found and found:FindFirstChild(name)
		end
		moveAction = found :: InputAction?
	end
	return moveAction
end

-- to the right and forward, each -1 to 1; two keys count in full (W+D = 1, 1) and a stick works the same
local function readKeys(action: InputAction): Vector2
	local move = action:GetState() :: Vector2
	local most = math.max(math.abs(move.X), math.abs(move.Y))
	return if most < 0.05 then Vector2.zero else move * (math.min(move.Magnitude, 1) / most)
end

---------------------------------------------------------------- input
local gui = Instance.new("ScreenGui")
gui.Name = "SlideButton"
gui.ResetOnSpawn = false
gui.DisplayOrder = -1 -- under the game windows
gui.Parent = playerGui

local button = Instance.new("TextButton")
button.AnchorPoint = Vector2.new(1, 0)
button.BorderSizePixel = 0
button.BackgroundColor3 = Piksele.PANEL
button.BackgroundTransparency = 0.35
button.FontFace = Piksele.CZCIONKA
button.TextSize = 16
button.TextColor3 = Color3.new(1, 1, 1)
button.Text = "SLIDE"
button.Parent = gui

-- left of Roblox's jump button, which has two sizes
local function layoutButton()
	local size = gui.AbsoluteSize
	local small = math.min(size.X, size.Y) <= 500
	button.Size = if small then UDim2.fromOffset(70, 70) else UDim2.fromOffset(110, 110)
	button.Position = if small then UDim2.new(1, -107, 1, -90) else UDim2.new(1, -186, 1, -205)
	button.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutButton)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layoutButton)
layoutButton()

local context = Instance.new("InputContext")
context.Name = "Movement"
local slideAction = Instance.new("InputAction")
slideAction.Name = "Slide"
slideAction.Type = Enum.InputActionType.Bool
for _, key in { Enum.KeyCode.LeftControl, Enum.KeyCode.C, Enum.KeyCode.ButtonB } do
	local binding = Instance.new("InputBinding")
	binding.KeyCode = key
	binding.Parent = slideAction
end
local touchBinding = Instance.new("InputBinding")
touchBinding.UIButton = button
touchBinding.Parent = slideAction
slideAction.Parent = context
context.Parent = RS

local function cameraYaw(): number
	local camera = workspace.CurrentCamera
	if not camera then
		return 0
	end
	local _, yaw = camera.CFrame:ToOrientation()
	return yaw
end

---------------------------------------------------------------- look
-- small cubes under the feet when an extra jump is used (only this player sees them)
local function puff(position: Vector3)
	for n = 1, 8 do
		local cube = Instance.new("Part")
		cube.Anchored = true
		cube.CanCollide = false
		cube.CanQuery = false
		cube.CanTouch = false
		cube.CastShadow = false
		cube.Material = Enum.Material.SmoothPlastic
		cube.Color = Color3.fromRGB(235, 240, 250)
		cube.Size = Vector3.one * 0.6
		cube.Position = position
		cube.Parent = workspace
		local angle = n / 8 * math.pi * 2
		local tween = TweenService:Create(cube, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = position + Vector3.new(math.cos(angle) * 3, -0.5, math.sin(angle) * 3),
			Size = Vector3.one * 0.15,
			Transparency = 1,
		})
		tween.Completed:Once(function()
			cube:Destroy()
		end)
		tween:Play()
	end
end

-- enemies have no physics: when he is above the head of one, this part is there for him to stand on (only for this player)
local headPart = Instance.new("Part")
headPart.Name = "MobHead"
headPart.Anchored = true
headPart.CanTouch = false
headPart.CastShadow = false
headPart.Transparency = 1
headPart.Size = Vector3.new(4, 1, 4)

-- a hit of an enemy pushes him away: the server (SSS.Moby) tells from which point
local hitFrom: Vector3? = nil -- waits for the next frame
task.spawn(function()
	local event = RS:WaitForChild("Knockback") :: RemoteEvent
	event.OnClientEvent:Connect(function(from: Vector3)
		hitFrom = from
	end)
end)

---------------------------------------------------------------- one character
local MIN_NORMAL = math.cos(math.rad(C.MAX_SLOPE))
local STICK = 1.5 -- studs: the feet follow the ground when it falls away by less than this
local FOLLOW = 15 -- per second: how fast the feet come back to the ground then
local LEAN = 15 -- per second: how fast the sliding body leans with the slope
local SLIPPERY = PhysicalProperties.new(0.7, 0, 0, 100, 100) -- otherwise the body sticks to walls in the air
local JUMPING = Enum.HumanoidStateType.Jumping
local RUNNING = Enum.HumanoidStateType.Running
local LANDED = Enum.HumanoidStateType.Landed
local OWN_STATES = { -- in other states (sitting, swimming) the Humanoid works as usual
	[RUNNING] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
	[LANDED] = true,
	[Enum.HumanoidStateType.Freefall] = true,
	[JUMPING] = true,
}

local stop: (() -> ())? = nil

local function start(character: Model)
	if stop then
		stop()
	end
	local foundHumanoid = character:WaitForChild("Humanoid", 10)
	local foundRoot = character:WaitForChild("HumanoidRootPart", 10)
	local animator = foundHumanoid and foundHumanoid:WaitForChild("Animator", 10) :: Animator?
	if not foundHumanoid or not foundRoot or player.Character ~= character or stop then
		return
	end
	local humanoid = foundHumanoid :: Humanoid
	local root = foundRoot :: BasePart
	local isR6 = humanoid.RigType == Enum.HumanoidRigType.R6

	humanoid.UseJumpPower = false
	humanoid.JumpHeight = 0.01 -- the speed upwards is ours, but with 0 Roblox hides the jump button on phones
	humanoid.AutoJumpEnabled = false -- also on phones every jump is a press
	humanoid.MaxSlopeAngle = C.MAX_SLOPE
	for _, state in { "FallingDown", "Ragdoll", "Climbing" } do
		humanoid:SetStateEnabled((Enum.HumanoidStateType :: any)[state], false)
	end
	local function makeSlippery(part: Instance)
		if part:IsA("BasePart") then
			part.CustomPhysicalProperties = SLIPPERY
		end
	end
	for _, part in character:GetDescendants() do
		makeSlippery(part)
	end
	local partAdded = character.DescendantAdded:Connect(makeSlippery)

	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { character }
	ray.RespectCanCollide = true

	local model = Model.new()
	local wrote = Vector3.zero -- the velocity the body got in the last frame
	local pushed = Vector3.zero -- the part of it that came from hits and golems
	local knockWay, knockedAt = Vector3.zero, -1
	local onHead = false -- stands on an enemy
	local lastPosition = root.Position
	local clock = 0 -- seconds, stops while a window is open
	local frozen: Vector3? = nil -- the velocity kept while a window is open
	local jumpedAt, leftGroundAt, landedAt = -1, -1, -1
	local rising = false -- after a jump or the top of a ramp, as long as the body moves away from the ground
	local climb = 0 -- upwards speed along the ground
	local lastNormal = Vector3.yAxis -- of the ground
	local fallSpeed = 0 -- downwards
	local braked = false -- the body falls slower than fallSpeed, only as far as the ground
	local stuckFor = 0 -- seconds without ground and without moving
	local jumpHeld = false
	local pressedAt = -1 -- a jump press still waiting for the ground, -1 = none
	local missedAt = -math.huge -- the last press that came to nothing
	local mashed = false -- the waiting press came right after a missed one
	local extraUsed = 0
	local _, facing = root.CFrame:ToOrientation()

	local canLand = true
	local function allowLanding(on: boolean)
		if canLand ~= on then
			canLand = on
			humanoid:SetStateEnabled(LANDED, on)
		end
	end
	local function reset()
		model, wrote, pressedAt, rising = Model.new(), Vector3.zero, -1, false
		pushed, onHead, headPart.Parent = Vector3.zero, false, nil
		hitFrom, knockedAt = nil, -1
		MobCollision.clear()
		allowLanding(true)
	end

	local fullHip: number? = nil -- the standing height, only while he is low
	local pose: AnimationTrack? = nil
	if animator and not isR6 then
		local animation = Instance.new("Animation")
		animation.AnimationId = C.SLIDE_ANIMATION
		local track = animator:LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = true
		pose = track
	end
	local function setPose(on: boolean)
		if pose and on ~= pose.IsPlaying then
			if on then
				pose:Play(0) -- at once, no blending
			else
				pose:Stop(0)
			end
		end
	end
	-- in a slide the body leans with the slope (only this player sees it)
	local lowerTorso = character:FindFirstChild("LowerTorso")
	local hips = lowerTorso and lowerTorso:FindFirstChild("Root") :: any -- AnimationConstraint, or Motor6D on older rigs
	local lean = Vector3.yAxis -- the way up of the body
	local lying = false
	local leaning: RBXScriptConnection? = nil
	if hips and (hips:IsA("AnimationConstraint") or hips:IsA("Motor6D")) then
		leaning = RunService.PreSimulation:Connect(function(dt)
			local low = pose ~= nil and pose.IsPlaying
			local up = if low and model.grounded then lastNormal else Vector3.yAxis
			lean = if low ~= lying then up else lean:Lerp(up, 1 - math.exp(-LEAN * dt)).Unit -- lies down and stands up at once
			lying = low
			if lean.Y < 0.9999 then
				local turn = root.CFrame.Rotation
				local tilt = turn:Inverse() * CFrame.fromRotationBetweenVectors(Vector3.yAxis, lean) * turn
				local now = hips.Transform
				hips.Transform = CFrame.new(now.Position) * tilt * now.Rotation
			end
		end)
	end
	local function setLow(on: boolean)
		local before = humanoid.HipHeight
		if on and not fullHip and not isR6 then
			local height = humanoid.HipHeight
			fullHip = height
			humanoid.HipHeight = height * (1 - C.SLIDE_LOWER)
		elseif fullHip and not on then
			humanoid.HipHeight = fullHip
			fullHip = nil
		end
		if model.grounded and humanoid.HipHeight ~= before then -- the body goes down or up at once; in the air it stays
			root.CFrame += Vector3.yAxis * (humanoid.HipHeight - before)
		end
	end

	-- once per frame, after Roblox's control script and camera and before the physics; the Humanoid does not listen to
	-- Move() any later than this
	RunService:BindToRenderStep("PlayerMovement", Enum.RenderPriority.Character.Value + 1, function(realDt)
		local dt = math.min(realDt, 0.1)
		-- the control script has just set Jump: true for as long as the key is held
		local press = humanoid.Jump and not jumpHeld
		jumpHeld = humanoid.Jump

		-- cards or the chest window: everything stops, also in the middle of a jump, and goes on afterwards
		local free = humanoid.Health > 0 and not humanoid.PlatformStand -- PlatformStand: noclip of the admin panel
		local choosing = free and player:GetAttribute("Choosing")
		if choosing and not frozen then
			frozen = root.AssemblyLinearVelocity
			workspace.Gravity = 0
		elseif frozen and not choosing then
			workspace.Gravity = Model.GRAVITY
			root.AssemblyLinearVelocity = frozen
			frozen = nil
		end
		if choosing then
			root.AssemblyLinearVelocity = Vector3.zero
			humanoid.WalkSpeed = 0
			humanoid.Jump = false
			return
		end

		clock += dt
		local runSpeed: number = (player:GetAttribute("MoveSpeed") or 16) * C.RUN_SPEED
		local action = findMoveAction()
		local ours = free and action ~= nil and OWN_STATES[humanoid:GetState()] == true
		humanoid.AutoRotate = not ours -- ours: the body faces the pressed keys, not the flight
		if not ours then -- also without the move action plain walking works
			setPose(false)
			setLow(false)
			humanoid.WalkSpeed = runSpeed
			reset()
			return
		end
		humanoid.Jump = false -- the jumps are ours

		local real = root.AssemblyLinearVelocity
		if (root.Position - lastPosition).Magnitude > 20 + wrote.Magnitude * realDt * 2 then
			reset() -- moved by the server (rescue from below the map)
			real = Vector3.zero
		end
		lastPosition = root.Position

		-- ground
		local standing = root.Size.Y / 2 + humanoid.HipHeight + (if isR6 then 2 else 0)
		local stick = math.max(STICK, wrote.Magnitude * dt)
		-- the head of an enemy is ground too, but from the ground of the map he does not step up on it
		local feet = root.Position - Vector3.yAxis * standing
		local step = if not model.grounded then C.MOB_STEP.air elseif onHead then C.MOB_STEP.head else C.MOB_STEP.ground
		MobCollision.look(feet, wrote.Magnitude * dt)
		local head = MobCollision.head(feet, if rising or (model.grounded and not onHead) then 0 else step)
		if head then -- never so high that it touches the body: that would throw him up
			headPart.Position = Vector3.new(feet.X, math.min(head, feet.Y + 1) - headPart.Size.Y / 2, feet.Z)
		end
		headPart.Parent = if head then workspace else nil
		local down = Vector3.new(0, -(standing + stick * 2 + math.max(-real.Y, 0) * 0.25), 0)
		local hit = workspace:Raycast(root.Position, down, ray)
		local gap, normal, steep = math.huge, Vector3.yAxis, false -- gap: between the feet and the ground
		local wall: Vector3? = nil -- normal of a slope too steep to stand on, when the feet touch it
		if hit and hit.Normal.Y >= MIN_NORMAL then
			gap, normal = hit.Distance - standing, hit.Normal
		elseif hit then
			-- too steep to stand on, but there may be ground at its foot, or right at its top when he stands on the rim
			local away = Vector3.new(hit.Normal.X, 0, hit.Normal.Z).Unit * 1.5
			local foot = workspace:Raycast(root.Position + away, down, ray)
			local top = workspace:Raycast(root.Position - away, down, ray)
			steep = not (foot and foot.Normal.Y >= MIN_NORMAL)
				and not (top and top.Normal.Y >= MIN_NORMAL and math.abs(top.Distance - standing) < 0.5)
			wall = if steep and hit.Distance - standing < 0.2 then hit.Normal else nil
		end
		-- the body has the velocity we gave it, unless it hit something: then the real one counts. Not where the slope
		-- changes: there the Humanoid is wrong for a moment, it wants the speed of the old slope along the new one.
		local flat = Vector3.new(real.X, 0, real.Z)
		-- In a slide the body is low and lies on a steep ramp before the feet reach it. The ground that pushed it back in the
		-- last frame counts as a landing, with the velocity from before the hit.
		local touched = not model.grounded and gap < STICK and (real - wrote):Dot(normal) > 1
		if
			(flat - pushed - model.velocity).Magnitude > math.max(2, model.velocity.Magnitude * 0.05)
			and not (model.grounded and normal:Dot(lastNormal) < 0.999)
			and not touched
		then
			local own = flat
			if pushed ~= Vector3.zero then -- he keeps his own speed, without the part that goes into the wall
				local into = (model.velocity + pushed - flat).Unit
				own = model.velocity - into * math.max(model.velocity:Dot(into), 0)
			end
			model.velocity, climb = own, real.Y + (flat - own):Dot(normal) / normal.Y
		end
		lastNormal = normal
		if rising and real:Dot(normal) < 1 then
			rising = false
		elseif
			model.grounded
			and model.velocity.Magnitude > runSpeed * C.FLY_OFF
			and (model.velocity + Vector3.yAxis * climb):Dot(normal) > 3
		then
			rising = true -- the ground falls away
		end
		-- on an edge the ground under the middle of the body is deeper, but the Humanoid stands
		local onEdge = humanoid.FloorMaterial ~= Enum.Material.Air and real.Y > -2
		local grounded = not rising and not steep and (gap < 0.2 or touched or onEdge or (model.grounded and gap < stick))
		stuckFor = if grounded or real.Magnitude > 3 then 0 else stuckFor + dt
		grounded = grounded or stuckFor > 0.4 -- wedged between rocks: a jump must get him out
		onHead = grounded and hit ~= nil and hit.Instance == headPart
		-- The Humanoid lands too early, still above the ground, and changes the speed then. So close to the ground it may
		-- not, we tell it when. Only the edges, where the ground under the middle is deeper, are left to it.
		local edge = gap > 4
		if hit and not grounded and not edge then
			local under = workspace:Blockcast(root.CFrame, Vector3.new(root.Size.X, 0.1, root.Size.Z), down, ray)
			local slope = math.sqrt(1 - normal.Y ^ 2) / normal.Y
			edge = under ~= nil and under.Distance < hit.Distance - 0.5 - slope * root.Size.X / 2
		end
		allowLanding(grounded or (edge and not rising))
		local state = humanoid:GetState()
		if grounded and not model.grounded and state ~= RUNNING then
			humanoid:ChangeState(LANDED)
		elseif grounded and state == Enum.HumanoidStateType.Freefall then
			humanoid:ChangeState(RUNNING) -- it missed the ground, also at the start: it would keep the falling animation until a jump
		elseif rising and (state == RUNNING or state == LANDED) then
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall) -- otherwise the Humanoid holds him down
		end
		local landsIn = math.huge -- seconds
		if grounded then
			if not model.grounded then
				landedAt = clock
			end
			leftGroundAt = clock
			extraUsed = 0
		else
			if model.grounded then
				fallSpeed = -climb
			elseif braked then
				fallSpeed += Model.GRAVITY * dt
			elseif wall then -- the slope brakes the fall, but we go on falling
				fallSpeed = math.max(-real.Y, Model.GRAVITY * dt - wrote.Y)
			else
				fallSpeed = -real.Y
			end
			if gap < math.huge then
				local closing, g = fallSpeed + Model.rise(model, normal), Model.GRAVITY
				landsIn = (math.sqrt(closing ^ 2 + 2 * g * math.max(gap, 0)) - closing) / g
			end
		end

		-- every jump needs its own press, holding the key does nothing
		local slack = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then C.HOP_TOUCH else 0
		local canJump = humanoid:GetStateEnabled(JUMPING) -- off while the chest window uses the key
		local jump, extra = false, false
		if press and canJump then
			if pressedAt >= 0 then
				missedAt = pressedAt
			end
			mashed = clock - missedAt < C.MASH_TIME
			pressedAt = clock
			if not grounded then
				if clock - leftGroundAt < C.COYOTE_TIME and jumpedAt < leftGroundAt then
					jump = true
				elseif landsIn > C.HOP_BEFORE + slack and clock - jumpedAt > 0.1 then
					extra = extraUsed < (player:GetAttribute("ExtraJumps") or 0)
				end
			end
		end
		-- a short touch counts too: at high speed he is past the head of an enemy before the hop
		if pressedAt >= 0 and (grounded or (clock - leftGroundAt < C.COYOTE_TIME and jumpedAt < leftGroundAt)) then
			if landedAt - pressedAt > C.HOP_BEFORE + slack + dt then
				missedAt, pressedAt = pressedAt, -1 -- too early
			else
				jump = canJump and clock - landedAt >= C.HOP_CONTACT
			end
		end

		-- running, flight, slide
		local keys, yaw = readKeys(action :: InputAction), cameraYaw()
		local slideHeld = slideAction:GetState() == true
		Model.step(model, {
			keys = keys,
			yaw = yaw,
			slide = slideHeld,
			grounded = grounded,
			normal = normal,
			fallSpeed = if model.grounded then -climb else fallSpeed,
			runSpeed = runSpeed,
			freeTime = C.FREE_TIME + slack,
		}, dt)
		if hitFrom then
			local away = (root.Position - hitFrom) * Vector3.new(1, 0, 1)
			if away.Magnitude > 0.1 and clock - knockedAt >= C.KNOCK_PAUSE then
				knockWay, knockedAt = away.Unit, clock
			end
			hitFrom = nil
		end
		local knock = knockWay * (C.KNOCK_SPEED * math.max(1 - (clock - knockedAt + dt / 2) / C.KNOCK_TIME, 0))
		model.velocity, pushed = MobCollision.limit(model.velocity, knock, feet, step, C.MOB_PUSH * runSpeed, ray, dt)
		local pushedUp = -pushed:Dot(normal) / normal.Y -- along the ground

		local y, up = real.Y, 0 -- on an edge the Humanoid holds the height; up: how fast the ground lifts him
		climb, braked = 0, false
		if jump or extra then
			if jump then
				local rise = if grounded then Model.rise(model, normal) else math.max(-fallSpeed, 0)
				y = Model.jump(model, rise, runSpeed, mashed)
			else
				y = math.max(Model.TAKE_OFF, real.Y)
				extraUsed += 1
				puff(root.Position - Vector3.new(0, standing, 0))
			end
			jumpedAt, rising = clock, true
			pressedAt, mashed = -1, false
			if state ~= JUMPING then -- otherwise the last jump has only just started
				humanoid:ChangeState(JUMPING)
			end
		elseif not grounded then
			y = math.max(-fallSpeed, Model.rise(model, normal) + pushedUp - math.max(gap, 0) / dt) -- down to the ground, not into it
			braked = y > -fallSpeed
			if wall then -- down along it
				local into = math.min((model.velocity + Vector3.yAxis * y):Dot(wall), 0)
				model.velocity -= Vector3.new(wall.X, 0, wall.Z) * into
				y -= wall.Y * into
			end
		elseif gap < stick then
			-- along the ground, and down to it when a ramp falls away or a slide lowers the body
			climb = Model.rise(model, normal) -- without `pushedUp`, that would turn into his own speed
			up = climb + pushedUp
			y = up - math.max(gap, -STICK) * FOLLOW
		end

		local velocity = model.velocity + pushed
		wrote = Vector3.new(velocity.X, y, velocity.Z)
		root.AssemblyLinearVelocity = wrote
		humanoid.WalkSpeed = (velocity + Vector3.yAxis * up).Magnitude -- on a slope it is the speed along the slope
		humanoid:Move(if velocity.Magnitude > 0.1 then velocity.Unit else Vector3.zero)
		if keys ~= Vector2.zero then
			facing = yaw + math.atan2(-keys.X, keys.Y)
		end
		-- the Humanoid is too slow to lift him where a ramp begins at high speed
		local lift = if up > 0 and gap < 0 then math.min(-gap, up * dt) else 0
		root.CFrame = CFrame.new(root.Position + Vector3.yAxis * lift) * CFrame.Angles(0, facing, 0)
		root.AssemblyAngularVelocity = Vector3.zero
		local low = slideHeld and (model.sliding or not model.grounded)
		setPose(low)
		setLow(low)
	end)

	stop = function()
		stop = nil
		RunService:UnbindFromRenderStep("PlayerMovement")
		partAdded:Disconnect()
		if leaning then
			leaning:Disconnect()
		end
		reset()
		workspace.Gravity = Model.GRAVITY
	end
end

player.CharacterAdded:Connect(start)
player.CharacterRemoving:Connect(function()
	if stop then
		stop()
	end
end)
if player.Character then
	start(player.Character)
end
