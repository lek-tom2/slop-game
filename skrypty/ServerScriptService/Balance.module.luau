-- BETA: ServerScriptService.Balance: every number of the balance can be changed while the game runs.
-- Admins see them behind the BALANCE button (StarterPlayerScripts.BalancePanel). A change works at once, also on enemies that
-- are already alive, chests that already stand and items a player already has.
-- The numbers stay where the game reads them (SSS.BalanceConfig, SSS.Weapons.Config, SSS.Moby, RS.GolemConfig...). Here is
-- only the list of them: the name, the place, the range that makes sense and what to refresh after a change.
-- A new enemy, item, card or weapon comes to the list by itself, and so does a new number of an old one.
-- The server does not trust the panel: every message is checked (admin, known number, type, range, how often).
-- What a test changes is saved by itself in the data store "BalancePanel", for each developer separately, and the next test in
-- Studio starts with it. On a live server nothing is loaded or saved by itself. For everyone the numbers change only when
-- they are written into the files above.
-- When the beta is removed: delete this module, StarterPlayerScripts.BalancePanel and BalanceSync, and in SSS.Ataki the
-- lines with Balance.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BalanceConfig = require(script.Parent:WaitForChild("BalanceConfig"))
local Kulki = require(script.Parent:WaitForChild("Kulki"))
local Moby = require(script.Parent:WaitForChild("Moby"))
local Weapons = require(script.Parent:WaitForChild("Weapons"))
local GolemConfig = require(RS:WaitForChild("GolemConfig"))
local MovementConfig = require(RS:WaitForChild("MovementConfig")) :: any
local MobyWychodzenie = require(RS:WaitForChild("MobyWychodzenie"))

local Balance = {}
Balance.paused = false -- PAUSE in the panel; SSS.Ataki stops the enemies and the weapons then

local events = Instance.new("RemoteEvent")
events.Name = "BalanceEvents"
events.Parent = RS
-- numbers that the scripts of the players read too: one attribute for each changed one (StarterPlayerScripts.BalanceSync)
local sharedValues = Instance.new("Configuration")
sharedValues.Name = "BalanceShared"
sharedValues.Parent = RS

---------------------------------------------------------------- the list
export type Stat = {
	id: string, -- where the number is, for example "Mobs/Kulak/hp"
	category: string, -- its pages are together on the left of the panel, a click opens them
	page: string,
	section: string,
	label: string,
	unit: string?,
	min: number?,
	max: number?,
	whole: boolean?, -- no fractions
	scale: number?, -- the panel shows value x scale (100 for percent)
	options: { string }?, -- a choice instead of a number...
	names: { string }?, -- ...and how the panel calls them
	share: string?, -- the panel shows which part it is of all numbers with the same share
	notInGame: boolean?, -- of a weapon that nobody can get now
	default: any,
	value: any, -- the one in the panel
	write: (any) -> (), -- puts the number where the game reads it
	times: { Stat }?, -- the game gets value x these
	multiplies: { Stat }, -- the other way round
	after: string?, -- what to refresh
	shared: string?, -- name of the attribute for the players
}
local stats: { Stat } = {}
local byId: { [string]: Stat } = {}
local category, page, section = "", "", "" -- where add() puts the next one

local function add(id: string, label: string, unit: string?, min: number?, max: number?, value: any, write: (any) -> (), more: any?): Stat
	assert(not byId[id], "Balance: two numbers called " .. id)
	local stat: any = more or {}
	stat.id, stat.category, stat.page, stat.section, stat.label, stat.unit = id, category, page, section, label, unit
	stat.min, stat.max, stat.default, stat.value, stat.write = min, max, value, value, write
	stat.multiplies = {}
	for _, other in stat.times or {} do
		table.insert(other.multiplies, stat)
	end
	if unit == "%" then
		stat.scale = 100
	end
	table.insert(stats, stat)
	byId[id] = stat
	return stat
end

-- a number in a table
local function field(id: string, label: string, unit: string?, min: number, max: number, owner: any, key: any, more: any?): Stat
	return add(id, label, unit, min, max, owner[key], function(value)
		owner[key] = value
	end, more)
end

-- the numbers of a table that have a name in `known` ({ key, label, unit, min, max, more }), in that order, then the ones
-- nobody has described yet; skip = [key] = why it is not a number of the balance. A list has one number for each level.
local function fields(id: string, owner: any, known: { any }, skip: { [string]: any }, more: any?)
	local function put(key: string, label: string, unit: string?, min: number, max: number, extra: any?)
		local list = if type(owner[key]) == "table" then owner[key] else nil
		for i = 1, if list then #list else 1 do
			local all = table.clone(more or {})
			for name, value in extra or {} do
				all[name] = value
			end
			if list then
				field(`{id}/{key}/{i}`, `{label}, LEVEL {i}`, unit, min, max, list, i, all)
			else
				field(`{id}/{key}`, label, unit, min, max, owner, key, all)
			end
		end
	end
	local named = {}
	for _, k in known do
		named[k[1]] = true
		if owner[k[1]] ~= nil then
			put(k[1], k[2], k[3], k[4], k[5], k[6])
		end
	end
	local rest = {}
	for key, value in owner do
		local isNumber = type(value) == "number" or type(value) == "table" and type(value[1]) == "number"
		if isNumber and not named[key] and not skip[key] then
			table.insert(rest, key)
		end
	end
	table.sort(rest)
	for _, key in rest do
		put(key, string.upper(key), nil, 0, 1e6)
	end
