-- StarterPlayerScripts.PlayerHealthBar: a small HP bar without numbers just under the player's own feet.
-- Only the local player's bar is drawn. The bar with numbers is in the HUD.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local Piksele = require(RS:WaitForChild("Piksele"))

local WIDTH, HEIGHT, BORDER = 72, 8, 3 -- pixels
local GAP = 0.3 -- studs between the feet and the bar
local RED, LIGHT_RED = Color3.fromRGB(214, 42, 78), Color3.fromRGB(255, 122, 145)
local EMPTY = Color3.fromRGB(36, 28, 52)

local player = Players.LocalPlayer

local gui = Instance.new("BillboardGui")
gui.Name = "PlayerHealthBar"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.AlwaysOnTop = true -- the ground must not cover it
gui.LightInfluence = 0
gui.Size = UDim2.fromOffset(WIDTH + 2 * BORDER, HEIGHT + 2 * BORDER)
gui.SizeOffset = Vector2.new(0, -0.5) -- hangs down from its point
gui.Parent = player:WaitForChild("PlayerGui")

local back = Piksele.kostka(gui, EMPTY, UDim2.fromOffset(BORDER, BORDER), UDim2.fromOffset(WIDTH, HEIGHT), 1)
Piksele.obrys(back, Piksele.CIEMNY, BORDER)
local fill = Piksele.kostka(back, RED, UDim2.new(), UDim2.fromScale(1, 1), 2)
Piksele.kostka(fill, LIGHT_RED, UDim2.new(), UDim2.new(1, 0, 0, 2), 3)

local function bindCharacter(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not root or player.Character ~= character then
		return
	end

	-- sliding lowers HipHeight, so the distance to the feet changes with it
	local function place()
		local legs = if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else 0
		gui.StudsOffsetWorldSpace = Vector3.new(0, -(root.Size.Y / 2 + humanoid.HipHeight + legs + GAP), 0)
	end
	local function update()
		if gui.Adornee ~= root then
			return -- a new character has taken over the bar
		end
		local part = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
		-- whole pixels, and at least one while the player is alive
		local pixels = if part > 0 then math.max(1, math.round(part * WIDTH)) else 0
		fill.Size = UDim2.new(0, pixels, 1, 0)
		gui.Enabled = part > 0
	end
	gui.Adornee = root
	humanoid:GetPropertyChangedSignal("HipHeight"):Connect(place)
	root:GetPropertyChangedSignal("Size"):Connect(place)
	humanoid.HealthChanged:Connect(update)
	humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(update)
	place()
	update()
end

player.CharacterAdded:Connect(bindCharacter)
if player.Character then
	bindCharacter(player.Character)
end
