--!strict
-- ServerScriptService.Lobby (place "Lobby"): puts players into the chambers of workspace.Lobby and shows what happens there.
-- The rules are in Parties, the teleport in PartyTeleport, the look comes from lobby/budowanie/LobbyMap.
-- RS.Chamber (RemoteEvent): client -> server "play" (into a free chamber) | "size", n | "access", "Public" | "Friends" | "Private" |
-- "start" | "leave"; server -> client the state for ChamberWindow or nil, text?
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("LobbyConfig")) :: any
local Parties = require(script.Parent:WaitForChild("Parties")) :: any
local PartyTeleport = require(script.Parent:WaitForChild("PartyTeleport")) :: any

type Look = { door: BasePart, inside: BasePart, exit: BasePart, count: TextLabel, status: TextLabel, open: Color3, parts: { BasePart } }
local BUSY, GO = Color3.fromRGB(214, 60, 52), Color3.fromRGB(255, 205, 50)
local ONLY_FRIENDS = "ONLY FRIENDS OF THE HOST CAN JOIN"

local remote = Instance.new("RemoteEvent")
remote.Name = "Chamber"
remote.Parent = RS

local looks: { Look } = {}
do
	local models = workspace:WaitForChild("Lobby"):WaitForChild("Chambers"):GetChildren()
	table.sort(models, function(a, b)
		return (a:GetAttribute("Number") :: number) < (b:GetAttribute("Number") :: number)
	end)
	for i, model in models do
		local door = model:FindFirstChild("Door") :: BasePart
		local sign = (model:FindFirstChild("Sign") :: any).Screen
		local parts = {}
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part:GetAttribute("Glow") then
				table.insert(parts, part)
			end
		end
		looks[i] = {
			door = door, inside = model:FindFirstChild("Inside") :: BasePart, exit = model:FindFirstChild("Exit") :: BasePart,
			count = sign.Count, status = sign.Status, open = door.Color, parts = parts,
		}
	end
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local parties: any
local outAt: { [Player]: number } = {} -- when they came out of a chamber
local toldAt: { [Player]: number } = {} -- when they were told why they cannot go in
local clicks: { [Player]: { from: number, count: number } } = {}

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function put(player: Player, place: CFrame)
	local character, root = player.Character, rootOf(player)
	if character and root then
		character:PivotTo(place)
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

local function paint(chamber: any)
	local look = looks[chamber.id]
	local count, size = #chamber.members, chamber.size or Config.MAX_PLAYERS
	look.count.Text = `{count}/{size}`
	local closed = chamber.leaving or parties:isFull(chamber)
	local color = if closed then BUSY elseif chamber.size then GO else look.open
	for _, part in look.parts do
		part.Color = color
	end
	local left = if chamber.deadline then math.max(math.ceil(chamber.deadline - now()), 0) else 0
	look.status.Text = if chamber.leaving then "GOING..."
		elseif count == 0 then "WALK IN"
		elseif not chamber.size then "CHOOSING..."
		elseif closed then `STARTS IN {left}`
		elseif chamber.access == "Friends" then `FRIENDS {left}`
		else `JOIN! {left}`
end

local function send(chamber: any, note: string?)
	local names, host = {}, chamber.members[1]
	for i, member: Player in chamber.members do
		names[i] = member.DisplayName
	end
	for _, member: Player in chamber.members do
		remote:FireClient(member, {
			chamber = chamber.id, names = names, host = member == host, size = chamber.size, max = Config.MAX_PLAYERS,
			access = chamber.access, deadline = chamber.deadline, leaving = chamber.leaving,
		}, note)
	end
end

local function depart(chamber: any, members: { Player })
	task.spawn(function()
		local ok, problem = PartyTeleport.send(members, Config.GAME_PLACE)
		if not ok then
			parties:fail(chamber)
			send(chamber, problem)
			return
		end
		task.wait(Config.LEAVE_SECONDS)
		for _, member in members do -- those who have gone are not in the chamber any more
			if parties.of[member] == chamber and chamber.leaving then
				parties:leave(member, true, "TELEPORT FAILED, TRY AGAIN")
			end
		end
	end)
end

parties = Parties.new(#looks, Config, now, {
	changed = function(chamber)
		paint(chamber)
		send(chamber)
	end,
	out = function(player: Player, chamber, reason)
		outAt[player] = now()
		if player.Parent then
			put(player, looks[chamber.id].exit.CFrame)
			remote:FireClient(player, nil, reason)
		end
	end,
	depart = depart,
})
PartyTeleport.onLost = function(player: Player)
	parties:leave(player, true, "TELEPORT FAILED, TRY AGAIN")
end

---------------------------------------------------------------- friends of the host
local function ask(player: Player, host: Player): boolean? -- waits for Roblox; nil = no answer
	local ok, friend = pcall(function()
		return (player :: any):IsFriendsWithAsync(host.UserId)
	end)
	return if ok then friend else nil
