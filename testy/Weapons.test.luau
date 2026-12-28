-- Tests of ServerScriptService.Weapons. How to run them: testy/studio.sh Weapons (it puts the modules in front of this file).
local Weapons = require("Weapons")
local OWNER = "player"
local DT = 1 / 60
local Config = Weapons.Config

-- a slime unless other numbers are given: 5 studs wide, its middle 2.5 studs above the ground
local function enemy(x, z, more)
	local e = { Position = Vector3.new(x, 2.5, z), Size = Vector3.new(5, 5, 5), hp = 1e9, hits = 0, taken = 0, times = {} }
	for key, value in more or {} do
		e[key] = value
	end
	return e
end

-- enemy at an angle (degrees, 0 = +X, 90 = +Z) and a distance from the player
local function around(degrees, distance, more)
	return enemy(math.cos(math.rad(degrees)) * distance, math.sin(math.rad(degrees)) * distance, more)
end

-- The same rules as Moby.wPromieniu, Moby.obrazenia and SSS.PlayerStats. more: ground = height of the ground, level = { [weapon] =
-- number of cards } (only the scythe when it is missing), cards = { [weapon] = { [stat] = sum } }; cooldown = a function of its own,
-- size and projectiles = what the player has for every weapon
local function setup(enemies, more)
	more = more or {}
	local test = { time = 0, shown = {}, hits = {}, enemies = enemies }
	local level = more.level or { Scythe = 1 }
	local cards = more.cards or {}
	local function card(_, weapon, stat)
		return cards[weapon] and cards[weapon][stat] or 0
	end
	test.world = {
		enemiesInRadius = function(p, radius)
			local result = {}
			for _, e in enemies do
				if not e.dead and (e.Position - p).Magnitude <= radius + e.Size.X / 2 then
					table.insert(result, e)
				end
			end
			return result
		end,
		groundHeight = more.ground or function()
			return 0
		end,
		level = function(_, weapon)
			return level[weapon] or 0
		end,
		card = card,
		cooldown = more.cooldown or function(owner, seconds, weapon)
			return seconds / (1 + card(owner, weapon, "attackSpeed"))
		end,
		size = function(owner, weapon)
			return (more.size or 1) + card(owner, weapon, "size")
		end,
		projectiles = function(owner, weapon)
			return (more.projectiles or 0) + card(owner, weapon, "projectiles")
		end,
		hit = function(owner, e, damage, weapon)
			assert(not e.dead, "hit a dead enemy")
			e.hits += 1
			e.taken += damage
			e.hp -= damage
			e.owner = owner
			table.insert(e.times, test.time)
			table.insert(test.hits, { enemy = e, damage = damage, weapon = weapon, time = test.time })
			e.dead = e.hp <= 0
		end,
		playerAlive = function()
			return not test.died
		end,
		show = function(look)
			look.at = test.time
			table.insert(test.shown, look)
		end,
	}
	test.root = { Position = Vector3.new(0, 3, 0), Parent = "character" }
	test.system = Weapons.new(test.world)
	-- one frame like in SSS.Ataki
	function test.step(dt, noNewAttacks)
		test.time += dt
		test.system:update(dt)
		if not noNewAttacks then
			test.system:fire(OWNER, test.root)
		end
	end
	function test.run(seconds, noNewAttacks)
		for _ = 1, math.round(seconds / DT) do
			test.step(DT, noNewAttacks)
		end
	end
	-- one attack from beginning to end
	function test.once(seconds)
		test.step(DT)
		test.run(seconds or 1, true)
	end
	return test
end

local function near(a, b, tolerance)
	assert(math.abs(a - b) <= (tolerance or 1e-6), `expected {b}, got {a}`)
end

local tests = {}

