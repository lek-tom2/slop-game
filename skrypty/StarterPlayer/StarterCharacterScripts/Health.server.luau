-- StarterCharacterScripts.Health: HP comes back slowly. The name matters: when a script called Health is here, Roblox does not
-- add its own one, which gives back 1% of the max HP every second. This one does the same, but how much is a number of the
-- balance (PLAYER.regen in SSS.BalanceConfig), and the regeneration scroll of the player adds HP to it. In a pause nothing
-- comes back, or a player could heal while he chooses a card.
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local PLAYER = require(ServerScriptService:WaitForChild("BalanceConfig")).PLAYER
local PlayerStats = require(ServerScriptService:WaitForChild("PlayerStats"))

local player = Players:GetPlayerFromCharacter(script.Parent)
local humanoid = script.Parent:WaitForChild("Humanoid")
while true do
	while humanoid.Health < humanoid.MaxHealth do
		local dt = task.wait(1)
		if humanoid.Health > 0 and not workspace:GetAttribute("MobyPauza") then
			local perSecond = PLAYER.regen * humanoid.MaxHealth + PlayerStats.total(player, "regen")
			humanoid.Health = math.clamp(humanoid.Health + dt * perSecond, 0, humanoid.MaxHealth)
		end
	end
	humanoid.HealthChanged:Wait()
end
