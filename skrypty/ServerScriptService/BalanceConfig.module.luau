-- ServerScriptService.BalanceConfig: numbers of the player, levels, cards, items, chests and waves of enemies.
-- The rest of the balance: enemies in SSS.Moby (M.RODZAJE and the M. numbers under it), the golem in RS.GolemConfig, weapons
-- in SSS.Weapons.Config, crystals in SSS.Kulki, the push of a hit in RS.MovementConfig.
-- During a test the BALANCE button changes all of them (SSS.Balance). What is written here is the default shown there, so
-- a number that should stay for everyone goes here.
-- Distances in studs, times in seconds, 0.1 = 10%.
local GolemConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("GolemConfig"))

local B = {}

B.PLAYER = {
	health = 100, -- max HP at the start of a run
	regen = 0.01, -- part of the max HP that comes back every second (StarterCharacterScripts.Health)
	speed = 16, -- MoveSpeed; he runs RUN_SPEED (RS.MovementConfig) times this
	maxArmor = 0.8, -- armor takes away at most this part of the damage
	immunity = 0.3, -- after a hit nothing hurts him this long, except a slam of a golem
}

B.LEVELS = {
	exp = 5, -- the next level needs exp + expPerLevel x level
	expPerLevel = 5,
	cards = 3, -- to choose from after a level; the window has room for 3
	startWeapon = "Spear",
	maxWeaponLevel = 5,
	weaponDamage = 0.3, -- every level of a weapon: 30% more damage...
	weaponCooldown = 0.1, -- ...and 10% less time between attacks
}

---------------------------------------------------------------- cards and items
-- What they can change: damage, speed, gold, cooldown (time between attacks) and armor are parts (0.1 = 10%); health, jumps,
-- healPerKill and projectiles are numbers. Two of the same item count twice.
-- text: {damage} is replaced by the number, {jumps|jump} by the number with the word in the singular or plural.

-- cards after a level; max = how many levels
B.UPGRADES = {
	Buty = { name = "Boots", text = "+{speed} move speed", speed = 0.1, max = 5 },
	Serce = { name = "Heart", text = "+{health} max HP and full heal", health = 25, max = 5 },
	Sila = { name = "Power", text = "+{damage} damage for all weapons", damage = 0.15, max = 5 },
	Zegar = { name = "Clock", text = "Weapons attack {cooldown} faster", cooldown = 0.1, max = 5 },
	AirJump = { name = "Air Jump", text = "+{jumps|jump} in the air", jumps = 1, max = 2 },
}

-- items from chests. icon = picture in the chest window ("rbxassetid://..."); without it there is an emoji from RS.ItemIcons (beta)
B.ITEMS = {
	{ id = "Kamyk", name = "Lucky Pebble", rarity = "Common", text = "+{damage} damage", damage = 0.1 },
	{ id = "Sandaly", name = "Light Sandals", rarity = "Common", text = "+{speed} move speed", speed = 0.1 },
	{ id = "Bandaz", name = "Bandage", rarity = "Common", text = "+{health} max HP", health = 20 },
	{ id = "Sakiewka", name = "Coin Pouch", rarity = "Common", text = "+{gold} gold from enemies", gold = 0.15 },
	{ id = "Ostrze", name = "Blade", rarity = "Rare", text = "+{damage} damage", damage = 0.12 },
	{ id = "Klepsydra", name = "Hourglass", rarity = "Rare", text = "Weapons attack {cooldown} faster", cooldown = 0.08 },
	{ id = "Tarcza", name = "Shield", rarity = "Rare", text = "-{armor} damage taken", armor = 0.08 },
	{ id = "SpringSocks", name = "Spring Socks", rarity = "Rare", text = "+{jumps|jump} in the air", jumps = 1 },
	{ id = "Kiel", name = "Vampire Fang", rarity = "Epic", text = "+{healPerKill} HP per kill", healPerKill = 1 },
	-- for Spear, Boomerang, Acid Flask and Bolt
	{ id = "Kolczan", name = "Quiver", rarity = "Epic", text = "+{projectiles|projectile} per shot", projectiles = 1 },
	{ id = "Korona", name = "Crown", rarity = "Legendary", text = "+{damage} damage, +{gold} gold", damage = 0.6, gold = 0.6 },
	{ id = "SerceSmoka", name = "Dragon Heart", rarity = "Legendary", text = "+{health} max HP, +{speed} speed", health = 50, speed = 0.1 },
}

local PERCENT = { damage = true, speed = true, gold = true, cooldown = true, armor = true }

-- the text of a card or an item with its numbers
function B.describe(entry)
	local text = string.gsub(entry.text, "{(%a+)|?(%a*)}", function(stat, noun)
		local value = entry[stat]
		local number = math.round((if PERCENT[stat] then value * 100 else value) * 100) / 100
		return number .. (if PERCENT[stat] then "%" else "") .. (if noun == "" then "" else " " .. noun .. (if number == 1 then "" else "s"))
	end)
	-- a number below zero turns the sign around: "+-10%" is "-10%" and "--8%" is "+8%"
	return (string.gsub(string.gsub(text, "%+%-", "-"), "%-%-", "+"))
end

---------------------------------------------------------------- chests
B.CHESTS = {
	cost = 10, -- gold for the first chest...
	growth = 2, -- ...and each next one costs this many times more (10, 20, 40...)
	count = 50, -- on the map from the start; opened ones are not replaced
	openDistance = 10,
}
-- how often an item of this rarity comes out: chance out of the sum of all chances
B.RARITIES = {
	{ name = "Common", chance = 60, color = Color3.fromRGB(86, 227, 162) },
	{ name = "Rare", chance = 28, color = Color3.fromRGB(70, 140, 255) },
	{ name = "Epic", chance = 10, color = Color3.fromRGB(170, 70, 255) },
	{ name = "Legendary", chance = 2, color = Color3.fromRGB(255, 170, 0) },
}

---------------------------------------------------------------- what a killed enemy gives
B.EXP = { Kulak = 1, Szkielet = 2, Mumia = 3, Wojownik = 4, Golem = GolemConfig.EXP }
B.GOLD = { Kulak = 1, Szkielet = 2, Mumia = 3, Wojownik = 4, Golem = GolemConfig.GOLD }

---------------------------------------------------------------- how the run gets harder (t = seconds from its start)
B.WAVES = {
	pause = 1.2, -- between waves at the start; it gets shorter by t / shorterEvery...
	shorterEvery = 120,
	shortestPause = 0.15, -- ...down to this
	first = 1, -- enemies in a wave at the start; one more every moreEvery seconds
	moreEvery = 45,
	healthEvery = 180, -- a new enemy has 100% more HP for every healthEvery seconds of the run
}

return B
