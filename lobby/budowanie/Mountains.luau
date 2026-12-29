-- lobby/budowanie/Mountains: the mountains of the game around the lobby, run by lobby/zbuduj.luau and Studio.luau.
-- They are built by the code of the game itself (SSS.Mapa.Gory), so a change there changes them here too. Then they are made
-- smaller, so that from the yard of the castle the sky can still be seen over them.
local TILES, TILE = 21, 64 -- the flat ground they are built around
local SCALE = 0.404
local GROUND = -0.4 -- a little lower than the lawn of LobbyMap
return function(R, build) -- build = what the module SSS.Mapa.Gory of the game returns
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
