--!strict
-- ServerScriptService.MobSpawner: decides how many enemies come and which ones, the way Megabonk does it. SSS.Moby asks it every
-- frame and puts the enemies on the map; the numbers are in BalanceConfig.WAVES. This module touches nothing in the game.
--
-- Every second the spawner gets points (more every minute), every `pause` seconds it spends them all on enemies: a group comes.
-- A stronger enemy costs more points (cost in Moby.RODZAJE). There is also a wanted number of living enemies, which grows with
-- time: while so many are alive, only a part of the points comes (fullRate). So whoever kills quickly gets new ones
-- quickly, and whoever does not is not flooded. At the limit of living enemies nothing comes and no points are saved up.
-- Events, at set times of every `period`: a golem (few others come for a while), and a swarm (one kind only, many of them).
-- A golem that finds no room is tried again until it comes or until the next ones are due.
-- The first golem of a run looks random, every next one different from the one before it (GolemConfig.LOOKS).
-- When the timer ends (finale.at) all of this stops and only the strong ghosts come, more every minute.
-- A kind that joins later (od in Moby.RODZAJE) comes alone for its first newKindFor seconds.
local Spawner = {}

export type Kind = { name: string, weight: number, cost: number, from: number }
export type State = { points: number, wait: number, last: number, look: number?, due: { look: number, left: number }?, finale: boolean? }
-- look = of the last golem that came, due = golems whose time has come but which had no room yet
export type World = {
	time: number, -- seconds of the run
	alive: number,
	finalAlive: number, -- only the strong ghosts
	limit: number, -- nobody comes when so many are alive
	players: number,
	difficulty: number, -- of the scrolls, 0.3 = 30%, mean of the players
	kinds: { Kind }, -- those that may come now
	spawn: (kind: string) -> boolean, -- false = there was no room
	looks: number, -- how many different golems there are
	golems: number, -- how many golems come at each of their times, all with the same look
	golem: (look: number) -> boolean, -- false = it did not come
}

function Spawner.new(): State
	return { points = 0, wait = 0, last = 0 }
end

-- the look of the next golem: random, but not the last one again
function Spawner.nextLook(last: number?, looks: number): number
	if not last or last > looks or looks < 2 then
		return math.random(1, looks)
	end
	local look = math.random(1, looks - 1)
	return if look >= last then look + 1 else look
end

-- scrolls and more players: so many times more enemies
function Spawner.times(waves: any, difficulty: number, players: number): number
	return (1 + difficulty) * (1 + waves.perPlayer * (math.max(players, 1) - 1))
end

