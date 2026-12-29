-- LobbyGate, the script of the game that sends players to the lobby, with made-up services:
--   lune run lobby/testy/Gate.test.luau   (from the main folder of the repository)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local task = require("@lune/task")
local source = fs.readFile("skrypty/ServerScriptService/LobbyGate.server.luau")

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
-- o: places (pages of { PlaceId, Name }), private, studio, brokenPages and brokenTeleports = how many first calls fail
local function start(o)
	local w = { teleports = {}, warnings = 0, players = { { Parent = true } } }
	local list = { PlayerAdded = signal(), PlayerRemoving = signal(), GetPlayers = function()
		return table.clone(w.players)
	end }
	local broken, failing = o.brokenPages or 0, o.brokenTeleports or 0
	w.teleport = { TeleportInitFailed = signal(), TeleportAsync = function(_, place, who)
		failing -= 1
		assert(failing < 0, "made-up failure")
		table.insert(w.teleports, { place = place, player = who[1] })
	end }
	local assets = { GetGamePlacesAsync = function()
		broken -= 1
		assert(broken < 0, "made-up failure")
		local page = 1
		return setmetatable({ GetCurrentPage = function()
			return o.places[page]
		end, AdvanceToNextPageAsync = function()
			page += 1
		end }, { __index = function(_, k)
			return if k == "IsFinished" then page >= #o.places else nil
		end })
	end }
	local services = { Players = list, TeleportService = w.teleport, AssetService = assets, RunService = { IsStudio = function()
		return o.studio or false
	end } }
	w.join = function()
		local p = { Parent = true }
		table.insert(w.players, p)
		list.PlayerAdded:Fire(p)
		return p
	end
	task.spawn(luau.load(source, { debugName = "LobbyGate", injectGlobals = true, environment = {
		game = { PlaceId = 1, PrivateServerId = o.private or "", GetService = function(_, name)
			return services[name]
		end },
		warn = function()
			w.warnings += 1
		end,
		task = { spawn = task.spawn, wait = function()
			return task.wait(0.01)
		end },
	} }))
	task.wait(0.1)
	return w
end

local PLACES = { { { PlaceId = 1, Name = "Lobby game" }, { PlaceId = 5, Name = "Test" } }, { { PlaceId = 7, Name = "Lobby_publikacja" } } }
local w = start({ places = PLACES })
assert(#w.teleports == 1 and w.teleports[1].place == 7 and w.warnings == 0) -- not the game itself, and from the second page
local late = w.join()
assert(#w.teleports == 2 and w.teleports[2].player == late)
w.teleport.TeleportInitFailed:Fire(late, nil, "made-up")
task.wait(0.05)
assert(#w.teleports == 3)
for _ = 1, 5 do
	w.teleport.TeleportInitFailed:Fire(late, nil, "made-up")
	task.wait(0.05)
end
assert(#w.teleports == 4) -- three tries, then the player stays in the game

assert(#start({ places = PLACES, private = "guid" }).teleports == 0) -- a party from the lobby
assert(#start({ places = PLACES, studio = true }).teleports == 0)
assert(#start({ places = PLACES, brokenPages = 2 }).teleports == 1)
assert(#start({ places = PLACES, brokenTeleports = 2 }).teleports == 1)
w = start({ places = { { { PlaceId = 1, Name = "tak" } } } })
assert(#w.teleports == 0 and w.warnings == 3)
w.join()
assert(#w.teleports == 0)
print("gate test passed")
