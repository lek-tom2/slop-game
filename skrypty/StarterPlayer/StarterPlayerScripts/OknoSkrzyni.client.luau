-- StarterPlayerScripts.OknoSkrzyni: po otwarciu skrzynki serwer przysyła wylosowany łup (RS.Lup),
-- tu pokazujemy okno z animacją (ReplicatedStorage.OknoSkrzyni) i odsyłamy wybór: "zabierz" / "wyrzuc".
-- Dopóki okno jest na ekranie, gracz nie skacze, a spacja pomija animację (kliknięcie i dotyk obsługuje samo okno).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local OknoSkrzyni = require(RS:WaitForChild("OknoSkrzyni"))
local lup = RS:WaitForChild("Lup")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "OknoSkrzyni"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 20 -- nad HUD-em
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local window -- controls of the open window, nil when there is none

local keys = Instance.new("InputContext")
keys.Name = "ChestWindow"
keys.Priority = 2000
keys.Sink = true -- the default jump does not get the space bar
keys.Enabled = false
local skip = Instance.new("InputAction")
skip.Name = "Skip"
skip.Type = Enum.InputActionType.Bool
local space = Instance.new("InputBinding")
space.KeyCode = Enum.KeyCode.Space
space.Parent = skip
skip.Pressed:Connect(function()
	if window then
		window.skip()
	end
end)
skip.Parent = keys
keys.Parent = RS

local function setJumping(character, enabled)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, enabled) -- also stops the jump button on phones and gamepads
	end
end

local function setWindow(w)
	window = w
	keys.Enabled = w ~= nil
	setJumping(player.Character, w == nil)
end

player.CharacterAdded:Connect(function(character)
	character:WaitForChild("Humanoid")
	if window then -- a new character can jump by default
		setJumping(character, false)
	end
end)

lup.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" or d.komunikat then
		return
	end
	local w
	w = OknoSkrzyni.pokaz(gui, d, {
		wybor = function(wybor)
			lup:FireServer(wybor)
		end,
		closed = function()
			if window == w then
				setWindow(nil)
			end
		end,
	})
	setWindow(w)
end)

OknoSkrzyni.preload()
