--!strict
-- ReplicatedStorage.BoneKingSounds: the sounds of the boss Bone King, heard from where he is. StarterPlayerScripts.BoneKings calls
-- play() at the right moment of the animation. An empty id = silence and nothing is made.
local SoundService = game:GetService("SoundService")

local M = {}

-- id = number of the sound; at = second of the animation at which it starts (Crawl, Spin and DiveOut: see BoneKings; Hit and Death: at once);
-- volume; vary = every time higher or lower by up to that part; gap = at least so many seconds between two of them, for all kings
M.SOUNDS = {
	Emerge = { id = "", at = 0.4, volume = 0.5, vary = 0, gap = 0.1 }, -- comes out of the ground
	Crawl = { id = "", volume = 0.3, vary = 0.08, gap = 0.1 }, -- the hand grips the ground, once in every pull
	Slash = { id = "", at = 1.35, volume = 0.5, vary = 0.05, gap = 0.1 }, -- the sword starts to move
	Slam = { id = "", at = 1.5, volume = 0.6, vary = 0.05, gap = 0.1 }, -- the hand hits the ground
	Summon = { id = "", at = 0.8, volume = 0.5, vary = 0, gap = 0.1 }, -- the sword is up
	Spin = { id = "", volume = 0.5, vary = 0.05, gap = 0.1 }, -- once in every turn
	Wave = { id = "", at = 1.5, volume = 0.6, vary = 0.05, gap = 0.1 }, -- the sword hits the ground and the spikes come out
	Dive = { id = "", at = 0.6, volume = 0.5, vary = 0, gap = 0.1 }, -- sinks into the ground
	DiveOut = { id = "", volume = 0.6, vary = 0, gap = 0.1 }, -- jumps out of it
	Hit = { id = "", volume = 0.25, vary = 0.1, gap = 0.12 }, -- somebody has hit him; the gap matters, weapons hit many times a second
	Death = { id = "", volume = 0.6, vary = 0, gap = 0.1 },
} :: { [string]: { id: string, at: number?, volume: number, vary: number, gap: number } }

local NEAR, FAR = 30, 260 -- studs: full volume up to NEAR, nothing past FAR

local group: SoundGroup? = nil
local last: { [string]: number } = {}

-- on = a part of the king; the sound goes away together with it
function M.play(name: string, on: BasePart)
	local s = M.SOUNDS[name]
	local now = os.clock()
	if s.id == "" or now - (last[name] or -math.huge) < s.gap then
		return
	end
	last[name] = now
	if not group then
		local all = Instance.new("SoundGroup")
		all.Name = "BoneKingSounds"
		all.Volume = 1
		all.Parent = SoundService
		group = all
	end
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
	it.PlaybackSpeed = 1 + (math.random() * 2 - 1) * s.vary
	it.TimePosition = 0
	it:Play()
end

return M