end

---------------------------------------------------------------- enemies
local KIND_NAMES = { Kulak = "SLIME", Szkielet = "SKELETON", Mumia = "MUMMY", Wojownik = "WARRIOR", Golem = "GOLEM" }
local KIND_ORDER = { "Kulak", "Szkielet", "Mumia", "Wojownik", "Golem" }
-- fields of M.RODZAJE that are not here have their own row below, come from other numbers or are the animation
local KIND_SKIP = {
	hp = true, obrazenia = true, przerwa = true, predkosc = true, rozmiar = true, waga = true, od = true, maxLosowo = true,
	maxNaraz = true, wysokosc = "from the size", szerokosc = "from the size", skala = "from the size",
}
local THROW = {
	{ "obrazenia", "DAMAGE", "HP", 0, 1e5 },
	{ "zasieg", "THROWS FROM AT MOST", "STUDS", 1, 500 },
	{ "odZasiegu", "AND AT LEAST", "STUDS", 0, 500 },
	{ "pierwszy", "FIRST THROW WITHIN", "S", 0, 600 },
	{ "przerwaOd", "NEXT ONE AFTER AT LEAST", "S", 0, 600 },
	{ "przerwaDo", "AND AT MOST", "S", 0, 600 },
	{ "tempo", "THROWING SPEED", "X", 0.1, 10 },
	{ "predkosc", "SPEED OF THE RIB", "STUDS/S", 1, 500 },
	{ "lot", "THE RIB FLIES", "STUDS", 1, 1000 },
}
local THROW_SKIP = { czas = "animation", stoi = "animation", trafia = "animation" } -- THROWING SPEED moves all three
local ATTACK = {
	{ "damage", "DAMAGE", "HP", 0, 1e5 },
	{ "radius", "RADIUS OF THE CIRCLE", "STUDS", 0, 200 },
	{ "forward", "CIRCLE IN FRONT OF HIM BY", "STUDS", 0, 200 },
	{ "from", "STARTS FROM AT LEAST", "STUDS", 0, 500 },
	{ "to", "AND AT MOST", "STUDS", 0, 500 },
	{ "jump", "LONGEST LEAP", "STUDS", 0, 500 },
	{ "arc", "LEAP LOOKS HIGHER BY", "STUDS", 0, 100 },
}
-- ATTACK SPEED moves all of these together with the animation; rest has its own two rows
local ATTACK_SKIP = {
	lock = "animation", hit = "animation", finish = "animation", takeoff = "animation", landing = "animation", rest = true,
}
-- numbers of the golem that the game reads from RS.GolemConfig too
local GOLEM = {
	hp = "HEALTH", predkosc = "SPEED", obrazenia = "TOUCH_DAMAGE", przerwa = "TOUCH_PAUSE", rozmiar = "BODY", od = "FROM",
	waga = "WEIGHT", maxLosowo = "MAX_RANDOM", maxNaraz = "MAX_ALIVE",
}

local refreshers: { [string]: () -> () } = {}

