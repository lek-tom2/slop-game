-- ServerScriptService.PlayerStats: what a player has collected in this run (level cards and items from chests) and what all of
-- it gives him together. SSS.Ataki adds cards and items here. A weapon asks:
--   PlayerStats.hit(player, mob, 10, "Scythe")   -- hits an enemy with everything he has; returns the damage and whether it was a crit
--   PlayerStats.cooldown(player, 1.2, "Scythe")  -- seconds between attacks with his attack speed
--   PlayerStats.projectiles(player, "Clock")     -- how many more projectiles than the weapon has by itself
--   PlayerStats.size(player, "Scythe")           -- how many times bigger this weapon is
--   PlayerStats.card(player, "Cards", "pierce")  -- what only the cards of this weapon give
--   PlayerStats.cardLevel(player, "Scythe")      -- how many of them he took, 0 = he does not have this weapon
-- Without the name of a weapon the same functions tell what he has for all of them.
-- Every percent is a part of the base, and all percents of one stat only add up: base x (1 + scrolls + items + cards of the weapon).
-- Here is only what he has, never a ready sum: every question counts it again from BalanceConfig. This way a number changed in
-- the BALANCE panel works at once, also in the cards he already has.
local BalanceConfig = require(script.Parent:WaitForChild("BalanceConfig"))
local Moby = require(script.Parent:WaitForChild("Moby"))

local PLAYER, UPGRADES = BalanceConfig.PLAYER, BalanceConfig.UPGRADES
local ITEMS = {} :: { [string]: any } -- [id] = item
for _, item in BalanceConfig.ITEMS :: { any } do
	ITEMS[item.id] = item
end

export type Card = {
	level: number, -- how many times he took it
	got: { [string]: { [number]: number } }, -- got.damage[3] = how many times it gave him damage in the third quality
}
export type Run = {
	cards: { [string]: Card }, -- [id in BalanceConfig.UPGRADES]
	items: { [string]: number }, -- [id of the item] = how many
	cardOrder: { string }, itemOrder: { string }, -- ids in the order he got them, for the HUD
}

local PlayerStats = {}

local function newRun(): Run
	return { cards = {}, items = {}, cardOrder = {}, itemOrder = {} }
end
local runs: { [Player]: Run } = {}
local NOTHING = newRun() -- for a player who has just left, when something he threw still flies

---------------------------------------------------------------- what he has
-- a new run: he has nothing
function PlayerStats.reset(player: Player)
	runs[player] = newRun()
end
function PlayerStats.forget(player: Player)
	runs[player] = nil
end
-- only to read
function PlayerStats.run(player: Player): Run
	return runs[player] or NOTHING
end

-- quality = which one of CARD_RARITIES, stats = names of what this card gives
function PlayerStats.addCard(player: Player, id: string, quality: number, stats: { string })
	local run = runs[player]
	local card = run.cards[id]
	if not card then
		card = { level = 0, got = {} }
		run.cards[id] = card
		table.insert(run.cardOrder, id)
	end
	card.level += 1
	for _, stat in stats do
		local counts = card.got[stat] or {}
		card.got[stat] = counts
		counts[quality] = (counts[quality] or 0) + 1
	end
end

function PlayerStats.addItem(player: Player, id: string)
	local run = runs[player]
	if not run.items[id] then
		table.insert(run.itemOrder, id)
	end
	run.items[id] = (run.items[id] or 0) + 1
end

---------------------------------------------------------------- what it gives together
local function ofCard(id: string, card: Card, stat: string): number
	local counts, values = card.got[stat], UPGRADES[id].stats[stat]
	local sum = 0
	if counts and values then
		for quality, count in counts do
			sum += values[quality] * count
		end
	end
	return sum
end

-- a stat from all scrolls; cards of weapons give only to their weapon
local function fromScrolls(run: Run, stat: string): number
	local sum = 0
	for id, card in run.cards do
		if not UPGRADES[id].weapon then
			sum += ofCard(id, card, stat)
		end
	end
	return sum
