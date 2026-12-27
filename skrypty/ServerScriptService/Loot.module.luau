-- ServerScriptService.Loot: what comes out: cards to choose from after a new level and items from chests.
-- In both the quality comes first, and here works luck (the scroll). Then comes one of the cards or items that have this quality.
local BalanceConfig = require(script.Parent:WaitForChild("BalanceConfig"))
local PlayerStats = require(script.Parent:WaitForChild("PlayerStats"))

local LEVELS, UPGRADES = BalanceConfig.LEVELS, BalanceConfig.UPGRADES
local CARD_RARITIES, RARITIES = BalanceConfig.CARD_RARITIES, BalanceConfig.RARITIES

export type Card = {
	id: string, -- in BalanceConfig.UPGRADES
	level: number, -- how many of them he will have with this one
	quality: number?, -- which one of CARD_RARITIES; nil = the card that gives a new weapon, it has no quality
	stats: { string }, -- what it gives
}

local Loot = {}

-- Number of a rarity from the list, only one that has something in possible. Each rarity becomes (1 + luck) times more likely
-- against the one before it: with 100% luck a rare one is 2 times, an epic one 4 times and a legendary one 8 times more likely
-- against the worst.
function Loot.rarity(rarities: { any }, luck: number, possible: { [number]: any }): number?
	local weights, sum = {}, 0
	for i, rarity in rarities do
		weights[i] = if possible[i] then rarity.chance * math.max(0, 1 + luck) ^ (i - 1) else 0
		sum += weights[i]
	end
	local x = math.random() * sum
	local result = nil
	for i, weight in weights do
		if weight > 0 then
			result = i
			x -= weight
			if x <= 0 then
				break
			end
		end
	end
	return result or next(possible) -- all chances can be 0 in the BALANCE panel
end

---------------------------------------------------------------- chests
-- an item and the number of its rarity
function Loot.item(player: Player): (any, number)
	local byRarity: { [number]: { any } } = {}
	for i, rarity in RARITIES do
		for _, item in BalanceConfig.ITEMS :: { any } do
			if item.rarity == rarity.name then
				byRarity[i] = byRarity[i] or {}
				table.insert(byRarity[i], item)
			end
		end
	end
	local rarity = Loot.rarity(RARITIES, PlayerStats.total(player, "luck"), byRarity) :: number
	local items = byRarity[rarity]
	return items[math.random(1, #items)], rarity
end

---------------------------------------------------------------- cards
-- what a card can give in this quality
local function statsIn(entry: any, quality: number): { string }
	local names = {}
	for stat, values in entry.stats do
		if (values[quality] or 0) ~= 0 then
			table.insert(names, stat)
		end
	end
	return names
end

-- count of them, by chance, always written in the same order
local function some(names: { string }, count: number): { string }
	while #names > count do
		table.remove(names, math.random(1, #names))
	end
	table.sort(names)
	return names
end

-- LEVELS.cards different cards for this player, or fewer when there are no more. When all his slots for scrolls or weapons are
-- taken, only the ones he already has can come.
-- removed = [id] = true for the ones that must not come; instead = the cards he has just shuffled away, they come back only
-- when there are too few others.
function Loot.cards(player: Player, removed: { [string]: boolean }?, instead: { Card }?): { Card }
	local weapons, scrolls = 0, 0
	for id in PlayerStats.run(player).cards do
		if UPGRADES[id].weapon then
			weapons += 1
		else
			scrolls += 1
		end
	end
	local open: { [string]: number }, again: { [string]: number } = {}, {} -- cards that can come: [id] = how many he has
	for id, entry in UPGRADES do
		local level = PlayerStats.cardLevel(player, id)
		local hasSlot = level > 0 or (if entry.weapon then weapons else scrolls) < LEVELS.slots
		if hasSlot and level < entry.max and not (removed and removed[id]) then
			open[id] = level
		end
	end
	for _, card in instead or {} do
		again[card.id], open[card.id] = open[card.id], nil
	end

	local luck = PlayerStats.total(player, "luck")
	local cards: { Card } = {}
	for _, from in { open, again } do
		while #cards < LEVELS.cards do
			local byQuality: { [number]: { string } } = {}
			for id, level in from do
				for quality in CARD_RARITIES do
					local newWeapon = UPGRADES[id].weapon and level == 0
					if newWeapon or #statsIn(UPGRADES[id], quality) > 0 then
						byQuality[quality] = byQuality[quality] or {}
						table.insert(byQuality[quality], id)
					end
				end
			end
			local quality = Loot.rarity(CARD_RARITIES, luck, byQuality)
			if not quality then
				break
			end
			local ids = byQuality[quality]
			local id = ids[math.random(1, #ids)]
			local newWeapon = UPGRADES[id].weapon and from[id] == 0
			table.insert(cards, {
				id = id,
				level = from[id] + 1,
				quality = if newWeapon then nil else quality,
				stats = if newWeapon then {} else some(statsIn(UPGRADES[id], quality), CARD_RARITIES[quality].stats),
			})
			from[id] = nil
		end
	end
	return cards
end

return Loot
