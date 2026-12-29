-- ServerScriptService.BalanceConfig: numbers of the player, levels, cards, items, chests and waves of enemies.
-- The rest of the balance: enemies in SSS.Moby (M.RODZAJE and the M. numbers under it), the golem in RS.GolemConfig,
-- crystals in SSS.Kulki, the push of a hit in RS.MovementConfig.
-- During a test the BALANCE button changes all of them (SSS.Balance). What is written here is the default shown there, so
-- a number that should stay for everyone goes here.
-- Distances in studs, times in seconds, 0.1 = 10%.
local GolemConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("GolemConfig"))

local B = {}

B.PLAYER = {
	health = 100, -- max HP at the start of a run
	regen = 0.01, -- part of the max HP that comes back every second (StarterCharacterScripts.Health)
	speed = 16, -- MoveSpeed; he runs RUN_SPEED (RS.MovementConfig) times this
	critChance = 0, -- how often a hit of a weapon is a crit: never, until a card or an item gives him some chance...
	critDamage = 2, -- ...and how many times more damage it does then; percents of cards are counted from this
	shieldDelay = 5, -- the shield starts to come back when nothing has hit him for so many seconds...
	shieldTime = 4, -- ...and an empty one is full again after so many more
	maxArmor = 0.8, -- armor takes away at most this part of the damage
	immunity = 0.3, -- after a hit nothing hurts him this long, except a slam of a golem
	-- only with two or more players, when the game does not stop for his cards or chest window:
	choosingSafe = 15, -- nothing hurts him for so many seconds after the window opens...
	safeAfterChoosing = 1.5, -- ...and at most so long after it closes
}

B.LEVELS = {
	exp = 5, -- the next level needs exp + expPerLevel x level
	expPerLevel = 5,
	cards = 3, -- to choose from after a level; the window has room for 3
	-- REMOVE (this card never comes again), SKIP and SHUFFLE under the cards. In one run each of them works uses times: first
	-- free times for nothing, then for price gold, and each next time for growth times more (20, 40, 80)
	buttons = { uses = 5, free = 2, price = 20, growth = 2 },
	slots = 4, -- a player can have so many different scrolls and as many weapons; the HUD has room for 4 of each
	startWeapon = "Scythe", -- the weapon a run begins with (an id from UPGRADES); without one nobody could kill the first enemy
}

---------------------------------------------------------------- what cards and items can change
-- Both use the same names, and SSS.PlayerStats adds everything up. Parts, 0.1 = 10%:
--   damage, attackSpeed, critChance, critDamage, size (of weapons), speed, gold, luck (better cards and chest items come more
--   often), exp (more crystals), difficulty (more enemies, and they come faster), armor (less damage taken)
-- Numbers: health, shield, regen (HP per second), lifesteal (HP per 100 hits), projectiles, jumps, healPerKill
-- Only from the cards of a weapon: projectileSpeed (a part, like damage), and the numbers bounces (at how many more enemies it jumps)
--   and pierce (through how many enemies it goes before it stops)
-- The cards of a weapon count only for this weapon, scrolls and items for all of them.
-- Every percent is a part of the base, never percentage points, and all percents of one stat only add up, wherever they come from:
-- base x (1 + scrolls + items + cards of the weapon). With 15% +10% makes 16.5%, and one more +10% makes 18%.
-- A stat that is 0 at the start has no base to take a percent of, so it gets a number (shield, lifesteal). critChance too: its
-- 0.07 is "+7% crit chance", simply added, so two of them make 14% of hits a crit.
local PERCENT = {
	damage = true, attackSpeed = true, critChance = true, critDamage = true, size = true, speed = true,
	gold = true, luck = true, exp = true, difficulty = true, armor = true, projectileSpeed = true,
}

---------------------------------------------------------------- cards after a new level
-- Every card has a quality, like items from chests: a better one gives bigger numbers, and a card of a weapon also more
-- different stats at once (stats). chance = how often it comes, out of the sum of all; luck moves it to the better ones.
B.CARD_RARITIES = {
	{ name = "Uncommon", chance = 60, stats = 1, color = Color3.fromRGB(86, 227, 162) },
	{ name = "Rare", chance = 28, stats = 2, color = Color3.fromRGB(70, 140, 255) },
	{ name = "Epic", chance = 10, stats = 2, color = Color3.fromRGB(170, 70, 255) },
	{ name = "Legendary", chance = 2, stats = 3, color = Color3.fromRGB(255, 170, 0) },
}

