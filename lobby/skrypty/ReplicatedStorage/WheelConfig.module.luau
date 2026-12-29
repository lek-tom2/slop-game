--!strict
-- ReplicatedStorage.WheelConfig (place "Lobby"): all numbers of the wheel of fortune.
-- Spinning is free. A wheel spun for Robux, or for silver that is sold for Robux, is a paid random item with its own rules:
-- https://create.roblox.com/docs/production/monetization/randomized-virtual-items-policy
return {
	WAIT_SECONDS = 3 * 60 * 60, -- between two spins, counted by the server also when the player is away
	STUDIO_WAIT_SECONDS = 20, -- in Studio, for tests
	REACH = 24, -- studs from the wheel; a window opened at the wheel closes when the player goes farther

	-- in the order on the wheel, clockwise; chances in percent, together 100. gems = silver, on average 49.7.
	PRIZES = {
		{ gems = 20, chance = 25 },
		{ gems = 75, chance = 10 },
		{ gems = 30, chance = 20 },
		{ gems = 150, chance = 3 },
		{ gems = 40, chance = 18 },
		{ gems = 100, chance = 7 },
		{ gems = 50, chance = 15 },
		{ gems = 250, chance = 2 },
	},

	SPIN_SECONDS = 6,
	TURNS = 6, -- whole turns before it stops
}