local function describeKind(kind: string, all: { [string]: Stat })
	local r = Moby.RODZAJE[kind]
	page, section = KIND_NAMES[kind] or string.upper(kind), "NUMBERS"
	local function number(key, label, unit, min, max, more)
		if r[key] ~= nil then
			more.after = more.after or "mobs"
			return add(`Mobs/{kind}/{key}`, label, unit, min, max, r[key], function(value)
				r[key] = value
				if r.golem then
					(GolemConfig :: any)[GOLEM[key]] = value
				end
			end, more)
		end
		return nil
	end
	number("hp", "HEALTH", "HP", 0.1, 1e7, { times = { all.hp } })
	number("obrazenia", "DAMAGE WHEN HE TOUCHES", "HP", 0, 1e5, { times = { all.damage } })
	number("przerwa", "PAUSE BETWEEN TOUCHES", "S", 0, 600, {})
	number("predkosc", "SPEED", "STUDS/S", 0, 200, { times = { all.speed } })
	local size = add(`Mobs/{kind}/size`, "SIZE", "X", 0.2, 4, 1, function() end)
	local function scale()
		return size.value * all.size.value
	end
	number("rozmiar", "WIDTH OF THE HITBOX", "STUDS", 0.2, 100, { times = { size, all.size }, after = "size/" .. kind })
	refreshers["size/" .. kind] = function()
		Moby.resize(kind, scale())
	end
	for _, gives in { { "EXP", BalanceConfig.EXP, true }, { "GOLD", BalanceConfig.GOLD, false } } do
		local name, owner = gives[1] :: string, gives[2] :: any
		add(`Mobs/{kind}/{name}`, name .. " FOR A KILL", nil, 0, 1e6, owner[kind] or 1, function(value)
			owner[kind] = value
		end, { whole = gives[3] })
	end
	section = "HOW OFTEN IT COMES"
	number("waga", "CHANCE", nil, 0, 1e6, { share = "spawn" })
	number("od", "NOT BEFORE", "S", 0, 1e5, {})
	number("maxLosowo", "NO MORE WHILE THERE ARE", nil, 0, 500, { whole = true })
	number("maxNaraz", "MOST AT ONCE", nil, 0, 500, { whole = true })
	section = "OTHER"
	fields(`Mobs/{kind}`, r, {}, KIND_SKIP, { after = "mobs" })

	if r.rzut then
		section = "THROWN RIB"
		fields(`Mobs/{kind}/rzut`, r.rzut, THROW, THROW_SKIP, { after = "mobs" })
		local damage = byId[`Mobs/{kind}/rzut/obrazenia`]
		damage.times = { all.damage }
		table.insert(all.damage.multiplies, damage)
		if not byId["Touch/rib"] then -- one for all kinds that throw
			field("Touch/rib", "HITS THE PLAYER WITHIN", "STUDS", 0, 50, Moby.HITBOX, "rib", { after = "hitboxes" })
			field("Touch/ribHeight", "AND THIS FAR UP OR DOWN", "STUDS", 0, 50, Moby.HITBOX, "ribHeight")
		end
	end
	if r.golem and not byId["Golem/ATTACK_SPEED"] then
		local C = GolemConfig :: any
		for i, attack in C.ATTACKS do
			section = attack.animation
			local id = `Golem/ATTACKS/{i}`
			fields(id, attack, ATTACK, ATTACK_SKIP)
			field(`{id}/rest/1`, "THEN WALKS AT LEAST", "S", 0, 600, attack.rest, 1, { after = "mobs" })
			field(`{id}/rest/2`, "AND WALKS AT MOST", "S", 0, 600, attack.rest, 2, { after = "mobs" })
			local damage, forward = byId[id .. "/damage"], byId[id .. "/forward"]
			damage.times, forward.times = { all.damage }, { size, all.size } -- the fists of a bigger golem land farther
			table.insert(all.damage.multiplies, damage)
			table.insert(size.multiplies, forward)
			table.insert(all.size.multiplies, forward)
			if attack.arc then
				byId[id .. "/arc"].shared = "GolemConfig/ATTACKS/" .. i .. "/arc"
			end
		end
		section = "BOTH ATTACKS"
		field("Golem/ATTACK_SPEED", "ATTACK SPEED", "X", 0.1, 10, C, "ATTACK_SPEED", { shared = "GolemConfig/ATTACK_SPEED" })
		field("Golem/FIRST_REST", "FIRST ATTACK AFTER", "S", 0, 600, C, "FIRST_REST", { after = "mobs" })
		field("Golem/JUMP_OVER", "A JUMP THIS HIGH SAVES", "STUDS", 0, 100, C, "JUMP_OVER")
		field("Golem/LEVEL", "REACHES UP AND DOWN", "STUDS", 0, 500, C, "LEVEL")
		field("Golem/FLAT", "GROUND MAY DIFFER BY", "STUDS", 0, 100, C, "FLAT")
		field("Golem/AIM", "ATTACKS WHEN HE FACES WITHIN", "DEG", 1, 180, C, "AIM")
		field("Golem/TURN", "TURNS WHEN WALKING", "DEG/S", 0, 2000, C, "TURN")
		field("Golem/TURN_ATTACK", "TURNS WHEN ATTACKING", "DEG/S", 0, 2000, C, "TURN_ATTACK")
	end
end

