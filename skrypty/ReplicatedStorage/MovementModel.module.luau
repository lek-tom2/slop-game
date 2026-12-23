--!strict
-- ReplicatedStorage.MovementModel: how the horizontal speed of the player changes. Only numbers, no instances,
-- so it can be checked in the editor. StarterPlayerScripts.Movement feeds it and moves the character.
local C = require(script.Parent:WaitForChild("MovementConfig")) :: any

local MovementModel = {}

export type State = {
	velocity: Vector3, -- horizontal, studs per second
	grounded: boolean,
	groundTime: number, -- seconds since landing
	sliding: boolean,
	slideSpent: boolean, -- the slide ran out; Ctrl has to be pressed again
	boostWait: number,
}

export type Input = {
	wish: Vector3, -- where the player steers, horizontal, length 0-1
	slide: boolean, -- Ctrl held
	grounded: boolean,
	normal: Vector3, -- of the ground
	fallSpeed: number, -- downwards, studs per second
	runSpeed: number,
}

function MovementModel.new(): State
	return { velocity = Vector3.zero, grounded = true, groundTime = 1, sliding = false, slideSpent = false, boostWait = 0 }
end

local function withSpeed(v: Vector3, speed: number): Vector3
	return if v.Magnitude > 1e-3 then v.Unit * math.max(speed, 0) else Vector3.zero
end

local function approach(v: Vector3, target: Vector3, step: number): Vector3
	local delta = target - v
	return if delta.Magnitude <= step then target else v + delta.Unit * step
end

-- turns v towards direction, keeping its length
local function turn(v: Vector3, direction: Vector3, degrees: number): Vector3
	if v.Magnitude < 1e-3 or direction.Magnitude < 1e-3 then
		return v
	end
	local angle = math.atan2(v.Z * direction.X - v.X * direction.Z, v:Dot(direction))
	return CFrame.Angles(0, math.clamp(angle, -math.rad(degrees), math.rad(degrees)), 0):VectorToWorldSpace(v)
end

local function run(s: State, i: Input, dt: number): Vector3
	local v, speed = s.velocity, s.velocity.Magnitude
	if speed <= i.runSpeed + 0.01 then
		local rate = if i.wish.Magnitude > 0 then C.RUN_ACCEL else C.STOP_FRICTION
		return approach(v, i.wish * i.runSpeed, rate * dt)
	end
	if s.groundTime > C.HOP_GRACE then
		local friction = if i.wish.Magnitude > 0 then C.RUN_FRICTION else C.STOP_FRICTION
		v = withSpeed(v, math.max(speed - friction * dt, i.runSpeed))
	end
	return turn(v, i.wish, C.RUN_TURN * dt)
end

local function slide(s: State, i: Input, downhill: Vector3, dt: number): Vector3
	local v = turn(s.velocity, i.wish, C.SLIDE_TURN * dt)
	v = withSpeed(v, v.Magnitude - C.SLIDE_FRICTION * dt)
	return v + downhill * (C.SLOPE_ACCEL * dt)
end

local function fly(s: State, i: Input, dt: number): Vector3
	local v, speed = s.velocity, s.velocity.Magnitude
	if i.wish.Magnitude == 0 then
		return withSpeed(v, speed - C.AIR_DRAG * dt)
	elseif speed <= i.runSpeed + 0.01 then
		return approach(v, i.wish * i.runSpeed, C.AIR_ACCEL * dt)
	elseif v:Dot(i.wish) < 0 then
		return withSpeed(v, speed - C.AIR_BRAKE * dt)
	end
	return turn(v, i.wish, C.AIR_TURN * dt)
end

-- one frame; changes the state in place
function MovementModel.step(s: State, i: Input, dt: number)
	s.boostWait = math.max(s.boostWait - dt, 0)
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
		local sliding = i.slide and (onSlope or (fastEnough and not s.slideSpent))
		if sliding and not s.sliding and s.boostWait == 0 and fastEnough then
			local push = i.runSpeed * C.SLIDE_BOOST
			if s.velocity.Magnitude < push then
				s.velocity = withSpeed(s.velocity, push)
				s.boostWait = C.SLIDE_BOOST_COOLDOWN
			end
		end
		s.sliding = sliding
		s.velocity = if sliding then slide(s, i, downhill, dt) else run(s, i, dt)
	end
	s.velocity = withSpeed(s.velocity, math.min(s.velocity.Magnitude, i.runSpeed * C.MAX_SPEED))
end

-- a jump from the ground; quick jumps one after another build a bit of speed
function MovementModel.jumped(s: State, runSpeed: number)
	local speed, limit = s.velocity.Magnitude, runSpeed * C.HOP_GAIN_LIMIT
	local quick = not s.grounded or s.groundTime <= C.HOP_GRACE -- not grounded: landed and jumped within one frame
	if quick and speed >= runSpeed * 0.9 and speed < limit then
		s.velocity = withSpeed(s.velocity, math.min(speed * C.HOP_GAIN, limit))
	end
	s.grounded = false
	s.sliding = false
end

return MovementModel