end
local function fromItems(run: Run, stat: string): number
	local sum = 0
	for id, count in run.items do
		sum += (ITEMS[id][stat] or 0) * count
	end
	return sum
end

function PlayerStats.card(player: Player, id: string, stat: string): number
	local card = PlayerStats.run(player).cards[id]
	return if card then ofCard(id, card, stat) else 0
end
-- a stat from scrolls and items together; weapon = also from the cards of this weapon
function PlayerStats.total(player: Player, stat: string, weapon: string?): number
	local run = PlayerStats.run(player)
	return fromScrolls(run, stat) + fromItems(run, stat) + (if weapon then PlayerStats.card(player, weapon, stat) else 0)
end
function PlayerStats.cardLevel(player: Player, id: string): number
	local card = PlayerStats.run(player).cards[id]
	return if card then card.level else 0
end

-- how many times more damage, attacks, size, speed and gold than at the start
function PlayerStats.damage(player: Player, weapon: string?): number
	return math.max(0, 1 + PlayerStats.total(player, "damage", weapon))
end
function PlayerStats.attackSpeed(player: Player, weapon: string?): number
	return math.max(0.1, 1 + PlayerStats.total(player, "attackSpeed", weapon))
end
function PlayerStats.size(player: Player, weapon: string?): number -- of everything that a weapon does and throws
	return math.max(0.1, 1 + PlayerStats.total(player, "size", weapon))
end
function PlayerStats.moveSpeed(player: Player): number
	return math.max(0, 1 + PlayerStats.total(player, "speed"))
end
function PlayerStats.gold(player: Player): number
	return math.max(0, 1 + PlayerStats.total(player, "gold"))
end

-- the only percent that is not a part of the base: he starts with 0, so cards and items simply add to it
function PlayerStats.critChance(player: Player, weapon: string?): number
	return math.max(0, PLAYER.critChance + PlayerStats.total(player, "critChance", weapon))
end
function PlayerStats.critDamage(player: Player, weapon: string?): number
	return PLAYER.critDamage * math.max(0, 1 + PlayerStats.total(player, "critDamage", weapon))
end
function PlayerStats.armor(player: Player): number -- part of the damage that it takes away
	return math.min(PlayerStats.total(player, "armor"), PLAYER.maxArmor)
end
function PlayerStats.maxHealth(player: Player): number
	return math.max(1, math.round(PLAYER.health + PlayerStats.total(player, "health")))
end
function PlayerStats.cooldown(player: Player, seconds: number, weapon: string?): number
	return seconds / PlayerStats.attackSpeed(player, weapon)
end
function PlayerStats.projectiles(player: Player, weapon: string?): number
	return math.floor(PlayerStats.total(player, "projectiles", weapon))
end

---------------------------------------------------------------- chances
-- how many times something with this chance happens: 0.3 = once in 30% of tries, 1.3 = always once and in 30% of tries twice
function PlayerStats.times(chance: number): number
	return math.floor(chance) + (if math.random() < chance % 1 then 1 else 0)
end

function PlayerStats.heal(player: Player, hp: number)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 and hp > 0 then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + hp)
	end
end

function PlayerStats.rollDamage(player: Player, base: number, weapon: string?): (number, boolean)
	local damage = base * PlayerStats.damage(player, weapon)
	local crit = math.random() < PlayerStats.critChance(player, weapon)
	if crit then
		damage *= PlayerStats.critDamage(player, weapon)
	end
	return damage, crit
end

-- base = damage of the weapon itself, weapon = its id in BalanceConfig.UPGRADES. RS.MobSignals.WEAPONS has the same names, so
-- the players draw this hit in the right way. Hitting an enemy that is already dead does nothing.
function PlayerStats.hit(player: Player, mob: BasePart, base: number, weapon: string?): (number, boolean)
	local damage, crit = PlayerStats.rollDamage(player, base, weapon)
	if Moby.obrazenia(mob, damage, player, crit, weapon) == nil then
		return 0, false
	end
	PlayerStats.heal(player, PlayerStats.times(PlayerStats.total(player, "lifesteal") / 100)) -- it is HP per 100 hits
	return damage, crit
end

return PlayerStats