local function describeEnemies()
	category, page, section = "MOBS", "ALL MONSTERS", "EVERY MONSTER, GOLEM TOO"
	local nothing = function() end
	local all = {
		hp = add("Mobs/All/hp", "HEALTH", "X", 0.01, 1000, 1, nothing),
		damage = add("Mobs/All/damage", "DAMAGE", "X", 0, 1000, 1, nothing),
		speed = add("Mobs/All/speed", "SPEED", "X", 0, 10, 1, nothing),
		size = add("Mobs/All/size", "SIZE", "X", 0.2, 4, 1, nothing),
	}
	section = "TOUCHING THE PLAYER"
	local touch = Moby.HITBOX.player
	field("Touch/radius", "REACHES HIM FROM", "STUDS", 0, 50, touch, "radius", { after = "hitboxes" })
	field("Touch/above", "REACH ABOVE HIS WAIST", "STUDS", 0, 50, touch, "above", { after = "hitboxes" })
	field("Touch/underFeet", "REACH UNDER HIS FEET", "STUDS", 0, 50, touch, "underFeet", { after = "hitboxes" })
	field("Touch/DOTYK_CZAS", "HURTS AFTER", "S", 0, 10, Moby, "DOTYK_CZAS")
	field("Player/immunity", "NOTHING HURTS AFTER A HIT FOR", "S", 0, 60, BalanceConfig.PLAYER, "immunity", { after = "mobs" })
	local function movement(key, label, unit, min, max, more)
		more = more or {}
		more.shared = "MovementConfig/" .. key
		return field("Movement/" .. key, label, unit, min, max, MovementConfig, key, more)
	end
	section = "A HIT PUSHES THE PLAYER"
	movement("KNOCK_SPEED", "SPEED", "STUDS/S", 0, 500)
	movement("KNOCK_TIME", "FOR", "S", 0.01, 5)
	movement("KNOCK_PAUSE", "NEXT PUSH AFTER", "S", 0, 60)
	section = "THE PLAYER PUSHES MONSTERS"
	add("Movement/MOB_GAP", "THEY STAY AWAY FROM HIM BY", "STUDS", 0, 20, MovementConfig.MOB_GAP, function(value)
		MovementConfig.MOB_GAP = value
		touch.solid = value
	end, { shared = "MovementConfig/MOB_GAP", after = "hitboxes" })
	movement("MOB_PUSH", "HIS SPEED WHEN HE PUSHES", "%", 0, 1)
	movement("MOB_OUT", "A GOLEM MOVES HIM AWAY AT", "STUDS/S", 0, 500)
	section = "HOW THEY MOVE"
	field("Mobs/WSPINANIE", "CLIMBING SPEED", "STUDS/S", 0.1, 500, Moby, "WSPINANIE")
	field("Mobs/PRZ_MAX_WSPIN", "CLIMB OVER THINGS UP TO", "STUDS", 0, 500, Moby, "PRZ_MAX_WSPIN")
	add("Mobs/MAX_STOS", "FLOORS IN A PILE, 0 = ANY", nil, 0, 1000, if Moby.MAX_STOS == math.huge then 0 else Moby.MAX_STOS, function(value)
		Moby.MAX_STOS = if value == 0 then math.huge else value
	end, { whole = true })
	field("Emerge/CZAS", "COME OUT OF THE GROUND IN", "S", 0.1, 60, MobyWychodzenie, "CZAS", { shared = "MobyWychodzenie/CZAS" })
	section = "FAR FROM THE PLAYER"
	field("Mobs/ZASIEG_BLISKO", "FAR MEANS FROM", "STUDS", 50, 2000, Moby, "ZASIEG_BLISKO")
	field("Mobs/PROG_ZGUBIONYCH", "BROUGHT BACK WHEN FAR ARE", "%", 0.01, 1, Moby, "PROG_ZGUBIONYCH")
	field("Mobs/ZASIEG_SZYBKO", "HURRY FROM", "STUDS", 0, 2000, Moby, "ZASIEG_SZYBKO")
	field("Mobs/MNOZNIK_DALEKO", "SPEED WHEN THEY HURRY", "X", 0, 10, Moby, "MNOZNIK_DALEKO")

	local kinds = {}
	for _, kind in KIND_ORDER do
		if Moby.RODZAJE[kind] then
			table.insert(kinds, kind)
		end
	end
	local others = {}
	for kind in Moby.RODZAJE do
		if not table.find(kinds, kind) then
			table.insert(others, kind)
		end
	end
	table.sort(others)
	table.move(others, 1, #others, #kinds + 1, kinds)
	for _, kind in kinds do
		describeKind(kind, all)
	end

	page, section = "SPAWNING", "WAVES"
	local waves = BalanceConfig.WAVES
	field("Waves/pause", "FIRST PAUSE BETWEEN WAVES", "S", 0.02, 600, waves, "pause")
	field("Waves/shorterEvery", "IT GETS 1 S SHORTER EVERY", "S", 0.1, 1e6, waves, "shorterEvery")
	field("Waves/shortestPause", "SHORTEST PAUSE", "S", 0.02, 600, waves, "shortestPause")
	field("Waves/first", "MONSTERS IN THE FIRST WAVE", nil, 0, 500, waves, "first", { whole = true })
	field("Waves/moreEvery", "ONE MORE IN A WAVE EVERY", "S", 0.1, 1e6, waves, "moreEvery")
	add("Waves/MAX_MOBOW", "MOST ALIVE AT ONCE", nil, 1, 500, Moby.MAX_MOBOW, function(value)
		Moby.MAX_MOBOW = value
		workspace:SetAttribute("Admin_MaxMobow", value) -- MOB LIMIT in the admin panel
	end, { whole = true })
	section = "HARDER WITH TIME"
	field("Waves/healthEvery", "+100% HEALTH EVERY", "S", 1, 1e6, waves, "healthEvery", { after = "mobs" })
	section = "HOW FAR FROM THE PLAYER"
	field("Waves/POJAWIANIE_OD", "NEAREST", "STUDS", 5, 500, Moby, "POJAWIANIE_OD")
	add("Waves/PROMIEN_POJAWIANIA", "FARTHEST", "STUDS", 5, 500, Moby.PROMIEN_POJAWIANIA + 10, function(value)
		Moby.PROMIEN_POJAWIANIA = value - 10 -- punktNaOkregu in SSS.Moby adds these 10
	end)
	field("Waves/DALEJ_PRZED_GRACZEM", "FARTHER AHEAD OF A RUNNER BY", "%", 0, 5, Moby, "DALEJ_PRZED_GRACZEM")
end

---------------------------------------------------------------- items, cards, chests
-- what an item or a card can change
local GIVES = {
	{ "damage", "DAMAGE", "%", -0.9, 1000 },
	{ "health", "MAX HP", "HP", -1000, 1e6 },
	{ "speed", "MOVE SPEED", "%", -0.9, 100 },
	{ "cooldown", "FASTER ATTACKS", "%", -10, 0.95 },
	{ "armor", "LESS DAMAGE TAKEN", "%", -10, 1 },
	{ "gold", "GOLD", "%", -0.9, 1000 },
	{ "healPerKill", "HP FOR A KILL", "HP", 0, 1e5 },
	{ "jumps", "JUMPS IN THE AIR", nil, 0, 100, { whole = true } },
	{ "projectiles", "PROJECTILES PER SHOT", nil, 0, 50, { whole = true } },
	{ "max", "HIGHEST LEVEL", nil, 0, 100, { whole = true } },
}

local function describeItems()
	local rarities = {}
	for _, rarity in BalanceConfig.RARITIES do
		table.insert(rarities, rarity.name)
	end
	category, page = "ITEMS & CARDS", "CHEST ITEMS"
	for _, item in BalanceConfig.ITEMS :: { any } do
		section = string.upper(item.name)
		add(`Items/{item.id}/rarity`, "RARITY", nil, nil, nil, item.rarity, function(value)
			item.rarity = value
		end, { options = rarities, after = "players" })
		fields(`Items/{item.id}`, item, GIVES, {}, { after = "players" })
	end

	page, section = "CHESTS", "CHESTS"
	local chests = BalanceConfig.CHESTS
	field("Chests/cost", "FIRST ONE COSTS", "GOLD", 0, 1e6, chests, "cost", { after = "players" })
	field("Chests/growth", "EVERY NEXT ONE COSTS", "X", 0.1, 100, chests, "growth", { after = "players" })
	field("Chests/count", "ON THE MAP FROM THE START", nil, 0, 300, chests, "count", { whole = true, after = "chests" })
	field("Chests/openDistance", "OPEN FROM", "STUDS", 1, 100, chests, "openDistance", { after = "chests" })
	section = "CHANCE FOR AN ITEM"
	for _, rarity in BalanceConfig.RARITIES do
		field(`Rarities/{rarity.name}`, string.upper(rarity.name), nil, 0, 1e6, rarity, "chance", { share = "rarity" })
	end

	page, section = "LEVEL CARDS", "CARDS"
	field("Levels/cards", "TO CHOOSE FROM", nil, 1, 3, BalanceConfig.LEVELS, "cards", { whole = true })
	local ids = {}
	for id in BalanceConfig.UPGRADES do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local upgrade = (BalanceConfig.UPGRADES :: any)[id]
		section = string.upper(upgrade.name)
		fields(`Upgrades/{id}`, upgrade, GIVES, {}, { after = "players" })
	end
end

---------------------------------------------------------------- weapons, the player
local WEAPON = {
	{ "damage", "DAMAGE", "HP", 0, 1e5 },
	{ "obrazenia", "DAMAGE", "HP", 0, 1e5 },
	{ "falloff", "DAMAGE LEFT FOR THE NEXT ONE", "%", 0, 10 },
	{ "cooldown", "COOLDOWN", "S", 0.05, 600 },
	{ "co", "COOLDOWN", "S", 0.05, 600 },
	{ "range", "RANGE", "STUDS", 1, 500 },
	{ "zasieg", "RANGE", "STUDS", 1, 500 },
	{ "speed", "SPEED", "STUDS/S", 1, 1000 },
	{ "predkosc", "SPEED", "STUDS/S", 1, 1000 },
	{ "radius", "HIT RADIUS", "STUDS", 0.1, 100 },
	{ "promien", "HIT RADIUS", "STUDS", 0.1, 100 },
	{ "promienCoPoziom", "RADIUS PER LEVEL", "STUDS", 0, 50 },
	{ "dlugosc", "LENGTH", "STUDS", 1, 200 },
	{ "dlugoscCoPoziom", "LENGTH PER LEVEL", "STUDS", 0, 100 },
	{ "szerokosc", "WIDTH", "STUDS", 0.5, 200 },
	{ "spread", "SPREAD", "DEG", 0, 2 * math.pi, { scale = 180 / math.pi } },
	{ "orbitRadius", "RADIUS OF THE RING", "STUDS", 0.5, 100 },
	{ "stoneRadius", "HIT RADIUS OF A STONE", "STUDS", 0.1, 50 },
	{ "spin", "SPINNING SPEED", nil, 0, 50 },
	{ "hitEvery", "HITS THE SAME ONE EVERY", "S", 0.02, 60 },
	{ "duration", "LASTS", "S", 0.1, 600 },
	{ "tick", "HURTS EVERY", "S", 0.05, 60 },
	{ "flightTime", "FLIES FOR", "S", 0, 10 },
	{ "fallTime", "FALLS FOR", "S", 0, 60 },
	{ "maxTravel", "FLIES AT MOST", "STUDS", 1, 1000 },
	{ "retargetRange", "NEXT TARGET WITHIN", "STUDS", 1, 500 },
	{ "jumpRange", "JUMPS UP TO", "STUDS", 1, 500 },
	{ "armTime", "READY AFTER", "S", 0, 60 },
	{ "lifetime", "WAITS FOR", "S", 0.1, 3600 },
	{ "triggerRadius", "GOES OFF WITHIN", "STUDS", 0.1, 100 },
	{ "maxActive", "MOST AT ONCE", nil, 1, 100, { whole = true } },
	{ "coIlePoziomow", "LEVELS FOR ONE MORE BOLT", nil, 1, 100, { whole = true } },
	{ "count", "HOW MANY", nil, 1, 50, { whole = true } },
	{ "pierce", "HITS ENEMIES", nil, 1, 1000, { whole = true } },
	{ "targets", "HITS ENEMIES", nil, 1, 100, { whole = true } },
	{ "blastRadius", "BLAST", "STUDS", 0.1, 100 },
	{ "shotEvery", "SHOOTS EVERY", "S", 0.05, 60 },
}
local WEAPON_SKIP = { samples = "how exactly the server looks for a crowd" }

-- old = the three weapons that have their numbers in SSS.Ataki, inGame = ids of the weapons the player can get
local function describeWeapons(old: { [string]: any }, inGame: { string })
	category = "WEAPONS"
	for _, id in inGame do
		local c = Weapons.Config[id] or old[id]
		page, section = string.upper(c.name or c.nazwa), "NUMBERS ON LEVEL 1"
		fields("Weapons/" .. id, c, WEAPON, WEAPON_SKIP, { after = "players" })
	end

	local levels = BalanceConfig.LEVELS
	page, section = "WEAPON LEVELS", "EVERY LEVEL OF A WEAPON"
	field("Levels/weaponDamage", "MORE DAMAGE", "%", -0.9, 100, levels, "weaponDamage")
	field("Levels/weaponCooldown", "LESS COOLDOWN", "%", -10, 0.95, levels, "weaponCooldown", { after = "players" })
	field("Levels/maxWeaponLevel", "HIGHEST LEVEL", nil, 1, 100, levels, "maxWeaponLevel", { whole = true })

	section = "THIS WEAPON IS NOT IN THE GAME NOW"
	local others = {}
	for _, list in { old, Weapons.Config } do
		for id, c in list do
			if not table.find(inGame, id) and (list == old and c.obrazenia or c.damage) then
				table.insert(others, { id = id, c = c, name = string.upper(c.name or c.nazwa) })
			end
		end
	end
	table.sort(others, function(a, b)
		return a.name < b.name
	end)
	for _, other in others do
		page = other.name
		fields("Weapons/" .. other.id, other.c, WEAPON, WEAPON_SKIP, { after = "players", notInGame = true })
		if other.c.spread then
			for level = 1, 5 do
				byId[`Weapons/{other.id}/count/{level}`].min = 2 -- the spread is divided between the first and the last one
			end
		end
	end
end

local function describePlayer(old: { [string]: any }, inGame: { string })
	local levels, player = BalanceConfig.LEVELS, BalanceConfig.PLAYER
	local names = {}
	for _, id in inGame do
		local c = Weapons.Config[id] or old[id]
		table.insert(names, string.upper(c.name or c.nazwa))
	end
	category, page, section = "PLAYER & EXP", "PLAYER", "AT THE START OF A RUN"
	field("Player/health", "HEALTH", "HP", 1, 1e6, player, "health", { after = "players" })
	field("Player/speed", "MOVE SPEED", "STUDS/S", 0, 200, player, "speed", { after = "players" })
	add("Levels/startWeapon", "WEAPON, FROM THE NEXT RUN", nil, nil, nil, levels.startWeapon, function(value)
		levels.startWeapon = value
	end, { options = inGame, names = names })
	section = "ALWAYS"
	field("Player/regen", "MAX HP BACK EVERY SECOND", "%", 0, 1, player, "regen")
	field("Player/maxArmor", "MOST DAMAGE ARMOR TAKES", "%", 0, 1, player, "maxArmor", { after = "players" })

	page, section = "EXP & CRYSTALS", "NEXT LEVEL NEEDS"
	field("Levels/exp", "EXP", nil, 0, 1e6, levels, "exp", { whole = true, after = "players" })
	field("Levels/expPerLevel", "+ EXP FOR EVERY LEVEL", nil, 0, 1e6, levels, "expPerLevel", { whole = true, after = "players" })
	section = "CRYSTALS"
	field("Crystals/PROMIEN", "PICKED UP FROM", "STUDS", 0.5, 500, Kulki, "PROMIEN", { after = "players" })
	field("Crystals/PIONOWO", "AND FROM ABOVE OR BELOW", "STUDS", 0.5, 500, Kulki, "PIONOWO")
	add("Crystals/LOT", "FLY TO THE PLAYER FOR", "S", 0.05, 10, Kulki.LOT, function(value)
		Kulki.LOT = value
		RS.KulkiZdarzenia:SetAttribute("Lot", value) -- StarterPlayerScripts.KulkiWidok
	end)
	field("Crystals/LACZ_PO", "TWO BECOME ONE AFTER", "S", 1, 1e6, Kulki, "LACZ_PO")
	field("Crystals/MAX", "MOST ON THE MAP", nil, 1, 5000, Kulki, "MAX", { whole = true })
	field("Crystals/FIOLETOWY", "PURPLE FROM", "EXP", 0, 1e6, Kulki, "FIOLETOWY")
	field("Crystals/CZERWONY", "RED FROM", "EXP", 0, 1e6, Kulki, "CZERWONY")
end

---------------------------------------------------------------- changing
local todo: { [string]: boolean } = {}

local function write(stat: Stat)
	local value = stat.value
	for _, other in stat.times or {} do
		value *= other.value
	end
	stat.write(value)
	if stat.shared then
		sharedValues:SetAttribute(stat.shared, value)
	end
	if stat.after then
		todo[stat.after] = true
	end
	for _, other in stat.multiplies do
		write(other)
	end
end

-- after all changes of one message, each thing once: sizes first, hitboxes last
local function refresh()
	local hitboxes = todo.hitboxes
	for what in todo do
		if string.sub(what, 1, 5) == "size/" then
			refreshers[what]()
			hitboxes = true
		end
	end
	for _, what in { "mobs", "players", "chests" } do
		if todo[what] then
			refreshers[what]()
		end
	end
	if hitboxes then
		refreshers.hitboxes()
	end
	table.clear(todo)
end

-- the value a stat can really have, or nil when it makes no sense
local function allowed(stat: Stat, value: any): any
	if stat.options then
		return if table.find(stat.options, value) then value else nil
	end
	if type(value) ~= "number" or value ~= value then
		return nil
	end
	value = math.clamp(value, stat.min :: number, stat.max :: number)
	return if stat.whole then math.round(value) else value
end

---------------------------------------------------------------- panels
local admins: { [Player]: boolean } = {}
local status = "live"

local function send(...)
	for player in admins do
		events:FireClient(player, ...)
	end
end

local function setStatus(kind: string)
	if kind ~= status then
		status = kind
		send("status", kind)
	end
end

local function equal(a: any, b: any): boolean
	if type(a) == "number" and type(b) == "number" then
		return math.abs(a - b) <= 1e-9 * math.max(1, math.abs(a)) -- a number comes back from the panel or a save a hair different
	end
	return a == b
end

-- changes: [id] = value, not checked yet; returns whether anything is different now
local function change(changes: { [any]: any }): boolean
	local changed = {}
	for id, wanted in changes do
		local stat = byId[id]
		local value = if stat then allowed(stat, wanted) else nil
		if stat and value ~= nil and not equal(value, stat.value) then
			stat.value = if equal(value, stat.default) then stat.default else value
			changed[id] = stat.value
			write(stat)
		end
	end
	if next(changed) == nil then
		return false
	end
	refresh()
	send("values", changed)
	return true
end

-- every number that is not the default: [id] = { value, default }
local function notDefault(): { [string]: { any } }
	local result = {}
	for _, stat in stats do
		if stat.value ~= stat.default then
			result[stat.id] = { stat.value, stat.default }
		end
	end
	return result
end

---------------------------------------------------------------- keeping the changes
local SAVE_EVERY = 7 -- seconds, when there is something new
local ASK_AGAIN = 60 -- seconds, when Studio may not use data stores: the engine writes a warning in Output for every try
local developer: number? = nil -- UserId; whose numbers these are: the first player of a test in Studio
local loaded = false -- the save of the developer has been read, so it can be replaced
local version, savedVersion, printedVersion = 0, 0, 0 -- version grows with every change
local refusedAt = -math.huge -- when Studio last said no
local busy = false

-- Studio may not use data stores at all (a setting of the experience, or a place that is only a file): trying again would not help
local function noAccess(problem: any): boolean
	local text = string.lower(tostring(problem))
	return string.find(text, "not allowed") ~= nil or string.find(text, "must publish") ~= nil
end

local function trying(what: () -> any): (boolean, any)
	local ok, result
	for attempt = 1, 3 do
		ok, result = pcall(what)
		if ok or noAccess(result) then
			break
		end
		task.wait(attempt)
	end
	return ok, result
end

-- The saved numbers of a developer. Ones changed in this test already stay, and so do ones whose default is now different
-- than when they were saved: somebody has written a new number into the files, and it counts more than an old test.
local function load(userId: number): (boolean, any)
	local ok, data = trying(function()
		return DataStoreService:GetDataStore("BalancePanel"):GetAsync("User_" .. userId)
	end)
	if not ok then
		return false, data
	end
	local changes = {}
	if type(data) == "table" and data.format == 1 and type(data.values) == "table" then
		for id, saved in data.values do
			local stat = byId[id]
			if stat and stat.value == stat.default and type(saved) == "table" then
				if equal(saved[2], stat.default) then
					changes[id] = saved[1]
				else
					print(`[BALANCE] {id} has a new default ({saved[2]} is now {stat.default}), so the saved {saved[1]} is not used`)
				end
			end
		end
	end
	change(changes)
	return true, nil
end

-- only in Studio: reads the save if it has not been read yet, then writes what is new
local function save()
	local userId, now = developer, version
	if busy or not userId then
		return
	end
	busy = true
	local ok, result = true, nil
	if not loaded then
		ok, result = load(userId)
		loaded = ok
	end
	if ok and now ~= savedVersion then
		ok, result = trying(function()
			return DataStoreService:GetDataStore("BalancePanel"):UpdateAsync("User_" .. userId, function()
				return { format = 1, savedAt = os.time(), values = notDefault() }, { userId }
			end)
		end)
		if ok then
			savedVersion = now
		end
	end
	if ok then
		setStatus(if version == savedVersion then "saved" else "waiting")
	else
		setStatus(if noAccess(result) then "no access" else "failed")
		refusedAt = os.clock()
		if now ~= printedVersion then
			printedVersion = now
			print(`[BALANCE] not saved, so here are the changed numbers: {HttpService:JSONEncode(notDefault())}`)
		end
	end
	busy = false
end

-- without access it makes sense to try only when there is something new, and not often
local function timeToSave(): boolean
	if status == "no access" then
		return version ~= printedVersion and os.clock() - refusedAt >= ASK_AGAIN
	end
	return not loaded or version ~= savedVersion
end

local function changedInPanel()
	version += 1
	if status == "saved" then
		setStatus("waiting")
	end
end

---------------------------------------------------------------- messages from the panel
local MOST_MESSAGES = 30 -- per second from one player
local spent: { [Player]: { number } } = {} -- { second, messages in it }
local refused: { [Player]: number } = {} -- not an admin: when we asked

local function mayChange(player: Player, isAdmin: (Player) -> boolean): boolean
	local now = os.clock()
	local s = spent[player]
	if not s or now - s[1] >= 1 then
		s = { now, 0 }
		spent[player] = s
	end
	s[2] += 1
	if s[2] > MOST_MESSAGES or now - (refused[player] or -math.huge) < 10 then
		return false
	end
	if not admins[player] then
		refused[player] = now -- until the answer comes: isAdmin may have to ask Roblox
		if not isAdmin(player) or player.Parent ~= Players then
			return false
		end
		refused[player] = nil
		admins[player] = true
	end
	return true
end

local function sendList(player: Player)
	local list = {}
	for i, stat in stats do
		local times = {}
		for _, other in stat.times or {} do
			table.insert(times, other.id)
		end
		list[i] = {
			times = if #times > 0 then times else nil,
			id = stat.id, category = stat.category, page = stat.page, section = stat.section, label = stat.label,
			unit = stat.unit, scale = stat.scale, options = stat.options, names = stat.names, share = stat.share,
			notInGame = stat.notInGame, default = stat.default, value = stat.value,
		}
	end
	events:FireClient(player, "list", list)
	events:FireClient(player, "status", status)
	events:FireClient(player, "paused", Balance.paused)
end

-- world, from SSS.Ataki: isAdmin(player); oldWeapons, weaponsInGame; players(), chests(), hitboxes(), pause() refresh what
-- is already in the game
function Balance.start(world: any)
	refreshers.mobs, refreshers.players = Moby.refresh, world.players
	refreshers.chests, refreshers.hitboxes = world.chests, world.hitboxes
	describeEnemies()
	describeWeapons(world.oldWeapons, world.weaponsInGame)
	describeItems()
	describePlayer(world.oldWeapons, world.weaponsInGame)

	workspace:GetAttributeChangedSignal("Admin_MaxMobow"):Connect(function() -- MOB LIMIT in the admin panel
		if change({ ["Waves/MAX_MOBOW"] = Moby.MAX_MOBOW }) then
			changedInPanel()
		end
	end)

	events.OnServerEvent:Connect(function(player: Player, what: any, arg: any)
		if not mayChange(player, world.isAdmin) then
			return
		end
		if what == "hello" then
			sendList(player)
		elseif what == "set" and type(arg) == "table" then
			if change(arg) then
				changedInPanel()
			end
		elseif what == "pause" and type(arg) == "boolean" then
			Balance.paused = arg
			world.pause()
			send("paused", arg)
		elseif what == "load" and not RunService:IsStudio() and not busy then
			busy = true
			load(player.UserId) -- on a live server only on request
			busy = false
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		admins[player], spent[player], refused[player] = nil, nil, nil
		if next(admins) == nil and Balance.paused then
			Balance.paused = false
			world.pause()
		end
	end)

	if RunService:IsStudio() then
		status = "loading"
		local function joined(player: Player)
			if not developer and player.UserId > 0 then
				developer = player.UserId
				save()
			end
		end
		Players.PlayerAdded:Connect(joined)
		for _, player in Players:GetPlayers() do
			task.spawn(joined, player)
		end
		task.spawn(function()
			while true do
				task.wait(SAVE_EVERY)
				if timeToSave() then
					save()
				end
			end
		end)
		game:BindToClose(function()
			while busy do
				task.wait()
			end
			if version ~= savedVersion then
				save()
			end
		end)
	end
end

-- for tests
Balance._stats, Balance._change, Balance._notDefault = stats, change, notDefault

return Balance
