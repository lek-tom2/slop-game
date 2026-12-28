--!strict
-- StarterPlayerScripts.WeaponsView: draws the weapons of all players. The server (SSS.Weapons) counts the hits and sends the
-- beginning of every attack through RS.WeaponEvents; from there each player's own computer moves the blade and the hand.
-- A weapon is seen only while it attacks, between the attacks there is nothing at the player.
-- The children of this script: Scythe, Spear, Boulders, Revolver and Boomerang go with their player, Clock, Flask and Flying
-- (shurikens, cards, bullets) do not;
-- Halves = enemies killed by a weapon, Effects = pixels, dust and sparks, Art = models and pictures from RS.WeaponMeshes.
-- Who has which weapon is in the attribute "Loadout" of the player (SSS.Ataki). Which enemy was hurt or killed, and by which
-- weapon, comes from MobyWidok through RS.MobSignals.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MobCollision = require(RS:WaitForChild("MobCollision")) :: any -- .mobs = the table of enemies in MobyWidok
local MobSignals = require(RS:WaitForChild("MobSignals")) :: any
local Art = require(script:WaitForChild("Art")) :: any
local Boomerang = require(script:WaitForChild("Boomerang")) :: any
local Boulders = require(script:WaitForChild("Boulders")) :: any
local Clock = require(script:WaitForChild("Clock")) :: any
local Effects = require(script:WaitForChild("Effects")) :: any
local Flask = require(script:WaitForChild("Flask")) :: any
local Flying = require(script:WaitForChild("Flying")) :: any
local Halves = require(script:WaitForChild("Halves")) :: any
local Revolver = require(script:WaitForChild("Revolver")) :: any
local Scythe = require(script:WaitForChild("Scythe")) :: any
local Spear = require(script:WaitForChild("Spear")) :: any

local FLAT = Vector3.new(1, 0, 1)

local folder = Instance.new("Folder")
folder.Name = "WeaponsView"
folder.Parent = workspace
Art.load(folder)
Effects.load(folder)
Clock.load(folder)
Flask.load(folder)
Flying.load(folder)
Halves.load(folder)

---------------------------------------------------------------- who has which weapon
-- the weapons that go with their player; Clock, Flask and Flying draw the others for everybody
local VIEWS: { [string]: any } = { Boomerang = Boomerang, Boulders = Boulders, Revolver = Revolver, Scythe = Scythe, Spear = Spear }
type Carrier = { has: { [string]: boolean }, views: { [string]: any } } -- both by the name of the weapon
local carriers: { [Player]: Carrier } = {}

local function readLoadout(player: Player)
	local carrier = carriers[player]
	if not carrier then
		return
	end
	local has = {}
	local text = player:GetAttribute("Loadout")
	if typeof(text) == "string" then
		for _, weapon in HttpService:JSONDecode(text).weapons do
			has[weapon.id] = true
		end
	end
	carrier.has = has
	local views = carrier.views
	for id, View in VIEWS do
		if has[id] and not views[id] then
			views[id] = View.new(folder)
		elseif views[id] and not has[id] then
			views[id]:destroy()
			views[id] = nil
		end
	end
end

local function addPlayer(player: Player)
	if carriers[player] then
		return
	end
	carriers[player] = { has = {}, views = {} }
	player:GetAttributeChangedSignal("Loadout"):Connect(function()
		readLoadout(player)
	end)
	readLoadout(player)
end
Players.PlayerAdded:Connect(addPlayer)
Players.PlayerRemoving:Connect(function(player)
	local carrier = carriers[player]
	carriers[player] = nil
	for _, view in if carrier then carrier.views else {} do
		view:destroy()
	end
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
	elseif look.weapon == "Flask" then
		local root = rootOf(look.owner)
		Flask.attack(look, if root then root.Position else look.from)
	elseif look.weapon == "Flying" then
		Flying.news(look)
	else
		local carrier, root = carriers[look.owner], rootOf(look.owner)
		local view = carrier and carrier.views[look.weapon]
		if look.thrown then -- out of a gun, or straight from the player
			Flying.throw(look, if view and root then view:shoot(look, root.Position) else nil)
		elseif view and root then
			ground.FilterDescendantsInstances = { root.Parent :: Instance, folder }
			view:attack(look, workspace:Raycast(root.Position, Vector3.new(0, -6, 0), ground) ~= nil)
		end
	end
end)