-- how a card writes what it gives. {damage} is replaced by the number, {projectiles|projectile} by the number with the word in
-- the singular or plural
B.CARD_TEXT = {
	damage = "+{damage} damage",
	attackSpeed = "+{attackSpeed} attack speed",
	critChance = "+{critChance} crit chance",
	critDamage = "+{critDamage} crit damage",
	speed = "+{speed} move speed",
	projectiles = "+{projectiles|projectile}",
	size = "+{size} size",
	projectileSpeed = "+{projectileSpeed} projectile speed",
	bounces = "+{bounces|bounce}",
	pierce = "+{pierce} pierce",
	lifesteal = "+{lifesteal} HP per 100 hits",
	shield = "+{shield} shield",
	armor = "-{armor} damage taken",
	health = "+{health} max HP",
	regen = "+{regen} HP per second",
	gold = "+{gold} gold from enemies",
	exp = "+{exp} crystals from enemies",
	difficulty = "+{difficulty} enemies, coming {difficulty} faster",
	luck = "+{luck} luck: better cards and items",
}

-- The cards themselves. stats = what they give, one number for each quality; 0 = the card never comes in this quality.
-- max = how many times a player can take it; icon = its picture (RS.GameIcons).
-- These are the scrolls: each one gives a player a single stat, for all his weapons.
-- weapon = true is a card of a weapon: the first one gives the weapon, the next ones make only this weapon better.
-- text = what the weapon does, for the first card; words = its own way to write a stat, instead of the one in CARD_TEXT.
B.UPGRADES = {
	Damage = { name = "Damage", icon = "Damage", max = 99, stats = { damage = { 0.1, 0.15, 0.2, 0.3 } } },
	AttackSpeed = { name = "Attack Speed", icon = "AttackSpeed", max = 99, stats = { attackSpeed = { 0.08, 0.12, 0.16, 0.24 } } },
	CritChance = { name = "Crit Chance", icon = "CritChance", max = 99, stats = { critChance = { 0.05, 0.07, 0.1, 0.15 } } },
	CritDamage = { name = "Crit Damage", icon = "CritDamage", max = 99, stats = { critDamage = { 0.1, 0.15, 0.2, 0.3 } } },
	MoveSpeed = { name = "Move Speed", icon = "MoveSpeed", max = 99, stats = { speed = { 0.05, 0.07, 0.1, 0.15 } } },
	Projectiles = { name = "Projectiles", icon = "Projectiles", max = 5, stats = { projectiles = { 0, 1, 2, 3 } } },
	Size = {
		name = "Size", icon = "Size", max = 99, words = { size = "+{size} size of all weapons" },
		stats = { size = { 0.08, 0.12, 0.16, 0.24 } },
	},
	Lifesteal = { name = "Lifesteal", icon = "Lifesteal", max = 99, stats = { lifesteal = { 5, 7, 10, 15 } } },
	Shield = { name = "Shield", icon = "Shield", max = 99, stats = { shield = { 10, 15, 20, 30 } } },
	Armor = { name = "Armor", icon = "Armor", max = 99, stats = { armor = { 0.05, 0.07, 0.1, 0.15 } } },
	MaxHP = { name = "Max HP", icon = "MaxHP", max = 99, stats = { health = { 20, 30, 40, 60 } } },
	Regeneration = { name = "Regeneration", icon = "Regeneration", max = 99, stats = { regen = { 0.5, 0.75, 1, 1.5 } } },
	Gold = { name = "Gold", icon = "Gold", max = 99, stats = { gold = { 0.15, 0.2, 0.3, 0.45 } } },
	Exp = { name = "Exp", icon = "Exp", max = 99, stats = { exp = { 0.1, 0.15, 0.2, 0.3 } } },
	Difficulty = { name = "Difficulty", icon = "Difficulty", max = 99, stats = { difficulty = { 0.1, 0.15, 0.2, 0.3 } } },
	Luck = { name = "Luck", icon = "Luck", max = 99, stats = { luck = { 0.1, 0.15, 0.2, 0.3 } } },

	-- weapons; what they do is in SSS.Weapons, their numbers without cards in SSS.Weapons.Config
	Scythe = {
		name = "Scythe", icon = "Scythe", weapon = true, max = 10,
		text = "One fast cut through everyone in front of you",
		stats = {
			damage = { 0.2, 0.3, 0.4, 0.6 }, attackSpeed = { 0.1, 0.15, 0.2, 0.3 }, size = { 0.1, 0.15, 0.2, 0.3 },
			critChance = { 0.05, 0.08, 0.12, 0.2 }, critDamage = { 0.13, 0.2, 0.25, 0.38 },
		},
	},
	Clock = {
		name = "Clock", icon = "Clock", weapon = true, max = 10,
		text = "Opens among enemies and cuts everyone inside",
		words = { projectiles = "+{projectiles|clock}" },
		stats = {
			damage = { 0.2, 0.3, 0.4, 0.6 }, attackSpeed = { 0.1, 0.15, 0.2, 0.3 }, size = { 0.1, 0.15, 0.2, 0.3 },
			projectiles = { 1, 1, 1, 2 },
		},
	},
	Spear = {
		name = "Spear", icon = "Spear", weapon = true, max = 10,
		text = "Stabs through everyone in a line",
		words = { projectiles = "+{projectiles|spear}" },
		stats = {
			damage = { 0.2, 0.3, 0.4, 0.6 }, attackSpeed = { 0.1, 0.15, 0.2, 0.3 }, size = { 0.1, 0.15, 0.2, 0.3 },
			projectiles = { 1, 1, 1, 2 }, critChance = { 0.05, 0.08, 0.12, 0.2 }, critDamage = { 0.13, 0.2, 0.25, 0.38 },
		},
	},
	Shuriken = {
		name = "Shuriken", icon = "Shuriken", weapon = true, max = 10,
		text = "Flies at the nearest enemy and hits one",
		words = { projectiles = "+{projectiles|shuriken}" },
		stats = {
			damage = { 0.2, 0.3, 0.4, 0.6 }, attackSpeed = { 0.1, 0.15, 0.2, 0.3 }, bounces = { 1, 1, 2, 3 },
			projectiles = { 1, 1, 1, 2 }, critChance = { 0.05, 0.08, 0.12, 0.2 }, critDamage = { 0.13, 0.2, 0.25, 0.38 },
		},
	},
	Cards = {
		name = "Cards", icon = "Cards", weapon = true, max = 10,
		text = "Flying card that cuts killed enemies in half",
		words = { projectiles = "+{projectiles|card}" },
		stats = {
			damage = { 0.2, 0.3, 0.4, 0.6 }, attackSpeed = { 0.1, 0.15, 0.2, 0.3 }, size = { 0.1, 0.15, 0.2, 0.3 },
			pierce = { 1, 1, 2, 3 }, projectiles = { 1, 1, 1, 2 },
			critChance = { 0.05, 0.08, 0.12, 0.2 }, critDamage = { 0.13, 0.2, 0.25, 0.38 },
		},
	},
	Flask = {
		name = "Acid Flask", icon = "Flask", weapon = true, max = 10,
		text = "Breaks in a crowd and leaves a puddle of acid",
		words = { projectiles = "+{projectiles|flask}" },
		stats = {
			damage = { 0.2, 0.3, 0.4, 0.6 }, attackSpeed = { 0.1, 0.15, 0.2, 0.3 }, size = { 0.1, 0.15, 0.2, 0.3 },
			projectiles = { 1, 1, 1, 2 }, critChance = { 0.05, 0.08, 0.12, 0.2 }, critDamage = { 0.13, 0.2, 0.25, 0.38 },
		},
	},
	Revolver = {
		name = "Revolver", icon = "Revolver", weapon = true, max = 10,
		text = "One gun, its bullets jump between enemies",
		words = { projectiles = "+{projectiles|bullet}", projectileSpeed = "+{projectileSpeed} bullet speed" },
		stats = {
			damage = { 0.2, 0.3, 0.4, 0.6 }, attackSpeed = { 0.1, 0.15, 0.2, 0.3 }, bounces = { 1, 1, 2, 3 },
			projectileSpeed = { 0.2, 0.3, 0.4, 0.6 }, projectiles = { 1, 1, 1, 2 },
			critChance = { 0.05, 0.08, 0.12, 0.2 }, critDamage = { 0.13, 0.2, 0.25, 0.38 },
		},
	},
	Boomerang = {
		name = "Boomerang", icon = "Boomerang", weapon = true, max = 10,
		text = "Flies through everyone and comes back",
		words = { projectiles = "+{projectiles|boomerang}", projectileSpeed = "+{projectileSpeed} boomerang speed" },
		stats = {
			damage = { 0.2, 0.3, 0.4, 0.6 }, attackSpeed = { 0.1, 0.15, 0.2, 0.3 }, size = { 0.1, 0.15, 0.2, 0.3 },
			projectileSpeed = { 0.2, 0.3, 0.4, 0.6 }, projectiles = { 1, 1, 1, 2 },
			critChance = { 0.05, 0.08, 0.12, 0.2 }, critDamage = { 0.13, 0.2, 0.25, 0.38 },
		},
	},
	Boulders = {
		name = "Boulders", icon = "Boulders", weapon = true, max = 10,
		text = "Roll around you and run over everyone",
		words = { projectiles = "+{projectiles|boulder}" },
		stats = {
			damage = { 0.2, 0.3, 0.4, 0.6 }, attackSpeed = { 0.1, 0.15, 0.2, 0.3 }, size = { 0.1, 0.15, 0.2, 0.3 },
			projectiles = { 1, 1, 1, 2 }, critChance = { 0.05, 0.08, 0.12, 0.2 }, critDamage = { 0.13, 0.2, 0.25, 0.38 },
		},
	},
} :: { [string]: any }

