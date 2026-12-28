-- Checks SSS.BossSummon on a made-up map with cliffs and trees, with a made-up BoneKing: who can start the fight, how many bosses
-- come and where, and what a new run changes.
local CONFIG = require("BossSummonConfig")
local FLAT = Vector3.new(1, 0, 1)
local Motion = require("BossSummonMotion")
local function blow() -- time goes on until the sword hits the rock
	for _, about in DELAYED do
		assert(about[1] == CONFIG.bossAfter)
	end
	local waiting = table.clone(DELAYED)
	table.clear(DELAYED)
	for _, about in waiting do
		about[2]()
	end
end
local extra, clock, trees, heights, alive, bosses, king = 0, 0, {}, {}, {}, {}, nil
local TILE, TILES = 64, 20
local HALF = TILE * TILES / 2
MODULES.BossTotems = function()
	return { extraBosses = function() return extra end }
end
MODULES.BoneKing = function()
	return { spawn = function(position, index, total)
		return king(position, index, total)
	end }
end
local function height(x, z)
	if math.max(math.abs(x), math.abs(z)) >= HALF then
		return 0
	end
	return heights[(x + HALF) // TILE * 100 + (z + HALF) // TILE]
end
local function free(x, z, radius)
	if math.max(math.abs(x), math.abs(z)) + radius + 9 >= HALF then
		return false
	end
	for _, tree in trees do
		if (tree - Vector3.new(x, 0, z)).Magnitude < radius + 3 then
			return false
		end
	end
	return true
end
local function things(name, count)
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = workspace
	for _ = 1, count do
		local part = Instance.new("Part")
		local x, z = math.random(-600, 600), math.random(-600, 600)
		part.Position = Vector3.new(x, height(x, z), z)
		part.Parent = folder
	end
end
local function start(hilly: boolean): any
	workspace:ClearAllChildren()
	loaded.BossSummon = nil
	find.BoneKing = "BoneKing"
	extra, clock, trees, bosses, alive = 0, 100, {}, {}, {}
	table.clear(DELAYED)
	for i = 0, TILES - 1 do
		for j = 0, TILES - 1 do -- hills of 4 x 4 tiles
			heights[i * 100 + j] = if hilly then ((i // 4 * 7 + j // 4 * 3) % 3) * 40 else 0
		end
	end
	if hilly then
		for i = 1, 247 do
			trees[i] = Vector3.new(math.random(-600, 600), 0, math.random(-600, 600))
		end
	end
	things("Skrzynki", if hilly then 50 else 0)
	things("Vases", if hilly then 75 else 0)
	things("Totems", if hilly then 4 else 0)
	king = function(position, index, total)
		table.insert(bosses, { at = position, index = index, total = total })
		return true
	end
	return require("BossSummon").start({
		mayOpen = function(player) return alive[player] == true end,
		height = height, free = free, tile = TILE, tiles = TILES, now = function() return clock end,
	})
end
local function box(): any
	local all = workspace.BossSummon:GetChildren()
	assert(#all == 1, #all .. " summoners")
	return all[1]
end
local function state()
	assert(box().Button.ProximityPrompt.Enabled == (box():GetAttribute("State") == "ready"), "the button")
	return box():GetAttribute("State")
end
local function player(away: number?): any -- so far from the button
	local character = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Position = box().Button.WorldPosition + Vector3.new(away or 6, 0, 0)
	root.Parent = character
	local result = { Character = character }
	alive[result] = true
	return result
end
-- everything that has to be true about the places of bosses
local function check(count)
	assert(#bosses == count, #bosses .. " bosses, not " .. count)
	local middle = box().Position
	for i, boss in bosses do
		assert(boss.index == i and boss.total == count, "index and total")
		local x, z = boss.at.X, boss.at.Z
		assert(boss.at.Y == height(x, z), "not on the ground")
		assert(free(x, z, 12), "a tree or the edge of the map")
		for dx = -12, 12, 3 do
			for dz = -12, 12, 3 do
				assert(height(x + dx, z + dz) == boss.at.Y, "a cliff")
			end
		end
		assert(((boss.at - middle) * FLAT).Magnitude >= 25.9, "in the summoner")
		for k = 1, i - 1 do
			assert(((boss.at - bosses[k].at) * FLAT).Magnitude >= 29.99, "two bosses too near")
		end
		for _, name in { "Skrzynki", "Vases", "Totems" } do
			for _, thing in workspace[name]:GetChildren() do
				assert(((thing.Position - boss.at) * FLAT).Magnitude >= 12, "in " .. name)
			end
		end
	end
end

local tests = {}
function tests.numbers_fit_the_boss()
	assert(CONFIG.bossRoom >= 12 and CONFIG.bossApart >= 30 and CONFIG.bossFrom >= 11 + 8)
	assert(CONFIG.bossRoom * 2 < TILE and CONFIG.clear * 2 < TILE) -- otherwise corners are not enough
end
function tests.two_clicks_at_once_start_it_once()
	local run = start(false)
	local first, second = player(), player()
	king = function(position, index, total)
		run.click(second) -- comes while the boss is still being made
		assert(state() == "summoning")
		table.insert(bosses, { at = position, index = index, total = total })
		return true
	end
	assert(state() == "ready")
	run.click(first)
	run.click(second)
	assert(state() == "summoning" and #bosses == 0 and #DELAYED == 1, "the boss does not wait for the sword")
	assert(box():GetAttribute("ClickedAt"))
	clock += 1.05
	run.click(first) -- in the middle of the animation
	assert(#DELAYED == 1, "started twice")
	blow()
	clock += 10
	run.click(first)
	assert(#DELAYED == 0)
	assert(state() == "used")
	check(1)
end
function tests.too_far_dead_or_without_a_character()
	local run = start(false)
	run.click(player(CONFIG.openDistance + CONFIG.farther + 1))
	local dead = player()
	alive[dead] = false
	run.click(dead)
	local nobody = {} :: any
	alive[nobody] = true
	run.click(nobody)
	assert(state() == "ready" and #bosses == 0)
	assert(#DELAYED == 0)
	run.click(player(CONFIG.openDistance + CONFIG.farther - 1))
	blow()
	assert(state() == "used" and #bosses == 1)
end
function tests.no_boss_gives_the_summoner_back()
	local run = start(false)
	local one = player()
	local asked = 0
	local function try(what)
		local before = asked
		clock += 0.5
		run.click(one) -- too soon after the last one
		assert(asked == before, "too often")
		clock += 1
		king = what
		run.click(one)
		assert(state() == "summoning")
		blow()
		assert(state() == "ready", "it is used up")
	end
	find.BoneKing = nil
	run.click(one)
	blow()
	assert(state() == "ready")
	find.BoneKing = "BoneKing"
	try(function() asked += 1 return false end)
	try(function() asked += 1 return nil end)
	try(function() asked += 1 error("a mistake in the boss") end)
	assert(asked == 3)
	extra, clock = 4, clock + 2
	king = function(_, index) return index == 3 end -- one of five is enough
	run.click(one)
	blow()
	assert(state() == "used")
end
function tests.totems_count_at_the_click()
	for _, totems in { 0, 4 } do
		local run = start(false)
		extra = totems
		run.click(player())
		extra = 2 -- a totem clicked later does not count any more
		blow()
		check(1 + totems)
	end
end
function tests.a_new_run_starts_again()
	local run = start(false)
	local one = player()
	run.click(one)
	blow()
	local old = box()
	run.newRun()
	assert(box() ~= old and state() == "ready")
	local again = player()
	run.click(again)
	blow()
	assert(state() == "used" and #bosses == 2)
	-- everybody dies while the sword is still in the air
	run.newRun()
	run.click(player())
	run.newRun()
	local new = player()
	blow()
	assert(#bosses == 2 and state() == "ready", "a boss of the last run")
	run.click(new)
	workspace.BossSummon:ClearAllChildren() -- and when it has gone away
	blow()
	assert(#bosses == 2)
	-- or while bosses are being made
	run.newRun()
	local count = 0
	extra = 4
	king = function()
		count += 1
		run.newRun()
		return true
	end
	run.click(player())
	blow()
	assert(count == 1 and state() == "ready", "the old fight touched the new summoner")
end
function tests.random_maps_with_cliffs_trees_and_chests()
	for _ = 1, 40 do
		local run = start(true)
		extra = 4
		local at = box().Position
		assert(free(at.X, at.Z, CONFIG.clear))
		local x, z = at.X % TILE - TILE / 2, at.Z % TILE - TILE / 2
		assert(math.sqrt(x * x + z * z) >= CONFIG.fromStart, "where players start")
		for _, name in { "Skrzynki", "Vases", "Totems" } do
			for _, thing in workspace[name]:GetChildren() do
				assert(((thing.Position - at) * FLAT).Magnitude >= CONFIG.clear, "next to something from " .. name)
			end
		end
		run.click(player())
		blow()
		check(5)
	end
end

function tests.the_sword_moves_without_jumps_and_goes_dark()
	assert(math.abs(CONFIG.bossAfter - Motion.HIT) < 0.1, "the boss does not come with the blow")
	local reach = math.max(Motion.SIZE.X, Motion.SIZE.Z) / 2
	assert(CONFIG.openDistance > reach + 4 and 12 * 2 < TILE)
	local before = Motion.values(nil, 0)
	for t = 0, 4, 1 / 120 do
		local now = Motion.values(t, t)
		assert(math.abs(now.y - before.y) < 0.35 and math.abs(now.tilt - before.tilt) < 0.01, "a jump at " .. t)
		for i = 1, 8 do
			local a, b = Motion.pebble(i, before.fall, 0), Motion.pebble(i, now.fall, 0)
			assert((a.Position - b.Position).Magnitude < 0.3 and b.Y > 0.05, "pebble " .. i .. " at " .. t)
		end
		for i = 1, 3 do -- they go out from the top to the bottom
			assert(t < Motion.HIT or now["sign" .. i] >= now["sign" .. i + 1])
		end
		before = now
	end
	for _, t in { Motion.DONE, 100, math.huge } do
		local v = Motion.values(t, 5)
		for _, name in { "sign1", "sign2", "sign3", "sign4", "crack1", "crack2", "crack3", "crack4", "eye", "jewel", "pillar", "light" } do
			assert(v[name] == 0, name .. " still shines")
		end
		assert(math.abs(v.y - 0.2) < 1e-6 and v.x == 0 and math.abs(v.tilt - 0.13) < 1e-6 and v.fall == 1)
		assert(not Motion.wave(t) and not Motion.flash(t))
	end
	local ready = Motion.values(nil, 3)
	for _, name in { "sign1", "sign4", "crack1", "crack2", "eye", "jewel", "pillar", "light" } do
		assert(ready[name] > 0.4, name .. " is dark before the click")
	end
end

local names, failed, report = {}, 0, {}
for name in tests do
	table.insert(names, name)
end
table.sort(names)
for _, name in names do
	local ok, message = xpcall(tests[name], function(problem)
		return tostring(problem) .. "\n" .. debug.traceback()
	end)
	table.insert(report, (if ok then "ok    " else "FAIL  ") .. name .. (if ok then "" else ": " .. tostring(message)))
	failed += if ok then 0 else 1
end
table.insert(report, `{#names - failed} of {#names} tests passed`)
return table.concat(report, "\n")
