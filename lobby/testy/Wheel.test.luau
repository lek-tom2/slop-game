-- SSS.Profile, WheelMotion, the real SSS.Wheel and the real model with a made-up data store and players, in short real time:
--   lune run lobby/testy/Wheel.test.luau   (from the main folder of the repository)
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

---------------------------------------------------------------- one data store for all servers, which can fail
local saved, clock = {}, 1_800_000_000
local broken = { get = 0, before = 0, after = 0, delay = 0 } -- how many next calls fail; after = saved, but the answer got lost
local writes = 0
local store = {}
function store:GetAsync(key)
	task.wait(broken.delay)
	if broken.get > 0 then
		broken.get -= 1
		error("502")
	end
	return copy(saved[key])
end
function store:UpdateAsync(key, f)
	task.wait(broken.delay)
	if broken.before > 0 then
		broken.before -= 1
		error("502")
	end
	f(copy(saved[key])) -- Roblox may run it more than once
	local new, users = f(copy(saved[key]))
	if new ~= nil then
		assert(#users == 1)
		saved[key] = copy(new)
		writes += 1
	end
	if broken.after > 0 then
		broken.after -= 1
		error("504")
	end
end

local ids = 0
local function server(studio, dataStores)
	local players = { list = {}, PlayerAdded = signal(), PlayerRemoving = signal() }
	function players:GetPlayers()
		return table.clone(self.list)
	end
	local closing
	local services = {
		Players = players,
		RunService = { IsStudio = function()
			return studio or false
		end },
		HttpService = { GenerateGUID = function()
			ids += 1
			return "id" .. ids
		end },
		DataStoreService = dataStores or { GetDataStore = function(_, name)
			assert(name == "Profiles")
			return store
		end },
	}
	local env = {
		game = { GetService = function(_, name)
			return services[name]
		end, BindToClose = function(_, f)
			closing = f
		end },
		Instance = { new = function()
			return {}
		end },
		warn = function() end,
		os = { time = function()
			return clock
		end, clock = os.clock },
		task = { wait = function(s)
			return task.wait((s or 0) / 50)
		end, spawn = task.spawn },
	}
	local s = { players = players, services = services, env = env, profile = read("skrypty/ServerScriptService/Profile.module.luau", env)() }
	function s.join(id)
		local p = { UserId = id, Parent = players, attributes = {} }
		function p:SetAttribute(name, value)
			self.attributes[name] = value
		end
		table.insert(players.list, p)
		players.PlayerAdded:Fire(p)
		task.wait(0.02) -- it is loaded now, when nothing is broken
		return p
	end
	function s.leave(p)
		table.remove(players.list, table.find(players.list, p))
		p.Parent = nil
		players.PlayerRemoving:Fire(p)
	end
	function s.close()
		closing()
	end
	return s
end
local tests, failed = 0, 0
local function test(name, f)
	saved = {}
	broken.get, broken.before, broken.after, broken.delay = 0, 0, 0, 0
	tests += 1
	local ok, problem = pcall(f)
	if not ok then
		failed += 1
		print("FAILED " .. name .. ": " .. tostring(problem))
	end
end
local function eq(a, b)
	if a ~= b then
		error(`{a} instead of {b}`, 2)
	end
end
local HOURS = 3 * 60 * 60

test("a new player, a spin and the next one after 3 hours, also on another server", function()
	local s, t = server(), server()
	s.profile.start()
	t.profile.start()
	local p = s.join(1)
	eq(s.profile.get(p).gems, 0)
	eq(s.profile.spin(p, 50, HOURS), "ok")
	eq(s.profile.spin(p, 50, HOURS), "early")
	local again = t.join(1)
	clock += HOURS - 1
	eq(t.profile.spin(again, 50, HOURS), "early")
	clock += 1
	eq(t.profile.spin(again, 30, HOURS), "ok")
	eq(s.profile.spin(p, 50, HOURS), "early") -- the first server remembers an old spin, but the saved one counts
	eq(saved.User_1.gems, 80)
	eq(s.profile.get(p).gems, 80)
end)
test("a lost answer does not count twice", function()
	local s = server()
	s.profile.start()
	local p = s.join(1)
	broken.after = 2
	eq(s.profile.spin(p, 50, HOURS), "ok")
	eq(saved.User_1.gems, 50)
	broken.after = 1
	eq(s.profile.buy(p, "weapon", "Katana", 50), "ok")
	eq(saved.User_1.gems, 0)
	eq(s.profile.get(p).owned.weapon.Katana, true)
end)
test("shop: buying, upgrades, skins, classes", function()
	local s = server()
	s.profile.start()
	local p = s.join(1)
	eq(s.profile.buy(p, "weapon", "Katana", 10), "poor")
	s.profile.spin(p, 100, HOURS)
	eq(s.profile.equipSkin(p, "Scythe", "ScytheGold"), "locked")
	eq(s.profile.buy(p, "skin", "ScytheGold", 30), "ok")
	eq(s.profile.buy(p, "skin", "ScytheGold", 30), "owned")
	eq(s.profile.equipSkin(p, "Scythe", "ScytheGold"), "ok")
	eq(saved.User_1.equipped.skin.Scythe, "ScytheGold")
	eq(s.profile.equipSkin(p, "Scythe", nil), "ok")
	eq(saved.User_1.equipped.skin.Scythe, nil)
	eq(s.profile.upgrade(p, "HP", 2, 10), "level")
	eq(s.profile.upgrade(p, "HP", 1, 10), "ok")
	eq(s.profile.upgrade(p, "HP", 1, 10), "level")
	eq(s.profile.chooseClass(p, "Knight"), "locked")
	eq(s.profile.chooseClass(p, "Reaper", true), "ok")
	eq(s.profile.buy(p, "class", "Knight", 60), "ok")
	eq(s.profile.chooseClass(p, "Knight"), "ok")
	eq(saved.User_1.equipped.class, "Knight")
	eq(saved.User_1.gems, 0)
	assert(not pcall(s.profile.buy, p, "skin", "x", -5) and not pcall(s.profile.buy, p, "skin", "x", 0 / 0))
end)
test("loading fails: nothing is sold and nothing is overwritten", function()
	saved.User_1 = { version = 1, gems = 70 }
	broken.get = 3
	local s = server()
	s.profile.start()
	local p = s.join(1)
	eq(s.profile.get(p), nil)
	eq(s.profile.spin(p, 50, HOURS), "failed")
	eq(saved.User_1.gems, 70)
	task.wait(0.4)
	eq(s.profile.get(p).gems, 70)
end)
test("saving fails to the end: nothing is won, and the profile is read again", function()
	local s = server()
	s.profile.start()
	local p = s.join(1)
	broken.before = 5
	eq(s.profile.spin(p, 50, HOURS), "failed")
	task.wait(0.05)
	eq(s.profile.get(p).gems, 0)
	eq(s.profile.spin(p, 50, HOURS), "ok")
end)
test("a profile from a newer version or a damaged one stays as it is, unknown fields stay too", function()
	for id, odd in { { version = 2, gems = 5 }, "text", { version = 1, gems = "7" }, { version = 1, gems = -1 } } do
		saved["User_" .. id] = odd
		local s = server()
		s.profile.start()
		local p = s.join(id)
		eq(s.profile.get(p), nil)
		eq(s.profile.spin(p, 50, HOURS), "failed")
		eq(saved["User_" .. id], odd)
	end
	saved.User_9 = { version = 1, gems = 5, later = { a = 1 }, owned = { weapon = { Unknown = true }, pet = { Cat = true } } }
	local s = server()
	s.profile.start()
	eq(s.profile.spin(s.join(9), 50, HOURS), "ok")
	eq(saved.User_9.later.a, 1)
	eq(saved.User_9.owned.weapon.Unknown and saved.User_9.owned.pet.Cat, true)
end)
test("two changes at once, a player who leaves and a server that closes", function()
	local s = server()
	s.profile.start()
	local p = s.join(1)
	broken.delay = 0.1
	local first
	task.spawn(function()
		first = s.profile.spin(p, 50, HOURS)
	end)
	eq(s.profile.spin(p, 50, HOURS), "busy")
	s.leave(p)
	s.close()
	eq(first, "ok")
	eq(saved.User_1.gems, 50)
	for _ = 1, 40 do
		clock += HOURS
	end
end)
test("Studio without access to data stores works in memory", function()
	local s = server(true, { GetDataStore = function()
		error("You must publish this place to the web to access DataStore.")
	end })
	s.profile.start()
	local p = s.join(1)
	task.wait(0.05)
	eq(s.profile.spin(p, 50, HOURS), "ok")
	eq(s.profile.get(p).gems, 50)
	eq(saved.User_1, nil)
end)

local config = read("lobby/skrypty/ReplicatedStorage/WheelConfig.module.luau")()
local motion = read("lobby/skrypty/ReplicatedStorage/WheelMotion.module.luau")()
test("chances: together 100%, as drawn, about 50 gems on average", function()
	local all, average = 0, 0
	for _, prize in config.PRIZES do
		all += prize.chance
		average += prize.chance * prize.gems / 100
	end
	eq(all, 100)
	assert(average > 48 and average < 52, average)
	local drawn, N = {}, 400000
	for n = 0, N - 1 do
		local i = motion.roll(config.PRIZES, (n + 0.5) / N)
		drawn[i] = (drawn[i] or 0) + 1
	end
	for i, prize in config.PRIZES do
		assert(math.abs(drawn[i] / N * 100 - prize.chance) < 0.01)
	end
	eq(motion.roll(config.PRIZES, 0), 1)
	eq(motion.roll(config.PRIZES, 1), #config.PRIZES)
end)

local place = R.Instance.new("DataModel")
local model = read("lobby/budowanie/WheelModel.luau")()
local silver = read("skrypty/ReplicatedStorage/SilverIcon.module.luau", { Instance = R.Instance, UDim2 = R.UDim2, Color3 = R.Color3 })()
test("the wheel stops with the won prize under the pointer", function()
	for _, frame in { R.CFrame.new(), R.CFrame.new(30, 4, -12) * R.CFrame.Angles(0, 1, 0) } do
		local wheel = model.build(R, frame, config.PRIZES, silver)
		local rotor = wheel.Rotor
		local rest = rotor.Hub.CFrame
		local plates = {}
		local disc = rotor.Disc
		local ppu = disc.Screen.PixelsPerStud
		for i = 1, #config.PRIZES do
			local plate = disc.Screen["Prize" .. i] -- on the front of the disc: right is -X, down is -Y
			local x, y = plate.Position.X.Offset / ppu - disc.Size.X / 2, disc.Size.Y / 2 - plate.Position.Y.Offset / ppu
			table.insert(plates, { gems = plate.Silver.Text, at = rest:ToObjectSpace(disc.CFrame * R.CFrame.new(-x, y, 0)) })
		end
		eq(#plates, #config.PRIZES)
		local angle = 0
		for n = 1, 400 do
			local prize = n % #config.PRIZES + 1
			local to = motion.target(angle, prize, #config.PRIZES, config.TURNS, math.random() * 2 - 1)
			assert(to - angle >= config.TURNS * 2 * math.pi and motion.prizeAt(to, #config.PRIZES) == prize)
			eq(motion.angle(angle, to, 1), to)
			angle = to % (2 * math.pi)
			local best, top = nil, -math.huge
			for _, plate in plates do
				local y = (R.CFrame.Angles(0, 0, -angle) * plate.at).Position.Y
				if y > top then
					best, top = plate, y
				end
			end
			eq(best.gems, tostring(config.PRIZES[prize].gems))
		end
	end
end)
test("the server script: too far, a spin, too early, bad messages", function()
	local s = server()
	local fromClient, received = signal(), {}
	R.implementProperty("RemoteEvent", "OnServerEvent", function()
		return fromClient
	end)
	R.implementMethod("RemoteEvent", "FireClient", function(_, player, prize, text)
		table.insert(received, { player = player, prize = prize, text = text })
	end)
	R.implementMethod("Instance", "WaitForChild", function(self, name)
		return self:FindFirstChild(name) or error("no " .. name)
	end)
	local workspace = place:GetService("Workspace")
	model.build(R, R.CFrame.new(0, 0, 21), config.PRIZES, silver).Parent = workspace
	local env = s.env
	env.workspace, env.Instance = workspace, R.Instance
	s.services.ReplicatedStorage = place:GetService("ReplicatedStorage")
	for _, name in { "WheelConfig", "WheelMotion" } do
		local m = R.Instance.new("ModuleScript")
		m.Name = name
		m.Parent = s.services.ReplicatedStorage
	end
	env.Random = { new = function()
		return { NextNumber = function()
			return math.random()
		end }
	end }
	env.script = { Parent = { WaitForChild = function()
		return { Name = "Profile" }
	end } }
	env.require = function(m)
		return ({ Profile = s.profile, WheelConfig = config, WheelMotion = motion })[m.Name]
	end
	env.Instance = { new = function(class)
		return if class == "DataStoreGetOptions" then {} else R.Instance.new(class)
	end }
	read("lobby/skrypty/ServerScriptService/Wheel.server.luau", env)()
	local p = s.join(5)
	local root = { Position = R.Vector3.new(0, 3, -60) }
	p.Character = { FindFirstChild = function()
		return root
	end }
	eq(p.attributes.Gems, 0)
	fromClient:Fire(p, "spin")
	eq(received[1].text, "COME CLOSER")
	root.Position = R.Vector3.new(0, 3, 10)
	fromClient:Fire(p, { "spin" })
	fromClient:Fire(p, nil)
	eq(#received, 1)
	broken.delay = 0.05
	for _ = 1, 20 do
		fromClient:Fire(p, "spin") -- clicked many times
	end
	task.wait(0.3)
	eq(#received, 2)
	local gems = config.PRIZES[received[2].prize].gems
	eq(p.attributes.Gems, gems)
	eq(saved.User_5.gems, gems)
	eq(p.attributes.NextSpin, clock + HOURS)
	fromClient:Fire(p, "spin")
	task.wait(0.2)
	eq(received[3].text, "COME BACK LATER")
	eq(saved.User_5.gems, gems)
end)
print(`{tests - failed} of {tests} wheel tests passed`)
process.exit(if failed > 0 then 1 else 0)
