--!strict
-- ServerScriptService.BossTotemModel: how a boss totem looks, before the click and after it. A STAND-IN made of a few plain parts
-- until the owner picks one of the five looks: only this file has to change then, SSS.BossTotems does not know what is inside.
local Model = {}

Model.SIZE = Vector3.new(4, 11, 4) -- the invisible box that stops players and the camera
Model.BUTTON = 5 -- studs from the ground to the button

local STONE, DARK = Color3.fromRGB(134, 146, 194), Color3.fromRGB(62, 64, 84)
local GLOW = Color3.fromRGB(255, 70, 50)

-- { size, middle seen from the ground under the totem, colour, glows after the click }
local PARTS: { { any } } = {
	{ Vector3.new(4, 1, 4), Vector3.new(0, 0.5, 0), DARK, false },
	{ Vector3.new(2.6, 8, 2.6), Vector3.new(0, 5, 0), STONE, false },
	{ Vector3.new(3.6, 2, 3.6), Vector3.new(0, 10, 0), DARK, false },
	{ Vector3.new(0.6, 0.6, 0.2), Vector3.new(-0.7, 6.8, -1.35), DARK, true }, -- eyes
	{ Vector3.new(0.6, 0.6, 0.2), Vector3.new(0.7, 6.8, -1.35), DARK, true },
	{ Vector3.new(1.6, 0.4, 0.2), Vector3.new(0, 5.4, -1.35), DARK, true }, -- mouth
}

-- ground = the point on the ground, LookVector = the front; on = somebody has already clicked it
function Model.build(ground: CFrame, on: boolean): Folder
	local look = Instance.new("Folder")
	look.Name = "Look"
	for _, about in PARTS do
		local lit = on and about[4]
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Size = about[1]
		part.CFrame = ground * CFrame.new(about[2])
		part.Color = if lit then GLOW else about[3]
		part.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Parent = look
	end
	return look
end

return Model
