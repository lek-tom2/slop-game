-- StarterPlayerScripts.GoldCoinsView: draws the golden coins that fly to this player (server: SSS.GoldCoins, movement:
-- RS.CoinFountain, numbers: RS.GoldCoinsConfig). The coin is ReplicatedStorage.GoldCoin, made by budowanie/GoldCoin.build.luau.
-- Coins are made once and used again. They have no shadow and no sound.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local C = require(RS:WaitForChild("GoldCoinsConfig"))
local CoinFountain = require(RS:WaitForChild("CoinFountain"))

local player = Players.LocalPlayer
local pattern = RS:WaitForChild("GoldCoin")
local SCALE, BYTES = 32, 9 -- the same as in SSS.GoldCoins

local folder = Instance.new("Folder")
folder.Name = "GoldCoins"
folder.Parent = workspace

local spare = {}
local function take()
	local coin = table.remove(spare) or pattern:Clone()
	coin.Size = pattern.Size
	coin.Parent = folder
	return coin
end
local function give(coin)
	coin.Parent = nil
	table.insert(spare, coin)
end
local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
local fountain = CoinFountain.new(take, give, if touch then C.MAX_TOUCH else C.MAX)

-- golden pixels where the coins reach the player
local flash = Instance.new("Part")
flash.Name, flash.Transparency, flash.Size = "Flash", 1, Vector3.one
flash.Anchored, flash.CanCollide, flash.CanQuery, flash.CanTouch, flash.CastShadow = true, false, false, false, false
local pixels = Instance.new("ParticleEmitter")
pixels.Enabled = false
pixels.Texture = "rbxasset://textures/particles/SquareParticle.png"
pixels.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("fffbe0")),
	ColorSequenceKeypoint.new(0.4, Color3.fromHex("ffcf4a")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("c47a18")),
})
pixels.Transparency = NumberSequence.new(0)
pixels.LightInfluence, pixels.LightEmission = 0, 0
pixels.Size = NumberSequence.new(0.4, 0.12)
pixels.Lifetime = NumberRange.new(0.18, 0.4)
pixels.Speed = NumberRange.new(6, 13)
pixels.SpreadAngle = Vector2.new(70, 70)
pixels.Acceleration, pixels.Drag = Vector3.new(0, -20, 0), 2
pixels.Parent = flash
flash.Parent = folder

local function root()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid.Health > 0 and character:FindFirstChild("HumanoidRootPart") or nil
end

RS:WaitForChild("GoldCoins").OnClientEvent:Connect(function(message)
	local hrp = root()
	if not hrp then
		return
	end
	for at = 0, buffer.len(message) - BYTES, BYTES do
		local from = Vector3.new(buffer.readi16(message, at), buffer.readi16(message, at + 2), buffer.readi16(message, at + 4)) / SCALE
		if (from - hrp.Position).Magnitude < C.SEEN_FROM then
			fountain:burst(from, buffer.readi16(message, at + 6) / SCALE, buffer.readu8(message, at + 8))
		end
	end
end)

local parts, frames = {}, {}
RunService.PreRender:Connect(function(dt)
	if fountain:count() == 0 then
		return
	end
	local hrp = root()
	table.clear(parts)
	table.clear(frames)
	local arrived = fountain:step(if workspace:GetAttribute("MobyPauza") == true then 0 else dt, hrp and hrp.Position, parts, frames)
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if arrived > 0 and hrp then
		flash.CFrame = CFrame.new(hrp.Position)
		pixels:Emit(math.min(arrived * 3, 12))
	end
end)
