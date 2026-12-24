--!strict
-- StarterPlayerScripts.Movement: movement modelled on Megabonk: slide (Ctrl or C, B on a gamepad, SLIDE button on touch
-- screens), bunny hop on timing, speed from steering in the air, extra jumps.
-- The rules are in ReplicatedStorage.MovementModel, the numbers in ReplicatedStorage.MovementConfig.
-- The Humanoid still does the walking: every frame it gets our direction and speed (WalkSpeed, only on this client).
-- From the server (SSS.Ataki), player attributes: MoveSpeed, ExtraJumps, Choosing (card or chest window open).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local C = require(RS:WaitForChild("MovementConfig")) :: any
local Model = require(RS:WaitForChild("MovementModel")) :: any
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

-- move: Y is forward; yaw: which way forward is
local function steering(move: Vector2, yaw: number): Vector3
	if move.Magnitude < 0.05 then
		return Vector3.zero
	end
	if move.Magnitude > 1 then
		move = move.Unit
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		-- two keys at once are faster than one
		move *= math.min(move.Magnitude / math.max(math.abs(move.X), math.abs(move.Y)), C.DIAGONAL)
	end
	return CFrame.Angles(0, yaw, 0):VectorToWorldSpace(Vector3.new(move.X, 0, -move.Y))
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

