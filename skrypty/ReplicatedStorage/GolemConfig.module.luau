-- ReplicatedStorage.GolemConfig: every number of the golem enemy in one place.
-- Read by the server (SSS.Moby, SSS.GolemBrain, SSS.Ataki) and by the client (StarterPlayerScripts.GolemView).
-- Distances are in studs, times in seconds.
local C = {}

---------------------------------------------------------------- strength
C.HEALTH = 200 -- at the start of a run; grows with time like for every other enemy
C.SPEED = 6 -- walking (was 3: every enemy walks twice as fast); the slowest of the others (mummy) has 13
C.TOUCH_DAMAGE = 10 -- for touching its body
C.TOUCH_PAUSE = 1.5 -- between two such hits
C.EXP = 25
C.GOLD = 25

---------------------------------------------------------------- how often it comes by itself
-- a golem comes at set times of the run: golems in BalanceConfig.WAVES. These numbers are for golems among the other enemies
C.WEIGHT = 0 -- the other enemies have 85 together: 2 = about every 40th one is a golem, 0 = none
C.COST = 10 -- points of SSS.MobSpawner for one of them
C.FROM = 60 -- not before this second of the run
C.MAX_RANDOM = 3 -- while this many are alive, no new one comes by itself
C.MAX_ALIVE = 10 -- hard limit, also for the admin panel

---------------------------------------------------------------- attacks
-- from, to: distance to the player at which the attack can start.
-- When several attacks fit, one of them is random, but not the same twice in a row.
-- The circle that hurts has its middle `forward` studs in front of the golem and hurts once, when the fists hit the ground.
-- scripted = there is no uploaded animation: StarterPlayerScripts.GolemView moves the joints itself (GolemView.Poses).
C.ATTACKS = {
	{
		animation = "GROUND SLAM",
		damage = 35,
		from = 0,
		to = 26,
		forward = 14,
		radius = 20,
		rest = { 2, 3 }, -- walks this long before the next attack (random between the two)
		-- moments in the animation: change them only together with it
		lock = 2.4, -- until then it turns after the player
		hit = 2.61,
		finish = 5.2, -- walks again
	},
	{
		animation = "LEAP SLAM",
		damage = 40,
		from = 26,
		to = 64,
		forward = 10,
		radius = 22,
		rest = { 4, 6 },
		jump = 36, -- the longest leap; it lands where the player was at takeoff
		arc = 6, -- how much higher it flies on the screen than in the animation itself (feet about 2.7 up)
		lock = 1.95,
		takeoff = 2.03,
		landing = 2.63,
		hit = 2.72,
		finish = 5.6,
	},
	{ -- three slams, each sends a ring over the ground; a jump at the right moment saves
		animation = "SHOCKWAVES",
		scripted = true,
		damage = 25, -- of every ring
		from = 0,
		to = 58,
		forward = 16,
		speed = 28, -- of a ring, studs per second (a player runs 16.7)
		reach = 62, -- so far from its middle a ring goes
		rest = { 3, 5 },
		-- at = moment of the slam, side = studs to the right of the golem, faster = times the speed
		waves = {
			{ at = 1.3, side = 3.4, faster = 1 },
			{ at = 2.9, side = -3.4, faster = 1 },
			{ at = 4.5, side = 0, faster = 1.2 },
		},
		lock = 1.1,
		finish = 6.7,
	},
	{ -- tears a rock out of the ground and throws it at the player; a red circle shows where it will fall
		animation = "BOULDER TOSS",
		scripted = true,
		damage = 45,
		from = 20,
		to = 75,
		forward = 13,
		radius = 12, -- of the red circle
		rest = { 3, 5 },
		follow = 2, -- from here the circle goes with the player
		lock = 2.9, -- and here it stops
		throw = 3.1,
		hit = 4.1,
		finish = 6,
	},
	{ -- two slams, each sends spikes through the ground in three zigzags; red marks show the way, the place between them is safe
		animation = "STONE SPIKES",
		scripted = true,
		damage = 30, -- of each of the two
		from = 0,
		to = 50,
		forward = 15.6,
		radius = 2.8, -- of one spike with the player
		over = 9, -- how high the spikes hurt: a jump does not save
		warn = 0.75, -- seconds from the slam to the first spike
		speed = 62, -- the spikes run so fast, studs per second
		lanes = { -34, 0, 34 }, -- degrees
		step = 9.5, -- studs forward between two corners of a zigzag
		swing = 5.5, -- and to each side
		turns = 5, -- corners
		rest = { 3, 5 },
		-- first = to which side the zigzag goes first
		volleys = {
			{ at = 1.3, side = 3.6, first = 1 },
			{ at = 3.5, side = -3.6, first = -1 },
		},
		lock = 1.1,
		again = { 2.5, 3.2 }, -- between the slams it turns after the player once more
		finish = 6.4,
	},
	{ -- four slams; at each one spikes come out under every player, where he was `warn` seconds before
		animation = "SPIKE SLAMS",
		scripted = true,
		damage = 30,
		from = 0,
		to = 60,
		forward = 14.4,
		radius = 5.5,
		over = 14,
		warn = 0.6, -- so long before the slam the red circle comes
		rest = { 3, 5 },
		slams = {
			{ at = 1.6, side = 6.7 },
			{ at = 2.55, side = -6.7 },
			{ at = 3.5, side = 6.7 },
			{ at = 4.45, side = -6.7 },
		},
		lock = 4.3,
		finish = 6.2,
	},
}
C.WAVE_START = 3 -- how wide a ring of SHOCKWAVES is at its beginning (radius)
C.ATTACK_SPEED = 1 -- 1 = the animations as they are, 1.2 = both attacks 20% faster (the hit moves with them)
C.FIRST_REST = 2 -- no attack this long after it appears
C.AIM = 25 -- starts an attack only when it faces the player this closely (degrees)
C.FLAT = 2.5 -- attacks only from flat ground: on a ramp the fists would sink into the slope
C.LEVEL = 12 -- the wave reaches players standing at most this much higher or lower
C.JUMP_OVER = 4 -- feet this high above the ground: the wave passes under the player

---------------------------------------------------------------- size and movement
C.SCALE = 1.2 -- 1 = the models on the showcase (was 0.6: every enemy is twice as big); after a change check BODY and the distances above
C.BODY = 17.6 -- width for collisions; SSS.Moby looks for obstacles that far ahead (POLE_ZASIEG grows with it)
C.TURN = 90 -- degrees per second while walking
C.TURN_ATTACK = 60 -- and while raising the fists
C.STRIDE = 1.25 -- how much farther it goes than its feet do; more = slower steps, but the feet slide

---------------------------------------------------------------- looks: Golem 1 is plain, Golem 5 has moss
-- golems that come at set times take turns (SSS.MobSpawner), others get a random one of these models
-- slower: how many times longer the attack animations of this model last; glow: colour of its rings in SHOCKWAVES
C.LOOKS = {
	{ model = "Golem 1", slower = 1, glow = Color3.fromRGB(255, 176, 44) },
	{ model = "Golem 5", slower = 1.18, glow = Color3.fromRGB(180, 245, 58) },
}
-- random, but the server and every player get the same one from the number of the enemy
function C.look(id)
	return C.LOOKS[Random.new(id):NextInteger(1, #C.LOOKS)]
end

C.ROOT_HEIGHT = 8.4 -- HumanoidRootPart above the ground in the models at scale 1
C.VIEW_DELAY = 0.1 -- players see enemies this much later than the server (OPOZNIENIE in MobyWidok)

return C
