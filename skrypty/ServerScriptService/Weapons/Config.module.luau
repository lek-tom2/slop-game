-- ServerScriptService.Weapons.Config: the numbers of the weapons before any upgrade. A first guess, not balanced in play.
-- What the cards add is in BalanceConfig.UPGRADES. Everything here is read again at every attack, so the BALANCE panel
-- (SSS.Balance, category WEAPONS) changes it during the game. Distances in studs, times in seconds.
return {
	-- one fast cut towards the nearest enemy, from the left and from the right in turns
	Scythe = {
		name = "Scythe",
		damage = 16, -- to everyone the blade passes
		cooldown = 1.2, -- from one cut to the next
		cutTime = 0.16, -- one cut from end to end; upgrades of the attack speed shorten it too, but less
		reach = 14.5, -- from the player to the nearest point of an enemy
		arc = 156, -- how wide the cut is, in degrees
	},
	-- opens in a random place among the enemies, its hand goes round once and cuts, then the clock is gone
	Clock = {
		name = "Clock",
		damage = 16, -- to everyone the hand passes
		cooldown = 1.25,
		count = 1, -- clocks in one attack
		maxCount = 10, -- not more than that, whatever the player has
		radius = 9,
		range = 24, -- opens on an enemy at most this far from the player...
		nearest = 7, -- ...and at least this far, unless all of them are closer
		openTime = 0.1, -- before the hand moves
		turnTime = 0.5, -- one turn of the hand; upgrades of the attack speed shorten it
		lead = 16, -- studs per second the enemies run towards the player: the clock opens where they will be, not where they are
	},
	-- stabs through everyone in a line and comes back; more projectiles = more spears at the same time, each at its own enemy
	Spear = {
		name = "Spear",
		damage = 16,
		cooldown = 1.15,
		count = 1,
		maxCount = 5, -- the look has places for 5
		reach = 16, -- from the player to its point at the end of a stab
		width = 0.7, -- half of the width of the blade
		stabTime = 0.1, -- from the player to the end; upgrades of the attack speed shorten it too, but less
	},
	-- flies at the nearest enemy and hits one; more projectiles = more shurikens, each at its own enemy; a card can make it bounce
	Shuriken = {
		name = "Shuriken",
		damage = 10,
		cooldown = 0.7,
		count = 1,
		maxCount = 5,
		bounces = 0, -- how many more enemies it hits, one after another
		jump = 17, -- a bounce goes at an enemy at most this far away
		range = 27, -- thrown at an enemy at most this far away
		flight = 34, -- and gone after this way
		speed = 82, -- studs per second
		width = 0.7, -- half of its width
	},
	-- stops in the first enemy, a card can make it go through more of them; more projectiles = more cards, each at its own enemy
	Cards = {
		name = "Cards",
		damage = 10,
		cooldown = 0.7,
		count = 1,
		maxCount = 5,
		pierce = 0, -- through how many enemies it goes before it stops in the next one
		range = 25,
		flight = 34,
		speed = 60,
		width = 0.7,
	},
	-- thrown into the biggest crowd, breaks there and leaves a puddle of acid; more projectiles = more flasks, each at another crowd
	Flask = {
		name = "Acid Flask",
		damage = 6, -- to everyone in the puddle, again and again
		cooldown = 1.8,
		count = 1,
		maxCount = 5,
		radius = 6, -- of the puddle
		range = 27, -- thrown at an enemy at most this far away
		nearest = 6, -- never closer to the player than this
		flightTime = 0.55, -- from the hand to the ground, whatever the distance
		gap = 0.06, -- between two flasks of one attack
		duration = 2.5, -- so long the puddle stays
		tick = 0.3, -- so often it hurts the same enemy
		lead = 16, -- like the clock: thrown where the enemies will be
	},
	-- One gun, however many bullets: it turns to one enemy after another and shoots a bullet at each. A bullet that has hit somebody
	-- jumps on to the next enemy.
	Revolver = {
		name = "Revolver",
		damage = 10,
		cooldown = 0.85,
		count = 1, -- bullets in one attack
		maxCount = 6, -- as many as there are chambers in its drum
		bounces = 1,
		jump = 18,
		range = 27,
		flight = 34,
		speed = 84, -- cards for the projectile speed make it faster
		width = 0.5,
		drawTime = 0.17, -- before the first shot; with a very short cooldown it is shorter too
		gap = 0.1, -- from one shot to the next, in the same way
	},
	-- Flies out, spins in one place for a moment and comes back to the player. It goes through everybody and hits each enemy once
	-- on the way there and once on the way back; more projectiles = more boomerangs, each at its own enemy.
	Boomerang = {
		name = "Boomerang",
		damage = 10,
		cooldown = 1.3,
		count = 1,
		maxCount = 5,
		radius = 2.5, -- half of its width
		range = 24, -- thrown at an enemy at most this far away
		reach = 22, -- so far from the player it turns back
		flightTime = 1.15, -- there and back; cards for the projectile speed make it shorter
	},
	-- come out of the ground, roll around the player and hit everyone in their way; more projectiles = more stones
	Boulders = {
		name = "Boulders",
		damage = 12, -- to everyone, from every stone that rolls over him
		cooldown = 2.75, -- from the coming of the stones to the next one; when it is short enough they stay without a break
		count = 2,
		maxCount = 8,
		radius = 2, -- of one stone
		orbit = 7.2, -- from the player to the middle of a stone; bigger stones roll farther out, as near to him as the small ones
		duration = 2.35, -- so long they roll
		spin = 4.1, -- radians per second; upgrades of the attack speed make them faster
		range = 16, -- they come when an enemy is at most this far away
	},
}
