--!strict
-- ServerScriptService.DamageNumbers: tells a player how much damage they dealt and took, for the numbers that pop up on their
-- screen (StarterPlayerScripts.DamageNumbersView). It only reports. The damage itself is counted in Moby, which calls dealt and
-- taken in the two places that all damage goes through.
-- Damage is collected for SEND_EVERY seconds and goes only to the player it belongs to. The event is unreliable: when a packet
-- is lost, a few numbers do not show up and nothing else happens.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SEND_EVERY = (require(RS:WaitForChild("DamageNumbersConfig")) :: any).SEND_EVERY
local MAX_ENEMIES = 140 -- in one packet: 6 bytes each, and a packet has to stay below 900; more would not fit on a screen anyway

local event = (RS:FindFirstChild("DamageNumbers") or Instance.new("UnreliableRemoteEvent")) :: UnreliableRemoteEvent
event.Name = "DamageNumbers"
event.Parent = RS

type Batch = {
	taken: number, blocked: number, -- what the HP of the player lost and what the shield took instead
	dealt: { [number]: number }, enemies: number, -- dealt[enemy id] = damage, enemies = how many ids
	crits: { [number]: boolean }, -- [enemy id] = one of these hits was a crit
}
local batches: { [Player]: Batch } = {}

local function batchOf(player: Player): Batch
	local batch = batches[player]
	if not batch then
		batch = { taken = 0, blocked = 0, dealt = {}, enemies = 0, crits = {} }
		batches[player] = batch
	end
	return batch
end

local DamageNumbers = {}

-- enemyId = the id under which the players know this enemy (idMoba in Moby)
function DamageNumbers.dealt(player: Player?, enemyId: number, amount: number, crit: boolean?)
	if not player then
		return
	end
	local batch = batchOf(player)
	local before = batch.dealt[enemyId]
	if before then
		batch.dealt[enemyId] = before + amount
	elseif batch.enemies < MAX_ENEMIES then
		batch.enemies += 1
		batch.dealt[enemyId] = amount
	else
		return
	end
	if crit then
		batch.crits[enemyId] = true
	end
end

function DamageNumbers.taken(player: Player, amount: number, blocked: number)
	local batch = batchOf(player)
	batch.taken += amount
	batch.blocked += blocked
end

local untilSend = 0
RunService.Heartbeat:Connect(function(dt)
	untilSend -= dt
	if untilSend > 0 or next(batches) == nil then
		return
	end
	untilSend = SEND_EVERY
	local ready = batches
	batches = {}
	for player, batch in ready do
		if not player.Parent then
			continue -- left the game a moment ago
		end
		local dealt: buffer? = nil
		if batch.enemies > 0 then
			local b, o = buffer.create(batch.enemies * 6), 0
			for id, amount in batch.dealt do
				buffer.writeu16(b, o, id)
				buffer.writef32(b, o + 2, if batch.crits[id] then -amount else amount) -- below zero = a crit
				o += 6
			end
			dealt = b
		end
		event:FireClient(player, batch.taken, dealt, batch.blocked)
	end
end)

return DamageNumbers
