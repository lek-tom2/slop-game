--!strict
-- StarterPlayerScripts.GolemView.Poses: moves the joints of a golem in the attacks that have no uploaded animation.
-- The poses are in Golem1Poses and Golem5Poses. The uploaded animations play on underneath (standing, walking), and the joints go
-- over from them to these poses and back.
local EncodingService = game:GetService("EncodingService")

local RATE = 30 -- frames a second
local JOINTS = {
	"tulow", "glowa", "ramieP", "przedramieP", "ramieL", "przedramieL", "udoP", "golenP", "stopaP", "udoL", "golenL", "stopaL",
}
local NUMBERS = #JOINTS * 4 + 6 -- in a frame: a quaternion for every joint, then the offset of the trunk and the place between the fists
local TURN, WAY = 1 / 32767, 1 / 800 -- what the whole numbers are multiplied by

export type Clip = { data: buffer, last: number, length: number } -- last = number of the last frame, length = seconds

local Poses = {}
Poses.__index = Poses

function Poses.clip(text: string): Clip
	local data = EncodingService:Base64Decode(buffer.fromstring(text))
	local last = buffer.len(data) // (2 * NUMBERS) - 1
	return { data = data, last = last, length = last / RATE }
end

function Poses.new(model: Model, scale: number)
	local joints = {}
	for i, name in JOINTS do
		joints[i] = (model:FindFirstChild(name) :: any)[name] :: Motor6D
	end
	return setmetatable({
		joints = joints,
		scale = scale,
		under = {} :: { CFrame }, -- what the uploaded animations want
		written = {} :: { CFrame }, -- what this script has put into the joints
	}, Poses)
end

export type Poses = typeof(Poses.new(nil :: any, 1))

local function vector(data: buffer, frame: number, first: number): Vector3
	local at = 2 * (frame * NUMBERS + first)
	return Vector3.new(buffer.readi16(data, at), buffer.readi16(data, at + 2), buffer.readi16(data, at + 4)) * WAY
end

local function turn(data: buffer, frame: number, joint: number, offset: Vector3): CFrame
	local at = 2 * (frame * NUMBERS + (joint - 1) * 4)
	return CFrame.new(
		offset.X, offset.Y, offset.Z,
		buffer.readi16(data, at) * TURN, buffer.readi16(data, at + 2) * TURN,
		buffer.readi16(data, at + 4) * TURN, buffer.readi16(data, at + 6) * TURN
	)
end

local function split(clip: Clip, time: number): (number, number, number)
	local exact = math.clamp(time * RATE, 0, clip.last)
	local frame = math.min(math.floor(exact), clip.last - 1)
	return frame, frame + 1, exact - frame
end

-- the place between the fists, seen from the ground under the golem (it faces -Z)
function Poses.grip(self: Poses, clip: Clip, time: number): Vector3
	local a, b, u = split(clip, time)
	return vector(clip.data, a, NUMBERS - 3):Lerp(vector(clip.data, b, NUMBERS - 3), u) * self.scale
end

-- Call it in PreSimulation: the Animator has already written its pose of this frame. weight 0 = only that one, 1 = only this one.
function Poses.apply(self: Poses, clip: Clip, time: number, weight: number)
	local a, b, u = split(clip, time)
	local data = clip.data
	for i, joint in self.joints do
		local now = joint.Transform
		local written = self.written[i]
		if not written or not now:FuzzyEq(written, 1e-5) then -- the Animator leaves out some frames, then our own pose is still there
			self.under[i] = now
		end
		local from, to = Vector3.zero, Vector3.zero
		if i == 1 then
			from, to = vector(data, a, NUMBERS - 6) * self.scale, vector(data, b, NUMBERS - 6) * self.scale
		end
		local pose = turn(data, a, i, from):Lerp(turn(data, b, i, to), u)
		if weight < 1 then
			pose = self.under[i]:Lerp(pose, weight)
		end
		joint.Transform = pose
		self.written[i] = pose
	end
end

-- gives the joints back to the uploaded animations
function Poses.stop(self: Poses)
	for i, joint in self.joints do
		if self.written[i] and joint.Transform:FuzzyEq(self.written[i], 1e-5) then
			joint.Transform = self.under[i]
		end
	end
	table.clear(self.written)
end

return Poses
