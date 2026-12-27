-- ServerScriptService.Purchases: more uses of REMOVE, SKIP and SHUFFLE under the level cards, bought for Robux.
-- What is sold: SSS.PurchaseConfig. button = "remove", "skip" or "shuffle".
--   Purchases.offer(player, button)  -- { robux, uses } when he can buy more uses of it now, nil when not
--   Purchases.prompt(player, button) -- opens the purchase window of Roblox
--   Purchases.left(player, button)   -- bought uses that he can use now
--   Purchases.spend(player, button)  -- takes one of them
-- Bought uses stay until he uses them, also when he dies or leaves.
--
-- Each player has one entry in the data store "Purchases", User_<id>:
--   { version = 1, uses = { remove = 3, skip = 0, shuffle = 1 }, done = { ids of the last changes } }
-- The server never writes there what it remembers. Every purchase and every use is a change with its own id, added to whatever
-- is saved at that moment, and a change whose id is already in done is left out. So nothing counts twice and nothing gets lost
-- when Roblox reports a purchase again or on two servers at once, when an answer does not come back, or when reading fails.
-- A purchase is confirmed to Roblox only after it is saved. If the server closes before that, Roblox reports it again the next
-- time the player comes.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local RunService = game:GetService("RunService")
local PurchaseConfig = require(script.Parent:WaitForChild("PurchaseConfig"))

local STORE = if RunService:IsStudio() then "PurchasesTest" else "Purchases" -- in Studio a purchase costs nothing
local VERSION = 1 -- of an entry; a higher one needs a way to read the old entries in read
local REMEMBERED = 200 -- ids in done
local LONGEST_PAUSE = 10 -- seconds between tries when Roblox does not answer
local CLOSING = 25 -- a closing server waits so long for what is not saved yet (Roblox gives it 30 s)
local PROMPT_PAUSE = 1 -- a second click on a button that has just opened the purchase window does nothing for so long

type Change = {
	id: string, -- PurchaseId, or a new one for a use
	button: string,
	count: number, -- 3 = bought, -1 = used
	saved: boolean?, -- nil = it still waits, false = it cannot be saved here
}
type Entry = { version: number, uses: { [string]: number }, done: { string } }
type Account = {
	here: boolean, -- the player is on this server
	uses: { [string]: number }?, -- as saved, nil = not read yet
	unreadable: boolean, -- the entry is not from this version of the game, so nothing in it may be changed
	waiting: { Change }, -- not saved yet
	working: boolean, -- sync is running
	mayRandom: boolean, -- he may buy random things; false until Roblox answers
	promptedAt: number,
}

local Purchases = {}

local accounts: { [number]: Account } = {} -- [UserId]
local prices: { [string]: number } = {} -- [button] = Robux; empty = Roblox has not answered yet
local listener: ((Player, string, string) -> ())? = nil
local buttonOf: { [number]: string } = {} -- [product id]
for button, productId in PurchaseConfig.products do
	if productId ~= 0 then
		buttonOf[productId] = button
	end
end

local function accountOf(userId: number): Account
	local account = accounts[userId]
	if not account then
		account = { here = false, unreadable = false, waiting = {}, working = false, mayRandom = false, promptedAt = -math.huge }
		accounts[userId] = account
	end
	return account
end

local function tell(userId: number, note: string, button: string)
	local player = Players:GetPlayerByUserId(userId)
	if player and listener then
		task.spawn(listener, player, note, button)
	end
end

---------------------------------------------------------------- the data store
-- an entry as a new table; nil = this version of the game does not know what is saved there
local function read(saved: any): Entry?
	if saved == nil then
		return { version = VERSION, uses = {}, done = {} }
	end
	if type(saved) ~= "table" or saved.version ~= VERSION or type(saved.uses) ~= "table" or type(saved.done) ~= "table" then
		return nil
	end
	return { version = VERSION, uses = table.clone(saved.uses), done = table.clone(saved.done) }
end

local store: any = nil

