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
export type Odds = {
	id: string,
	quality: number?, -- like in Card
	chance: number,
	stats: { string }, -- what it can give; when there are more than CARD_RARITIES[quality].stats, every set of so many is equally likely
}
type Removed = { [string]: boolean } -- [id] = true for the ones that must not come

local Loot = {}

-- The chance of each rarity from the list, together 1; only the ones that have something in possible. Each rarity becomes
-- (1 + luck) times more likely against the one before it: with 100% luck a rare one is 2 times, an epic one 4 times and
-- a legendary one 8 times more likely against the worst.
function Loot.chances(rarities: { any }, luck: number, possible: { [number]: any }): { [number]: number }
	local chances: { [number]: number }, sum = {}, 0
	local worst: number? = nil
	for i, rarity in rarities do
		if possible[i] then
			worst = worst or i
			chances[i] = rarity.chance * math.max(0, 1 + luck) ^ (i - 1)
			sum += chances[i]
		end
	end
	if sum == 0 then -- all chances can be 0 in the BALANCE panel
		return if worst then { [worst] = 1 } else {}
	end
	for i, chance in chances do
		chances[i] = chance / sum
	end
	return chances
end

-- number of a rarity drawn with these chances, nil when none is possible
function Loot.rarity(rarities: { any }, luck: number, possible: { [number]: any }): number?
	local x = math.random()
	local result = nil
	for i, chance in Loot.chances(rarities, luck, possible) do
		if chance > 0 then
			result = i
			x -= chance
			if x <= 0 then
				break
			end
		end
	end
	return result
end

---------------------------------------------------------------- chests
-- the items that can come, by the number of their rarity. When all of one rarity are removed, the others share its chance.
local function items(removed: Removed?): { [number]: { any } }
	local byRarity: { [number]: { any } } = {}
	for i, rarity in RARITIES do
		for _, item in BalanceConfig.ITEMS :: { any } do
			if item.rarity == rarity.name and not (removed and removed[item.id]) then
				byRarity[i] = byRarity[i] or {}
				table.insert(byRarity[i], item)
			end
		end
	end
	return byRarity
end

