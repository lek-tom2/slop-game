-- ServerScriptService.PlayerShield: points on top of HP that take the damage first. Players have them from the shield scroll.
-- When nothing has hit a player for PLAYER.shieldDelay seconds, his shield comes back, a full one in PLAYER.shieldTime.
-- The points are attributes of the player, because the HUD shows them: Shield = what he has now, MaxShield = a full shield.
local Players = game:GetService("Players")

local PLAYER = require(script.Parent:WaitForChild("BalanceConfig")).PLAYER

local PlayerShield = {}

local lastHit: { [Player]: number } = {} -- second of the clock below; the clock stops in a pause
local clock = 0
local STEP = 0.1 -- seconds between changes of the attribute, each of them goes to all players
local untilStep = STEP

local function points(player: Player, name: string): number
	return player:GetAttribute(name) or 0
end

-- a new run
function PlayerShield.reset(player: Player)
	lastHit[player] = nil
	player:SetAttribute("Shield", 0)
	player:SetAttribute("MaxShield", 0)
end

-- a bigger shield gets the new points at once, like HP after a card with more HP
function PlayerShield.setMax(player: Player, max: number)
	local before = points(player, "MaxShield")
	if max ~= before then
		player:SetAttribute("MaxShield", max)
		player:SetAttribute("Shield", math.clamp(points(player, "Shield") + math.max(max - before, 0), 0, max))
	end
end

-- returns the damage that is left for HP
function PlayerShield.absorb(player: Player, damage: number): number
	lastHit[player] = clock
	local shield = points(player, "Shield")
	local taken = math.min(shield, damage)
	if taken > 0 then
		player:SetAttribute("Shield", shield - taken)
	end
	return damage - taken
end

-- Moby calls it in every frame of the game, but not in a pause
function PlayerShield.step(dt: number)
	clock += dt
	untilStep -= dt
	if untilStep > 0 then
		return
	end
	local passed = STEP - untilStep
	untilStep = STEP
	for _, player in Players:GetPlayers() do
		local shield, max = points(player, "Shield"), points(player, "MaxShield")
		if shield < max and clock - (lastHit[player] or -math.huge) >= PLAYER.shieldDelay then
			player:SetAttribute("Shield", math.min(max, shield + max * passed / math.max(PLAYER.shieldTime, 0.01)))
		end
	end
end

Players.PlayerRemoving:Connect(function(player)
	lastHit[player] = nil
end)

return PlayerShield
