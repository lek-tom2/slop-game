--!strict
-- ReplicatedStorage.ShopConfig (in the lobby and in the game): what the shop in the lobby sells for silver and what everybody has from
-- the start. The owner has not chosen the list and the prices yet, so all of them are a proposal. This is the only file to change.
--   price = 0  everybody has it from the start, the shop shows it as owned
--   price > 0  locked until it is bought
--   no line    it is not in the shop, and everybody has it
-- Silver comes from the wheel of fortune (WheelConfig), about 50 for a spin. An id is written in the saves of players, so it must
-- not change later; names and prices can. A list without lines has no tab in the window.
-- For Robux: SKINS with a pass and SILVER packs. Their prices are set on Roblox and read from there, robux is only our proposal for
-- them. pass or product = 0: not made on Roblox yet, so not for sale. Silver can be bought, so it must never pay for anything
-- random (no spins of the wheel for silver): that would be a paid random item with its own rules.
export type Weapon = { id: string, name: string, text: string, price: number }
export type Upgrade = { id: string, name: string, step: number, percent: boolean, prices: { number } }
-- price = in silver; a skin for Robux has a pass instead of it
export type Skin = { id: string, name: string, weapon: string, tint: Color3, price: number?, pass: number?, robux: number? }
export type Pack = { id: string, silver: number, product: number, robux: number }

local C = {}

-- false = nobody can buy anything (only in Studio, for tests) and nothing is locked. For the owner to turn on.
C.OPEN = false
-- The part for Robux is only a design (the owner, 29.12.2026: he will set the prices himself). false = nobody sees it; only Studio
-- shows it, with the proposed prices, and nothing can be bought.
C.ROBUX_OPEN = false
C.START = "Scythe" -- the weapon a run begins with (LEVELS.startWeapon in BalanceConfig); it cannot be taken off
C.LEAST = 4 -- so many weapons have to stay equipped: a run has 4 places for weapons

-- id as in BalanceConfig.UPGRADES and GameIcons
C.WEAPONS = {
	{ id = "Scythe", name = "SCYTHE", text = "CUTS IN FRONT OF YOU", price = 0 }, -- a run begins with it, so it stays free
	{ id = "Spear", name = "SPEAR", text = "STABS EVERYONE IN A LINE", price = 0 },
	{ id = "Shuriken", name = "SHURIKEN", text = "HITS THE NEAREST ENEMY", price = 0 },
	{ id = "Cards", name = "CARDS", text = "CUT ENEMIES IN HALF", price = 0 },
	{ id = "Flask", name = "ACID FLASK", text = "LEAVES A PUDDLE OF ACID", price = 0 },
	{ id = "Clock", name = "CLOCK", text = "CUTS EVERYONE INSIDE", price = 150 },
	{ id = "Boomerang", name = "BOOMERANG", text = "FLIES OUT AND COMES BACK", price = 250 },
	{ id = "Boulders", name = "BOULDERS", text = "ROLL AROUND YOU", price = 350 },
	{ id = "Revolver", name = "REVOLVER", text = "BULLETS JUMP BETWEEN ENEMIES", price = 450 },
} :: { Weapon }

-- id = the scroll in BalanceConfig.UPGRADES with the same stat; step = what one level gives, in percent or as a number;
-- prices = of the levels one after another, so their number is the highest level
local PRICES = { 40, 80, 120, 160, 200 }
C.UPGRADES = {
	{ id = "Damage", name = "DAMAGE", step = 2, percent = true, prices = PRICES },
	{ id = "MaxHP", name = "MAX HP", step = 4, percent = false, prices = PRICES },
	{ id = "MoveSpeed", name = "MOVE SPEED", step = 1, percent = true, prices = PRICES },
	{ id = "Gold", name = "GOLD", step = 4, percent = true, prices = PRICES },
	{ id = "Exp", name = "EXP", step = 3, percent = true, prices = PRICES },
	{ id = "Luck", name = "LUCK", step = 2, percent = true, prices = PRICES },
} :: { Upgrade }

