-- Builds the place file of the lobby: lune run lobby/zbuduj.luau [output.rbxl]   (lune 0.11, github.com/lune-org/lune)
<<<<<<< HEAD
-- The map is made by lobby/budowanie/LobbyMap.luau and the scripts come from lobby/skrypty. Piksele is taken from the scripts of the
-- game, so both places have the same one. The models of the game are not in the repository, so their places in this file are empty: open
=======
-- The map is made by lobby/budowanie/LobbyMap.luau and the scripts come from lobby/skrypty. Piksele, GameIcons, SilverIcon and Profile
-- are taken from the scripts of the game, so both places have the same ones. The models of the game are not in the repository, so
-- their places in this file are empty: open
>>>>>>> d21e762
-- it in Roblox Studio and build the map again there with lobby/budowanie/Studio.luau.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local R = require("@lune/roblox")

local output = process.args[1] or "Lobby.rbxl"
local HERE = if fs.isDir("lobby/skrypty") then "" else "../"

local game = R.Instance.new("DataModel")
local function service(name)
	return game:GetService(name)
end
local workspace = service("Workspace")
local build = luau.load(fs.readFile(HERE .. "lobby/budowanie/LobbyMap.luau"), { debugName = "LobbyMap" })()
local map = build(R)
map.Parent = workspace
<<<<<<< HEAD
=======
-- the wheel of fortune stands on the Part WheelSpot of the map (middle of the floor, front to the players); this place is for a map without it
local wheel = luau.load(fs.readFile(HERE .. "lobby/budowanie/WheelModel.luau"), { debugName = "WheelModel" })()
local silver = luau.load(fs.readFile(HERE .. "skrypty/ReplicatedStorage/SilverIcon.module.luau"), {
	debugName = "SilverIcon", environment = { Instance = R.Instance, UDim2 = R.UDim2, Color3 = R.Color3 }, injectGlobals = true,
})()
local spot = map:FindFirstChild("WheelSpot")
local prizes = luau.load(fs.readFile(HERE .. "lobby/skrypty/ReplicatedStorage/WheelConfig.module.luau"), { debugName = "WheelConfig" })().PRIZES
wheel.build(R, if spot then spot.CFrame else R.CFrame.new(0, 0, 21), prizes, silver).Parent = workspace
>>>>>>> d21e762
local gory = luau.load(fs.readFile(HERE .. "skrypty/ServerScriptService/Mapa/Gory.module.luau"), {
	debugName = "Gory", environment = {
		Instance = R.Instance, Vector3 = R.Vector3, CFrame = R.CFrame, Color3 = R.Color3, Enum = R.Enum, PhysicalProperties = R.PhysicalProperties,
		math = math, table = table,
	},
})()
local mountains, scale = luau.load(fs.readFile(HERE .. "lobby/budowanie/Mountains.luau"), { debugName = "Mountains" })()(R, gory)
mountains.Parent = workspace
workspace.StreamingEnabled = false -- the lobby is small and SSS.Lobby and the players need all of it
workspace.FallenPartsDestroyHeight = -120

-- the same pixel textures as in the game (table in dokumentacja/SYSTEMY.md)
for name, v in {
	TrawaPixel = { "Grass", 108136778369740, 24 }, KamienPixel = { "Rock", 110222288632304, 24 }, SkalaPixel = { "Rock", 110222288632304, 9 },
	DrewnoPixel = { "Wood", 138317124032494, 8 }, ZlotoPixel = { "Metal", 124744493643389, 8 }, ZelazoPixel = { "Metal", 88048461927597, 8 },
	PedyPixel = { "LeafyGrass", 102784071057168, 8 },
	KoraPixel = { "Wood", 110222288632304, 9 }, LisciePixel = { "LeafyGrass", 117946388884755, 14 }, RuinyPixel = { "Brick", 96261790282079, 8 },
	GoryPixel = { "Cobblestone", 88048461927597, 64 * scale },
} do
	local m = R.Instance.new("MaterialVariant")
	m.Name = name
	m.BaseMaterial = R.Enum.Material[v[1]]
	m.ColorMap = "rbxassetid://" .. string.format("%d", v[2])
	m.StudsPerTile = v[3]
	m.Parent = service("MaterialService")
end

luau.load(fs.readFile(HERE .. "lobby/budowanie/Light.luau"), { debugName = "Light" })()(R, service("Lighting"))

local CLASS = { server = "Script", client = "LocalScript", module = "ModuleScript" }
local function script(path, parent)
	local name, kind = string.match(path, "([^/]+)%.(%l+)%.luau$")
	local s = R.Instance.new(CLASS[kind])
	s.Name = name
	s.Source = fs.readFile(path)
	s.Parent = parent
end
local PLAYER = service("StarterPlayer")
local config = luau.load(fs.readFile(HERE .. "lobby/skrypty/ReplicatedStorage/LobbyConfig.module.luau"), { debugName = "LobbyConfig" })()
PLAYER.CharacterWalkSpeed, PLAYER.CameraMaxZoomDistance = config.WALK_SPEED, config.CAMERA_DISTANCE
local scripts = R.Instance.new("StarterPlayerScripts")
scripts.Parent = PLAYER
for folder, parent in {
	["ReplicatedStorage"] = service("ReplicatedStorage"), ["ServerScriptService"] = service("ServerScriptService"),
	["StarterPlayer/StarterPlayerScripts"] = scripts,
} do
	for _, file in fs.readDir(HERE .. "lobby/skrypty/" .. folder) do
		script(HERE .. "lobby/skrypty/" .. folder .. "/" .. file, parent)
	end
end
script(HERE .. "skrypty/ReplicatedStorage/GameIcons.module.luau", service("ReplicatedStorage"))
script(HERE .. "skrypty/ReplicatedStorage/Piksele.module.luau", service("ReplicatedStorage"))
script(HERE .. "skrypty/ReplicatedStorage/SilverIcon.module.luau", service("ReplicatedStorage"))
script(HERE .. "skrypty/ServerScriptService/Profile.module.luau", service("ServerScriptService"))

fs.writeFile(output, R.serializePlace(game))
print(output, #map:GetDescendants() .. " objects", #mountains:GetDescendants() .. " in the mountains")