---------------------------------------------------------------- one character
local JUMPING = Enum.HumanoidStateType.Jumping
local OWN_STATES = { -- in other states (climbing, sitting, swimming) the Humanoid works as usual
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
	[Enum.HumanoidStateType.Landed] = true,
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
	if not foundHumanoid or not foundRoot or player.Character ~= character then
		return
	end
	local humanoid = foundHumanoid :: Humanoid
	local root = foundRoot :: BasePart

	local model = Model.new()
	local isR6 = humanoid.RigType == Enum.HumanoidRigType.R6
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { character }
	ray.RespectCanCollide = true

	humanoid.UseJumpPower = false
	humanoid.JumpHeight = C.JUMP_HEIGHT
	for _, state in { Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll } do
		humanoid:SetStateEnabled(state, false) -- no tripping over things at high speed
	end

	local jumpedAt, leftGroundAt, landedAt = -1, -1, -1
	local groundNormal = Vector3.yAxis
	local jumpHeld = false
	local pressedAt = -1 -- a jump press still waiting for the ground, -1 = none
	local missedAt = -math.huge -- the last press that came to nothing
	local mashed = false -- the waiting press came right after a missed one
	local forward = cameraYaw() -- what the keys mean now; in a flight and in a slide it stays, whatever the camera does
	local lastMove = Vector2.zero
	local extraUsed = 0
	local blockedFor = 0
	local fallSpeed = 0 -- just before landing; the Humanoid stops the fall on its own

	local fullHip: number? = nil -- normal HipHeight, set during a slide
	local pose: AnimationTrack? = nil
	local function setSlidePose(on: boolean)
		if on == (fullHip ~= nil) then
			return
		end
		if on then
			fullHip = humanoid.HipHeight
			if isR6 then
				return
			end
			humanoid.HipHeight = math.max(humanoid.HipHeight - C.SLIDE_LOWER, 0.3)
			if not pose then
				-- the avatar's own sitting animation, until there is a slide animation
				local animate = character:FindFirstChild("Animate")
				local sit = animate and animate:FindFirstChild("sit")
				local animation = sit and sit:FindFirstChildOfClass("Animation")
				local animator = humanoid:FindFirstChildOfClass("Animator")
				if animation and animator then
					local track = animator:LoadAnimation(animation)
					track.Priority = Enum.AnimationPriority.Action
					track.Looped = true
					pose = track
				end
			end
			if pose then
				pose:Play(0.1)
			end
		else
			humanoid.HipHeight = fullHip :: number
			fullHip = nil
			if pose then
				pose:Stop(0.15)
			end
		end
	end

	local normalFov = 70
	local function setFov(extra: number, dt: number)
		local camera = workspace.CurrentCamera
		if camera then
			camera.FieldOfView += (normalFov + extra - camera.FieldOfView) * math.min(dt * 6, 1)
		end
	end

	-- a jump starts now
	local function jumped(extra: boolean)
		jumpedAt = os.clock()
		if extra then
			extraUsed += 1
			puff(root.Position - Vector3.new(0, root.Size.Y / 2 + humanoid.HipHeight, 0))
		else
			extraUsed = 0
			local runSpeed = player:GetAttribute("MoveSpeed") or 16
			Model.jumped(model, runSpeed, groundNormal, mashed, slideAction:GetState() == true)
		end
		pressedAt, mashed = -1, false
	end
	local connection = humanoid.StateChanged:Connect(function(_, new)
		if new == JUMPING and os.clock() - jumpedAt > 0.1 then -- otherwise it is the one we have just started
			jumped(false)
		end
	end)
	-- at once, also just after landing and in the air, where the Humanoid does not take Jump
	local function jumpNow(extra: boolean)
		jumped(extra)
		local velocity = root.AssemblyLinearVelocity
		local again = humanoid:GetState() == JUMPING -- the last jump has only just started: there is no state to change
		root.AssemblyLinearVelocity = Vector3.new(velocity.X, if again then Model.TAKE_OFF else 0, velocity.Z)
		if not again then
			humanoid:ChangeState(JUMPING)
		end
	end

	RunService:BindToRenderStep("PlayerMovement", Enum.RenderPriority.Input.Value + 1, function(dt)
		-- Roblox's control script has just set Jump: true for as long as the key is held
		local pressed = humanoid.Jump and not jumpHeld
		jumpHeld = humanoid.Jump
		if humanoid.Health <= 0 or humanoid.PlatformStand then -- PlatformStand: noclip of the admin panel
			setSlidePose(false)
			model = Model.new()
			return
		end
		local now = os.clock()
		local runSpeed: number = player:GetAttribute("MoveSpeed") or 16

		if player:GetAttribute("Choosing") then
			-- cards or the chest window: stand still, the speed comes back afterwards
			setSlidePose(false)
			humanoid.WalkSpeed = 0
			humanoid.Jump = false
			pressedAt = -1
			return
		end
		local action = findMoveAction()
		if not action or not OWN_STATES[humanoid:GetState()] then -- no action: plain walking still works
			setSlidePose(false)
			humanoid.WalkSpeed = runSpeed
			model = Model.new()
			pressedAt = -1
			return
		end

		-- ground
		local velocity = root.AssemblyLinearVelocity
		local standing = root.Size.Y / 2 + humanoid.HipHeight + (if isR6 then 2 else 0)
		local hit = workspace:Raycast(root.Position, Vector3.new(0, -(standing + math.max(6, fallSpeed * 0.25)), 0), ray)
		local gap = if hit then hit.Distance - standing else math.huge
		local grounded = false
		if now - jumpedAt > 0.2 then
			-- the second part keeps the player on the ground when a ramp falls away under fast feet
			grounded = humanoid.FloorMaterial ~= Enum.Material.Air or (model.grounded and gap < 1.5)
		end
		local landsIn = math.huge -- seconds
		if grounded then
			if not model.grounded then
				landedAt = now
			end
			extraUsed = 0
			leftGroundAt = now
			groundNormal = if hit then hit.Normal else Vector3.yAxis
		else
			fallSpeed = -velocity.Y
			if hit and hit.Normal.Y > 0.1 then
				landsIn = gap / math.max(-velocity:Dot(hit.Normal) / hit.Normal.Y, 0.1)
			end
		end

		-- every jump needs its own press, holding the key does nothing
		local slack = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then C.HOP_TOUCH else 0
		local canJump = humanoid:GetStateEnabled(JUMPING)
		if pressed and canJump then
			if pressedAt >= 0 then
				missedAt = pressedAt
			end
			mashed = now - missedAt < C.MASH_TIME
			pressedAt = now
			if not grounded then
				if now - leftGroundAt < C.COYOTE_TIME and jumpedAt < leftGroundAt then
					jumpNow(false)
				elseif
					landsIn > C.HOP_BEFORE + slack
					and now - jumpedAt > 0.1
					and extraUsed < (player:GetAttribute("ExtraJumps") or 0)
				then
					jumpNow(true)
				end
			end
		end
		local hop = false
		if grounded and pressedAt >= 0 then
			hop = canJump and landedAt - pressedAt <= C.HOP_BEFORE + slack
			if not hop then
				missedAt, pressedAt = pressedAt, -1 -- too early
			end
		end
		humanoid.Jump = hop

		-- a wall stops us: take the real speed instead of pushing on
		local flat = Vector3.new(velocity.X, 0, velocity.Z)
		local speed = model.velocity.Magnitude
		if speed > 4 and flat:Dot(model.velocity.Unit) < speed * 0.4 then
			blockedFor += dt
			if blockedFor > 0.12 then
				model.velocity = if flat.Magnitude > speed then flat.Unit * speed else flat
				blockedFor = 0
			end
		else
			blockedFor = 0
		end

		-- Turning the camera alone never bends a flight or a slide. The keys mean "where I look" while running,
		-- when they change, and again at every landing, where the whole speed turns with them.
		local grace = C.HOP_AFTER + slack
		local look = cameraYaw()
		local move = action:GetState() :: Vector2
		local still = move.Magnitude < 0.05
		local changed = still ~= (lastMove.Magnitude < 0.05)
			or (not still and move.Unit:Dot(lastMove.Unit) < math.cos(math.rad(C.NEW_DIRECTION)))
		speed = model.velocity.Magnitude
		if changed then
			forward, lastMove = look, move
		elseif grounded and not model.grounded then
			local most = math.rad(C.LANDING_TURN)
			local turn = math.clamp((look - forward + math.pi) % (2 * math.pi) - math.pi, -most, most)
			forward += turn
			if not still then
				model.velocity = CFrame.Angles(0, turn, 0):VectorToWorldSpace(model.velocity)
			end
		elseif grounded and not model.sliding and (model.groundTime > grace or speed <= runSpeed * C.DIAGONAL + 0.1) then
			forward = look
		end

		Model.step(model, {
			wish = steering(move, forward),
			slide = slideAction:GetState() == true,
			grounded = grounded,
			normal = if grounded then groundNormal else Vector3.yAxis,
			fallSpeed = fallSpeed,
			runSpeed = runSpeed,
			grace = grace,
		}, dt)
		if hop then
			jumpNow(false)
		end

		local v: Vector3 = model.velocity
		speed = v.Magnitude
		humanoid.WalkSpeed = speed
		humanoid:Move(if speed > 0.1 then v.Unit else Vector3.zero)
		if grounded and not hop and speed > 4 and groundNormal.Y < 0.99 and groundNormal.Y > 0.5 then
			-- follow the ramp instead of flying off it, and come down to it when a slide lowers the body
			local along = -(groundNormal.X * v.X + groundNormal.Z * v.Z) / groundNormal.Y
			if along < 0 or model.sliding or speed > runSpeed * 1.05 then
				root.AssemblyLinearVelocity = Vector3.new(velocity.X, along - math.clamp(gap, 0, 1.5) * 10, velocity.Z)
			end
		end

		setSlidePose(model.sliding)
		local over = math.clamp((speed / runSpeed - C.DIAGONAL) / (C.FOV_FULL - C.DIAGONAL), 0, 1)
		setFov(over * C.FOV_EXTRA, dt)
	end)

	stop = function()
		stop = nil
		RunService:UnbindFromRenderStep("PlayerMovement")
		connection:Disconnect()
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
