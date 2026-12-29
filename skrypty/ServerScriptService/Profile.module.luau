--!strict
-- ServerScriptService.Profile (in the lobby and in the game): what a player keeps for good: gems (shown to players as SILVER),
-- unlocked things, upgrades.
--   Profile.start()               -- once per place, before the rest
--   Profile.get(player)           -- a Data table only to read, nil = not loaded: sell nothing then and give only the starting things
--   Profile.onChange(f)           -- f(player, data or nil) after every load and change
-- These wait until the change is saved and give back an Answer; only "ok" means that something has changed:
--   Profile.spin(player, gems, wait)              -- the wheel: adds gems when the last spin was at least wait seconds ago
--   Profile.buy(player, kind, id, price)          -- kind = "weapon", "skin" or "class"
--   Profile.upgrade(player, id, level, price)     -- level has to be the next one
--   Profile.addSilver(player, gems, purchaseId)   -- bought for Robux; the same purchase counts once
--   Profile.equipSkin(player, weapon, skin, free) -- skin = nil takes it off; free = true for one he has without buying it here
--   Profile.useWeapon(player, weapon, on)         -- on = false: he does not want it on his cards
--   Profile.chooseClass(player, class, free)      -- free = true for a class that everybody has
-- Prices, ids and levels come from the configs on the server, never from a client.
--
-- Data store "Profiles", key User_<id>, the format is described in dokumentacja/SYSTEMY.md. The server never writes what it
-- remembers: every change is one UpdateAsync that checks and edits what is saved at that moment. So two servers cannot overwrite
-- each other, and a failed load cannot erase anything. Every change has its own id, kept in done, so a repeated one counts once.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local STORE = if RunService:IsStudio() then "ProfilesTest" else "Profiles"
local VERSION = 1
local KINDS = { "weapon", "skin", "class" }
local REMEMBERED = 20 -- ids in done; only a change that is being repeated looks for its id
local PURCHASE = "R$" -- ids of purchases begin with it: Roblox can repeat one days later, so many more of them stay
local PURCHASES = 200
local TRIES = 5 -- of saving one change
local LONGEST_PAUSE = 10 -- seconds between tries
local CLOSING = 25 -- a closing server waits so long for changes that are being saved (Roblox gives it 30 s)

export type Answer = "ok" | "early" | "poor" | "owned" | "level" | "locked" | "busy" | "failed"
export type Data = {
	version: number,
	gems: number,
	spunAt: number, -- os.time() of the last spin, 0 = never
	owned: { [string]: { [string]: boolean } }, -- [kind][id] = true
	upgrades: { [string]: number }, -- [id] = level
	equipped: { class: string?, skin: { [string]: string }, off: { [string]: boolean } }, -- skin[weapon] = id, off[weapon] = true
	done: { string },
}
type Account = { data: Data?, unreadable: boolean, loading: boolean, busy: boolean }

local Profile = {}
local accounts: { [Player]: Account } = {}
local listeners: { (Player, Data?) -> () } = {}
local saving = 0

local function tell(player: Player)
	local account = accounts[player]
	if account then
		for _, f in listeners do
			task.spawn(f, player, account.data)
		end
	end
end

---------------------------------------------------------------- the data store
local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local new = {}
	for k, v in value do
		new[k] = copy(v)
	end
	return new
end
local function isCount(value: any): boolean
	return type(value) == "number" and value >= 0 and value < math.huge
end

-- a copy with everything that is missing filled in; fields and ids it does not know stay. nil = this version cannot read it
local function read(saved: any): Data?
	if saved == nil then
		saved = { version = VERSION }
	end
	if type(saved) ~= "table" or saved.version ~= VERSION then
		return nil
	end
	local new = copy(saved)
	for field, empty in { gems = 0, spunAt = 0, owned = {}, upgrades = {}, equipped = {}, done = {} } :: { [string]: any } do
		if new[field] == nil then
			new[field] = empty
		elseif type(new[field]) ~= type(empty) then
			return nil
		end
	end
	if not isCount(new.gems) or not isCount(new.spunAt) then
		return nil
	end
	for _, kind in KINDS do
		new.owned[kind] = new.owned[kind] or {}
	end
	new.equipped.skin = new.equipped.skin or {}
	new.equipped.off = new.equipped.off or {}
	return new
end

local store: any = nil
local function getStore(): any
	store = store or DataStoreService:GetDataStore(STORE)
	return store
end
-- Studio may use data stores only when it is allowed in the settings of the experience; without it a test works in memory
local function useMemory(problem: any): boolean
	local text = string.lower(tostring(problem))
	if not RunService:IsStudio() or not (string.find(text, "not allowed") or string.find(text, "must publish") or string.find(text, "not enabled")) then
		return false
	end
	warn("[PROFILE] Studio may not use data stores, so everything stays only until the end of this test")
	local saved = {}
	store = {
		GetAsync = function(_, key)
			return saved[key]
		end,
		UpdateAsync = function(_, key, change)
			saved[key] = change(saved[key]) or saved[key]
		end,
	}
	return true
end

