-- The real server scripts of the lobby on its real map with made-up players and teleports, in short real time:
--   lune run lobby/testy/Lobby.test.luau   (from the main folder of the repository)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local task = require("@lune/task")
local process = require("@lune/process")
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
R.implementMethod("Instance", "WaitForChild", function(self, name)
	return self:FindFirstChild(name) or error("no " .. name)
end)
local clock = os.clock
R.implementMethod("Workspace", "GetServerTimeNow", function()
	return clock()
end)
local fromClient, received = signal(), {}
R.implementProperty("RemoteEvent", "OnServerEvent", function()
	return fromClient
end)
R.implementMethod("RemoteEvent", "FireClient", function(_, player, state, note)
	table.insert(received, { player = player, state = state, note = note })
end)

local place = R.Instance.new("DataModel")
local workspace = place:GetService("Workspace")
local build = luau.load(fs.readFile("lobby/budowanie/LobbyMap.luau"), { debugName = "LobbyMap" })()

local players = { list = {}, PlayerAdded = signal(), PlayerRemoving = signal() }
function players:GetPlayers()
	return table.clone(self.list)
end
local teleports, teleportWorks = {}, true
local teleport = { TeleportInitFailed = signal() }
function teleport:TeleportAsync(id, who, options)
	if not teleportWorks then
		error("made-up failure")
	end
	table.insert(teleports, { place = id, who = who, options = options })
end
local studio = false
local guid = 0
local services = {
	Players = players, TeleportService = teleport, RunService = { IsStudio = function()
		return studio
	end },
	HttpService = { GenerateGUID = function()
		guid += 1
		return "guid" .. guid
	end },
}
local game_ = { GetService = function(_, name)
	return services[name] or place:GetService(name)
end }
local config = luau.load(fs.readFile("lobby/skrypty/ReplicatedStorage/LobbyConfig.module.luau"))()
config.GAME_PLACE, config.CHOOSE_SECONDS, config.WAIT_SECONDS, config.FULL_SECONDS = 123, 1.2, 1, 0.6
config.LEAVE_SECONDS, config.REENTER_SECONDS, config.FRIEND_SECONDS, config.TELL_SECONDS = 0.6, 0.3, 0.3, 0.3
local env
local loaded = { LobbyConfig = config }
local fakeInstance = { new = function(class)
	if class == "TeleportOptions" then -- Lune does not know its methods
		return { SetTeleportData = function(self, data)
			self.data = data
		end }
	end
	return R.Instance.new(class)
end }
local SSS = "lobby/skrypty/ServerScriptService/"
local sources = {}
for _, name in { "Parties", "PartyTeleport" } do
	sources[name] = fs.readFile(SSS .. name .. ".module.luau")
end
local function finder(names)
	return { WaitForChild = function(_, name)
		return names[name] or error("no " .. name)
	end }
end
local SHORT = { wait = function(s)
	return task.wait((s or 0) / if (s or 0) >= 2 then 10 else 1)
end, spawn = task.spawn, defer = task.defer, delay = task.delay }
env = {
	game = game_, workspace = workspace, Instance = fakeInstance, Color3 = R.Color3, CFrame = R.CFrame, Vector3 = R.Vector3, Enum = R.Enum,
	task = SHORT, warn = function() end, script = { Parent = finder({ Parties = "Parties", PartyTeleport = "PartyTeleport" }) },
	require = function(name)
		if type(name) ~= "string" then
			name = name.Name
		end
		if not loaded[name] then
			loaded[name] = luau.load(sources[name], { debugName = name, environment = env, injectGlobals = true })()
		end
		return loaded[name]
	end,
}
local cfg = R.Instance.new("ModuleScript")
cfg.Name = "LobbyConfig"
cfg.Parent = place:GetService("ReplicatedStorage")

