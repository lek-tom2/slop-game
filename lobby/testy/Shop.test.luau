-- The real SSS.Shop and SSS.Profile with a made-up data store and players, and RS.ShopConfig against the game:
--   lune run lobby/testy/Shop.test.luau   (from the main folder of the repository)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local task = require("@lune/task")
local R = require("@lune/roblox")

local function signal()
	local list = {}
	return { Connect = function(_, f)
		table.insert(list, f)
	end, Fire = function(_, ...)
		for _, f in list do
			task.spawn(f, ...)
		end
	end }
end
local function read(path, env)
	return luau.load(fs.readFile(path), { debugName = path, environment = env, injectGlobals = true })
end
local function copy(v)
	if type(v) ~= "table" then
		return v
	end
	local new = {}
	for k, x in v do
		new[k] = copy(x)
	end
	return new
end
local function eq(a, b)
	if a ~= b then
		error(`{a} instead of {b}`, 2)
	end
end
local tests, failed = 0, 0
local function test(name, f)
	tests += 1
	local ok, problem = pcall(f)
	if not ok then
		failed += 1
		print("FAILED " .. name .. ": " .. tostring(problem))
	end
end

-- a server with the real scripts; saved = what is in the data store, open = ShopConfig.OPEN
local function start(saved, open)
	local s = { saved = saved, writes = 0, delay = 0, broken = 0, clock = 1000, received = {} }
	local config = read("skrypty/ReplicatedStorage/ShopConfig.module.luau", { Color3 = R.Color3 })()
	config.OPEN = open ~= false
	-- as if they were already made on Roblox
	config.find(config.SKINS, "ScytheInferno").pass = 11
	config.SILVER[1].product = 21
	s.config = config
	local store = {
		GetAsync = function(_, key)
			return copy(saved[key])
		end,
		UpdateAsync = function(_, key, f)
			task.wait(s.delay)
			if s.broken > 0 then
				s.broken -= 1
				error("502")
			end
			local new = f(copy(saved[key]))
			if new ~= nil then
				saved[key] = copy(new)
				s.writes += 1
			end
		end,
	}
	local fromClient = signal()
	local remote = { OnServerEvent = fromClient, FireClient = function(_, player, what, value)
		table.insert(s.received, { player = player, what = what, value = copy(value) })
	end }
	local market = { PromptGamePassPurchaseFinished = signal(), has = {}, UserOwnsGamePassAsync = function(_, id, pass)
		return s.market.has[id] == pass
	end }
	s.market = market
	local spot = { Position = R.Vector3.new(50, 0, 0) }
	local players = { list = {}, PlayerAdded = signal(), PlayerRemoving = signal() }
	function players:GetPlayers()
		return table.clone(self.list)
	end
	function players:GetPlayerByUserId(id)
		for _, p in self.list do
			if p.UserId == id then
				return p
			end
		end
		return nil
	end
	local ids = 0
	local services = {
		Players = players,
		MarketplaceService = market,
		RunService = { IsStudio = function()
			return false
		end },
		HttpService = { GenerateGUID = function()
			ids += 1
			return "id" .. ids
		end },
		DataStoreService = { GetDataStore = function()
			return store
		end },
		ReplicatedStorage = { WaitForChild = function(_, name)
			return name
		end },
	}
	local env = {
		game = { GetService = function(_, name)
			return services[name]
		end, BindToClose = function() end },
		workspace = { WaitForChild = function()
			return { WaitForChild = function(_, name)
				assert(name == "ShopSpot")
				return spot
			end }
		end },
		Instance = { new = function(class)
			return if class == "RemoteEvent" then remote else {}
		end },
		Vector3 = R.Vector3,
		Enum = { ProductPurchaseDecision = { PurchaseGranted = "granted", NotProcessedYet = "later" } },
		warn = function() end,
		os = { time = os.time, clock = function()
			return s.clock
		end },
		task = { wait = function(t)
			return task.wait((t or 0) / 100)
		end, spawn = task.spawn },
	}
	local profile = read("skrypty/ServerScriptService/Profile.module.luau", env)()
	env.script = { Parent = { WaitForChild = function(_, name)
		return name
	end } }
	env.require = function(name)
		return ({ Profile = profile, ShopConfig = config })[name]
	end
	function s.join(id)
		local p = { UserId = id, Parent = players, root = { Position = R.Vector3.new(50, 3, 10) } }
		p.Character = { FindFirstChild = function()
			return p.root
		end }
		table.insert(players.list, p)
		players.PlayerAdded:Fire(p)
		task.wait(0.02)
		return p
	end
	-- sends a request and gives back what the server answers: "ok" or a text, nil when nothing came
	function s.ask(p, ...)
		s.clock += 1
		table.clear(s.received)
		fromClient:Fire(p, ...)
		task.wait(0.03 + s.delay)
		for _, m in s.received do
			if m.what == "answer" then
				return m.value or "ok"
			end
		end
		return nil
	end
	function s.fire(p, ...)
		fromClient:Fire(p, ...)
	end
	read("lobby/skrypty/ServerScriptService/Shop.server.luau", env)()
	return s