-- difficulty scrolls of all players add up, but each works weaker when more of them play; sum = of all living players
function Spawner.difficulty(waves: any, sum: number, players: number): number
	return sum * waves.scrollPower[math.clamp(players, 1, #waves.scrollPower)]
end

-- more players: a new enemy has so many times more HP; heavy = a golem or a boss, everybody hits it at once
function Spawner.toughness(waves: any, players: number, heavy: boolean): number
	return 1 + (if heavy then waves.bossHealthPerPlayer else waves.healthPerPlayer) * (math.max(players, 1) - 1)
end

-- so many enemies can be alive at once: base for one player, more with difficulty scrolls and more players
function Spawner.limit(waves: any, base: number, difficulty: number, players: number): number
	return math.max(base, math.min(base * Spawner.times(waves, difficulty, players), waves.mostWithDifficulty))
end

-- so many should be alive in this second of the run
function Spawner.wanted(waves: any, time: number, times: number): number
	local part = math.clamp(time / waves.wantedAfter, 0, 1)
	return (waves.wantedStart + (waves.wantedEnd - waves.wantedStart) * part) * times
end

-- points per second in this second of the run, before the wanted number is reached
function Spawner.rate(waves: any, time: number, times: number): number
	return waves.rate * (1 + waves.rateGrowth * time / 60) * times
end

local function within(time: number, from: number, long: number, period: number): boolean
	return from > 0 and time % period >= from and time % period < from + long
end

-- the kind of the swarm that is going on, nil = none
function Spawner.swarm(waves: any, time: number): string?
	for _, swarm in waves.swarms do
		if within(time, swarm.at, waves.swarmFor, waves.period) then
			return swarm.kind
		end
	end
	return nil
end

local function find(kinds: { Kind }, name: string): Kind?
	for _, kind in kinds do
		if kind.name == name and kind.weight > 0 then
			return kind
		end
	end
	return nil
end

local function draw(kinds: { Kind }, points: number): Kind?
	local sum = 0
	for _, kind in kinds do
		if kind.cost <= points then
			sum += kind.weight
		end
	end
	local x = math.random() * sum
	for _, kind in kinds do
		if kind.cost <= points and kind.weight > 0 then
			x -= kind.weight
			if x <= 0 then
				return kind
			end
		end
	end
	return nil
end

-- minutes since the timer ended and only the strong ghosts come; nil = not yet
function Spawner.finale(waves: any, time: number): number?
	local at = waves.finale.at
	return if at > 0 and time >= at then (time - at) / 60 else nil
end

-- so many times stronger is a ghost in this second of the run; what = "health", "damage" or "speed"
function Spawner.growth(waves: any, time: number, what: string): number
	local finale = waves.finale
	local times = (1 + finale[what]) ^ (Spawner.finale(waves, time) or 0)
	return if what == "speed" then math.min(times, math.max(finale.speedMost, 1)) else times
end

local function stepFinale(state: State, waves: any, world: World, minutes: number, times: number, dt: number)
	local finale = waves.finale
	if not state.finale then
		state.finale, state.points, state.wait, state.due = true, 0, 0, nil
	end
	local room = finale.most - world.finalAlive
	state.points = if room > 0 then state.points + finale.rate * (1 + finale.rateGrowth * minutes) * times * dt else 0
	state.wait -= dt
	if state.wait > 0 then
		return
	end
	state.wait = finale.pause
	while state.points >= 1 and room > 0 do
		state.points -= 1
		if world.spawn(finale.kind) then
			room -= 1
		end
	end
end

function Spawner.step(state: State, waves: any, world: World, dt: number)
	local time = world.time
	local times = Spawner.times(waves, world.difficulty, world.players)
	local before = state.last
	state.last = time
	local minutes = Spawner.finale(waves, time)
	if minutes then
		stepFinale(state, waves, world, minutes, times, dt)
		return
	end

	-- a jump of the clock (+5 MIN in the admin panel) does not bring the golems it skipped
	local slow = 1
	for _, at in waves.golems do
		if within(time, at, waves.golemSlowFor, waves.period) then
			slow = waves.golemSlow
			if time - before < 5 and not within(before, at, waves.golemSlowFor, waves.period) then
				state.due = { look = Spawner.nextLook(state.look, world.looks), left = world.golems }
			end
		end
	end
	local due = state.due
	while due and due.left > 0 and world.golem(due.look) do
		due.left -= 1
		state.look = due.look
	end

	local kinds = world.kinds
	local pause = waves.pause / (1 + world.difficulty)
	local swarm = Spawner.swarm(waves, time)
	local only: Kind? = nil
	if swarm then
		only = find(kinds, swarm)
	else
		for _, kind in kinds do
			if kind.from > 0 and kind.weight > 0 and time >= kind.from and time < kind.from + waves.newKindFor then
				only = kind
			end
		end
	end
	if only then
		kinds = { only }
	end

	local alive = world.alive
	if alive < world.limit then
		local rate
		if swarm then
			rate = waves.swarmRate * times * (if only then only.cost else 1) -- enemies, not points, per second
			pause = math.min(pause, 0.5)
		else
			rate = Spawner.rate(waves, time, times) * slow
			if alive >= math.min(Spawner.wanted(waves, time, times), world.limit) then
				rate *= waves.fullRate
			end
		end
		state.points += rate * dt
	else
		state.points = 0
	end

	state.wait -= dt
	if state.wait > 0 then
		return
	end
	state.wait = pause
	while state.points > 0 and alive < world.limit do
		local kind = draw(kinds, state.points)
		if not kind then
			break -- too few points for anybody: they wait for the next group
		end
		state.points -= math.max(kind.cost, 0.05)
		if world.spawn(kind.name) then
			alive += 1
		end
	end
end

return Spawner
