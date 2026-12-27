--!strict
-- StarterPlayerScripts.WeaponsView: draws the weapons of all players. The server (SSS.Weapons) counts the hits and sends the
-- beginning of every attack through RS.WeaponEvents; from there each player's own computer moves the blade and the hand.
-- The children of this script: Scythe, Spear and Hand (shurikens and cards that wait to be thrown) are always at a player,
-- Clock and Flying (what was thrown) are not; Halves = enemies killed by a weapon, Effects = pixels, dust and sparks,
-- Art = models and pictures from RS.WeaponMeshes.
-- Who has which weapon is in the attribute "Loadout" of the player (SSS.Ataki). Which enemy was hurt or killed, and by which
-- weapon, comes from MobyWidok through RS.MobSignals.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MobCollision = require(RS:WaitForChild("MobCollision")) :: any -- .mobs = the table of enemies in MobyWidok
local MobSignals = require(RS:WaitForChild("MobSignals")) :: any
local Art = require(script:WaitForChild("Art")) :: any
local Clock = require(script:WaitForChild("Clock")) :: any
local Effects = require(script:WaitForChild("Effects")) :: any
local Flying = require(script:WaitForChild("Flying")) :: any
local Halves = require(script:WaitForChild("Halves")) :: any
local Hand = require(script:WaitForChild("Hand")) :: any
local Scythe = require(script:WaitForChild("Scythe")) :: any
local Spear = require(script:WaitForChild("Spear")) :: any

local TURNS = 9 -- how fast the weapons follow when their player turns
local CARDS_WIDE = 2.2 -- studs: the cards are in the left hand, so the spears wait farther away from it
local FLAT = Vector3.new(1, 0, 1)
local TAU = 2 * math.pi

local folder = Instance.new("Folder")
folder.Name = "WeaponsView"
folder.Parent = workspace
Art.load(folder)
Effects.load(folder)
Clock.load(folder)
Flying.load(folder)
Halves.load(folder)

---------------------------------------------------------------- who has which weapon
-- what is always seen at a player; a clock is only on the ground
local VIEWS: { [string]: (home: Instance) -> any } = {
	Scythe = Scythe.new,
	Spear = Spear.new,
	Shuriken = function(home)
		return Hand.new(home, "Shuriken")
	end,
	Cards = function(home)
		return Hand.new(home, "Cards")
	end,
}
type Carrier = {
	views: { [string]: any }, -- [weapon]
	yaw: number?, -- which way the player looks, a moment late
	left: number, -- how much room the cards take, also a moment late
	clock: number, -- seconds, for the slow movement of what waits
}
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
	local views = carrier.views
	for id, new in VIEWS do
		if has[id] and not views[id] then
			views[id] = new(folder)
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
	carriers[player] = { views = {}, yaw = nil, left = 0, clock = math.random() * 10 }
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
	elseif look.weapon == "Flying" then
		Flying.news(look)
	else
		local carrier, root = carriers[look.owner], rootOf(look.owner)
		local view = carrier and carrier.views[look.weapon]
		if view and root then
			ground.FilterDescendantsInstances = { root.Parent :: Instance, folder }
			view:attack(look, workspace:Raycast(root.Position, Vector3.new(0, -6, 0), ground) ~= nil)
		end
	end
end)

---------------------------------------------------------------- enemies that were hurt or killed
-- What flies off an enemy: sparks (and chips) at every hit, pixels when it dies. way = how it dies, one of Halves.
local LOOKS: { [string]: { sparks: string, chips: string?, pixels: string, way: string } } = {
	Scythe = { sparks = "GreenStar", pixels = "SoulUp", way = "cut" },
	Clock = { sparks = "Star", pixels = "GoldUp", way = "cut" },
	Spear = { sparks = "VioletStar", pixels = "VioletUp", way = "throw" },
	Shuriken = { sparks = "Star", chips = "Steel", pixels = "SteelBits", way = "throw" },
	Cards = { sparks = "RedStar", pixels = "RedUp", way = "split" },
}

local function sparks(name: string, mob: any, count: number)
	local height = math.min(mob.wzor.wysokosc * 0.6, 2.9)
	Effects.emit(name, CFrame.new(mob.p + Vector3.new(0, height, 0)), count)
end

local function hitLook(weapon: string?, mob: any): any
	local look = LOOKS[weapon :: any]
	if look and not mob.hidden then
		sparks(look.sparks, mob, 6)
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
		local root, view = rootOf(player), carrier.views[weapon]
		local to = if root then (enemy - root.Position) * FLAT else Vector3.zero
		if (view or not VIEWS[weapon]) and to.Magnitude > 0.1 and to.Magnitude < distance then
			away, distance, nearest = to.Unit, to.Magnitude, view
		end
	end
	if weapon == "Scythe" and nearest then
		return nearest:direction(away)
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

-- where a player is for the views: at = the middle, turn = which way they look, left = room for the cards in the left hand,
-- clock = for slow movement up and down
type Stand = { at: Vector3, turn: CFrame, left: number, clock: number }
local function standOf(carrier: Carrier, root: BasePart, dt: number): Stand
	local look = root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local old = carrier.yaw or yaw
	local share = 1 - math.exp(-TURNS * dt)
	old += ((yaw - old + math.pi) % TAU - math.pi) * share
	carrier.yaw = old
	carrier.left += ((if carrier.views.Cards then CARDS_WIDE else 0) - carrier.left) * share
	carrier.clock += dt
	return { at = root.Position, turn = CFrame.Angles(0, old, 0), left = carrier.left, clock = carrier.clock }
end

RunService.PreRender:Connect(function(dt)
	if workspace:GetAttribute("MobyPauza") == true then
		dt = 0
	end
	count = 0
	for player, carrier in carriers do
		local root = rootOf(player)
		local stand = if root then standOf(carrier, root, dt) else nil
		for _, view in carrier.views do
			view:show(stand ~= nil)
			if stand then
				view:update(dt, stand, MobCollision.mobs, move)
			end
		end
	end
	Clock.update(dt, move)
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
