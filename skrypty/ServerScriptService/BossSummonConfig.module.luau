--!strict
-- ServerScriptService.BossSummonConfig: all numbers of the boss summoner (SSS.BossSummon). Distances are in studs.
return {
	openDistance = 16, -- the button shows up from here
	farther = 6, -- the server lets a click through from so much farther, because it sees a running player a moment later
	clickEvery = 1, -- seconds between two tries of one player
	bossAfter = 1.1, -- seconds from the click to the bosses: the sword hits the rock then (RS.BossSummonMotion.HIT)

	-- where it stands: random, but with room for a big boss around it
	clear = 12, -- flat ground without trees and rocks around its middle; the rock is 6 wide to each side, light on the ground 10
	fromStart = 20, -- from the middle of every tile, because players start there
	apart = { Skrzynki = 24, Vases = 16, Totems = 100 }, -- from chests, vases and totems (folders in workspace); smaller only when there is no place
	pointsNear = 5, -- so many bosses must fit near it (1 and 4 totems)...
	near = 75, -- ...not farther than this and on the same level

	-- where bosses come out of the ground. The boss is about 26 high (35 with its sword up), the mound under it has a radius of 11
	bossRoom = 12, -- flat, free ground around every boss, also without chests, vases and totems
	bossApart = 30, -- between two bosses
	bossFrom = 26, -- from the middle of the summoner to the nearest boss
}
