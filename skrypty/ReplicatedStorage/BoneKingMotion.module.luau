--!strict
-- ReplicatedStorage.BoneKingMotion: how the Bone King moves. Only sums, no Instances: from the name of an animation and the time
-- it makes the place of every bone. BoneKingView puts that into the model.
-- Lengths are the units of the design (1 = BoneKingConfig.SCALE studs) and the king looks at +Z here; the view turns him to -Z.
-- Every place is "how far from the resting pose": a point p of the bone goes to pose[bone] * p.
local Config = require(script.Parent:WaitForChild("BoneKingConfig")) :: any

type Key = { any } -- { second, value, how it gets there: "in", "out", "line", "back", otherwise soft on both ends }
type Track = { Key }
export type Params = { [string]: any } -- numbers and Vector3s, the names are in BASE
export type Pose = { [string]: CFrame }
type Clip = { length: number, stands: boolean?, tracks: { [string]: Track }, after: ((Params, number) -> ())? }

local Motion = {}

local PIVOT: { [string]: Vector3 } = Config.PIVOT
local WRIST_L, WRIST_R = PIVOT.haL, PIVOT.haR
local EASE: { [string]: (number) -> number } = {
	soft = function(x) return x * x * (3 - 2 * x) end,
	["in"] = function(x) return x * x * x end,
	out = function(x) return 1 - (1 - x) ^ 3 end,
	line = function(x) return x end,
	back = function(x) return 1 + 2.7 * (x - 1) ^ 3 + 1.7 * (x - 1) ^ 2 end,
}

