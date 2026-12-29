-- Tests of SSS.MobSpawner with the real numbers of BalanceConfig: a made-up run without a map. testy/studio.sh MobSpawner
local Spawner, WAVES = require("MobSpawner"), require("BalanceConfig").WAVES
local NO_END = table.clone(WAVES) -- the waves as if the timer never ended, for everything but the finale
NO_END.finale = table.clone(WAVES.finale)
NO_END.finale.at = 0
local tests = {}

local KINDS = { -- the same as in Moby.RODZAJE, the last one is switched off
	{ name = "Kulak", weight = 50, cost = 1, from = 0 },
	{ name = "Szkielet", weight = 20, cost = 1.25, from = 60 },
	{ name = "Mumia", weight = 15, cost = 1.5, from = 120 },
	{ name = "Spider", weight = 15, cost = 1.25, from = 150 },
	{ name = "Ghost", weight = 12, cost = 1.5, from = 270 },
	{ name = "Grabber", weight = 10, cost = 2, from = 330 },
	{ name = "Hermit", weight = 8, cost = 2.5, from = 390 },
	{ name = "Wojownik", weight = 0, cost = 2, from = 300 },
}
type Run = { spawned: number, final: number, alive: number, most: number, golems: { number }, looks: { number }, kinds: { [string]: number }, log: { { at: number, kind: string } }, state: any }

