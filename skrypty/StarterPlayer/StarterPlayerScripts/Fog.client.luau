--!strict
-- StarterPlayerScripts.Fog: fog around the player, only on this player's screen. First it is clear, then the
-- fog thickens and from FOG_FULL studs nothing can be seen. From HIDE_FROM trees, rocks, ruins, grass, chests, vases and totems are not
-- drawn any more, so they throw no shadow either. Collisions stay as they were. Both distances are in MapConfig.
-- The attribute Fog of Workspace switches it while playing (the FOG button in AdminPanel), ON is what the game starts with.
local ON = true

local MapConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("MapConfig"))
local LOOK = { -- pale blue; the offset leaves the mountains as pale shapes in front of the sky
	Density = 0.6,
	Haze = 1.8,
	Glare = 0.5,
	Offset = 0.35,
	Color = Color3.fromRGB(190, 220, 255),
	Decay = Color3.fromRGB(190, 220, 255),
}
-- studs from the first light fog to nothing. It fits this density: a thinner fog needs a longer way, so change both together.
-- A dense fog on a short way (0.82 and 90) makes a dark, sharp edge on the ground and on the cliffs.
local FADE = 184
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
task.spawn(function()
	watch(workspace:WaitForChild("Vases"))
end)
task.spawn(function()
	watch(workspace:WaitForChild("TotemLooks")) -- from BossTotemsView
end)
task.spawn(function()
	watch(workspace:WaitForChild("SummonLooks")) -- from BossSummonView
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
		atmosphere.StartDistance = MapConfig.FOG_FULL - FADE + cameraDistance()
	end
end)

workspace:SetAttribute("Fog", ON)
while true do
	local on = workspace:GetAttribute("Fog") == true
	-- for other scripts that draw things: studs from the player where nothing can be seen; nil = there is no fog
	workspace:SetAttribute("FogHideFrom", if on then MapConfig.HIDE_FROM else nil)
	-- the fog comes before the hiding and goes after it, so that nobody sees things disappear
	if on then
		setFog(true)
		hideFrom(MapConfig.HIDE_FROM + cameraDistance())
	else
		hideFrom(math.huge)
		setFog(false)
	end
	task.wait(CHECK_EVERY)
end