local function at(track: Track, t: number): any
	if t <= track[1][1] then
		return track[1][2]
	end
	for i = 2, #track do
		local key = track[i]
		if t <= key[1] then
			local from = track[i - 1]
			local x = EASE[key[3] or "soft"]((t - from[1]) / (key[1] - from[1]))
			return from[2] + (key[2] - from[2]) * x
		end
	end
	return track[#track][2]
end

local function vec(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- the resting sword: up is along the blade, side is along the cross guard
local SWORD_REST = CFrame.Angles(0.2, 0.25, 0.04)
local UP, SIDE = SWORD_REST.UpVector, SWORD_REST.RightVector

local BASE: Params = {
	lift = 0, -- of the whole body
	bodyX = 0, bodyY = 0, bodyZ = 0, -- radians
	headX = 0, headY = 0, headZ = 0,
	jaw = 0,
	hand = WRIST_L, -- where the wrist of the left hand is
	handX = 0, handY = 0,
	fingers = 0,
	sword = WRIST_R, -- where the wrist of the right hand is
	up = UP, side = SIDE,
	ribs = 0, -- how far the chest is open
	heart = 1, eyes = 1, -- sizes
	rocks = 1, -- 0 = the stones around him are under the ground
	loose = 0, -- 1 = the arms do not hang on the body yet
	capeX = 0, capeZ = 0,
	turn = 0, -- how far everything but the stones has turned around, from -pi to pi
	whirl = 0, -- how fast it turns, 1 = full speed: the cape flies
}

local function stand(o: Params, t: number)
	local a = t / 3 * 2 * math.pi
	o.lift = math.sin(a) * 0.1
	o.bodyX, o.bodyY = 0.02 * math.sin(a - 0.6), 0.03 * math.sin(a)
	o.headX, o.headY, o.headZ = 0.05 * math.sin(a - 1.2), 0.12 * math.sin(a), 0.03 * math.sin(a + 0.5)
	o.jaw = 0.05 + 0.05 * math.sin(a * 2)
	o.sword = WRIST_R + vec(0.12 * math.sin(a), 0.16 * math.sin(a - 0.5), 0)
	o.heart = 1 + 0.12 * math.sin(a * 2)
end

-- crawling: the left hand reaches out, grips the ground and pulls the body after it
local CYCLE, STRIDE, REACH = Config.CRAWL_CYCLE, Config.CRAWL_STRIDE, 0.75
local PULL: Track = { { 0.36, 0 }, { 0.86, 1 } }
local HAND: Track = { { 0.06, 0 }, { 0.34, 1 } }
local GRIP: Track = { { 0.34, -0.1 }, { 0.42, 0.28, "out" }, { 0.86, 0.3 }, { 1, 0 } }
local TWIST: Track = { { 0, 0 }, { 0.34, 1 }, { 0.5, 0.85 }, { 0.88, 0 } }
local GROAN: Track = { { 0.34, 0 }, { 0.5, 1 }, { 0.85, 0 } }
local BEAT: Track = { { 0.34, 0 }, { 0.5, 1 }, { 0.9, 0 } }

-- how far he has crawled after t seconds
function Motion.crawled(t: number): number
	local n = math.floor(t / CYCLE)
	return STRIDE * (n + at(PULL, t / CYCLE - n))
end

local function crawl(o: Params, t: number)
	local u = t / CYCLE % 1
	local wave = math.sin(u * 2 * math.pi)
	local lift = if u < 0.34 then math.sin(math.clamp((u - 0.02) / 0.32, 0, 1) * math.pi) else 0
	local twist = at(TWIST, u)
	o.hand = vec(3 + lift * 0.5, 1.15 + lift * 2.5 - (if u > 0.34 and u < 0.42 then 0.12 else 0), REACH + (at(HAND, u) - at(PULL, u)) * STRIDE)
	o.handX, o.handY = -0.75 * math.sin(math.min(1, u / 0.34) * math.pi), 0.12
	o.fingers = if u < 0.34 then -0.3 * lift else at(GRIP, u)
	o.bodyX, o.bodyY, o.bodyZ = 0.14 + 0.36 * twist, 0.12 - 0.42 * twist, -0.05 + 0.1 * twist
	o.lift = -0.25 - 0.25 * twist + 0.3 * math.sin(math.clamp((u - 0.36) / 0.5, 0, 1) * math.pi)
	o.headX, o.headY, o.headZ = -0.1 - 0.34 * twist, 0.36 * twist - 0.1, -0.07 * twist
	o.jaw = 0.08 + 0.3 * at(GROAN, u)
	o.heart = 1 + 0.45 * at(BEAT, u)
	o.sword = vec(-4.5 + 0.2 * twist, 2.5 + 0.25 * wave, -0.9 + 0.5 * twist)
	o.up, o.side = vec(-0.3 + 0.06 * wave, -0.385 - 0.03 * wave, -1).Unit, vec(0.9, 0, -0.3)
end

-- the slash: the sword turns around him, seen from above
local SLASH_TURN: Track = { { 0.9, -2.15 }, { 1.35, -2.3 }, { 1.47, -1.15, "in" }, { 1.55, 0.1, "line" }, { 1.66, 1.25, "line" }, { 2, 1.9, "out" } }
local SLASH_TILT: Track = { { 1.35, 0.25 }, { 1.47, -0.2 }, { 1.66, -0.17 }, { 2, 0.25 } }
local SLASH_MIX: Track = { { 0, 0 }, { 0.75, 1 }, { 2.2, 1 }, { 3.3, 0 } }

-- the spin: the arm with the sword stays where it is and the whole king turns around, from his right over the front to his left
local SPIN = Config.SPIN
local SPIN_ALL = SPIN.turns * 2 * math.pi
local SPIN_SPEED = 2 * math.pi / SPIN.turn
local SPIN_LONG = SPIN.turns * SPIN.turn + (SPIN.start + SPIN.stop) / 2
local SPIN_WRIST, SPIN_TILT = vec(-4.4, 3, 0), -0.345
local SPIN_BLADE = -2.57 -- where the blade points, seen from above: the sword is pulled behind the arm
local SPIN_MIX: Track = { { 0, 0 }, { 0.7, 1 }, { 3.25, 1 }, { 4, 0 } }
Motion.SPIN_TIP = -2.19 -- where the tip of the sword is before the first turn, seen from above: 0 = in front, pi = behind

-- how far he has turned around after t seconds of Spin, and how fast he turns (0 to 1)
function Motion.spun(t: number): (number, number)
	local u = t - SPIN.from
	if u <= 0 then
		return 0, 0
	elseif u < SPIN.start then
		return SPIN_SPEED * u * u / (2 * SPIN.start), u / SPIN.start
	elseif u < SPIN_LONG - SPIN.stop then
		return SPIN_SPEED * (u - SPIN.start / 2), 1
	elseif u < SPIN_LONG then
		return SPIN_ALL - SPIN_SPEED * (SPIN_LONG - u) ^ 2 / (2 * SPIN.stop), (SPIN_LONG - u) / SPIN.stop
	end
	return SPIN_ALL, 0
end

-- the dive: second in which he jumps out of the ground
local OUT = 2.95

local CLIPS: { [string]: Clip } = {
	Emerge = {
		length = 5.2,
		tracks = {
			lift = { { 1.5, -13 }, { 2.3, -6.2, "out" }, { 2.6, -6.3 }, { 3.5, 0.35 }, { 3.8, 0 } },
			bodyX = { { 1.5, 0.25 }, { 2.6, 0.35 }, { 3.5, 0.12 }, { 3.9, -0.16 }, { 4.7, -0.16 }, { 5.2, 0 } },
			bodyY = { { 2.3, 0.12 }, { 3.4, 0 } },
			hand = { { 0.45, vec(3.7, -3.4, 2.3) }, { 0.8, vec(3.7, 3.2, 2), "out" }, { 1.05, vec(3.7, 3.3, 2.2) }, { 1.25, WRIST_L, "in" } },
			handX = { { 0.45, -1.5 }, { 1, -1.1 }, { 1.25, 0 } },
			fingers = { { 0.8, -0.5 }, { 1.25, 0 } },
			sword = {
				{ 1.5, vec(-4.4, -7.5, 1.8) }, { 2.05, vec(-4.6, 1.1, 1.8), "out" }, { 2.7, vec(-4.6, 1, 1.8) }, { 3.5, WRIST_R },
				{ 3.95, vec(-4.6, 6.3, 0.6) }, { 4.7, vec(-4.6, 6.4, 0.6) }, { 5.2, WRIST_R },
			},
			up = { { 3.5, UP }, { 3.95, vec(-0.5, 1, -0.2) }, { 4.7, vec(-0.45, 1, -0.2) }, { 5.2, UP } },
			headX = { { 2.4, 0.45 }, { 3.4, 0.35 }, { 3.85, -0.42 }, { 4.7, -0.38 }, { 5.2, 0 } },
			jaw = { { 3.55, 0 }, { 3.85, 0.62, "out" }, { 4.6, 0.6 }, { 5.1, 0.05 } },
			eyes = { { 2.8, 0 }, { 3, 1.3 }, { 3.4, 1 } },
			heart = { { 3, 0 }, { 3.6, 1 }, { 3.9, 1.7 }, { 4.7, 1.5 }, { 5.2, 1 } },
			rocks = { { 0.4, 0 }, { 0.6, 0.35, "out" }, { 1.6, 0.4 }, { 2.2, 1, "back" } },
		},
		after = function(o, t)
			o.loose = if t < 2.3 then 1 else 0
			o.headZ = if t > 3.8 and t < 4.7 then math.sin(t * 38) * 0.025 else 0
		end,
	},
	Idle = { length = 3, tracks = {}, after = stand },
	Slash = {
		length = 4,
		stands = true,
		tracks = {
			bodyX = { { 0, 0 }, { 0.9, -0.05 }, { 1.35, -0.05 }, { 1.62, 0.3, "in" }, { 2.2, 0.24 }, { 3.2, 0 } },
			bodyY = { { 0, 0 }, { 0.9, -0.62 }, { 1.35, -0.7 }, { 1.62, 0.62, "in" }, { 2.1, 0.78, "out" }, { 3.2, 0 } },
			sword = {
				{ 0, WRIST_R }, { 0.9, vec(-5.4, 4, -1.8) }, { 1.35, vec(-5.4, 3.9, -2) }, { 1.47, vec(-5.1, 2.2, 2.6), "in" },
				{ 1.55, vec(-1.6, 2, 5), "line" }, { 1.66, vec(1.6, 2.4, 4.4), "line" }, { 2, vec(2.4, 3.2, 3.7), "out" },
				{ 2.6, vec(-1.4, 3.6, 4.4) }, { 3.4, WRIST_R },
			},
			headX = { { 0.9, 0.1 }, { 1.6, 0.15 }, { 3, 0 } },
			headY = { { 0, 0 }, { 0.9, 0.5 }, { 1.35, 0.55 }, { 1.7, -0.3 }, { 3, 0 } },
			headZ = { { 0, 0 } },
			jaw = { { 1, 0.05 }, { 1.35, 0.45 }, { 2.1, 0.35 }, { 3, 0.05 } },
			eyes = { { 0.3, 1 }, { 0.9, 1.5 }, { 2, 1 } },
		},
		after = function(o, t)
			local turn, mix = at(SLASH_TURN, t), at(SLASH_MIX, t)
			local s, c = math.sin(turn), math.cos(turn)
			o.up, o.side = UP:Lerp(vec(s, at(SLASH_TILT, t), c), mix), SIDE:Lerp(vec(c, 0, -s), mix)
		end,
	},
	Slam = {
		length = 3.8,
		stands = true,
		tracks = {
			hand = {
				{ 0, WRIST_L }, { 0.35, vec(3.9, 2.6, 1.6) }, { 0.85, vec(3.5, 7.6, 2.2) }, { 1.3, vec(3.3, 7.9, 2) },
				{ 1.5, vec(2.4, 1.15, 5), "in" }, { 2.3, vec(2.4, 1.15, 5) }, { 2.75, vec(3.2, 2.6, 3.4) }, { 3.2, WRIST_L, "in" },
			},
			handX = { { 0, 0 }, { 0.7, -0.95 }, { 1.3, -1.15 }, { 1.5, 0, "in" }, { 2.3, 0 }, { 2.75, -0.3 }, { 3.2, 0 } },
			fingers = { { 0.35, 0 }, { 0.8, -0.35 }, { 1.42, -0.3 }, { 1.52, 0.06 }, { 2.3, 0 }, { 2.6, 0.5 }, { 3.1, 0 } },
			bodyX = { { 0, 0 }, { 0.9, -0.14 }, { 1.3, -0.17 }, { 1.5, 0.5, "in" }, { 2.3, 0.46 }, { 3.1, 0 } },
			bodyY = { { 0, 0 }, { 0.9, 0.22 }, { 1.5, -0.2, "in" }, { 2.3, -0.2 }, { 3.1, 0 } },
			sword = { { 0, WRIST_R }, { 0.9, vec(-4.7, 5, 0.8) }, { 1.5, vec(-4.9, 4.2, 1.2) }, { 2.3, vec(-4.9, 4.2, 1.2) }, { 3.2, WRIST_R } },
			up = { { 0.3, UP }, { 1.5, vec(-0.75, 1, -0.25) }, { 2.3, vec(-0.75, 1, -0.25) }, { 3.2, UP } },
			headX = { { 0, 0 }, { 0.9, -0.12 }, { 1.5, -0.1 }, { 2.4, -0.1 }, { 3.1, 0 } },
			headY = { { 0, 0 }, { 0.6, 0.22 }, { 2.3, 0.2 }, { 3.1, 0 } },
			headZ = { { 0, 0 } },
			jaw = { { 0.6, 0.05 }, { 1.2, 0.5 }, { 1.6, 0.1 }, { 2.6, 0.05 } },
			eyes = { { 0.3, 1 }, { 0.9, 1.5 }, { 2, 1 } },
		},
	},
	Summon = {
		length = 5,
		stands = true,
		tracks = {
			sword = { { 0, WRIST_R }, { 0.8, vec(-3.9, 6.9, 1.2) }, { 2.6, vec(-3.9, 7.1, 1.2) }, { 3.6, WRIST_R } },
			up = { { 0, UP }, { 0.8, vec(0.06, 1, 0.02) }, { 2.6, vec(0.06, 1, 0.02) }, { 3.6, UP } },
			lift = { { 0, 0 }, { 0.8, 0.35 }, { 2.6, 0.4 }, { 3.5, 0 } },
			bodyX = { { 0, 0 }, { 0.8, -0.18 }, { 2.6, -0.2 }, { 3.5, 0 } },
			headX = { { 0, 0 }, { 0.8, -0.4 }, { 2.6, -0.42 }, { 3.4, 0.05 } },
			jaw = { { 0.5, 0.05 }, { 0.9, 0.62, "out" }, { 2.5, 0.6 }, { 3.1, 0.05 } },
			heart = { { 0.4, 1 }, { 1, 1.75 }, { 2.6, 1.7 }, { 3.4, 1 } },
			eyes = { { 0.4, 1 }, { 1, 1.7 }, { 2.6, 1.6 }, { 3.4, 1 } },
		},
		after = function(o, t)
			o.headZ = if t > 0.9 and t < 2.6 then math.sin(t * 38) * 0.022 else 0
		end,
	},
	Spin = {
		length = 4.4,
		stands = true,
		tracks = {
			lift = { { 0, 0 }, { 0.8, -0.35 }, { 1.2, 0.25 }, { 3, 0.25 }, { 3.6, 0 } },
			bodyX = { { 0, 0 }, { 0.8, 0.16 }, { 1.2, 0.1 }, { 3.1, 0.12 }, { 4, 0 } },
			bodyY = { { 0, 0 }, { 0.8, -0.55 }, { 1.2, -0.3 }, { 3.1, -0.15 }, { 4, 0 } },
			bodyZ = { { 0.8, 0 }, { 1.2, 0.1 }, { 3, 0.1 }, { 3.5, 0 } },
			hand = { { 0, WRIST_L }, { 0.8, vec(4.8, 3, 1) }, { 1.2, vec(5.8, 4.2, 1.5) }, { 3, vec(5.8, 4.2, 1.5) }, { 4, WRIST_L } },
			handX = { { 0, 0 }, { 0.8, -0.6 }, { 3, -0.6 }, { 4, 0 } },
			fingers = { { 0.4, 0 }, { 1, -0.35 }, { 3, -0.3 }, { 4, 0 } },
			sword = { { 0, WRIST_R }, { 0.7, vec(-4.7, 3.7, -1) }, { 1, SPIN_WRIST }, { 3.25, SPIN_WRIST }, { 4, WRIST_R } },
			headX = { { 0.4, 0 }, { 0.9, 0.1 }, { 3.1, 0.1 }, { 4, 0 } },
			headY = { { 0, 0 }, { 0.6, -0.5 }, { 0.9, -0.2 }, { 1.3, 0.35 }, { 3, 0.3 }, { 4, 0 } }, -- looks back first
			headZ = { { 0, 0 } },
			jaw = { { 0.4, 0.05 }, { 0.9, 0.55 }, { 3, 0.5 }, { 3.8, 0.05 } },
			eyes = { { 0.2, 1 }, { 0.7, 1.6 }, { 3, 1.5 }, { 3.8, 1 } },
			ribs = { { 0.9, 0 }, { 1.4, 0.35 }, { 3, 0.35 }, { 3.5, 0 } },
			heart = { { 0.4, 1 }, { 1, 1.5 }, { 3, 1.5 }, { 3.8, 1 } },
		},
		after = function(o, t)
			local s, c, mix = math.sin(SPIN_BLADE), math.cos(SPIN_BLADE), at(SPIN_MIX, t)
			o.up, o.side = UP:Lerp(vec(s, SPIN_TILT, c).Unit, mix), SIDE:Lerp(vec(c, 0, -s), mix)
			local turn, speed = Motion.spun(t)
			o.turn, o.whirl = (turn + math.pi) % (2 * math.pi) - math.pi, speed
		end,
	},
	Wave = {
		length = 4.2,
		stands = true,
		tracks = {
			sword = {
				{ 0, WRIST_R }, { 0.8, vec(-2, 8.3, 0.4) }, { 1.3, vec(-1.9, 8.4, 0.2) }, { 1.5, vec(-1.3, 2.1, 4.6), "in" },
				{ 2.5, vec(-1.3, 2.1, 4.6) }, { 3.5, WRIST_R },
			},
			up = {
				{ 0, UP }, { 0.8, vec(0.1, 0.75, -1) }, { 1.3, vec(0.1, 0.6, -1) }, { 1.4, vec(0.08, 1, 0.5), "line" },
				{ 1.5, vec(0.06, -0.2, 1), "line" }, { 2.5, vec(0.06, -0.2, 1) }, { 3, vec(-0.2, 0.7, 0.7) }, { 3.5, UP },
			},
			side = {
				{ 0, SIDE }, { 0.8, vec(0, 1, 0.7) }, { 1.3, vec(0, 1, 0.7) }, { 1.4, vec(0, -0.3, 1), "line" },
				{ 1.5, vec(0, -1, -0.2), "line" }, { 2.6, vec(0, -1, -0.2) }, { 3.4, SIDE },
			},
			bodyX = { { 0, 0 }, { 0.8, -0.2 }, { 1.3, -0.24 }, { 1.5, 0.42, "in" }, { 2.5, 0.38 }, { 3.4, 0 } },
			bodyY = { { 0, 0 }, { 0.8, -0.1 }, { 1.5, 0.18, "in" }, { 2.5, 0.18 }, { 3.4, 0 } },
			headX = { { 0, 0 }, { 0.8, 0.1 }, { 1.5, -0.2 }, { 2.6, -0.2 }, { 3.4, 0 } },
			jaw = { { 0.7, 0.05 }, { 1.25, 0.55 }, { 2.2, 0.4 }, { 3, 0.05 } },
			eyes = { { 0.3, 1 }, { 0.9, 1.6 }, { 2.2, 1 } },
		},
	},
	-- while he is under the ground his place moves: SSS.BoneKingBrain takes him to the player
	Dive = {
		length = 5.4,
		stands = true,
		tracks = {
			lift = { { 0.35, 0 }, { 0.6, 0.5 }, { 1.3, -14, "in" }, { OUT - 0.32, -14 }, { OUT, 1.6, "out" }, { OUT + 0.35, 0, "in" } },
			bodyX = { { 0, 0 }, { 0.5, 0.1 }, { 1.2, 0.2 }, { OUT - 0.3, -0.1 }, { OUT, -0.3 }, { OUT + 0.5, 0.12 }, { OUT + 1.1, 0 } },
			bodyY = { { 0.5, 0 }, { 1.3, 1.2 }, { 2, 0 } },
			hand = {
				{ 0, WRIST_L }, { 0.35, WRIST_L }, { 0.6, vec(3.8, 3.2, 2.2) }, { 1.3, vec(3.7, -6, 2) }, { OUT - 0.32, vec(3.7, -6, 2) },
				{ OUT, vec(4.6, 7.6, 1.2), "out" }, { OUT + 0.35, vec(4.2, 4.5, 2.2) }, { OUT + 0.55, WRIST_L, "in" },
			},
			fingers = { { 0.4, 0 }, { 0.6, -0.4 }, { OUT, -0.4 }, { OUT + 0.55, 0.05 } },
			sword = {
				{ 0, WRIST_R }, { 0.6, vec(-3.6, 7.6, 1) }, { 1.3, vec(-3.4, -7, 1) }, { OUT - 0.32, vec(-3.2, -6.5, 1) },
				{ OUT, vec(-3.4, 8.8, 1), "out" }, { OUT + 0.5, vec(-3.6, 7.2, 1.2) }, { OUT + 1.2, WRIST_R },
			},
			up = { { 0, UP }, { 0.6, vec(0.05, 1, 0) }, { OUT + 0.4, vec(0.05, 1, 0) }, { OUT + 1.2, UP } },
			headX = { { 0, 0 }, { 0.5, 0.2 }, { OUT - 0.2, 0.3 }, { OUT, -0.5 }, { OUT + 0.8, -0.3 }, { OUT + 1.4, 0 } },
			jaw = { { OUT - 0.2, 0.1 }, { OUT, 0.7, "out" }, { OUT + 0.8, 0.5 }, { OUT + 1.4, 0.05 } },
			eyes = { { 0.3, 1 }, { 1.25, 1.2 }, { 1.3, 0 }, { OUT - 0.2, 0 }, { OUT - 0.1, 1.2 }, { OUT + 1.4, 1 } },
			rocks = { { 0.8, 1 }, { 1.5, 0 }, { OUT - 0.12, 0 }, { OUT + 0.12, 1, "back" } },
		},
		after = function(o, t)
			o.loose = if t > 0.7 and t < OUT - 0.05 then 1 else 0
		end,
	},
	Crawl = { length = CYCLE, tracks = {}, after = crawl },
	Death = {
		length = 5,
		stands = true,
		tracks = {
			sword = { { 0, WRIST_R }, { 0.4, vec(-5, 4.8, 1) }, { 1.5, vec(-5, 4.5, 1) } },
			up = { { 0, UP }, { 0.4, vec(-0.7, 1, -0.1) }, { 1.5, vec(-0.8, 1, -0.1) } },
			ribs = { { 0.3, 0 }, { 0.8, 0.5 }, { 1.5, 0.8 } },
			heart = { { 0, 1 }, { 1.35, 2.3, "in" }, { 1.5, 0, "line" } },
			eyes = { { 1.3, 1.4 }, { 1.6, 0 } },
		},
		after = function(o, t)
			local q = EASE.out(math.min(1, t / 0.35))
			local shake = if t < 1.5 then math.sin(t * 45) * 0.05 * q else 0
			o.bodyX, o.bodyY, o.bodyZ = -0.2 * q, shake, 0.06 * q + shake * 0.5
			o.headX, o.headY, o.headZ = -0.4 * q, shake * 2, 0.2 * q
			o.jaw = 0.05 + 0.6 * q
		end,
	},
}
Motion.FALL = 1.5 -- second of Death in which he falls apart

function Motion.length(name: string): number
	return CLIPS[name].length
end

local function still(name: string, t: number): Params
	local clip = CLIPS[name]
	local o = table.clone(BASE)
	if clip.stands then
		stand(o, 0)
		o.bodyX = 0
	end
	for what, track in clip.tracks do
		o[what] = at(track, t)
	end
	if clip.after then
		clip.after(o, t)
	end
	return o
end

-- what every part of him wants at the second t; the cape hangs a moment behind the body
local LAG, CAPE = 0.16, 5.4
function Motion.params(name: string, t: number): Params
	local o = still(name, t)
	local before = still(name, math.max(0, t - LAG))
	local back = math.sin(t * 2 * math.pi / 1.5 - 3) * 0.16 - (o.bodyX - before.bodyX) * 3 - (o.lift - before.lift) * 0.5
	if name == "Crawl" then
		back -= (Motion.crawled(t) - Motion.crawled(t - LAG)) * 1.1
	end
	o.capeX = -math.atan(back / CAPE)
	o.capeZ = -math.atan((o.bodyY - before.bodyY) * 2.34 / CAPE)
	o.capeX += 0.6 * before.whirl
	o.capeZ += 0.4 * before.whirl
	return o
end

-- between two sets of wishes, x from 0 to 1: a soft way from one animation to another
function Motion.blend(a: Params, b: Params, x: number): Params
	local o: Params = {}
	for what, value in b do
		o[what] = a[what] + (value - a[what]) * x
	end
	return o
end

local function around(pivot: Vector3, turn: CFrame, to: Vector3): CFrame
	return CFrame.new(to) * turn * CFrame.new(-pivot)
end

local function arm(shoulder: Vector3, elbow: Vector3, wrist: Vector3)
	local along = (wrist - shoulder).Unit
	local out = elbow - shoulder
	return { shoulder = shoulder, elbow = elbow, wrist = wrist, upper = out.Magnitude, lower = (wrist - elbow).Magnitude, pole = (out - along * out:Dot(along)).Unit }
end
local LEFT, RIGHT = arm(PIVOT.upL, PIVOT.foL, WRIST_L), arm(PIVOT.upR, PIVOT.foR, WRIST_R)
type Arm = typeof(LEFT)

-- the whole arm from the shoulder to the wanted wrist; gives back where the wrist ended up
local function reach(pose: Pose, a: Arm, upper: string, lower: string, body: CFrame, wrist: Vector3, loose: Vector3?): Vector3
	local turn = body.Rotation
	local shoulder = if loose then wrist + loose else body * a.shoulder
	local way = wrist - shoulder
	local far = math.clamp(way.Magnitude, math.abs(a.upper - a.lower) + 0.5, (a.upper + a.lower) * 0.995)
	local along = way.Unit
	wrist = shoulder + along * far
	local x = (a.upper ^ 2 - a.lower ^ 2 + far ^ 2) / (2 * far)
	local pole = turn * a.pole
	pole = (pole - along * pole:Dot(along)).Unit
	local elbow = shoulder + along * x + pole * math.sqrt(math.max(0, a.upper ^ 2 - x ^ 2))
	local function bone(from: Vector3, to: Vector3, newFrom: Vector3, newTo: Vector3): CFrame
		return around(from, CFrame.fromRotationBetweenVectors(turn * (to - from).Unit, (newTo - newFrom).Unit) * turn, newFrom)
	end
	pose[upper] = bone(a.shoulder, a.elbow, shoulder, elbow)
	pose[lower] = bone(a.elbow, a.wrist, elbow, wrist)
	return wrist
end

local function facing(side: Vector3, up: Vector3): CFrame
	local y = up.Unit
	local x = (side - y * side:Dot(y)).Unit
	return CFrame.fromMatrix(Vector3.zero, x, y, x:Cross(y))
end
local SWORD_BACK = facing(SIDE, UP):Inverse()
local LOOSE_L, LOOSE_R = vec(-0.6, -3.9, -1.6), vec(1.4, -3.4, -1.4)

function Motion.solve(o: Params): Pose
	local pose: Pose = {}
	local turn = CFrame.fromOrientation(o.bodyX, o.bodyY, o.bodyZ)
	local body = around(PIVOT.body, turn, PIVOT.body + vec(0, o.lift, 0))
	local loose = o.loose > 0.5
	pose.body = body
	pose.ribL = body * around(PIVOT.ribL, CFrame.fromOrientation(0, o.ribs * 0.75, 0), PIVOT.ribL)
	pose.ribR = body * around(PIVOT.ribR, CFrame.fromOrientation(0, -o.ribs * 0.75, 0), PIVOT.ribR)
	pose.cape = body * around(PIVOT.cape, CFrame.Angles(o.capeX, 0, o.capeZ), PIVOT.cape)
	pose.heart = body
	local head = body * around(PIVOT.head, CFrame.fromOrientation(o.headX, o.headY, o.headZ), PIVOT.head)
	pose.head, pose.crown, pose.eyes = head, head, head
	pose.jaw = head * around(PIVOT.jaw, CFrame.fromOrientation(o.jaw * 0.62, 0, 0), PIVOT.jaw)
	local left = reach(pose, LEFT, "upL", "foL", body, o.hand, if loose then LOOSE_L else nil)
	pose.haL = around(WRIST_L, CFrame.fromOrientation(o.handX, o.handY, 0), left)
	pose.fiL = pose.haL * around(PIVOT.fiL, CFrame.fromOrientation(o.fingers, 0, 0), PIVOT.fiL)
	local right = reach(pose, RIGHT, "upR", "foR", body, o.sword, if loose then LOOSE_R else nil)
	pose.haR = around(WRIST_R, facing(o.side, o.up) * SWORD_BACK, right)
	if o.turn ~= 0 then
		local around = CFrame.Angles(0, o.turn, 0)
		for bone, place in pose do
			pose[bone] = around * place
		end
	end
	pose.gnd = CFrame.new(0, (o.rocks - 1) * Config.ROCKS_HEIGHT, 0)
	return pose
end

-- falling apart: every bone flies on its own, jumps once and lies still
local function chance(n: number): number
	local x = math.sin(n * 127.1 + 3.7) * 43758.5453
	return x - math.floor(x)
end
type Fall = { bone: string, wait: number, up: number, pull: number, floor: number, x: number?, xGrow: number, z: number, turn: Vector3, spin: number }
local FALLS: { Fall } = {}
do
	local ORDER = { "body", "ribL", "ribR", "cape", "head", "jaw", "crown", "upL", "foL", "haL", "fiL", "upR", "foR", "haR" }
	local WAIT = { crown = 0, cape = 0.05, jaw = 0.02, head = 0.12 }
	local FLOOR = { body = 1.3, head = 1.5, crown = 0.55, haR = 0.45, cape = 0.35, upL = 0.3, upR = 0.3, foL = 0.35, foR = 0.35, haL = 0.4, fiL = 0.35, ribL = 0.8, ribR = 0.8, jaw = 0.45 }
	local TURN = { crown = vec(-0.1, 2, 0.5), head = vec(0.5, 0.5, 0.6), cape = vec(1.35, 0.1, 0), haR = vec(1.35, 0.6, 1.1), body = vec(1.25, 0.1, 0.12), jaw = vec(0.3, 1.1, 0) }
	local ASIDE = { crown = -1.6, head = 0.9, haR = -0.8 }
	local AHEAD = { crown = 4.6, head = 2.8, cape = 0.2, body = 0.2 }
	for i, bone in ORDER do
		table.insert(FALLS, {
			bone = bone,
			wait = WAIT[bone] or chance(i) * 0.25,
			up = if bone == "crown" then 5 elseif bone == "cape" then 0 else 1 + chance(i + 0.2) * 2,
			pull = if bone == "cape" then 8 else 17,
			floor = FLOOR[bone],
			x = ASIDE[bone],
			xGrow = 0.25,
			z = AHEAD[bone] or 0.6 + chance(i + 0.5) * 1.2,
			turn = TURN[bone] or vec(chance(i + 0.7) * 2.4 - 1.2, chance(i + 0.8) * 2, chance(i + 0.9) * 2.4 - 1.2),
			spin = if bone == "crown" then 5 else 0,
		})
	end
end

-- pose = how he stood when he fell apart, t = seconds since then
function Motion.fall(pose: Pose, t: number): Pose
	local fallen = table.clone(pose)
	for _, f in FALLS do
		local was = pose[f.bone]
		local from = was * (Config.CENTRE[f.bone] :: Vector3)
		local a = math.max(0, t - f.wait)
		local lands = (f.up + math.sqrt(f.up ^ 2 + 2 * f.pull * math.max(0, from.Y - f.floor))) / f.pull
		local y = from.Y + f.up * a - f.pull * a * a / 2
		if a > lands then
			local hop, q = (f.pull * lands - f.up) * 0.3, a - lands
			y = f.floor + math.max(0, hop * q - f.pull * q * q / 2)
		end
		local x, z = math.min(1, a / lands), math.min(1, a / (lands * 1.35))
		local turn = CFrame.fromOrientation(f.turn.X * x, f.turn.Y * x + z * f.spin, f.turn.Z * x)
		fallen[f.bone] = around(from, turn, vec(from.X + (f.x or from.X * f.xGrow) * z, y, from.Z + f.z * z)) * was
	end
	return fallen
end

-- everything at once: the pose and the wishes (the view needs the sizes of the heart and the eyes from them)
function Motion.pose(name: string, t: number, from: Params?, x: number?): (Pose, Params)
	local o = Motion.params(name, t)
	if from and x and x < 1 then
		o = Motion.blend(from, o, x)
	end
	if name == "Death" and t > Motion.FALL then
		return Motion.fall(Motion.solve(Motion.params(name, Motion.FALL)), t - Motion.FALL), o
	end
	return Motion.solve(o), o
end

return Motion
