--!strict
-- ReplicatedStorage.BoneKingSounds: the sounds of the boss Bone King, heard from where he is. StarterPlayerScripts.BoneKings calls load()
-- once and play() at the right moment of the animation. All of them are recordings from the Roblox library (ProSoundEffects), free for
-- every game; the numbers point to them, nothing of it is ours. An empty id = silence.
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local M = {}

export type Slot = {
	id: string, -- number of the recording
	clip: string?, at: number?, -- animation and its second at which it starts; without them BoneKings has its own moment
	volume: number, -- the recordings are not equally loud, so these numbers say nothing about how loud it is in the game
	from: number?, -- seconds left out at the beginning: silence, or what comes before the blow
	long: number?, -- only so many seconds of it
	vary: number?, -- every time higher or lower by up to that part
	gap: number, -- at least so many seconds between two of them, for all kings together
}
local ROAR, GROUND, SWING, SLAM = "9113980319", "9113845661", "9125959352", "9114221264"
M.SOUNDS = {
	Emerge = { id = ROAR, clip = "Emerge", at = 3.55, volume = 0.95, gap = 0.5 }, -- he is out and roars
	Crawl = { id = GROUND, volume = 0.4, from = 0.18, vary = 0.08, gap = 0.2 }, -- the hand grips the ground, once in every pull
	Slash = { id = SWING, clip = "Slash", at = 1.2, volume = 0.5, from = 0.04, vary = 0.05, gap = 0.2 }, -- loudest when the sword cuts
	Slam = { id = SLAM, clip = "Slam", at = 1.5, volume = 1, from = 0.26, vary = 0.05, gap = 0.2 },
	Summon = { id = "9114228524", clip = "Summon", at = 0.7, volume = 1.2, from = 0.1, gap = 0.3 },
	Spin = { id = SWING, clip = "Spin", at = 0.9, volume = 0.5, from = 0.04, gap = 0.2 }, -- one recording is as long as all the turns
	Wave = { id = SWING, clip = "Wave", at = 1.2, volume = 0.5, from = 0.04, vary = 0.05, gap = 0.2 },
	WaveHit = { id = SLAM, clip = "Wave", at = 1.5, volume = 1, from = 0.26, vary = 0.05, gap = 0.2 }, -- the sword hits the ground
	DiveOut = { id = SLAM, clip = "Dive", at = 2.9, volume = 1, from = 0.26, vary = 0.05, gap = 0.2 },
	DiveRoar = { id = ROAR, clip = "Dive", at = 2.95, volume = 0.7, from = 0.6, long = 0.9, vary = 0.05, gap = 0.5 },
	Hit = { id = "9120490790", volume = 0.6, from = 0.15, vary = 0.1, gap = 0.17 }, -- somebody has hit him; weapons hit many times a second
	Death = { id = "9120928067", clip = "Death", at = 1.5, volume = 0.7, gap = 0.3 }, -- the bones fall
} :: { [string]: Slot }
M.VOLUME = 0.6 -- of all of them together

local NEAR, FAR = 30, 260 -- studs: full volume up to NEAR, nothing past FAR
local FADE = 0.25 -- seconds, at the end of a sound with `long`

M.CLIPS = {} :: { [string]: { string } } -- which sounds an animation has
for name, s in M.SOUNDS do
	if s.clip then
		M.CLIPS[s.clip] = M.CLIPS[s.clip] or {}
		table.insert(M.CLIPS[s.clip], name)
	end
end

local group: SoundGroup? = nil
local last: { [string]: number } = {}

-- makes the group and loads the recordings before the first fight; waits
function M.load()
	if group then
		return
	end
	local all = Instance.new("SoundGroup")
	all.Name, all.Volume = "BoneKingSounds", M.VOLUME
	local limit = Instance.new("CompressorSoundEffect") -- several kings at once are not much louder than one
	limit.Threshold, limit.Ratio, limit.Attack, limit.Release, limit.GainMakeup = -16, 8, 0.02, 0.2, 0
	limit.Parent = all
	all.Parent = SoundService
	group = all
	local list, seen = {}, {}
	for _, s in M.SOUNDS do
		if s.id ~= "" and not seen[s.id] then
			seen[s.id] = true
			local one = Instance.new("Sound")
			one.SoundId = "rbxassetid://" .. s.id
			one.Parent = all -- never played, keeps the recording loaded
			table.insert(list, one)
		end
	end
	ContentProvider:PreloadAsync(list)
end

-- on = a part of the king; the sound goes away together with it
function M.play(name: string, on: BasePart)
	local s = M.SOUNDS[name]
	local now = os.clock()
	if s.id == "" or not group or now - (last[name] or -math.huge) < s.gap then
		return
	end
	last[name] = now
	local sound = on:FindFirstChild("King" .. name) :: Sound?
	if not sound then
		local one = Instance.new("Sound")
		one.Name = "King" .. name
		one.SoundId = "rbxassetid://" .. s.id
		one.RollOffMode = Enum.RollOffMode.InverseTapered
		one.RollOffMinDistance, one.RollOffMaxDistance = NEAR, FAR
		one.SoundGroup = group
		one.Parent = on
		sound = one
	end
	local it = sound :: Sound
	it.Volume = s.volume
	it.PlaybackSpeed = 1 + (math.random() * 2 - 1) * (s.vary or 0)
	it:Play()
	it.TimePosition = s.from or 0
	if s.long then
		TweenService:Create(it, TweenInfo.new(FADE, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, s.long - FADE), { Volume = 0 }):Play()
	end
end

return M
