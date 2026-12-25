-- Run by hand in the editor: puts the weapons from ReplicatedStorage.WeaponModels on the display (WystawaBETA > WEAPONS),
-- in the row of the mobs, to the left of the Slime. They are as big as in the game and don't move.
-- It replaces only its own folder, so run it again when WeaponModels changes.
local WeaponModels = require(game:GetService("ReplicatedStorage").WeaponModels:Clone()) -- a copy: the editor remembers the old code
local display = workspace.WystawaBETA
local LABEL = display.MOBS.Slime:FindFirstChildWhichIsA("BillboardGui", true).Parent -- all labels look like this one
local ROW, FIRST, STEP = 1074, 498.2, 18.4 -- X of the row, Z of the Spear, distance between two weapons (the same as between the mobs)

local function turn(x, y, z)
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- { model, place, scale } in studs. The viewer looks from -Z, and what flies forwards in the game points up here.
local UP = turn(90, 0, 0)
local WEAPONS = {
	{ "Spear", { { "Spear", UP } } },
	{ "Boomerang", { { "Boomerang", UP } } },
	{ "Orbit Stones", {} },
	{ "Acid Flask", {
		{ "Puddle", CFrame.identity, Vector3.new(0.45, 1, 0.45) }, -- as in the first moment after the splash; a whole one would hide the flask
		{ "Flask", CFrame.new(0, 0.75, 0) * turn(0, -28, 0) },
	} },
}
for i = 0, 1 do -- the ribbons hang on both sides of the shaft
	local tied = UP * turn(0, 0, 50 + i * 180) * CFrame.new(0, 0.2, 1.3) * turn(-22, 0, 0)
	table.insert(WEAPONS[1][2], { "Ribbon", tied })
	table.insert(WEAPONS[1][2], { "RibbonEnd", tied * CFrame.new(0, 0, 0.58) * turn(18, 0, 0) })
end
for i = 0, 2 do -- as many as at level 1, but closer to each other
	table.insert(WEAPONS[3][2], { "Stone", turn(0, i * 120, 0) * CFrame.new(0, 0, 2.4) * turn(9, 35 + i * 100, -7) })
end

local folder = Instance.new("Folder")
folder.Name = "WEAPONS"
for i, weapon in WEAPONS do
	local name = weapon[1]
	local model = Instance.new("Model")
	model.Name = name
	for _, piece in weapon[2] do
		local built, scale = WeaponModels.new(piece[1], model), piece[3] or Vector3.one
		for n, part in built.parts do
			local offset = built.offsets[n]
			part.Size *= scale
			part.CFrame = piece[2] * (offset.Rotation + offset.Position * scale)
			part.CanQuery = true -- can be clicked in the editor, like everything on the display
		end
	end
	model.WorldPivot = CFrame.identity
	local box, size = model:GetBoundingBox()
	model.WorldPivot = CFrame.new(0, box.Y - size.Y / 2, 0) -- it stands on its lowest point
	local z = FIRST + (i - 1) * STEP
	model:PivotTo(CFrame.new(ROW, 0, z) * turn(0, 90, 0))
	model.Parent = folder

	local label = LABEL:Clone()
	label.Name = name
	local gui = label:FindFirstChildWhichIsA("BillboardGui")
	gui.Size = UDim2.fromScale(1.35 * #name + 1.8, 2.7)
	gui:FindFirstChildWhichIsA("TextLabel").Text = name
	label.Parent = model:FindFirstChildWhichIsA("BasePart")
	label.WorldCFrame = CFrame.new(ROW, size.Y + 2, z)
end

local old = display:FindFirstChild("WEAPONS")
if old then
	old.Parent = nil -- not Destroy, so that Undo brings it back
end
folder.Parent = display
return folder
