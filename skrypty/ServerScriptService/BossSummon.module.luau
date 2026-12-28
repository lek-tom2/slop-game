--!strict
-- ServerScriptService.BossSummon: one summoner on the map. The first click in a run starts the fight with the boss; how many come is
-- 1 + BossTotems.extraBosses() at that moment. When nobody is alive any more (Moby.NewRun), it stands somewhere else and is ready again.
-- SSS.Ataki starts it. Numbers are in SSS.BossSummonConfig. Here it is an invisible box with the
-- button; the sword in the rock and its animation are drawn for every player by StarterPlayerScripts.BossSummonView, from two
-- attributes of the box: State (ready -> summoning -> used, or back to ready when no boss came) and ClickedAt (server time).
local CONFIG = require(script.Parent:WaitForChild("BossSummonConfig")) :: any
local Motion = require(game:GetService("ReplicatedStorage"):WaitForChild("BossSummonMotion")) :: any -- how big it is
local BossTotems = require(script.Parent:WaitForChild("BossTotems")) :: any

export type World = {
	mayOpen: (Player) -> boolean, -- he is alive and the game is not paused
	height: (number, number) -> number, -- of the ground at x, z
	free: (number, number, number) -> boolean, -- x, z, radius: on the map, not on a ramp, no tree, rock or ruin
	tile: number, -- side of a tile...
	tiles: number, -- ...and how many there are along the map
	now: () -> number, -- seconds
}

local BossSummon = {}
BossSummon.running = nil :: any -- what start() gave, for the tests

-- The only place that knows the boss: SSS.BoneKing.spawn(position on the ground, index, total) -> has it come?
local function spawnBoss(position: Vector3, index: number, total: number): boolean
	local module = script.Parent:FindFirstChild("BoneKing")
	if not module then
		warn("BossSummon: ServerScriptService.BoneKing is missing, so no boss comes")
		return false
	end
	local ok, came = pcall(function()
		return (require(module) :: any).spawn(position, index, total)
	end)
	if not ok then
		warn("BossSummon: boss " .. index .. " of " .. total .. " did not come: " .. tostring(came))
	end
	return ok and came == true
end

