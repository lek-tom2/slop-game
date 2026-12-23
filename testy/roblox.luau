-- The small part of Roblox Vector3 that Weapons uses, for tests outside Roblox.
type Vector3 = any
local Vector3 = {} :: any
local meta = {} :: any
function Vector3.new(x: number, y: number, z: number): any
	return setmetatable({ X = x, Y = y, Z = z }, meta)
end
function meta.__add(a: any, b: any) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
function meta.__sub(a: any, b: any) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
function meta.__mul(a: any, n: number) return Vector3.new(a.X * n, a.Y * n, a.Z * n) end
function meta.__index(a: any, key: string): any
	if key == "Magnitude" then
		return math.sqrt(a.X * a.X + a.Y * a.Y + a.Z * a.Z)
	elseif key == "Unit" then
		return a * (1 / a.Magnitude)
	elseif key == "Lerp" then
		return function(from: any, to: any, t: number) return from + (to - from) * t end
	end
	error("Vector3 has no " .. key)
end