local friends = {} -- "1 2" = the players with these ids are friends
local function player(name)
	local root = { CFrame = R.CFrame.new(0, 4, 6), Name = "HumanoidRootPart" }
	setmetatable(root, { __index = function(_, k)
		return if k == "Position" then rawget(root, "CFrame").Position else nil
	end })
	local p = { DisplayName = name, UserId = #name, Parent = players, CharacterRemoving = signal() }
	function p:IsFriendsWithAsync(id)
		task.wait(0.05)
		return friends[self.UserId .. " " .. id] or friends[id .. " " .. self.UserId] or false
	end
	p.Character = { FindFirstChild = function()
		return root
	end, PivotTo = function(_, cf)
		root.CFrame = cf
	end }
	p.root = root
	table.insert(players.list, p)
	players.PlayerAdded:Fire(p)
	return p
end
local function gone(p)
	table.remove(players.list, table.find(players.list, p))
	p.Parent = nil
	players.PlayerRemoving:Fire(p)
end
local function last(p)
	for i = #received, 1, -1 do
		if received[i].player == p then
			return received[i].state, received[i].note
		end
	end
	return nil
end

local ok, problem = xpcall(function()
	build(R).Parent = workspace
	task.spawn(luau.load(fs.readFile(SSS .. "Lobby.server.luau"), { debugName = "Lobby", environment = env, injectGlobals = true }))
	task.wait(0.2)
	local chambers = workspace.Lobby.Chambers
	local function walk(p, n) -- up to the door from the middle of the lobby
		p.root.CFrame = chambers["Chamber" .. n].Door.CFrame * R.CFrame.new(0, -2.5, 2)
		task.wait(0.25)
	end
	local function inside(p, n)
		local at = chambers["Chamber" .. n].Door.CFrame:PointToObjectSpace(p.root.Position)
		return at.Z < -1 and at.Z > -13 and math.abs(at.X) < 6
	end
	local screen = chambers.Chamber2.Sign.Screen

	local a, b, c = player("A"), player("Bb"), player("Ccc")
	for n = 1, 8 do -- every door lets in and LEAVE puts the player out of its reach
		walk(a, n)
		assert(inside(a, n) and last(a).chamber == n and last(a).host, "door " .. n)
		fromClient:Fire(a, "leave")
		task.wait(0.5)
		assert(last(a) == nil and not inside(a, n) and (a.root.Position - chambers["Chamber" .. n].Door.CFrame.Position).Magnitude > 6)
	end
	walk(a, 2)
	fromClient:Fire(a, "size", 2)
	walk(b, 2)
	assert(inside(b, 2) and (a.root.Position - b.root.Position).Magnitude > 3 and not last(b).host)
	walk(c, 2)
	assert(not inside(c, 2) and screen.Count.Text == "2/2" and string.find(screen.Status.Text, "STARTS"))
	c.root.CFrame = R.CFrame.new(0, 4, 6) -- or C would go in when the chamber is free
	task.wait(0.5)
	assert(#teleports == 1 and #teleports[1].who == 2 and teleports[1].place == 123 and teleports[1].options.data.partySize == 2)
	assert(screen.Status.Text == "GOING...")
	-- one of them fails later: the next try goes to the same server
	teleport.TeleportInitFailed:Fire(b, R.Enum.TeleportResult.Failure, "made-up")
	gone(a)
	task.wait(0.4)
	assert(#teleports == 2 and teleports[2].who[1] == b and teleports[2].options.ReservedServerId == teleports[1].options.ReservedServerId)
	-- and does not go in the end: out with a text
	task.wait(0.6)
	assert(select(2, last(b)) == "TELEPORT FAILED, TRY AGAIN" and screen.Count.Text == "0/4" and screen.Status.Text == "WALK IN")

	-- PLAY: into the first free chamber, then the host chooses who may join
	local d, e = player("Dddd"), player("Eeeee")
	friends["2 3"] = true
	fromClient:Fire(b, "play")
	task.wait(0.05)
	assert(inside(b, 1) and last(b).host and last(b).access == "Public")
	fromClient:Fire(b, "play") -- does nothing for somebody who is in a chamber already
	fromClient:Fire(d, "play")
	task.wait(0.05)
	assert(inside(b, 1) and inside(d, 2))
	fromClient:Fire(d, "leave")
	task.wait(0.4)
	walk(d, 1) -- a stranger is inside before the choice
	assert(inside(d, 1))
	fromClient:Fire(b, "access", "Friends")
	task.wait(0.15)
	assert(not inside(d, 1) and last(d) == nil and select(2, last(d)) == "ONLY FRIENDS OF THE HOST CAN JOIN" and last(b).access == "Friends")
	fromClient:Fire(b, "size", 3)
	task.wait(0.05)
	assert(string.find(chambers.Chamber1.Sign.Screen.Status.Text, "FRIENDS"))
	walk(e, 1)
	assert(not inside(e, 1) and select(2, last(e)) == "ONLY FRIENDS OF THE HOST CAN JOIN")
	walk(c, 1)
	assert(inside(c, 1) and #last(b).names == 2) -- a friend
	fromClient:Fire(b, "access", "Private") -- the friend stays and they go at once
	task.wait(0.15)
	assert(inside(c, 1) and last(b).size == 2)
	walk(e, 1)
	assert(not inside(e, 1) and select(2, last(e)) == "THIS TELEPORT IS PRIVATE")
	e.root.CFrame, d.root.CFrame = R.CFrame.new(0, 4, 6), R.CFrame.new(3, 4, 6)
	task.wait(0.5)
	assert(#teleports == 3 and #teleports[3].who == 2)
	task.wait(0.8)
	c.root.CFrame = R.CFrame.new(-3, 4, 6)
	local many = {}
	for i = 1, 9 do
		many[i] = player("Player " .. i)
		fromClient:Fire(many[i], "play")
	end
	task.wait(0.1)
	for i = 1, 8 do
		assert(inside(many[i], i), "PLAY " .. i)
	end
	assert(last(many[9]) == nil and select(2, last(many[9])) == "ALL TELEPORTS ARE BUSY")
	for _, p in many do
		gone(p)
	end

	teleportWorks = false
	walk(c, 3)
	fromClient:Fire(c, "size", 1)
	task.wait(1.2)
	assert(inside(c, 3) and last(c).size == nil and not last(c).leaving) -- the chamber works again
	c.CharacterRemoving:Fire()
	task.wait(0.1)
	assert(chambers.Chamber3.Sign.Screen.Count.Text == "0/4")
	studio = true
	task.wait(0.4)
	walk(c, 3)
	fromClient:Fire(c, "size", 1)
	task.wait(0.8)
	assert(select(2, last(c)) == "TELEPORT WORKS ONLY ON ROBLOX")
	task.wait(1.6)
	assert(last(c) == nil and select(2, last(c)) == "TIME IS UP")
	print("lobby test passed")
end, debug.traceback)
if not ok then
	print(problem)
end
process.exit(if ok then 0 else 1) -- the loop of the server never ends
