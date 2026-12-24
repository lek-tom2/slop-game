--!strict
-- ReplicatedStorage.MovementModel: how the horizontal speed of the player changes, with the rules measured on a recording
-- of Megabonk. Only numbers, no instances, so it can be checked in the editor. StarterPlayerScripts.Movement feeds it and
-- moves the character.
local C = require(script.Parent:WaitForChild("MovementConfig")) :: any

local MovementModel = {}

MovementModel.GRAVITY = 8 * C.JUMP_HEIGHT / C.JUMP_TIME ^ 2
MovementModel.TAKE_OFF = 4 * C.JUMP_HEIGHT / C.JUMP_TIME -- upwards speed of a jump

export type State = {
	velocity: Vector3, -- horizontal, studs per second
	grounded: boolean,
	groundTime: number, -- seconds since landing or the end of a slide
	airTime: number, -- seconds since leaving the ground
	sliding: boolean,
	slideSpent: boolean, -- the slide ran out; press Ctrl again or land with it
}

export type Input = {
	keys: Vector2, -- to the right and forward, each -1 to 1 (W+D = 1, 1)
	yaw: number, -- which way "forward" is, radians
	slide: boolean, -- Ctrl held
	grounded: boolean,
	normal: Vector3, -- of the ground
	fallSpeed: number, -- downwards, studs per second, before this frame: in a fall, but also along the ground
	runSpeed: number,
	freeTime: number, -- of groundTime, in which the ground takes no speed
}

function MovementModel.new(): State
	return { velocity = Vector3.zero, grounded = true, groundTime = 1, airTime = 1, sliding = false, slideSpent = false }
end

local function withSpeed(v: Vector3, speed: number): Vector3
	return if v.Magnitude > 1e-3 then v.Unit * math.max(speed, 0) else Vector3.zero
end

-- a key pushes along its axis until the speed along it is run speed; what is faster already stays
local function push(v: Vector3, axis: Vector3, key: number, runSpeed: number, step: number): Vector3
	local way = axis * math.sign(key)
	return v + way * math.clamp(runSpeed * math.abs(key) - v:Dot(way), 0, step * math.abs(key))
end

local function fly(s: State, i: Input, right: Vector3, forward: Vector3, dt: number): Vector3
	local step = (if s.airTime < C.HOP_PUSH_TIME then C.GROUND_PUSH else C.AIR_PUSH) * dt
	local limit = C.AIR_LIMIT * i.runSpeed * (if i.slide then C.AIR_LIMIT_LOW else 1)
	local lost = 1 - math.exp(-C.AIR_LOSS * dt)
	local loss = Vector3.zero
	local function along(v: Vector3, axis: Vector3, key: number): Vector3
		local speed = v:Dot(axis)
		if key == 0 or speed * math.sign(key) >= limit * math.abs(key) then -- nothing pushes here
			loss += axis * (speed * lost)
			return v
		end
		return push(v, axis, key, limit, step)
	end
	local v = along(along(s.velocity, right, i.keys.X), forward, i.keys.Y)
	-- the direction turns in full, but only a part of the speed gained above run speed counts
	local before = math.max(s.velocity.Magnitude, i.runSpeed)
	if v.Magnitude > before then
		v = withSpeed(v, before + (v.Magnitude - before) * C.AIR_GAIN)
	end
	return v - loss
end

local function run(s: State, i: Input, right: Vector3, forward: Vector3, dt: number): Vector3
	local step = C.GROUND_PUSH * dt
	local kept = if s.groundTime < i.freeTime then 1 else math.exp(-C.GROUND_BRAKE * dt)
	local function along(v: Vector3, axis: Vector3, key: number): Vector3
		local speed = v:Dot(axis)
		if speed * key <= 0 then -- no key here, or the opposite one
			v -= axis * (speed * (1 - kept))
		elseif math.abs(speed) > i.runSpeed * math.abs(key) then -- a stick held less far
			v -= axis * ((speed - i.runSpeed * key) * (1 - math.abs(key)) * (1 - kept))
		end
		return push(v, axis, key, i.runSpeed, step)
	end
	local v = along(along(s.velocity, right, i.keys.X), forward, i.keys.Y)
	local limit = i.runSpeed * math.clamp(i.keys.Magnitude, 1, C.DIAGONAL)
	return withSpeed(v, math.max(v.Magnitude * kept, math.min(v.Magnitude, limit)))
