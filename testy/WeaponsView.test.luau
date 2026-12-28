-- Tests of when the weapons are seen (StarterPlayerScripts.WeaponsView). How to run them: testy/studio.sh WeaponsView (it puts
-- the drawing modules in front of this file). Models, pictures and particles are made up, so nothing appears in the place.
local DT = 1 / 60
local models: { any }, flats: { any } = {}, {} -- everything the weapons have made in this test

function MODULES.Art()
	local function thing(list)
		local new = { visible = true, scale = 1, trail = { Lifetime = 0, Clear = function() end }, part = { Destroy = function() end } } :: any
		new.part.Destroy = function()
			table.remove(list, table.find(list, new))
		end
		table.insert(list, new)
		return new
	end
	return {
		model = function(name)
			local new = thing(models)
			new.name = name
			new.visible = string.sub(name, -5) ~= "Track" -- a part that nobody sees
			return new
		end,
		flat = function()
			local new = thing(flats)
			new.visible = false
			return new
		end,
		show = function(model, visible)
			model.visible = visible
		end,
		shine = function(model, on)
			model.shines = on
		end,
		glow = function() end,
		scale = function() end,
		frame = function(flat, frame)
			flat.visible = frame ~= nil
		end,
		place = function(model, frame, scale)
			assert(scale > 0, "a model without size")
			model.scale, model.frame, model.at = scale, frame, frame.Position
			return frame
		end,
	}
end
function MODULES.Effects()
	return { emit = function() end }
end
local Scythe, Spear, Flask = require("Scythe"), require("Spear"), require("Flask")
local Boulders, Revolver, Boomerang = require("Boulders"), require("Revolver"), require("Boomerang")
Boulders.map = Instance.new("Folder") -- no floor: then it is 3 studs under the player
Boulders.map.Parent = Instance.new("Folder")

-- a new one has no models left from another test
local function newFlying(): any
	loaded.Flying = nil
	local Flying = require("Flying")
	Flying.load()
	return Flying
end
local function seen(): number
	local count = 0
	for _, list in { models, flats } do
		for _, one in list do
			count += if one.visible then 1 else 0
		end
	end
	return count
end
local AT = Vector3.new(10, 3, 5) -- the player
local function move() end
local function cut(more): any
	local look = { direction = Vector3.xAxis, side = 1, size = 1, time = 0.16, arc = math.rad(156) }
	for key, value in more or {} do
		look[key] = value
	end
	return look
end
local function stab(count: number): any
	local spears = {}
	for i = 1, count do
		spears[i] = { direction = CFrame.Angles(0, i, 0).LookVector, offset = Vector3.zero }
	end
	return { reach = 16, time = 0.1, spears = spears }
end
local function ring(more): any
	local look = { count = 2, angle = 1, spin = 4, orbit = 7, size = 1, time = 2, goesOn = false, stays = false }
	for key, value in more or {} do
		look[key] = value
	end
	return look
end
-- draws until nothing is seen and returns the seconds it took
local function untilGone(draw: () -> (), limit: number?): number
	for frame = 1, (limit or 2) * 60 do
		draw()
		if seen() == 0 then
			return frame * DT
		end
	end
	error("it is still seen")
end

local tests = {}

function tests.a_scythe_is_seen_only_during_a_cut()
	local scythe = Scythe.new()
	local function draw()
		scythe:update(DT, AT, move)
	end
	draw()
	assert(seen() == 0, "before the first cut")
	for _ = 1, 3 do
		scythe:attack(cut(), true)
		draw()
		assert(models[1].visible, "in the first frame of a cut")
		local seconds = untilGone(draw)
		assert(seconds > 0.16 and seconds < 0.5, `seen for {seconds} s`)
		for _ = 1, 30 do
			draw()
			assert(seen() == 0, "between the cuts")
		end
	end
end

