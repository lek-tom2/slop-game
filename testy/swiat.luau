-- A made-up world for testy/Ataki.test.luau: players, remotes, enemies and a flat map. testy/studio.sh puts it after its head, in
-- front of the real modules. Everything that would touch the open place, save data or wait is replaced here.
local realInstance, realTask = Instance, task
local world = {} :: any -- filled by freshWorld()

local function signal()
	local connected = {}
	return {
		Connect = function(_, callback)
			table.insert(connected, callback)
			return {}
		end,
		Fire = function(_, ...)
			for _, callback in table.clone(connected) do
				callback(...)
			end
		end,
		Wait = function()
			coroutine.yield() -- never comes back
		end,
	} :: any
end

local function withAttributes(object: any)
	local values = {}
	object.SetAttribute = function(_, name, value)
		values[name] = value
	end
	object.GetAttribute = function(_, name)
		return values[name]
	end
	return object
end

-- a RemoteEvent; sent = what went to the players: { player or "all", ... }
local function remote(name: string)
	local sent = {}
	return withAttributes({
		Name = name, sent = sent, OnServerEvent = signal(),
		FireClient = function(_, player, ...)
			table.insert(sent, { player, ... })
		end,
		FireAllClients = function(_, ...)
			table.insert(sent, { "all", ... })
		end,
	})
end

local Instance = {
	new = function(class: string, parent: any?): any
		if class == "ProximityPrompt" then -- a real one, but a test can press it: world.press(player, thing with the prompt)
			local real, triggered = realInstance.new(class), signal()
			return setmetatable({ Triggered = triggered, Destroy = function() real:Destroy() end }, {
				__index = real,
				__newindex = function(_, key, value)
					(real :: any)[key] = value
					if key == "Parent" then
						world.prompts[value] = triggered
					end
				end,
			}) :: any
		end
		if class ~= "RemoteEvent" and class ~= "Configuration" then
			return realInstance.new(class, parent)
		end
		return setmetatable(remote(class), {
			__newindex = function(object, key, value)
				rawset(object, key, value)
				if key == "Parent" and value == find then
					find[object.Name] = object
				end
			end,
		})
	end,
}
local workspace: any -- a folder outside the place
local task = setmetatable({
	wait = function()
		coroutine.yield() -- never comes back: nothing is left running after the tests
	end,
	delay = function(seconds, callback)
		table.insert(world.delayed, { seconds = seconds, callback = callback }) -- a test can call it
	end,
}, { __index = realTask })

function MODULES.Moby()
	local GolemConfig = require("GolemConfig")
	local function kind(hp, more)
		local r = {
			hp = hp, predkosc = 18, obrazenia = 5, przerwa = 0.8, rozmiar = 5, od = 0, waga = 10,
			wysokosc = 5, srodek = CFrame.new(0, 2.5, 0),
		}
		for key, value in more or {} do
			r[key] = value
		end
		return r
	end
	local rib = { obrazenia = 8, zasieg = 45, odZasiegu = 9, pierwszy = 1.5, przerwaOd = 4, przerwaDo = 6, tempo = 1, predkosc = 38, lot = 60 }
	local nothing = function() end
	local Moby = {
		pauza = false, MAX_MOBOW = 250, MAX_STOS = 3, PROMIEN_POJAWIANIA = 90,
		HITBOX = { player = { radius = 2, above = 3, underFeet = 3, solid = 1 }, rib = 2, ribHeight = 3 },
		RODZAJE = {
			Kulak = kind(10), Szkielet = kind(15, { rzut = rib }), Mumia = kind(30), Wojownik = kind(45),
			Golem = kind(GolemConfig.HEALTH, { golem = true, maxNaraz = 2, maxLosowo = 1, dropsFreeChest = true }),
			BoneKing = kind(600, { king = true, skala = 1, maxNaraz = 10, waga = 0, dropsFreeChest = true }),
		},
		Zabity = { Event = signal() }, NewRun = { Event = signal() }, extraGolems = 0, refresh = nothing, resize = nothing, wyczysc = nothing, dodajCzas = nothing, spawnNear = nothing,
	}
	function Moby.wPromieniu(position, radius)
		local result = {}
		for _, enemy in world.enemies do
			if enemy.hp > 0 and (enemy.Position - position).Magnitude <= radius + enemy.Size.X / 2 then
				table.insert(result, enemy)
			end
		end
		return result
	end
	function Moby.obrazenia(enemy, damage, player, crit, weapon)
		if enemy.hp <= 0 then
			return nil
		end
		enemy.hp -= damage
		table.insert(enemy.hits, { damage = damage, player = player, crit = crit, weapon = weapon, time = world.time })
		if enemy.hp <= 0 then
			Moby.Zabity.Event:Fire(enemy, enemy.kind or "Kulak", enemy.Position, player)
		end
		return enemy.hp
	end
	return setmetatable(Moby, {
		__index = function()
			return 1 -- all other numbers, SSS.Balance lists them
		end,
	})
