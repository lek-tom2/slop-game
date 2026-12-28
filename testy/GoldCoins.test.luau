-- Tests of the golden coins: the movement (RS.CoinFountain), what the server sends (SSS.GoldCoins) and the limits.
-- How to run them: testy/studio.sh GoldCoins
MODULES.Mapa = function()
	return { wysokosc = function() return 2 end }
end
local C = require("GoldCoinsConfig")
local CoinFountain = require("CoinFountain")
local made, spare = 0, {}
local function take()
	made += #spare == 0 and 1 or 0
	return table.remove(spare) or { Size = Vector3.new(1, 1, 1) }
end
local function give(coin)
	table.insert(spare, coin)
end
local function new(most)
	made, spare = 0, {}
	return CoinFountain.new(take, give, most or C.MAX)
end
local PLAYER = Vector3.new(0, 3, 0)

local tests = {}

function tests.every_coin_reaches_the_player_in_time()
	local fountain = new()
	fountain:burst(Vector3.new(12, 4, 5), 0, 6)
	local arrived, first, last, time = 0, nil, nil, 0
	for _ = 1, 200 do
		time += 1 / 60
		local parts, frames = {}, {}
		local n = fountain:step(1 / 60, PLAYER, parts, frames)
		assert(#parts == #frames and #parts == fountain:count())
		if n > 0 then
			first, last = first or time, time
		end
		arrived += n
	end
	assert(arrived == 6 and fountain:count() == 0 and #spare == 6, "lost coins")
	assert(first > 0.9 and last < 1.5, "wrong time: " .. first .. " " .. last)
end

function tests.coins_never_go_under_the_ground_and_do_not_jerk()
	for try = 1, 30 do
		local fountain = new()
		local ground = try - 10
		fountain:burst(Vector3.new(5, ground + try % 7, 0), ground, 5)
		local before = {}
		for _ = 1, 150 do
			local parts, frames = {}, {}
			fountain:step(1 / 120, Vector3.new(0, ground + 3, 0), parts, frames)
			for i, part in parts do
				local p = frames[i].Position
				assert(p.Y >= ground + C.RADIUS - 0.01, "under the ground")
				assert(not before[part] or (p - before[part]).Magnitude < 1.2, "a jerk")
				before[part] = p
			end
		end
	end
end

function tests.coins_follow_a_running_player()
	local fountain = new()
	fountain:burst(Vector3.new(10, 3, 0), 0, 4)
	local time, nearest = 0, 99
	for _ = 1, 200 do
		time += 1 / 60
		local target, parts, frames = Vector3.new(-60 * time, 3, 0), {}, {}
		fountain:step(1 / 60, target, parts, frames)
		for _, frame in frames do
			nearest = math.min(nearest, (frame.Position - target).Magnitude)
		end
	end
	assert(fountain:count() == 0 and nearest < 12, "they ended " .. nearest .. " studs from him")
end

function tests.nothing_moves_in_a_pause()
	local fountain = new()
	fountain:burst(Vector3.new(10, 3, 0), 0, 3)
	local parts, frames, again = {}, {}, {}
	fountain:step(0.2, PLAYER, parts, frames)
	for _ = 1, 100 do
		again = {}
		fountain:step(0, PLAYER, {}, again)
	end
	for i, frame in frames do
		assert((frame.Position - again[i].Position).Magnitude < 1e-6)
	end
end

function tests.never_more_than_the_limit_and_parts_are_used_again()
	local fountain, most = new(60), 0
	for i = 1, 1200 do -- 20 seconds, 30 kills in each
		if i % 2 == 0 then
			fountain:burst(Vector3.new(i % 20, 3, 5), 0, 6)
		end
		fountain:step(1 / 60, PLAYER, {}, {})
		most = math.max(most, fountain:count())
	end
	assert(most <= 60 and most > 40 and made <= 60, "at once " .. most .. ", made " .. made)
end

function tests.a_dead_player_gets_nothing()
	local fountain = new()
	fountain:burst(Vector3.new(10, 3, 0), 0, 5)
	local arrived = 0
	for _ = 1, 120 do
		arrived += fountain:step(1 / 60, nil, {}, {})
	end
	assert(arrived == 0 and fountain:count() == 0 and #spare == 5)
end

function tests.the_server_sends_everything_once_a_frame()
	local sent, planned = {}, {}
	SERVICES.RunService = { Heartbeat = { Once = function(_, callback) table.insert(planned, callback) end } }
	find.GoldCoins = { FireClient = function(_, player, message) table.insert(sent, { player, message }) end }
	loaded.GoldCoins = nil
	local GoldCoins = require("GoldCoins")
	local here, gone = { Parent = true }, {}
	GoldCoins.drop(here, Vector3.new(-100.5, 7, 900), 4)
	GoldCoins.drop(here, Vector3.new(1, 2, 3), 300, -6)
	GoldCoins.drop(here, Vector3.new(1, 2, 3), 0)
	GoldCoins.drop(gone, Vector3.new(1, 2, 3), 5)
	assert(#planned == 1 and #sent == 0)
	planned[1]()
	assert(#sent == 1 and sent[1][1] == here and buffer.len(sent[1][2]) == 18, "wrong message")
	local m = sent[1][2]
	assert(buffer.readi16(m, 0) == -3216 and buffer.readi16(m, 4) == 28800 and buffer.readi16(m, 6) == 64 and buffer.readu8(m, 8) == 4)
	assert(buffer.readi16(m, 15) == -192 and buffer.readu8(m, 17) == 255)
	for _ = 1, 500 do
		GoldCoins.drop(here, Vector3.new(1, 2, 3), 5)
	end
	assert(#planned == 2)
	planned[2]()
	assert(#sent == 2 and buffer.len(sent[2][2]) <= 900, "too big for an unreliable message")
end

local names, failed, report = {}, 0, {}
for name in tests do
	table.insert(names, name)
end
table.sort(names)
for _, name in names do
	local ok, message = pcall(tests[name])
	table.insert(report, (if ok then "ok    " else "FAIL  ") .. name .. (if ok then "" else ": " .. tostring(message)))
	failed += if ok then 0 else 1
end
table.insert(report, (#names - failed) .. " of " .. #names .. " tests passed")
return table.concat(report, "\n")