function tests.config_is_complete()
	for id, c in Config do
		assert(#c.name > 0 and c.damage > 0 and c.cooldown > 0, id)
	end
	assert(Config.Scythe and Config.Clock and Config.Spear and Config.Shuriken and Config.Cards and Config.Flask and Config.Boulders and Config.Revolver and Config.Boomerang)
end

---------------------------------------------------------------- scythe
function tests.scythe_hits_everyone_in_front_once_and_nobody_else()
	local front = { around(0, 9), around(40, 14), around(-40, 14), around(70, 8), around(-70, 8), around(10, 16.5) }
	local others = { around(180, 9.5), around(120, 9.5), around(-120, 9.5), around(5, 19) }
	local all = table.clone(front)
	table.move(others, 1, #others, #all + 1, all)
	local t = setup(all)
	-- the nearest one, and with it the direction of the cut
	front[1].Position = Vector3.new(6, 2.5, 0)
	t.once()
	for i, e in front do
		assert(e.hits == 1, `in front {i}: {e.hits} hits`)
	end
	for i, e in others do
		assert(e.hits == 0, `not in front {i}: {e.hits} hits`)
	end
	assert(#t.shown == 1 and #t.system.attacks == 0)
end

function tests.scythe_goes_from_one_side_to_the_other_and_changes_the_side()
	local left, middle, right = around(60, 10), around(0, 8), around(-60, 10)
	local t = setup({ left, middle, right })
	t.run(Config.Scythe.cooldown + 0.5)
	assert(#t.shown == 2 and t.shown[1].side == -t.shown[2].side)
	for cut = 1, 2 do
		local side = t.shown[cut].side -- 1 = begins at the angles above 0
		local first, last = (if side == 1 then left else right), (if side == 1 then right else left)
		assert(first.times[cut] < middle.times[cut] and middle.times[cut] < last.times[cut], "cut " .. cut)
	end
end

function tests.size_makes_the_scythe_longer_but_not_wider()
	local edge = Config.Scythe.arc / 2
	for _, size in { 1, 1.5, 3 } do
		local reach = Config.Scythe.reach * size
		local hit = { around(0, 6), around(0, reach), around(edge - 3, reach), around(3 - edge, reach) }
		local missed = { around(20, reach + 4), around(edge + 12, reach), around(-edge - 12, reach), around(180, 6) }
		local all = table.clone(hit)
		table.move(missed, 1, #missed, #all + 1, all)
		hit[1].Position = Vector3.new(5, 2.5, 0) -- the nearest one, the cut goes towards it
		local t = setup(all, { size = size })
		t.once()
		near(t.shown[1].arc, math.rad(Config.Scythe.arc))
		for i, e in hit do
			assert(e.hits == 1, `size {size}, inside {i}: {e.hits} hits`)
		end
		for i, e in missed do
			assert(e.hits == 0, `size {size}, outside {i}: {e.hits} hits`)
		end
	end
end

function tests.scythe_hits_when_the_blade_is_there()
	-- the blade as the players see it
	local Motion = require("WeaponMotion")
	for _, degrees in { -70, -35, 20, 50, 75 } do
		local target, e = around(0, 6), around(degrees, 13)
		local t = setup({ target, e })
		t.once()
		local look = t.shown[1]
		local age = e.times[1] - look.at
		local function blade(seconds)
			return look.side * (0.5 - Motion.cut(seconds / look.time)) * look.arc
		end
		local now, before = blade(age), blade(age - DT)
		assert(math.min(now, before) - 1e-6 <= math.rad(degrees) and math.rad(degrees) <= math.max(now, before) + 1e-6, `at {degrees}`)
	end
end

function tests.scythe_goes_with_the_player()
	local target, later = enemy(6, 0), enemy(19, 0)
	local t = setup({ target, later })
	t.step(DT)
	for _ = 1, 20 do
		t.root.Position += Vector3.new(0.5, 0, 0) -- 30 studs per second
		t.step(DT, true)
	end
	assert(target.hits == 1 and later.hits == 1)
end

function tests.scythe_does_not_count_projectiles()
	local e = enemy(8, 0)
	local t = setup({ e }, { projectiles = 5 })
	t.once()
	assert(e.hits == 1 and #t.shown == 1)
end

function tests.scythe_upgrades()
	local close, far = around(0, 8), around(10, 21)
	local t = setup({ close, far }, { cards = { Scythe = { size = 0.35 } } })
	t.once()
	near(close.taken, Config.Scythe.damage) -- PlayerStats.hit adds the upgrades
	assert(far.hits == 1, "a bigger scythe reaches further")
	near(t.shown[1].size, 1.35)

	-- the attack speed shortens the time between the cuts and, less, the cut itself
	local slow, fast = setup({ enemy(8, 0) }), setup({ enemy(8, 0) }, { cards = { Scythe = { attackSpeed = 1 } } })
	slow.run(12)
	fast.run(12)
	near(#slow.shown, 10, 1)
	near(#fast.shown, 20, 1)
	near(fast.shown[1].time, Config.Scythe.cutTime / math.sqrt(2))
end

---------------------------------------------------------------- clock
local CLOCK = { Clock = 1 }

function tests.clock_opens_on_an_enemy_and_hits_everyone_inside_once()
	for seed = 1, 20 do
		local crowd = {}
		for i = 0, 11 do
			table.insert(crowd, enemy(16 + math.cos(i) * (i / 2), math.sin(i) * (i / 2)))
		end
		local t = setup(crowd, { level = CLOCK })
		t.system.random = Random.new(seed)
		t.once()
		local look = t.shown[1]
		assert(#t.shown == 1 and #look.clocks == 1 and #t.system.attacks == 0)
		local middle = look.clocks[1].position
		local hit = 0
		for _, e in crowd do
			local distance = ((e.Position - middle) * Vector3.new(1, 0, 1)).Magnitude
			if distance <= look.radius then
				assert(e.hits == 1, `{distance} from the middle: {e.hits} hits`)
			elseif distance >= look.radius + 2.5 then
				assert(e.hits == 0, `{distance} from the middle, outside: {e.hits} hits`)
			end
			hit += e.hits
		end
		assert(hit >= 1)
	end
end

function tests.clock_hand_goes_clockwise_from_twelve()
	-- the player is at 0, the only enemy in range is at the middle of the clock, so twelve o'clock is further along +X
	local config = table.clone(Config.Clock)
	Config.Clock.lead = 0
	local middle = enemy(20, 0)
	local at3, at6, at9 = enemy(20, 7), enemy(13, 0, { Size = Vector3.new(1, 5, 1) }), enemy(20, -7)
	local t = setup({ middle }, { level = CLOCK })
	t.step(DT)
	for _, e in { at3, at6, at9 } do
		table.insert(t.enemies, e)
	end
	t.run(1, true)
	Config.Clock.lead = config.lead
	near(t.shown[1].clocks[1].north.X, 1)
	assert(middle.times[1] < at3.times[1] and at3.times[1] < at6.times[1] and at6.times[1] < at9.times[1])
	-- a quarter of the turn on the right, a half at six, three quarters on the left
	local Motion = require("WeaponMotion")
	for _, q in { { at3, 0.25 }, { at6, 0.5 }, { at9, 0.75 } } do
		local e = q[1]
		local u = (e.times[1] - t.shown[1].at - Config.Clock.openTime) / Config.Clock.turnTime
		local half = math.asin(e.Size.X / 2 * 0.7 / 7) / (2 * math.pi)
		assert(math.abs(Motion.turn(u) - q[2]) <= half + 0.05, `{q[2]}: {Motion.turn(u)}`)
	end
end

function tests.clock_waits_where_running_enemies_will_be()
	for _, speed in { 13, 16, 18, 20 } do -- studs per second of the enemies in the game
		for _, distance in { 9, 14, 19, 24 } do
			local e = around(33, distance)
			local t = setup({ e }, { level = CLOCK })
			t.step(DT)
			for _ = 1, 60 do
				local way = Vector3.new(-e.Position.X, 0, -e.Position.Z)
				if way.Magnitude > 3.5 then
					e.Position += way.Unit * speed * DT
				end
				t.step(DT, true)
			end
			assert(e.hits == 1, `speed {speed}, {distance} studs away: {e.hits} hits`)
		end
	end
end

function tests.clock_upgrades()
	local list = {}
	for i = 0, 11 do
		table.insert(list, around(i * 30, 18))
	end
	local cards = { Clock = { size = 0.25, projectiles = 1, attackSpeed = 0.6 } }
	local t = setup(list, { level = CLOCK, cards = cards, projectiles = 1 })
	t.once()
	local look = t.shown[1]
	assert(#look.clocks == Config.Clock.count + 2, "one more from a card and one more from an item")
	near(look.radius, Config.Clock.radius * 1.25)
	near(look.time, Config.Clock.turnTime / 1.6)
	for i, a in look.clocks do
		for j = i + 1, #look.clocks do
			assert((a.position - look.clocks[j].position).Magnitude >= look.radius * 0.65, "two clocks in one place")
		end
	end
end

function tests.more_clocks_help_against_one_enemy()
	local boss = enemy(18, 0, { Size = Vector3.new(9, 14, 9), Position = Vector3.new(18, 7, 0) })
	local t = setup({ boss }, { level = CLOCK, projectiles = 2 })
	t.once()
	assert(boss.hits == 3, tostring(boss.hits))
	t = setup({ enemy(18, 0) }, { level = CLOCK, projectiles = 1000 })
	t.once()
	assert(#t.shown[1].clocks == Config.Clock.maxCount)
end

function tests.clock_opens_away_from_the_player_when_it_can()
	for seed = 1, 20 do
		local close, far = enemy(3, 0), enemy(-20, 0)
		local t = setup({ close, far }, { level = CLOCK })
		t.system.random = Random.new(seed)
		t.once()
		assert(far.hits == 1 and close.hits == 0)
	end
	local close = enemy(3, 0)
	local t = setup({ close }, { level = CLOCK })
	t.once()
	assert(close.hits == 1, "all of them are close: better there than nowhere")
end

function tests.clock_lies_on_the_ground()
	local function open(ground, x)
		local config = Config.Clock.lead
		Config.Clock.lead = 0
		local e = enemy(x, 0, { Position = Vector3.new(x, ground(x, 0) + 2.5, 0) })
		local t = setup({ e }, { level = CLOCK, ground = ground })
		t.root.Position = Vector3.new(0, ground(0, 0) + 3, 0)
		t.once()
		Config.Clock.lead = config
		assert(e.hits == 1, "nobody hit")
		return t.shown[1].clocks[1], t.shown[1].radius
	end
	local flat = open(function() return 7 end, 15)
	near(flat.position.Y, 7)
	near(flat.up.Y, 1)
	for _, slope in { 40 / 64, -40 / 64, 20 / 64 } do
		local ramp = open(function(x) return x * slope end, 15)
		near(ramp.up.X / ramp.up.Y, -slope)
		near(ramp.position.Y, 15 * slope)
		near(ramp.north:Dot(ramp.up), 0)
	end
	-- the foot of a ramp: no part of the face is under the ground
	local foot = function(x) return math.max(0, x - 15) * 40 / 64 end
	local clock, radius = open(foot, 15)
	for i = 0, 7 do
		local a = i * math.pi / 4
		local p = clock.position + (clock.north * math.cos(a) + clock.north:Cross(clock.up) * math.sin(a)) * radius * 0.8
		assert(p.Y >= foot(p.X) - 0.2, `{i}: {foot(p.X) - p.Y} studs under the ground`)
	end
	-- at the edge of a cliff it stays flat
	near(open(function(x) return if x > 18 then -40 else 0 end, 15).up.Y, 1)
end

function tests.every_hit_says_which_weapon_it_was()
	for weapon in Config do
		local t = setup({ around(0, 9) }, { level = { [weapon] = 1 } })
		t.once()
		assert(#t.hits >= 1 and t.hits[1].weapon == weapon, weapon)
	end
end

---------------------------------------------------------------- what goes at its own enemy: spears, shurikens and cards
local AIMED = { "Spear", "Shuriken", "Cards" }

function tests.every_projectile_goes_at_its_own_enemy()
	for _, weapon in AIMED do
		-- three sides, on each of them somebody stands behind somebody
		local first = { around(10, 9), around(130, 10), around(250, 11) }
		local behind = { around(10, 15.5), around(130, 15.5), around(250, 15.5) }
		local all = table.clone(first)
		table.move(behind, 1, 3, 4, all)
		local t = setup(all, { level = { [weapon] = 1 }, projectiles = 2 })
		t.once()
		for i, e in first do
			assert(e.hits == 1, `{weapon}: the nearest one on the side {i} has {e.hits} hits`)
		end
		local look = t.shown[1]
		assert(#(look.spears or look.thrown) == 3 and look.weapon == weapon and look.owner == OWNER)
	end
end

function tests.more_projectiles_help_against_one_enemy_too()
	for _, weapon in AIMED do
		local e = around(20, 10)
		local t = setup({ e }, { level = { [weapon] = 1 }, projectiles = 4 })
		t.once()
		local look = t.shown[1]
		assert(#(look.spears or look.thrown) == 5)
		-- the shurikens without their own enemy fly beside him in a fan
		assert(e.hits >= (if weapon == "Shuriken" then 1 else 3), `{weapon}: {e.hits} hits`)
	end
end

function tests.never_more_projectiles_than_the_config_says()
	for _, weapon in AIMED do
		local all = {}
		for i = 1, 12 do
			all[i] = around(i * 30, 10)
		end
		local t = setup(all, { level = { [weapon] = 1 }, projectiles = 30 })
		t.once()
		assert(#(t.shown[1].spears or t.shown[1].thrown) == Config[weapon].maxCount)
	end
end

---------------------------------------------------------------- spear
function tests.spear_goes_through_everyone_in_the_line()
	local line = { around(30, 6), around(30, 11), around(33, 16) }
	local others = { around(30, 22), around(60, 10), around(210, 6.5), around(-10, 9) }
	local all = table.clone(line)
	table.move(others, 1, #others, #all + 1, all)
	local t = setup(all, { level = { Spear = 1 } })
	t.once()
	for i, e in line do
		assert(e.hits == 1 and e.taken == Config.Spear.damage, `in the line {i}: {e.hits} hits`)
	end
	for i, e in others do
		assert(e.hits == 0, `not in the line {i}: {e.hits} hits`)
	end
	assert(line[1].times[1] <= line[2].times[1] and line[2].times[1] <= line[3].times[1])
	assert(line[3].times[1] - line[1].times[1] <= Config.Spear.stabTime + DT)
end

function tests.spear_goes_with_the_player_and_with_size_and_speed()
	local far = around(0, 19.5)
	local t = setup({ around(0, 8), far }, { level = { Spear = 1 } })
	t.once()
	assert(far.hits == 0)
	t = setup({ around(0, 8), far }, { level = { Spear = 1 }, cards = { Spear = { size = 0.3, attackSpeed = 3 } } })
	t.once()
	assert(far.hits == 1)
	near(t.shown[1].reach, Config.Spear.reach * 1.3)
	near(t.shown[1].time, math.max(0.06, Config.Spear.stabTime / 2))
	near(t.shown[1].cooldown, Config.Spear.cooldown / 4)
	-- the player runs away from the enemy during the stab, the spear goes with him
	local e = around(0, 17)
	t = setup({ e }, { level = { Spear = 1 } })
	t.step(DT)
	t.root.Position = Vector3.new(-6, 3, 0)
	t.run(0.5, true)
	assert(e.hits == 0)
end

---------------------------------------------------------------- cards
function tests.card_stops_in_the_first_enemy_and_later_goes_through_more()
	for pierce = 0, 3 do
		local line = {}
		for i = 1, 5 do
			line[i] = around(-40, 3 + i * 5)
		end
		local t = setup(line, { level = { Cards = 1 }, cards = { Cards = { pierce = pierce } } })
		t.once()
		for i, e in line do
			assert(e.hits == (if i <= pierce + 1 then 1 else 0), `pierce {pierce}, enemy {i}: {e.hits} hits`)
		end
		-- the players are told where it has stopped
		local stop = t.shown[2]
		assert(stop.weapon == "Flying" and #stop.bounces == 0 and #stop.stops == 2 and stop.stops[1] == t.shown[1].thrown[1].id)
		local place = 8 + pierce * 5 - 2.2 -- the way begins 2.2 studs from the player
		assert(math.abs(stop.stops[2] - place) < 2.6, `stopped after {stop.stops[2]} studs, the enemy is after {place}`)
	end
end

function tests.card_needs_time_to_fly()
	local e = around(0, 24)
	local t = setup({ e }, { level = { Cards = 1 } })
	t.once()
	local way = 24 - 2.2 - 2.5 * 0.55
	assert(math.abs(e.times[1] - DT - way / Config.Cards.speed) <= 2 * DT)
end

function tests.card_that_hits_nobody_ends_at_the_end_of_its_way()
	local e = around(0, 20)
	local t = setup({ e }, { level = { Cards = 1 } })
	t.step(DT)
	e.Position = Vector3.new(0, 2.5, 30) -- it is somewhere else before the card comes
	local late = enemy(Config.Cards.flight + 8, 0)
	table.insert(t.enemies, late)
	t.run(2, true)
	assert(e.hits == 0 and late.hits == 0 and #t.shown == 1 and #t.system.attacks == 0)
end

function tests.slow_frames_do_not_let_a_card_jump_over_anybody()
	local line = { around(0, 7), around(0, 12), around(0, 17) }
	local t = setup(line, { level = { Cards = 1 }, cards = { Cards = { pierce = 1 } } })
	t.step(DT)
	t.step(0.4, true)
	assert(line[1].hits == 1 and line[2].hits == 1 and line[3].hits == 0)
end

---------------------------------------------------------------- shuriken
function tests.shuriken_hits_one_and_does_not_split()
	local all = { around(0, 10), around(25, 14), around(-25, 14), around(0, 16) }
	local t = setup(all, { level = { Shuriken = 1 } })
	t.once()
	assert(#t.hits == 1 and t.hits[1].enemy == all[1])
	assert(#t.shown[1].thrown == 1 and #t.shown[2].bounces == 0)
end

function tests.shuriken_bounces_to_the_nearest_ones()
	local all = { around(0, 9), around(0, 18), enemy(18, 9), enemy(18, 20), enemy(18, 60) }
	for bounces = 0, 5 do
		for _, e in all do
			e.hits = 0
		end
		local t = setup(all, { level = { Shuriken = 1 }, cards = { Shuriken = { bounces = bounces } } })
		t.once(2)
		for i, e in all do
			-- the last one is too far away for a jump
			assert(e.hits == (if i <= math.min(bounces + 1, 4) then 1 else 0), `{bounces} bounces, enemy {i}: {e.hits} hits`)
		end
		local jumps, stops = 0, 0
		for i = 2, #t.shown do
			jumps += #t.shown[i].bounces
			stops += #t.shown[i].stops / 2
		end
		assert(jumps == math.min(bounces, 3) and stops == 1, `{bounces} bounces: {jumps} jumps, {stops} stops`)
	end
end

function tests.shuriken_goes_on_when_somebody_else_was_faster()
	local first, second, third = around(0, 10), around(0, 24), enemy(24, 14)
	local t = setup({ first, second, third }, { level = { Shuriken = 1 }, cards = { Shuriken = { bounces = 1 } } })
	t.step(DT)
	while #t.hits == 0 do
		t.step(DT, true)
	end
	second.dead = true -- killed by another weapon while the shuriken is on the way to it
	t.run(1, true)
	assert(first.hits == 1 and third.hits == 1, "it had one bounce and has to hit somebody with it")
end

function tests.what_is_thrown_is_drawn_as_big_as_it_hits()
	for _, weapon in { "Shuriken", "Cards" } do
		local t = setup({ around(0, 10) }, { level = { [weapon] = 1 }, size = 1.5 })
		t.once()
		assert(t.shown[1].weapon == weapon and t.shown[1].size == 1.5, `{weapon}: {t.shown[1].size}`)
	end
end

function tests.shurikens_of_one_throw_jump_at_different_enemies()
	local all = { around(0, 12), around(120, 12), enemy(12, 12), enemy(4, 20) }
	local t = setup(all, { level = { Shuriken = 1 }, projectiles = 1, cards = { Shuriken = { bounces = 1 } } })
	t.once()
	for i, e in all do
		assert(e.hits == 1, `enemy {i}: {e.hits} hits`)
	end
end

---------------------------------------------------------------- the ground under what flies
function tests.what_is_thrown_follows_the_ground()
	-- a ramp up from x = 12 to 28, then level, a wall at x = 60
	local function ground(x)
		return if x > 60 then 40 else math.clamp(x - 12, 0, 16)
	end
	local up, top = enemy(20, 0), enemy(30, 0)
	up.Position, top.Position = Vector3.new(20, 8 + 2.5, 0), Vector3.new(30, 16 + 2.5, 0)
	local t = setup({ up, top }, { level = { Cards = 1 }, cards = { Cards = { pierce = 5 } }, ground = ground })
	t.once()
	assert(up.hits == 1 and top.hits == 1, `{up.hits} and {top.hits} hits on the ramp`)
	-- thrown from the top down a cliff it does not dive
	local points
	t = setup({ enemy(8, 0, { Position = Vector3.new(8, 22.5, 0) }) }, {
		level = { Cards = 1 }, ground = function(x) return if x < 12 then 20 else 0 end,
	})
	t.root.Position = Vector3.new(0, 23, 0)
	t.once()
	points = t.shown[1].thrown[1].points
	for i = 2, #points - 1 do
		assert(points[i].Y - points[i + 1].Y <= 3.01, "too steep down")
	end
	-- into a wall
	t = setup({ enemy(50, 0) }, { level = { Cards = 1 }, ground = ground })
	t.root.Position = Vector3.new(40, 19, 0)
	t.enemies[1].Position = Vector3.new(50, 18.5, 0)
	t.once()
	points = t.shown[1].thrown[1].points
	assert(points[#points].X <= 60)
end

---------------------------------------------------------------- acid flask
local FLASK = { Flask = 1 }

function tests.flask_goes_at_the_biggest_crowd()
	for seed = 1, 10 do
		local lonely, crowd = around(180, 14), {}
		for i = 0, 7 do
			crowd[i + 1] = enemy(24 + math.cos(i * 2) * 3, math.sin(i * 2) * 3)
		end
		local all = table.clone(crowd)
		table.insert(all, lonely)
		local lead = Config.Flask.lead
		Config.Flask.lead = 0
		local t = setup(all, { level = FLASK })
		t.system.random = Random.new(seed)
		t.once(4)
		Config.Flask.lead = lead
		local look = t.shown[1]
		assert(#t.shown == 1 and #look.flasks == 1 and #t.system.attacks == 0)
		near(look.flasks[1].position.X, 24, 1.5)
		for i, e in crowd do
			assert(e.hits > 0, "missed " .. i)
		end
		assert(lonely.hits == 0)
	end
end

function tests.puddle_hurts_again_and_again_while_somebody_stands_in_it()
	local c = Config.Flask
	local stays, leaves, comes, outside = around(0, 8), around(20, 9), enemy(60, 0), enemy(-9, 0)
	local t = setup({ stays, leaves, comes }, { level = FLASK })
	t.step(DT)
	local middle = t.shown[1].flasks[1].position
	table.insert(t.enemies, outside)
	t.run(c.flightTime - 0.05, true)
	assert(#t.hits == 0, "nobody is hurt while it flies")
	t.run(1, true)
	leaves.Position = Vector3.new(0, 2.5, 60)
	comes.Position = middle + Vector3.new(0, 2.5, 0)
	t.run(4, true)
	near(stays.times[1] - t.shown[1].at, c.flightTime, 0.04)
	near(stays.hits, math.ceil(c.duration / c.tick), 0)
	near(stays.times[2] - stays.times[1], c.tick, 0.04)
	assert(leaves.hits >= 3 and leaves.hits <= 5, `left after a second: {leaves.hits} hits`)
	assert(comes.hits >= 4 and comes.hits <= 7, `came after a second: {comes.hits} hits`)
	near(stays.taken, stays.hits * c.damage)
	assert(outside.hits == 0 and #t.system.attacks == 0)
end

function tests.flasks_go_at_different_crowds()
	local list = {}
	for i = 0, 3 do
		for j = -1, 1 do
			table.insert(list, around(i * 90 + j * 8, 20))
		end
	end
	local lead = Config.Flask.lead
	Config.Flask.lead = 0 -- they stand
	local t = setup(list, { level = FLASK, projectiles = 3 })
	t.once(5)
	local flasks = t.shown[1].flasks
	assert(#flasks == Config.Flask.count + 3)
	for i, a in flasks do
		for j = i + 1, #flasks do
			assert((a.position - flasks[j].position).Magnitude >= Config.Flask.radius * 1.4 - 1e-3, "two flasks at one crowd")
		end
	end
	for i, e in list do
		assert(e.hits > 0, "missed " .. i)
	end
	-- against one enemy they all help, and there is a limit
	local boss = enemy(15, 0, { Size = Vector3.new(9, 14, 9), Position = Vector3.new(15, 7, 0) })
	setup({ boss }, { level = FLASK }).once(5)
	local alone = boss.hits
	boss.hits = 0
	local five = setup({ boss }, { level = FLASK, projectiles = 1000 })
	five.once(5)
	Config.Flask.lead = lead
	assert(#five.shown[1].flasks == Config.Flask.maxCount and boss.hits > alone * 1.5, `{alone} and {boss.hits}`)
end

function tests.flask_never_breaks_under_the_player()
	for _, degrees in { 0, 77, 200 } do
		local close = around(degrees, 2)
		local t = setup({ close }, { level = FLASK })
		t.once(4)
		near((t.shown[1].flasks[1].position * Vector3.new(1, 0, 1)).Magnitude, Config.Flask.nearest)
		assert(close.hits > 0, "and it still hurts the one who stands at the player")
	end
end

function tests.flask_breaks_where_running_enemies_will_be()
	for _, speed in { 13, 16, 20 } do
		for _, distance in { 12, 19, 26 } do
			local e = around(33, distance)
			local t = setup({ e }, { level = FLASK })
			t.step(DT)
			for _ = 1, 240 do
				local way = Vector3.new(-e.Position.X, 0, -e.Position.Z)
				if way.Magnitude > 3.5 then
					e.Position += way.Unit * speed * DT
				end
				t.step(DT, true)
			end
			assert(e.hits >= 2, `speed {speed}, {distance} studs away: {e.hits} hits`)
		end
	end
end

function tests.puddle_lies_on_the_ground_and_does_not_reach_another_floor()
	local slope = 0.5
	local e = enemy(12, 0, { Position = Vector3.new(12, 12 * slope + 2.5, 0) })
	local t = setup({ e }, { level = FLASK, ground = function(x) return x * slope end })
	t.once(4)
	local f = t.shown[1].flasks[1]
	near(f.position.Y, f.position.X * slope, 0.3)
	near(f.up.X / f.up.Y, -slope, 0.01)
	assert(e.hits >= 5)
	-- one stands on a wall 8 studs high, the other one under it
	local above, below = enemy(10, 0, { Position = Vector3.new(10, 10.5, 0) }), enemy(15, 0)
	t = setup({ above }, { level = FLASK, ground = function(x) return if x < 12.4 then 8 else 0 end })
	t.root.Position = Vector3.new(0, 11, 0)
	t.step(DT)
	table.insert(t.enemies, below)
	t.run(4, true)
	assert(above.hits > 0 and below.hits == 0, `{above.hits} {below.hits}`)
end

function tests.flask_upgrades()
	local cards = { Flask = { size = 0.5, attackSpeed = 1, projectiles = 1 } }
	local t = setup({ around(0, 10), around(90, 10) }, { level = FLASK, cards = cards })
	t.run(Config.Flask.cooldown * 2 + 0.1)
	near(#t.shown, 5, 1) -- the attack speed means only more flasks
	near(t.shown[1].radius, Config.Flask.radius * 1.5)
	near(t.shown[1].time, Config.Flask.duration)
	assert(#t.shown[1].flasks == Config.Flask.count + 1)
end

---------------------------------------------------------------- boulders
local BOULDERS = { Boulders = 1 }

-- where the middle of the nearest stone is, as the players see it, and how far from this enemy (studs, level)
local function nearestStone(t, e, time)
	local look
	for _, l in t.shown do
		look = if l.at <= time then l else look
	end
	local best = math.huge
	for i = 0, look.count - 1 do
		local angle = look.angle + look.spin * (time - look.at) + i / look.count * 2 * math.pi
		local stone = t.root.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * look.orbit
		best = math.min(best, ((stone - e.Position) * Vector3.new(1, 0, 1)).Magnitude)
	end
	return best, look.spin * look.orbit * DT -- and how far a stone rolls in one frame
end

function tests.boulders_run_over_everyone_around_the_player()
	local near, far = {}, {}
	for i = 0, 7 do
		near[i + 1] = around(i * 45, if i % 2 == 0 then 3.7 else 10) -- 3.7 = as close to the player as a slime can come
		far[i + 1] = around(i * 45 + 20, 14)
	end
	local all = table.clone(near)
	table.move(far, 1, #far, #all + 1, all)
	local t = setup(all, { level = BOULDERS })
	t.once(3)
	for i, e in near do
		assert(e.hits >= 2, `{i}: {e.hits} hits`)
	end
	for i, e in far do
		assert(e.hits == 0, `too far away {i}: {e.hits} hits`)
	end
	assert(#t.shown == 1 and t.shown[1].count == Config.Boulders.count and #t.system.attacks == 0)
end

function tests.boulders_hit_when_a_stone_is_there()
	local list = {}
	for i = 0, 11 do
		list[i + 1] = around(i * 30, 4 + i % 4 * 2)
	end
	for _, more in { {}, { projectiles = 3 }, { cooldown = function() return 0.7 end } } do
		more.level = BOULDERS
		local t = setup(list, more)
		t.run(4)
		assert(#t.hits > 20)
		for _, hit in t.hits do
			local distance, frame = nearestStone(t, hit.enemy, hit.time)
			assert(distance < Config.Boulders.radius + 2.5 * 0.8 + frame + 0.01, `the nearest stone is {distance} studs away`)
		end
	end
end

function tests.every_boulder_hits_once_when_it_comes_by()
	local c = Config.Boulders
	for _, more in { 0, 1, 4 } do
		local e = around(100, 7)
		local t = setup({ e }, { level = BOULDERS, projectiles = more })
		t.once(3)
		local pause = 2 * math.pi / (c.count + more) / c.spin -- from one stone to the next
		near(e.hits, (c.duration - 0.3) / pause, 1)
		for i = 2, #e.times do
			near(e.times[i] - e.times[i - 1], pause, 0.1 * pause + 0.02)
		end
	end
	local t = setup({ around(0, 7) }, { level = BOULDERS, projectiles = 1000 })
	t.once()
	assert(t.shown[1].count == c.maxCount)
end

-- a short cooldown: the same stones go on, nobody is hit twice at once or left out where one attack follows the other
function tests.fast_boulders_go_on_without_a_break()
	local c = Config.Boulders
	local e = around(50, 7)
	local t = setup({ e }, { level = BOULDERS, cards = { Boulders = { attackSpeed = 1 } } })
	t.run(8)
	assert(#t.system.attacks == 1, "one ring")
	for i, look in t.shown do
		near(look.spin, c.spin * 2)
		assert(look.stays and look.goesOn == (i > 1))
		if i > 1 then
			local last = t.shown[i - 1]
			near(look.angle, last.angle + last.spin * (look.at - last.at), 1e-3)
		end
	end
	local pause = math.pi / (c.spin * 2)
	for i = 2, #e.times do
		near(e.times[i] - e.times[i - 1], pause, 0.1 * pause + 0.02)
	end
	-- nobody is near any more: they go away, and later others come
	e.Position = Vector3.new(100, 2.5, 0)
	t.run(3)
	assert(#t.system.attacks == 0)
	e.Position = Vector3.new(7, 2.5, 0)
	t.run(0.5)
	assert(t.shown[#t.shown].goesOn == false)
	-- at the usual speed there is a break
	t = setup({ around(50, 7) }, { level = BOULDERS })
	t.run(6)
	for _, look in t.shown do
		assert(not look.stays and not look.goesOn)
		near(look.time, c.duration)
	end
end

function tests.the_ring_does_not_remember_the_dead()
	local list = {}
	local t = setup(list, { level = BOULDERS, cooldown = function() return 0.5 end })
	for i = 1, 200 do
		table.insert(list, around(i * 37, 7, { hp = 1 }))
		t.run(0.05)
	end
	local count = 0
	for _ in t.system.attacks[1].hit do
		count += 1
	end
	assert(count < 40, `{count} enemies in the ring`)
end

function tests.bigger_boulders_come_as_close_to_the_player_as_small_ones()
	local c = Config.Boulders
	local close, far = around(0, 3.7), around(180, 16)
	local t = setup({ close, far }, { level = BOULDERS, cards = { Boulders = { size = 1.5 } } })
	t.once(3)
	local look = t.shown[1]
	near(look.size, 2.5)
	near(look.orbit - c.radius * look.size, c.orbit - c.radius)
	assert(close.hits > 0 and far.hits > 0, `{close.hits} {far.hits}`)
end

function tests.boulders_stay_on_the_floor_of_the_player()
	-- everybody on a ramp
	local list = {}
	for i = 0, 7 do
		local e = around(i * 45, 8)
		e.Position += Vector3.new(0, e.Position.X * 40 / 64, 0)
		list[i + 1] = e
	end
	local ramp = { level = BOULDERS, ground = function(x) return x * 40 / 64 end }
	setup(list, ramp).once(3)
	for i, e in list do
		assert(e.hits > 0, "on a ramp " .. i)
	end
	-- a cliff behind the player: nobody up there and nobody down there
	for _, height in { 40, -40 } do
		local here, there = enemy(6, 0), enemy(-7, 0, { Position = Vector3.new(-7, height + 2.5, 0) })
		local t = setup({ here, there }, { level = BOULDERS, ground = function(x) return if x < -3 then height else 0 end })
		t.once(3)
		assert(here.hits > 0 and there.hits == 0, `{height}: {here.hits} {there.hits}`)
	end
	-- a hop does not lift them, and they go with the player
	local e, later = enemy(7, 0), enemy(40, 0)
	local t = setup({ e, later }, { level = BOULDERS })
	t.root.Position = Vector3.new(0, 12, 0)
	t.once(0.9)
	assert(e.hits > 0)
	t.root.Position = Vector3.new(33, 5, 0)
	t.run(1, true)
	assert(later.hits > 0)
end

function tests.boulders_are_gone_when_their_player_dies()
	local e = enemy(7, 0)
	local t = setup({ e }, { level = BOULDERS })
	t.once(0.9)
	local hits = e.hits
	assert(hits > 0)
	t.died = true
	t.run(1, true)
	assert(e.hits == hits and #t.system.attacks == 0)
end

---------------------------------------------------------------- revolver
local REVOLVER = { Revolver = 1 }
local BARREL = Vector3.new(0, 1.2, 0) -- above the middle of the player

-- all the bullets that have come out
local function bullets(t): { any }
	local list = {}
	for _, look in t.shown do
		if look.weapon == "Revolver" and look.thrown then
			assert(#look.thrown == 1, "two bullets at once")
			table.insert(list, look)
		end
	end
	return list
end

function tests.one_revolver_shoots_one_bullet_after_another_each_at_its_own_enemy()
	local all = { around(130, 13), around(10, 12), around(250, 13) } -- too far from each other for a bounce
	local t = setup(all, { level = REVOLVER, projectiles = 2, size = 1.5 })
	t.once()
	local gun, shots, c = t.shown[1], bullets(t), Config.Revolver
	assert(not gun.thrown and #gun.directions == 3 and #shots == 3 and #t.system.attacks == 0)
	for i, e in { all[2], all[1], all[3] } do -- once around, beginning with the nearest one
		assert((gun.directions[i] - (e.Position - t.root.Position - BARREL).Unit).Magnitude < 1e-3, `it does not turn to the enemy {i}`)
		assert(math.abs(shots[i].at - gun.at - c.drawTime - (i - 1) * c.gap) <= 1.5 * DT, `shot {i} after {shots[i].at - gun.at} s`)
		assert(shots[i].shot == i and shots[i].size == 1.5 and e.hits == 1 and e.taken == c.damage, `enemy {i}: {e.hits} hits`)
	end
end

function tests.more_bullets_than_enemies()
	local first, second = around(0, 10), around(180, 14)
	local t = setup({ first, second }, { level = REVOLVER, projectiles = 30 })
	t.once()
	assert(#bullets(t) == Config.Revolver.maxCount and first.hits == 3 and second.hits == 3, `{first.hits} and {second.hits} hits`)
	-- first all at the one, then all at the other one, not in turns
	local directions = t.shown[1].directions
	assert(directions[1] == directions[3] and directions[4] == directions[6] and directions[3] ~= directions[4])
end

function tests.bullets_bounce_and_cards_give_more_bounces()
	local all = { around(0, 9), around(0, 18), enemy(18, 9), enemy(18, 20), enemy(18, 60) }
	for more = 0, 4 do
		for _, e in all do
			e.hits = 0
		end
		local t = setup(all, { level = REVOLVER, cards = { Revolver = { bounces = more } } })
		t.once(2)
		for i, e in all do
			-- the last one is too far away for a jump
			assert(e.hits == (if i <= math.min(Config.Revolver.bounces + more + 1, 4) then 1 else 0), `{more} more bounces, enemy {i}: {e.hits} hits`)
		end
	end
end

function tests.bullets_of_one_attack_do_not_jump_at_the_same_enemy()
	-- the third one is the nearest for both bullets, and the first one is still on the way to it when the other one has to jump
	local all = { around(-75, 9), around(75, 10), enemy(15, 0), enemy(2.6, 24.2) }
	local t = setup(all, { level = REVOLVER, projectiles = 1 })
	t.once()
	for i, e in all do
		assert(e.hits == 1, `enemy {i}: {e.hits} hits`)
	end
end

function tests.projectile_speed_makes_bullets_faster()
	local function seconds(more)
		local e = around(0, 24)
		local t = setup({ e }, { level = REVOLVER, cards = { Revolver = { projectileSpeed = more } } })
		t.once()
		local shot = bullets(t)[1]
		near(shot.speed, Config.Revolver.speed * (1 + more))
		return e.times[1] - shot.at
	end
	assert(seconds(0) > 1.6 * seconds(1), `{seconds(0)} and {seconds(1)} s`)
end

function tests.the_revolver_takes_somebody_else_when_its_enemy_is_dead()
	local first, second = around(0, 10), around(180, 14)
	local t = setup({ first, second }, { level = REVOLVER })
	t.step(DT)
	first.dead = true -- another weapon was faster
	t.run(1, true)
	assert(#bullets(t) == 1 and second.hits == 1)
	-- nobody is left
	first.dead, second.dead = false, false
	t = setup({ first, second }, { level = REVOLVER })
	t.step(DT)
	first.dead, second.dead = true, true
	t.run(1, true)
	assert(#bullets(t) == 0 and #t.system.attacks == 0)
end

function tests.the_bullets_come_from_where_the_player_is_now()
	local t = setup({ around(0, 10), around(120, 14), around(240, 14) }, { level = REVOLVER, projectiles = 2 })
	t.step(DT)
	for _ = 1, 40 do
		t.root.Position += Vector3.new(0, 0, 30 * DT) -- he runs
		local before = #bullets(t)
		t.step(DT, true)
		local shot = bullets(t)[before + 1]
		if shot then
			local from = shot.thrown[1].points[1]
			assert((from - t.root.Position - BARREL).Magnitude < 2.3, "it does not come from the player")
		end
	end
	assert(#bullets(t) == 3)
end

function tests.a_dead_player_shoots_no_more()
	local t = setup({ around(0, 10), around(120, 14) }, { level = REVOLVER, projectiles = 5 })
	t.step(DT)
	while #bullets(t) < 2 do
		t.step(DT, true)
	end
	t.died = true
	t.run(1, true)
	assert(#bullets(t) == 2 and #t.system.attacks == 0)
end

function tests.a_fast_revolver_has_shot_everything_before_the_next_attack()
	local all = {}
	for i = 1, 12 do
		all[i] = around(i * 30, 12)
	end
	for _, dt in { DT, 1 / 20, 0.15 } do
		local t = setup(all, { level = REVOLVER, projectiles = 9, cooldown = function() return 0.2 end })
		for _ = 1, math.ceil(3 / dt) do
			t.step(dt)
		end
		local attacks, shots = 0, 0
		for _, look in t.shown do
			if look.weapon ~= "Revolver" then
				continue
			elseif look.thrown then
				shots += 1
				assert(look.shot == shots)
			else
				assert(attacks == 0 or shots == 6, `{dt} s per frame: {shots} bullets`)
				attacks, shots = attacks + 1, 0
			end
		end
		assert(attacks >= 9, `{dt} s per frame: {attacks} attacks`)
	end
end

---------------------------------------------------------------- boomerang
local BOOMERANG = { Boomerang = 1 }
local ROUND = Config.Boomerang.flightTime

function tests.the_boomerang_goes_through_everyone_there_and_back()
	local row, others = {}, { around(0, 29), enemy(13, 6), around(180, 10) } -- too far, beside its way, behind the player
	for i = 1, 5 do
		row[i] = around(0, 5 + 4 * i)
	end
	local all = table.clone(row)
	table.move(others, 1, #others, #all + 1, all)
	local t = setup(all, { level = BOOMERANG })
	t.once(ROUND + 0.1)
	for i, e in row do
		assert(e.hits == 2 and e.taken == 2 * Config.Boomerang.damage, `enemy {i}: {e.hits} hits`)
		local before = row[i - 1]
		assert(not before or before.times[1] <= e.times[1] and before.times[2] >= e.times[2], `enemy {i} is hit in a wrong order`)
		assert(e.times[1] < t.shown[1].at + ROUND / 2 and e.times[2] >= t.shown[1].at + ROUND / 2 - DT, "both hits on the same way")
	end
	for i, e in others do
		assert(e.hits == 0, `not in its way {i}: {e.hits} hits`)
	end
	assert(#t.shown == 1 and #t.system.attacks == 0)
end

function tests.the_boomerang_comes_back_to_where_the_player_is_now()
	for _, speed in { 0, 16, 40 } do
		local target, beside = around(0, 12), enemy(11, 8) -- it flies at the nearer one
		local t = setup({ target, beside }, { level = BOOMERANG })
		t.step(DT)
		local blade = t.system.attacks[1]
		while #t.system.attacks > 0 do
			t.root.Position += Vector3.new(0, 0, speed * DT)
			t.step(DT, true)
		end
		assert((blade.at - t.root.Position).Magnitude < 0.01, "it is not in his hand")
		-- this one stands between the place where it turned back and the place where he has run
		assert(target.hits >= 1 and beside.hits == (if speed == 16 then 1 else 0), `{speed} studs per second: {beside.hits} hits`)
	end
end

function tests.boomerangs_fly_at_different_enemies()
	local all = { around(0, 10), around(120, 11), around(240, 12) }
	local t = setup(all, { level = BOOMERANG, projectiles = 2 })
	t.once(ROUND + 0.1)
	assert(#t.shown == 1 and #t.shown[1].blades == 3)
	for i, e in all do
		assert(e.hits == 2, `enemy {i}: {e.hits} hits`)
	end
	-- against one enemy they fly side by side
	local e = around(20, 12)
	t = setup({ e }, { level = BOOMERANG, projectiles = 30 })
	t.once(ROUND + 0.1)
	assert(#t.shown[1].blades == Config.Boomerang.maxCount and e.hits >= 6, `{#t.shown[1].blades} boomerangs, {e.hits} hits`)
end

function tests.boomerang_upgrades()
	local function throw(more)
		local target, beside = around(0, 13), enemy(13, 6.5)
		local t = setup({ target, beside }, { level = BOOMERANG, cards = { Boomerang = more } })
		t.once(ROUND + 0.1)
		return t.shown[1], target, beside
	end
	local plain, _, missed = throw({})
	near(plain.time, ROUND)
	assert(plain.size == 1 and missed.hits == 0)
	-- the size makes it wider, not its way longer
	local big, _, touched = throw({ size = 1 })
	assert(big.size == 2 and touched.hits == 2, `{touched.hits} hits`)
	local a, b = plain.blades[1].points, big.blades[1].points
	assert(a[#a] == b[#b])
	near(a[#a].X, Config.Boomerang.reach, 0.01)
	-- the speed of projectiles makes its flight shorter, the attack speed does not
	local fast, target = throw({ projectileSpeed = 1 })
	near(fast.time, ROUND / 2)
	assert(target.hits == 2 and target.times[2] < fast.at + ROUND / 2)
	near(throw({ attackSpeed = 3 }).time, ROUND)
	assert(throw({ projectileSpeed = 100 }).time >= 0.3, "nobody could see it")
end

function tests.a_wall_turns_the_boomerang_back()
	local e, behind = enemy(10, 0), enemy(24, 0)
	local t = setup({ e, behind }, { level = BOOMERANG, ground = function(x) return if x > 15 then 40 else 0 end })
	t.once(ROUND + 0.1)
	local blade = t.shown[1].blades[1]
	assert(e.hits == 2 and behind.hits == 0, `{e.hits} and {behind.hits} hits`)
	assert(blade.points[#blade.points].X <= 15 and blade.ground.Y < 1, "it flies into the wall")
end

function tests.the_boomerang_follows_a_ramp()
	local function ground(x) return math.clamp(x - 6, 0, 30) * 0.6 end
	local low, high = enemy(10, 0), enemy(20, 0)
	low.Position, high.Position = Vector3.new(10, ground(10) + 2.5, 0), Vector3.new(20, ground(20) + 2.5, 0)
	local t = setup({ low, high }, { level = BOOMERANG, ground = ground })
	t.once(ROUND + 0.1)
	assert(low.hits == 2 and high.hits == 2, `{low.hits} and {high.hits} hits`)
	local blade = t.shown[1].blades[1]
	assert(blade.up.X < -0.4 and math.abs(blade.ground.Y - ground(22)) < 1.5, "the ring does not lie on the ramp")
end

function tests.a_dead_player_catches_nothing()
	local e = around(0, 10)
	local t = setup({ e }, { level = BOOMERANG })
	t.once(0.4)
	assert(e.hits == 1)
	t.died = true
	t.run(1.5, true)
	assert(e.hits == 1 and #t.system.attacks == 0)
end

function tests.slow_frames_do_not_make_the_boomerang_weaker()
	for _, dt in { 1 / 30, 1 / 15, 0.25, 0.7, 2 } do
		local row = {}
		for i = 1, 5 do
			row[i] = around(0, 5 + 4 * i)
		end
		local t = setup(row, { level = BOOMERANG })
		t.step(dt)
		for _ = 1, math.ceil(ROUND / dt) + 1 do
			t.step(dt, true)
		end
		for i, e in row do
			assert(e.hits == 2, `{dt} s per frame, enemy {i}: {e.hits} hits`)
		end
		assert(#t.system.attacks == 0)
	end
end

---------------------------------------------------------------- all weapons
function tests.nothing_goes_through_the_ground()
	local hill = function(x) return if x > 7 and x < 9 then 40 else 0 end
	for _, weapon in { "Scythe", "Clock", "Flask", "Boulders", "Revolver", "Boomerang" } do
		local hidden = enemy(13, 0)
		local t = setup({ hidden }, { level = { [weapon] = 1 }, ground = hill })
		t.run(3)
		assert(#t.shown == 0 and hidden.hits == 0, weapon .. " aimed through a hill")
	end
	-- a cut towards somebody else does not go through it either
	local visible, hidden = enemy(3.5, 0), enemy(13, 0)
	local t = setup({ visible, hidden }, { ground = hill })
	t.once()
	assert(visible.hits == 1 and hidden.hits == 0)
end

function tests.scythe_works_on_a_ramp_and_from_a_jump()
	for _, slope in { 40 / 64, -40 / 64 } do
		local ramp = function(x) return x * slope end
		local e = enemy(12, 0, { Position = Vector3.new(12, 12 * slope + 2.5, 0) })
		local t = setup({ e }, { ground = ramp })
		t.once()
		assert(e.hits == 1, "slope " .. slope)
		assert(t.shown[1].direction.Y * slope > 0, "the cut leans the way the ramp goes")
	end
	local e = enemy(9, 0)
	local t = setup({ e })
	t.root.Position = Vector3.new(0, 10, 0)
	t.once()
	assert(e.hits == 1 and t.shown[1].direction.Y < 0)
	near(t.shown[1].direction.Magnitude, 1)
end

function tests.no_enemies_no_attack_and_no_long_wait_for_one()
	local t = setup({}, { level = { Scythe = 1, Clock = 1 } })
	t.run(2)
	assert(#t.shown == 0)
	local e = enemy(8, 0)
	table.insert(t.enemies, e)
	t.run(0.2)
	assert(#t.shown == 2, "attacks at once when somebody comes")
end

function tests.only_weapons_the_player_has()
	local t = setup({ enemy(8, 0) }, { level = {} })
	t.run(3)
	assert(#t.shown == 0)
	t = setup({ enemy(8, 0) }, { level = { Scythe = 1, Clock = 2 } })
	t.run(3)
	local seen = {}
	for _, look in t.shown do
		seen[look.weapon] = (seen[look.weapon] or 0) + 1
		assert(look.owner == OWNER)
	end
	assert(seen.Scythe == 3 and seen.Clock == 3, `{seen.Scythe} {seen.Clock}`)
end

function tests.cooldown_comes_from_the_player()
	local t = setup({ enemy(8, 0) }, { cooldown = function(_, seconds) return seconds / 2 end })
	t.run(6)
	near(#t.shown, 10, 1)
	t = setup({ enemy(8, 0) }, { cooldown = function() return 0 end })
	t.run(2)
	assert(#t.shown <= 11, "there is a limit, whatever the player has")
end

function tests.players_do_not_share_anything()
	local e = enemy(8, 0)
	local t = setup({ e })
	local other = { Position = Vector3.new(16, 3, 0), Parent = "character" }
	t.system:update(DT)
	t.system:fire(OWNER, t.root)
	t.system:fire("other", other)
	t.run(0.5, true)
	assert(e.hits == 2 and #t.shown == 2)
	t.system:clear("other")
	assert(t.system.owners[OWNER] and not t.system.owners.other)
end

function tests.a_new_run_or_leaving_stops_the_attacks()
	for _, weapon in { "Scythe", "Clock", "Flask", "Boulders", "Revolver", "Boomerang" } do
		for _, how in { "clear", "character" } do
			local e = around(0, 9)
			local t = setup({ e }, { level = { [weapon] = 1 } })
			t.step(DT)
			assert(#t.system.attacks == 1)
			if how == "clear" then
				t.system:clear(OWNER)
			else
				t.root.Parent = nil
			end
			t.run(1, true)
			assert(e.hits == 0 and #t.system.attacks == 0, weapon .. " " .. how)
		end
	end
end

function tests.kills_are_final()
	local crowd = {}
	for i = 0, 40 do
		table.insert(crowd, around(i * 23, 4 + i % 7 * 2, { hp = 20 }))
	end
	-- hit() in setup fails on a dead enemy
	local t = setup(crowd, { level = { Scythe = 1, Clock = 1, Boulders = 1, Revolver = 1, Boomerang = 1 }, projectiles = 3 })
	t.run(20)
	for i, e in crowd do
		assert(e.dead, "still alive: " .. i)
	end
	assert(#t.system.attacks == 0)
end

function tests.slow_frames_do_not_skip_enemies()
	for _, dt in { 1 / 15, 0.25, 1 } do
		for _, weapon in { "Scythe", "Clock" } do
			local list = { around(0, 12), around(8, 14), around(-8, 14) }
			local t = setup(list, { level = { [weapon] = 1 } })
			t.step(dt)
			for _ = 1, 20 do
				t.step(dt, true)
			end
			local hits = 0
			for _, e in list do
				assert(e.hits <= 1)
				hits += e.hits
			end
			assert(hits == 3, `{weapon}, {dt} s per frame: {hits} of 3`)
		end
	end
end

function tests.slow_frames_do_not_make_a_puddle_weaker()
	for _, dt in { 1 / 30, 1 / 15, 0.1 } do
		local e = around(0, 9)
		local t = setup({ e }, { level = FLASK })
		t.step(dt)
		for _ = 1, math.ceil(4 / dt) do
			t.step(dt, true)
		end
		near(e.hits, math.ceil(Config.Flask.duration / Config.Flask.tick), 1)
	end
end

function tests.slow_frames_do_not_make_boulders_weaker()
	for _, how in { {}, { cooldown = function() return 0.8 end } } do
		how.level = BOULDERS
		local hits = {}
		for i, dt in { 1 / 60, 1 / 20, 0.1 } do
			local e = around(80, 7)
			local t = setup({ e }, how)
			for _ = 1, math.ceil(8 / dt) do
				t.step(dt)
			end
			hits[i] = e.hits
		end
		assert(math.abs(hits[2] - hits[1]) <= hits[1] * 0.12 + 1 and math.abs(hits[3] - hits[1]) <= hits[1] * 0.2 + 1, table.concat(hits, " "))
	end
end

function tests.numbers_changed_during_the_game_work_at_once()
	local old = Config.Scythe.damage
	local e = enemy(8, 0)
	local t = setup({ e })
	t.once()
	near(e.taken, old)
	Config.Scythe.damage = old + 100
	t.run(0.5)
	Config.Scythe.damage = old
	near(e.taken, 2 * old + 100)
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
table.insert(report, `{#names - failed} of {#names} tests passed`)
print(table.concat(report, "\n"))
return table.concat(report, "\n")
