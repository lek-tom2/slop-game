--!strict
-- ServerScriptService.PartyTeleport (place "Lobby"): sends a party together to its own new server of the game.
-- Roblox does not teleport in Studio, only in the published game.
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local TRIES = 3
local PAUSE, FLOOD_PAUSE = 2, 15 -- seconds before the next try

local PartyTeleport = {}
PartyTeleport.onLost = nil :: ((Player) -> ())? -- this player could not be teleported in the end, though the party has gone

type Trip = { place: number, id: string, size: number, tries: number }
local trips: { [Player]: Trip } = {}

local function go(players: { Player }, trip: Trip): (boolean, string?)
	-- the same id again leads to the same server, so who is late still gets to the party
	local options = Instance.new("TeleportOptions")
	options.ReservedServerId = trip.id
	options:SetTeleportData({ partySize = trip.size })
	local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, trip.place, players, options)
	return ok, if ok then nil else tostring(err)
end

-- waits for the answer of Roblox; false and a text for the players when the party stays
function PartyTeleport.send(players: { Player }, place: number): (boolean, string?)
	if place <= 0 then
		return false, "THE GAME IS NOT CONNECTED YET"
	elseif RunService:IsStudio() then
		return false, "TELEPORT WORKS ONLY ON ROBLOX"
	end
	local id, size = HttpService:GenerateGUID(false), #players
	for try = 1, TRIES do
		local here = {}
		for _, player in players do
			if player.Parent then
				trips[player] = { place = place, id = id, size = size, tries = 1 }
				table.insert(here, player)
			end
		end
		if #here == 0 then
			return true
		end
		local ok, err = go(here, trips[here[1]])
		if ok then
			return true
		end
		warn("[PartyTeleport] try " .. try .. ": " .. tostring(err))
		if try < TRIES then
			task.wait(PAUSE)
		end
	end
	for _, player in players do
		trips[player] = nil
	end
	return false, "TELEPORT FAILED, TRY AGAIN"
end

-- a teleport can still fail after TeleportAsync has worked, for every player on their own
TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult, message: string)
	local trip = trips[player]
	if not trip then
		return
	end
	warn(`[PartyTeleport] {player.UserId}: {result.Name} {message}`)
	local again = result == Enum.TeleportResult.Flooded or result == Enum.TeleportResult.Failure
	while again and trip.tries < TRIES do
		trip.tries += 1
		task.wait(if result == Enum.TeleportResult.Flooded then FLOOD_PAUSE else PAUSE)
		if trips[player] ~= trip or not player.Parent then
			return -- a newer trip, or the player has gone
		end
		if go({ player }, trip) then
			return -- when this one fails too, the event comes again
		end
	end
	trips[player] = nil
	if PartyTeleport.onLost and player.Parent then
		PartyTeleport.onLost(player)
	end
end)

game:GetService("Players").PlayerRemoving:Connect(function(player)
	trips[player] = nil
end)

return PartyTeleport
