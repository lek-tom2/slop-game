--!strict
-- StarterPlayerScripts.BossSummonView: the sword in the rock where SSS.BossSummon has put its invisible box. Before the click it
-- shines, then the sword goes into the rock and all light goes out. Only a picture: the server gives the attributes State (ready,
-- summoning, used) and ClickedAt (server time). Who joins later sees at once how it is now. When and where everything moves is in
-- RS.BossSummonMotion, the parts are made by RS.BossSummonModel. Nothing runs when it is far away or used up.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Motion = require(RS:WaitForChild("BossSummonMotion")) :: any
local Model = require(RS:WaitForChild("BossSummonModel")) :: any

local NEAR = 160 -- studs from the camera: farther it stands still
local SCALE: number = Motion.SCALE

type Look = {
	ground: CFrame, model: any, start: number?, -- when it was clicked, os.clock()
	values: { [string]: number }, -- as it is drawn now
	from: { [string]: number }?, fromAt: number, fromLong: number, -- goes over from these values, so that nothing jumps
	drawn: { [string]: number }, effects: { [string]: BasePart }, connection: RBXScriptConnection,
}
local looks: { [Instance]: Look } = {}
local active: { [Look]: boolean } = {}

local folder = Instance.new("Folder") -- Fog hides what is here when it is far
folder.Name = "SummonLooks"
folder.Parent = workspace

local function near(look: Look): boolean
	return (workspace.CurrentCamera.CFrame.Position - look.ground.Position).Magnitude < NEAR
end

-- has the light changed enough to be seen? Most parts stay the same for many frames
local function changed(look: Look, name: string): number?
	local level = math.round(look.values[name] * 20)
	if look.drawn[name] == level then
		return nil
	end
	look.drawn[name] = level
	return level / 20
end

local function shine(part: BasePart, level: number, off: Color3, on: Color3)
	part.Material = if level > 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Color = if level <= 1 then off:Lerp(on, level) else on:Lerp(Model.WHITE, math.min(level - 1, 1))
end

local function draw(look: Look)
	local v, model = look.values, look.model
	local sword = look.ground * CFrame.new(v.x * SCALE, v.y * SCALE, v.z * SCALE) * CFrame.Angles(0, 0, v.tilt)
	local parts, frames = table.clone(model.sword), table.create(#model.sword + 8)
	for i, frame in model.swordFrames do
		frames[i] = sword * frame
	end
	for i, pebble in model.pebbles do
		local frame = Motion.pebble(i, v.fall, v.float)
		table.insert(parts, pebble)
		table.insert(frames, look.ground * (frame.Rotation + frame.Position * SCALE))
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)

	for i = 1, 4 do
		local level = changed(look, "sign" .. i)
		if level then
			for _, part in model.signs[i] do
				shine(part, level, Model.SIGN_OFF, Model.SHINE)
			end
		end
		level = changed(look, "crack" .. i)
		if level then
			for _, part in model.cracks[i] do
				part.Material = Enum.Material.Neon
				part.Transparency = 1 - math.min(level, 1)
			end
		end
	end
	local eye, jewel, pillar, light = changed(look, "eye"), changed(look, "jewel"), changed(look, "pillar"), changed(look, "light")
	if eye then
		for _, part in model.eyes do
			shine(part, eye, Model.EYE_OFF, Model.SHINE)
		end
	end
	if jewel then
		shine(model.jewel, jewel, Model.JEWEL_OFF, Model.JEWEL)
	end
	if pillar then
		model.pillar.Transparency = 1 - math.clamp(pillar * 0.08, 0, 0.3)
	end
	if light then
		model.light.Enabled, model.light.Brightness, model.light.Range = light > 0, 1.4 * light, 18 + 5 * light
	end
end

local function clean(look: Look)
	for _, part in look.effects do
		part:Destroy()
	end
	table.clear(look.effects)
end

