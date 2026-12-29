--!strict
-- ServerScriptService.Shop (place "Lobby"): sells what is in RS.ShopConfig for silver (gems in the profile). A client only says what it wants; the price and
-- whether it may be bought are checked here, and SSS.Profile takes the silver and gives the thing in one change.
-- The windows open from anywhere in the lobby, also with the prompt at the Part workspace.Lobby.ShopSpot (level of the floor, front to
-- the players). What is for Robux: skins are passes (Roblox remembers who has them, so they are not in the profile and the game has
-- to ask Roblox too), silver is developer products. Their purchase windows are opened by the client, given out only here.
-- RS.Shop (RemoteEvent), client -> server:
--   "buy", "weapon" or "skin", id        "buy", "upgrade", id, level (the one he wants to have)
--   "equip", weapon, id of a skin or nil     "weapon", id, true or false (whether it can come on his cards)
-- server -> client:
--   "state", { gems, weapons, skins, upgrades, equipped, off }, or nil when the profile is not loaded
--   "answer", nil when it worked, otherwise a text why not
local MarketplaceService = game:GetService("MarketplaceService")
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

local passes: { [Player]: { [string]: boolean } } = {} -- [id of a skin] = he has its pass

local function send(player: Player, data: any)
	local skins = if data then table.clone(data.owned.skin) else {}
	for id in passes[player] or {} do
		skins[id] = true
	end
	remote:FireClient(player, "state", if data then {
		gems = data.gems, weapons = data.owned.weapon, skins = skins, upgrades = data.upgrades, equipped = data.equipped.skin,
		off = data.equipped.off,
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
		if not thing or not thing.price then -- without a price it is only for Robux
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
	local pass = false
	if id ~= nil then
		local skin = Config.find(Config.SKINS, id)
		if not skin or skin.weapon ~= weapon then
			return TEXT.failed
		end
		pass = passes[player] ~= nil and passes[player][id] == true
		if skin.price ~= 0 and not pass and not data.owned.skin[id] then
			return TEXT.locked
		end
	end
	if data.equipped.skin[weapon] == id then
		return nil
	end
	local answer = Profile.equipSkin(player, weapon, id, pass)
	return if answer == "ok" then nil else TEXT[answer] or TEXT.failed
end

local function useWeapon(player: Player, data: any, id: any, on: any): string?
	if not Config.find(Config.WEAPONS, id) or type(on) ~= "boolean" or id == Config.START then
		return TEXT.failed
	elseif not Config.hasWeapon(data.owned.weapon, id) then
		return TEXT.locked
	elseif on == not data.equipped.off[id] then
		return nil
	elseif not on and Config.countOn(data.owned.weapon, data.equipped.off) <= Config.LEAST then
		return `KEEP AT LEAST {Config.LEAST} WEAPONS`
	end
	local answer = Profile.useWeapon(player, id, on)
	return if answer == "ok" then nil else TEXT[answer] or TEXT.failed
end
local DO = { buy = buy, equip = equip, weapon = useWeapon } :: { [any]: any }

local working: { [Player]: boolean } = {}
local lastAt: { [Player]: number } = {}
remote.OnServerEvent:Connect(function(player: Player, what: any, a: any, b: any, c: any)
	if type(what) ~= "string" or not DO[what] or working[player] then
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
	local data = Profile.get(player)
	if not OPEN then
		answer("OPENS SOON")
	elseif not data then
		answer("LOADING, TRY AGAIN")
	else
		working[player] = true
		local ok, text = pcall(DO[what], player, data, a, b, c)
		working[player] = nil
		if not ok then
			warn(`[SHOP] {text}`)
			text = TEXT.failed
		end
		answer(text)
	end
end)

---------------------------------------------------------------- Robux
-- asks Roblox whether he has the pass; right after a purchase the answer can come late, so it can ask a few times
local function checkPass(player: Player, skin: any, times: number)
	for try = 1, times do
		local ok, has = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, skin.pass)
		end)
		if not player.Parent then
			return
		elseif ok and has then
			passes[player] = passes[player] or {}
			passes[player][skin.id] = true
			send(player, Profile.get(player))
			return
		end
		if try < times then
			task.wait(2)
		end
	end
end
-- the event alone is no proof, a cheater can send it
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, pass, bought)
	for _, skin in Config.SKINS do
		if bought and skin.pass == pass and pass ~= 0 then
			checkPass(player, skin, 10)
		end
	end
end)
local function join(player: Player)
	for _, skin in Config.SKINS do
		if skin.pass and skin.pass ~= 0 then
			task.spawn(checkPass, player, skin, 3)
		end
	end
end

-- Roblox repeats a purchase until it hears PurchaseGranted, also when the player comes back later
MarketplaceService.ProcessReceipt = function(receipt: any): Enum.ProductPurchaseDecision
	for _, pack in Config.SILVER do
		if pack.product ~= 0 and pack.product == receipt.ProductId then
			local player = Players:GetPlayerByUserId(receipt.PlayerId)
			while player and player.Parent do
				if Profile.addSilver(player, pack.silver, receipt.PurchaseId) == "ok" then
					return Enum.ProductPurchaseDecision.PurchaseGranted
				end
				task.wait(1) -- the profile is loading or saving something else
			end
		end
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet -- also for products of the game, which gives them itself
end

Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(player)
	passes[player] = nil
	working[player] = nil
	lastAt[player] = nil
end)

Profile.onChange(send)
Profile.start()
for _, player in Players:GetPlayers() do
	send(player, Profile.get(player)) -- loaded before this script started
	join(player)
end
