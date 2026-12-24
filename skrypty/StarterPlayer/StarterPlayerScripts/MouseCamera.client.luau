--!strict
-- StarterPlayerScripts.MouseCamera: the mouse turns the camera all the time, without holding the right button, and the view
-- is the one of Megabonk: wide, from a fixed distance, with a short drop at every landing (numbers: RS.MovementConfig).
-- The turning is smoothed very lightly.
-- The cursor comes back for the cards and the chest window, and with M (the ADMIN button, the player list).
-- Roblox's own camera does the turning: it reacts to the mouse whenever the cursor is locked.
-- Shift lock is off in the place (StarterPlayer.EnableMouseLockOption), it would turn the character with the camera.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local C = require(RS:WaitForChild("MovementConfig")) :: any

local player = Players.LocalPlayer

---------------------------------------------------------------- mouse
local wantsCursor = false
local context = Instance.new("InputContext")
context.Name = "MouseCamera"
local cursorAction = Instance.new("InputAction")
cursorAction.Name = "Cursor"
cursorAction.Type = Enum.InputActionType.Bool
local binding = Instance.new("InputBinding")
binding.KeyCode = Enum.KeyCode.M
binding.Parent = cursorAction
cursorAction.Pressed:Connect(function()
	if not UserInputService:GetFocusedTextBox() and not player:GetAttribute("Choosing") then
		wantsCursor = not wantsCursor
	end
end)
cursorAction.Parent = context
context.Parent = RS

local locked = false
-- after the camera step, because Roblox's camera sets the cursor there too
RunService:BindToRenderStep("MouseCamera", Enum.RenderPriority.Camera.Value + 1, function()
	local chat = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	local lock = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		and not wantsCursor
		and not player:GetAttribute("Choosing") -- from SSS.Ataki: cards or the chest window
		and not (chat and chat.IsFocused)
	if lock then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	elseif UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default -- also in first person, where the camera locks it
	end
	if lock ~= locked then
		locked = lock
		UserInputService.MouseIconEnabled = not lock
	end
end)

---------------------------------------------------------------- view
local ROBLOX_HEIGHT = 1.5 -- Roblox's camera looks at a point this much above the root part of a 2 studs high one
local humanoid: Humanoid? = nil
local lift = 0 -- studs, how much higher than Roblox's camera we look
local lastHip = 0
local fall = 0 -- studs per second, just before a landing
local landedAt = -1000

local function onCharacter(character: Model)
	local found = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if found and character:WaitForChild("HumanoidRootPart", 10) and player.Character == character then
		lastHip = found.HipHeight
		humanoid = found
		found.StateChanged:Connect(function(_, new)
			-- not on every small step, and never in the middle of the last one
			if new == Enum.HumanoidStateType.Landed and fall > C.LANDING_KICK_FALL and os.clock() - landedAt > 0.5 then
				landedAt = os.clock()
			end
		end)
	end
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

RunService:BindToRenderStep("CameraView", Enum.RenderPriority.Camera.Value - 1, function(dt)
	local camera = workspace.CurrentCamera
	if camera and camera.FieldOfView ~= C.FOV then
		camera.FieldOfView = C.FOV
	end
	local root = humanoid and humanoid.RootPart
	if camera and humanoid and root then
		fall = math.max(-root.AssemblyLinearVelocity.Y, fall - 300 * dt) -- just above the ground it is slower already
		-- a slide lowers the body, not the view
		local wanted = C.CAMERA_HEIGHT - (root.Size.Y / 2 + humanoid.HipHeight) - (ROBLOX_HEIGHT + (root.Size.Y - 2) / 2)
		local zoom = (camera.CFrame.Position - camera.Focus.Position).Magnitude
		local part = if humanoid.Health > 0 then math.min(zoom / 10, 1) else 0 -- less close up, none on a dead body
		wanted *= part
		local state = humanoid:GetState()
		if state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.Landed then
			lift += (lastHip - humanoid.HipHeight) * part -- on the ground Movement has moved the body at once
		end
		lastHip = humanoid.HipHeight
		lift += (wanted - lift) * (1 - math.exp(-10 * dt))
		local t = (os.clock() - landedAt) / C.LANDING_KICK_TIME
		humanoid.CameraOffset = Vector3.new(0, lift - C.LANDING_KICK * t * math.exp(1 - t), 0)
	end
end)

---------------------------------------------------------------- smooth turning
-- Roblox's camera turns with the mouse at once, the view comes a moment later. Roblox adds the next turn to the view it finds,
-- so the part that is still missing is kept here.
local MAX_PITCH = math.rad(80) -- the limit of Roblox's camera
local shown: Vector2? = nil -- pitch and yaw of the view in the last frame, radians
local missing = Vector2.zero

RunService:BindToRenderStep("CameraSmoothing", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local pitch, yaw = camera.CFrame:ToOrientation()
	local view = Vector2.new(pitch, yaw)
	if not shown or camera.CameraType ~= Enum.CameraType.Custom then
		shown, missing = view, Vector2.zero
		return
	end
	local turned = Vector2.new(pitch - shown.X, (yaw - shown.Y + math.pi) % (2 * math.pi) - math.pi)
	local goal = Vector2.new(math.clamp(pitch + missing.X, -MAX_PITCH, MAX_PITCH), yaw + missing.Y)
	-- as if the mouse moved evenly during the frame: the delay is then the same at every frame rate
	local kept = math.exp(-dt / C.CAMERA_DELAY)
	missing = missing * kept + turned * (C.CAMERA_DELAY / dt * (1 - kept))
	if (goal - missing - view).Magnitude > 1e-6 then
		view = goal - missing
		-- around the point it looks at, from as far as Roblox's camera has just chosen (walls)
		local turn = CFrame.fromOrientation(view.X, view.Y, 0)
		local focus = camera.Focus.Position
		camera.CFrame = turn + (focus - turn * camera.CFrame:PointToObjectSpace(focus))
	end
	shown = view
end)

-- the starting distance; the player can still zoom
task.spawn(function()
	local before = player.CameraMinZoomDistance
	player.CameraMinZoomDistance = C.CAMERA_DISTANCE
	repeat
		task.wait(0.1)
	until humanoid -- on a slow computer the start takes longer than the 10 seconds below
	local start = os.clock()
	repeat
		task.wait(0.1)
		local camera = workspace.CurrentCamera
		local distance = if camera then (camera.CFrame.Position - camera.Focus.Position).Magnitude else 0
	until math.abs(distance - C.CAMERA_DISTANCE) < 1 or os.clock() - start > 10
	player.CameraMinZoomDistance = before
end)
