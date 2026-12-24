-- Builds the slide animation of the player (R15) and returns it as a KeyframeSequence. Run it in the editor and upload the
-- result as an animation of the group that owns the game; its id goes to SLIDE_ANIMATION in MovementConfig.
-- To change the uploaded one: AssetService:CreatePlatformContentAsync(sequence, Enum.AssetType.Animation, { UpdateTarget = id })
-- Pose: he sits low and leans back, right leg straight ahead, left knee up, left hand at the ground, right arm up.

-- degrees around X (forward), Y, Z; LowerTorso also studs X, Y, Z for a hip height of 2.95
local POSE = {
	LowerTorso = { 38, -12, 0, 0, -1.2, 0.5 },
	UpperTorso = { -4, -8, 0 },
	Head = { -24, 18, 0 },
	RightUpperLeg = { 54, 8, 5 },
	RightLowerLeg = { -4, 0, 0 },
	RightFoot = { 5, 0, 0 },
	LeftUpperLeg = { 116, 8, -6 },
	LeftLowerLeg = { -122, 0, 0 },
	LeftFoot = { -20, 0, 0 },
	LeftUpperArm = { -52, 0, -12 },
	LeftLowerArm = { 4, 0, 0 },
	RightUpperArm = { 105, 0, 45 },
	RightLowerArm = { 35, 0, 0 },
}

-- small jolts over the ground, added to the pose: { seconds, changes }
local FRAMES = {
	{ 0, {} },
	{ 0.1, { LowerTorso = { 2, 0, 1.5, 0, 0.1, 0 }, Head = { 3, 0, 0 }, RightUpperArm = { 9, 0, 6 }, LeftUpperArm = { -5, 0, -4 }, RightUpperLeg = { 1, 0, 0 } } },
	{ 0.2, { LowerTorso = { -1, 0, 0, 0, 0.02, 0 }, Head = { -2, 0, 0 }, RightUpperArm = { -4, 0, -3 }, LeftUpperLeg = { 3, 0, 0 } } },
	{ 0.32, { LowerTorso = { 1, 0, -1.5, 0, 0.07, 0 }, Head = { 2, 0, 0 }, RightUpperArm = { 6, 0, 8 }, RightLowerArm = { 8, 0, 0 }, LeftUpperArm = { 3, 0, -6 } } },
	{ 0.45, {} },
}

local TREE = {
	LowerTorso = {
		UpperTorso = {
			Head = {},
			LeftUpperArm = { LeftLowerArm = { LeftHand = {} } },
			RightUpperArm = { RightLowerArm = { RightHand = {} } },
		},
		LeftUpperLeg = { LeftLowerLeg = { LeftFoot = {} } },
		RightUpperLeg = { RightLowerLeg = { RightFoot = {} } },
	},
}

local sequence = Instance.new("KeyframeSequence")
sequence.Name = "Slide"
sequence.Loop = true
sequence.Priority = Enum.AnimationPriority.Action
sequence.AuthoredHipHeight = 2.95

local function addPoses(parent: Instance, children: any, change: any)
	for name, inner in children do
		local base, more = POSE[name] or {}, change[name] or {}
		local function value(n: number): number
			return (base[n] or 0) + (more[n] or 0)
		end
		local pose = Instance.new("Pose")
		pose.Name = name
		pose.EasingStyle = Enum.PoseEasingStyle.Linear
		pose.CFrame = CFrame.new(value(4), value(5), value(6))
			* CFrame.fromOrientation(math.rad(value(1)), math.rad(value(2)), math.rad(value(3)))
		pose.Parent = parent
		addPoses(pose, inner, change)
	end
end

for _, frame in FRAMES do
	local keyframe = Instance.new("Keyframe")
	keyframe.Time = frame[1]
	local root = Instance.new("Pose")
	root.Name = "HumanoidRootPart"
	root.Weight = 0
	root.Parent = keyframe
	addPoses(root, TREE, frame[2])
	keyframe.Parent = sequence
end

return sequence