---------------------------------------------------------------- chests
-- What is inside. Two of the same item count twice. text works like in CARD_TEXT.
-- icon = picture in the chest window ("rbxassetid://..."); without it there is an emoji from RS.ItemIcons (beta)
B.ITEMS = {
	{ id = "Kamyk", name = "Lucky Pebble", rarity = "Common", text = "+{damage} damage", damage = 0.1 },
	{ id = "Sandaly", name = "Light Sandals", rarity = "Common", text = "+{speed} move speed", speed = 0.1 },
	{ id = "Bandaz", name = "Bandage", rarity = "Common", text = "+{health} max HP", health = 20 },
	{ id = "Sakiewka", name = "Coin Pouch", rarity = "Common", text = "+{gold} gold from enemies", gold = 0.15 },
	{ id = "Ostrze", name = "Blade", rarity = "Rare", text = "+{damage} damage", damage = 0.12 },
	{ id = "Klepsydra", name = "Hourglass", rarity = "Rare", text = "Weapons attack {attackSpeed} faster", attackSpeed = 0.09 },
	{ id = "Tarcza", name = "Shield", rarity = "Rare", text = "-{armor} damage taken", armor = 0.08 },
	{ id = "SpringSocks", name = "Spring Socks", rarity = "Rare", text = "+{jumps|jump} in the air", jumps = 1 },
	{ id = "Kiel", name = "Vampire Fang", rarity = "Epic", text = "+{healPerKill} HP per kill", healPerKill = 1 },
	-- for weapons that shoot or throw something
	{ id = "Kolczan", name = "Quiver", rarity = "Epic", text = "+{projectiles|projectile} per shot", projectiles = 1 },
	{ id = "Korona", name = "Crown", rarity = "Legendary", text = "+{damage} damage, +{gold} gold", damage = 0.6, gold = 0.6 },
	{ id = "SerceSmoka", name = "Dragon Heart", rarity = "Legendary", text = "+{health} max HP, +{speed} speed", health = 50, speed = 0.1 },
}

