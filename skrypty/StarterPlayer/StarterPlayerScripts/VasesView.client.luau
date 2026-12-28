--!strict
-- StarterPlayerScripts.VasesView: what a player sees when a vase breaks (SSS.Vases): its lower part stays for a moment and the
-- pieces fly apart, fall on the ground and get smaller until they are gone. Only a picture: nothing here gives gold or exp.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local MapConfig = require(RS:WaitForChild("MapConfig"))

local SHARDS: { [string]: { string } } = { Clay = { "ClayShard" }, Mossy = { "StoneShard", "StoneShard", "MossShard" } }
local COUNT = 10 -- pieces of one vase
local GRAVITY = 70
local STAY, SHRINK = 1.1, 0.35 -- seconds: everything lies there, then it gets smaller

type Piece = { part: BasePart, size: Vector3, from: Vector3, speed: Vector3, axis: Vector3, spin: number, lands: number, lying: CFrame }
type Broken = { age: number, bottom: BasePart, size: Vector3, ground: CFrame, middle: Vector3, pieces: { Piece } }
local all: { Broken } = {}
local folder = Instance.new("Folder")
folder.Name = "BrokenVases"
folder.Parent = workspace
local random = Random.new()
local moving: RBXScriptConnection? = nil

local function draw(vase: Broken)
	local size = math.clamp(1 - (vase.age - STAY) / SHRINK, 0.02, 1)
	vase.bottom.Size = vase.size * size
	vase.bottom.CFrame = vase.ground * CFrame.new(vase.middle * size)
	for _, piece in vase.pieces do
		piece.part.Size = piece.size * size
		if vase.age >= piece.lands then
			piece.part.CFrame = piece.lying
		else
			local t = vase.age
			local place = piece.from + piece.speed * t - Vector3.new(0, GRAVITY / 2 * t * t, 0)
			piece.part.CFrame = CFrame.new(place) * CFrame.fromAxisAngle(piece.axis, piece.spin * t)
		end
	end
end

local function step(dt: number)
	if workspace:GetAttribute("MobyPauza") == true then
		return
	end
	for i = #all, 1, -1 do
		local vase = all[i]
		vase.age += dt
		if vase.age >= STAY + SHRINK then
			vase.bottom:Destroy()
			for _, piece in vase.pieces do
				piece.part:Destroy()
			end
			table.remove(all, i)
		else
			draw(vase)
		end
	end
	if #all == 0 and moving then
		moving:Disconnect() -- nothing runs when nothing is broken
		moving = nil
	end
end

local models = RS:WaitForChild("VaseMeshes") :: any
local SCALE = models:GetAttribute("Scale") :: number -- size of the vases against the drawn ones
local THICK = 0.08 * SCALE -- the middle of a lying piece above the ground
local events = RS:WaitForChild("VaseEvents") :: RemoteEvent
events.OnClientEvent:Connect(function(kind: string, ground: CFrame, _player: Player, _gold: number)
	local camera = workspace.CurrentCamera
	if not SHARDS[kind] or not camera or (camera.CFrame.Position - ground.Position).Magnitude > MapConfig.FOG_FULL then
		return
	end
	local bottom = models[kind .. "Broken"]:Clone() :: BasePart
	local vase: Broken = { age = 0, bottom = bottom, size = bottom.Size, ground = ground, middle = bottom:GetAttribute("Middle") :: any, pieces = {} }
	bottom.Parent = folder
	for i = 1, COUNT do
		local names = SHARDS[kind]
		local part = models[names[(i - 1) % #names + 1]]:Clone() :: BasePart
		local angle = (i + random:NextNumber(-0.4, 0.4)) / COUNT * 2 * math.pi
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local from = ground.Position + (out * 0.9 + Vector3.new(0, random:NextNumber(1.4, 3), 0)) * SCALE
		local speed = (out * random:NextNumber(3, 7) + Vector3.new(0, random:NextNumber(5, 13), 0)) * math.sqrt(SCALE) -- so they fly SCALE times as far
		-- when it falls to the ground: from.Y + speed.Y t - GRAVITY / 2 t^2 = ground + THICK
		local high = from.Y - ground.Y - THICK
		local lands = (speed.Y + math.sqrt(speed.Y ^ 2 + 2 * GRAVITY * high)) / GRAVITY
		local there = from + speed * lands
		local lying = CFrame.new(there.X, ground.Y + THICK, there.Z)
			* CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0)
			* CFrame.Angles(-math.pi / 2, 0, 0) -- the mesh stands, the piece lies
		table.insert(vase.pieces, {
			part = part, size = part.Size * random:NextNumber(0.7, 1.35), from = from, speed = speed,
			axis = random:NextUnitVector(), spin = random:NextNumber(8, 18), lands = lands, lying = lying,
		})
		part.CastShadow = false
		part.Parent = folder
	end
	table.insert(all, vase)
	draw(vase)
	moving = moving or RunService.PreRender:Connect(step)
end)