-- reads until it works or the player leaves
local function load(player: Player)
	local account = accounts[player]
	if not account or account.loading then
		return
	end
	account.loading = true
	account.data = nil
	tell(player)
	local pause = 1
	while accounts[player] == account and not account.unreadable do
		local ok, result = pcall(function()
			local options = Instance.new("DataStoreGetOptions")
			options.UseCache = false
			return (getStore():GetAsync(`User_{player.UserId}`, options))
		end)
		if ok then
			account.data = read(result)
			if not account.data then
				account.unreadable = true
				warn(`[PROFILE] the profile of {player.UserId} is not from this version of the game, so it stays as it is`)
			end
			break
		elseif not useMemory(result) then
			warn(`[PROFILE] loading {player.UserId} failed, next try in {pause} s: {result}`)
			task.wait(pause)
			pause = math.min(pause * 2, LONGEST_PAUSE)
		end
	end
	account.loading = false
	tell(player)
end

local function forget(done: { string })
	local count = { [true] = 0, [false] = 0 }
	for i = #done, 1, -1 do
		local bought = string.sub(done[i], 1, #PURCHASE) == PURCHASE
		count[bought] += 1
		if count[bought] > (if bought then PURCHASES else REMEMBERED) then
			table.remove(done, i)
		end
	end
end

-- edit gets a copy of what is saved and changes it, or gives back why not. It can run a few times, so it only touches the copy.
local function change(player: Player, edit: (Data) -> Answer, purchase: string?): Answer
	local account = accounts[player]
	if not account or not account.data then
		return "failed"
	elseif account.busy then
		return "busy"
	end
	account.busy = true
	saving += 1
	local id = if purchase then PURCHASE .. purchase else HttpService:GenerateGUID(false)
	local answer: Answer = "failed"
	local result: Data? = nil
	local pause = 1
	for try = 1, TRIES do
		local ok, problem = pcall(function()
			getStore():UpdateAsync(`User_{player.UserId}`, function(saved)
				local new = read(saved)
				result = new
				if not new then
					answer = "failed"
					return nil -- nothing is written
				elseif table.find(new.done, id) then
					answer = "ok" -- an earlier try was saved, only its answer got lost
					return nil
				end
				answer = edit(new)
				if answer ~= "ok" then
					return nil
				end
				table.insert(new.done, id)
				forget(new.done)
				return new, { player.UserId }
			end)
		end)
		if ok then
			break
		end
		answer, result = "failed", nil
		if not useMemory(problem) then
			warn(`[PROFILE] saving {player.UserId} failed (try {try}): {problem}`)
			if try < TRIES then
				task.wait(pause)
				pause = math.min(pause * 2, LONGEST_PAUSE)
			end
		end
	end
	saving -= 1
	account.busy = false
	if accounts[player] == account then
		if result then
			account.data = result
			tell(player)
		else
			task.spawn(load, player) -- it is not known whether it was saved
		end
	end
	return answer
end

---------------------------------------------------------------- changes
local function pay(data: Data, price: number): boolean
	if data.gems < price then
		return false
	end
	data.gems -= price
	return true
end
local function checkPrice(price: number)
	assert(isCount(price) and price % 1 == 0, "a price is a whole number, 0 or more")
end

function Profile.spin(player: Player, gems: number, wait: number): Answer
	checkPrice(gems)
	return change(player, function(data)
		local now = os.time()
		if now - data.spunAt < wait then
			return "early"
		end
		data.spunAt = now
		data.gems += gems
		return "ok"
	end)
end

function Profile.buy(player: Player, kind: string, id: string, price: number): Answer
	checkPrice(price)
	assert(table.find(KINDS, kind), "no such kind")
	return change(player, function(data)
		if data.owned[kind][id] then
			return "owned"
		elseif not pay(data, price) then
			return "poor"
		end
		data.owned[kind][id] = true
		return "ok"
	end)
end

function Profile.upgrade(player: Player, id: string, level: number, price: number): Answer
	checkPrice(price)
	return change(player, function(data)
		if (data.upgrades[id] or 0) ~= level - 1 then
			return "level"
		elseif not pay(data, price) then
			return "poor"
		end
		data.upgrades[id] = level
		return "ok"
	end)
end

function Profile.addSilver(player: Player, gems: number, purchaseId: string): Answer
	checkPrice(gems)
	return change(player, function(data)
		data.gems += gems
		return "ok"
	end, purchaseId)
end

function Profile.useWeapon(player: Player, weapon: string, on: boolean): Answer
	return change(player, function(data)
		data.equipped.off[weapon] = if on then nil else true :: any
		return "ok"
	end)
end

function Profile.equipSkin(player: Player, weapon: string, skin: string?, free: boolean?): Answer
	return change(player, function(data)
		if skin and not free and not data.owned.skin[skin] then
			return "locked"
		end
		data.equipped.skin[weapon] = skin :: any
		return "ok"
	end)
end

function Profile.chooseClass(player: Player, class: string?, free: boolean?): Answer
	return change(player, function(data)
		if class and not free and not data.owned.class[class] then
			return "locked"
		end
		data.equipped.class = class
		return "ok"
	end)
end

---------------------------------------------------------------- players
function Profile.get(player: Player): Data?
	local account = accounts[player]
	return if account then account.data else nil
end

function Profile.onChange(f: (Player, Data?) -> ())
	table.insert(listeners, f)
end

local started = false
function Profile.start()
	if started then
		return
	end
	started = true
	local function join(player: Player)
		if not accounts[player] then
			accounts[player] = { data = nil, unreadable = false, loading = false, busy = false }
			load(player)
		end
	end
	Players.PlayerAdded:Connect(join)
	Players.PlayerRemoving:Connect(function(player)
		accounts[player] = nil -- a change that is being saved still ends
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(join, player)
	end
	game:BindToClose(function()
		local deadline = os.clock() + CLOSING
		while saving > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return Profile
