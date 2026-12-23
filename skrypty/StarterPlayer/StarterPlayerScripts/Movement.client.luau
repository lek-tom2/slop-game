--!strict
-- StarterPlayerScripts.Movement: slide (Ctrl or C, B on a gamepad, SLIDE button on touch screens), bunny hop and
-- extra jumps. The rules are in ReplicatedStorage.MovementModel, the numbers in ReplicatedStorage.MovementConfig.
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

local function steering(action: InputAction): Vector3
	local move = action:GetState() :: Vector2 -- Y is forward
	local camera = workspace.CurrentCamera
	if not camera or move.Magnitude < 0.05 then
		return Vector3.zero
	end
	local _, yaw = camera.CFrame:ToOrientation()
	local wish = CFrame.Angles(0, yaw, 0):VectorToWorldSpace(Vector3.new(move.X, 0, -move.Y))
	return if wish.Magnitude > 1 then wish.Unit else wish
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

	local jumpedAt, leftGroundAt, bufferedAt = -1, -1, -1
	local jumpHeld = false
	local extraUsed = 0
	local inAir = false -- the jump that starts now is an extra one, not a hop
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

	local connection = humanoid.StateChanged:Connect(function(_, new)
		if new == JUMPING then
			jumpedAt = os.clock()
			if not inAir then
				extraUsed = 0
				Model.jumped(model, player:GetAttribute("MoveSpeed") or 16)
			end
			inAir = false
		end
	end)

	local function jump(extra: boolean)
		inAir = extra
		humanoid:ChangeState(JUMPING)
		if extra then
			extraUsed += 1
			puff(root.Position - Vector3.new(0, root.Size.Y / 2 + humanoid.HipHeight, 0))
		end
	end

	RunService:BindToRenderStep("PlayerMovement", Enum.RenderPriority.Input.Value + 1, function(dt)
		if humanoid.Health <= 0 or humanoid.PlatformStand then -- PlatformStand: noclip of the admin panel
			setSlidePose(false)
			model = Model.new()
			return
		end
		local now = os.clock()
		local runSpeed: number = player:GetAttribute("MoveSpeed") or 16
		local pressed = humanoid.Jump and not jumpHeld
		jumpHeld = humanoid.Jump

		if player:GetAttribute("Choosing") then
			-- cards or the chest window: stand still, the speed comes back afterwards
			setSlidePose(false)
			humanoid.WalkSpeed = 0
			bufferedAt = -1
			return
		end
		local action = findMoveAction()
		if not action or not OWN_STATES[humanoid:GetState()] then -- no action: plain walking still works
			setSlidePose(false)
			humanoid.WalkSpeed = runSpeed
			model = Model.new()
			return
		end

		-- ground
		local velocity = root.AssemblyLinearVelocity
		local standing = root.Size.Y / 2 + humanoid.HipHeight + (if isR6 then 2 else 0)
		local hit = workspace:Raycast(root.Position, Vector3.new(0, -(standing + 6), 0), ray)
		local gap = if hit then hit.Distance - standing else math.huge
		local grounded = false
		if now - jumpedAt > 0.2 then
			-- the second part keeps the player on the ground when a ramp falls away under fast feet
			grounded = humanoid.FloorMaterial ~= Enum.Material.Air or (model.grounded and gap < 1.5)
		end
		if grounded then
			extraUsed = 0
			leftGroundAt = now
		else
			fallSpeed = -velocity.Y
		end
		local normal = if grounded and hit then hit.Normal else Vector3.yAxis

		-- jumps in the air (the first jump is the Humanoid's own)
		local canJump = humanoid:GetStateEnabled(JUMPING)
		if pressed and not grounded and canJump then
			if now - leftGroundAt < C.COYOTE_TIME and jumpedAt < leftGroundAt then
				jump(false)
			elseif velocity.Y < 0 and gap < C.BUFFER_HEIGHT then
				bufferedAt = now
			elseif now - jumpedAt > 0.1 and extraUsed < (player:GetAttribute("ExtraJumps") or 0) then
				jump(true)
			end
		end
		if grounded and canJump and now - bufferedAt < C.JUMP_BUFFER then
			humanoid.Jump = true
			bufferedAt = -1
		end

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

		Model.step(model, {
			wish = steering(action),
			slide = slideAction:GetState() == true,
			grounded = grounded,
			normal = normal,
			fallSpeed = fallSpeed,
			runSpeed = runSpeed,
		}, dt)

		local v: Vector3 = model.velocity
		speed = v.Magnitude
		humanoid.WalkSpeed = speed
		humanoid:Move(if speed > 0.1 then v.Unit else Vector3.zero)
		if grounded and normal.Y < 0.99 and normal.Y > 0.5 and (model.sliding or speed > runSpeed * 1.05) then
			-- follow the ramp instead of flying off it
			root.AssemblyLinearVelocity = Vector3.new(velocity.X, -(normal.X * v.X + normal.Z * v.Z) / normal.Y, velocity.Z)
		end

		setSlidePose(model.sliding)
		local over = math.clamp((speed / runSpeed - 1) / (C.MAX_SPEED - 1), 0, 1)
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
