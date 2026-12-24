--!strict
-- ReplicatedStorage.MovementConfig: every number of the player movement (running, slide, bunny hop, flight, jump).
-- Modelled on Megabonk. [M] = described or measured by its players (sources in dokumentacja/DECYZJE.md), the other
-- numbers are ours, chosen by feel. "x run speed" grows with Boots and other bonuses, the rest is studs and seconds.
return {
	MAX_SPEED = 6, -- x run speed: nothing goes faster than this [M: slopes give about 3.5 to 6]...
	MAX_STUDS = 120, -- ...nor than this, however many speed bonuses the player has

	-- running
	RUN_ACCEL = 200, -- how fast you reach run speed, nearly at once
	DIAGONAL = 1.41, -- x run speed with two movement keys, like W+D [M: faster, but the number is a guess]; 1 = off
	GROUND_FRICTION = 160, -- speed above run speed lost per second without a slide [M: a bad hop loses all of it]
	RUN_TURN = 540, -- degrees per second while that speed is being lost

	-- slide (hold Ctrl): no push at the start [M]
	SLIDE_MIN = 0.5, -- x run speed: slower than this the slide ends on flat ground
	SLIDE_FRICTION = 12, -- speed lost per second, the same at every speed [M]
	SLIDE_TURN = 90, -- degrees per second
	SLIDE_TURN_LOSS = 0.008, -- part of the speed lost with every degree of a turn [M: turning costs speed]
	SLOPE_ACCEL = 90, -- speed gained per second = this * sin * cos of the slope angle; uphill it is lost
	SLOPE_MIN = 0.12, -- slopes flatter than this (sin * cos) count as flat ground
	FALL_TO_SPEED = 0.6, -- part of the fall that turns into speed when you land sliding on a slope

	-- bunny hop: every hop is a separate press and only keeps the speed [M]
	HOP_BEFORE = 0.1, -- jump pressed at most this long before landing...
	HOP_AFTER = 0.1, -- ...or after it: no speed is lost. Later the ground slows you down [M: "a few frames"]
	HOP_TOUCH = 0.05, -- added to both on touch screens
	MASH_TIME = 0.3, -- a press this soon after a wasted one is mashing, not timing...
	MASH_LOSS = 0.5, -- ...and that hop loses this part of the speed above run speed
	MASH_LOSS_SLIDE = 0.3, -- the same with the slide held

	-- camera: it does not change a flight or a slide, only what the keys mean the next time
	NEW_DIRECTION = 20, -- degrees the stick has to move to count as a new direction; keys always do
	LANDING_TURN = 45, -- degrees: at every landing the flight can turn this far to where you look, without losing speed

	-- flight: speed comes from steering at an angle to the flight (change between W+D and W+A with every hop)
	AIR_ACCEL = 60, -- up to the speed you would run at
	CROUCH_ACCEL = 0.3, -- x AIR_ACCEL with the slide held [M]
	GAIN_FROM = 30, -- degrees between the flight and the steering: below this nothing changes [M]...
	GAIN_BEST = 45, -- ...here you gain the most [M]...
	GAIN_TO = 60, -- ...and above this you slow down [M]
	GAIN_SHRINK = 0.1, -- these angles get smaller with speed [M]: divided by 1 + this for every run speed above the first
	AIR_GAIN = 0.9, -- x run speed gained per second at the best angle
	AIR_STEER = 2, -- x run speed: the sideways pull, so the faster you fly, the slower you turn [M]
	AIR_BRAKE = 40, -- speed lost per second when steering sideways or back

	-- jump
	JUMP_HEIGHT = 8, -- studs; mobs climb at most 8 (Moby.PRZ_MAX_WSPIN), a higher jump would reach places safe from them
	JUMP_TIME = 1, -- seconds in the air on flat ground [M: 1.0 to 1.15]; gravity comes from these two numbers
	SLOPE_JUMP = 0.25, -- part of the jump that pushes away from a slope: faster downhill, slower uphill [M]
	COYOTE_TIME = 0.1, -- a jump this long after walking off an edge is still the normal one

	-- look
	SLIDE_LOWER = 1.2, -- studs the body goes down in a slide
	FOV_EXTRA = 14, -- degrees added to the camera...
	FOV_FULL = 4, -- ...all of them at this many run speeds
}
