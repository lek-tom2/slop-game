--!strict
-- ReplicatedStorage.DamageNumbersConfig: every number of the damage numbers. White ones pop up above an enemy the player hurts,
-- golden ones when it was a crit. Above the player pop up red ones, when something hurts them, and blue ones, when the shield
-- took the damage. SSS.DamageNumbers sends the damage, SPS.DamageNumbersView draws it.
-- Text sizes are in steps of 8 pixels, because the font is sharp only in multiples of 8.
return {
	ENEMY = { COLOR = Color3.fromRGB(255, 255, 255), TIME = 0.8, BIGGER = 0 }, -- TIME = seconds on the screen
	CRIT = { COLOR = Color3.fromRGB(255, 205, 50), TIME = 1, BIGGER = 1, END = "!" }, -- END = written after the number
	PLAYER = { COLOR = Color3.fromRGB(255, 74, 74), TIME = 1.2, BIGGER = 1 }, -- BIGGER = steps more than the size below
	SHIELD = { COLOR = Color3.fromRGB(111, 200, 255), TIME = 1.2, BIGGER = 1 },

	-- size: one step for every this many pixels of the height of the screen, but between MIN_STEPS and MAX_STEPS
	SCREEN_PER_STEP = 215, -- 32 pixels on a screen 849 high, 40 on 1080
	MIN_STEPS = 3,
	MAX_STEPS = 8,
	FAR = 70, -- studs from the camera: farther enemies get numbers one step smaller

	-- movement
	GAP = 0.5, -- studs between the top of the body and the number
	RISE = 1.75, -- how far it floats up, x its own size
	SPREAD = 1.2, -- how far to the side the next number of a quick series goes, x its own size
	POP_TIME = 0.07, -- seconds at the start in which it is one step bigger
	FADE_TIME = 0.25, -- seconds at the end in which it disappears

	-- limits
	SEND_EVERY = 0.05, -- seconds the server collects damage; hits on one enemy in this time make one number
	MAX = 60, -- numbers above enemies on the screen at once
	MAX_TOUCH = 30, -- the same on a touch screen
	MIN_TIME = 0.25, -- on a full screen the oldest number makes room for a new one, but not sooner than this
	KEEP_BODY = 1, -- seconds the view remembers a dead enemy, because the number of the last hit comes after it is gone
}
