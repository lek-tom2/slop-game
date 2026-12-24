--!strict
-- ReplicatedStorage.MovementConfig: every number of the player movement and of the camera.
-- [F] = measured frame by frame on a recording of Megabonk (24.12.2026, first character); the height of that
-- character counts as 7 studs. The other numbers are ours. "x run speed" grows with Boots and other bonuses.

-- How fast the player is altogether: 1 is like the film, 0.87 makes running, flying and sliding 13% slower. The height and
-- the time of a jump stay.
local SPEED = 0.87

return {
	RUN_SPEED = 1.2 * SPEED, -- run speed = this x MoveSpeed from the server (16) [F]
	MAX_SPEED = 7, -- x run speed: nothing goes faster than this [F: up to 5.8 out of a slide]...
	MAX_STUDS = 140 * SPEED, -- ...nor than this, however many speed bonuses the player has
	MAX_SLOPE = 50, -- degrees: anything steeper is a wall, not ground
	FLY_OFF = 1.5, -- x run speed: slower, the feet follow the ground over the top of a ramp; faster, he flies on

	-- Running and flying work along two axes of the camera, forward and sideways. A key pushes only while the speed along
	-- its own axis is below run speed. So holding a side key in the air and turning the camera to the same side gives
	-- speed: the axis turns away from the flight and the key can push again. [F]

	-- running
	GROUND_PUSH = 92 * SPEED, -- studs per second, every second; the same at any run speed [F]
	GROUND_BRAKE = 15.3, -- per second: how fast the speed above running and the one along an axis without a key fade [F]
	DIAGONAL = 1.09, -- x run speed with two keys, like W+D [F]
	FREE_TIME = 0.07, -- seconds after a landing, or after standing up from a slide, in which the ground takes nothing [F]

	-- flight
	AIR_PUSH = 42.6 * SPEED, -- like GROUND_PUSH [F]
	AIR_LIMIT = 0.97, -- x run speed: a key pushes in the air up to this speed along its axis [F]...
	AIR_LIMIT_LOW = 0.5, -- ...and with Ctrl held only up to this part of it [F]
	-- How fast hopping builds up speed: this part of the speed that a flight gives above run speed. 1 is like the film (up to
	-- about 4 x run speed), 0.88 gives 62 studs per second after ten good hops. Turning stays the same.
	AIR_GAIN = 0.88,
	AIR_LOSS = 0.138, -- part of the speed lost per second along an axis on which no key pushes [F]
	-- seconds after a take-off with GROUND_PUSH instead of AIR_PUSH, not out of a slide: most of the speed of a hop chain.
	-- On the film it is 0.14 from the touch, and our hop stands about 0.05 of that. [F]
	HOP_PUSH_TIME = 0.09,

	-- slide (hold Ctrl): no steering, no limit of speed [F]
	-- ramps speed the player up like on the film, without SPEED
	SLIDE_PULL = 101, -- on a slope: speed gained per second = this x sin x cos of its angle; uphill it is lost [F]
	SLIDE_BRAKE = 0.4, -- x run speed lost per second on flat ground [F: 0.05 to 0.65]
	SLIDE_MIN = 0.5, -- x run speed: slower than this the slide ends on flat ground
	SLOPE_MIN = 0.12, -- slopes flatter than this (sin x cos) count as flat ground
	-- landing with Ctrl held
	SLIDE_LANDING = 0.93, -- downhill: this much more of the speed that a fall gives on a slope [F]
	SLIDE_PUSH = 6.7 * SPEED, -- studs per second: one push to the held keys, twice as much downhill [F]

	-- bunny hop: every hop is a separate press, holding the key does nothing
	HOP_CONTACT = 0.033, -- seconds on the ground before a hop [F: two frames]
	HOP_BEFORE = 0.1, -- jump pressed at most this long before landing still counts; after landing there is FREE_TIME
	HOP_TOUCH = 0.05, -- added to both on touch screens
	MASH_TIME = 0.3, -- a press this soon after a wasted one is mashing, not timing...
	MASH_LOSS = 0.5, -- ...and that hop loses this part of the speed above run speed

	-- jump
	JUMP_HEIGHT = 11, -- studs [F]
	JUMP_TIME = 1.257, -- seconds in the air on flat ground [F]; gravity comes from these two numbers
	JUMP_UPHILL = 0.73, -- this part of the upward speed along a slope is added to the jump; downhill all of it is taken [F]
	COYOTE_TIME = 0.1, -- a jump this long after walking off an edge is still the normal one

	-- enemies: circles with a height that he cannot walk through (RS.MobCollision; SSS.Moby reads these numbers too)
	MOB_GAP = 1.1, -- studs from the middle of the player to the side of an enemy; they stop at 1.2 and hurt up to 1.4
	MOB_PUSH = 0.7, -- x run speed: what is left when he runs into a light enemy; pushing it on is slower; a golem stops him
	MOB_OUT = 14, -- studs per second: a golem that came too close, for example with a leap, moves him away at most this fast
	-- studs: an enemy whose head is at most this much above his feet is not in the way. On the ground the ones lower on a ramp
	-- are, from one head he steps on to the next, and in the air hops end on the heads and not against them.
	MOB_STEP = { ground = -1, head = 1, air = 2.5 },
	-- a hit of an enemy pushes him away from it; his own speed stays, so a chain of hops goes on
	KNOCK_SPEED = 25, -- studs per second at first...
	KNOCK_TIME = 0.2, -- ...and after this many seconds nothing: together about 2.5 studs
	KNOCK_PAUSE = 0.7, -- seconds from one push to the next: in a horde there are three hits a second

	-- look
	SLIDE_LOWER = 0.4, -- part of the standing height the body goes down in a slide
	SLIDE_ANIMATION = "rbxassetid://77016415900853", -- made by budowanie/SlideAnimation.build.luau
	FOV = 85, -- degrees, the same at every speed [F]
	CAMERA_DISTANCE = 21, -- studs [F]; the player can still zoom
	CAMERA_HEIGHT = 7.5, -- studs above the feet: the point the camera looks at [F]
	CAMERA_DELAY = 0.03, -- seconds the view is behind the mouse while it turns, a very light smoothing; 0 = none
	LANDING_KICK = 1.4, -- studs the camera drops at a landing [F]...
	LANDING_KICK_TIME = 0.1, -- ...seconds to its lowest point; after about 0.6 it is back [F]
	LANDING_KICK_FALL = 10, -- studs per second: nothing when he falls slower than this [F]
}
