-- Tests of ServerScriptService.Weapons outside Roblox. Run: testy/run.sh (it puts the modules in front of this file).
local OWNER = "player"
local DT = 1 / 60

local function enemy(x, z, hp, y)
	return { Position = Vector3.new(x, y or 1.5, z), Parent = "world", hp = hp or 1e9, hits = 0, taken = 0 }
end

-- same rules as Moby.wPromieniu and Moby.obrazenia, enemies are 2.5 studs wide.
-- drawn = what the players were told to draw: [id] = { looks = list of looks, hidden = how many times it was hidden }
local function setup(enemies, ground)
	local drawn = {}
	local world = {
		show = function(id, look)
			drawn[id] = drawn[id] or { looks = {}, hidden = 0 }
			assert(drawn[id].hidden == 0, "changed after it was hidden")
			table.insert(drawn[id].looks, look)
		end,
		hide = function(id)
			drawn[id].hidden += 1
		end,
		groundHeight = ground or function()
			return 0
		end,
		enemiesInRadius = function(p, radius)
			local result = {}
			for _, e in enemies do
				if e.Parent and (e.Position - p).Magnitude <= radius + 1.25 then
					table.insert(result, e)
				end
			end
			return result
		end,
		damage = function(e, amount, owner)
			assert(owner == OWNER, "wrong owner")
			assert(e.Parent, "hit a dead enemy")
			e.hits += 1
			e.taken += amount
			e.hp -= amount
			if e.hp <= 0 then
				e.Parent = nil
				return true
			end
			return false
		end,
	}
	return Weapons.new(world), { Position = Vector3.new(0, 3.5, 0), Parent = "character" }, drawn
end

local function run(system, seconds)
	for _ = 1, math.round(seconds / DT) do
		system:update(DT)
	end
end

local function near(a, b)
	assert(math.abs(a - b) < 1e-6, `expected {b}, got {a}`)
end

local wall = function(x) -- a hill between x = 8 and x = 12
	return if x > 8 and x < 12 then 40 else 0
end

local tests = {}

