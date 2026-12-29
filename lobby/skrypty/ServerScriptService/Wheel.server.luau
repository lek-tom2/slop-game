--!strict
-- ServerScriptService.Wheel (place "Lobby"): the wheel of fortune. The server draws the prize and saves it before anybody sees it;
-- StarterPlayerScripts.WheelWindow only shows it. The model comes from lobby/budowanie/WheelModel.
-- RS.Wheel (RemoteEvent): client -> server "spin"; server -> client the number of the prize, or nil and a text when nothing was won.
-- Attributes of a player: Gems, NextSpin (time of the server when he can spin again); both nil while his profile is not loaded.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(RS:WaitForChild("WheelConfig")) :: any
local WheelMotion = require(RS:WaitForChild("WheelMotion")) :: any
local Profile = require(script.Parent:WaitForChild("Profile")) :: any

local WAIT = if RunService:IsStudio() then Config.STUDIO_WAIT_SECONDS else Config.WAIT_SECONDS
local TEXT = {
	early = "COME BACK LATER", failed = "SAVING FAILED, TRY AGAIN",
} :: { [string]: string }

local remote = Instance.new("RemoteEvent")
remote.Name = "Wheel"
remote.Parent = RS
local hub = workspace:WaitForChild("Wheel"):WaitForChild("Rotor"):WaitForChild("Hub") :: BasePart
local random = Random.new()

Profile.onChange(function(player: Player, data: any)
	player:SetAttribute("Gems", if data then data.gems else nil)
	player:SetAttribute("NextSpin", if data then data.spunAt + WAIT else nil)
end)
Profile.start()

local spinning: { [Player]: boolean } = {}
remote.OnServerEvent:Connect(function(player: Player, what: any)
	if what ~= "spin" or spinning[player] then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - hub.CFrame.Position).Magnitude > Config.REACH then
		remote:FireClient(player, nil, "COME CLOSER")
		return
	end
	local data = Profile.get(player)
	if not data then
		remote:FireClient(player, nil, "LOADING, TRY AGAIN")
		return
	elseif os.time() - data.spunAt < WAIT then
		remote:FireClient(player, nil, TEXT.early) -- without asking the data store
		return
	end
	spinning[player] = true
	local prize = WheelMotion.roll(Config.PRIZES, random:NextNumber())
	local answer = Profile.spin(player, Config.PRIZES[prize].gems, WAIT)
	spinning[player] = nil
	if player.Parent then
		if answer == "ok" then
			remote:FireClient(player, prize)
		else
			remote:FireClient(player, nil, TEXT[answer] or TEXT.failed)
		end
	end
end)
Players.PlayerRemoving:Connect(function(player)
	spinning[player] = nil
end)
