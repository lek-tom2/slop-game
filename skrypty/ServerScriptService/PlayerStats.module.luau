-- ServerScriptService.PlayerStats: what a player has collected in this run (level cards and items from chests) and what all of
-- it gives him together. SSS.Ataki adds cards and items here. A weapon asks:
--   PlayerStats.hit(player, mob, 10, bonus)     -- hits an enemy with everything he has; returns the damage and whether it was a crit
--   PlayerStats.cooldown(player, 1.2)           -- seconds between attacks with his attack speed
--   PlayerStats.projectiles(player)             -- how many more projectiles than the weapon has by itself
--   PlayerStats.size(player)                    -- how many times bigger all his weapons are
--   PlayerStats.card(player, "Scythe", "size")  -- what the cards of this weapon give, only to it
--   PlayerStats.cardLevel(player, "Scythe")     -- how many of them he took, 0 = he does not have this weapon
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

-- The other way of adding: each one takes its part of what is still left (armor, shorter pauses). Returns what is left at the end.
local function leftByScrolls(run: Run, stat: string): number
	local left = 1
	for id, card in run.cards do
		local counts, values = card.got[stat], UPGRADES[id].stats[stat]
		if counts and values and not UPGRADES[id].weapon then
			for quality, count in counts do
				left *= (1 - values[quality]) ^ count
			end
		end
	end
	return left
end
local function leftByItems(run: Run, stat: string): number
	local left = 1
	for id, count in run.items do
		left *= (1 - (ITEMS[id][stat] or 0)) ^ count
	end
	return left
end

-- a stat from scrolls and items together, for everything that has no function of its own below
function PlayerStats.total(player: Player, stat: string): number
	local run = PlayerStats.run(player)
	return fromScrolls(run, stat) + fromItems(run, stat)
end

function PlayerStats.card(player: Player, id: string, stat: string): number
	local card = PlayerStats.run(player).cards[id]
	return if card then ofCard(id, card, stat) else 0
end
function PlayerStats.cardLevel(player: Player, id: string): number
	local card = PlayerStats.run(player).cards[id]
	return if card then card.level else 0
end

-- how many times more damage, attacks, speed and gold
function PlayerStats.damage(player: Player): number
	local run = PlayerStats.run(player)
	return (1 + fromScrolls(run, "damage")) * (1 + fromItems(run, "damage"))
end
function PlayerStats.attackSpeed(player: Player): number
	local run = PlayerStats.run(player)
	return math.max(0.01, 1 + fromScrolls(run, "attackSpeed") + fromItems(run, "attackSpeed")) / (leftByScrolls(run, "cooldown") * leftByItems(run, "cooldown"))
end
function PlayerStats.size(player: Player): number -- of everything that his weapons do and throw
	return math.max(0.1, 1 + PlayerStats.total(player, "size"))
end
function PlayerStats.moveSpeed(player: Player): number
	return math.max(0, 1 + PlayerStats.total(player, "speed"))
end
function PlayerStats.gold(player: Player): number
	return math.max(0, 1 + PlayerStats.total(player, "gold"))
end

function PlayerStats.critChance(player: Player): number
	return PLAYER.critChance + PlayerStats.total(player, "critChance")
end
function PlayerStats.critDamage(player: Player): number
	return PLAYER.critDamage + PlayerStats.total(player, "critDamage")
end
function PlayerStats.armor(player: Player): number -- part of the damage that it takes away
	local run = PlayerStats.run(player)
	return math.min(1 - leftByScrolls(run, "armor") * leftByItems(run, "armor"), PLAYER.maxArmor)
end
function PlayerStats.maxHealth(player: Player): number
	return math.max(1, math.round(PLAYER.health + PlayerStats.total(player, "health")))
end
function PlayerStats.cooldown(player: Player, seconds: number): number
	return seconds / PlayerStats.attackSpeed(player)
end
function PlayerStats.projectiles(player: Player): number
	return math.floor(PlayerStats.total(player, "projectiles"))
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

-- bonus = what only this weapon has: { critChance = 0.1, critDamage = 0.5 }, both can be missing
-- weapon = its name in RS.MobSignals.WEAPONS, so that the players draw this hit in the right way
export type Bonus = { critChance: number?, critDamage: number?, weapon: string? }
function PlayerStats.rollDamage(player: Player, base: number, bonus: Bonus?): (number, boolean)
	local more: Bonus = bonus or {}
	local damage = base * PlayerStats.damage(player)
	local crit = math.random() < PlayerStats.critChance(player) + (more.critChance or 0)
	if crit then
		damage *= PlayerStats.critDamage(player) + (more.critDamage or 0)
	end
	return damage, crit
end

-- base = damage of the weapon itself. Hitting an enemy that is already dead does nothing.
function PlayerStats.hit(player: Player, mob: BasePart, base: number, bonus: Bonus?): (number, boolean)
	local damage, crit = PlayerStats.rollDamage(player, base, bonus)
	if Moby.obrazenia(mob, damage, player, crit, bonus and bonus.weapon) == nil then
		return 0, false
	end
	PlayerStats.heal(player, PLAYER.lifestealHeal * PlayerStats.times(PlayerStats.total(player, "lifesteal")))
	return damage, crit
end

return PlayerStats
