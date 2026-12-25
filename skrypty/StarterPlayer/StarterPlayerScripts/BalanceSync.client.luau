-- BETA: StarterPlayerScripts.BalanceSync: some numbers of the balance are read by the scripts of the players too (how hard a hit
-- pushes, how fast a golem attacks...). When one is changed in the BALANCE panel, SSS.Balance puts it into an attribute of
-- RS.BalanceShared, and here it goes into the module it comes from, for example "MovementConfig/KNOCK_SPEED".
-- It must run for every player, not only for admins. When the beta is removed, delete it together with SSS.Balance.
local RS = game:GetService("ReplicatedStorage")

local shared = RS:WaitForChild("BalanceShared")

local function apply(name)
	local path = string.split(name, "/")
	local owner = require(RS:WaitForChild(path[1])) :: any
	for i = 2, #path - 1 do
		owner = owner[tonumber(path[i]) or path[i]]
	end
	owner[path[#path]] = shared:GetAttribute(name)
end

shared.AttributeChanged:Connect(apply)
for name in shared:GetAttributes() do
	apply(name)
end
