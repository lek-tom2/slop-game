-- ServerScriptService.PurchaseConfig: what can be bought for Robux. How it works: ServerScriptService.Purchases.
-- When a player has used up REMOVE, SKIP or SHUFFLE under the level cards, he can buy more uses of that one button.
-- These numbers are not in the BALANCE panel, because they have to be the same as in the products on Roblox.
return {
	uses = 3, -- one purchase gives so many; the names of the products say it too

	-- ids from create.roblox.com > tak > Monetization > Developer Products, 0 = this one is not sold. The price is read from the
	-- product. With all three 0 nothing is sold, read or saved.
	products = { remove = 0, skip = 0, shuffle = 0 },

	-- Roblox calls a SHUFFLE bought for Robux a paid random item: https://create.roblox.com/docs/production/monetization/paid-random-items
	-- A player from a country that forbids them cannot buy it, and the ones he already has wait. He has to be able to see the
	-- chances before every purchase and every use of a bought one: under the cards with ODDS, in the chest window a click on
	-- REMOVE shows them first. REMOVE makes the other cards and items more likely, so it is treated the same way as SHUFFLE.
	random = { remove = true, skip = false, shuffle = true },
}
