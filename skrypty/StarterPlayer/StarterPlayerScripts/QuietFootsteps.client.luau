--!strict
-- StarterPlayerScripts.QuietFootsteps: no walking sound, for every player's character.
-- Roblox's RbxCharacterSounds puts one sound per action in the HumanoidRootPart; only "Running" is muted.
local Players = game:GetService("Players")

local function onSound(sound: Instance)
	if sound.Name == "Running" and (sound:IsA("Sound") or sound:IsA("AudioPlayer")) then
		(sound :: any).Volume = 0 -- RbxCharacterSounds starts and stops it, but never changes this volume
	end
end

local function onPart(part: Instance)
	if part.Name == "HumanoidRootPart" then
		part.ChildAdded:Connect(onSound)
		for _, child in part:GetChildren() do
			onSound(child)
		end
	end
end

local function onCharacter(character: Model)
	character.ChildAdded:Connect(onPart) -- the root part can stream in later
	for _, child in character:GetChildren() do
		onPart(child)
	end
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	onPlayer(player)
end
