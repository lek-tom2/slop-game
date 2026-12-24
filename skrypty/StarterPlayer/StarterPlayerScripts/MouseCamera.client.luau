--!strict
-- StarterPlayerScripts.MouseCamera: the mouse turns the camera all the time, without holding the right button.
-- The cursor comes back for the cards and the chest window, and with M (the ADMIN button, the player list).
-- Roblox's own camera does the turning: it reacts to the mouse whenever the cursor is locked.
-- Shift lock is off in the place (StarterPlayer.EnableMouseLockOption), it would turn the character with the camera.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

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
	if not UserInputService:GetFocusedTextBox() then
		wantsCursor = not wantsCursor
	end
end)
cursorAction.Parent = context
context.Parent = RS

local locked = false
-- after the camera step, because Roblox's camera sets the cursor there too
RunService:BindToRenderStep("MouseCamera", Enum.RenderPriority.Camera.Value + 1, function()
	local lock = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		and not wantsCursor
		and not player:GetAttribute("Choosing") -- from SSS.Ataki: cards or the chest window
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