-- Saves the change, or only reads when there is none. Returns the uses that are saved then, nil when the entry is not readable.
local function request(userId: number, change: Change?): { [string]: number }?
	store = store or DataStoreService:GetDataStore(STORE)
	local key = `User_{userId}`
	local entry: Entry? = nil
	if change then
		store:UpdateAsync(key, function(saved)
			local new = read(saved)
			entry = new
			if not new or table.find(new.done, change.id) then
				return nil -- nothing is written
			end
			new.uses[change.button] = math.max(0, (new.uses[change.button] or 0) + change.count)
			table.insert(new.done, change.id)
			if #new.done > REMEMBERED then
				table.remove(new.done, 1)
			end
			return new, { userId }
		end)
	else
		local options = Instance.new("DataStoreGetOptions")
		options.UseCache = false
		entry = read((store:GetAsync(key, options)))
	end
	return if entry then entry.uses else nil
end

-- Studio may use data stores only when it is allowed in the settings of the experience
local function noAccess(problem: any): boolean
	local text = string.lower(tostring(problem))
	return string.find(text, "not allowed") ~= nil or string.find(text, "must publish") ~= nil or string.find(text, "not enabled") ~= nil
end
-- then a test works anyway, but only until it ends
local function inMemory(): any
	local saved = {}
	return {
		GetAsync = function(_, key)
			return saved[key]
		end,
		UpdateAsync = function(_, key, change)
			saved[key] = change(saved[key]) or saved[key]
		end,
	}
end

-- Reads what a player has and saves the changes that wait, one after another. It never gives up: when Roblox does not answer,
-- it tries again after a while.
local function sync(userId: number)
	local account = accounts[userId]
	if account.working then
		return -- the change that has just come will be saved by the one that is running
	end
	account.working = true
	local pause = 1
	while not account.unreadable and (account.waiting[1] or account.here and not account.uses) do
		local change = account.waiting[1]
		local ok, result = pcall(request, userId, change)
		if ok and result then
			pause = 1
			account.uses = result
			if change then
				table.remove(account.waiting, 1)
				change.saved = true
				if change.count > 0 then
					tell(userId, "bought", change.button)
				end
			end
		elseif ok then
			warn(`[PURCHASES] the entry of {userId} is not from this version of the game, so it stays as it is`)
			account.unreadable = true
		elseif RunService:IsStudio() and noAccess(result) then
			warn("[PURCHASES] Studio may not use data stores, so what is bought stays only until the end of this test")
			store = inMemory()
		else
			warn(`[PURCHASES] {if change then "saving" else "reading"} of {userId} failed, next try in {pause} s: {result}`)
			task.wait(pause)
			pause = math.min(pause * 2, LONGEST_PAUSE)
		end
	end
	if account.unreadable then
		for _, change in account.waiting do
			change.saved = false
		end
		table.clear(account.waiting)
	end
	account.working = false
	if not account.here then
		accounts[userId] = nil
	end
end

local function save(userId: number, change: Change)
	table.insert(accountOf(userId).waiting, change)
	task.spawn(sync, userId)
end