end
local asked: { [Player]: { host: Player, at: number, friend: boolean? } } = {}
local function isFriend(player: Player, host: Player): boolean? -- does not wait; nil = not known yet
	local known = asked[player]
	if not known or known.host ~= host or now() - known.at > Config.FRIEND_SECONDS then
		local new = { host = host, at = now(), friend = nil :: boolean? }
		asked[player], known = new, new
		task.spawn(function()
			new.friend = ask(player, host)
		end)
	end
	return known.friend
end
-- the host does not want strangers any more, but some may be inside already
local function letStrangersOut(chamber: any)
	local host = chamber.members[1]
	for _, member in table.clone(chamber.members) do
		task.spawn(function()
			if member ~= host and ask(member, host) == false and parties.of[member] == chamber and chamber.members[1] == host and chamber.access ~= "Public" then
				parties:leave(member, false, ONLY_FRIENDS)
			end
		end)
	end
end

local function tell(player: Player, text: string) -- to somebody outside the chambers
	if now() - (toldAt[player] or 0) > Config.TELL_SECONDS then
		toldAt[player] = now()
		remote:FireClient(player, nil, text)
	end
end

local function goIn(player: Player, id: number)
	local chamber = parties.chambers[id]
	local host = chamber.members[1]
	local friend = if host and chamber.access == "Friends" then isFriend(player, host) else nil
	if not parties:enter(player, id, friend) then
		if friend == false then
			tell(player, ONLY_FRIENDS)
		elseif chamber.access == "Private" and not chamber.leaving then
			tell(player, "THIS TELEPORT IS PRIVATE")
		end
		return
	end
	-- four places next to each other, looking at the door; a free one, because somebody may have left
	local inside = looks[id].inside
	local best, bestRoom = inside.CFrame, -1
	for place = 0, Config.MAX_PLAYERS - 1 do
		local spot = inside.CFrame * CFrame.new((place % 2 - 0.5) * 5, 0, (place // 2 - 0.5) * 5)
		local room = math.huge
		for _, other: Player in parties.of[player].members do
			local root = other ~= player and rootOf(other)
			if root then
				room = math.min(room, (root.Position - spot.Position).Magnitude)
			end
		end
		if room > bestRoom + 0.5 then
			best, bestRoom = spot, room
		end
	end
	put(player, best)
end

-- the button PLAY of the top bar
local function play(player: Player)
	if parties.of[player] or not rootOf(player) then
		return
	end
	for id, chamber in parties.chambers do
		if #chamber.members == 0 then
			goIn(player, id)
			return
		end
	end
	tell(player, "ALL TELEPORTS ARE BUSY")
end

-- in front of which door somebody stands
local function doorAt(position: Vector3): number?
	for id, look in looks do
		local p, half = look.door.CFrame:PointToObjectSpace(position), look.door.Size / 2
		if math.abs(p.X) < half.X and math.abs(p.Y) < half.Y + 2 and p.Z > -Config.DOOR_DEPTH and p.Z < Config.DOOR_DEPTH then
			return id
		end
	end
	return nil
end

remote.OnServerEvent:Connect(function(player: Player, what: any, value: any)
	local c = clicks[player]
	if not c or now() - c.from > 1 then
		c = { from = now(), count = 0 }
		clicks[player] = c
	end
	c.count += 1
	if c.count > 8 then
		return
	end
	if what == "play" then
		play(player)
	elseif what == "size" then
		parties:choose(player, value)
	elseif what == "access" then
		if parties:setAccess(player, value) and value ~= "Public" then
			letStrangersOut(parties.of[player])
		end
	elseif what == "start" then
		parties:startNow(player)
	elseif what == "leave" then
		parties:leave(player)
	end
end)

local function joined(player: Player)
	player.CharacterRemoving:Connect(function()
		parties:leave(player) -- the new character stands at the start again
	end)
end
Players.PlayerAdded:Connect(joined)
for _, player in Players:GetPlayers() do
	joined(player)
end
Players.PlayerRemoving:Connect(function(player)
	parties:leave(player, true)
	outAt[player], toldAt[player], clicks[player], asked[player] = nil, nil, nil, nil
end)

for _, chamber in parties.chambers do
	paint(chamber)
end
local painted = 0
while true do
	task.wait(0.1)
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and not parties.of[player] and now() - (outAt[player] or 0) > Config.REENTER_SECONDS then
			local id = doorAt(root.Position)
			if id then
				goIn(player, id)
			end
		end
	end
	parties:step()
	if now() - painted > 0.5 then
		painted = now()
		for _, chamber in parties.chambers do
			if chamber.deadline then
				paint(chamber) -- the seconds
			end
		end
	end
end
