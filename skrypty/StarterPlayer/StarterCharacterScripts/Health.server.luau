-- StarterCharacterScripts.Health: HP comes back slowly. The name matters: when a script called Health is here, Roblox does not
-- add its own one, which gives back 1% of the max HP every second. This one does the same, but how much is a number of the
-- balance: PLAYER.regen in SSS.BalanceConfig.
local ServerScriptService = game:GetService("ServerScriptService")
local PLAYER = require(ServerScriptService:WaitForChild("BalanceConfig")).PLAYER

local humanoid = script.Parent:WaitForChild("Humanoid")
while true do
	while humanoid.Health < humanoid.MaxHealth do
		local dt = task.wait(1)
		if humanoid.Health > 0 then
			humanoid.Health = math.min(humanoid.Health + dt * PLAYER.regen * humanoid.MaxHealth, humanoid.MaxHealth)
		end
	end
	humanoid.HealthChanged:Wait()
end
