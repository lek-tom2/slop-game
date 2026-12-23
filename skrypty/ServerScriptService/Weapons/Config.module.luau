-- ServerScriptService.Weapons.Config: numbers for the 10 new weapons. First guess: compared with Bolt, Aura and Slash only
-- in a rough simulation, not in play.
-- cooldown and damage are for level 1. The level rule stays the one from Ataki: +30% damage, -10% cooldown per level.
-- A list of five numbers = value on levels 1-5. Distances in studs, times in seconds.
-- name and description are texts for the level-up card, which has room for about 25 letters of description.
return {
	Boomerang = {
		name = "Boomerang", description = "Flies out and comes back",
		cooldown = 1.6, damage = 7, -- once on the way out, once on the way back
		range = 30, speed = 45, radius = 1.2, count = { 1, 1, 2, 2, 3 },
	},
	Spear = {
		name = "Spear", description = "Pierces a line of enemies",
		cooldown = 1.8, damage = 18,
		range = 70, speed = 90, radius = 1, pierce = { 4, 5, 6, 7, 8 }, -- how many enemies one spear can hit
	},
	ScatterShot = {
		name = "Scatter Shot", description = "Short-range burst, best up close",
		cooldown = 1.4, damage = 5, -- per pellet
		range = 22, speed = 70, radius = 0.6, count = { 5, 6, 7, 8, 9 }, spread = math.rad(40),
	},
	Seeker = {
		name = "Seeker", description = "Hunts the farthest enemy",
		cooldown = 1.2, damage = 14,
		range = 60, speed = 40, radius = 1, count = { 1, 1, 2, 2, 3 },
		maxTravel = 120, retargetRange = 30,
	},
	SparkChain = {
		name = "Spark Chain", description = "Lightning jumps between enemies",
		cooldown = 1.6, damage = 10,
		range = 35, targets = { 4, 5, 6, 7, 8 }, jumpRange = 14, falloff = 0.85, -- each jump deals 85% of the previous one
	},
	OrbitStones = {
		name = "Orbit Stones", description = "Stones spin around you",
		cooldown = 5, damage = 7,
		duration = 3, count = { 3, 3, 4, 4, 5 }, orbitRadius = 5, stoneRadius = 1.5, spin = 4, -- spin in radians per second
		hitEvery = 0.3, -- shorter than the time between two stones (0.31 s with 5), so every stone that passes hits once
	},
	SpikeMine = {
		name = "Spike Mine", description = "Leaves mines behind you",
		cooldown = 2.5, damage = 20,
		armTime = 0.5, lifetime = 20, triggerRadius = 4, blastRadius = { 8, 8.5, 9, 9.5, 10 }, maxActive = 8,
	},
	AcidFlask = {
		name = "Acid Flask", description = "Leaves a burning puddle",
		cooldown = 4, damage = 4, -- per tick
		range = 40, flightTime = 0.6, duration = 3, tick = 0.5, radius = { 6, 6.75, 7.5, 8.25, 9 },
	},
	Meteor = {
		name = "Meteor", description = "Falls on the biggest crowd",
		cooldown = 5, damage = 30,
		range = 50, fallTime = 1, radius = { 9, 9.5, 10, 10.5, 11 }, samples = 12, -- how many enemies are checked as the center of the crowd
	},
	Turret = {
		name = "Turret", description = "Stands still and shoots for you",
		cooldown = 8, damage = 8,
		duration = 6, shotEvery = { 0.6, 0.5, 0.42, 0.35, 0.3 }, range = 35, speed = 60, radius = 1, maxActive = 2,
	},
}
