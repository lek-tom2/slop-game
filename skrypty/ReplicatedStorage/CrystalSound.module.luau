-- ReplicatedStorage.CrystalSound: the sound of a collected exp crystal, only for the player who collected it.
-- KulkiWidok calls play(tier) when a crystal reaches the player: 1 = blue, 2 = purple, 3 = red.
-- Crystals collected in a row climb in pitch; purple and red add more voices. Numbers match the page the owner listened to.
local SoundService = game:GetService("SoundService")

local M = {}

M.SOUND_ID = "72303791147217" -- chosen by the owner; empty = silence
M.VOLUME = 0.025 -- set by the owner after hearing it in the game

local LADDER = { 0, 2, 4, 7, 9, 12 } -- semitones of the first crystals in a row
local TOP = { 14, 12, 9, 12 } -- then these repeat
local RESET = 0.8 -- seconds without a crystal: the pitch starts from the beginning
local GAP = 0.048 -- at least this much time between two crystals, so about 20 per second
local MAX_WAIT = GAP * 12 -- a crystal that would have to wait longer makes no sound
local DETUNE = 0.07 -- each voice is off by at most this many semitones, so a series sounds less mechanical
local VOICES = { -- [tier] = { { semitones above the crystal's pitch, volume, delay } }
	{ { 0, 1, 0 } },
	{ { 0, 1, 0 }, { 7, 0.6, 0.045 } },
	{ { 0, 1, 0 }, { 7, 0.6, 0.045 }, { 12, 0.55, 0.09 }, { -12, 0.75, 0 } },
}
local POOL_SIZE = 32

local pool, nextSound = {}, 1
local step, lastPick, lastStart = 0, -math.huge, -math.huge

-- the Sounds are made once and reused; call it early, so the first crystal is not late
function M.preload()
	if #pool > 0 or M.SOUND_ID == "" then
		return
	end
	local group = Instance.new("SoundGroup")
	group.Name = "CrystalSounds"
	group.Volume = 1
	local limiter = Instance.new("CompressorSoundEffect") -- many crystals at once must not crackle
	limiter.Threshold = -6
	limiter.Ratio = 12
	limiter.Attack = 0.001
	limiter.Release = 0.08
	limiter.GainMakeup = 0
	limiter.Parent = group
	for i = 1, POOL_SIZE do
		local sound = Instance.new("Sound")
		sound.Name = "CrystalSound"
		sound.SoundId = "rbxassetid://" .. M.SOUND_ID
		sound.SoundGroup = group
		sound.Parent = group
		pool[i] = sound
	end
	group.Parent = SoundService
end

local function playVoice(semitones, volume)
	local sound = pool[nextSound] -- the one that started the longest time ago
	nextSound = nextSound % #pool + 1
	sound.PlaybackSpeed = 2 ^ ((semitones + (math.random() * 2 - 1) * DETUNE) / 12)
	sound.Volume = volume * M.VOLUME
	sound.TimePosition = 0
	sound:Play()
end

function M.play(tier)
	M.preload()
	if #pool == 0 then
		return
	end
	local now = os.clock()
	if now - lastPick > RESET then
		step = 0
	end
	lastPick = now
	step += 1
	local pitch = LADDER[step] or TOP[(step - #LADDER - 1) % #TOP + 1]
	local start = math.max(now, lastStart + GAP)
	if start - now > MAX_WAIT then
		return
	end
	lastStart = start
	for _, voice in VOICES[tier] or VOICES[1] do
		local wait = start - now + voice[3]
		if wait > 0 then
			task.delay(wait, playVoice, pitch + voice[1], voice[2])
		else
			playVoice(pitch + voice[1], voice[2])
		end
	end
end

return M
