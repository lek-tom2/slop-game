--!strict
-- StarterPlayerScripts.Fog: fog around the player, only on this player's screen. Up to 3 map tiles away it is clear, then
-- the fog thickens and TILES tiles away nothing can be seen. One tile farther trees, rocks, ruins, grass and chests are not
-- drawn any more, so they throw no shadow either. Collisions stay as they were.
-- The attribute Fog of Workspace switches it while playing (the FOG button in AdminPanel), ON is what the game starts with.
local ON = true
local TILES = 4 -- map tiles from the player where everything has disappeared

local TILE = require(game:GetService("ReplicatedStorage"):WaitForChild("MapConfig")).TILE -- studs
-- studs from the player, a tile behind the fog: in a fast run things have to be drawn again before they can be seen
local HIDE_FROM = (TILES + 1) * TILE
local LOOK = { -- offset 0 and the haze: things disappear in the colour of the sky behind them
	Density = 0.82,
	Haze = 2.4,
	Offset = 0,
	Color = Color3.new(1, 1, 1),
}
local FADE = 90 -- studs from the first haze to nothing at this density, so a little less than a tile
local CELL = 32 -- studs, things are hidden and shown in squares of this side
local CHECK_EVERY = 0.2 -- seconds
local PARTS_PER_FRAME = 400 -- no more at once, otherwise the switch would stop the game for a moment

-- the engine measures the fog from the camera, we want it from the player
local function cameraDistance(): number
	local camera = workspace.CurrentCamera
	return (camera.CFrame.Position - camera.Focus.Position).Magnitude
end

---------------------------------------------------------------- things to hide, in squares
type Cell = { x: number, z: number, reach: number, hidden: boolean, parts: { [BasePart]: boolean } }
local cells: { [string]: Cell } = {}
local cellOf: { [Instance]: Cell } = {}

local function draw(part: BasePart, hidden: boolean)
	if hidden then
		part.LocalTransparencyModifier = 1
	elseif part.LocalTransparencyModifier == 1 then -- not when TreeFade has already set its own value
		part.LocalTransparencyModifier = 0
	end
end

local function add(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local x, z = part.Position.X // CELL, part.Position.Z // CELL
	local key = x .. " " .. z
	local cell = cells[key]
	if not cell then
		cell = { x = (x + 0.5) * CELL, z = (z + 0.5) * CELL, reach = 0, hidden = false, parts = {} }
		cells[key] = cell
	end
	cell.reach = math.max(cell.reach, part.Size.Magnitude / 2) -- how far a part can stick out of the square
	cell.parts[part] = true
	cellOf[part] = cell
	draw(part, cell.hidden) -- also when it is shown: a part that streams in again can still be hidden from before
end

local function remove(part: Instance)
	local cell = cellOf[part]
	if cell then
		cell.parts[part :: BasePart] = nil
		cellOf[part] = nil
	end
end

local function watch(folder: Instance)
	folder.DescendantAdded:Connect(add) -- parts come and go all the time, because the place uses streaming
	folder.DescendantRemoving:Connect(remove)
	for _, part in folder:GetDescendants() do
		add(part)
	end
end
task.spawn(function()
	watch(workspace:WaitForChild("Mapa"):WaitForChild("Ozdoby"))
end)
task.spawn(function()
	watch(workspace:WaitForChild("Skrzynki"))
end)

-- hides everything that is completely farther than `far` studs from the camera, shows the rest
local function hideFrom(far: number)
	local eye = workspace.CurrentCamera.CFrame.Position
	local changes: { Cell } = {}
	for _, cell in cells do
		local dx = math.max(math.abs(eye.X - cell.x) - CELL / 2, 0)
		local dz = math.max(math.abs(eye.Z - cell.z) - CELL / 2, 0)
		local hidden = math.sqrt(dx * dx + dz * dz) - cell.reach > far
		if hidden ~= cell.hidden then
			cell.hidden = hidden
			table.insert(changes, if hidden then #changes + 1 else 1, cell) -- first what has to appear
		end
	end
	local count = 0
	for _, cell in changes do
		for part in cell.parts do
			draw(part, cell.hidden)
			count += 1
		end
		if count > PARTS_PER_FRAME then
			count = 0
			task.wait()
		end
	end
end

---------------------------------------------------------------- fog
local atmosphere = game:GetService("Lighting"):WaitForChild("Atmosphere") :: any
local normal: { [string]: any } = { StartDistance = atmosphere.StartDistance }
for name in LOOK do
	normal[name] = atmosphere[name]
end
local foggy = false

local function setFog(on: boolean)
	if on == foggy then
		return
	end
	foggy = on
	local look: { [string]: any } = if on then LOOK else normal
	for name, value in look do
		atmosphere[name] = value
	end
end
-- every frame, because walls push the camera towards the player
game:GetService("RunService"):BindToRenderStep("Fog", Enum.RenderPriority.Camera.Value + 2, function()
	if foggy then
		atmosphere.StartDistance = TILES * TILE - FADE + cameraDistance()
	end
end)

workspace:SetAttribute("Fog", ON)
while true do
	local on = workspace:GetAttribute("Fog") == true
	-- for other scripts that draw things: studs from the player where nothing can be seen; nil = there is no fog
	workspace:SetAttribute("FogHideFrom", if on then HIDE_FROM else nil)
	-- the fog comes before the hiding and goes after it, so that nobody sees things disappear
	if on then
		setFog(true)
		hideFrom(HIDE_FROM + cameraDistance())
	else
		hideFrom(math.huge)
		setFog(false)
	end
	task.wait(CHECK_EVERY)
end
