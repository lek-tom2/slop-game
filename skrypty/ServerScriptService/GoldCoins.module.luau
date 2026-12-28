-- ServerScriptService.GoldCoins: golden coins that jump out of a place and fly to one player. Only a picture, it gives no gold:
-- whoever calls it adds the gold on his own. Works from any place: an enemy, a vase, a chest.
--   GoldCoins.drop(player, position, count)          -- position = where they jump out of, for example the middle of an enemy
--   GoldCoins.drop(player, position, count, ground)  -- ground = height they bounce off, when it is not the ground of the map
-- Only this player sees them (StarterPlayerScripts.GoldCoinsView). Numbers: ReplicatedStorage.GoldCoinsConfig.
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Mapa = require(script.Parent:WaitForChild("Mapa"))

local GoldCoins = {}

local SCALE = 32 -- places are sent in 1/32 of a stud, like crystals
local BYTES = 9 -- of one burst: x, y, z, ground, count
local MOST = 90 -- bursts in one message: an unreliable one has room for about 1000 bytes

-- a lost message is only a few coins that nobody sees, so it does not have to be sent again
local event = RS:FindFirstChild("GoldCoins") or Instance.new("UnreliableRemoteEvent")
event.Name = "GoldCoins"
event.Parent = RS

local waiting = {} -- [player] = { { position, ground, count } }, goes out once a frame
local planned = false

local function short(number)
	return math.clamp(math.round(number * SCALE), -32768, 32767)
end

local function send()
	planned = false
	for player, bursts in waiting do
		if player.Parent then
			local count = math.min(#bursts, MOST)
			local message = buffer.create(count * BYTES)
			for i = 1, count do
				local at, burst = (i - 1) * BYTES, bursts[i]
				buffer.writei16(message, at, short(burst[1].X))
				buffer.writei16(message, at + 2, short(burst[1].Y))
				buffer.writei16(message, at + 4, short(burst[1].Z))
				buffer.writei16(message, at + 6, short(burst[2]))
				buffer.writeu8(message, at + 8, burst[3])
			end
			event:FireClient(player, message)
		end
	end
	table.clear(waiting)
end

function GoldCoins.drop(player, position, count, ground)
	count = math.clamp(math.floor(count), 0, 255)
	if count < 1 then
		return
	end
	local bursts = waiting[player]
	if not bursts then
		bursts = {}
		waiting[player] = bursts
	end
	table.insert(bursts, { position, ground or Mapa.wysokosc(position.X, position.Z), count })
	if not planned then
		planned = true
		RunService.Heartbeat:Once(send)
	end
end

return GoldCoins