-- an item and the number of its rarity
function Loot.item(player: Player, removed: Removed?): (any, number)
	local byRarity = items(removed)
	local rarity = Loot.rarity(RARITIES, PlayerStats.total(player, "luck"), byRarity) :: number
	return byRarity[rarity][math.random(1, #byRarity[rarity])], rarity
end

-- the last item stays, because a chest has to give something
function Loot.canRemoveItem(id: string, removed: Removed?): boolean
	for _, item in BalanceConfig.ITEMS :: { any } do
		if item.id ~= id and not (removed and removed[item.id]) then
			return true
		end
	end
	return false
end

-- the chances of what Loot.item brings with the same arguments, together 1
function Loot.itemOdds(player: Player, removed: Removed?): { { item: any, rarity: number, chance: number } }
	local odds, byRarity = {}, items(removed)
	for rarity, chance in Loot.chances(RARITIES, PlayerStats.total(player, "luck"), byRarity) do
		for _, item in byRarity[rarity] do
			if chance > 0 then
				table.insert(odds, { item = item, rarity = rarity, chance = chance / #byRarity[rarity] })
			end
		end
	end
	return odds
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

type Pool = { [string]: { number } } -- [id] = the qualities this card can come in

-- the cards that can come for this player and the ones that come only when there are too few of those
local function pools(player: Player, removed: Removed?, instead: { Card }?): (Pool, Pool)
	local weapons, scrolls = 0, 0
	for id in PlayerStats.run(player).cards do
		if UPGRADES[id].weapon then
			weapons += 1
		else
			scrolls += 1
		end
	end
	local open: Pool, again: Pool = {}, {}
	for id, entry in UPGRADES do
		local level = PlayerStats.cardLevel(player, id)
		local hasSlot = level > 0 or (if entry.weapon then weapons else scrolls) < LEVELS.slots
		if hasSlot and level < entry.max and not (removed and removed[id]) then
			local qualities = {}
			for quality in CARD_RARITIES do
				if entry.weapon and level == 0 or #statsIn(entry, quality) > 0 then
					table.insert(qualities, quality)
				end
			end
			if #qualities > 0 then
				open[id] = qualities
			end
		end
	end
	for _, card in instead or {} do
		again[card.id], open[card.id] = open[card.id], nil
	end
	return open, again
end

-- LEVELS.cards different cards for this player, or fewer when there are no more. When all his slots for scrolls or weapons are
-- taken, only the ones he already has can come.
-- instead = the cards he has just shuffled away, they come back only when there are too few others.
function Loot.cards(player: Player, removed: Removed?, instead: { Card }?): { Card }
	local luck = PlayerStats.total(player, "luck")
	local cards: { Card } = {}
	for _, pool in { pools(player, removed, instead) } do
		while #cards < LEVELS.cards and next(pool) do
			local byQuality: { [number]: { string } } = {}
			for id, qualities in pool do
				for _, quality in qualities do
					byQuality[quality] = byQuality[quality] or {}
					table.insert(byQuality[quality], id)
				end
			end
			local quality = Loot.rarity(CARD_RARITIES, luck, byQuality) :: number
			local ids = byQuality[quality]
			local id = ids[math.random(1, #ids)]
			local level = PlayerStats.cardLevel(player, id)
			local newWeapon = UPGRADES[id].weapon and level == 0
			-- each one goes to a random place, so that the chances are the same for every card in the window
			table.insert(cards, math.random(1, #cards + 1), {
				id = id,
				level = level + 1,
				quality = if newWeapon then nil else quality,
				stats = if newWeapon then {} else some(statsIn(UPGRADES[id], quality), CARD_RARITIES[quality].stats),
			})
			pool[id] = nil
		end
	end
	return cards
end

-- The chances of what Loot.cards brings with the same arguments: for each card in the window they are the same and together
-- make 1. Exact ones, because this is what a player sees before he buys a SHUFFLE (SSS.Purchases): it goes through every way in
-- which the cards can come one after another.
function Loot.odds(player: Player, removed: Removed?, instead: { Card }?): { Odds }
	local open, again = pools(player, removed, instead)
	local luck = PlayerStats.total(player, "luck")
	local sums: { [string]: { [number]: number } }, all = {}, 0
	local function follow(count: number, before: number) -- before = the chance of the cards that have already come
		local pool = if next(open) then open else again
		local having: { [number]: number } = {} -- how many cards can have this quality; each of them is equally likely then
		for _, qualities in pool do
			for _, quality in qualities do
				having[quality] = (having[quality] or 0) + 1
			end
		end
		local chances = Loot.chances(CARD_RARITIES, luck, having)
		for id, qualities in table.clone(pool) do
			local sum = 0
			sums[id] = sums[id] or {}
			for _, quality in qualities do
				local chance = before * (chances[quality] or 0) / having[quality]
				sums[id][quality] = (sums[id][quality] or 0) + chance
				sum += chance
			end
			all += sum
			if count > 1 and sum > 0 then
				pool[id] = nil
				follow(count - 1, sum)
				pool[id] = qualities
			end
		end
	end
	follow(LEVELS.cards, 1)

	local odds: { Odds } = {}
	for id, byQuality in sums do
		if UPGRADES[id].weapon and PlayerStats.cardLevel(player, id) == 0 then
			local sum = 0
			for _, chance in byQuality do
				sum += chance
			end
			byQuality = {}
			table.insert(odds, { id = id, chance = sum / all, stats = {} })
		end
		for quality, chance in byQuality do
			if chance > 0 then
				table.insert(odds, { id = id, quality = quality, chance = chance / all, stats = statsIn(UPGRADES[id], quality) })
			end
		end
	end
	return odds
end

return Loot
