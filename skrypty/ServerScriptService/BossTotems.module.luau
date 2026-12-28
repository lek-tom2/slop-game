--!strict
-- ServerScriptService.BossTotems: totems on the map. Everybody can click each of them, once in a run, for free. For every clicked
-- one more bosses come: at each time of the golems, and with every later boss. The count is common for all players and starts
-- again, on new places, when nobody is alive any more (Moby.NewRun). All numbers are in BalanceConfig.TOTEMS.
-- SSS.Ataki starts it. Here a totem is an invisible box with the button; the obelisk and its animation are drawn for every player by
-- StarterPlayerScripts.BossTotemsView, which learns of a click from the attribute Clicked (server time).
--
-- For a new boss: spawn 1 + BossTotems.extraBosses() of them.
local RS = game:GetService("ReplicatedStorage")
local TOTEMS = require(script.Parent:WaitForChild("BalanceConfig")).TOTEMS
local Motion = require(RS:WaitForChild("TotemMotion")) :: any -- how big it is

local FARTHER = 6 -- studs more than openDistance are still fine, because the server sees a running player a moment later

export type World = {
	mayOpen: (Player) -> boolean, -- he is alive and the game is not paused
	changed: (number) -> (), -- so many more bosses from now on
	-- finds count free places on the map, far from what is already in the folder, and calls put(x, y, z) for each of them
	place: (Folder, number, (number, number, number) -> ()) -> (),
}

local BossTotems = {}
BossTotems.running = nil :: any -- what start() gave, for the tests
local clicked = 0

function BossTotems.extraBosses(): number
	return clicked * TOTEMS.bosses
end

function BossTotems.start(world: World)
	local random = Random.new()
	local seen = RS:FindFirstChild("TotemMeshes") ~= nil
	if not seen then
		warn("BossTotems: ReplicatedStorage.TotemMeshes is missing (budowanie/TotemMeshes.build.luau), so there are no totems")
	end
	local folder = Instance.new("Folder")
	folder.Name = "Totems"
	folder.Parent = workspace
	local waiting: { [BasePart]: { ground: CFrame, prompt: ProximityPrompt } } = {} -- nobody has clicked them yet

	local function tell()
		workspace:SetAttribute("BossTotems", clicked) -- for the screens of the players
		world.changed(BossTotems.extraBosses())
	end
	local function setText(prompt: ProximityPrompt)
		prompt.ObjectText = `Totem: +{TOTEMS.bosses} boss{if TOTEMS.bosses == 1 then "" else "es"}`
	end

	local function click(player: Player, totem: BasePart)
		local about = waiting[totem]
		if not about or not world.mayOpen(player) then
			return
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local button = about.ground.Position + Vector3.new(0, Motion.BUTTON, 0)
		if not root or (root.Position - button).Magnitude > TOTEMS.openDistance + FARTHER then
			return
		end
		waiting[totem] = nil -- first, so that nobody can click it twice
		clicked += 1
		about.prompt:Destroy()
		totem:SetAttribute("Clicked", workspace:GetServerTimeNow())
		tell()
	end

	local function put(x: number, y: number, z: number)
		local ground = CFrame.new(x, y, z) * CFrame.Angles(0, random:NextInteger(0, 3) * math.pi / 2, 0)
		local totem = Instance.new("Part")
		totem.Name = "Totem"
		totem.Anchored = true
		totem.Transparency = 1
		totem.CastShadow = false
		totem.Size = Motion.SIZE
		totem.CFrame = ground * CFrame.new(0, Motion.SIZE.Y / 2, 0)
		local base = Instance.new("Part") -- the round base, also invisible
		base.Name = "Base"
		base.Anchored = true
		base.Transparency = 1
		base.CastShadow = false
		base.Shape = Enum.PartType.Cylinder
		base.Size = Vector3.new(1, 2 * Motion.BASE, 2 * Motion.BASE)
		base.CFrame = ground * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.pi / 2)
		base.Parent = totem
		local middle = Instance.new("Attachment")
		middle.Name = "Button"
		middle.Position = Vector3.new(0, Motion.BUTTON - Motion.SIZE.Y / 2, 0)
		middle.Parent = totem
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Activate"
		setText(prompt)
		prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by StarterPlayerScripts.PikselPrompt
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = TOTEMS.openDistance
		prompt.RequiresLineOfSight = false
		prompt.Parent = middle
		prompt.Triggered:Connect(function(player)
			click(player, totem)
		end)
		waiting[totem] = { ground = ground, prompt = prompt }
		totem.Parent = folder
	end

	-- after a change in the balance panel: clicked ones stay as they are, the others get the new numbers
	local function refresh()
		local others = {}
		for totem, about in waiting do
			table.insert(others, totem)
			about.prompt.MaxActivationDistance = TOTEMS.openDistance
			setText(about.prompt)
		end
		local wanted = if seen then math.max(TOTEMS.count - clicked, 0) else 0
		if wanted > #others then
			world.place(folder, wanted - #others, put)
		end
		for _ = wanted + 1, #others do
			local totem = table.remove(others, random:NextInteger(1, #others)) :: BasePart
			waiting[totem] = nil
			totem:Destroy()
		end
		tell()
	end

	local function newRun()
		clicked = 0
		table.clear(waiting)
		folder:ClearAllChildren()
		refresh()
	end
	newRun()
	BossTotems.running = { refresh = refresh, newRun = newRun, click = click }
	return BossTotems.running
end

return BossTotems
