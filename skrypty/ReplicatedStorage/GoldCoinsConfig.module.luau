-- ReplicatedStorage.GoldCoinsConfig: numbers of the golden coins that fly out of killed enemies to the player.
-- The coins are only a picture: the gold itself is counted by SSS.Ataki at the moment of the kill.
return {
	COINS = { Kulak = 3, Szkielet = 4, Mumia = 5, Spider = 4, Ghost = 5, FinalGhost = 5, Grabber = 6, Hermit = 7, Wojownik = 6, Golem = 12, BoneKing = 20 }, -- how many fly out of an enemy of this kind
	MOST_IN_BURST = 20, -- not more from one place, whatever the server asks for
	MAX = 60, -- on the screen at once; from half of it on, every burst has half of its coins
	MAX_TOUCH = 30, -- the same on phones
	SEEN_FROM = 200, -- studs from the player: farther away nothing flies out (the fog begins there)

	GRAVITY = 62, -- studs per second squared
	UP = { 23, 30 }, -- speed of the jump, from and to
	SIDE = { 3.6, 6.2 }, -- speed to the sides
	BOUNCE = 0.42, -- what is left of the speed after the ground
	SLIDE = 0.5, -- and of the speed to the sides
	RADIUS = 0.55, -- the middle of a lying coin is so high above the ground
	WAIT = 0.72, -- seconds from the jump until the first coin is pulled to the player...
	NEXT = 0.045, -- ...and every next one so much later
	FLIGHT = 0.32, -- seconds of the way to the player...
	FLIGHT_FAR = 0.55, -- ...and the most, from far away
	FAST = 70, -- studs per second, which decides when the way takes longer than FLIGHT
	ARC = 1.6, -- how high the way to the player bends
	SPIN = 13, -- radians per second
	TILT = 0.12, -- radians
	SMALLER = 0.7, -- size in the second half of the way
}
