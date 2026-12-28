--!strict
-- ReplicatedStorage.BoneKingView: puts a pose of BoneKingMotion into a model of the Bone King (a copy of ReplicatedStorage.BoneKing).
-- Only looks, for the client. The parts are anchored; bones are moved with Transform, whole parts with BulkMoveTo.
local Config = require(script.Parent:WaitForChild("BoneKingConfig")) :: any
local Motion = require(script.Parent:WaitForChild("BoneKingMotion"))

local WHOLE = { Runes = "haR", Eyes = "eyes", Heart = "heart" } -- parts without bones: which bone carries them

local View = {}
View.__index = View

-- from the units of the design (looks at +Z) to studs (looks at -Z)
local function studs(place: CFrame, unit: number): CFrame
	local x, y, z, a, b, c, d, e, f, g, h, i = place:GetComponents()
	return CFrame.new(-x * unit, y * unit, -z * unit, a, -b, c, -d, e, -f, g, -h, i)
end

-- times = how much bigger than the model of the game. nil when a piece of the model is not there yet (streaming)
function View.new(model: Model, times: number?)
	local scale = times or 1
	if scale ~= 1 then
		model:ScaleTo(scale)
	end
	local unit: number = Config.SCALE * scale -- studs in one unit of the design
	local bones: { { bone: Bone, name: string, rest: CFrame, back: CFrame } } = {}
	local parts: { BasePart } = {}
	local middles: { CFrame } = {}
	local carried: { string | false } = {}
	local sizes: { Vector3 } = {}
	for _, name in { "Body1", "Body2", "Gems", "Runes", "Eyes", "Heart" } do
		local part = model:FindFirstChild(name)
		if not part or not part:IsA("BasePart") then
			return nil
		end
		table.insert(parts, part)
		table.insert(middles, CFrame.new((part:GetAttribute("Middle") :: Vector3) * scale))
		table.insert(carried, (WHOLE :: any)[name] or false)
		table.insert(sizes, (part:GetAttribute("FullSize") :: Vector3) * scale)
		for _, bone in part:GetChildren() do
			if bone:IsA("Bone") then
				local rest = studs(CFrame.new(Config.PIVOT[bone.Name]), unit)
				table.insert(bones, { bone = bone, name = bone.Name, rest = rest, back = rest:Inverse() })
			end
		end
	end
	return setmetatable({
		model = model,
		unit = unit,
		heart = studs(CFrame.new(Config.PIVOT.heart), unit),
		bones = bones,
		parts = parts,
		middles = middles,
		carried = carried,
		sizes = sizes,
		light = model:FindFirstChildWhichIsA("PointLight", true),
		places = table.create(#parts, CFrame.identity),
	}, View)
end

export type View = typeof(assert(View.new(nil :: any)))

-- ground = the place on the ground under him, he looks along its -Z
function View.show(self: View, ground: CFrame, pose: Motion.Pose, o: Motion.Params)
	local moved: { [string]: CFrame } = {}
	for name, place in pose do
		moved[name] = studs(place, self.unit)
	end
	for _, b in self.bones do
		b.bone.Transform = b.back * moved[b.name] * b.rest
	end
	for i, part in self.parts do
		local bone = self.carried[i]
		local place = self.middles[i]
		if bone then
			local size = if part.Name == "Heart" then o.heart elseif part.Name == "Eyes" then o.eyes else 1
			if size ~= 1 or part.Size ~= self.sizes[i] then
				part.Size = self.sizes[i] * (if part.Name == "Eyes" then Vector3.new(1, math.max(size, 0.05), 1) else Vector3.one * math.max(size, 0.05))
			end
			part.Transparency = if size > 0.05 then 0 else 1
			if part.Name == "Heart" then
				place = self.heart * CFrame.new((place.Position - self.heart.Position) * size)
			end
			place = moved[bone] * place
		end
		self.places[i] = ground * place
	end
	workspace:BulkMoveTo(self.parts, self.places, Enum.BulkMoveMode.FireCFrameChanged)
	local light = self.light
	if light then
		light.Brightness = 0.5 * o.heart ^ 2
		light.Enabled = o.heart > 0.05
	end
end

return View
