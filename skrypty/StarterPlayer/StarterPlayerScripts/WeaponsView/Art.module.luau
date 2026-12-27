--!strict
-- StarterPlayerScripts.WeaponsView.Art: copies of the models and flat pictures from ReplicatedStorage.WeaponMeshes.
-- budowanie/WeaponMeshes.build.luau makes them in the editor and writes into their attributes how to use them.
local ContentProvider = game:GetService("ContentProvider")
local RS = game:GetService("ReplicatedStorage")

local templates = RS:WaitForChild("WeaponMeshes")

export type Model = {
	part: MeshPart,
	look: SurfaceAppearance?,
	trail: Trail?, -- the light it leaves behind
	ends: { [Attachment]: Vector3 }, -- both sides of the trail at scale 1
	middle: Vector3, -- of the part, in the space of the model at scale 1
	size: Vector3, -- of the part at scale 1
	scale: number,
	glow: number,
	clear: number, -- its transparency when it is visible: glass is not 0
}
type Side = { gui: SurfaceGui, picture: ImageLabel, under: boolean }
export type Flat = {
	part: Part,
	sides: { Side }, -- the upper one, sometimes also the one seen from below
	cell: number, columns: number, -- pixels of one frame and how many of them are next to each other
	size: number, scale: number,
	shown: number?,
}

local Art = {}

-- So that the first attack does not wait for its pictures. PreloadAsync leaves out the ones on models: Roblox gets them when
-- the model is drawn for the first time, and a clock would be grey for a moment. So a tiny copy of every such model is always
-- drawn deep under the ground.
function Art.load(folder: Instance)
	task.spawn(function()
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
		for _, template in templates:GetChildren() do
			if template:FindFirstChildOfClass("SurfaceAppearance") then
				local copy = template:Clone() :: MeshPart
				copy.Size, copy.CFrame, copy.CastShadow = Vector3.one * 0.05, CFrame.new(0, -60, 0), false
				copy.Parent = folder
			end
		end
		ContentProvider:PreloadAsync({ templates })
	end)
end

---------------------------------------------------------------- models
function Art.model(name: string): Model
	local part = templates:WaitForChild(name):Clone() :: MeshPart
	local ends = {}
	for _, child in part:GetChildren() do
		if child:IsA("Attachment") then
			ends[child] = child.Position
		end
	end
	return {
		part = part, look = part:FindFirstChildOfClass("SurfaceAppearance"), trail = part:FindFirstChildOfClass("Trail"), ends = ends,
		middle = part:GetAttribute("Middle") :: Vector3, size = part.Size, scale = 1, glow = 1, clear = part.Transparency,
	}
end

-- where the part of the model has to be when the model stands in this frame
function Art.place(model: Model, frame: CFrame, scale: number): CFrame
	if math.abs(model.scale - scale) > 1e-4 then
		model.scale = scale
		model.part.Size = model.size * scale
		for attachment, position in model.ends do
			attachment.Position = position * scale
		end
	end
	return frame * CFrame.new(model.middle * scale)
end

function Art.show(model: Model, visible: boolean)
	local transparency = if visible then model.clear else 1
	if model.part.Transparency ~= transparency then
		model.part.Transparency = transparency
	end
end

-- Whether the model leaves light behind. What is already in the air disappears by itself.
function Art.shine(model: Model, on: boolean)
	local trail = model.trail
	if trail and trail.Enabled ~= on then
		trail.Enabled = on
	end
end

-- how much the bright places of the model shine, 1 = a little
function Art.glow(model: Model, strength: number)
	strength = math.round(strength * 20) / 20
	if model.look and model.glow ~= strength then
		model.glow = strength
		model.look.EmissiveStrength = strength
	end
end

---------------------------------------------------------------- flat pictures: up in the picture is -Z of the part, right is +X
function Art.flat(name: string): Flat
	local part = templates:WaitForChild(name):Clone() :: Part
	local sides = {}
	for _, gui in part:GetChildren() :: { any } do
		table.insert(sides, { gui = gui, picture = gui.Picture, under = gui.Face == Enum.NormalId.Bottom })
	end
	return {
		part = part, sides = sides,
		cell = part:GetAttribute("Cell") :: number, columns = part:GetAttribute("Columns") :: number,
		size = part.Size.X, scale = 1, shown = nil,
	}
end

function Art.scale(flat: Flat, scale: number)
	if math.abs(flat.scale - scale) > 1e-4 then
		flat.scale = scale
		flat.part.Size = Vector3.new(flat.size * scale, 0.05, flat.size * scale)
	end
end

-- shows one frame (0 = the first one, nil = nothing); mirrored = left and right change places
function Art.frame(flat: Flat, frame: number?, mirrored: boolean?)
	local key = frame and (if mirrored then -1 - frame else frame)
	if key == flat.shown then
		return
	end
	flat.shown = key
	for _, side in flat.sides do
		side.gui.Enabled = frame ~= nil
		if frame then
			local cell = flat.cell
			local x, y = frame % flat.columns * cell, frame // flat.columns * cell
			local flipped = (mirrored == true) ~= side.under
			side.picture.ImageRectOffset = Vector2.new(if flipped then x + cell else x, y)
			side.picture.ImageRectSize = Vector2.new(if flipped then -cell else cell, cell)
		end
	end
end

return Art
