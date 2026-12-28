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

return Ground