end
local function rich(gems, more)
	local data = { version = 1, gems = gems }
	for k, v in more or {} do
		data[k] = v
	end
	return { User_1 = data }
end

test("a weapon: bought once, for the price of the config", function()
	local s = start(rich(200))
	local p = s.join(1)
	eq(s.received[#s.received].value.gems, 200)
	eq(s.ask(p, "buy", "weapon", "Clock", 1), "ok") -- the last number is not a price, nobody listens to it
	eq(s.saved.User_1.gems, 200 - s.config.find(s.config.WEAPONS, "Clock").price)
	eq(s.saved.User_1.owned.weapon.Clock, true)
	eq(s.received[1].what, "state") -- the window hears about it before the answer
	eq(s.received[1].value.weapons.Clock, true)
	eq(s.ask(p, "buy", "weapon", "Clock"), "ALREADY YOURS")
	eq(s.ask(p, "buy", "weapon", "Scythe"), "ALREADY YOURS")
	eq(s.ask(p, "buy", "weapon", "Revolver"), "NOT ENOUGH SILVER")
	eq(s.writes, 1)
end)
test("upgrades go one level after another up to the last one", function()
	local s = start(rich(1000))
	local p = s.join(1)
	eq(s.ask(p, "buy", "upgrade", "Damage", 2), "TRY AGAIN")
	local paid = 0
	for level, price in s.config.find(s.config.UPGRADES, "Damage").prices do
		eq(s.ask(p, "buy", "upgrade", "Damage", level), "ok")
		eq(s.ask(p, "buy", "upgrade", "Damage", level), "TRY AGAIN") -- clicked twice
		paid += price
	end
	eq(s.saved.User_1.gems, 1000 - paid)
	eq(s.ask(p, "buy", "upgrade", "Damage", 6), "SAVE FAILED, RETRY")
	eq(s.saved.User_1.upgrades.Damage, 5)
end)
test("skins: only for an owned weapon, put on and taken off", function()
	local s = start(rich(1000))
	local p = s.join(1)
	eq(s.ask(p, "buy", "skin", "ClockVoid"), "BUY THE WEAPON FIRST")
	eq(s.ask(p, "equip", "Scythe", "ScytheGold"), "BUY IT FIRST")
	eq(s.ask(p, "buy", "skin", "ScytheGold"), "ok")
	eq(s.ask(p, "equip", "Spear", "ScytheGold"), "SAVE FAILED, RETRY")
	eq(s.ask(p, "equip", "Scythe", "ScytheGold"), "ok")
	eq(s.saved.User_1.equipped.skin.Scythe, "ScytheGold")
	local writes = s.writes
	eq(s.ask(p, "equip", "Scythe", "ScytheGold"), "ok")
	eq(s.writes, writes)
	eq(s.ask(p, "equip", "Scythe", nil), "ok")
	eq(s.saved.User_1.equipped.skin.Scythe, nil)
end)
test("messages made up by a cheater change nothing", function()
	local s = start(rich(5000))
	local p = s.join(1)
	for _, m in {
		{ "buy" }, { "buy", "weapon" }, { "buy", "weapon", "Nothing" }, { "buy", "class", "Knight" }, { "buy", {}, {} }, { "buy", "skin", 5 },
		{ "buy", "upgrade", "Damage", 0 }, { "buy", "upgrade", "Damage", -1 }, { "buy", "upgrade", "Damage", 1.5 }, { "buy", "upgrade", "Damage", 0 / 0 },
		{ "buy", "upgrade", "Damage", math.huge }, { "buy", "upgrade", "Damage", "1" }, { "buy", "upgrade", { "Damage" }, 1 },
		{ "weapon" }, { "weapon", "Nothing", false }, { "weapon", "Scythe", false }, { "weapon", "Spear", 1 }, { "weapon", "Clock", false },
		{ "buy", "skin", "ScytheInferno" }, { "buy", "silver", "Silver1" }, { "equip", "Scythe", "ScytheInferno" },
		{ "equip" }, { "equip", "Nothing", "ScytheGold" }, { "equip", "Scythe", 7 }, { "equip", {}, {} }, { "give", "weapon", "Clock" }, {}, { 5 },
	} :: { any } do
		assert(s.ask(p, table.unpack(m, 1, 4)) ~= "ok")
	end
	eq(s.writes, 0)
	eq(s.saved.User_1.gems, 5000)
end)
test("weapons are taken off the cards and put back, but a few always stay", function()
	local s = start(rich(1000))
	local p = s.join(1)
	eq(s.ask(p, "weapon", "Spear", false), "ok")
	eq(s.saved.User_1.equipped.off.Spear, true)
	eq(s.received[1].value.off.Spear, true)
	eq(s.ask(p, "weapon", "Cards", false), "KEEP AT LEAST 4 WEAPONS")
	eq(s.ask(p, "buy", "weapon", "Clock"), "ok")
	eq(s.ask(p, "weapon", "Cards", false), "ok")
	eq(s.ask(p, "weapon", "Clock", false), "KEEP AT LEAST 4 WEAPONS")
	eq(s.ask(p, "weapon", "Spear", true), "ok")
	eq(s.saved.User_1.equipped.off.Spear, nil)
	local writes = s.writes
	eq(s.ask(p, "weapon", "Spear", true), "ok")
	eq(s.writes, writes)
end)
test("a skin for Robux: only with its pass, also when the event is made up", function()
	local s = start(rich(0))
	local p = s.join(1)
	s.market.PromptGamePassPurchaseFinished:Fire(p, 11, true)
	task.wait(0.05)
	eq(s.ask(p, "equip", "Scythe", "ScytheInferno"), "BUY IT FIRST")
	s.market.has[1] = 11 -- the answer of Roblox came a moment after the event
	task.wait(0.05)
	eq(s.ask(p, "equip", "Scythe", "ScytheInferno"), "ok")
	eq(s.saved.User_1.equipped.skin.Scythe, "ScytheInferno")
	eq(s.saved.User_1.owned.skin.ScytheInferno, nil)
	s = start(rich(0))
	s.market.has[1] = 11
	p = s.join(1)
	eq(s.ask(p, "equip", "Scythe", "ScytheInferno"), "ok")
end)
test("silver for Robux: every purchase counts once, also after a failed save and many changes", function()
	local s = start(rich(0))
	local p = s.join(1)
	local function receipt(id, product, who)
		return s.market.ProcessReceipt({ PlayerId = who or 1, ProductId = product or 21, PurchaseId = id })
	end
	eq(receipt("a"), "granted")
	eq(s.saved.User_1.gems, 500)
	eq(receipt("a"), "granted")
	eq(s.saved.User_1.gems, 500)
	s.broken = 7 -- more than the tries of one change
	eq(receipt("b"), "granted")
	eq(s.saved.User_1.gems, 1000)
	eq(receipt("c", 99), "later")
	eq(receipt("d", 21, 5), "later")
	for _ = 1, 15 do
		eq(s.ask(p, "weapon", "Spear", false), "ok")
		eq(s.ask(p, "weapon", "Spear", true), "ok")
	end
	eq(receipt("a"), "granted")
	eq(s.saved.User_1.gems, 1000)
	eq(#s.saved.User_1.done, 22) -- 20 changes and 2 purchases
end)
test("too many clicks", function()
	local s = start(rich(1000))
	local p = s.join(1)
	s.delay = 0.05
	s.clock += 1
	for _ = 1, 30 do
		s.fire(p, "buy", "weapon", "Clock")
		s.fire(p, "buy", "weapon", "Boomerang")
	end
	task.wait(0.2)
	eq(s.writes, 1)
	eq(s.saved.User_1.owned.weapon.Boomerang, nil)
end)
test("a save that fails sells nothing, and a profile that cannot be read stays as it is", function()
	local s = start(rich(1000))
	local p = s.join(1)
	s.broken = 5
	s.clock += 1
	table.clear(s.received)
	s.fire(p, "buy", "weapon", "Clock")
	task.wait(0.4)
	local last
	for _, m in s.received do
		last = if m.what == "answer" then m.value else last
	end
	eq(last, "SAVE FAILED, RETRY")
	eq(s.saved.User_1.gems, 1000)
	eq(s.ask(p, "buy", "weapon", "Clock"), "ok")

	s = start({ User_1 = { version = 2, gems = 900 } })
	p = s.join(1)
	eq(s.ask(p, "buy", "weapon", "Clock"), "LOADING, TRY AGAIN")
	eq(s.saved.User_1.gems, 900)
end)
test("a closed shop sells nothing", function()
	local s = start(rich(1000), false)
	eq(s.ask(s.join(1), "buy", "weapon", "Clock"), "OPENS SOON")
	eq(s.writes, 0)
end)

test("the config fits the game: ids, stats, icons, prices", function()
	local config = read("skrypty/ReplicatedStorage/ShopConfig.module.luau", { Color3 = R.Color3 })()
	eq(config.OPEN, false) -- only the owner turns it on; change this line together with it
	local balance = read("skrypty/ServerScriptService/BalanceConfig.module.luau", {
		Color3 = R.Color3,
		game = { GetService = function()
			return { WaitForChild = function() end }
		end },
		require = function()
			return { EXP = 1, GOLD = 1 }
		end,
	})()
	local icons = read("skrypty/ReplicatedStorage/GameIcons.module.luau", { Vector2 = R.Vector2, Enum = R.Enum })()
	local seen = {}
	local function check(kind, thing, prices)
		assert(not seen[kind .. thing.id], "twice: " .. thing.id)
		seen[kind .. thing.id] = true
		assert(#prices > 0)
		for _, price in prices do
			assert(price >= 0 and price % 1 == 0, thing.id)
		end
	end
	for _, w in config.WEAPONS do
		check("weapon", w, { w.price })
		assert(balance.UPGRADES[w.id] and balance.UPGRADES[w.id].weapon and icons.has(w.id), w.id)
	end
	for id, card in balance.UPGRADES do
		assert(not card.weapon or seen["weapon" .. id], id .. " is not in the shop")
	end
	for _, u in config.UPGRADES do
		check("upgrade", u, u.prices)
		assert(balance.UPGRADES[u.id] and not balance.UPGRADES[u.id].weapon and icons.has(u.id), u.id)
	end
	for _, skin in config.SKINS do
		check("skin", skin, { skin.price or skin.robux })
		assert(seen["weapon" .. skin.weapon], skin.id)
		-- exactly one way to buy it; one for Robux only for a weapon that its buyer can use
		assert((skin.price == nil) == (skin.pass ~= nil), skin.id)
		assert(not skin.pass or config.hasWeapon(nil, skin.weapon), skin.id)
	end
	for _, pack in config.SILVER do
		check("pack", pack, { pack.silver, pack.robux })
	end
	-- nothing is made on Roblox before the owner sets the prices; change this together with ROBUX_OPEN
	eq(config.ROBUX_OPEN, false)
	for _, thing in config.SKINS do
		eq(thing.pass or 0, 0)
	end
	for _, pack in config.SILVER do
		eq(pack.product, 0)
	end
	eq(config.START, balance.LEVELS.startWeapon)
	eq(config.LEAST, balance.LEVELS.slots)
	assert(config.countOn({}, {}) >= config.LEAST)
	eq(config.hasWeapon(nil, balance.LEVELS.startWeapon), true) -- a run begins with it
	eq(config.hasWeapon({}, "Clock"), false)
	eq(config.hasWeapon({ Clock = true }, "Clock"), true)
end)
print(`{tests - failed} of {tests} shop tests passed`)
process.exit(if failed > 0 then 1 else 0)
