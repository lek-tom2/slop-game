-- Tests of ServerScriptService.Ataki with real cards, statistics, weapons and the balance panel. How to run them:
-- testy/studio.sh Ataki (it puts the world from testy/swiat.luau and the scripts in front of this file).
local HttpService = realGame:GetService("HttpService")

local function loadout(player)
	return HttpService:JSONDecode(player:GetAttribute("Loadout"))
end
local function looks(weapon: string): number -- how many attacks the players were told to draw
	local count = 0
	for _, message in find.WeaponEvents.sent do
		count += if message[2].weapon == weapon then 1 else 0
	end
	return count
end
local function admin(player, ...)
	find.Admin.OnServerEvent:Fire(player, ...)
end
-- the window with cards that the player has open now
local function window(): any
	local sent = find.LevelUp.sent
	return sent[#sent] and sent[#sent][2]
end
-- no other weapon comes in the cards
local function onlyWeapons(...: string)
	local UPGRADES = require("BalanceConfig").UPGRADES
	for id, entry in UPGRADES do
		if entry.weapon and not table.find({ ... }, id) then
			UPGRADES[id] = nil
		end
	end
end
-- takes cards until this one has come so many times
local function take(player, id: string, times: number?)
	local PlayerStats = require("PlayerStats")
	local wanted = PlayerStats.cardLevel(player, id) + (times or 1)
	for _ = 1, 3000 do
		if PlayerStats.cardLevel(player, id) >= wanted then
			return
		end
		admin(player, "level", 1)
		local pick = 1
		for i, card in window() do
			pick = if card.id == id then i else pick
		end
		find.LevelUp.OnServerEvent:Fire(player, pick)
	end
	error(id .. " never came")
end
local function chests(name: string): { any }
	local list = {}
	for _, chest in workspace.Skrzynki:GetChildren() do
		if chest.Name == name and not chest:GetAttribute("Otwarta") then
			table.insert(list, chest)
		end
	end
	return list
end
local function near(a, b, about)
	assert(math.abs(a - b) <= (about or 1e-6), `{a} is not {b}`)
end

local tests = {}

function tests.a_run_starts_with_the_scythe_and_it_kills()
	freshWorld()
	local player = join()
	local weapons = loadout(player).weapons
	assert(#weapons == 1 and weapons[1].id == "Scythe" and weapons[1].level == 1 and weapons[1].icon == "Scythe")
	local slime, far = enemy(9, 0, 10), enemy(60, 0)
	run(0.5)
	assert(slime.hp <= 0 and #slime.hits == 1 and slime.hits[1].player == player, "the slime is alive")
	assert(#far.hits == 0 and looks("Scythe") == 1)
	assert(player:GetAttribute("Zabite") == 1 and player:GetAttribute("Zloto") == 1, "no gold for it")
	assert(#world.coins == 1 and world.coins[1].player == player and world.coins[1].count == 3, "no golden coins")
	assert(find.WeaponEvents.sent[1][1] == "all" and find.WeaponEvents.sent[1][2].owner == player)
end

function tests.nobody_is_near_so_nothing_is_drawn()
	freshWorld()
	join()
	enemy(40, 0)
	run(3)
	assert(#find.WeaponEvents.sent == 0)
end

function tests.weapons_wait_when_somebody_chooses_a_card()
	freshWorld()
	local player = join()
	local e = enemy(9, 0)
	run(1.6)
	local hits = #e.hits
	assert(hits == 2, hits)
	admin(player, "level", 1)
	assert(require("Moby").pauza and #window() == 3)
	run(3)
	assert(#e.hits == hits, "a weapon hit during a pause")
	find.LevelUp.OnServerEvent:Fire(player, 1)
	assert(not require("Moby").pauza)
	run(1.3)
	assert(#e.hits > hits)
end

function tests.with_two_players_the_game_goes_on()
	freshWorld()
	local Moby = require("Moby")
	local first, second = join(), join()
	local e = enemy(9, 0)
	run(0.2)
	local hits = #e.hits
	admin(first, "level", 1)
	assert(first:GetAttribute("Choosing") and not second:GetAttribute("Choosing"), "only one of them chooses")
	assert(not Moby.pauza, "the game stopped for both")
	assert(Moby.isSafe(first) and not Moby.isSafe(second))
	run(3)
	assert(#e.hits > hits, "the weapons stopped")
	assert(second:GetAttribute("Level") == 1 and first:GetAttribute("Level") == 2, "levels are not separate")
	-- with this window open he opens nothing else
	local chest = chests("Paid")[1]
	first.Character:FindFirstChild("HumanoidRootPart").Position = chest.Position
	admin(first, "zloto", 1000)
	world.press(first, chest)
	assert(not chest:GetAttribute("Otwarta"), "a chest opened under the cards")
	find.LevelUp.OnServerEvent:Fire(first, 1)
	assert(not first:GetAttribute("Choosing") and Moby.isSafe(first), "a moment after the window he is still safe")
	-- the other one takes the chest first, with his own gold
	second.Character:FindFirstChild("HumanoidRootPart").Position = chest.Position
	world.press(second, chest)
	assert(not chest:GetAttribute("Otwarta"), "he paid with the gold of his friend")
	admin(second, "zloto", 1000)
	world.press(second, chest)
	assert(chest:GetAttribute("Otwarta") and second:GetAttribute("Choosing") and not Moby.pauza)
	assert(first:GetAttribute("Zloto") >= 1000, "his friend paid too")
	assert(first:GetAttribute("KosztSkrzynki") < second:GetAttribute("KosztSkrzynki"), "the price grows only for who opened")
end

function tests.the_protection_ends_and_can_be_switched_off()
	freshWorld()
	local PLAYER = require("BalanceConfig").PLAYER
	local first = join()
	join()
	PLAYER.choosingSafe = 0
	admin(first, "level", 1)
	assert(first:GetAttribute("Choosing") and not require("Moby").isSafe(first))
	PLAYER.safeAfterChoosing = 60
	find.LevelUp.OnServerEvent:Fire(first, 1)
	assert(not require("Moby").isSafe(first), "closing the window gave him more time")
end

function tests.the_pause_follows_who_is_on_the_server()
	freshWorld()
	local Moby = require("Moby")
	local first = join()
	admin(first, "level", 1)
	assert(Moby.pauza, "alone the game waits for him")
	local second = join()
	assert(not Moby.pauza and Moby.isSafe(first), "a friend has joined and the game still stands")
	table.remove(world.players, 2)
	SERVICES.Players.PlayerRemoving:Fire(second)
	assert(Moby.pauza, "he is alone again")
	find.LevelUp.OnServerEvent:Fire(first, 1)
	assert(not Moby.pauza and not Moby.isSafe(first), "alone nobody needs protection")
end

function tests.every_player_has_his_own_color()
	freshWorld()
	local COLORS = require("PlayerColors").COLORS
	local function outline(player): any
		return player.Character:FindFirstChild("PlayerOutline")
	end
	local players = {}
	for i = 1, 4 do
		players[i] = join()
		assert(players[i]:GetAttribute("PlayerColor") == COLORS[i] and outline(players[i]).OutlineColor == COLORS[i], i)
	end
	newLife(players[2])
	assert(outline(players[2]).OutlineColor == COLORS[2], "another color after a death")
	table.remove(world.players, 3)
	SERVICES.Players.PlayerRemoving:Fire(players[3])
	assert(join():GetAttribute("PlayerColor") == COLORS[3], "the free color was not used")
	assert(join():GetAttribute("PlayerColor") == COLORS[1], "a fifth player has no color")
end

function tests.no_shooting_stops_only_new_attacks()
	freshWorld()
	local player = join()
	local e = enemy(9, 0)
	run(2 / 60) -- the cut has begun
	admin(player, "przelacz", "NoShooting")
	run(3)
	assert(#e.hits == 1, #e.hits)
	admin(player, "przelacz", "NoShooting")
	run(0.5)
	assert(#e.hits == 2, #e.hits)
end

function tests.the_odds_list_knows_the_weapons()
	freshWorld()
	local player = join()
	local function odds()
		local sum, groups = 0, {}
		for _, group in require("LootOdds").list(player) do
			sum += tonumber(string.match(group.chance, "[%d%.]+")) :: number
			groups[group.name] = {}
			for _, card in group.cards do
				groups[group.name][card.name] = card
			end
		end
		near(sum, 100, 0.01)
		return groups
	end
	local groups = odds()
	assert(groups["New weapon"].Clock and not groups["New weapon"].Scythe, "the clock is not a new weapon")
	assert(string.find(groups.Uncommon.Scythe.text, "damage") and not groups.Uncommon.Clock)
	local PlayerStats = require("PlayerStats")
	PlayerStats.addCard(player, "Clock", 1, {})
	PlayerStats.addCard(player, "Spear", 1, {})
	groups = odds()
	assert(groups["New weapon"].Cards and not groups["New weapon"].Clock and groups.Uncommon.Clock)
	PlayerStats.addCard(player, "Cards", 1, {})
	groups = odds()
	assert(not groups["New weapon"] and groups.Uncommon.Cards, "he has four weapons, there is no place for another")
end

function tests.nobody_gets_more_than_four_weapons()
	freshWorld()
	local player = join()
	local UPGRADES = require("BalanceConfig").UPGRADES
	for _ = 1, 300 do
		admin(player, "level", 1)
		local pick = 1
		for i, card in window() do
			pick = if UPGRADES[card.id].weapon then i else pick
		end
		find.LevelUp.OnServerEvent:Fire(player, pick)
	end
	local weapons = loadout(player).weapons
	assert(#weapons == 4, #weapons)
	for _, weapon in weapons do
		assert(weapon.level == 10 and weapon.icon == weapon.id, `{weapon.id} {weapon.level}`)
	end
end

function tests.every_weapon_can_be_the_first_one_and_kills()
	for weapon, config in require("Config") do
		freshWorld()
		require("BalanceConfig").LEVELS.startWeapon = weapon
		local player = join()
		local slime = enemy(9, 0, 10)
		run(1.5)
		assert(slime.hp <= 0 and #slime.hits == math.ceil(10 / config.damage) and slime.hits[1].weapon == weapon, weapon)
		assert(looks(weapon) >= 1 and player:GetAttribute("Zabite") == 1 and loadout(player).weapons[1].id == weapon)
	end
end

function tests.cards_for_bounces_and_pierce_work()
	for weapon, stat in { Shuriken = "bounces", Cards = "pierce", Revolver = "bounces" } do
		freshWorld()
		require("BalanceConfig").LEVELS.startWeapon = weapon
		local player = join()
		require("PlayerStats").addCard(player, weapon, 3, { stat }) -- 2 of them on an epic card
		local line = {}
		for i = 1, 5 do
			line[i] = enemy(4 + 5 * i, 0)
		end
		run(0.6)
		local config = require("Config")[weapon]
		local last = 3 + (config.bounces or config.pierce) -- a revolver has one bounce without any card
		for i, e in line do
			assert(#e.hits == (if i <= last then 1 else 0), `{weapon}, enemy {i}: {#e.hits} hits`)
		end
	end
end

function tests.a_dead_player_does_not_attack_and_a_new_life_starts_again()
	freshWorld()
	onlyWeapons("Scythe", "Clock")
	local player = join()
	take(player, "Clock")
	take(player, "Scythe")
	local e = enemy(9, 0)
	player.Character:FindFirstChildOfClass("Humanoid").Health = 0
	run(3)
	assert(#e.hits == 0)
	newLife(player)
	local weapons = loadout(player).weapons
	assert(#weapons == 1 and weapons[1].id == "Scythe" and weapons[1].level == 1)
	run(1)
	assert(#e.hits == 1 and looks("Clock") == 0)
end

function tests.the_first_card_of_a_weapon_gives_only_the_weapon()
	freshWorld()
	onlyWeapons("Scythe", "Clock")
	local UPGRADES = require("BalanceConfig").UPGRADES
	for id, entry in UPGRADES do
		if not entry.weapon then
			UPGRADES[id] = nil -- a scroll on the way to the clock would change how often he attacks
		end
	end
	local player = join()
	local seen
	for _ = 1, 500 do
		admin(player, "level", 1)
		local pick = 1
		for i, card in window() do
			if card.id == "Clock" then
				seen, pick = card, i
			end
		end
		find.LevelUp.OnServerEvent:Fire(player, pick)
		if seen then
			break
		end
	end
	assert(seen.typ == "bron" and seen.level == 1 and seen.rarity == nil and seen.tytul == "Clock" and seen.icon == "Clock")
	assert(seen.opis == UPGRADES.Clock.text)
	local e = enemy(12, 0)
	run(1)
	assert(looks("Clock") == 1 and #e.hits == 2, #e.hits) -- once by the scythe, once by the clock
end

function tests.better_cards_give_more_and_only_to_their_weapon()
	freshWorld()
	local player = join()
	local PlayerStats, config = require("PlayerStats"), require("BalanceConfig")
	config.PLAYER.critChance = 0
	PlayerStats.addCard(player, "Clock", 1, {})
	PlayerStats.addCard(player, "Clock", 4, { "damage", "projectiles", "size" })
	local e = enemy(9, 0)
	run(0.3)
	assert(looks("Scythe") == 1 and looks("Clock") == 1)
	local clock
	for _, message in find.WeaponEvents.sent do
		clock = if message[2].weapon == "Clock" then message[2] else clock
	end
	assert(#clock.clocks == 3, #clock.clocks) -- 1 + 2 from a legendary card
	near(clock.radius, 9 * 1.3)
	run(0.5)
	for _, hit in e.hits do
		assert(math.abs(hit.damage - 16) < 1e-6 or math.abs(hit.damage - 16 * 1.6) < 1e-6, hit.damage)
	end
	near(e.hits[1].damage, 16) -- the scythe is faster
end

function tests.scrolls_help_every_weapon()
	freshWorld()
	local player = join()
	require("BalanceConfig").PLAYER.critChance = 0
	require("PlayerStats").addCard(player, "Damage", 4, { "damage" })
	require("PlayerStats").addCard(player, "Projectiles", 2, { "projectiles" })
	require("PlayerStats").addCard(player, "Clock", 1, {})
	local e = enemy(9, 0)
	run(1)
	near(e.hits[1].damage, 16 * 1.3)
	for _, message in find.WeaponEvents.sent do
		assert(message[2].weapon ~= "Clock" or #message[2].clocks == 2)
	end
end

function tests.percents_of_scrolls_come_from_the_base_and_add_up()
	freshWorld()
	local player = join()
	local PlayerStats, config = require("PlayerStats"), require("BalanceConfig")
	local function total(stat: string)
		return function()
			return PlayerStats.total(player, stat)
		end
	end
	-- [scroll] = { what it changes, what its percent is taken from (nil = it gives a number) }
	local SCROLLS: { [string]: any } = {
		Damage = { PlayerStats.damage, 1 },
		AttackSpeed = { PlayerStats.attackSpeed, 1 },
		CritChance = { PlayerStats.critChance, 1 }, -- all his hits: he starts with 0 and the scrolls simply add to it
		CritDamage = { PlayerStats.critDamage, config.PLAYER.critDamage },
		MoveSpeed = { PlayerStats.moveSpeed, 1 },
		Size = { PlayerStats.size, 1 },
		Armor = { PlayerStats.armor, 1 }, -- all the damage that enemies do to him
		Gold = { PlayerStats.gold, 1 },
		Exp = { total("exp"), 1 },
		Difficulty = { total("difficulty"), 1 },
		Luck = { total("luck"), 1 },
		Projectiles = { PlayerStats.projectiles },
		MaxHP = { PlayerStats.maxHealth },
		Shield = { total("shield") },
		Regeneration = { total("regen") },
		Lifesteal = { total("lifesteal") },
	}
	for id, entry in config.UPGRADES do
		if not entry.weapon then
			local scroll = SCROLLS[id]
			assert(scroll, id .. " is not in this test")
			local stat, values = next(entry.stats)
			local isPercent = string.find(config.describeCard(entry, 4, { stat }), "%", 1, true) ~= nil
			assert(isPercent == (scroll[2] ~= nil), id .. (if isPercent then " has nothing to take a percent of" else " gives a number"))
			PlayerStats.reset(player)
			local before, added = scroll[1](player), 0
			for _, quality in { 2, 4, 2 } do
				PlayerStats.addCard(player, id, quality, { stat })
				added += values[quality] * (scroll[2] or 1)
				near(scroll[1](player) - before, added)
			end
		end
	end
end

function tests.fifteen_percent_and_ten_more_make_sixteen_and_a_half() -- the example of the owner
	freshWorld()
	local player = join()
	local PlayerStats, config = require("PlayerStats"), require("BalanceConfig")
	config.PLAYER.critDamage = 0.15
	config.UPGRADES.CritDamage.stats.critDamage[1] = 0.1
	config.UPGRADES.Scythe.stats.critDamage[1] = 0.1
	assert(config.describeCard(config.UPGRADES.Scythe, 1, { "critDamage" }) == "+10% crit damage")
	PlayerStats.addCard(player, "CritDamage", 1, { "critDamage" })
	near(PlayerStats.critDamage(player), 0.165)
	near(PlayerStats.critDamage(player, "Scythe"), 0.165)
	PlayerStats.addCard(player, "Scythe", 1, { "critDamage" })
	near(PlayerStats.critDamage(player), 0.165)
	near(PlayerStats.critDamage(player, "Scythe"), 0.18)
end

function tests.crit_chance_starts_from_zero_and_is_simply_added()
	freshWorld()
	local player = join()
	local PlayerStats, config = require("PlayerStats"), require("BalanceConfig")
	assert(PlayerStats.critChance(player, "Scythe") == 0)
	for _ = 1, 5000 do
		local damage, crit = PlayerStats.rollDamage(player, 16, "Scythe")
		assert(damage == 16 and not crit)
	end
	assert(config.describeCard(config.UPGRADES.CritChance, 2, { "critChance" }) == "+7% crit chance")
	PlayerStats.addCard(player, "CritChance", 2, { "critChance" })
	PlayerStats.addCard(player, "CritChance", 2, { "critChance" })
	near(PlayerStats.critChance(player), 0.14)
	-- an item gives it to all his weapons, a card of the scythe only to the scythe
	local item = config.ITEMS[1]
	item.critChance, item.text = 0.05, "+{critChance} crit chance"
	assert(config.describe(item) == "+5% crit chance")
	PlayerStats.addItem(player, item.id)
	assert(config.describeCard(config.UPGRADES.Scythe, 4, { "critChance" }) == "+20% crit chance")
	PlayerStats.addCard(player, "Scythe", 4, { "critChance" })
	near(PlayerStats.critChance(player), 0.19)
	near(PlayerStats.critChance(player, "Clock"), 0.19)
	near(PlayerStats.critChance(player, "Scythe"), 0.39)
end

function tests.scrolls_items_and_weapon_cards_make_one_sum()
	freshWorld()
	local player = join()
	local PlayerStats, config = require("PlayerStats"), require("BalanceConfig")
	-- [stat] = { what counts it, its base, the scroll, how many bases he has at the start (1) }
	local STATS: { [string]: any } = {
		damage = { PlayerStats.damage, 1, "Damage" },
		attackSpeed = { PlayerStats.attackSpeed, 1, "AttackSpeed" },
		size = { PlayerStats.size, 1, "Size" },
		critChance = { PlayerStats.critChance, 1, "CritChance", 0 },
		critDamage = { PlayerStats.critDamage, config.PLAYER.critDamage, "CritDamage" },
	}
	local item = config.ITEMS[1] -- gives all of them now
	for stat in STATS do
		item[stat] = 0.4
	end
	for stat, x in STATS do
		local count, base, scroll = x[1], x[2], x[3]
		PlayerStats.reset(player)
		local everyone = x[4] or 1
		for _, quality in { 1, 4, 1 } do
			PlayerStats.addCard(player, scroll, quality, { stat })
			PlayerStats.addItem(player, item.id)
			everyone += config.UPGRADES[scroll].stats[stat][quality] + 0.4
		end
		PlayerStats.addCard(player, "Scythe", 2, { stat })
		PlayerStats.addCard(player, "Scythe", 4, { stat })
		local own = config.UPGRADES.Scythe.stats[stat][2] + config.UPGRADES.Scythe.stats[stat][4]
		near(count(player), base * everyone)
		near(count(player, "Clock"), base * everyone)
		near(count(player, "Scythe"), base * (everyone + own))
	end
end

function tests.a_real_attack_uses_the_one_sum()
	freshWorld()
	local player = join()
	local PlayerStats, config = require("PlayerStats"), require("BalanceConfig")
	config.PLAYER.critChance = 0
	PlayerStats.addCard(player, "Damage", 4, { "damage" }) -- 30%
	PlayerStats.addCard(player, "AttackSpeed", 1, { "attackSpeed" }) -- 8%
	PlayerStats.addItem(player, "Korona") -- 60% damage
	PlayerStats.addItem(player, "Klepsydra") -- 9% attack speed
	PlayerStats.addCard(player, "Scythe", 4, { "damage", "attackSpeed" }) -- 60% and 30%
	local e = enemy(9, 0)
	run(0.3)
	near(e.hits[1].damage, 16 * (1 + 0.3 + 0.6 + 0.6))
	near(find.WeaponEvents.sent[1][2].cooldown, 1.2 / (1 + 0.08 + 0.09 + 0.3))
	-- the same with every hit a crit
	config.PLAYER.critChance = 1
	PlayerStats.addCard(player, "CritDamage", 4, { "critDamage" }) -- 30% of 2
	PlayerStats.addCard(player, "Scythe", 4, { "critDamage" }) -- 38% of 2
	run(1)
	near(e.hits[2].damage, 40 * 2 * (1 + 0.3 + 0.38))
	assert(e.hits[2].crit == true)
end

function tests.armor_adds_up_to_a_limit()
	freshWorld()
	local player = join()
	local PlayerStats = require("PlayerStats")
	PlayerStats.addCard(player, "Armor", 1, { "armor" })
	PlayerStats.addCard(player, "Armor", 1, { "armor" })
	near(PlayerStats.armor(player), 0.1)
	PlayerStats.addItem(player, "Tarcza")
	PlayerStats.addItem(player, "Tarcza")
	near(PlayerStats.armor(player), 0.26)
	for _ = 1, 20 do
		PlayerStats.addCard(player, "Armor", 4, { "armor" })
	end
	near(PlayerStats.armor(player), 0.8)
end

function tests.items_say_what_they_give()
	freshWorld()
	local config = require("BalanceConfig")
	local texts = {}
	for _, item in config.ITEMS do
		texts[item.id] = config.describe(item)
		for stat, value in item do
			if type(value) == "number" then
				assert(string.find(item.text, "{" .. stat, 1, true), `{item.id} does not say {stat}`)
			end
		end
	end
	assert(texts.Klepsydra == "Weapons attack 9% faster" and texts.Korona == "+60% damage, +60% gold" and texts.Tarcza == "-8% damage taken")
end

function tests.lifesteal_is_hp_for_a_hundred_hits()
	freshWorld()
	local player = join()
	local PlayerStats, config = require("PlayerStats"), require("BalanceConfig")
	assert(config.describeCard(config.UPGRADES.Lifesteal, 1, { "lifesteal" }) == "+5 HP per 100 hits")
	local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
	local function healed(hits: number): number
		humanoid.MaxHealth, humanoid.Health = 1e6, 1000
		local e = enemy(9, 0, 1e9)
		for _ = 1, hits do
			PlayerStats.hit(player, e, 1)
		end
		return humanoid.Health - 1000
	end
	assert(healed(100) == 0)
	PlayerStats.addCard(player, "Lifesteal", 1, { "lifesteal" })
	PlayerStats.addCard(player, "Lifesteal", 4, { "lifesteal" })
	near(healed(40000), 8000, 500) -- 20 for 100 hits; chance decides about each hit
	config.UPGRADES.Lifesteal.stats.lifesteal[1] = 185
	assert(healed(100) == 200) -- always 2 HP
end

function tests.the_size_scroll_makes_every_weapon_bigger()
	freshWorld()
	local player = join()
	local PlayerStats = require("PlayerStats")
	PlayerStats.addCard(player, "Clock", 1, {})
	PlayerStats.addCard(player, "Clock", 4, { "size" })
	PlayerStats.addCard(player, "Size", 4, { "size" })
	PlayerStats.addCard(player, "Size", 1, { "size" })
	near(PlayerStats.size(player), 1.32)
	enemy(9, 0)
	run(0.3)
	local scythe = require("Weapons").Config.Scythe
	for _, message in find.WeaponEvents.sent do
		local look = message[2]
		if look.weapon == "Clock" then
			near(look.radius, 9 * (1.3 + 0.32))
		elseif look.weapon == "Scythe" then
			near(look.reach or scythe.reach * look.size, scythe.reach * 1.32)
		end
	end
	assert(looks("Scythe") >= 1 and looks("Clock") >= 1)
end

function tests.every_text_of_the_weapon_cards_can_be_read()
	freshWorld()
	local config = require("BalanceConfig")
	local report = {}
	for id, entry in config.UPGRADES do
		if entry.weapon then
			assert(#entry.text > 0 and #entry.text <= 45 and require("Weapons").Config[id], id) -- longer ones get small letters
			for stat, values in entry.stats do
				assert(#values == #config.CARD_RARITIES, stat)
				for quality, value in values do
					local text = config.describeCard(entry, quality, { stat })
					assert(value == 0 or string.match(text, "^%+%d[%d%.]*%%? %a[%a ]*$"), text)
					table.insert(report, text)
				end
			end
		end
	end
	table.sort(report)
	print(table.concat(report, " | "))
end

function tests.the_balance_panel_changes_the_weapons()
	freshWorld()
	local player = join()
	local events = find.BalanceEvents
	events.OnServerEvent:Fire(player, "hello")
	local list
	for _, message in events.sent do
		list = if message[2] == "list" then message[3] else list
	end
	local pages, byId = {}, {}
	for _, stat in list do
		byId[stat.id] = stat
		if stat.category == "WEAPONS" then
			pages[stat.page] = (pages[stat.page] or 0) + 1
			assert(stat.label ~= string.upper(string.match(stat.id, "%w+$") :: string) or stat.label == "DAMAGE" or stat.label == "REACH" or stat.label == "RADIUS" or stat.label == "BOUNCES", stat.id .. " has no name")
		end
	end
	for weapon, count in { SCYTHE = 5, CLOCK = 10, SPEAR = 7, SHURIKEN = 10, CARDS = 9, BOULDERS = 9, REVOLVER = 12, BOOMERANG = 8 } do
		assert(pages[weapon] == count, `{weapon} has {pages[weapon]}`)
	end
	assert(byId["Upgrades/Clock/size/4"].page == "WEAPON CARDS" and byId["Upgrades/Clock/size/4"].label == "SIZE, LEGENDARY")
	local start = byId["Levels/startWeapon"]
	assert(start.value == "Scythe" and table.concat(start.options, ",") == "Boomerang,Boulders,Cards,Clock,Flask,Revolver,Scythe,Shuriken,Spear" and start.names[4] == "CLOCK")

	events.OnServerEvent:Fire(player, "set", { ["Weapons/Scythe/damage"] = 50, ["Weapons/Scythe/arc"] = 9999, ["Levels/startWeapon"] = "Clock" })
	local config = require("Weapons").Config
	assert(config.Scythe.damage == 50 and config.Scythe.arc == 360)
	local e = enemy(9, 0)
	run(0.5)
	near(e.hits[1].damage, 50)
	newLife(player)
	assert(loadout(player).weapons[1].id == "Clock")
	events.OnServerEvent:Fire(player, "set", { ["Levels/startWeapon"] = "Banana", ["Weapons/Clock/count"] = "many" })
	assert(require("BalanceConfig").LEVELS.startWeapon == "Clock" and config.Clock.count == 1)
end

function tests.the_pause_of_the_panel_stops_the_weapons()
	freshWorld()
	local player = join()
	local e = enemy(9, 0)
	find.BalanceEvents.OnServerEvent:Fire(player, "pause", true)
	run(2)
	assert(#e.hits == 0)
	find.BalanceEvents.OnServerEvent:Fire(player, "pause", false)
	run(0.5)
	assert(#e.hits == 1)
end

function tests.a_player_who_leaves_takes_his_attacks_with_him()
	freshWorld()
	local first, second = join(), join()
	second.Character.HumanoidRootPart.Position = Vector3.new(200, 3, 0)
	local e = enemy(9, 0)
	run(2 / 60)
	table.remove(world.players, 1)
	SERVICES.Players.PlayerRemoving:Fire(first)
	run(2)
	assert(#e.hits == 0 and looks("Scythe") == 1)
	local other = enemy(209, 0)
	run(1)
	assert(#other.hits == 1 and other.hits[1].player == second)
end

function tests.many_levels_do_not_break_anything()
	freshWorld()
	local player = join()
	onlyWeapons("Clock", "Scythe", "Spear", "Cards")
	local PlayerStats = require("PlayerStats")
	for _, weapon in { "Clock", "Scythe", "Spear", "Cards" } do
		take(player, weapon, 10 - PlayerStats.cardLevel(player, weapon)) -- some of them may have come on the way
	end
	assert(PlayerStats.cardLevel(player, "Clock") == 10 and PlayerStats.cardLevel(player, "Scythe") == 10)
	for i = 1, 40 do
		enemy(math.cos(i) * (6 + i % 12), math.sin(i) * (6 + i % 12), 400)
	end
	run(20)
	local alive = 0
	for _, e in world.enemies do
		alive += if e.hp > 0 then 1 else 0
	end
	assert(alive == 0, alive .. " are alive")
end

local function standAt(player, vase)
	player.Character.HumanoidRootPart.Position = vase.Position + Vector3.new(3, 0, 0)
end
function tests.vases_stand_on_the_map_and_give_gold_or_exp()
	freshWorld()
	local player = join()
	local folder, Vases, config = workspace.Vases, require("Vases"), require("BalanceConfig").VASES
	local all = folder:GetChildren()
	assert(#all == 6, #all .. " vases")
	for i, a in all do
		near(a.Position.Y, 1.9)
		assert(a.Button:FindFirstChildOfClass("ProximityPrompt").MaxActivationDistance == config.openDistance)
		for k, b in all do
			assert(i == k or (a.Position - b.Position).Magnitude >= 8, "two vases in one place")
		end
	end
	-- too far, then a pause: nothing happens
	player.Character.HumanoidRootPart.Position = all[1].Position + Vector3.new(30, 0, 0)
	Vases.running.open(player, all[1])
	assert(all[1].Parent == folder, "opened from far away")
	standAt(player, all[1])
	require("Moby").pauza = true
	Vases.running.open(player, all[1])
	assert(all[1].Parent == folder, "opened in a pause")
	require("Moby").pauza = false
	-- gold, only once
	config.goldChance = 1
	Vases.running.open(player, all[1])
	local gold = player:GetAttribute("Zloto")
	assert(all[1].Parent == nil and gold >= 5 and gold <= 10 and #world.drops == 0, "gold " .. gold)
	assert(#world.coins == 1 and world.coins[1].player == player and world.coins[1].count == gold, "no golden coins")
	Vases.running.open(player, all[1])
	assert(player:GetAttribute("Zloto") == gold and #find.VaseEvents.sent == 1, "opened twice")
	-- exp: a quarter of 10 is 3 crystals with 1
	config.goldChance = 0
	standAt(player, all[2])
	Vases.running.open(player, all[2])
	assert(#world.drops == 1 and world.drops[1].exp == 1 and world.drops[1].count == 3, "wrong exp")
	assert(player:GetAttribute("Zloto") == gold and find.VaseEvents.sent[2][5] == 0)
	-- the broken ones do not come back, also when the panel changes the number
	Vases.running.refresh()
	assert(#folder:GetChildren() == 4)
	config.count = 9
	Vases.running.refresh()
	assert(#folder:GetChildren() == 7)
	config.count = 3
	Vases.running.refresh()
	assert(#folder:GetChildren() == 1)
end
local function atTotem(player, totem, away: number?)
	player.Character.HumanoidRootPart.Position = totem.CFrame * Vector3.new(away or 4, 3 - totem.Size.Y / 2, 0)
end
local function promptOf(totem)
	return totem.Button:FindFirstChildOfClass("ProximityPrompt")
end
function tests.every_clicked_totem_brings_one_more_boss()
	freshWorld()
	local player, friend = join(), join()
	local folder, Totems, Moby = workspace.Totems, require("BossTotems"), require("Moby")
	local click = Totems.running.click
	local all = folder:GetChildren()
	assert(#all == 4 and Moby.extraGolems == 0 and Totems.extraBosses() == 0)
	for i, a in all do
		near((a.CFrame * Vector3.new(0, -a.Size.Y / 2, 0)).Y, 0)
		assert(promptOf(a).ObjectText == "Totem: +1 boss")
		for k, b in all do
			assert(i == k or (a.Position - b.Position).Magnitude >= 40, "two totems next to each other")
		end
		for _, other in { workspace.Vases, workspace.Skrzynki } do
			for _, b in other:GetChildren() do
				assert(((a.Position - b.Position) * Vector3.new(1, 0, 1)).Magnitude >= 8, "a totem in something")
			end
		end
	end
	-- from far away, in a pause and dead: nothing happens
	atTotem(player, all[1], 40)
	click(player, all[1])
	atTotem(player, all[1])
	Moby.pauza = true
	click(player, all[1])
	Moby.pauza = false
	local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
	humanoid.Health = 0
	click(player, all[1])
	humanoid.Health = 100
	click(player, workspace.Vases:GetChildren()[1])
	click(player, nil)
	assert(Moby.extraGolems == 0 and promptOf(all[1]))
	-- once, and nobody else can click it either
	click(player, all[1])
	click(player, all[1])
	atTotem(friend, all[1])
	click(friend, all[1])
	assert(Moby.extraGolems == 1 and not promptOf(all[1]) and all[1].Parent == folder, "clicked twice")
	assert(all[1]:GetAttribute("Clicked") and not all[2]:GetAttribute("Clicked"), "the players do not know which one")
	-- the count is common
	atTotem(friend, all[2])
	click(friend, all[2])
	assert(Moby.extraGolems == 2 and Totems.extraBosses() == 2 and workspace:GetAttribute("BossTotems") == 2)
	-- one of them starts a new life, the run goes on
	newLife(player)
	assert(Totems.extraBosses() == 2)
	-- nobody is alive: everything again
	Moby.NewRun.Event:Fire()
	assert(Moby.extraGolems == 0 and Totems.extraBosses() == 0 and workspace:GetAttribute("BossTotems") == 0)
	local new = folder:GetChildren()
	assert(#new == 4 and not table.find(new, all[3]))
	for _, totem in new do
		atTotem(player, totem)
		click(player, totem)
	end
	atTotem(player, all[3])
	click(player, all[3]) -- an old one
	assert(Moby.extraGolems == 4, Moby.extraGolems)
end
function tests.the_summoner_starts_one_fight_in_a_run()
	freshWorld()
	local player, friend = join(), join()
	local Totems, Moby, bosses = require("BossTotems"), require("Moby"), {}
	local function toSummoner(who): any
		local all = workspace.BossSummon:GetChildren()
		assert(#all == 1)
		who.Character.HumanoidRootPart.Position = all[1].Position + Vector3.new(5, 0, 0)
		return all[1]
	end
	for _, name in { "Vases", "Skrzynki", "Totems" } do
		for _, thing in workspace[name]:GetChildren() do
			assert(((thing.Position - toSummoner(player).Position) * Vector3.new(1, 0, 1)).Magnitude >= 10, "in " .. name)
		end
	end
	local summoner = toSummoner(player)
	local function blow() -- the sword hits the rock
		local waiting = world.delayed
		world.delayed = {}
		for _, about in waiting do
			if about.seconds == require("BossSummonConfig").bossAfter then
				about.callback()
			end
		end
	end
	world.press(player, summoner.Button) -- there is no boss here
	assert(summoner:GetAttribute("State") == "summoning")
	blow()
	assert(summoner:GetAttribute("State") == "ready")
	find.BoneKing = "BoneKing"
	MODULES.BoneKing = function()
		return { spawn = function(position, index, total)
			table.insert(bosses, total)
			return true
		end }
	end
	for i, totem in workspace.Totems:GetChildren() do
		atTotem(friend, totem)
		Totems.running.click(friend, totem)
	end
	toSummoner(friend)
	friend.Character:FindFirstChildOfClass("Humanoid").Health = 0
	world.press(friend, summoner.Button)
	friend.Character:FindFirstChildOfClass("Humanoid").Health = 100
	local third = join()
	toSummoner(third)
	Moby.pauza = true
	world.press(third, summoner.Button)
	Moby.pauza = false
	blow()
	assert(#bosses == 0, "dead or in a pause")
	local fourth = join()
	toSummoner(fourth)
	world.press(fourth, summoner.Button)
	world.press(fourth, summoner.Button)
	blow()
	assert(#bosses == 5 and bosses[1] == 5 and summoner:GetAttribute("State") == "used", #bosses .. " bosses")
	Moby.NewRun.Event:Fire()
	local new = toSummoner(fourth)
	assert(new ~= summoner and new:GetAttribute("State") == "ready")
	world.press(fourth, new.Button)
	blow()
	assert(#bosses == 6 and bosses[6] == 1, "totems of the last run still count")
	find.BoneKing = nil
end
function tests.the_panel_changes_the_totems()
	freshWorld()
	local player = join()
	local folder, Totems, Moby = workspace.Totems, require("BossTotems"), require("Moby")
	local first = folder:GetChildren()[1]
	atTotem(player, first)
	Totems.running.click(player, first)
	find.BalanceEvents.OnServerEvent:Fire(player, "set", { ["Totems/count"] = 7, ["Totems/bosses"] = 2, ["Totems/openDistance"] = 15 })
	assert(#folder:GetChildren() == 7 and Moby.extraGolems == 2, #folder:GetChildren() .. " " .. Moby.extraGolems)
	for _, totem in folder:GetChildren() do
		assert(totem == first or promptOf(totem).ObjectText == "Totem: +2 bosses" and promptOf(totem).MaxActivationDistance == 15)
	end
	run(1)
	find.BalanceEvents.OnServerEvent:Fire(player, "set", { ["Totems/count"] = 0 })
	assert(#folder:GetChildren() == 1 and first.Parent == folder and Moby.extraGolems == 2, "a clicked one is gone")
end
function tests.gold_and_exp_of_a_vase_stay_in_the_range()
	freshWorld()
	local Vases, seen = require("Vases"), {}
	local random = Random.new(1)
	for _ = 1, 2000 do
		seen[Vases.gold(random)] = true
	end
	for i = 1, 20 do
		assert((seen[i] == true) == (i >= 5 and i <= 10), i .. " gold")
	end
	for level = 0, 200 do
		local need = 5 + 5 * level
		local exp, count = Vases.crystals(need)
		assert(count >= 1 and count <= 4 and exp >= 1 and math.abs(exp * count - need * 0.25) <= 2.5, "level " .. level)
	end
end

local function golem(x: number, z: number): any
	local e = enemy(x, z, 10)
	e.kind = "Golem"
	return e
end
local function closeChest(player)
	find.Lup.OnServerEvent:Fire(player, "zabierz")
end
function tests.every_killed_boss_leaves_one_free_chest()
	freshWorld()
	local player = join()
	local Moby = require("Moby")
	Moby.obrazenia(enemy(100, 0, 1), 5, player)
	assert(#chests("Free") == 0, "a slime left a chest")
	-- three at once in one place, one of them killed by nobody
	for i = 1, 3 do
		local boss = golem(100, 40)
		Moby.obrazenia(boss, 5, player)
		assert(#chests("Free") == i - 1, "it is still alive")
		Moby.obrazenia(boss, 50, if i < 3 then player else nil)
		Moby.obrazenia(boss, 50, player)
		assert(#chests("Free") == i, #chests("Free"))
	end
	local free = chests("Free")
	for i, a in free do
		local away = ((a.Position - Vector3.new(100, 0, 40)) * Vector3.new(1, 0, 1)).Magnitude
		assert(away >= 4.9 and away < 20, "so far from the boss: " .. away)
		for k, b in free do
			assert(i == k or (a.Position - b.Position).Magnitude >= 6, "two chests in one place")
		end
	end
	assert(#chests("Paid") == 3, "they count as the chests of the map")
	find.BalanceEvents.OnServerEvent:Fire(player, "set", { ["Chests/count"] = 2, ["Chests/openDistance"] = 12 })
	run(0.1)
	assert(#chests("Free") == 3 and #chests("Paid") == 2, "the panel took a free chest")
	assert(free[1]:FindFirstChildOfClass("ProximityPrompt").MaxActivationDistance == 12)
end
function tests.a_free_chest_costs_nothing_and_opens_once()
	freshWorld()
	local player = join()
	local Moby = require("Moby")
	local s = player.Character.HumanoidRootPart
	Moby.obrazenia(golem(100, 40), 50, player)
	local gold, price, chest = player:GetAttribute("Zloto"), player:GetAttribute("KosztSkrzynki"), chests("Free")[1]
	assert(price == 10, price)
	world.press(player, chest)
	assert(#find.Lup.sent == 0 and not chest:GetAttribute("Otwarta"), "opened from far away")
	s.Position = chest.Position + Vector3.new(4, 0, 0)
	Moby.pauza = true
	world.press(player, chest)
	assert(#find.Lup.sent == 0, "opened in a pause")
	Moby.pauza = false
	world.press(player, chest)
	assert(#find.Lup.sent == 1 and chest:GetAttribute("Otwarta") and Moby.pauza, "it did not open")
	world.press(player, chest)
	closeChest(player)
	assert(not Moby.pauza)
	world.press(player, chest)
	assert(#find.Lup.sent == 1, "opened twice")
	assert(player:GetAttribute("Zloto") == gold and player:GetAttribute("KosztSkrzynki") == price, "it was not free")
	assert(#loadout(player).items == 1 and loadout(player).stats.chests == 1)
	-- a paid one still costs, from the first price
	local paid = chests("Paid")[1]
	s.Position = paid.Position + Vector3.new(4, 0, 0)
	if gold < 10 then
		world.press(player, paid)
		assert(#find.Lup.sent == 1, "a paid chest for nothing")
	end
	find.Admin.OnServerEvent:Fire(player, "zloto", 1000)
	world.press(player, paid)
	assert(#find.Lup.sent == 2 and player:GetAttribute("Zloto") == gold + 990 and player:GetAttribute("KosztSkrzynki") == 20)
end
function tests.free_chests_go_away_when_nobody_is_alive()
	freshWorld()
	local first, second = join(), join()
	require("Moby").obrazenia(golem(100, 40), 50, first)
	first.Character:FindFirstChildOfClass("Humanoid").Health = 0
	run(0.1)
	assert(#chests("Free") == 1, "one of them is still alive")
	second.Character:FindFirstChildOfClass("Humanoid").Health = 0
	run(0.1)
	assert(#chests("Free") == 0 and #chests("Paid") == 3)
	newLife(first)
	require("Moby").obrazenia(golem(100, 40), 50, first)
	run(0.1)
	assert(#chests("Free") == 1)
end

local names, failed, report = {}, 0, {}
for name in tests do
	table.insert(names, name)
end
table.sort(names)
for _, name in names do
	local ok, message = xpcall(tests[name], function(problem)
		return tostring(problem) .. "\n" .. debug.traceback()
	end)
	table.insert(report, (if ok then "ok    " else "FAIL  ") .. name .. (if ok then "" else ": " .. tostring(message)))
	failed += if ok then 0 else 1
end
table.insert(report, `{#names - failed} of {#names} tests passed`)
print(table.concat(report, "\n"))
return table.concat(report, "\n")
