-- Builds the place file of the lobby: lune run lobby/zbuduj.luau [output.rbxl]   (lune 0.11, github.com/lune-org/lune)
-- Open the file in Roblox Studio. The map is made by lobby/budowanie/LobbyMap.luau and the scripts come from lobby/skrypty. Piksele,
-- SilverIcon and Profile are taken from the scripts of the game, so both places have the same ones.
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
local map, sky = build(R)
map.Parent = workspace
-- the wheel of fortune stands on the Part WheelSpot of the map (middle of the floor, front to the players); this place is for a map without it
local wheel = luau.load(fs.readFile(HERE .. "lobby/budowanie/WheelModel.luau"), { debugName = "WheelModel" })()
local silver = luau.load(fs.readFile(HERE .. "skrypty/ReplicatedStorage/SilverIcon.module.luau"), {
	debugName = "SilverIcon", environment = { Instance = R.Instance, UDim2 = R.UDim2, Color3 = R.Color3 }, injectGlobals = true,
})()
local spot = map:FindFirstChild("WheelSpot")
local prizes = luau.load(fs.readFile(HERE .. "lobby/skrypty/ReplicatedStorage/WheelConfig.module.luau"), { debugName = "WheelConfig" })().PRIZES
wheel.build(R, if spot then spot.CFrame else R.CFrame.new(0, 0, 21), prizes, silver).Parent = workspace
local mountains, scale = luau.load(fs.readFile(HERE .. "lobby/budowanie/Mountains.luau"), { debugName = "Mountains" })()(
	R, luau, fs.readFile(HERE .. "skrypty/ServerScriptService/Mapa/Gory.module.luau"))
mountains.Parent = workspace
workspace.StreamingEnabled = false -- the lobby is small and SSS.Lobby and the players need all of it
workspace.FallenPartsDestroyHeight = -120

-- the same pixel textures as in the game (table in dokumentacja/SYSTEMY.md)
for name, v in {
	TrawaPixel = { "Grass", 108136778369740, 24 }, KamienPixel = { "Rock", 110222288632304, 24 }, SkalaPixel = { "Rock", 110222288632304, 9 },
	DrewnoPixel = { "Wood", 138317124032494, 8 }, ZlotoPixel = { "Metal", 124744493643389, 8 }, ZelazoPixel = { "Metal", 88048461927597, 8 },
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

local lighting = service("Lighting")
lighting.ClockTime = sky.clock
lighting.Ambient = sky.ambient
lighting.OutdoorAmbient = sky.ambient
lighting.Technology = R.Enum.Technology.ShadowMap -- with the default, Studio converts an old light and changes the numbers below
lighting.LightingStyle = R.Enum.LightingStyle.Soft
lighting.Brightness = 1.8
lighting.ExposureCompensation = 0
lighting.GlobalShadows = true
local air = R.Instance.new("Atmosphere")
air.Density = 0.26
air.Color = sky.bottom
air.Decay = sky.top
air.Haze = 1
air.Parent = lighting

local CLASS = { server = "Script", client = "LocalScript", module = "ModuleScript" }
local function script(path, parent)
	local name, kind = string.match(path, "([^/]+)%.(%l+)%.luau$")
	local s = R.Instance.new(CLASS[kind])
	s.Name = name
	s.Source = fs.readFile(path)
	s.Parent = parent
end
local PLAYER = service("StarterPlayer")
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
script(HERE .. "skrypty/ReplicatedStorage/Piksele.module.luau", service("ReplicatedStorage"))
script(HERE .. "skrypty/ReplicatedStorage/SilverIcon.module.luau", service("ReplicatedStorage"))
script(HERE .. "skrypty/ServerScriptService/Profile.module.luau", service("ServerScriptService"))

fs.writeFile(output, R.serializePlace(game))
print(output, #map:GetDescendants() .. " objects", #mountains:GetDescendants() .. " in the mountains")
