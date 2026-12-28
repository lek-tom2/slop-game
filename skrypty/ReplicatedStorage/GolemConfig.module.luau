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
-- The circle that hurts has its middle `forward` studs in front of the golem and hurts once, when the fists hit the ground.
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
}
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

---------------------------------------------------------------- looks: every golem gets a random one of these models
-- slower: how many times longer the attack animations of this model last
C.LOOKS = {
	{ model = "Golem 1", slower = 1 },
	{ model = "Golem 5", slower = 1.18 },
}
-- random, but the server and every player get the same one from the number of the enemy
function C.look(id)
	return C.LOOKS[Random.new(id):NextInteger(1, #C.LOOKS)]
end

C.ROOT_HEIGHT = 8.4 -- HumanoidRootPart above the ground in the models at scale 1
C.VIEW_DELAY = 0.1 -- players see enemies this much later than the server (OPOZNIENIE in MobyWidok)

return C
