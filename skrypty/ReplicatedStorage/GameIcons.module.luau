--!strict
-- ReplicatedStorage.GameIcons: small pictures of weapons and scrolls, for the HUD and for the cards after a new level.
--   GameIcons.apply(imageLabel, "Scythe")  -- shows this picture in the ImageLabel; false when there is no such picture
-- A picture is one cell of a sheet. Cells are 128 x 128 px (32 x 32 pixels, each 4 px wide), 7 in a row, with 4 px of empty
-- space around each one. For a new picture write its name at the place it has on the sheet.
local CELL, SPACE, COLUMNS = 128, 4, 7

-- image = "" as long as the sheet is not uploaded; its pictures do not exist then
local SHEETS: { { image: string, icons: { string } } } = {
	{ image = "rbxassetid://76385270797867", icons = { "Scythe", "Spear", "Shuriken", "Cards", "Clock" } }, -- weapons: WeaponIcons of the group
	{ image = "rbxassetid://74743044557233", icons = { "Flask", "Boulders", "Revolver", "Boomerang" } }, -- weapons: WeaponIcons2 of the group
	{
		image = "rbxassetid://109673347780255", -- scrolls: ScrollIcons of the group
		icons = {
			"Damage", "AttackSpeed", "CritChance", "CritDamage", "MoveSpeed", "Projectiles", "Lifesteal",
			"Shield", "Armor", "MaxHP", "Regeneration", "Gold", "Exp", "Difficulty",
			"Luck", "Size",
		},
	},
}

local GameIcons = {}

local found: { [string]: { image: string, offset: Vector2 } } = {}
for _, sheet in SHEETS do
	for i, name in sheet.icons do
		if sheet.image ~= "" then
			local column, row = (i - 1) % COLUMNS, (i - 1) // COLUMNS
			local step = CELL + 2 * SPACE
			found[name] = { image = sheet.image, offset = Vector2.new(SPACE + column * step, SPACE + row * step) }
		end
	end
end

function GameIcons.has(name: string?): boolean
	return found[name or ""] ~= nil
end

-- The sampling stays Default: at 48 px a pixel of the picture is 1.5 px wide, and Pixelated would leave out some of them (the
-- eyes of the skull, the lines around the cards).
function GameIcons.apply(label: ImageLabel, name: string?): boolean
	local icon = found[name or ""]
	label.Visible = icon ~= nil
	if icon then
		label.Image = icon.image
		label.ImageRectOffset = icon.offset
		label.ImageRectSize = Vector2.new(CELL, CELL)
		label.ResampleMode = Enum.ResamplerMode.Default
		label.ScaleType = Enum.ScaleType.Fit
	end
	return icon ~= nil
end

return GameIcons
