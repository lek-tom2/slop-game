-- lobby/budowanie/Studio: builds the map of the lobby inside Roblox Studio, with the models of the game. In the open place of the
-- lobby (HTTP requests allowed) run in the command bar:
--   local BASE = "https://raw.githubusercontent.com/lek-tom2/slop-game/<commit>/"
--   loadstring(game:GetService("HttpService"):GetAsync(BASE .. "lobby/budowanie/Studio.luau"))()(BASE)
-- Needs ServerStorage.GameModels: Wzory, WeaponMeshes, VaseMeshes and Moby copied from the place of the game. They are not in the
-- repository. Delete the folder before the lobby is published: the players do not need it.
return function(base)
	local http = game:GetService("HttpService")
	local function get(path)
		return http:GetAsync(base .. path, true)
	end
	local function run(path)
		return assert(loadstring(get(path), path))()
	end
	local R = { Instance = Instance, CFrame = CFrame, Vector3 = Vector3, Color3 = Color3, Enum = Enum, UDim2 = UDim2, Font = Font, PhysicalProperties = PhysicalProperties }
	for _, name in { "Lobby", "Mountains", "Wheel" } do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	run("lobby/budowanie/Light.luau")(R, game:GetService("Lighting"))
	local map = run("lobby/budowanie/LobbyMap.luau")(R, game:GetService("ServerStorage").GameModels)
	map.Parent = workspace
	local mountains, scale = run("lobby/budowanie/Mountains.luau")(R, { load = loadstring }, get("skrypty/ServerScriptService/Mapa/Gory.module.luau"))
	mountains.Parent = workspace
	local rock = game:GetService("MaterialService"):FindFirstChild("GoryPixel")
	if rock then
		rock.StudsPerTile = 64 * scale -- the mountains are smaller here
	end
	return map, mountains
end