-- from..to seconds; o.kill = seconds an enemy lives (nil = nobody dies), o.jump = { at, seconds }
local function play(from: number, to: number, o: any): Run
	o = o or {}
	local r: Run = { spawned = 0, final = 0, alive = o.alive or 0, most = 0, golems = {}, looks = {}, kinds = {}, log = {}, state = o.state or Spawner.new() }
	local deaths = {}
	local time, dt, first = from, 1 / 30, 1
	while time < to do
		if o.jump and time >= o.jump[1] then
			time += o.jump[2]
			o.jump = nil
		end
		while deaths[first] and deaths[first] <= time do
			first += 1
			r.alive -= 1
			r.final = math.max(r.final - 1, 0) -- the tests of the finale begin when it begins
		end
		local kinds = {}
		for _, kind in KINDS do
			if time >= kind.from and kind.weight > 0 then
				table.insert(kinds, kind)
			end
		end
		Spawner.step(r.state, o.waves or NO_END, {
			time = time, alive = r.alive, finalAlive = r.final, limit = o.limit or 250, players = o.players or 1, difficulty = o.difficulty or 0, kinds = kinds,
			spawn = function(kind)
				if o.noRoom then
					return false
				end
				r.spawned += 1
				r.alive += 1
				r.final += if kind == WAVES.finale.kind then 1 else 0
				r.most = math.max(r.most, r.alive)
				r.kinds[kind] = (r.kinds[kind] or 0) + 1
				table.insert(r.log, { at = time, kind = kind })
				if o.kill then
					table.insert(deaths, time + o.kill)
				end
				return true
			end,
			looks = 2,
			golems = o.golems or 1,
			golem = function(look)
				table.insert(r.golems, time)
				table.insert(r.looks, look)
				if o.golemRoom then
					return time >= o.golemRoom
				end
				return not (o.golemFails and #r.golems == o.golemFails)
			end,
		}, dt)
		time += dt
	end
	return r
end
local function between(value: number, low: number, high: number, what: string?)
	assert(value >= low and value <= high, `{what or "value"} is {value}, not {low} to {high}`)
end
local function count(r: Run, from: number, to: number, kind: string?): number
	local n = 0
	for _, e in r.log do
		if e.at >= from and e.at < to and (not kind or e.kind == kind) then
			n += 1
		end
	end
	return n
end

function tests.the_first_minute_is_calm()
	local r = play(0, 60, { kill = 3 })
	between(r.spawned, 60, 80, "spawned in a minute")
	assert(r.kinds.Kulak == r.spawned, "only slimes in the first minute")
	between(play(0, 10, { kill = 3 }).spawned, 8, 12, "spawned in 10 s")
end

function tests.nobody_killed_means_no_flood()
	local r = play(0, 230)
	between(play(0, 60).alive, 20, 40, "alive after a minute")
	between(r.alive, 75, 130, "alive before the first swarm")
	local all = play(0, 600)
	assert(all.most <= 250)
end

function tests.who_kills_gets_more()
	assert(play(0, 230, { kill = 4 }).spawned > 2 * play(0, 230).spawned)
end

function tests.a_new_kind_comes_alone_for_a_while()
	local r = play(0, 238, { kill = 4 })
	assert(count(r, 62, 90) == count(r, 62, 90, "Szkielet") and count(r, 62, 90) > 10)
	assert(count(r, 122, 150) == count(r, 122, 150, "Mumia"))
	assert(count(r, 152, 178) == count(r, 152, 178, "Spider"))
	for _, kind in { "Kulak", "Szkielet", "Mumia", "Spider" } do
		assert(count(r, 182, 238, kind) > 5, kind)
	end
	r = play(0, 470, { kill = 4 })
	for _, kind in { "Ghost", "Grabber", "Hermit" } do
		assert(count(r, 452, 470, kind) > 3, kind)
	end
	assert(not r.kinds.Wojownik)
end

function tests.swarms_have_one_kind_and_end()
	local r = play(0, 600, { kill = 4 })
	for _, swarm in WAVES.swarms do
		local n = count(r, swarm.at + 1, swarm.at + 30)
		between(n, 140, 175, "swarm")
		between(count(r, swarm.at + 1, swarm.at + 30, swarm.kind), n - 1, n)
		between(count(r, swarm.at + 32, swarm.at + 62), 40, 160, "after the swarm")
	end
end

function tests.golems_come_on_time_and_slow_the_others()
	local r = play(0, 1300, { kill = 4 })
	assert(#r.golems == 4, #r.golems)
	for i, at in { 180, 480, 780, 1080 } do
		between(r.golems[i], at, at + 0.1, "golem")
	end
	assert(count(r, 182, 200) < 0.45 * count(r, 202, 220))
end

function tests.golems_take_turns()
	local firsts = { 0, 0 }
	for _ = 1, 60 do
		local last = nil
		for i = 1, 6 do
			local look = Spawner.nextLook(last, 2)
			assert(look == 1 or look == 2)
			assert(look ~= last, "the same golem twice in a row")
			if i == 1 then
				firsts[look] += 1
			end
			last = look
		end
	end
	assert(firsts[1] > 0 and firsts[2] > 0, "the first one is random")
	for _ = 1, 4 do
		local r = play(0, 1100, { kill = 4 })
		assert(#r.looks == 4 and r.looks[1] ~= r.looks[2] and r.looks[2] ~= r.looks[3] and r.looks[3] ~= r.looks[4])
	end
	-- more of them at once look the same, the next wave is the other kind
	local many = play(0, 700, { kill = 4, golems = 3 }).looks
	assert(#many == 6 and many[1] == many[2] and many[2] == many[3] and many[3] ~= many[4] and many[4] == many[5] and many[5] == many[6])
	-- one that found no room does not count
	local r = play(0, 1100, { kill = 4, golemFails = 2 })
	assert(#r.golems == 5 and r.looks[3] == r.looks[2] and r.looks[3] ~= r.looks[1], "tried again with the same look")
	assert(Spawner.nextLook(1, 1) == 1 and Spawner.nextLook(3, 2) <= 2)
	for _ = 1, 50 do
		assert(Spawner.nextLook(2, 3) ~= 2)
	end
end

function tests.golems_without_room_come_later()
	local waves = table.clone(WAVES)
	waves.golems = { 180, 0 }
	local r = play(170, 260, { kill = 4, golems = 5, golemRoom = 220, waves = waves })
	local came = 0
	for i, at in r.golems do
		came += if at >= 220 then 1 else 0
		assert(r.looks[i] == r.looks[1])
	end
	assert(came == 5 and r.state.due.left == 0, came .. " came")
	-- no room for the whole time: only the next ones wait then, not both
	r = play(0, 485, { kill = 4, golems = 3, golemRoom = 1e9 })
	assert(r.state.due.left == 3)
end

function tests.plus_five_minutes_does_not_bring_what_was_skipped()
	local r = play(100, 200, { kill = 4, jump = { 110, 300 } }) -- the clock goes from 110 to 410
	assert(#r.golems == 0)
	r = play(0, 700, { kill = 4, jump = { 185, 300 } }) -- from one golem straight into the time of the next one
	between(#r.golems, 1, 2)
	r = play(0, 250, { jump = { 10, 200 } })
	between(count(r, 210, 214), 0, 15, "right after the jump")
end

function tests.difficulty_and_players_multiply()
	local one = play(0, 170, { kill = 4 }).spawned
	between(play(0, 170, { kill = 4, difficulty = 1 }).spawned / one, 1.9, 2.1, "100% difficulty")
	between(play(0, 170, { kill = 4, difficulty = 0.3 }).spawned / one, 1.24, 1.36, "30% difficulty")
	between(play(0, 170, { kill = 4, players = 3 }).spawned / one, 1.9, 2.1, "three players")
end

function tests.more_players_make_it_harder_and_one_plays_as_before()
	assert(Spawner.toughness(WAVES, 1, false) == 1 and Spawner.toughness(WAVES, 1, true) == 1 and Spawner.toughness(WAVES, 0, true) == 1)
	assert(Spawner.limit(WAVES, 250, 0, 1) == 250 and Spawner.limit(WAVES, 250, 0.2, 1) == 300)
	between(Spawner.limit(WAVES, 250, 0, 2), 375, 375, "two players")
	assert(Spawner.limit(WAVES, 250, 0, 4) == WAVES.mostWithDifficulty and Spawner.limit(WAVES, 500, 0, 4) == 500)
	local before = 1
	for players = 2, 4 do
		-- all HP that comes, for one player
		local each = Spawner.times(WAVES, 0, players) * Spawner.toughness(WAVES, players, false) / players
		assert(each > before, `{players} players have it easier than {players - 1}`)
		assert(Spawner.toughness(WAVES, players, true) >= players, "a golem is too easy")
		before = each
	end
end

function tests.difficulty_scrolls_add_up_but_work_weaker_with_more_players()
	assert(Spawner.difficulty(WAVES, 0.1, 1) == 0.1, "one player")
	between(Spawner.difficulty(WAVES, 0.1, 2), 0.0499, 0.0501, "one of two has 10%")
	for players = 1, 4 do
		between(Spawner.difficulty(WAVES, 0.1 * players, players), 0.0999, 0.1001, "everybody has 10%")
	end
	assert(Spawner.difficulty(WAVES, 1, 5) == Spawner.difficulty(WAVES, 1, 4) and Spawner.difficulty(WAVES, 0, 0) == 0)
end

function tests.the_limit_holds_and_saves_nothing_up()
	local r = play(0, 400, { limit = 20 })
	assert(r.most == 20 and r.state.points <= 0)
	local more = play(400, 402.1, { state = r.state, limit = 250 })
	between(more.spawned, 0, 16, "after the limit was lifted")
end

function tests.no_room_and_strange_numbers_do_not_hang()
	assert(play(0, 100, { noRoom = true }).spawned == 0)
	local waves = table.clone(WAVES)
	waves.rate, waves.pause, waves.rateGrowth = 500, 0.05, 100
	assert(play(0, 30, { waves = waves }).most == 250)
	waves.rate = 0
	assert(play(0, 30, { waves = waves }).spawned == 0)
	waves.golems, waves.swarms = { 0, 0 }, { { at = 0, kind = "Kulak" } }
	assert(#play(0, 700, { waves = waves, kill = 4 }).golems == 0)
	waves.swarms = { { at = 10, kind = "Nobody" } }
	play(0, 60, { waves = waves })
	Spawner.step(Spawner.new(), WAVES, { time = 5, alive = 0, finalAlive = 0, limit = 250, players = 1, difficulty = 0, kinds = {}, spawn = error, looks = 2, golems = 1, golem = error } :: any, 1)
end

function tests.after_the_timer_only_strong_ghosts_come()
	local at, kind = WAVES.finale.at, WAVES.finale.kind
	assert(at == 600, "Tomek: 10 minutes")
	local r = play(500, 1300, { kill = 4, waves = WAVES })
	assert(count(r, 500, at) > 100 and count(r, 500, at, kind) == 0, "too early")
	assert(count(r, at + 0.1, 1300) == count(r, at + 0.1, 1300, kind), "somebody else came")
	assert(#r.golems == 0, "golems of 13:00 and 18:00 do not come")
	between(count(r, at, at + 60), 150, 260, "first minute")
	assert(count(r, at + 240, at + 300) > 2 * count(r, at, at + 60), "more and more")
	-- 250 others are still alive: the ghosts come anyway, but only `most` of them
	r = play(at, at + 200, { waves = WAVES, alive = 250 })
	assert(r.final == WAVES.finale.most and r.alive == 250 + WAVES.finale.most, r.final .. " ghosts")
	-- a golem that found no room before does not come any more
	r = play(470, 650, { kill = 4, waves = WAVES, golems = 3, golemRoom = 601 })
	assert(r.golems[#r.golems] < 600)
	r = play(0, 1300, { kill = 4, waves = WAVES, noRoom = true })
	assert(r.spawned == 0)
	assert(play(0, 700, { kill = 4 }).kinds[kind] == nil, "0 = never")
end

function tests.the_ghosts_grow()
	local at = WAVES.finale.at
	assert(Spawner.finale(WAVES, at - 1) == nil and Spawner.finale(WAVES, at) == 0 and Spawner.finale(NO_END, 5000) == nil)
	for _, what in { "health", "damage", "speed" } do
		assert(Spawner.growth(WAVES, 0, what) == 1 and Spawner.growth(WAVES, at, what) == 1)
		assert(Spawner.growth(WAVES, at + 120, what) > Spawner.growth(WAVES, at + 60, what))
	end
	between(Spawner.growth(WAVES, at + 60, "health"), 1.299, 1.301)
	assert(Spawner.growth(WAVES, at + 6000, "speed") == WAVES.finale.speedMost)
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