function BossSummon.start(world: World)
	local random = Random.new()
	local folder = Instance.new("Folder")
	folder.Name = "BossSummon"
	folder.Parent = workspace
	local box: Part? = nil
	local ground = CFrame.new()
	local prompt: ProximityPrompt
	local state = "ready"
	local run = 0
	local tried: { [Player]: number } = {} -- when they clicked last

	-- a flat, free square. Its corners are enough, because a tile is bigger than the square
	local function flat(x: number, z: number, room: number): boolean
		local y = world.height(x, z)
		for _, side in { Vector2.new(-1, -1), Vector2.new(-1, 1), Vector2.new(1, -1), Vector2.new(1, 1) } do
			if math.abs(world.height(x + side.X * room, z + side.Y * room) - y) > 0.01 then
				return false
			end
		end
		return world.free(x, z, room)
	end

	-- nothing from these folders is nearer than its distance
	local function away(x: number, z: number, distance: (string) -> number): boolean
		for name in CONFIG.apart do
			local things = workspace:FindFirstChild(name)
			local least = distance(name)
			for _, thing in if things then things:GetChildren() else {} do
				local at = (thing :: BasePart).Position
				if (Vector2.new(at.X, at.Z) - Vector2.new(x, z)).Magnitude < least then
					return false
				end
			end
		end
		return true
	end

	local function bossRoom(): number
		return CONFIG.bossRoom + 3 -- half of the thing itself, a chest is the widest
	end

	-- up to count places for bosses around x, z, the nearest ones first
	local function points(x: number, z: number, count: number, reach: number, sameLevel: boolean, found: { Vector3 }): { Vector3 }
		local level = world.height(x, z)
		local turn = random:NextNumber(0, 2 * math.pi)
		for distance = CONFIG.bossFrom, reach, 6 do
			local steps = math.ceil(2 * math.pi * distance / 6)
			for i = 1, steps do
				if #found >= count then
					return found
				end
				local angle = turn + i / steps * 2 * math.pi
				local px, pz = x + math.cos(angle) * distance, z + math.sin(angle) * distance
				local place = Vector3.new(px, world.height(px, pz), pz)
				local good = not sameLevel or math.abs(place.Y - level) < 0.01
				for _, other in found do
					good = good and ((other - place) * Vector3.new(1, 0, 1)).Magnitude >= CONFIG.bossApart
				end
				if good and flat(px, pz, CONFIG.bossRoom) and away(px, pz, bossRoom) then
					table.insert(found, place)
				end
			end
		end
		return found
	end

	-- the last tries take a place with less room, because a run without the boss would be worse
	local function findPlace(): (number?, number?)
		local side = world.tile * world.tiles
		for _, about in { { 3000, 1, CONFIG.pointsNear }, { 3000, 0.5, CONFIG.pointsNear }, { 3000, 0.25, 1 } } do
			local tries, part, fit = about[1], about[2], about[3]
			for _ = 1, tries do
				local x, z = random:NextNumber(-side / 2, side / 2), random:NextNumber(-side / 2, side / 2)
				local middle = Vector2.new(x % world.tile - world.tile / 2, z % world.tile - world.tile / 2)
				if middle.Magnitude >= CONFIG.fromStart
					and flat(x, z, CONFIG.clear)
					and away(x, z, function(name) return math.max(CONFIG.apart[name] * part, CONFIG.clear) end)
					and #points(x, z, fit, CONFIG.near, true, {}) >= fit
				then
					return x, z
				end
			end
		end
		return nil, nil
	end

	local function setState(new: string)
		state = new
		local part = box :: Part
		part:SetAttribute("State", new)
		prompt.Enabled = new == "ready"
	end

	-- the sword hits the rock, and that wakes the bosses
	local function wakeBosses(total: number)
		local thisRun = run
		local middle = ground.Position
		local places = points(middle.X, middle.Z, total, CONFIG.near, true, {})
		if #places < total then -- farther and on other levels, but never with less room
			points(middle.X, middle.Z, total, world.tile * world.tiles, false, places)
		end
		if #places < total then
			warn("BossSummon: there is room for only " .. #places .. " of " .. total .. " bosses")
		end
		local came = 0
		for i, place in places do
			if spawnBoss(place, i, total) then
				came += 1
			end
			if run ~= thisRun then -- everybody died in the meantime: this is already a new summoner
				return
			end
		end
		setState(if came > 0 then "used" else "ready")
	end

	local function click(player: Player)
		local now = world.now()
		if state ~= "ready" or not box or tried[player] and now - tried[player] < CONFIG.clickEvery then
			return
		end
		tried[player] = now
		if not world.mayOpen(player) then
			return
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local button = ground.Position + Vector3.new(0, Motion.BUTTON, 0)
		if not root or (root.Position - button).Magnitude > CONFIG.openDistance + CONFIG.farther then
			return
		end
		(box :: Part):SetAttribute("ClickedAt", workspace:GetServerTimeNow())
		setState("summoning") -- first, so that nobody can start it twice
		local thisRun, total = run, 1 + BossTotems.extraBosses()
		task.delay(CONFIG.bossAfter, function()
			if run == thisRun and box and box.Parent == folder then -- not when everybody has died in the meantime
				wakeBosses(total)
			end
		end)
	end

	local function put(x: number, z: number)
		ground = CFrame.new(x, world.height(x, z), z) * CFrame.Angles(0, random:NextInteger(0, 3) * math.pi / 2, 0)
		local part = Instance.new("Part")
		part.Name = "Summoner"
		part.Anchored = true
		part.Transparency = 1
		part.CastShadow = false
		part.Size = Motion.SIZE
		part.CFrame = ground * CFrame.new(0, Motion.SIZE.Y / 2, 0)
		local middle = Instance.new("Attachment")
		middle.Name = "Button"
		middle.Position = Vector3.new(0, Motion.BUTTON - Motion.SIZE.Y / 2, 0)
		middle.Parent = part
		prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Summon boss"
		prompt.ObjectText = "Bone King"
		prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by StarterPlayerScripts.PikselPrompt
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = CONFIG.openDistance
		prompt.RequiresLineOfSight = false
		prompt.Parent = middle
		prompt.Triggered:Connect(function(player)
			if box == part then
				click(player)
			end
		end)
		box = part
		setState("ready")
		part.Parent = folder
	end

	local function newRun()
		run += 1
		table.clear(tried)
		box = nil
		folder:ClearAllChildren()
		local x, z = findPlace()
		if x and z then
			put(x, z)
		else
			warn("BossSummon: no place on the map, so the boss cannot be summoned")
		end
	end
	newRun()
	BossSummon.running = { newRun = newRun, click = click }
	return BossSummon.running
end

return BossSummon
