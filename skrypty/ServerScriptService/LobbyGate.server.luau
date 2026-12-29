--!strict
-- ServerScriptService.LobbyGate: who joins the game from its page goes to the lobby first (the place "Lobby", folder lobby/ of the
-- repository). Parties from the lobby come to a reserved server and stay. It does nothing in Studio and while LOBBY_PLACE is 0.
local LOBBY_PLACE = 0 -- PlaceId of the lobby
local TRIES, PAUSE = 3, 2

local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")

-- PrivateServerId is empty only on public servers
if LOBBY_PLACE == 0 or game:GetService("RunService"):IsStudio() or game.PrivateServerId ~= "" then
	return
end

local tries: { [Player]: number } = {}
local function toLobby(player: Player)
	while player.Parent and (tries[player] or 0) < TRIES do
		tries[player] = (tries[player] or 0) + 1
		local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, LOBBY_PLACE, { player })
		if ok then
			return
		end
		warn("[LobbyGate] " .. tostring(err))
		task.wait(PAUSE)
	end
	-- without the lobby one can still play here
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
