-- The fight of the Bone King (SSS.BoneKingBrain and SSS.BoneKing) on a flat map: how far he crawls, who is hurt by the cut and the
-- slam and when, when he calls skeletons. testy/studio.sh BoneKing > testy.luau, then run it in Studio, in Edit.
local Config = require("BoneKingConfig")
local C = Config.FIGHT
local Motion = require("BoneKingMotion")
local Brain = require("BoneKingBrain")
local DT = 1 / 60
local ok, bad = 0, {}
local function check(name, value, detail)
	if value then
		ok += 1
	else
		table.insert(bad, name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
	end
end
local ALL = C.ATTACKS
local ATTACK = {}
for _, a in ALL do
	ATTACK[a.name] = a
end
local SLASH, SLAM, SUMMON = ATTACK["SWORD SLASH"], ATTACK["HAND SLAM"], ATTACK["SUMMON SKELETONS"]
local SPIN = ATTACK["SWORD SPIN"]
local WAVE, DIVE = ATTACK["BONE WAVE"], ATTACK["UNDERGROUND ATTACK"]
local KIND = { predkosc = C.SPEED, rozmiar = C.BODY, skala = 1 }

-- players = { function(t) -> feet }; attacks = which ones he has; stops after `seconds` or after the first attack
local function play(attacks, players, seconds, more)
	more = more or {}
	C.ATTACKS = attacks
	local hits, called, time, targets = {}, {}, 0, {}
	for i, move in players do
		targets[i] = { gracz = i, hrp = { Position = Vector3.zero }, move = move }
	end
	local world = {
		ground = more.ground or function() return 0 end,
		hurt = function(target, damage, from, always)
			table.insert(hits, { player = target.gracz, second = time, damage = damage, always = always, from = from })
		end,
		summon = function(kind, x, z)
			if more.full then return nil end
			local one = { kind = kind, x = x, z = z, alive = true, second = time }
			table.insert(called, one)
			return one
		end,
		alive = function(one) return one.alive end,
		exit = more.exit or function(_, x, z) return Vector3.new(x, 0, z) end,
	}
	local d = { x = 0, z = 0, dol = 0, vy = 0, wait = more.wait }
	if not more.rest then
		d.king = { yaw = 0, rest = 0, calm = 0, spin = 0, behind = 0, minions = {}, clip = "", time = 0, rate = 1 }
	end
	local r = more.kind or KIND
	SENT = {}
	local places, started = {}, nil
	for frame = 0, seconds * 60 do
		for _, target in targets do
			target.hrp.Position = target.move(time) + Vector3.new(0, 3, 0)
		end
		local p = targets[1].hrp.Position
		local flat = Vector3.new(p.X - d.x, 0, p.Z - d.z)
		local direction, speed = Brain.step(d, r, 7, targets[1], flat.Magnitude, if flat.Magnitude > 0 then flat.Unit else Vector3.zero, DT, targets, world)
		d.x, d.z = d.x + direction.X * speed * DT, d.z + direction.Z * speed * DT
		table.insert(places, Vector3.new(d.x, 0, d.z))
		if d.king.attack then
			check("stands in an attack", speed == 0 or d.king.under)
			started = started or time
		elseif started and not more.on then
			break
		end
		time += DT
		if more.after then
			more.after(d, called, time)
		end
	end
	C.ATTACKS = ALL
	return hits, d, time, called, places, started
end
local function still(x, z, y)
	return function() return Vector3.new(x, y or 0, z) end
end

---------------------------------------------------------------- the crawl
local _, d, _, _, places = play({}, { still(0, 500) }, 14)
check("crawls as far as in the animation", math.abs(d.z - C.SPEED * 14) < 1.5, d.z)
check("ten grips", math.abs(Motion.crawled(14) * Config.SCALE - d.z) < 0.6, d.z - Motion.crawled(14) * Config.SCALE)
check("one message for the whole way", #SENT == 1 and SENT[1][2] == "Crawl" and math.abs(SENT[1][4] - C.SPEED * Config.CRAWL_CYCLE / (Config.CRAWL_STRIDE * Config.SCALE)) < 0.001, #SENT)
check("he goes in pulls", (places[20] - places[10]).Magnitude < 0.01 and (places[60] - places[50]).Magnitude > 3)
_, d = play({}, { still(0, 500) }, 14, { kind = { predkosc = C.SPEED * 2, rozmiar = C.BODY, skala = 1 } })
check("twice the speed", math.abs(d.z - C.SPEED * 28) < 3, d.z)
_, d = play({}, { still(0, 30) }, 14)
check("stops next to the player", math.abs(d.z - (30 - C.BODY / 2 - 1.2)) < 0.6 and SENT[#SENT][2] == "Idle" and #SENT == 2, d.z)
_, d = play({}, { still(0, 500) }, 3, { kind = { predkosc = 0, rozmiar = C.BODY, skala = 1 } })
check("speed 0 stands", d.z == 0 and SENT[1][2] == "Idle")

---------------------------------------------------------------- the cut
local hits, _, long = play({ SLASH }, { still(0, 20) }, 8)
check("the cut hits once", #hits == 1 and hits[1].damage == SLASH.damage and hits[1].always, #hits)
check("in the moment the player sees it", hits[1] and math.abs(hits[1].second - SLASH.hit - C.VIEW_DELAY) < 0.04, hits[1] and hits[1].second)
check("lasts until finish", math.abs(long - SLASH.finish) < 0.05, long)
local function who(list)
	local by = {}
	for _, hit in list do
		by[hit.player] = (by[hit.player] or 0) + 1
	end
	return by
end
local function on(angle, far)
	return still(math.sin(math.rad(angle)) * far, math.cos(math.rad(angle)) * far)
end
local by = who((play({ SLASH }, { still(0, 20), on(60, 30), on(-60, 30), on(70, 30), on(180, 12), on(0, 36) }, 8)))
check("in front and on both sides, not behind and not too far", by[1] and by[2] and by[3] and not by[4] and not by[5] and not by[6])
hits = play({ SLASH }, { still(0, 20, 8) }, 8)
check("a jump does not save from the cut", #hits == 1, #hits)
hits = play({ SLASH }, { function(t) return Vector3.new(0, 0, 20 + 16.7 * math.max(0, t - 0.5)) end }, 8)
check("who runs away in time is safe", #hits == 0, #hits)
hits = play({ SLASH }, { still(0, 20), still(5, 20) }, 8, { ground = function(x) return if x > 3 then 15 else 0 end })
check("nobody on a cliff", #hits == 1, #hits)

---------------------------------------------------------------- the slam
hits = play({ SLAM }, { still(0, 20) }, 8)
check("the slam hits once", #hits == 1 and hits[1].damage == SLAM.damage and math.abs(hits[1].second - SLAM.hit - C.VIEW_DELAY) < 0.04, #hits)
hits = play({ SLAM }, { still(0, 20, 5) }, 8)
check("who is in the air is safe", #hits == 0, #hits)
-- he faces +Z, so his left hand is at x = +7
by = who((play({ SLAM }, { still(0, 20), still(20, 17), still(-10, 17) }, 8)))
check("the circle is under the left hand", by[1] and by[2] and not by[3])
hits = play({ SLAM }, { still(0, 20) }, 8, { kind = { predkosc = C.SPEED, rozmiar = C.BODY * 2, skala = 2 } })
check("a bigger king reaches farther", #hits == 1)
by = who((play({ SLAM }, { still(0, 40), still(14, 60) }, 8, { kind = { predkosc = C.SPEED, rozmiar = C.BODY * 2, skala = 2 } })))
check("twice as far", by[1] and by[2])
hits = play({ SLAM, SLASH }, { still(0, 20) }, 4, { ground = function(_, z) return if z > 5 then 6 else 0 end })
check("no blow into a slope", #hits == 0, #hits)
C.ATTACK_SPEED = 2
hits, _, long = play({ SLAM }, { still(0, 20) }, 8)
check("attack speed", #hits == 1 and math.abs(hits[1].second - SLAM.hit / 2 - C.VIEW_DELAY) < 0.04 and math.abs(long - SLAM.finish / 2) < 0.05 and SENT[1][4] == 2, long)
C.ATTACK_SPEED = 1

---------------------------------------------------------------- the skeletons
local called
hits, d, _, called = play({ SUMMON }, { still(0, 60) }, 8)
check("five skeletons", #called == SUMMON.count and called[1].kind == "Szkielet" and #hits == 0, #called)
for _, one in called do
	check("on the circle", math.abs(Vector2.new(one.x - d.x, one.z - d.z).Magnitude - SUMMON.radius) < 0.1)
end
_, _, _, called = play({ SUMMON }, { still(0, 60) }, 60, { on = true })
check("no more while they live", #called == SUMMON.count, #called)
_, _, _, called = play({ SUMMON }, { still(0, 60) }, 60, { on = true, after = function(_, all)
	for _, one in all do
		one.alive = false
	end
end })
check("again after the pause", #called == 3 * SUMMON.count and called[6].second - called[1].second > SUMMON.pause, #called)
_, _, _, called = play({ SUMMON }, { still(0, 60) }, 5, { full = true })
check("no room is no error", #called == 0)

---------------------------------------------------------------- the spin
local START = SPIN.stay + SPIN.hit + C.VIEW_DELAY -- when the sword begins to turn, for who stands behind him from the beginning
-- the first player is far in front of him, so he keeps looking there
local function spin(others, seconds, more)
	local all = { still(0, 100) }
	for _, one in others do
		table.insert(all, one)
	end
	return play({ SPIN }, all, seconds or 20, more)
end
hits, d, long = spin({ on(180, 20) })
check("somebody behind: he spins, once in every turn", #hits == Config.SPIN.turns and SENT[#SENT][2] == "Spin", #hits)
for i, hit in hits do
	check("hit in the right moment", hit.player == 2 and hit.damage == SPIN.damage and hit.second > START + (i - 1) * Config.SPIN.turn and hit.second < START + i * Config.SPIN.turn + 0.4, hit.second)
end
check("the spin ends", math.abs(long - SPIN.stay - SPIN.finish) < 0.1, long)
check("and does not come again at once", math.abs(d.king.spin - SPIN.pause) < 0.1, d.king.spin)
for _, angle in { -170, -135, -90, -45, 0, 45, 90, 135, 170 } do
	by = who((spin({ on(180, 20), on(angle, 24) })))
	check("three times all around " .. angle, by[3] == Config.SPIN.turns and by[2] == Config.SPIN.turns, by[3])
end
local STANDS = { kind = { predkosc = 0, rozmiar = C.BODY, skala = 1 } }
local started
hits, _, _, _, _, started = spin({ on(180, 31) }, 4)
check("too far behind: no spin", not started and #hits == 0)
_, _, _, _, _, started = spin({ on(80, 15) }, 4, STANDS)
check("at his side: no spin", not started)
_, _, _, _, _, started = spin({ function(t) return if t < SPIN.stay * 0.6 then Vector3.new(0, 0, -20) else Vector3.new(20, 0, 10) end }, 4, STANDS)
check("who only runs past does not start it", not started)
hits = spin({ function(t) return Vector3.new(0, 0, -11 - 16.7 * math.max(0, t - SPIN.stay - 0.35)) end })
check("who runs away 0.35 s after the red circle is safe", #hits == 0, #hits)
hits = spin({ on(180, 20) , still(3, -20, 8) })
check("a jump does not save from the sword", who(hits)[3] == Config.SPIN.turns)
hits = spin({ on(180, 20), still(5, -20) }, 20, { ground = function(x) return if x > 3 then 15 else 0 end })
check("nobody on a cliff is hurt", not who(hits)[3] and who(hits)[2] == Config.SPIN.turns)
-- against the sword and with it, as quickly as a player runs close to him
for _, way in { -1, 1 } do
	hits = spin({ function(t) local a = math.pi + way * t * 16.7 / 14 return Vector3.new(math.sin(a) * 14, 0, math.cos(a) * 14) end, on(180, 20) }, 20)
	check("running around does not hurt more", (who(hits)[2] or 0) >= 2 and who(hits)[2] <= Config.SPIN.turns, who(hits)[2])
end
C.ATTACK_SPEED = 2
hits, _, long = spin({ on(180, 20) })
check("a faster spin", #hits == Config.SPIN.turns and math.abs(long - SPIN.stay - SPIN.finish / 2) < 0.1, long)
C.ATTACK_SPEED = 1
hits = spin({ on(180, 50) }, 20, { kind = { predkosc = C.SPEED, rozmiar = C.BODY * 2, skala = 2 } })
check("a bigger king spins farther", #hits == Config.SPIN.turns, #hits)
play({ SPIN }, { still(0, 100), on(180, 20) }, 60, { on = true, kind = { predkosc = 0, rozmiar = C.BODY, skala = 1 } })
local spins = 0
for _, m in SENT do
	spins += if m[2] == "Spin" then 1 else 0
end
check("with pauses", spins == math.ceil(60 / (SPIN.stay + SPIN.finish + SPIN.pause)), spins)
play(ALL, { still(0, 20) }, 60, { on = true, kind = { predkosc = 0, rozmiar = C.BODY, skala = 1 } })
spins = 0
for _, m in SENT do
	spins += if m[2] == "Spin" then 1 else 0
end
check("nobody behind: never", spins == 0, spins)

---------------------------------------------------------------- the wave
hits, _, long = play({ WAVE }, { still(0, 50) }, 8)
local function passes(far) return WAVE.hit + C.VIEW_DELAY + (far - WAVE.ahead) / WAVE.speed end
check("the wave hits once", #hits == 1 and hits[1].damage == WAVE.damage, #hits)
check("when the spikes are there", hits[1] and math.abs(hits[1].second - passes(50)) < 0.05, hits[1] and hits[1].second - passes(50))
check("the wave ends", math.abs(long - WAVE.finish) < 0.05, long)
by = who((play({ WAVE }, { still(0, 50), still(6, 30), still(-6, 66), still(7.5, 40), still(0, 18), still(0, 70), still(0, -40) }, 8)))
check("only in the strip", by[1] == 1 and by[2] == 1 and by[3] == 1 and not by[4] and not by[5] and not by[6] and not by[7])
hits = play({ WAVE }, { still(0, 50, 6) }, 8)
check("a jump does not save from the wave", #hits == 1, #hits)
hits = play({ WAVE }, { function(t) return Vector3.new(16.7 * math.max(0, t - 0.9), 0, 40) end }, 8)
check("who steps aside 0.6 s after the red strip is safe", #hits == 0, #hits)
for _, way in { -1, 1 } do
	hits = play({ WAVE }, { function(t) return Vector3.new(0, 0, 45 + way * 16.7 * math.max(0, t - 1.4)) end }, 8)
	check("running along the strip: once", #hits == 1, #hits)
end
hits = play({ WAVE }, { still(0, 50) }, 6, { ground = function(_, z) return if z > 30 then 6 else 0 end })
check("no wave into a slope", #hits == 0, #hits)
hits = play({ WAVE }, { still(0, 50), still(5, 50) }, 8, { ground = function(x) return if x > 3 then 15 else 0 end })
check("the wave hurts nobody on a cliff", #hits == 1, #hits)
hits = play({ WAVE }, { still(0, 110) }, 8, { kind = { predkosc = C.SPEED, rozmiar = C.BODY * 2, skala = 2 } })
check("a bigger king sends it farther", #hits == 1 and math.abs(hits[1].second - passes(55)) < 0.05, #hits)
C.ATTACK_SPEED = 2
hits, _, long = play({ WAVE }, { still(0, 50) }, 8)
check("a faster wave", #hits == 1 and math.abs(hits[1].second - (passes(50) - C.VIEW_DELAY) / 2 - C.VIEW_DELAY) < 0.05 and math.abs(long - WAVE.finish / 2) < 0.05, long)
C.ATTACK_SPEED = 1

---------------------------------------------------------------- under the ground
hits, d, long = play({ DIVE }, { still(0, 80) }, 8)
check("he jumps out under the player", #hits == 1 and hits[1].damage == DIVE.damage and math.abs(hits[1].second - DIVE.hit - C.VIEW_DELAY) < 0.04 and math.abs(d.z - 80) < 0.1, `{#hits} at {d.z}`)
check("the dive ends", math.abs(long - DIVE.finish) < 0.05, long)
check("two messages, the second one with the place", #SENT == 2 and SENT[1][5] == nil and SENT[2][2] == "Dive" and SENT[2][3] == SENT[1][3] and SENT[2][5] == Vector3.new(0, 0, 80), #SENT)
local under, fastest, before = {}, 0, nil
play({ DIVE }, { still(0, 80) }, 8, { after = function(e, _, t)
	if e.king.under then
		table.insert(under, t)
	end
	fastest = math.max(fastest, before and math.abs(e.z - before) or 0)
	before = e.z
end })
check("how long he is under", math.abs(under[1] - DIVE.dive) < 0.05 and math.abs(under[#under] - DIVE.rise) < 0.05, `{under[1]} {under[#under]}`)
check("he goes evenly", fastest < 1.5 * 80 / (DIVE.arrive - DIVE.dive) * DT, fastest / DT)
local run = function(from) return function(t) return Vector3.new(0, 0, 60 + 16.7 * math.max(0, t - from)) end end
hits, d = play({ DIVE }, { run(DIVE.lock + 0.25) }, 8)
check("who runs 0.25 s after the red circle is safe", #hits == 0, #hits)
hits, d = play({ DIVE }, { run(0) }, 8)
check("he follows a running player, who escapes by running on", #hits == 0 and math.abs(d.z - 60 - 16.7 * DIVE.lock) < 0.5, d.z)
hits = play({ DIVE }, { run(0), function(t) return Vector3.new(5, 0, 60 + 16.7 * DIVE.lock) end }, 8)
check("everybody in the circle is hurt", #hits == 1 and hits[1].player == 2, #hits)
hits = play({ DIVE }, { still(0, 80, 8) }, 8)
check("a jump does not save from him", #hits == 1, #hits)
hits, d = play({ DIVE }, { still(0, 80) }, 8, { exit = function() return nil end })
check("no free place: another attack", #hits == 0 and SENT[1][2] ~= "Dive")
hits, d = play({ DIVE }, { run(0) }, 8, { exit = function(_, x, z) return if z < 70 then Vector3.new(x, 0, z) else nil end })
check("no free place later: the first one", math.abs(d.z - 60) < 0.5, d.z)
local level
hits, d = play({ DIVE }, { still(0, 80) }, 2.6, { ground = function(_, z) return if z > 40 then 20 else 0 end, after = function(e) level = e.king.under and e.king.level or level end })
check("up to another level", math.abs(level - 20) < 0.5, level)
C.ATTACK_SPEED = 2
hits, d, long = play({ DIVE }, { still(0, 80) }, 8)
check("a faster dive", #hits == 1 and math.abs(d.z - 80) < 0.1 and math.abs(long - DIVE.finish / 2) < 0.05, long)
C.ATTACK_SPEED = 1

---------------------------------------------------------------- which one, and when
local function count(distance)
	local seen, twice, last = {}, 0, nil
	for _ = 1, 1 do
		play(ALL, { still(0, distance) }, 200, { on = true, kind = { predkosc = 0, rozmiar = C.BODY, skala = 1 } })
		for _, m in SENT do
			if m[2] ~= "Idle" then
				seen[m[2]] = (seen[m[2]] or 0) + 1
				twice += if m[2] == last then 1 else 0
				last = m[2]
			end
		end
	end
	return seen, twice
end
local seen, twice = count(20)
check("all three near him", (seen.Slash or 0) > 5 and (seen.Slam or 0) > 5 and seen.Summon == 1, `{seen.Slash} {seen.Slam} {seen.Summon}`)
check("not the same twice in a row", twice == 0, twice)
check("no far attacks near him", not seen.Wave and not seen.Dive)
C.ATTACKS = { SLASH, SLAM, SUMMON, SPIN, WAVE }
local FAR = table.clone(ALL)
ALL = C.ATTACKS
seen = count(60)
check("far away the wave", not seen.Slash and not seen.Slam and seen.Summon == 1 and (seen.Wave or 0) > 5, seen.Wave)
ALL = FAR
seen = count(60)
check("the dive brings him close", (seen.Dive or 0) >= 1 and (seen.Dive or 0) <= 2 and (seen.Slash or 0) > 5, `{seen.Dive} {seen.Slash}`)
C.ATTACKS = ALL
local _, _, _, _, _, first = play(ALL, { still(0, 20) }, 10, { rest = true })
local _, _, _, _, _, second = play(ALL, { still(0, 20) }, 10, { rest = true, wait = 0.8 })
check("the first attack", math.abs(first - C.FIRST_REST) < 0.05, first)
check("the next king later", math.abs(second - first - 0.8) < 0.05, second - first)

---------------------------------------------------------------- far away, frozen, dead
SENT = {}
d = { king = { clip = "Slash", minions = {} } }
Brain.leave(d, KIND, 7)
check("far away he crawls", d.king == nil and SENT[1][2] == "Crawl")
d = { king = { clip = "Crawl" } }
Brain.hold(d, 7)
Brain.hold(d, 7)
check("frozen he stands", #SENT == 2 and SENT[2][2] == "Idle", #SENT)
Brain.died(9)
check("death", SENT[3][1] == 9 and SENT[3][2] == "Death")

---------------------------------------------------------------- the animations fit the numbers
for _, a in ALL do
	check(a.name .. " ends inside its animation", a.finish <= Motion.length(a.clip) and a.lock < a.hit and a.hit < a.finish)
end
for _, t in { DIVE.dive, 2, DIVE.arrive } do
	local pose = Motion.pose("Dive", t)
	for bone, place in pose do
		if bone ~= "gnd" then
			check("under the ground all of him is hidden", (place * (Config.CENTRE[bone] or Config.PIVOT[bone])).Y < 0.5, bone .. " " .. t)
		end
	end
end
check("at `hit` he is out", Motion.pose("Dive", DIVE.hit).body.Position.Y > 0)
local tip = Motion.pose("Wave", WAVE.hit).haR * (Config.PIVOT.haR + CFrame.Angles(0.2, 0.25, 0.04).UpVector * 7.05) * Config.SCALE
check("the wave begins at the sword", math.abs(tip.Z - WAVE.ahead) < 12 and tip.Y < 6, tip)
check("the length of Emerge", Motion.length("Emerge") == C.EMERGE)
check("the spin: whole turns, and stops at `stop`", select(2, Motion.spun(SPIN.hit + 1)) == 1 and Motion.spun(SPIN.hit) == 0 and math.abs(Motion.spun(SPIN.stop) - Config.SPIN.turns * 2 * math.pi) < 1e-6)
for _, t in { 1.2, 1.7, 2.3, 2.9 } do
	-- the tip of the sword: 7.05 units from the wrist
	local pose, o = Motion.pose("Spin", t)
	local rest = Config.PIVOT.haR + CFrame.Angles(0.2, 0.25, 0.04).UpVector * 7.05
	local tip = pose.haR * rest
	local angle = math.atan2(tip.X, tip.Z)
	local off = (angle - Motion.SPIN_TIP - Motion.spun(t) + math.pi) % (2 * math.pi) - math.pi
	local far = Vector2.new(tip.X, tip.Z).Magnitude * Config.SCALE
	check("the sword is where it hurts", math.abs(off) < 0.12 and math.abs(far - SPIN.radius) < 1.5 and tip.Y > 0 and tip.Y < 1.8, `{off} rad, {far} studs, height {tip.Y}`)
	check("the stones stay", pose.gnd == CFrame.new() and o.whirl > 0)
end
local hand = Motion.pose("Slam", SLAM.hit).haL * (Config.CENTRE.haL :: Vector3) * Config.SCALE
check("the circle is where the hand is", math.abs(hand.X + SLAM.side) < 3 and math.abs(hand.Z - SLAM.forward) < 3 and hand.Y < 4, hand)

---------------------------------------------------------------- SSS.BoneKing
local asked = {}
MODULES.Moby = function()
	return { spawnBoss = function(...)
		table.insert(asked, { ... })
		return if #asked < 3 then {} else nil
	end }
end
local BoneKing = require("BoneKing")
local place = Vector3.new(1, 2, 3)
check("spawn gives true", BoneKing.spawn(place, 1, 3) == true and asked[1][1] == "BoneKing" and asked[1][2] == place and asked[1][3] == 0)
check("the second one waits longer", BoneKing.spawn(place, 2, 3) == true and math.abs(asked[2][3] - C.NEXT_KING) < 1e-6)
check("spawn gives false", BoneKing.spawn(place, 3, 3) == false)

return ok .. " ok, " .. #bad .. " bad" .. (if #bad > 0 then ": " .. table.concat(bad, "; ") else "")
