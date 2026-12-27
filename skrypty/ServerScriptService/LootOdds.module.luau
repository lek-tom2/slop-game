-- ServerScriptService.LootOdds: what a SHUFFLE can bring instead of the cards in the window, for its ODDS button.
-- Roblox wants a player to see the chances of everything that can come before he buys uses of a button that changes them, and
-- before he uses a bought one (SSS.PurchaseConfig). The numbers come from Loot.odds, here they become texts.
local BalanceConfig = require(script.Parent:WaitForChild("BalanceConfig"))
local Loot = require(script.Parent:WaitForChild("Loot"))

local UPGRADES, CARD_RARITIES = BalanceConfig.UPGRADES, BalanceConfig.CARD_RARITIES

export type Group = {
	name: string, -- of the quality
	color: Color3?,
	chance: string,
	cards: { { name: string, chance: string, text: string? } }, -- the most likely first; text = what a card of a weapon can give
}

local LootOdds = {}

-- Roblox wants at least four more digits after the first one that is not 0
function LootOdds.percent(chance: number): string
	local number = chance * 100
	local digits = math.max(0, 4 - math.floor(math.log10(number)))
	local text = string.format(`%.{digits}f`, number)
	if string.find(text, ".", 1, true) then
		text = string.gsub(string.gsub(text, "0+$", ""), "%.$", "")
	end
	return text .. "%"
end

-- groups for the window: each quality from the worst one, then the cards that give a new weapon. The chances are for each of the
-- cards in the window. The arguments are the same as in Loot.odds.
function LootOdds.list(player: Player, removed: { [string]: boolean }?, instead: { Loot.Card }?): { Group }
	local odds = Loot.odds(player, removed, instead)
	table.sort(odds, function(a, b)
		return if a.chance == b.chance then a.id < b.id else a.chance > b.chance
	end)
	local groups: { [number]: Group }, sums: { [number]: number } = {}, {}
	local newWeapon = #CARD_RARITIES + 1
	for _, o in odds do
		local entry, i = UPGRADES[o.id], o.quality or newWeapon
		local rarity = CARD_RARITIES[i]
		local text: string? = nil
		if entry.weapon and rarity then
			text = string.gsub(BalanceConfig.describeCard(entry, i, o.stats), "\n", ", ")
			if #o.stats > rarity.stats then
				text = `{rarity.stats} of these, all equally likely: {text}`
			end
		end
		groups[i] = groups[i] or { name = if rarity then rarity.name else "New weapon", color = rarity and rarity.color, chance = "", cards = {} }
		sums[i] = (sums[i] or 0) + o.chance
		table.insert(groups[i].cards, { name = entry.name, chance = LootOdds.percent(o.chance), text = text })
	end
	local list = {}
	for i = 1, newWeapon do
		if groups[i] then
			groups[i].chance = LootOdds.percent(sums[i])
			table.insert(list, groups[i])
		end
	end
	return list
end

return LootOdds
