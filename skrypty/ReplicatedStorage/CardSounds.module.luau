--!strict
-- ReplicatedStorage.CardSounds: sounds of the window with cards, only for the player who has it open. One uploaded file holds all
-- of them (RS.CardWindowConfig), with silence in between. They were made for the times in RS.CardShow, so change both together.
local ContentProvider = game:GetService("ContentProvider")
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Config = require(RS:WaitForChild("CardWindowConfig"))

local CardSounds = {}

CardSounds.VOLUME = 0.25 -- chosen by the owner, all sounds of the window at once

-- [name] = where it starts and ends in the file, and how long before the moment seen on the screen it has to start (seconds)
local SOUNDS: { [string]: { number } } = {
	deck = { 0.2, 0.712, 0.005 },
	fan = { 0.9, 1.45, 0.017 },
	-- a card leaves the hand and lands: 0 = left, 1 = middle, 2 = right
	throw0 = { 1.65, 2.119, 0.024 },
	throw1 = { 2.3, 2.775, 0.021 },
	throw2 = { 2.95, 3.433, 0.027 },
	land0 = { 3.6, 4.098, 0.06 },
	land1 = { 4.25, 4.757, 0.037 },
	land2 = { 4.95, 5.436, 0.035 },
	-- before an epic and a legendary card turns over
	charge3 = { 5.6, 6.32, 0.258 },
	charge4 = { 6.5, 7.465, 0.539 },
	-- a card shows its face: tier 1 to 4, then which one it is, 0 to 2
	reveal10 = { 7.65, 8.268, 0.094 },
	reveal11 = { 8.45, 9.039, 0.088 },
	reveal12 = { 9.2, 9.768, 0.076 },
	reveal20 = { 9.95, 10.654, 0.093 },
	reveal21 = { 10.85, 11.535, 0.087 },
	reveal22 = { 11.7, 12.365, 0.075 },
	reveal30 = { 12.55, 13.265, 0.089 },
	reveal31 = { 13.45, 14.149, 0.085 },
	reveal32 = { 14.3, 14.988, 0.073 },
	reveal40 = { 15.15, 16.474, 0.081 },
	reveal41 = { 16.65, 17.971, 0.079 },
	reveal42 = { 18.15, 19.464, 0.071 },
	hover = { 19.65, 19.95, 0.029 },
	press = { 20.1, 20.36, 0.012 },
	deny = { 20.55, 20.97, 0.028 },
	-- REMOVE
	aim = { 21.15, 21.95, 0.012 },
	stamp = { 22.1, 22.555, 0.041 },
	rip = { 22.75, 23.65, 0.006 },
	-- cards that nobody took go back to the hand
	turn = { 23.8, 24.246, 0.07 },
	gather = { 24.4, 24.818, 0.012 },
	-- SHUFFLE
	collect = { 25, 25.55, 0.017 },
	riffle = { 25.75, 26.41, -0.011 },
	square = { 26.6, 27.062, 0.041 },
	skip = { 27.25, 27.864, -0.032 },
	-- the chosen card, tier 1 to 4
	pick1 = { 28.05, 29.468, 0.022 },
	pick2 = { 29.65, 31.208, 0.022 },
	pick3 = { 31.4, 33.073, 0.022 },
	pick4 = { 33.25, 35.035, 0.022 },
	fly = { 35.2, 35.766, -0.067 },
	slot1 = { 35.95, 37.06, 0.022 },
	slot2 = { 37.25, 38.541, 0.022 },
	slot3 = { 38.7, 40.292, 0.022 },
	slot4 = { 40.45, 42.267, 0.029 },
}

-- A Sound that is played again while it can still be heard starts over and cuts itself off. The mouse runs over the cards faster
-- than HOVER ends, and buttons can be clicked quickly, so these have several Sounds that take turns.
local VOICES: { [string]: number } = { hover = 8, press = 3, deny = 3, aim = 3 }

type Made = { voices: { Sound }, next: number }
local made: { [string]: Made } = {}

-- how long before its moment a sound has to start
function CardSounds.lead(name: string): number
	return SOUNDS[name][3]
end

-- makes the Sounds and loads the file (yields); without this the first window would be silent for a moment
function CardSounds.preload()
	if Config.SOUND_ID == "" or next(made) then
		return
	end
	local group = Instance.new("SoundGroup")
	group.Name = "CardSounds"
	group.Volume = CardSounds.VOLUME
	local all: { Instance } = {}
	for name, place in SOUNDS do
		local voices: { Sound } = {}
		for n = 1, VOICES[name] or 1 do
			local sound = Instance.new("Sound")
			sound.Name = name
			sound.SoundId = Config.SOUND_ID
			sound.PlaybackRegionsEnabled = true
			sound.PlaybackRegion = NumberRange.new(place[1], place[2])
			sound.SoundGroup = group
			sound.Parent = group
			voices[n] = sound
			table.insert(all, sound)
		end
		made[name] = { voices = voices, next = 1 }
	end
	group.Parent = SoundService
	ContentProvider:PreloadAsync(all) -- every one: a Sound that is not loaded yet starts late
end

function CardSounds.play(name: string)
	local m = made[name]
	if m then
		local sound = m.voices[m.next] -- the one that started the longest time ago
		m.next = m.next % #m.voices + 1
		sound.TimePosition = SOUNDS[name][1]
		sound:Play()
	end
end

function CardSounds.stop()
	for _, m in made do
		for _, sound in m.voices do
			sound:Stop()
		end
	end
end

return CardSounds