end
function MODULES.Mapa()
	local function flat()
		return 0
	end
	return { N = 4, ROZMIAR = 64, wysokosc = flat, czyWolne = function() return true end }
end
function MODULES.Kulki()
	return {
		PROMIEN = 5, PIONOWO = 5, LOT = 0.4, LACZ_PO = 180, MAX = 1000, FIOLETOWY = 10, CZERWONY = 50,
		start = function(collected)
			world.collect = collected -- (player, exp)
		end,
		upusc = function(position, exp, count)
			table.insert(world.drops, { position = position, exp = exp, count = count or 1 })
		end,
	}
end
function MODULES.GoldCoins()
	return {
		drop = function(player, position, count)
			table.insert(world.coins, { player = player, position = position, count = count })
		end,
	}
end
function MODULES.GolemBrain()
	return {}
end
function MODULES.BoneKingBrain()
	return {}
end
function MODULES.Purchases() -- nothing is sold in the tests and nobody has bought anything
	local nothing = function() end
	return {
		start = nothing, offer = nothing, prompt = nothing, spend = nothing,
		left = function()
			return 0
		end,
	}
end
function MODULES.ModelSkrzyni()
	return {
		SZER = 4, GLEB = 3, WYS_KORPUSU = 2, WYS_CALA = 3, KAT_OTWARCIA = 1, czesc = function() end,
		zbuduj = function(cframe, free)
			local part = realInstance.new("Part")
			part.Name = if free then "Free" else "Paid"
			part.CFrame = cframe
			return part
		end,
	}
end

-- everything from the beginning: SSS.Ataki starts in an empty world
local function freshWorld()
	table.clear(loaded)
	for name, value in find do
		if type(value) == "table" and name ~= "Parent" then
			find[name] = nil
		end
	end
	for _, name in { "LevelUp", "Lup", "Admin", "KulkiZdarzenia" } do
		find[name] = remote(name)
	end
	workspace = realInstance.new("Folder")
	world = { time = 0, enemies = {}, players = {}, coins = {}, drops = {}, prompts = {}, delayed = {} }
	world.press = function(player, thing)
		world.prompts[thing]:Fire(player)
	end
	SERVICES.Players = { PlayerAdded = signal(), PlayerRemoving = signal(), GetPlayers = function() return table.clone(world.players) end }
	SERVICES.RunService = { Heartbeat = signal(), IsStudio = function() return true end }
	SERVICES.DataStoreService = { GetDataStore = function() error("not allowed in a test") end }
	require("BalanceConfig").CHESTS.count = 3
	require("BalanceConfig").VASES.count = 6
	require("BalanceConfig").TOTEMS.apart = 40
	local summon = require("BossSummonConfig") -- the made-up map is small
	summon.apart = { Skrzynki = 10, Vases = 10, Totems = 20 }
	local models = realInstance.new("Folder")
	for _, name in { "ClayVase", "MossyVase" } do
		local part = realInstance.new("Part", models)
		part.Name = name
		part:SetAttribute("Middle", Vector3.new(0, 1.9, 0))
	end
	find.VaseMeshes = models
	find.TotemMeshes = {}
	require("Ataki")
	return world
end

-- time goes on: 60 frames per second
local function run(seconds: number)
	for _ = 1, math.round(seconds * 60) do
		world.time += 1 / 60
		SERVICES.RunService.Heartbeat:Fire(1 / 60)
	end
end

local function newLife(player: any)
	local character = realInstance.new("Model")
	realInstance.new("Humanoid", character)
	local root = realInstance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Position = Vector3.new(0, 3, 0)
	root.Parent = character
	player.Character = character
	player.CharacterAdded:Fire(character)
end
local function join(): any
	local player = withAttributes({ UserId = #world.players + 1, Parent = SERVICES.Players, CharacterAdded = signal() })
	table.insert(world.players, player)
	SERVICES.Players.PlayerAdded:Fire(player)
	newLife(player)
	return player
end

local function enemy(x: number, z: number, hp: number?): any
	local e = { Position = Vector3.new(x, 2.5, z), Size = Vector3.new(5, 5, 5), hp = hp or 1e9, hits = {} }
	table.insert(world.enemies, e)
	return e
end