end

-- out of a slide the ground gives no push after the take-off
local function leaveGround(s: State)
	s.airTime = if s.sliding then C.HOP_PUSH_TIME else 0
	s.grounded, s.sliding = false, false
end

-- one frame; changes the state in place
function MovementModel.step(s: State, i: Input, dt: number)
	local turn = CFrame.Angles(0, i.yaw, 0)
	local right, forward = turn.RightVector, turn.LookVector
	if not i.slide then
		s.slideSpent = false
	end
	if not i.grounded then
		if s.grounded then
			leaveGround(s)
		else
			s.airTime += dt
		end
		s.velocity = fly(s, i, right, forward, dt)
	else
		-- the ground takes away the part of the velocity that goes into it: downhill a fall gives speed, the foot of a
		-- ramp costs some
		local slope = Vector3.new(i.normal.X, 0, i.normal.Z)
		local goesDown = s.velocity:Dot(slope) > 0
		local gain = slope * math.max(i.fallSpeed * i.normal.Y - s.velocity:Dot(i.normal), 0)
		s.velocity += gain
		s.groundTime += dt
		if not s.grounded then
			s.grounded, s.groundTime, s.slideSpent = true, 0, false
			if i.slide then -- the keys push once more, and going downhill everything counts about twice
				local step = C.SLIDE_PUSH
				if goesDown then
					s.velocity += gain * C.SLIDE_LANDING
					step *= 2
				end
				local v = push(s.velocity, right, i.keys.X, i.runSpeed, step)
				s.velocity = push(v, forward, i.keys.Y, i.runSpeed, step)
			end
		end

		local downhill = slope * i.normal.Y -- as long as sin x cos of the slope
		local onSlope = downhill.Magnitude > C.SLOPE_MIN
		local fastEnough = s.velocity.Magnitude >= i.runSpeed * C.SLIDE_MIN
		if s.sliding and not (fastEnough or onSlope) then
			s.slideSpent = true
		end
		s.sliding = i.slide and (onSlope or (fastEnough and not s.slideSpent))
		if not s.sliding then
			s.velocity = run(s, i, right, forward, dt)
		else
			s.groundTime = 0
			if onSlope then
				s.velocity += downhill * (C.SLIDE_PULL * dt)
			else
				s.velocity = withSpeed(s.velocity, s.velocity.Magnitude - C.SLIDE_BRAKE * i.runSpeed * dt)
			end
		end
	end
	s.velocity = withSpeed(s.velocity, math.min(s.velocity.Magnitude, i.runSpeed * C.MAX_SPEED, C.MAX_STUDS))
end

-- upwards speed that keeps the feet on the ground
function MovementModel.rise(s: State, normal: Vector3): number
	return -(normal.X * s.velocity.X + normal.Z * s.velocity.Z) / normal.Y
end

-- A jump, returns its upwards speed. rise: how fast he was going up; mashed: the key was pressed over and over instead of
-- once at the landing.
function MovementModel.jump(s: State, rise: number, runSpeed: number, mashed: boolean): number
	local speed = s.velocity.Magnitude
	if mashed and speed > runSpeed then
		s.velocity = withSpeed(s.velocity, speed - (speed - runSpeed) * C.MASH_LOSS)
	end
	leaveGround(s)
	return MovementModel.TAKE_OFF + (if rise > 0 then C.JUMP_UPHILL * rise else rise)
end

return MovementModel