-- the flash and the wave on the ground, only for a moment after the sword has hit
local function drawEffects(look: Look, t: number)
	local wave, waveClear = Motion.wave(t)
	local flash, flashClear = Motion.flash(t)
	if not wave and not flash then
		clean(look)
		return
	end
	local function effect(name: string, make: () -> BasePart): BasePart
		local part = look.effects[name]
		if not part then
			part = make()
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
			part.Material, part.Color = Enum.Material.Neon, Model.SHINE
			part.Parent = folder
			look.effects[name] = part
		end
		return part
	end
	if wave then
		local ring = effect("wave", function()
			local meshes = RS:FindFirstChild("TotemMeshes") -- the same ring as under the obelisks
			local pattern = meshes and meshes:FindFirstChild("Ring")
			if pattern then
				return pattern:Clone() :: BasePart
			end
			local disc = Instance.new("Part")
			disc.Shape = Enum.PartType.Cylinder
			return disc
		end)
		local middle = ring:GetAttribute("Middle") :: CFrame? or CFrame.Angles(0, 0, math.pi / 2)
		ring.Size = Vector3.new(0.25, wave * 2 * SCALE, wave * 2 * SCALE) -- it lies: its X is up
		ring.CFrame = look.ground * CFrame.new(0, 0.25, 0) * middle
		ring.Transparency = waveClear
	end
	local ball = effect("flash", function()
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Ball
		return part
	end)
	ball.Transparency = flashClear
	if flash then
		ball.Color = Model.WHITE
		ball.Size = Vector3.one * flash * 2 * SCALE
		ball.CFrame = look.ground * CFrame.new(0, 1.9 * SCALE, 0)
	end
end

local function count(look: Look, now: number)
	local target = Motion.values(look.start and now - look.start, now)
	local from = look.from
	if from then
		local u = math.clamp((now - look.fromAt) / look.fromLong, 0, 1)
		if u >= 1 then
			look.from = nil
		else
			for name, value in target do
				target[name] = from[name] + (value - from[name]) * u
			end
		end
	end
	look.values = target
end

local moving: RBXScriptConnection? = nil
local function step()
	local now = os.clock()
	for look in active do
		count(look, now)
		draw(look)
		if look.start then
			drawEffects(look, now - look.start)
		end
		if look.start and now - look.start > Motion.DONE or not near(look) then
			clean(look)
			active[look] = nil
		end
	end
	if moving and not next(active) then
		moving:Disconnect()
		moving = nil
	end
end
local function wake(look: Look)
	active[look] = true
	moving = moving or RunService.PreRender:Connect(step)
end

local function snap(look: Look) -- at once as it is in the end
	look.from = nil
	look.values = Motion.values(if look.start then math.huge else nil, os.clock())
	draw(look)
end

local function follow(look: Look, box: Instance)
	local now, state = os.clock(), box:GetAttribute("State")
	if state == "ready" then
		if not look.start then
			return
		end
		look.start = nil -- no boss came: it shines again
		clean(look)
		look.from, look.fromAt, look.fromLong = look.values, now, 0.8
	elseif not look.start then
		local at = box:GetAttribute("ClickedAt") :: number?
		look.start = now - (if at then math.max(workspace:GetServerTimeNow() - at, 0) else math.huge)
		look.from, look.fromAt, look.fromLong = look.values, now, 0.15
	else
		return -- summoning -> used: the animation goes on
	end
	if not near(look) or look.start and now - look.start > Motion.DONE then
		snap(look)
	else
		wake(look)
	end
end

local function remove(box: Instance)
	local look = looks[box]
	if look then
		looks[box] = nil
		active[look] = nil
		look.connection:Disconnect()
		clean(look)
		for _, part in look.model.all do
			part:Destroy()
		end
	end
end

local function put(box: Instance)
	if not box:IsA("BasePart") or looks[box] then
		return
	end
	local ground = box.CFrame * CFrame.new(0, -box.Size.Y / 2, 0)
	local look: Look
	look = {
		ground = ground, model = Model.build(ground, UserInputService.PreferredInput == Enum.PreferredInput.Touch),
		values = {}, fromAt = 0, fromLong = 1, drawn = {}, effects = {},
		connection = box:GetAttributeChangedSignal("State"):Connect(function()
			follow(look, box)
		end),
	}
	looks[box] = look
	snap(look)
	follow(look, box)
	for _, part in look.model.all do -- after they stand in their places, Fog remembers where they are
		part.Parent = folder
	end
end

local boxes = workspace:WaitForChild("BossSummon")
boxes.ChildAdded:Connect(put) -- it comes and goes, because the place uses streaming
boxes.ChildRemoved:Connect(remove)
for _, box in boxes:GetChildren() do
	put(box)
end

while true do
	task.wait(0.5)
	for _, look in looks do
		if not active[look] and near(look) and (not look.start or os.clock() - look.start < Motion.DONE) then
			wake(look)
		end
	end
end