-- another color of a weapon; the weapon has to be owned first
local GOLD = Color3.fromRGB(255, 200, 60)
C.SKINS = {
	{ id = "ScytheBlood", name = "BLOOD SCYTHE", weapon = "Scythe", tint = Color3.fromRGB(255, 90, 90), price = 200 },
	{ id = "ScytheGold", name = "GOLDEN SCYTHE", weapon = "Scythe", tint = GOLD, price = 400 },
	{ id = "SpearFrost", name = "FROST SPEAR", weapon = "Spear", tint = Color3.fromRGB(110, 220, 255), price = 200 },
	{ id = "ShurikenEmber", name = "EMBER SHURIKEN", weapon = "Shuriken", tint = Color3.fromRGB(255, 130, 60), price = 200 },
	{ id = "ShurikenGold", name = "GOLDEN SHURIKEN", weapon = "Shuriken", tint = GOLD, price = 400 },
	{ id = "CardsToxic", name = "TOXIC CARDS", weapon = "Cards", tint = Color3.fromRGB(140, 255, 90), price = 200 },
	{ id = "CardsRoyal", name = "ROYAL CARDS", weapon = "Cards", tint = Color3.fromRGB(110, 150, 255), price = 200 },
	{ id = "ClockVoid", name = "VOID CLOCK", weapon = "Clock", tint = Color3.fromRGB(190, 110, 255), price = 200 },
	{ id = "BoomerangEmber", name = "EMBER BOOMERANG", weapon = "Boomerang", tint = Color3.fromRGB(255, 130, 60), price = 200 },
	{ id = "RevolverGold", name = "GOLDEN REVOLVER", weapon = "Revolver", tint = GOLD, price = 400 },
	-- For Robux. Only for weapons that everybody has: a skin that its buyer cannot use is against the rules of Roblox. For the money
	-- they should get their own look later, not only a color.
	{ id = "ScytheInferno", name = "INFERNO SCYTHE", weapon = "Scythe", tint = Color3.fromRGB(255, 110, 40), pass = 0, robux = 249 },
	{ id = "SpearStorm", name = "STORM SPEAR", weapon = "Spear", tint = Color3.fromRGB(255, 235, 90), pass = 0, robux = 149 },
	{ id = "ShurikenVoid", name = "VOID SHURIKEN", weapon = "Shuriken", tint = Color3.fromRGB(190, 110, 255), pass = 0, robux = 99 },
	{ id = "CardsDiamond", name = "DIAMOND CARDS", weapon = "Cards", tint = Color3.fromRGB(120, 240, 255), pass = 0, robux = 99 },
	{ id = "FlaskLove", name = "LOVE POTION", weapon = "Flask", tint = Color3.fromRGB(255, 130, 200), pass = 0, robux = 99 },
} :: { Skin }

C.SILVER = {
	{ id = "Silver1", silver = 500, product = 0, robux = 49 },
	{ id = "Silver2", silver = 1500, product = 0, robux = 129 },
	{ id = "Silver3", silver = 4000, product = 0, robux = 299 },
} :: { Pack }

function C.find(list: { any }, id: any): any
	for _, thing in list do
		if thing.id == id then
			return thing
		end
	end
	return nil
end

-- owned = { [id] = true } from the profile, nil when it is not loaded
function C.hasWeapon(owned: { [string]: boolean }?, id: string): boolean
	local weapon = C.find(C.WEAPONS, id)
	return not weapon or weapon.price == 0 or (owned ~= nil and owned[id] == true)
end

-- how many weapons can come on his cards; off = equipped.off from the profile
function C.countOn(owned: { [string]: boolean }?, off: { [string]: boolean }): number
	local count = 0
	for _, weapon in C.WEAPONS do
		if C.hasWeapon(owned, weapon.id) and not off[weapon.id] then
			count += 1
		end
	end
	return count
end

return C