---------------------------------------------------------------- Roblox
-- Roblox calls it for every purchase of every product of the game, also a few times for the same one. A game can have only one
-- such function. Products that give something else can have their own: MarketplaceService:BindReceiptHandler with their ids.
local function onReceipt(receipt: any): Enum.ProductPurchaseDecision
	local button = buttonOf[receipt.ProductId]
	if not button then
		warn(`[PURCHASES] product {receipt.ProductId} is not in PurchaseConfig`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local change: Change = { id = receipt.PurchaseId, button = button, count = PurchaseConfig.uses }
	save(receipt.PlayerId, change)
	while change.saved == nil do
		task.wait(0.1)
	end
	return if change.saved then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end

-- asks Roblox until it answers or nobody needs the answer any more
local function ask(what: string, question: () -> any, needed: () -> boolean): any
	local pause = 1
	while needed() do
		local ok, answer = pcall(question)
		if ok then
			return answer
		end
		if pause == 1 then
			warn(`[PURCHASES] no answer about {what}, asking again: {answer}`)
		end
		task.wait(pause)
		pause = math.min(pause * 2, LONGEST_PAUSE)
	end
	return nil
end

local function loadPrice(button: string, productId: number)
	local info = ask(`product {productId}`, function()
		return MarketplaceService:GetProductInfoAsync(productId, Enum.InfoType.Product)
	end, function()
		return true
	end)
	prices[button] = info.PriceInRobux
	if not info.PriceInRobux then
		warn(`[PURCHASES] product {productId} ({button}) has no price on Roblox`)
	end
end

local function join(player: Player)
	local account = accountOf(player.UserId)
	account.here = true
	task.spawn(sync, player.UserId)
	local policy = ask(`the rules for {player.UserId}`, function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end, function()
		return player.Parent ~= nil
	end)
	if policy then
		account.mayRandom = policy.ArePaidRandomItemsRestricted == false
	end
end

local function leave(player: Player)
	local account = accounts[player.UserId]
	if account then
		account.here = false
		if not account.working then
			accounts[player.UserId] = nil
		end
	end
end

local function close()
	local function waits(): boolean
		for _, account in accounts do
			if account.waiting[1] then
				return true
			end
		end
		return false
	end
	local deadline = os.clock() + CLOSING
	while waits() and os.clock() < deadline do
		task.wait(0.1)
	end
end

-- onChange(player, note, button) comes when this button is different now: "bought" = the purchase is saved, "cancelled" = he has
-- closed the purchase window
function Purchases.start(onChange: (Player, string, string) -> ())
	if not next(buttonOf) then
		return -- nothing is for sale
	end
	listener = onChange
	MarketplaceService.ProcessReceipt = onReceipt
	-- only to see that he has not bought anything; what he has bought comes to onReceipt
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, isPurchased)
		local button = buttonOf[productId]
		if not button then
			return
		end
		if accounts[userId] then
			accounts[userId].promptedAt = -math.huge -- the next window may open at once
		end
		if not isPurchased then
			tell(userId, "cancelled", button)
		end
	end)
	for productId, button in buttonOf do
		task.spawn(loadPrice, button, productId)
	end
	Players.PlayerAdded:Connect(join)
	Players.PlayerRemoving:Connect(leave)
	for _, player in Players:GetPlayers() do
		task.spawn(join, player)
	end
	game:BindToClose(close)
end

---------------------------------------------------------------- for SSS.Ataki
-- his account when it is read and the rules of his country let him have more uses of this button
local function usable(player: Player, button: string): Account?
	local account = accounts[player.UserId]
	if account and account.uses and not account.unreadable and (account.mayRandom or not PurchaseConfig.random[button]) then
		return account
	end
	return nil
end

function Purchases.offer(player: Player, button: string): { robux: number, uses: number }?
	if not usable(player, button) or not prices[button] then
		return nil
	end
	return { robux = prices[button], uses = PurchaseConfig.uses }
end

-- false = he cannot buy it
function Purchases.prompt(player: Player, button: string): boolean
	if not Purchases.offer(player, button) then
		return false
	end
	local account = accounts[player.UserId]
	if os.clock() - account.promptedAt < PROMPT_PAUSE then
		return true -- it is just opening
	end
	account.promptedAt = os.clock()
	return (pcall(function()
		MarketplaceService:PromptProductPurchase(player, PurchaseConfig.products[button])
	end))
end

function Purchases.left(player: Player, button: string): number
	local account = usable(player, button)
	if not account then
		return 0
	end
	local left = account.uses[button] or 0
	for _, change in account.waiting do
		if change.button == button and change.count < 0 then
			left += change.count
		end
	end
	return math.max(0, left)
end

-- false = he has none
function Purchases.spend(player: Player, button: string): boolean
	if Purchases.left(player, button) == 0 then
		return false
	end
	save(player.UserId, { id = HttpService:GenerateGUID(false), button = button, count = -1 })
	return true
end

return Purchases
