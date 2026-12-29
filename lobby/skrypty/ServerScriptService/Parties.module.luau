--!strict
-- ServerScriptService.Parties (place "Lobby"): the rules of the chambers. It knows nothing about the map, the network or teleports,
-- so lobby/testy/Parties.test.luau can check it without Roblox.
-- The first player in a chamber is its host and chooses how many players go. The chamber leaves when all of them are there, when the
-- time is up (with those who came) or when the host presses START.
-- The host also chooses who may join: "Public" = everybody, "Friends" = friends of the host, "Private" = nobody more. A private chamber
-- has as many places as players inside, so it leaves at once.
export type Access = "Public" | "Friends" | "Private"
export type Chamber = {
	id: number,
	members: { any }, -- the first one is the host
	access: Access,
	size: number?, -- nil = the host has not chosen yet
	deadline: number?, -- the chamber leaves then, or gives up when nobody has chosen
	leaving: boolean,
}
type Config = { MAX_PLAYERS: number, CHOOSE_SECONDS: number, WAIT_SECONDS: number, FULL_SECONDS: number }
type Hooks = {
	changed: (Chamber) -> (), -- something to show has changed
	out: (any, Chamber, string?) -> (), -- this player is not in the chamber any more, with the reason when it was not their choice
	depart: (Chamber, { any }) -> (), -- teleport them; then call finish or fail
}

local ACCESS: { [any]: boolean } = { Public = true, Friends = true, Private = true }

local Parties = {}
Parties.__index = Parties

function Parties.new(count: number, config: Config, now: () -> number, hooks: Hooks)
	local self = setmetatable({ chambers = {} :: { Chamber }, of = {} :: { [any]: Chamber }, config = config, now = now, hooks = hooks }, Parties)
	for id = 1, count do
		self.chambers[id] = { id = id, members = {}, access = "Public" :: Access, size = nil, deadline = nil, leaving = false }
	end
	return self
end
export type Parties = typeof(Parties.new(...))

function Parties.isFull(self: Parties, chamber: Chamber): boolean
	return #chamber.members >= (chamber.size or self.config.MAX_PLAYERS)
end

-- after every change of who is inside or of the size
local function setTimer(self: Parties, chamber: Chamber, wait_: number)
	local size = chamber.size
	if size then
		chamber.deadline = self.now() + if #chamber.members >= size then self.config.FULL_SECONDS else wait_
	end
end

-- after the choice "Private" and when somebody leaves a private chamber
local function closeDoor(self: Parties, chamber: Chamber)
	chamber.size = #chamber.members
	setTimer(self, chamber, 0)
end

-- the host has to choose everything again
local function askHost(self: Parties, chamber: Chamber)
	chamber.size, chamber.deadline = nil, self.now() + self.config.CHOOSE_SECONDS
end

-- friend = the player is a friend of the host
function Parties.enter(self: Parties, player: any, id: number, friend: boolean?): boolean
	local chamber = self.chambers[id]
	if not chamber or self.of[player] or chamber.leaving or self:isFull(chamber) then
		return false
	end
	if chamber.access == "Friends" and not friend then
		return false -- an empty chamber is always public
	end
	table.insert(chamber.members, player)
	self.of[player] = chamber
	if #chamber.members == 1 then
		chamber.deadline = self.now() + self.config.CHOOSE_SECONDS
	elseif chamber.size and self:isFull(chamber) then
		setTimer(self, chamber, 0)
	end
	self.hooks.changed(chamber)
	return true
end

-- the size comes from a client, so it can be anything
function Parties.choose(self: Parties, player: any, size: any): boolean
	local chamber = self.of[player]
	if not chamber or chamber.leaving or chamber.members[1] ~= player or chamber.access == "Private" then
		return false
	end
	if type(size) ~= "number" or size % 1 ~= 0 or size < #chamber.members or size > self.config.MAX_PLAYERS or size == chamber.size then
		return false -- nan and inf fail here too
	end
	chamber.size = size
	setTimer(self, chamber, self.config.WAIT_SECONDS)
	self.hooks.changed(chamber)
	return true
end

-- who may join; it comes from a client too. Those who are inside stay here; SSS.Lobby lets the strangers among them out
function Parties.setAccess(self: Parties, player: any, access: any): boolean
	local chamber = self.of[player]
	if not chamber or chamber.leaving or chamber.members[1] ~= player or not ACCESS[access] or access == chamber.access then
		return false
	end
	local wasPrivate = chamber.access == "Private"
	chamber.access = access
	if access == "Private" then
		closeDoor(self, chamber)
	elseif wasPrivate then
		askHost(self, chamber)
	end
	self.hooks.changed(chamber)
	return true
end

-- START: do not wait for more players. Without a chosen size those who are inside go
function Parties.startNow(self: Parties, player: any): boolean
	local chamber = self.of[player]
	if not chamber or chamber.leaving or chamber.members[1] ~= player then
		return false
	end
	chamber.size = chamber.size or #chamber.members
	chamber.deadline = math.min(chamber.deadline or math.huge, self.now() + self.config.FULL_SECONDS)
	self.hooks.changed(chamber)
	return true
end

local function clear(chamber: Chamber)
	chamber.access, chamber.size, chamber.deadline, chamber.leaving = "Public", nil, nil, false
end

-- LEAVE, a new character or leaving the server. force = also while the chamber is leaving (the player is gone already)
function Parties.leave(self: Parties, player: any, force: boolean?, reason: string?): boolean
	local chamber = self.of[player]
	if not chamber or chamber.leaving and not force then
		return false
	end
	local wasHost = chamber.members[1] == player
	table.remove(chamber.members, table.find(chamber.members, player) :: number)
	self.of[player] = nil
	if #chamber.members == 0 then
		clear(chamber)
	elseif not chamber.leaving then
		if wasHost and (chamber.access == "Private" or not chamber.size) then
			chamber.access = if chamber.access == "Private" then "Friends" else chamber.access
			askHost(self, chamber) -- the next host has the whole time
		elseif chamber.access == "Private" then
			closeDoor(self, chamber)
		elseif chamber.size then
			setTimer(self, chamber, self.config.WAIT_SECONDS) -- somebody is missing again
		end
	end
	self.hooks.out(player, chamber, reason)
	self.hooks.changed(chamber)
	return true
end

function Parties.empty(self: Parties, chamber: Chamber, reason: string?)
	for _, player in table.clone(chamber.members) do
		self:leave(player, true, reason)
	end
end

-- the teleport has not worked: everybody stays in the chamber and the host chooses again
function Parties.fail(self: Parties, chamber: Chamber)
	if not chamber.leaving then
		return
	end
	local access = chamber.access
	clear(chamber)
	if chamber.members[1] then
		chamber.access = if access == "Private" then "Friends" else access -- strangers still cannot come in
		askHost(self, chamber)
	end
	self.hooks.changed(chamber)
end

-- call it a few times a second
function Parties.step(self: Parties)
	for _, chamber in self.chambers do
		if chamber.leaving or not chamber.deadline or self.now() < chamber.deadline then
			continue
		end
		if chamber.size then
			chamber.leaving, chamber.deadline = true, nil
			self.hooks.changed(chamber)
			self.hooks.depart(chamber, table.clone(chamber.members))
		else
			self:empty(chamber, "TIME IS UP")
		end
	end
end

return Parties
