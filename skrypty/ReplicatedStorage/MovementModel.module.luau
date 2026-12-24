--!strict
-- ReplicatedStorage.MovementModel: how the horizontal speed of the player changes, modelled on Megabonk. Only numbers,
-- no instances, so it can be checked in the editor. StarterPlayerScripts.Movement feeds it and moves the character.
local C = require(script.Parent:WaitForChild("MovementConfig")) :: any

local MovementModel = {}

MovementModel.GRAVITY = 8 * C.JUMP_HEIGHT / C.JUMP_TIME ^ 2
MovementModel.TAKE_OFF = 4 * C.JUMP_HEIGHT / C.JUMP_TIME -- upwards speed of a jump

export type State = {
	velocity: Vector3, -- horizontal, studs per second
	grounded: boolean,
	groundTime: number, -- seconds since landing
	sliding: boolean,
	slideSpent: boolean, -- the slide ran out; press Ctrl again or land with it
}

export type Input = {
	wish: Vector3, -- where the player steers, horizontal, in run speeds: length 0-1, with two keys up to DIAGONAL
	slide: boolean, -- Ctrl held
	grounded: boolean,
	normal: Vector3, -- of the ground
	fallSpeed: number, -- downwards, studs per second
	runSpeed: number,
	grace: number, -- seconds after landing in which the ground does not slow you down
}

function MovementModel.new(): State
	return { velocity = Vector3.zero, grounded = true, groundTime = 1, sliding = false, slideSpent = false }
end

local function withSpeed(v: Vector3, speed: number): Vector3
	return if v.Magnitude > 1e-3 then v.Unit * math.max(speed, 0) else Vector3.zero
end

local function approach(v: Vector3, target: Vector3, step: number): Vector3
	local delta = target - v
	return if delta.Magnitude <= step then target else v + delta.Unit * step
end

-- degrees from v to direction, negative the other way round
local function angleTo(v: Vector3, direction: Vector3): number
	if v.Magnitude < 1e-3 or direction.Magnitude < 1e-3 then
		return 0
	end
	return math.deg(math.atan2(v.Z * direction.X - v.X * direction.Z, v:Dot(direction)))
end

local function rotate(v: Vector3, degrees: number): Vector3
	return CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(v)
end

local function run(s: State, i: Input, dt: number): Vector3
	local v, target = s.velocity, i.wish * i.runSpeed
	local speed, limit = v.Magnitude, math.max(target.Magnitude, i.runSpeed)
	if speed <= limit + 0.01 then
		return approach(v, target, (if target.Magnitude > 0 then C.RUN_ACCEL else C.GROUND_FRICTION) * dt)
	elseif s.groundTime <= i.grace then
		return v -- just landed: a jump now keeps everything
	end
	local turn = math.clamp(angleTo(v, target), -C.RUN_TURN * dt, C.RUN_TURN * dt)
	return withSpeed(rotate(v, turn), math.max(speed - C.GROUND_FRICTION * dt, limit))
end

local function slide(s: State, i: Input, downhill: Vector3, dt: number): Vector3
	local v = s.velocity
	local turn = math.clamp(angleTo(v, i.wish), -C.SLIDE_TURN * dt, C.SLIDE_TURN * dt)
	local speed = v.Magnitude * (1 - C.SLIDE_TURN_LOSS * math.abs(turn)) - C.SLIDE_FRICTION * dt
	return withSpeed(rotate(v, turn), speed) + downhill * (C.SLOPE_ACCEL * dt)
end

-- what steering at this angle to the flight does to the speed: 1 the most gain, 0 nothing, -1 full braking
local function gainAt(angle: number, shrink: number): number
	local from, best, to = C.GAIN_FROM * shrink, C.GAIN_BEST * shrink, C.GAIN_TO * shrink
	if angle <= from then
		return 0
	elseif angle <= best then
		return (angle - from) / (best - from)
	elseif angle <= to then
		return (to - angle) / (to - best)
	end
	return -math.min((angle - to) / (90 - to), 1)
end

local function fly(s: State, i: Input, dt: number): Vector3
	local v, target = s.velocity, i.wish * i.runSpeed
	local speed, wanted = v.Magnitude, target.Magnitude
	local accel = C.AIR_ACCEL * (if i.slide then C.CROUCH_ACCEL else 1) * dt
	if wanted < 0.1 then
		return v -- no keys: the flight goes on
	elseif speed < math.min(wanted, i.runSpeed) * 0.9 then
		return approach(v, target, accel)
	end
	local shrink = 1 / (1 + C.GAIN_SHRINK * math.max(speed / i.runSpeed - 1, 0))
	local angle = angleTo(v, target)
	local size = math.abs(angle)
	-- at run speed every angle steers, faster than that small ones do nothing
	local free = math.min(math.deg(math.acos(math.min(wanted / speed, 1))), C.GAIN_FROM * shrink)
	local turn = math.deg(C.AIR_STEER * i.runSpeed * math.sin(math.rad(size)) / speed) * dt
	v = rotate(v, math.sign(angle) * math.clamp(size - free, 0, turn))

	if speed < wanted and size < 90 then
		speed = math.min(speed + accel * math.cos(math.rad(size)), wanted)
	end
	local gain = gainAt(size, shrink)
	return withSpeed(v, speed + gain * (if gain > 0 then C.AIR_GAIN * i.runSpeed else C.AIR_BRAKE) * dt)
end

-- one frame; changes the state in place
function MovementModel.step(s: State, i: Input, dt: number)
	if not i.slide then
		s.slideSpent = false
	end
	if not i.grounded then
		s.grounded = false
		s.sliding = false
		s.velocity = fly(s, i, dt)
	else
		local downhill = Vector3.new(i.normal.X, 0, i.normal.Z) * i.normal.Y
		local onSlope = downhill.Magnitude > C.SLOPE_MIN
		if not s.grounded then
			s.grounded = true
			s.groundTime = 0
			s.slideSpent = false
			if i.slide then
				s.velocity += downhill * (math.max(i.fallSpeed, 0) * C.FALL_TO_SPEED)
			end
		else
			s.groundTime += dt
		end

		local fastEnough = s.velocity.Magnitude >= i.runSpeed * C.SLIDE_MIN
		if s.sliding and not (fastEnough or onSlope) then
			s.slideSpent = true
		end
		s.sliding = i.slide and (onSlope or (fastEnough and not s.slideSpent))
		s.velocity = if s.sliding then slide(s, i, downhill, dt) else run(s, i, dt)
	end
	s.velocity = withSpeed(s.velocity, math.min(s.velocity.Magnitude, i.runSpeed * C.MAX_SPEED, C.MAX_STUDS))
end

-- a jump from the ground; mashed: the key was pressed over and over instead of once at landing
function MovementModel.jumped(s: State, runSpeed: number, normal: Vector3, mashed: boolean, slideHeld: boolean)
	local speed = s.velocity.Magnitude
	if mashed and speed > runSpeed then
		local loss = if slideHeld then C.MASH_LOSS_SLIDE else C.MASH_LOSS
		s.velocity = withSpeed(s.velocity, speed - (speed - runSpeed) * loss)
	end
	s.velocity += Vector3.new(normal.X, 0, normal.Z) * (MovementModel.TAKE_OFF * C.SLOPE_JUMP)
	s.grounded = false
	s.sliding = false
end

return MovementModel