---------------------------------------------------------------- enemies that were hurt or killed
-- What flies off an enemy: sparks (and chips) at every hit, pixels when it dies. way = how it dies, one of Halves.
-- few = how many sparks, for a weapon that hurts again and again
local LOOKS: { [string]: { sparks: string, few: number?, chips: string?, pixels: string, way: string } } = {
	Scythe = { sparks = "GreenStar", pixels = "SoulUp", way = "cut" },
	Clock = { sparks = "Star", pixels = "GoldUp", way = "cut" },
	Spear = { sparks = "VioletStar", pixels = "VioletUp", way = "throw" },
	Shuriken = { sparks = "Star", chips = "Steel", pixels = "SteelBits", way = "throw" },
	Cards = { sparks = "RedStar", pixels = "RedUp", way = "split" },
	Flask = { sparks = "AcidDrop", few = 3, pixels = "AcidUp", way = "melt" },
	Boulders = { sparks = "Star", chips = "Stone", pixels = "Dust", way = "fling" },
	Revolver = { sparks = "Star", chips = "Steel", pixels = "FireUp", way = "throw" },
	Boomerang = { sparks = "BlueStar", chips = "Steel", pixels = "MoonUp", way = "cut" },
}

local function sparks(name: string, mob: any, count: number)
	local height = math.min(mob.wzor.wysokosc * 0.6, 2.9)
	Effects.emit(name, CFrame.new(mob.p + Vector3.new(0, height, 0)), count)
end

local function hitLook(weapon: string?, mob: any): any
	local look = LOOKS[weapon :: any]
	if look and not mob.hidden then
		sparks(look.sparks, mob, look.few or 6)
		if look.chips then
			sparks(look.chips, mob, 8)
		end
		return look
	end
	return nil
end

-- Which way a weapon went through an enemy, level. From the nearest player who has it, unless the weapon knows more.
local function directionAt(weapon: string, enemy: Vector3): Vector3
	local away, distance, nearest = Vector3.xAxis, math.huge, nil :: any
	for player, carrier in carriers do
		local root = if carrier.has[weapon] then rootOf(player) else nil
		local to = if root then (enemy - root.Position) * FLAT else Vector3.zero
		if to.Magnitude > 0.1 and to.Magnitude < distance then
			away, distance, nearest = to.Unit, to.Magnitude, carrier.views[weapon]
		end
	end
	if nearest and nearest.direction then
		return nearest:direction(away, enemy)
	end
	return (if weapon == "Clock" then Clock.direction(enemy) else Flying.direction(weapon, enemy)) or away
end

local dead: { [number]: any } = {} -- killed a moment ago: the news about a critical hit comes after them

MobSignals.hit = function(mob, weapon)
	hitLook(weapon, mob)
end

MobSignals.killed = function(mob, weapon)
	local id = mob.czesc:GetAttribute("Id")
	if id then
		dead[id] = mob
		task.delay(0.5, function()
			dead[id] = nil
		end)
	end
	local look = hitLook(weapon, mob)
	if not look then
		return false
	end
	local width, height = mob.wzor.promien * 1.3, mob.wzor.wysokosc
	Effects.emit(look.pixels, CFrame.new(mob.p + Vector3.new(0, height * 0.45, 0)), 14, Vector3.new(width, 1.5, width))
	if look.way == "split" then
		Effects.emit("RedLine", CFrame.new(mob.p + Vector3.new(0, height * 0.5, 0)), height * 2.5, Vector3.new(0.3, height, 0.3))
	end
	return Halves.take(mob, look.way, directionAt(weapon, mob.p))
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
	for player, carrier in carriers do
		local root = rootOf(player)
		for _, view in carrier.views do
			if root then
				view:update(dt, root.Position, move)
			else
				view:stop() -- a dead player does not attack
			end
		end
	end
	Clock.update(dt, move)
	Flask.update(dt, move)
	Flying.update(dt, move)
	Halves.update(dt, move)
	Effects.update(dt)
	for i = #parts, count + 1, -1 do
		parts[i], frames[i] = nil :: any, nil :: any
	end
	if count > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
