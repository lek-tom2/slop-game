-- Attacks of the golem (SSS.GolemBrain) on a flat map: which one it starts, who is hit by the rings and by the rock, and when.
-- testy/studio.sh GolemBrain > testy.luau, then run it in Studio, in Edit. Nothing in the place changes.
local C = require("GolemConfig")
local Brain = require("GolemBrain")
local DT = 1 / 60
local ok, bad = 0, {}
local function check(name, value, detail)
	if value then
		ok += 1
	else
		table.insert(bad, name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
	end
end
local ATTACK = {}
for number, a in C.ATTACKS do
	ATTACK[a.animation] = number
end

-- plays one attack against players { at = function(t) -> Vector3 (feet) }; returns the hits { player, second, damage, from }
local function play(name, players, id)
	local all = C.ATTACKS
	local number = ATTACK[name]
	local a = all[number]
	C.ATTACKS = { a }
	local hits, time = {}, 0
	local targets = {}
	for i, p in players do
		targets[i] = { gracz = { UserId = 100 + i }, hrp = { Position = Vector3.zero }, move = p }
	end
	local world = {
		ground = function() return 0 end, onMap = function() return true end, gap = function() return nil end,
		hurt = function(target, damage, from, always)
			table.insert(hits, { player = target.gracz.UserId - 100, second = time, damage = damage, from = from, always = always })
		end,
	}
	local d = { x = 0, z = 0, dol = 0, vy = 0, golem = { yaw = 0, rest = 0 } }
	SENT = {}
	for frame = 0, 60 * 12 do
		for _, target in targets do
			target.hrp.Position = target.move(time) + Vector3.new(0, 3, 0)
		end
		local p = targets[1].hrp.Position
		local flat = Vector3.new(p.X - d.x, 0, p.Z - d.z)
		local direction, speed = Brain.step(d, id or 1, targets[1], flat.Magnitude, flat.Unit, DT, targets, world)
		d.x, d.z = d.x + direction.X * speed * DT, d.z + direction.Z * speed * DT
		if d.golem.attack then
			check(name .. " stands", speed == 0 or a.jump ~= nil)
		elseif frame > 0 then
			break
		end
		time += DT
	end
	C.ATTACKS = all
	return hits, d.golem, time
end
local function still(x, z)
	return function() return Vector3.new(x, 0, z) end
end
-- jumps so that he is in the air around every one of these moments
local function jumps(x, z, moments)
	return function(t)
		for _, m in moments do
			local u = (t - m) / 1.257 + 0.5
			if u > 0 and u < 1 then
				return Vector3.new(x, 44 * u * (1 - u), z)
			end
		end
		return Vector3.new(x, 0, z)
	end
end

---------------------------------------------------------------- SHOCKWAVES
local W = C.ATTACKS[ATTACK["SHOCKWAVES"]]
-- the moment a ring reaches a player at x, z when the golem stands at 0, 0 and faces +Z
local function arrives(i, x, z)
	local w = W.waves[i]
	return w.at + C.VIEW_DELAY + (Vector2.new(x + w.side, z - W.forward).Magnitude - C.WAVE_START) / (W.speed * w.faster)
end
local id1 = 1 -- an enemy that looks like Golem 1 (its attacks are not stretched)
while C.look(id1).slower ~= 1 do
	id1 += 1
end
local hits, _, long = play("SHOCKWAVES", { still(0, 40) }, id1)
check("three rings", #hits == 3, #hits)
for i, hit in hits do
	check("ring " .. i .. " in time", math.abs(hit.second - arrives(i, 0, 40)) < 0.04, hit.second - arrives(i, 0, 40))
	check("ring damage", hit.damage == W.damage and hit.always)
end
check("lasts until finish", math.abs(long - W.finish) < 0.05, long)
hits = play("SHOCKWAVES", { jumps(0, 40, { arrives(1, 0, 40), arrives(2, 0, 40), arrives(3, 0, 40) }) }, id1)
check("a jump saves", #hits == 0, #hits)
hits = play("SHOCKWAVES", { jumps(0, 40, { arrives(1, 0, 40) + 0.3 }) }, id1)
check("a jump 0.3 s too late saves too", #hits == 2, #hits)
hits = play("SHOCKWAVES", { jumps(0, 40, { arrives(1, 0, 40) + 0.62 }) }, id1)
check("a very late one does not", #hits == 3, #hits)
hits = play("SHOCKWAVES", { still(0, 40), still(30, 10), still(0, 200) }, id1)
local by = { 0, 0, 0 }
for _, hit in hits do
	by[hit.player] += 1
end
check("every player for himself", by[1] == 3 and by[2] == 3 and by[3] == 0, table.concat(by, " "))
hits = play("SHOCKWAVES", { still(0, W.forward + 0.5) }, id1)
check("under the fists", #hits == 3, #hits)
local id5 = 1
while C.look(id5).slower == 1 do
	id5 += 1
end
hits, _, long = play("SHOCKWAVES", { still(0, 40) }, id5)
check("golem 5: three rings, slower", #hits == 3 and math.abs(long - W.finish * C.look(id5).slower) < 0.05, long)

---------------------------------------------------------------- BOULDER TOSS
local B = C.ATTACKS[ATTACK["BOULDER TOSS"]]
hits = play("BOULDER TOSS", { still(0, 40) }, id1)
check("the rock hits who stands", #hits == 1 and hits[1].damage == B.damage, #hits)
check("when it falls", hits[1] and math.abs(hits[1].second - B.hit - C.VIEW_DELAY) < 0.04)
local first, second = SENT[1], SENT[2]
check("two messages", #SENT == 2, #SENT)
check("the first says who", first and first[4] == 101 and first[5] == nil)
check("the second says where", second and second[2] == first[2] and second[3] == first[3] and (second[5] - Vector3.new(0, 0, 40)).Magnitude < 0.1)
local run = 16.7
hits = play("BOULDER TOSS", { function(t) return Vector3.new(run * t - 30, 0, 40) end }, id1)
check("who runs on is safe", #hits == 0, #hits)
hits = play("BOULDER TOSS", { function(t) return Vector3.new(run * math.max(0, t - B.lock - 0.2), 0, 40) end }, id1)
check("who starts 0.2 s after the circle stops is safe", #hits == 0, #hits)
hits = play("BOULDER TOSS", { function(t) return Vector3.new(run * math.max(0, t - B.lock - 0.7), 0, 40) end }, id1)
check("who starts 0.7 s after it is not", #hits == 1, #hits)
hits = play("BOULDER TOSS", { still(0, 40), still(8, 40), still(20, 40) }, id1)
check("it hurts everyone in the circle", #hits == 2, #hits)

-- STONE SPIKES
local S = C.ATTACKS[ATTACK["STONE SPIKES"]]
local GolemSpikes = require("GolemSpikes")
-- the golem stands at 0, 0 and faces +Z; who stands on a red mark is hit, who stands between them is not
local volley1 = GolemSpikes.lanes(S, S.volleys[1], 0, 0, Vector3.zAxis)
local volley2 = GolemSpikes.lanes(S, S.volleys[2], 0, 0, Vector3.zAxis)
check("three lanes", #volley1 == 3 and #volley1[1].spikes > 8, #volley1[1].spikes)
local function away(lanes, x, z)
	local best = math.huge
	for _, lane in lanes do
		for _, s in lane.spikes do
			best = math.min(best, Vector2.new(s.x - x, s.z - z).Magnitude)
		end
	end
	return best
end
local inFirst, safe = nil, nil
for _, s in volley1[2].spikes do
	if away(volley2, s.x, s.z) > S.radius + 1 and s.z > 25 then
		inFirst = s
	end
end
for x = -20, 20 do
	for z = 30, 48 do
		if away(volley1, x, z) > S.radius + 1 and away(volley2, x, z) > S.radius + 1 then
			safe = { x = x, z = z }
		end
	end
end
check("there is a safe place for both", safe ~= nil)
check("and one that only the first hits", inFirst ~= nil)
-- the first player stands straight ahead, so the golem does not turn; only the others are counted
local function others(list)
	local rest = {}
	for _, hit in play("STONE SPIKES", { still(0, 49), table.unpack(list) }, id1) do
		if hit.player > 1 then
			table.insert(rest, hit)
		end
	end
	return rest
end
hits = others({ still(inFirst.x, inFirst.z), still(safe.x, safe.z) })
check("on the mark once, between the marks never", #hits == 1 and hits[1].player == 2 and hits[1].damage == S.damage, #hits)
check("when the spike comes out", hits[1] and math.abs(hits[1].second - S.volleys[1].at - C.VIEW_DELAY - inFirst.after) < 0.12, hits[1] and hits[1].second)
hits = others({ jumps(inFirst.x, inFirst.z, { S.volleys[1].at + C.VIEW_DELAY + inFirst.after + 0.3 }) })
check("a jump does not save", #hits == 1, #hits)

---------------------------------------------------------------- SPIKE SLAMS
local L = C.ATTACKS[ATTACK["SPIKE SLAMS"]]
hits = play("SPIKE SLAMS", { still(0, 40) }, id1)
check("who stands gets all four", #hits == 4 and hits[1].damage == L.damage, #hits)
for i, hit in hits do
	check("slam " .. i .. " in time", math.abs(hit.second - L.slams[i].at - C.VIEW_DELAY) < 0.04, hit.second)
end
check("a message at the start and before every slam", #SENT == 5 and SENT[2][6] == 1 and SENT[5][6] == 4 and #SENT[2][5] == 1, #SENT)
hits = play("SPIKE SLAMS", { function(t) return Vector3.new(run * t - 40, 0, 40) end }, id1)
check("who keeps running is safe", #hits == 0, #hits)
hits = play("SPIKE SLAMS", { function(t) return Vector3.new(run * math.max(0, t - L.slams[1].at + L.warn - 0.25), 0, 40) end }, id1)
check("who starts 0.25 s after the circle is safe", #hits == 0, #hits)
hits = play("SPIKE SLAMS", { still(0, 40), still(3, 40) }, id1)
check("two close players: each is hurt once by a slam", #hits == 8, #hits)
hits, _, long = play("SPIKE SLAMS", { still(0, 40) }, id5)
check("golem 5: four slams, slower", #hits == 4 and math.abs(hits[4].second - L.slams[4].at * C.look(id5).slower - C.VIEW_DELAY) < 0.04, #hits)

---------------------------------------------------------------- the old two
hits = play("GROUND SLAM", { still(0, 20) }, id1)
check("ground slam", #hits == 1 and hits[1].damage == C.ATTACKS[1].damage, #hits)
hits = play("LEAP SLAM", { still(0, 40) }, id1)
check("leap slam", #hits == 1 and hits[1].damage == C.ATTACKS[2].damage, #hits)

---------------------------------------------------------------- which one
local function count(distance)
	local seen, twice, last = {}, 0, nil
	local d = { x = 0, z = 0, dol = 0, vy = 0, golem = { yaw = 0, rest = 0 } }
	local target = { gracz = { UserId = 1 }, hrp = { Position = Vector3.new(0, 3, distance) } }
	local world = { ground = function() return 0 end, onMap = function() return true end, gap = function() return nil end, hurt = function() end }
	for _ = 1, 300 do
		d.x, d.z, d.golem.rest = 0, 0, 0
		SENT = {}
		repeat
			Brain.step(d, id1, target, distance, Vector3.zAxis, 0.1, { target }, world)
		until not d.golem.attack
		local number = SENT[1][2]
		seen[C.ATTACKS[number].animation] = (seen[C.ATTACKS[number].animation] or 0) + 1
		twice += if number == last then 1 else 0
		last = number
	end
	return seen, twice
end
for distance, expected in { [10] = { "GROUND SLAM", "SHOCKWAVES", "STONE SPIKES", "SPIKE SLAMS" }, [22] = { "GROUND SLAM", "SHOCKWAVES", "BOULDER TOSS", "STONE SPIKES", "SPIKE SLAMS" }, [40] = { "LEAP SLAM", "SHOCKWAVES", "BOULDER TOSS", "STONE SPIKES", "SPIKE SLAMS" }, [70] = { "BOULDER TOSS" } } do
	local seen, twice = count(distance)
	local kinds = 0
	for _ in seen do
		kinds += 1
	end
	check("kinds at " .. distance, kinds == #expected, kinds)
	for _, name in expected do
		check(name .. " at " .. distance, (seen[name] or 0) > 30, seen[name])
	end
	check("not twice in a row at " .. distance, twice == 0 or #expected == 1, twice)
end

return ok .. " ok, " .. #bad .. " bad" .. (if #bad > 0 then ": " .. table.concat(bad, "; ") else "")
