--!strict
-- ServerScriptService.Vases: vases that stand all over the map. A player breaks one for free, with the same button as a chest, and
-- gets either gold or exp. A broken vase does not come back, like an opened chest. All numbers are in BalanceConfig.VASES.
-- SSS.Ataki starts it and says how to give gold and exp; the pieces that fly are drawn by StarterPlayerScripts.VasesView.
-- The models are in ReplicatedStorage.VaseMeshes (budowanie/VaseMeshes.build.luau).
local RS = game:GetService("ReplicatedStorage")
local VASES = require(script.Parent:WaitForChild("BalanceConfig")).VASES

local KINDS = { "Clay", "Mossy" } -- mixed on the map, both give the same
local BUTTON = 0.3 -- studs from the top of a vase to the button: a vase is small, on it the button would hide it
local FARTHER = 6 -- studs more than openDistance are still fine, because the server sees a running player a moment later

export type World = {
	mayOpen: (Player) -> boolean, -- he is alive and the game is not paused
	expForLevel: (Player) -> number, -- the whole way from his level to the next one
	giveGold: (Player, number, Vector3, number) -> (), -- how much, the middle of the vase, the ground under it
	dropExp: (Vector3, number, number) -> (), -- where, exp in one crystal, how many crystals
	-- finds count free places on the map, far from what is already in the folder, and calls put(x, y, z) for each of them
	place: (Folder, number, (number, number, number) -> ()) -> (),
}

local Vases = {}
Vases.running = nil :: any -- what start() gave, for the tests

-- how the exp of one vase is divided: exp in one crystal and the number of crystals
function Vases.crystals(expForLevel: number): (number, number)
	local whole = math.max(1, math.round(expForLevel * VASES.expPart))
	local count = math.min(whole, math.max(1, VASES.crystals))
	return math.max(1, math.round(whole / count)), count
end

function Vases.gold(random: Random): number
	local low = math.min(VASES.goldFrom, VASES.goldTo)
	return random:NextInteger(low, math.max(VASES.goldFrom, VASES.goldTo))
end

function Vases.start(world: World)
	local random = Random.new()
	local folder = Instance.new("Folder")
	folder.Name = "Vases"
	folder.Parent = workspace
	local events = Instance.new("RemoteEvent") -- server -> players: a vase breaks: kind, place on the ground, who, gold (0 = exp)
	events.Name = "VaseEvents"
	events.Parent = RS
	local models = RS:FindFirstChild("VaseMeshes")
	if not models then
		warn("Vases: ReplicatedStorage.VaseMeshes is missing (budowanie/VaseMeshes.build.luau), so there are no vases")
	end
	local broken = 0
	local standing: { [BasePart]: { kind: string, ground: CFrame, prompt: ProximityPrompt } } = {}

	local function open(player: Player, vase: BasePart)
		local about = standing[vase]
		if not about or not world.mayOpen(player) then
			return
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or (root.Position - vase.Position).Magnitude > VASES.openDistance + FARTHER then
			return
		end
		broken += 1
		standing[vase] = nil -- first, so that nobody can open it twice
		vase:Destroy()
		local gold = 0
		if random:NextNumber() < VASES.goldChance then
			gold = Vases.gold(random)
			world.giveGold(player, gold, vase.Position, about.ground.Y)
		else
			local exp, count = Vases.crystals(world.expForLevel(player))
			world.dropExp(about.ground.Position + Vector3.new(0, 1, 0), exp, count)
		end
		events:FireAllClients(about.kind, about.ground, player, gold)
	end

	local function put(x: number, y: number, z: number)
		local kind = KINDS[random:NextInteger(1, #KINDS)]
		local ground = CFrame.new(x, y, z) * CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0)
		local vase = (models :: any)[kind .. "Vase"]:Clone() :: BasePart
		vase.Name = "Vase"
		vase.CanCollide, vase.CanQuery = true, true
		vase.CFrame = ground * CFrame.new(vase:GetAttribute("Middle") :: Vector3)
		local above = Instance.new("Attachment")
		above.Name = "Button"
		above.Position = Vector3.new(0, vase.Size.Y / 2 + BUTTON, 0)
		above.Parent = vase
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Break"
		prompt.ObjectText = "Vase"
		prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by StarterPlayerScripts.PikselPrompt, above the attachment
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = VASES.openDistance
		prompt.RequiresLineOfSight = false
		prompt.Parent = above
		prompt.Triggered:Connect(function(player)
			open(player, vase)
		end)
		standing[vase] = { kind = kind, ground = ground, prompt = prompt }
		vase.Parent = folder
	end

	-- after a change in the balance panel: the vases that still stand get the new numbers
	local function refresh()
		local vases = {}
		for vase, about in standing do
			table.insert(vases, vase)
			about.prompt.MaxActivationDistance = VASES.openDistance
		end
		local wanted = if models then math.max(VASES.count - broken, 0) else 0
		if wanted > #vases then
			world.place(folder, wanted - #vases, put)
		end
		for _ = wanted + 1, #vases do
			local vase = table.remove(vases, random:NextInteger(1, #vases)) :: BasePart
			standing[vase] = nil
			vase:Destroy()
		end
	end
	refresh()
	Vases.running = { refresh = refresh, open = open }
	return Vases.running
end

return Vases
