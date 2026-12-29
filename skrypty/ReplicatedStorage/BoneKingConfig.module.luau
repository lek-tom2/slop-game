--!strict
-- ReplicatedStorage.BoneKingConfig: numbers of the boss Bone King. The fight is in FIGHT.
-- Places are in the units of the design, he looks at +Z there (BoneKingView turns him to -Z).
local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

return {
	SCALE = 2.9, -- studs in one unit of the design
	CRAWL_CYCLE = 1.4, -- seconds between two grips of the hand
	CRAWL_STRIDE = 4.2, -- units he moves with one grip (12.2 studs)
	-- the animation Spin: seconds of its start, whole turns, seconds of one turn at full speed, of speeding up and of slowing down
	SPIN = { from = 0.9, turns = 3, turn = 0.65, start = 0.3, stop = 0.4 },
	ROCKS_HEIGHT = 1.96, -- how deep the stones around him hide before he comes out

	-- The fight. Studs and seconds. Read by the server (SSS.Moby, SSS.BoneKingBrain) and by StarterPlayerScripts.BoneKings.
	-- All numbers are our proposal, most of them are the ones of the golem (GolemConfig).
	FIGHT = {
		HEALTH = 600, -- three golems; grows with the time of the run like for every enemy
		SPEED = 8.7, -- average, he goes in pulls (one grip is 12.2 studs in 1.4 s); a player runs 16.7
		TOUCH_DAMAGE = 10,
		TOUCH_PAUSE = 1.5,
		BODY = 17.6, -- width for collisions
		HEIGHT = 10, -- of the box that weapons aim at; he is taller
		TALL = 27, -- how high he looks: damage numbers stand above that
		MAX_ALIVE = 10,
		EMERGE = 5.2, -- the length of the animation Emerge: change them together

		ATTACK_SPEED = 1,
		FIRST_REST = 1.5, -- no attack so long after he came out
		NEXT_KING = 0.8, -- every further king waits so much longer with his first attack
		TURN = 90, -- degrees per second while crawling
		TURN_ATTACK = 60, -- and at the beginning of an attack, until lock
		AIM = 25, -- attacks only when he faces the player this closely (degrees)
		LEVEL = 12, -- hurts players standing at most so much higher or lower
		FLAT = 3, -- cuts and slams only where the ground is this flat
		VIEW_DELAY = 0.1, -- players see enemies this much later than the server (OPOZNIENIE in MobyWidok)

		-- clip = animation in BoneKingMotion; from, to = distance to the player at which it can start; rest = crawls so long after it.
		-- The red place is seen from `show` to `hit`; lock = from then on he does not turn any more. show, lock, hit and finish are
		-- moments of the animation: change them only together with it. over = feet so high above the ground are safe
		ATTACKS = {
			{
				name = "SWORD SLASH", clip = "Slash", damage = 35, from = 0, to = 32,
				radius = 35, angle = 130, -- a part of a circle around him; degrees
				over = 14, -- a jump does not save
				show = 0.1, lock = 0.8, hit = 1.55, finish = 3.4, rest = { 2, 3 },
			},
			{
				name = "HAND SLAM", clip = "Slam", damage = 40, from = 0, to = 32,
				radius = 15, forward = 17, side = -7, -- a circle under his left hand
				over = 4, -- a jump at the right moment saves
				show = 0.1, lock = 0.8, hit = 1.5, finish = 3.2, rest = { 2, 3 },
			},
			{
				name = "SUMMON SKELETONS", clip = "Summon", from = 0, to = 120,
				kind = "Szkielet", count = 5,
				radius = 20, -- they come out on a circle around him
				most = 4, -- not while more of his skeletons than that are alive
				pause = 20, -- not again for so many seconds
				lock = 0.4, hit = 1, finish = 3.6, rest = { 2, 3 },
			},
			-- Not chosen like the others: he starts it when somebody alive stands behind him inside the circle, also while he
			-- should still crawl. The sword goes around `SPIN.turns` times and hurts whom it passes, at most once in every turn.
			{
				name = "SWORD SPIN", clip = "Spin", damage = 15,
				radius = 28, -- as far as the sword reaches in the animation
				behind = 100, -- degrees between where he looks and the player: 90 = exactly at his side, 180 = exactly behind
				stay = 0.3, -- so long somebody has to be there
				over = 14, -- a jump does not save
				pause = 8, -- not again for so many seconds after its end
				show = 0.1, lock = 0, hit = 0.9, stop = 3.2, finish = 4, rest = { 1, 2 }, -- turns from hit to stop
			},
			-- For players who stay away from him. Spikes of bone come out of the ground one after another, straight ahead: the first
			-- at `ahead`, the last `long` farther. Each player is hurt at most once, at the moment when the spikes come up under him.
			{
				name = "BONE WAVE", clip = "Wave", damage = 35, from = 24, to = 62,
				ahead = 22, long = 45, wide = 13, -- the red strip
				speed = 55, -- how fast the wave goes
				over = 10, -- a jump does not save, a step aside does
				show = 0.3, lock = 0.3, hit = 1.5, finish = 3.5, rest = { 2, 3 },
			},
			-- He sinks into the ground, goes under it to the player and jumps out. From `dive` to `rise` he is under the ground: nothing
			-- can hit him, he touches nobody, and he goes through rocks and walls; at `arrive` he is there. At `lock` the place is chosen, and it does not change any more.
			-- Not chosen when there is no free flat place next to the player.
			{
				name = "UNDERGROUND ATTACK", clip = "Dive", damage = 40, from = 35, to = 110,
				radius = 12, over = 14, -- a jump does not save
				dive = 1.3, arrive = 2.55, rise = 2.95,
				show = 1.9, lock = 1.9, hit = 2.95, finish = 4.4, rest = { 2, 3 },
			},
		},
	},

	PIVOT = { -- where every bone turns
		body = v(0, 0, -0.5), ribL = v(0.1, 2.8, -0.7), ribR = v(-0.1, 2.8, -0.7), cape = v(0, 5, -0.75), heart = v(0, 2.7, 0.1),
		head = v(0, 5.35, 0.2), jaw = v(0, 5.75, 0.75), crown = v(0, 7.5, 0.6), eyes = v(-0.09112, 6.19397, 2.2538), gnd = v(0, 0, 0),
		upL = v(2.6, 4.4, 0), foL = v(4.1, 2.6, 0.3), haL = v(3.7, 1.15, 2.3), fiL = v(3.65, 0.9, 3.1),
		upR = v(-2.6, 4.4, 0), foR = v(-4.3, 3.7, 0.7), haR = v(-4.5, 5.4, 2),
	},
	CENTRE = { -- the middle of what hangs on a bone, for falling apart
		body = v(0.00005, 3.04899, 0.43211), cape = v(0, 2.4, -1.65774), crown = v(-0.12664, 8.29339, 0.75762),
		fiL = v(3.67675, 0.33076, 4.0538), foL = v(3.87238, 1.96523, 1.1672), foR = v(-4.42328, 4.41691, 1.25164),
		haL = v(3.19125, 0.34304, 2.95642), haR = v(-4.55423, 8.62102, 2.84125), head = v(-0.0137, 6.49516, 0.80236),
		jaw = v(0.01124, 5.05686, 1.31737), ribL = v(1.05661, 2.58437, 0.29018), ribR = v(-1.06332, 2.57895, 0.29153),
		upL = v(3.34022, 3.51646, 0.13527), upR = v(-3.45947, 4.06616, 0.34496),
	},
}
