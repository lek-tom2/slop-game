--!strict
-- ServerScriptService.Shop (place "Lobby"): sells what is in RS.ShopConfig for silver (gems in the profile). A client only says what it wants; the price and
-- whether it may be bought are checked here, and SSS.Profile takes the silver and gives the thing in one change.
-- The shop is at the Part workspace.Lobby.ShopSpot (level of the floor, front to the players).
-- RS.Shop (RemoteEvent), client -> server:
--   "buy", "weapon" or "skin", id        "buy", "upgrade", id, level (the one he wants to have)
--   "equip", weapon, id of a skin or nil
-- server -> client:
--   "state", { gems, weapons, skins, upgrades, equipped }, or nil when the profile is not loaded
--   "answer", nil when it worked, otherwise a text why not
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(RS:WaitForChild("ShopConfig")) :: any
local Profile = require(script.Parent:WaitForChild("Profile")) :: any

local OPEN = Config.OPEN or RunService:IsStudio()
local PAUSE = 0.3 -- seconds between two requests of one player
local TEXT = {
	poor = "NOT ENOUGH SILVER", owned = "ALREADY YOURS", level = "TRY AGAIN", locked = "BUY IT FIRST", busy = "WAIT A MOMENT", failed = "SAVE FAILED, RETRY",
} :: { [string]: string }

local remote = Instance.new("RemoteEvent")
remote.Name = "Shop"
remote.Parent = RS
local spot = workspace:WaitForChild("Lobby"):WaitForChild("ShopSpot") :: BasePart

local place = Instance.new("Attachment")
place.Name = "ShopPrompt"
place.Position = Vector3.new(0, 4, -5) -- in front of the counter
place.Parent = spot
local prompt = Instance.new("ProximityPrompt")
prompt.Name = "Prompt"
prompt.ActionText = "OPEN"
prompt.ObjectText = "SHOP"
prompt.MaxActivationDistance = 14
prompt.RequiresLineOfSight = false
prompt.Parent = place

local function send(player: Player, data: any)
	remote:FireClient(player, "state", if data then {
		gems = data.gems, weapons = data.owned.weapon, skins = data.owned.skin, upgrades = data.upgrades, equipped = data.equipped.skin,
	} else nil)
end

-- nil = it worked
local function buy(player: Player, data: any, kind: any, id: any, level: any): string?
	local price
	if kind == "upgrade" then
		local upgrade = Config.find(Config.UPGRADES, id)
		price = upgrade and type(level) == "number" and upgrade.prices[level]
		if not price then
			return TEXT.failed
		elseif (data.upgrades[id] or 0) ~= level - 1 then
			return TEXT.level
		end
	elseif kind == "weapon" or kind == "skin" then
		local thing = Config.find(if kind == "weapon" then Config.WEAPONS else Config.SKINS, id)
		if not thing then
			return TEXT.failed
		elseif thing.price == 0 or data.owned[kind][id] then
			return TEXT.owned
		elseif kind == "skin" and not Config.hasWeapon(data.owned.weapon, thing.weapon) then
			return "BUY THE WEAPON FIRST"
		end
		price = thing.price
	else
		return TEXT.failed
	end
	if data.gems < price then
		return TEXT.poor -- without asking the data store
	end
	local answer = if kind == "upgrade" then Profile.upgrade(player, id, level, price) else Profile.buy(player, kind, id, price)
	return if answer == "ok" then nil else TEXT[answer] or TEXT.failed
end

local function equip(player: Player, data: any, weapon: any, id: any): string?
	if not Config.find(Config.WEAPONS, weapon) then
		return TEXT.failed
	end
	if id ~= nil then
		local skin = Config.find(Config.SKINS, id)
		if not skin or skin.weapon ~= weapon then
			return TEXT.failed
		elseif skin.price > 0 and not data.owned.skin[id] then
			return TEXT.locked
		end
	end
	if data.equipped.skin[weapon] == id then
		return nil
	end
	local answer = Profile.equipSkin(player, weapon, id)
	return if answer == "ok" then nil else TEXT[answer] or TEXT.failed
end

local working: { [Player]: boolean } = {}
local lastAt: { [Player]: number } = {}
remote.OnServerEvent:Connect(function(player: Player, what: any, a: any, b: any, c: any)
	if (what ~= "buy" and what ~= "equip") or working[player] then
		return
	end
	local function answer(text: string?)
		if player.Parent then
			remote:FireClient(player, "answer", text)
		end
	end
	local now = os.clock()
	if now - (lastAt[player] or -math.huge) < PAUSE then
		answer(TEXT.busy)
		return
	end
	lastAt[player] = now
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local data = Profile.get(player)
	if not OPEN then
		answer("OPENS SOON")
	elseif not root or (root.Position - spot.Position).Magnitude > Config.REACH then
		answer("COME CLOSER")
	elseif not data then
		answer("LOADING, TRY AGAIN")
	else
		working[player] = true
		local ok, text = pcall(if what == "buy" then buy else equip, player, data, a, b, c)
		working[player] = nil
		if not ok then
			warn(`[SHOP] {text}`)
			text = TEXT.failed
		end
		answer(text)
	end
end)
Players.PlayerRemoving:Connect(function(player)
	working[player] = nil
	lastAt[player] = nil
end)

Profile.onChange(send)
Profile.start()
for _, player in Players:GetPlayers() do
	send(player, Profile.get(player)) -- loaded before this script started
end
