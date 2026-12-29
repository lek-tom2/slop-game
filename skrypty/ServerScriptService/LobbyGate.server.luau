--!strict
-- ServerScriptService.LobbyGate: who joins the game from its page goes to the lobby first (the place "Lobby", folder lobby/ of the
-- repository). Parties from the lobby come to a reserved server and stay. It does nothing in Studio.
local ON = true -- false = everybody starts in the game itself, without the lobby
local LOBBY_PLACE = 0 -- PlaceId of the lobby; 0 = find it: the other place of this game with "lobby" in its name
local TRIES, PAUSE = 3, 2

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")

-- PrivateServerId is empty only on public servers
if not ON or game:GetService("RunService"):IsStudio() or game.PrivateServerId ~= "" then
	return
end

local function findLobby(): number
	local pages = AssetService:GetGamePlacesAsync() :: any
	while true do
		for _, place in pages:GetCurrentPage() do
			if place.PlaceId ~= game.PlaceId and string.find(string.lower(place.Name), "lobby", 1, true) then
				return place.PlaceId
			end
		end
		if pages.IsFinished then
			return 0
		end
		pages:AdvanceToNextPageAsync()
	end
end
local lobby = LOBBY_PLACE
for try = 1, TRIES do
	if lobby ~= 0 then
		break
	end
	local ok, found = pcall(findLobby)
	if ok and found ~= 0 then
		lobby = found
	else
		warn("[LobbyGate] " .. if ok then "this game has no place with \"lobby\" in its name" else tostring(found))
		task.wait(PAUSE)
	end
end
if lobby == 0 then
	return -- without the lobby one can still play here
end

local tries: { [Player]: number } = {}
local function toLobby(player: Player)
	while player.Parent and (tries[player] or 0) < TRIES do
		tries[player] = (tries[player] or 0) + 1
		local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, lobby, { player })
		if ok then
			return
		end
		warn("[LobbyGate] " .. tostring(err))
		task.wait(PAUSE)
	end
end
TeleportService.TeleportInitFailed:Connect(function(player: Player, _, message: string)
	warn("[LobbyGate] " .. message)
	task.wait(PAUSE)
	toLobby(player)
end)
Players.PlayerAdded:Connect(toLobby)
Players.PlayerRemoving:Connect(function(player)
	tries[player] = nil
end)
for _, player in Players:GetPlayers() do
	task.spawn(toLobby, player)
end
