--!strict
-- StarterPlayerScripts.WeaponsView: draws the weapons of all players. The server (SSS.Weapons) counts the hits and sends the
-- beginning of every attack through RS.WeaponEvents; from there each player's own computer moves the blade and the hand.
-- The children of this script: Scythe, Clock (one weapon each), Halves (enemies cut in two), Effects (pixels, dust, sparks),
-- Art (models and pictures from RS.WeaponModels).
-- MobyWidok tells through RS.MobSignals which enemy was hurt or killed; here we look which attack it was in.
-- Who has a scythe is in the attribute "Loadout" of the player (SSS.Ataki).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MobCollision = require(RS:WaitForChild("MobCollision")) :: any -- .mobs = the table of enemies in MobyWidok
local MobSignals = require(RS:WaitForChild("MobSignals")) :: any
local Art = require(script:WaitForChild("Art")) :: any
local Clock = require(script:WaitForChild("Clock")) :: any
local Effects = require(script:WaitForChild("Effects")) :: any
local Halves = require(script:WaitForChild("Halves")) :: any
local Scythe = require(script:WaitForChild("Scythe")) :: any

local folder = Instance.new("Folder")
folder.Name = "WeaponsView"
folder.Parent = workspace
Art.load(folder)
Effects.load(folder)
Clock.load(folder)
Halves.load(folder)

---------------------------------------------------------------- who has a scythe
local scythes: { [Player]: any } = {}

local function setScythe(player: Player, has: boolean)
	local scythe = scythes[player]
	if has and not scythe then
		scythes[player] = Scythe.new(folder)
	elseif scythe and not has then
		scythe:destroy()
		scythes[player] = nil
	end
end

local function readLoadout(player: Player)
	local has = false
	local text = player:GetAttribute("Loadout")
	if typeof(text) == "string" then
		for _, weapon in HttpService:JSONDecode(text).weapons do
			has = has or weapon.id == "Scythe"
		end
	end
	setScythe(player, has)
end

local function addPlayer(player: Player)
	player:GetAttributeChangedSignal("Loadout"):Connect(function()
		readLoadout(player)
	end)
	readLoadout(player)
end
Players.PlayerAdded:Connect(addPlayer)
Players.PlayerRemoving:Connect(function(player)
	setScythe(player, false)
end)
for _, player in Players:GetPlayers() do
	addPlayer(player)
end

-- the middle of a living player
local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then root else nil
end

---------------------------------------------------------------- attacks
local ground = RaycastParams.new() -- enemies cannot be hit by rays, so only the player has to be left out
ground.FilterType = Enum.RaycastFilterType.Exclude

local events = RS:WaitForChild("WeaponEvents") :: RemoteEvent
events.OnClientEvent:Connect(function(look)
	if look.weapon == "Clock" then
		Clock.attack(look)
	elseif look.weapon == "Scythe" then
		local scythe, root = scythes[look.owner], rootOf(look.owner)
		if scythe and root then
			ground.FilterDescendantsInstances = { root.Parent :: Instance, folder }
			scythe:attack(look, workspace:Raycast(root.Position, Vector3.new(0, -6, 0), ground) ~= nil)
		end
	end
end)

---------------------------------------------------------------- enemies that were hurt or killed
local function blowOn(mob: any): any
	for player, scythe in scythes do
		local root = rootOf(player)
		local blow = root and scythe:blow(root.Position, mob.p, mob.wzor.promien)
		if blow then
			return blow
		end
	end
	return Clock.blow(mob.p, mob.wzor.promien)
end

local dead: { [number]: any } = {} -- killed a moment ago: the news about a critical hit comes after them

local function sparks(name: string, mob: any, count: number)
	local height = math.min(mob.wzor.wysokosc * 0.6, 2.9)
	Effects.emit(name, CFrame.new(mob.p + Vector3.new(0, height, 0)), count)
end

MobSignals.hit = function(mob)
	local blow = not mob.hidden and blowOn(mob)
	if blow then
		sparks(blow.sparks, mob, 6)
	end
end

MobSignals.killed = function(mob)
	local id = mob.czesc:GetAttribute("Id")
	if id then
		dead[id] = mob
		task.delay(0.5, function()
			dead[id] = nil
		end)
	end
	local blow = blowOn(mob)
	if not blow then
		return false
	end
	sparks(blow.sparks, mob, 6)
	return Halves.take(mob, blow)
end

-- 6 bytes for every enemy this player has just hurt, written by SSS.DamageNumbers: id, damage (below zero = a critical hit)
(RS:WaitForChild("DamageNumbers") :: UnreliableRemoteEvent).OnClientEvent:Connect(function(_, dealt: buffer?)
	for o = 0, (if dealt then buffer.len(dealt) else 0) - 6, 6 do
		local id = buffer.readu16(dealt :: buffer, o)
		local mob = MobCollision.mobs[id] or dead[id]
		if mob and not mob.hidden and buffer.readf32(dealt :: buffer, o + 2) < 0 then
			sparks("Crit", mob, 16)
		end
	end
end)

---------------------------------------------------------------- every frame
local parts: { BasePart }, frames: { CFrame } = {}, {}
local count = 0
local function move(part: BasePart, frame: CFrame)
	count += 1
	parts[count], frames[count] = part, frame
end

RunService.PreRender:Connect(function(dt)
	if workspace:GetAttribute("MobyPauza") == true then
		dt = 0
	end
	count = 0
	for player, scythe in scythes do
		local root = rootOf(player)
		scythe:show(root ~= nil)
		if root then
			scythe:update(dt, root, MobCollision.mobs, move)
		end
	end
	Clock.update(dt, move)
	Halves.update(dt, move)
	Effects.update(dt)
	for i = #parts, count + 1, -1 do
		parts[i], frames[i] = nil :: any, nil :: any
	end
	if count > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
