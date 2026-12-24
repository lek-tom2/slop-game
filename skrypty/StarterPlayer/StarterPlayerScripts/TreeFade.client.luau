-- StarterPlayerScripts.TreeFade: trees next to the player turn half transparent, so they do not hide the fight.
-- Only on this player's screen: LocalTransparencyModifier is never sent to the server, and collisions stay as they were.
-- The engine's own part search finds the trunks nearby a few times a second, so the cost does not grow with the map.
local DISTANCE = 14 -- studs from the trunk, sideways, at which a tree starts to fade (crowns reach 8-16 studs)
local TRANSPARENCY = 0.6 -- of a faded tree: 0 = solid, 1 = invisible
local FADE_TIME = 0.2 -- seconds of the change, both ways
local MARGIN = 2 -- extra studs before the tree turns solid again, so it does not flicker at the edge
local CHECK_EVERY = 0.15 -- seconds between two searches

local Players = game:GetService("Players")
local player = Players.LocalPlayer
local map = workspace:WaitForChild("Mapa")
local decorations = map:WaitForChild("Ozdoby")

local params = OverlapParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { decorations }

local faded: { [Instance]: number } = {} -- [tree] = how transparent it is now

local function show(tree: Instance, transparency: number)
	for _, part in tree:GetChildren() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = transparency
		end
	end
end

-- trees around the player; one that has already faded counts for MARGIN studs longer
local function findNear(position: Vector3): { [Instance]: boolean }
	local near = {}
	for _, part in workspace:GetPartBoundsInRadius(position, DISTANCE + MARGIN, params) do
		local tree = part.Parent
		if part.Name == "Pien" and tree and tree.Name == "Drzewo" then -- "Pien" = trunk, "Drzewo" = tree
			local away = (part.Position - position) * Vector3.new(1, 0, 1)
			if away.Magnitude <= DISTANCE + (if faded[tree] then MARGIN else 0) then
				near[tree] = true
			end
		end
	end
	return near
end

local near: { [Instance]: boolean } = {}
local untilCheck = 0
while true do
	-- every frame only while a tree is changing, otherwise asleep until the next search
	local dt = task.wait(if untilCheck > 0 then 0 else CHECK_EVERY)
	untilCheck -= dt
	if untilCheck <= 0 then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		near = if root then findNear(root.Position) else {}
		for tree in near do
			faded[tree] = faded[tree] or 0
		end
	end
	local changing = false
	for tree, now in faded do
		local goal = if near[tree] then TRANSPARENCY else 0
		local step = TRANSPARENCY * math.min(dt, 1 / 20) / FADE_TIME -- the frame after a sleep would be one big jump
		local new = if now < goal then math.min(now + step, goal) else math.max(now - step, goal)
		show(tree, new) -- also when nothing changes: a crown can stream in after its trunk
		if new == 0 and goal == 0 then
			faded[tree] = nil
		else
			faded[tree] = new
			changing = changing or new ~= goal
		end
	end
	if not changing then
		untilCheck = 0
	elseif untilCheck <= 0 then
		untilCheck = CHECK_EVERY
	end
end