-- the text of an item with its numbers
function B.describe(entry)
	local text = string.gsub(entry.text, "{(%a+)|?(%a*)}", function(stat, noun)
		local value = entry[stat]
		local number = math.round((if PERCENT[stat] then value * 100 else value) * 100) / 100
		return number .. (if PERCENT[stat] then "%" else "") .. (if noun == "" then "" else " " .. noun .. (if number == 1 then "" else "s"))
	end)
	-- a number below zero turns the sign around: "+-10%" is "-10%" and "--8%" is "+8%"
	return (string.gsub(string.gsub(text, "%+%-", "-"), "%-%-", "+"))
end
-- the text of a level card: one line for every stat it gives in this quality
function B.describeCard(entry, quality: number, stats: { string }): string
	local lines = {}
	for _, stat in stats do
		local text = entry.words and entry.words[stat] or B.CARD_TEXT[stat]
		table.insert(lines, B.describe({ text = text, [stat] = entry.stats[stat][quality] }))
	end
	return table.concat(lines, "\n")
end

B.CHESTS = {
	cost = 10, -- gold for the first chest...
	growth = 2, -- ...and each next one costs this many times more (10, 20, 40...)
	count = 50, -- on the map from the start; opened ones are not replaced
	openDistance = 10,
}
-- vases on the map (SSS.Vases): breaking one is free and gives gold or exp
B.VASES = {
	count = 75, -- on the map from the start; broken ones are not replaced
	openDistance = 10,
	goldChance = 0.5, -- how often there is gold inside, otherwise there is exp
	goldFrom = 5, -- gold in one vase: from...
	goldTo = 10, -- ...to
	expPart = 0.25, -- exp in one vase: this part of what the player needs from his level to the next one...
	crystals = 4, -- ...in at most so many crystals
}
-- totems on the map (SSS.BossTotems): each one can be clicked once in a run, by anybody
B.TOTEMS = {
	count = 4, -- on the map from the start of every run
	openDistance = 10,
	bosses = 1, -- so many more bosses for every clicked one; GolemConfig.MAX_ALIVE has room for two waves of 5
	apart = 250, -- studs between two of them, if the map has room
}
-- how often an item of this rarity comes out: chance out of the sum of all chances; luck moves it to the better ones
B.RARITIES = {
	{ name = "Common", chance = 60, color = Color3.fromRGB(86, 227, 162) },
	{ name = "Rare", chance = 28, color = Color3.fromRGB(70, 140, 255) },
	{ name = "Epic", chance = 10, color = Color3.fromRGB(170, 70, 255) },
	{ name = "Legendary", chance = 2, color = Color3.fromRGB(255, 170, 0) },
}

