--!strict
-- ReplicatedStorage.MovementConfig: every number of the player movement (slide, bunny hop, air control).
-- Speeds marked "x run speed" grow together with Boots and other speed bonuses. Other speeds are studs per second.
return {
	MAX_SPEED = 3.2, -- x run speed: nothing goes faster than this

	-- running
	RUN_ACCEL = 200, -- how fast you reach run speed, nearly at once
	RUN_FRICTION = 45, -- speed above run speed lost per second when you just run
	STOP_FRICTION = 140, -- no movement keys on the ground
	RUN_TURN = 540, -- degrees per second while faster than run speed

	-- slide (hold Ctrl)
	SLIDE_BOOST = 1.35, -- x run speed: the push at the start of a slide
	SLIDE_BOOST_COOLDOWN = 1.5, -- seconds between pushes, so tapping Ctrl does not pay off
	SLIDE_MIN = 0.5, -- x run speed: slower than this the slide ends on flat ground
	SLIDE_FRICTION = 8, -- speed lost per second
	SLIDE_TURN = 110, -- degrees per second
	SLOPE_ACCEL = 70, -- speed gained per second = this * sin * cos of the slope angle; uphill it is lost
	SLOPE_MIN = 0.12, -- slopes flatter than this (sin * cos) count as flat ground
	FALL_TO_SPEED = 0.6, -- part of the fall that turns into speed when you land sliding on a slope

	-- bunny hop
	HOP_GRACE = 0.2, -- seconds after landing in which a jump keeps all speed
	HOP_GAIN = 1.04, -- each hop in that time multiplies the speed...
	HOP_GAIN_LIMIT = 1.75, -- x run speed: ...up to this; more comes only from slopes

	-- air
	AIR_ACCEL = 90, -- up to run speed
	AIR_BRAKE = 40, -- steering against the flight
	AIR_DRAG = 6, -- no movement keys in the air
	AIR_TURN = 170, -- degrees per second, without losing speed

	-- jumps
	JUMP_BUFFER = 0.15, -- a jump pressed this long before landing still counts
	COYOTE_TIME = 0.1, -- a jump this long after walking off an edge is still the normal one
	BUFFER_HEIGHT = 3, -- closer to the ground than this a press waits for landing instead of using an extra jump

	-- look
	SLIDE_LOWER = 1.2, -- studs the body goes down in a slide
	FOV_EXTRA = 14, -- degrees added to the camera at full speed
}
