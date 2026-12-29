-- lobby/budowanie/Studio: builds the lobby inside Roblox Studio, with the models of the game, into the open place. Run it in Edit from the
-- command bar or a plugin:   Studio(get)   where get(path) gives the text of a file of this repository, for example from GitHub:
--   local BASE = "https://raw.githubusercontent.com/lek-tom2/slop-game/<commit>/"
--   local get = function(path) return game:GetService("HttpService"):GetAsync(BASE .. path) end
--   loadstring(get("lobby/budowanie/Studio.luau"))()(get)
-- The place comes from lobby/zbuduj.luau: it has the textures, the scripts and the map with empty places for the models. This script
-- only changes the map, the mountains and the light, so it can be run again after every change of them.
-- Needs ServerStorage.GameModels: Wzory, WeaponMeshes, VaseMeshes and Moby, copied from the place of the game. They are not in the
-- repository. Delete this folder before the lobby is published: players do not need it.
return function(get)
	local function run(path)
		return assert(loadstring(get(path), path))()
	end
	local R = {
		Instance = Instance, CFrame = CFrame, Vector3 = Vector3, Vector2 = Vector2, Color3 = Color3, UDim2 = UDim2, Font = Font, Enum = Enum,
		PhysicalProperties = PhysicalProperties,
	}
	for _, name in { "Lobby", "Mountains" } do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	run("lobby/budowanie/Light.luau")(R, game:GetService("Lighting"))
	local map = run("lobby/budowanie/LobbyMap.luau")(R, game:GetService("ServerStorage").GameModels)
	map.Parent = workspace
	local gory = get("skrypty/ServerScriptService/Mapa/Gory.module.luau")
	local mountains, scale = run("lobby/budowanie/Mountains.luau")(R, { load = loadstring }, gory)
	mountains.Parent = workspace
	local rock = game:GetService("MaterialService"):FindFirstChild("GoryPixel")
	if rock then
		rock.StudsPerTile = 64 * scale -- the mountains are smaller here
	end
	return map, mountains
end