-- "Size" of the owner of the game: the same angle, only a longer reach. Nothing of the scythe may fly behind the player.
function tests.a_bigger_scythe_reaches_further_in_the_same_angle()
	local POINT = Vector3.new(-9.8, 0.4, 0) -- of the blade, in the space of the model
	-- in every frame: how far the point is past the direction of the cut (degrees) and how far from the player
	local function flight(size: number, side: number): ({ number }, { number })
		local scythe, angles, distances = Scythe.new(), {}, {}
		scythe:attack(cut({ size = size, side = side }), true)
		repeat
			scythe:update(DT, AT, move)
			local model = scythe.model
			local to = model.frame * (POINT * model.scale) - AT
			table.insert(angles, -side * math.deg(math.atan2(to.Z, to.X)))
			table.insert(distances, Vector2.new(to.X, to.Z).Magnitude)
		until not model.visible
		return angles, distances
	end
	for _, side in { 1, -1 } do
		local angles, distances = flight(1, side)
		assert(math.max(table.unpack(angles)) > 78 and math.max(table.unpack(angles)) < 85, math.max(table.unpack(angles)))
		for _, size in { 1.5, 3 } do
			local bigger, further = flight(size, side)
			assert(#bigger == #angles and math.abs(math.max(table.unpack(bigger)) - math.max(table.unpack(angles))) < 0.01)
			for frame = 4, 12 do -- it has its whole size
				assert(math.abs(bigger[frame] - angles[frame]) < 0.01, `size {size}, frame {frame}: {bigger[frame]} degrees, not {angles[frame]}`)
				assert(math.abs(further[frame] - distances[frame] * size) < 0.01, `size {size}, frame {frame}: {further[frame]} studs`)
			end
		end
	end
end

function tests.spears_are_seen_only_during_a_stab()
	local spear = Spear.new()
	local function draw()
		spear:update(DT, AT, move)
	end
	draw()
	assert(seen() == 0, "before the first stab")
	for _, count in { 1, 4, 2 } do
		spear:attack(stab(count), true)
		draw()
		assert(seen() == count and #models == count, `{seen()} of {count} spears`)
		local seconds = untilGone(draw)
		assert(seconds > 0.1 and seconds < 0.5, `seen for {seconds} s`)
		for _, one in models do
			assert(not one.shines, "its light stays")
		end
		draw()
		assert(seen() == 0, "between the stabs")
	end
end

function tests.what_was_thrown_is_seen_only_in_the_air()
	local Flying = newFlying()
	local function draw()
		Flying.update(DT, move)
	end
	for id = 1, 4, 2 do
		local thrown = {}
		for i = 0, 1 do
			thrown[i + 1] = { id = id + i, points = { AT, AT + Vector3.new(34, 0, 0) } }
		end
		Flying.throw({ weapon = "Shuriken", speed = 82, size = 1.5, thrown = thrown })
		draw()
		assert(seen() == 2 and #models == 2, "in the first frame of a throw")
		assert((models[1].at - AT).Magnitude < 2 and models[1].scale < 0.5, "it does not come out of the player")
		for _ = 1, 6 do
			draw()
		end
		assert(math.abs(models[1].scale - 1.5) < 1e-6, "it has not grown")
		Flying.news({ bounces = {}, stops = { id, 20 } }) -- the first one has hit somebody
		untilGone(draw)
	end
end

function tests.a_flask_is_seen_in_the_air_and_its_puddle_as_long_as_it_hurts()
	Flask.load()
	local function draw()
		Flask.update(DT, move)
	end
	for _ = 1, 2 do -- the second time with the same models
		Flask.attack({
			radius = 9, flightTime = 0.5, time = 2,
			flasks = {
				{ position = AT + Vector3.new(15, -3, 0), up = Vector3.yAxis, delay = 0 },
				{ position = AT + Vector3.new(0, -3, 12), up = Vector3.yAxis, delay = 0.1 },
			},
		}, AT)
		draw()
		assert(seen() == 2 and #models == 4, "the first flask with its glass, the second one waits")
		for _, model in models do
			assert(not model.visible or (model.at - AT).Magnitude < 4, "it does not come out of the player")
		end
		for _ = 1, 10 do
			draw()
		end
		assert(seen() == 4, "both in the air")
		for _ = 1, 50 do -- 0.4 s after the second one has broken
			draw()
		end
		for _, model in models do
			assert(not model.visible, "a flask that has broken")
		end
		assert(seen() == 2, "only two puddles")
		local seconds = 61 * DT + untilGone(draw, 3)
		assert(seconds > 2.6 and seconds < 3.4, `seen for {seconds} s`)
	end
end

-- the stones and not what draws the torn soil
local function stones(): { any }
	local list = {}
	for _, model in models do
		if model.name == "Boulder" then
			table.insert(list, model)
		end
	end
	return list
end
local function far(model): number
	return ((model.at - AT) * Vector3.new(1, 0, 1)).Magnitude
end

function tests.boulders_are_seen_only_while_they_roll()
	local boulders = Boulders.new()
	local function draw()
		boulders:update(DT, AT, move)
	end
	draw()
	assert(seen() == 0, "before the first attack")
	for _, count in { 2, 5, 3 } do
		boulders:attack(ring({ count = count }), true)
		draw()
		assert(seen() == count and #stones() == count, `{seen()} of {count} stones`)
		for _, stone in stones() do
			assert(stone.at.Y < AT.Y - 3, "it does not come out of the ground")
		end
		for _ = 1, 30 do
			draw()
		end
		local angles = {}
		for i, stone in stones() do
			assert(math.abs(far(stone) - 7) < 0.01 and math.abs(stone.at.Y - (AT.Y - 3 + 1.75)) < 0.01, "it is not on its circle")
			angles[i] = math.atan2(stone.at.Z - AT.Z, stone.at.X - AT.X)
			local wanted = 1 + 4 * 31 * DT + (i - 1) / count * 2 * math.pi
			assert(math.abs((angles[i] - wanted + math.pi) % (2 * math.pi) - math.pi) < 0.01, "it is not where SSS.Weapons has it")
		end
		local seconds = 31 * DT + untilGone(draw, 3)
		assert(math.abs(seconds - 2) < 0.05, `seen for {seconds} s`)
		for _, model in models do
			assert(not model.shines, "it still tears up the ground")
		end
		draw()
		assert(seen() == 0, "between the attacks")
	end
end

function tests.fast_boulders_roll_on_and_make_room_for_more()
	local boulders = Boulders.new()
	local last, frames = {}, 0
	local function draw()
		boulders:update(DT, AT, move)
		frames += 1
		for _, stone in stones() do
			local at = last[stone]
			assert(not at or (stone.at - at).Magnitude < 1.6, "it jumps")
			last[stone] = stone.at
		end
	end
	boulders:attack(ring({ stays = true, time = 1 }), true)
	for _ = 1, 66 do -- the next attack is a little late
		draw()
		assert(seen() == 2)
	end
	boulders:attack(ring({ stays = true, time = 1, goesOn = true, count = 3, angle = 1 + 4 }), true)
	for _ = 1, 60 do
		draw()
		assert(seen() == 3)
	end
	local a, b, c = stones()[1].at, stones()[2].at, stones()[3].at
	assert(math.abs((a - b).Magnitude - (b - c).Magnitude) < 0.05 and math.abs((a - b).Magnitude - (a - c).Magnitude) < 0.05, "uneven gaps")
	-- no attack follows
	local seconds = untilGone(draw)
	assert(seconds > 0.3 and seconds < 1, `seen for {seconds} s more`)
end

-- in a pause nothing moves, and it does not come again and again
function tests.boulders_wait_in_a_pause()
	local boulders, clouds = Boulders.new(), 0
	loaded.Effects.emit = function() clouds += 1 end
	boulders:attack(ring(), true)
	for _ = 1, 20 do
		boulders:update(0, AT, move)
	end
	loaded.Effects.emit = function() end
	assert(clouds <= 4, `{clouds} clouds of dust`)
	assert(seen() == 2)
end

local BARREL = Vector3.new(0, 1.2, 0) -- above the middle of the player
local function angle(a: Vector3, b: Vector3): number
	return math.deg(math.acos(math.clamp(a:Dot(b), -1, 1)))
end
-- the parts of the gun, without bullets
local function guns(): number
	local count = 0
	for _, model in models do
		count += if model.visible and model.name == "Revolver" then 1 else 0
	end
	return count
end

function tests.there_is_one_revolver_and_it_is_seen_only_while_it_shoots()
	local Flying = newFlying()
	local revolver = Revolver.new()
	local function draw()
		revolver:update(DT, AT, move)
		Flying.update(DT, move)
	end
	draw()
	assert(seen() == 0, "before the first attack")
	local id = 0
	for _, count in { 1, 6, 3 } do
		local enemies, directions = {}, {}
		for i = 1, count do
			enemies[i] = AT + CFrame.Angles(0, i * 2, 0):VectorToWorldSpace(Vector3.new(0, i % 3 - 1, -14))
			directions[i] = (enemies[i] - AT - BARREL).Unit
		end
		revolver:attack({ directions = directions, draw = 0.17, gap = 0.1 })
		local x = 0
		for shot, e in enemies do
			while x < 0.17 + (shot - 1) * 0.1 do
				draw()
				x += DT
				assert(guns() == 1, `{guns()} guns`)
			end
			local gun = revolver.gun
			assert(shot > 1 or math.abs(gun.scale - 0.54) < 1e-6, "it has not come out")
			assert(angle(gun.frame.LookVector * Vector3.new(1, 0, 1), directions[shot] * Vector3.new(1, 0, 1)) < 12, `it does not point at the enemy {shot}`)
			-- SSS.Weapons lets the bullet begin close to the player, and the players see it come out of the barrel
			local flat = ((e - AT) * Vector3.new(1, 0, 1)).Unit
			local from = AT + BARREL + flat * 2.2
			id += 1
			local look = { weapon = "Revolver", shot = shot, speed = 84, size = 1, thrown = { { id = id, points = { from, e, e + flat * 20 } } } }
			local muzzle = revolver:shoot(look, AT)
			assert(math.abs((muzzle - AT - BARREL).Magnitude - 4.67) < 0.4, `the muzzle is {(muzzle - AT - BARREL).Magnitude} studs away`)
			Flying.throw(look, muzzle)
			Flying.news({ bounces = {}, stops = { id, 11.8 } })
		end
		draw()
		local bullet
		for _, model in models do
			bullet = if model.name == "Bullet" and model.visible then model else bullet
		end
		local e = enemies[count]
		assert(angle((bullet.at - revolver:shoot({ shot = count, thrown = { { points = { e, e } } } }, AT)).Unit, (e - bullet.at).Unit) < 3, "the bullet is not on its way from the muzzle to the enemy")
		local seconds = untilGone(draw)
		assert(seconds > 0.25 and seconds < 0.45, `seen for {seconds} s more`)
		draw()
		assert(seen() == 0, "between the attacks")
	end
end

function tests.a_fast_revolver_stays_out()
	local revolver = Revolver.new()
	local last: Vector3? = nil
	for frame = 0, 120 do
		if frame % 15 == 0 then
			revolver:attack({ directions = { if frame % 30 == 0 then Vector3.xAxis else Vector3.zAxis }, draw = 0.06, gap = 0.1 })
		elseif frame % 15 == 5 then
			local way = if frame % 30 == 5 then Vector3.xAxis else Vector3.zAxis
			revolver:shoot({ shot = 1, thrown = { { points = { AT, AT + BARREL + way * 10 } } } }, AT)
		end
		revolver:update(DT, AT, move)
		local gun = revolver.gun
		assert(gun.visible and (frame < 5 or gun.scale > 0.53), "it goes away between two attacks")
		assert(frame < 5 or gun.frame.UpVector.Y > 0.7, "it twirls again")
		assert(not last or (gun.at - last).Magnitude < 2.2, "it jumps")
		last = gun.at
	end
end

function tests.a_bullet_that_bounces_flies_straight()
	local Flying = newFlying()
	local from, a, b = AT + BARREL, AT + Vector3.new(14, 0, 0), AT + Vector3.new(14, 0, 16)
	Flying.throw({ weapon = "Revolver", speed = 84, size = 1, thrown = { { id = 1, points = { from, a, a + Vector3.xAxis * 20 } } } }, from + Vector3.xAxis * 4.7)
	for _ = 1, 10 do
		Flying.update(DT, move)
	end
	Flying.news({ bounces = { { 1, a, b, 0.2 } }, stops = {} })
	local at = models[1].at
	for _ = 1, 11 do
		Flying.update(DT, move)
		assert(models[1].at.Y < math.max(at.Y, b.Y) + 0.01, "it hops")
	end
	Flying.news({ bounces = {}, stops = { 1, -1 } })
	untilGone(function()
		Flying.update(DT, move)
	end)
end

-- moon blades to different sides, each 20 studs far
local function blades(count: number): any
	local look = { weapon = "Boomerang", size = 1.5, time = 1, blades = {} }
	for i = 1, count do
		local way = CFrame.Angles(0, i * 2, 0).LookVector
		local from, to = AT + way * 2, AT + way * 22
		look.blades[i] = { points = { from, AT + way * 9, to }, ground = to - Vector3.new(0, 3, 0), up = Vector3.yAxis }
	end
	return look
end

function tests.moon_blades_are_seen_only_in_the_air_and_come_back()
	local boomerang = Boomerang.new()
	local at = AT
	local function draw()
		at += Vector3.new(0, 0, 16 * DT) -- he runs
		boomerang:update(DT, at, move)
	end
	draw()
	assert(seen() == 0, "before the first attack")
	for _, count in { 1, 3, 2 } do
		at = AT
		local look = blades(count)
		boomerang:attack(look, true)
		draw()
		assert(seen() == count, `{seen()} of {count} blades`)
		local inTheAir = {}
		for _, flight in boomerang.flights do
			local model = flight.set.blade
			table.insert(inTheAir, model)
			assert((model.at - AT).Magnitude < 5 and model.scale < 1, "it does not come out of the player")
		end
		for _ = 1, 29 do
			draw()
		end
		for i, model in inTheAir do
			local points = look.blades[i].points
			assert((model.at - points[#points]).Magnitude < 0.01 and math.abs(model.scale - 1.5 * 0.95) < 1e-6, "it does not turn back where SSS.Weapons has it")
		end
		assert(seen() == 2 * count, "a ring of light under every blade")
		local seconds = 30 * DT + untilGone(draw)
		assert(math.abs(seconds - 1) < 2 * DT, `seen for {seconds} s`)
		for _, model in inTheAir do
			assert((model.at - at).Magnitude < 4, "it does not come back to where he is now") -- since the throw he has run 16 studs
			assert(not model.shines, "its light stays")
		end
		draw()
		assert(seen() == 0, "between the attacks")
	end
	assert(#models == 3 and #flats == 3, "the same blades every time")
	boomerang:destroy()
	assert(#models == 0 and #flats == 0)
end

function tests.a_moon_blade_pushes_the_way_it_flies()
	local boomerang = Boomerang.new()
	local look = blades(1)
	local points = look.blades[1].points
	local away = (points[2] - points[1]).Unit
	boomerang:attack(look, true)
	for _ = 1, 10 do
		boomerang:update(DT, AT, move)
	end
	assert(boomerang:direction(away, points[2]) == away, "on its way out")
	for _ = 1, 35 do
		boomerang:update(DT, AT, move)
	end
	assert(boomerang:direction(away, points[2]) == -away, "on its way back")
	boomerang:destroy()
end

function tests.never_too_many_moon_blades_are_drawn()
	local first, second = Boomerang.new(), Boomerang.new()
	for _ = 1, 5 do
		first:attack(blades(5), true)
	end
	assert(#first.flights == 24)
	second:attack(blades(2), true)
	assert(#second.flights == 0)
	first:stop()
	second:attack(blades(2), true)
	assert(#second.flights == 2)
	first:destroy()
	second:destroy()
	assert(#models == 0)
end

-- a scythe with an attack speed so high that one cut is not over when the next one begins
function tests.fast_attacks_go_on_from_where_the_last_one_was()
	for _, view in { Scythe.new(), Spear.new() } do
		local at: Vector3? = nil
		for frame = 0, 90 do
			if frame % 12 == 0 then
				view:attack(if view.spears then stab(1) else cut({ side = if frame % 24 == 0 then 1 else -1, time = 0.08 }), true)
			end
			view:update(DT, AT, move)
			local model = view.model or view.spears[1].model
			assert(model.visible, "it blinks")
			assert(not at or (model.at - at).Magnitude < 8, "it jumps")
			at = model.at
		end
	end
end

function tests.a_dead_player_has_no_weapons()
	local views = { Scythe.new(), Spear.new(), Boulders.new(), Revolver.new(), Boomerang.new() } :: { any }
	views[1]:attack(cut(), true)
	views[2]:attack(stab(3), true)
	views[3]:attack(ring(), true)
	views[4]:attack({ directions = { Vector3.xAxis }, draw = 0.17, gap = 0.1 }, true)
	views[5]:attack(blades(3), true)
	for _, view in views do
		view:update(DT, AT, move)
	end
	assert(seen() > 11)
	for _, view in views do
		view:stop()
	end
	assert(seen() == 0)
	for _, view in views do
		view:destroy()
	end
	assert(#models == 0 and #flats == 0, "something stays in the place")
end

local names, failed, report = {}, 0, {}
for name in tests do
	table.insert(names, name)
end
table.sort(names)
for _, name in names do
	table.clear(models)
	table.clear(flats)
	local ok, message = pcall(tests[name])
	table.insert(report, (if ok then "ok    " else "FAIL  ") .. name .. (if ok then "" else ": " .. tostring(message)))
	failed += if ok then 0 else 1
end
table.insert(report, `{#names - failed} of {#names} tests passed`)
print(table.concat(report, "\n"))
return table.concat(report, "\n")