---------------------------------------------------------------- what a killed enemy gives
B.EXP = { Kulak = 1, Szkielet = 2, Mumia = 3, Spider = 2, Ghost = 3, FinalGhost = 5, Grabber = 4, Hermit = 5, Wojownik = 4, Golem = GolemConfig.EXP, BoneKing = 75 }
B.GOLD = { Kulak = 1, Szkielet = 2, Mumia = 3, Spider = 2, Ghost = 3, FinalGhost = 5, Grabber = 4, Hermit = 5, Wojownik = 4, Golem = GolemConfig.GOLD, BoneKing = 75 }

---------------------------------------------------------------- how the run gets harder (t = seconds from its start)
B.WAVES = {
	-- how enemies come, like in Megabonk; SSS.MobSpawner explains the points. [M] = the number of Megabonk (version 1.0.69)
	rate = 1, -- points per second at the start [M]; most enemies cost 1 to 1.5 (cost in Moby.RODZAJE)
	rateGrowth = 0.5, -- every minute so many times the start more [M]: 3.5 points per second in minute 5, 6 in minute 10
	pause = 2, -- seconds between groups [M]
	wantedStart = 5, -- so many should be alive at the start [M]...
	wantedEnd = 205, -- ...and so many from the second wantedAfter on [M]
	wantedAfter = 600,
	fullRate = 0.25, -- when that many are alive, only this part of the points comes [M]
	newKindFor = 30, -- a new kind comes alone for so long [M]
	perPlayer = 0.5, -- every further player brings this part more (ours, Megabonk is for one player)...
	healthPerPlayer = 0.35, -- ...and this part more HP of a new enemy. HP of all enemies together for one player, against a run
	-- alone: 2 players 1.01, 3 players 1.13, 4 players 1.28, and each of them finds less exp
	bossHealthPerPlayer = 1, -- the same for golems and the Bone King: as many come as for one player, so they are tougher
	scrollPower = { 1, 1 / 2, 1 / 3, 1 / 4 }, -- difficulty scrolls of all players add up, with 1, 2, 3 and 4 players this part of it counts
	period = 600, -- the events below come again after so many seconds (ours, in Megabonk the stage ends here)
	golems = { 180, 480 }, -- a golem comes [M: minibosses], each time the other one (plain, with moss)...
	golemSlow = 0.25, golemSlowFor = 20, -- ...and for so long only this part of the others [M]
	swarms = { { at = 240, kind = "Kulak" }, { at = 420, kind = "Mumia" } }, -- one kind only, many of them [M]
	swarmFor = 30, -- [M]
	swarmRate = 5.5, -- enemies per second in a swarm; Megabonk has 12, but room for 550 living enemies and we for 250
	-- the timer on the screen counts down to `at`; from then on only strong ghosts come (Moby.RODZAJE.FinalGhost), no golems and no
	-- swarms, and the ghosts grow until the players die. Tomek chose the time and the ghosts, the other numbers are ours
	finale = {
		at = 600, -- 0 = never
		kind = "FinalGhost",
		rate = 3, -- ghosts per second (scrolls and more players multiply it)...
		rateGrowth = 0.4, -- ...and every minute so many times the start more
		pause = 1, -- seconds between groups
		most = 100, -- so many of them alive at once, besides the enemies that came before
		health = 0.3, damage = 0.25, speed = 0.06, -- every minute after `at` this part more, compound: 1.3 x 1.3 x ...
		speedMost = 1.6, -- but at most so many times faster
	},
	healthEvery = 180, -- a new enemy has 100% more HP for every healthEvery seconds of the run
	mostWithDifficulty = 400, -- difficulty scrolls and more players raise the limit of living enemies (Moby.MAX_MOBOW) at most to this
}

return B