function tests.config_is_complete()
	local n = 0
	for id, c in Weapons.Config do
		n += 1
		assert(#c.name > 0 and #c.description > 0 and c.cooldown > 0 and c.damage > 0, id)
		for key, value in c do
			assert(type(value) ~= "table" or #value == 5, id .. "." .. key .. " needs 5 levels")
		end
	end
	assert(n == 10, "expected 10 weapons")
end

function tests.every_weapon_hits_on_every_level_and_ends()
	for id, c in Weapons.Config do
		for level = 1, 5 do
			local near1, near2 = enemy(6, 0), enemy(7, 1)
			local system, root = setup({ near1, near2 })
			if id == "SpikeMine" then
				root.Position = Vector3.new(6, 3.5, 0)
			end
			assert(system:fire(id, OWNER, root, c.damage, level), id)
			run(system, 25)
			assert(near1.hits + near2.hits > 0, id .. " hit nobody on level " .. level)
			assert(#system.objects == 0, id .. " left objects")
		end
	end
end

function tests.nothing_goes_through_the_ground()
	for _, id in { "Boomerang", "Spear", "ScatterShot", "Seeker", "SparkChain", "AcidFlask", "Turret" } do
		local hidden = enemy(16, 0)
		local system, root = setup({ hidden }, wall)
		assert(system:fire(id, OWNER, root, 1, 5) == (id == "Turret"), id .. " aimed through a hill")
		run(system, 10)
		assert(hidden.hits == 0, id)
	end
	-- already flying shots stop on the hill too
	for _, id in { "Boomerang", "Spear", "ScatterShot" } do
		local visible, hidden = enemy(5, 0), enemy(16, 0)
		local system, root = setup({ visible, hidden }, wall)
		system:fire(id, OWNER, root, 1, 1)
		run(system, 5)
		assert(visible.hits > 0 and hidden.hits == 0, id)
	end
end

function tests.no_enemies_no_shot()
	for id in Weapons.Config do
		local system, root = setup({})
		local always = id == "OrbitStones" or id == "SpikeMine" or id == "Turret"
		assert(system:fire(id, OWNER, root, 1, 1) == always, id)
	end
end

function tests.boomerang_hits_twice()
	local e = enemy(15, 0)
	local system, root = setup({ e })
	system:fire("Boomerang", OWNER, root, 9, 1)
	run(system, 5)
	assert(e.hits == 2)
end

function tests.spear_stops_after_pierce_limit()
	for level, pierce in Weapons.Config.Spear.pierce do
		local list = {}
		for i = 1, 10 do
			list[i] = enemy(i * 5, 0)
		end
		local system, root = setup(list)
		system:fire("Spear", OWNER, root, 1, level)
		run(system, 3)
		assert(list[pierce].hits == 1 and list[pierce + 1].hits == 0, "level " .. level)
	end
end

function tests.a_near_enemy_does_not_send_shots_into_the_ground()
	-- low (slime) and tall (skeleton) enemies, the first one right next to the player
	for _, firstHeight in { 1, 2.5 } do
		local first, last = enemy(4, 0, nil, firstHeight), enemy(65, 0, nil, 1)
		local system, root = setup({ first, last })
		system:fire("Spear", OWNER, root, 1, 1)
		run(system, 3)
		assert(first.hits == 1 and last.hits == 1, "spear")

		first, last = enemy(4, 0, nil, firstHeight), enemy(28, 0, nil, 1)
		system, root = setup({ first, last })
		system:fire("Boomerang", OWNER, root, 1, 1)
		run(system, 3)
		assert(first.hits == 2 and last.hits == 2, "boomerang")
	end
end

function tests.shots_go_up_a_ramp_and_reach_enemies_on_top_of_others()
	local ramp = function(x)
		return math.max(0, x) * 40 / 64
	end
	local list = {}
	for i = 1, 4 do
		list[i] = enemy(i * 12, 0, nil, ramp(i * 12) + 1.2)
	end
	local system, root = setup(list, ramp)
	system:fire("Spear", OWNER, root, 1, 1)
	run(system, 3)
	for i = 1, 4 do
		assert(list[i].hits == 1, "ramp " .. i)
	end
	for _, id in { "Spear", "Boomerang", "ScatterShot" } do
		local high = enemy(8, 0, nil, 9)
		system, root = setup({ high })
		system:fire(id, OWNER, root, 1, 1)
		run(system, 3)
		assert(high.hits > 0, id)
	end
end

function tests.scatter_does_more_up_close()
	local close, far = enemy(3, 0), enemy(18, 0)
	for _, e in { close, far } do
		local system, root = setup({ e })
		system:fire("ScatterShot", OWNER, root, 1, 1)
		run(system, 2)
	end
	assert(close.hits > far.hits and far.hits >= 1, `{close.hits} {far.hits}`)
end

function tests.seeker_takes_farthest_and_retargets()
	local close, far, next_ = enemy(5, 0), enemy(40, 0), enemy(40, 12)
	local system, root = setup({ close, far, next_ })
	next_.Position = Vector3.new(38, 1.5, 5)
	system:fire("Seeker", OWNER, root, 1, 1)
	run(system, 0.8)
	far.Parent = nil -- somebody else killed it
	run(system, 5)
	assert(close.hits == 0 and far.hits == 0 and next_.hits == 1)

	local only = enemy(40, 0)
	system, root = setup({ only })
	system:fire("Seeker", OWNER, root, 1, 1)
	run(system, 0.1)
	only.Parent = nil
	run(system, 0.1)
	assert(#system.objects == 0, "a seeker without a target should disappear")
end

function tests.chain_jumps_with_falloff_and_never_repeats()
	local list = {}
	for i = 1, 6 do
		list[i] = enemy(i * 8, 0)
	end
	local system, root = setup(list)
	system:fire("SparkChain", OWNER, root, 10, 1)
	near(list[1].taken, 10)
	near(list[4].taken, 10 * 0.85 ^ 3)
	assert(list[5].hits == 0)
end

function tests.orbit_follows_player_and_does_not_stack()
	local e = enemy(107, 0)
	local system, root = setup({ e })
	system:fire("OrbitStones", OWNER, root, 1, 1)
	root.Position = Vector3.new(100, 3.5, 0)
	run(system, 1)
	system:fire("OrbitStones", OWNER, root, 1, 1)
	assert(#system.objects == 1)
	run(system, 2.5)
	assert(#system.objects == 1, "second attack should extend the first")
	assert(e.hits >= 5 and e.hits <= 7, tostring(e.hits))
	run(system, 1)
	assert(#system.objects == 0)
end

function tests.orbit_hits_enemies_that_touch_the_player()
	local e = enemy(2.8, 0)
	local system, root = setup({ e })
	system:fire("OrbitStones", OWNER, root, 1, 1)
	run(system, 4)
	assert(e.hits >= 4, tostring(e.hits))
end

function tests.stones_go_along_a_ramp()
	for _, slope in { 40 / 64, -40 / 64, 40 / 128 } do
		local ramp = function(x) return x * slope end
		local uphill, downhill = enemy(5, 0, nil, ramp(5) + 1.2), enemy(-5, 0, nil, ramp(-5) + 1.2)
		local system, root = setup({ uphill, downhill }, ramp)
		system:fire("OrbitStones", OWNER, root, 1, 1)
		for _ = 1, 170 do
			system:update(DT)
			for _, p in system.objects[1].positions do
				near(p.Y - ramp(p.X), 2) -- the root in these tests is 3.5 above the ground
			end
		end
		assert(uphill.hits > 3 and downhill.hits > 3, uphill.hits .. " " .. downhill.hits)
	end
end

function tests.small_avatars_can_fight()
	for _, id in { "Spear", "Boomerang", "OrbitStones", "AcidFlask" } do
		local e = enemy(5, 0)
		local system, root = setup({ e })
		root.Position = Vector3.new(0, 1.2, 0)
		assert(system:fire(id, OWNER, root, 1, 1), id)
		run(system, 5)
		assert(e.hits > 0, id)
		assert(#system.objects == 0, id .. " never ends")
	end
end

function tests.stones_do_not_climb_a_cliff()
	local cliff = function(x) return if x > 3 then 40 elseif x < -3 then -40 else 0 end
	local onTop, below = enemy(5, 0, nil, 41.2), enemy(-5, 0, nil, -38.8)
	local inside = enemy(5, 0, nil, 2)
	local system, root = setup({ onTop, below, inside }, cliff)
	system:fire("OrbitStones", OWNER, root, 1, 1)
	for _ = 1, 170 do
		system:update(DT)
		for _, p in system.objects[1].positions do
			near(p.Y, 2)
		end
	end
	assert(onTop.hits + below.hits + inside.hits == 0, "hit through a cliff")
end

function tests.more_stones_mean_more_hits()
	local hits = {}
	for _, level in { 1, 3, 5 } do
		local e = enemy(Weapons.Config.OrbitStones.orbitRadius, 0)
		local system, root = setup({ e })
		system:fire("OrbitStones", OWNER, root, 1, level)
		run(system, 4)
		table.insert(hits, e.hits)
	end
	assert(hits[1] < hits[2] and hits[2] < hits[3], table.concat(hits, " "))
end

function tests.mines_wait_and_have_a_limit()
	local system, root = setup({})
	local max = Weapons.Config.SpikeMine.maxActive
	for _ = 1, max + 4 do
		system:fire("SpikeMine", OWNER, root, 1, 1)
		run(system, 0.1)
	end
	assert(#system.objects == max)
end

function tests.acid_ticks()
	local e = enemy(10, 0)
	local system, root = setup({ e })
	system:fire("AcidFlask", OWNER, root, 4, 1)
	run(system, 0.5)
	assert(e.hits == 0, "still flying")
	run(system, 5)
	assert(e.hits == 6 and e.taken == 24)
end

function tests.meteor_picks_the_crowd()
	local alone = enemy(5, 0)
	local list = { alone }
	for i = 1, 5 do
		list[i + 1] = enemy(-30, i)
	end
	local system, root = setup(list)
	system:fire("Meteor", OWNER, root, 40, 1)
	run(system, 2)
	assert(alone.hits == 0)
	for i = 2, 6 do
		assert(list[i].hits == 1)
	end
end

function tests.turret_stays_and_limit_is_two()
	local e = enemy(10, 0)
	local system, root = setup({ e })
	for _ = 1, 3 do
		system:fire("Turret", OWNER, root, 1, 1)
	end
	system:update(DT)
	root.Position = Vector3.new(500, 3.5, 0)
	run(system, 7)
	local c = Weapons.Config.Turret
	local shots = 2 * math.ceil(c.duration / c.shotEvery[1]) -- 2 turrets, not 3
	assert(e.hits <= shots and e.hits >= shots - 2, tostring(e.hits))
end

function tests.kills_clear_and_leaving()
	for id in Weapons.Config do
		local list = {}
		for i = 1, 20 do
			list[i] = enemy(3 + i % 5, i % 4, 1)
		end
		local system, root = setup(list)
		for _ = 1, 5 do
			system:fire(id, OWNER, root, 5, 5) -- damage() above fails on a dead enemy
			run(system, 0.3)
		end
		system:fire(id, OWNER, root, 5, 5)
		system:clear(OWNER)
		system:update(DT)
		assert(#system.objects == 0, id)
		system:fire("SpikeMine", OWNER, root, 5, 5)
		root.Parent = nil
		system:update(DT)
		assert(#system.objects == 0, id)
	end
end

function tests.players_are_told_what_to_draw()
	for _, id in { "Spear", "Boomerang", "OrbitStones", "AcidFlask" } do
		local system, root, drawn = setup({ enemy(12, 0) })
		system:fire(id, OWNER, root, 1, 1)
		local _, first = next(drawn)
		assert(first and first.looks[1].weapon == id and first.looks[1].owner == OWNER, id .. " is not drawn")
		run(system, 10)
		for _, d in drawn do
			assert(d.hidden == 1, id .. " was hidden " .. d.hidden .. " times")
			assert(#d.looks == (if id == "Boomerang" then 2 else 1), id)
		end
	end

	local system, root, drawn = setup({ enemy(12, 0) })
	system:fire("Boomerang", OWNER, root, 1, 1)
	run(system, 5)
	assert(drawn[1].looks[2].back == true, "the players don't know that the boomerang turned back")

	system, root, drawn = setup({})
	system:fire("OrbitStones", OWNER, root, 1, 1)
	run(system, 1)
	system:fire("OrbitStones", OWNER, root, 1, 3)
	assert(#drawn[1].looks == 2 and drawn[1].looks[2].count == 4 and not drawn[2], "a better ring is the same ring")
	system:clear(OWNER)
	system:update(DT)
	assert(drawn[1].hidden == 1)
end

function tests.a_puddle_lies_on_the_ground()
	local function up(ground, x)
		local system, root, drawn = setup({ enemy(x, 0, nil, ground(x) + 1.2) }, ground)
		assert(system:fire("AcidFlask", OWNER, root, 1, 1))
		near(drawn[1].looks[1].position.Y, ground(x))
		return drawn[1].looks[1].up
	end
	near(up(function() return 0 end, 10).Y, 1)
	local ramp = up(function(x) return math.max(0, x) * 40 / 64 end, 10)
	near(ramp.X / ramp.Y, -40 / 64)
	near(up(function(x) return if x > 10.5 then -40 else 0 end, 10).Y, 1) -- at the edge of a cliff it stays flat
end

function tests.the_quiver_adds_projectiles()
	for _, id in { "Spear", "Boomerang", "AcidFlask" } do
		local system, root = setup({ enemy(10, 0), enemy(0, 12), enemy(-14, 0) })
		system:fire(id, OWNER, root, 1, 1, 1)
		assert(#system.objects == 2, id)
	end
end

function tests.slow_frames_do_not_skip_enemies()
	for _, id in { "Spear", "Boomerang", "ScatterShot", "Seeker" } do
		local e = enemy(12, 0)
		local system, root = setup({ e })
		system:fire(id, OWNER, root, 1, 1)
		for _ = 1, 20 do
			system:update(0.25)
		end
		assert(e.hits > 0, id)
	end
end

local failed = 0
for name, test in tests do
	local ok, message = pcall(test)
	print((if ok then "ok    " else "FAIL  ") .. name .. (if ok then "" else ": " .. tostring(message)))
	if not ok then
		failed += 1
	end
end
assert(failed == 0, failed .. " tests failed")
