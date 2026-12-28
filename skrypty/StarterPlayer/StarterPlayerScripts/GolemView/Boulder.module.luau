--!strict
-- StarterPlayerScripts.GolemView.Boulder: BOULDER TOSS: the rock in the hands of the golem, its flight, the red circle where it will
-- fall, and its pieces. The circle goes with the chosen player until SSS.GolemBrain sends the place where it stops.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Ground = require(script.Parent:WaitForChild("Ground")) :: any
local Effects = require(script.Parent.Parent:WaitForChild("WeaponsView"):WaitForChild("Effects")) :: any

local SIZE = 3.2 -- the stone of the Boulders weapon, so many times bigger
local RADIUS = 1.75 * SIZE
local HELD = 1 -- second of the attack: from here the rock is between the fists (still under the ground)
local ARC = 0.1 -- how high it flies: 5 studs and this part of the distance
local SPIN = 5 -- radians per second
local PIECES, STAY = 6, 1.5 -- seconds
local RED = Color3.fromRGB(255, 42, 28)

local Boulder = {}
Boulder.__index = Boulder

local function rock(folder: Instance, scale: number): MeshPart
	local part = RS:WaitForChild("WeaponMeshes"):WaitForChild("Boulder"):Clone() :: MeshPart
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.Size *= scale
	part.Transparency = 0
	part.Parent = folder
	return part
end

-- impact = an attachment with the dust and sparks of a golem's slam
function Boulder.new(folder: Instance, attack: any, target: number?, impact: Attachment)
	local base = Ground.part("GolemMark")
	base.Size, base.Transparency = Vector3.one * 0.2, 1
	local burst = impact:Clone()
	burst.CFrame = CFrame.identity
	burst.Parent = base
	return setmetatable({
		folder = folder, attack = attack, target = target,
		base = base, burst = burst,
		rock = nil :: MeshPart?, marks = nil :: { CylinderHandleAdornment }?,
		point = nil :: Vector3?, -- from the server: where it falls
		shown = nil :: Vector3?, -- the middle of the red circle
		from = nil :: Vector3?, -- where the rock left the hands
		pieces = {} :: { { part: MeshPart, way: Vector3, up: number, spin: Vector3 } },
		broken = nil :: number?, -- seconds since it fell
	}, Boulder)
end

export type Boulder = typeof(Boulder.new(nil :: any, nil, nil, nil :: any))

local function mark(self: Boulder, time: number)
	local a = self.attack
	local place = self.point
	if not place then
		local player = self.target and Players:GetPlayerByUserId(self.target)
		local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		place = if root and time < a.lock then root.Position else self.shown
	end
	if not place then
		return
	end
	local y, up = Ground.at(place.X, place.Y + 4, place.Z, 60)
	local at = Vector3.new(place.X, y or place.Y, place.Z)
	self.shown = at
	self.base.CFrame = CFrame.new(at + up * 0.35) * CFrame.fromRotationBetweenVectors(Vector3.yAxis, up)
	local marks = self.marks
	if not marks then
		self.base.Parent = self.folder
		marks = { Ground.ring(self.base, RED, 0.72), Ground.ring(self.base, RED, 0.6), Ground.ring(self.base, RED, 0.1) }
		self.marks = marks
	end
	local all, inside, edge = marks[1], marks[2], marks[3]
	all.Radius = a.radius
	-- it fills up until the rock falls
	inside.Radius = math.max(0.1, a.radius * math.clamp((time - a.lock) / (a.hit - a.lock), 0, 1))
	edge.Radius, edge.InnerRadius = a.radius, a.radius - 0.8
end

local function shatter(self: Boulder, at: Vector3)
	if self.rock then
		self.rock:Destroy()
		self.rock = nil
	end
	for _, ring in self.marks or {} do
		ring:Destroy()
	end
	self.base.CFrame = CFrame.new(at)
	self.base.Parent = self.folder
	for _, emitter in self.burst:GetChildren() :: { any } do
		if emitter:IsA("ParticleEmitter") then
			emitter:Emit(emitter:GetAttribute("Ile") or 10)
		end
	end
	Effects.emit("Stone", CFrame.new(at + Vector3.new(0, 2, 0)), 40, Vector3.new(6, 2, 6))
	for i = 1, PIECES do
		local angle = (i + math.random() * 0.6) / PIECES * 2 * math.pi
		table.insert(self.pieces, {
			part = rock(self.folder, SIZE * (0.3 + math.random() * 0.2)),
			way = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (9 + math.random() * 7),
			up = 17 + math.random() * 10,
			spin = Vector3.new(math.random(), math.random(), math.random()) * 6,
		})
	end
	self.broken = 0
end

-- time = seconds in the attack at its normal speed, grip = the place between the fists, both as they are drawn now
function Boulder.update(self: Boulder, dt: number, time: number, grip: Vector3)
	local a = self.attack
	if self.broken then
		local age = self.broken + dt
		self.broken = age
		local at = self.shown :: Vector3
		for _, piece in self.pieces do
			local fly = math.min(age, 2 * piece.up / 74)
			local out = piece.way * (0.25 + fly)
			local y = 1 + piece.up * fly - 37 * fly * fly - 5 * math.clamp((age - 0.95) / (STAY - 0.95), 0, 1) -- at the end into the ground
			piece.part.CFrame = CFrame.new(at + out + Vector3.new(0, y, 0)) * CFrame.Angles(piece.spin.X * fly, piece.spin.Y * fly, piece.spin.Z * fly)
		end
		return
	end
	if time >= a.follow and time < a.hit then
		mark(self, time)
	end
	if time >= a.hit then
		if self.shown then
			shatter(self, self.shown)
		else
			self.broken = STAY -- nobody to throw at
		end
	elseif time >= HELD then
		local body = self.rock or rock(self.folder, SIZE)
		self.rock = body
		local to = self.shown
		if time < a.throw or not to then
			self.from = grip
			body.CFrame = CFrame.new(grip)
		else
			local from = self.from or grip
			local u = (time - a.throw) / (a.hit - a.throw)
			local last = to + Vector3.new(0, RADIUS * 0.6, 0)
			local high = 4 * u * (1 - u) * (5 + ARC * (to - from).Magnitude)
			local way = (to - from) * Vector3.new(1, 0, 1)
			local axis = if way.Magnitude > 0.1 then Vector3.yAxis:Cross(way.Unit) else Vector3.xAxis
			body.CFrame = CFrame.new(from:Lerp(last, u) + Vector3.new(0, high, 0)) * CFrame.fromAxisAngle(axis, SPIN * (time - a.throw))
		end
	end
end

function Boulder.busy(self: Boulder): boolean
	return self.broken ~= nil and self.broken < STAY
end

function Boulder.destroy(self: Boulder)
	if self.rock then
		self.rock:Destroy()
		self.rock = nil
	end
	for _, piece in self.pieces do
		piece.part:Destroy()
	end
	table.clear(self.pieces)
	self.base:Destroy()
end

return Boulder
