--!strict
-- ServerScriptService.BossSummonModel: how the boss summoner looks. A STAND-IN made of a few plain parts until the owner picks one
-- of the five looks: only this file has to change then, SSS.BossSummon knows just the measures and build().
local Model = {}

Model.SIZE = Vector3.new(6, 9, 6) -- the invisible box that stops players; the look should stay within 8 studs of the middle
Model.BUTTON = 5 -- studs from the ground to the button

export type State = "ready" | "summoning" | "used"

local STONE, DARK = Color3.fromRGB(125, 130, 144), Color3.fromRGB(62, 64, 84)
local GLOW: { [State]: Color3 } = {
	ready = Color3.fromRGB(255, 205, 50), summoning = Color3.fromRGB(255, 70, 50), used = DARK,
}

-- { size, middle seen from the ground under the summoner, colour; nil = it glows }
local PARTS: { { size: Vector3, at: Vector3, color: Color3? } } = {
	{ size = Vector3.new(6, 1, 6), at = Vector3.new(0, 0.5, 0), color = DARK },
	{ size = Vector3.new(3, 5, 3), at = Vector3.new(0, 3.5, 0), color = STONE },
	{ size = Vector3.new(4.4, 1, 4.4), at = Vector3.new(0, 6.5, 0), color = DARK },
	{ size = Vector3.new(2, 2, 2), at = Vector3.new(0, 8, 0) },
}

-- ground = the point on the ground, its LookVector = the front. Nothing in the look stops players: the box does it
function Model.build(ground: CFrame, state: State): Folder
	local look = Instance.new("Folder")
	look.Name = "Look"
	for _, about in PARTS do
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Size = about.size
		part.CFrame = ground * CFrame.new(about.at)
		part.Color = about.color or GLOW[state]
		part.Material = if about.color or state == "used" then Enum.Material.SmoothPlastic else Enum.Material.Neon
		part.Parent = look
	end
	return look
end

return Model
