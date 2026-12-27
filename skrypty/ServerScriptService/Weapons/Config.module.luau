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
}
