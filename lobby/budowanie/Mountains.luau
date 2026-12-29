-- lobby/budowanie/Mountains: the mountains of the game around the lobby, run by lobby/zbuduj.luau.
-- They are built by the code of the game itself (SSS.Mapa.Gory), so a change there changes them here too. Then they are made
-- smaller: from the middle of the town they look as big as from the middle of the map of the game.
local TILES, TILE = 16, 64 -- the flat ground they are built around
local SCALE = 0.53
local GROUND = -0.4 -- the height of the lawn in LobbyMap
return function(R, luau, source)
	local random = { seed = 77 } -- always the same mountains
	local function draw()
		random.seed = (random.seed * 16807) % 2147483647
		return random.seed / 2147483647
	end
	function random.NextNumber(_, a, b)
		return a + (b - a) * draw()
	end
	function random.NextInteger(_, a, b)
		return math.min(a + math.floor((b - a + 1) * draw()), b)
	end
	local build = luau.load(source, {
		debugName = "Gory",
		environment = {
			Instance = R.Instance, Vector3 = R.Vector3, CFrame = R.CFrame, Color3 = R.Color3, Enum = R.Enum,
			PhysicalProperties = R.PhysicalProperties, math = math, table = table,
		},
	})()
	local folder = R.Instance.new("Folder")
	folder.Name = "Mountains"
	local U = { N = TILES, ROZMIAR = TILE, POCZATEK = -TILES * TILE / 2, DNO = -100, GORY = 9 }
	build(folder, { U = U, wysokosc = function()
		return 0
	end }, random)
	for _, p in folder:GetDescendants() do
		if p:IsA("BasePart") then
			local f = p.CFrame
			p.Size = p.Size * SCALE
			p.CFrame = f - f.Position + f.Position * SCALE + R.Vector3.new(0, GROUND, 0)
		end
	end
	return folder, SCALE
end
