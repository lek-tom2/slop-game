--!strict
-- StarterPlayerScripts.GolemView.Ground: the floor of the map and what the attacks of a golem draw on it.
local Ground = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
local map: Instance? = nil -- its children are the floor; what lies deeper in it (trees, rocks) is left out

-- the floor under this place, and which way is up from it
function Ground.at(x: number, from: number, z: number, depth: number): (number?, Vector3)
	if not map or not map.Parent then -- SSS.Mapa makes a new map when the server starts
		map = workspace:FindFirstChild("Mapa")
		params.FilterDescendantsInstances = { map :: any }
	end
	for _ = 1, 4 do
		local hit = workspace:Raycast(Vector3.new(x, from, z), Vector3.new(0, -depth, 0), params)
		if not hit then
			break
		elseif hit.Instance.Parent == map then
			return hit.Position.Y, if hit.Normal.Y > 0.7 then hit.Normal else Vector3.yAxis
		end
		from, depth = hit.Position.Y - 0.01, depth - hit.Distance
	end
	return nil, Vector3.yAxis
end

function Ground.part(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return part
end

-- a place: something invisible to put rings and particles on
function Ground.point(name: string): Part
	local part = Ground.part(name)
	part.Size, part.Transparency = Vector3.one * 0.2, 1
	return part
end

-- a flat ring that lies on `base` (its Y is up)
function Ground.ring(base: Part, color: Color3, transparency: number): CylinderHandleAdornment
	local ring = Instance.new("CylinderHandleAdornment")
	ring.Adornee = base
	ring.CFrame = CFrame.Angles(math.pi / 2, 0, 0)
	ring.Height = 0.15
	ring.Color3 = color
	ring.Transparency = transparency
	ring.Parent = base
	return ring
end

-- a red circle: whoever stays in it gets hurt when it is full
local Circle = {}
Circle.__index = Circle
Ground.RED = Color3.fromRGB(255, 42, 28)

function Ground.circle(folder: Instance)
	local base = Ground.point("GolemMark")
	base.Parent = folder
	return setmetatable({
		base = base,
		all = Ground.ring(base, Ground.RED, 0.72),
		inside = Ground.ring(base, Ground.RED, 0.6),
		edge = Ground.ring(base, Ground.RED, 0.1),
	}, Circle)
end

-- full = 0-1
function Circle.put(self: any, at: Vector3, up: Vector3, radius: number, full: number)
	self.base.CFrame = CFrame.new(at + up * 0.35) * CFrame.fromRotationBetweenVectors(Vector3.yAxis, up)
	self.all.Radius = radius
	self.inside.Radius = math.max(0.1, radius * math.clamp(full, 0, 1))
	self.edge.Radius, self.edge.InnerRadius = radius, radius - 0.8
end

function Circle.destroy(self: any)
	self.base:Destroy()
end

return Ground
