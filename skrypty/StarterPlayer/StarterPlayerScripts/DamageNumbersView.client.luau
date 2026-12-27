--!strict
-- StarterPlayerScripts.DamageNumbersView: the numbers that pop up above an enemy this player hurts and above the player when
-- something hits them. SSS.DamageNumbers says who lost how much, the look is in ReplicatedStorage.DamageNumbersConfig.
-- All numbers are labels in one ScreenGui: a label stands on whole pixels, so the pixel font stays sharp, and after use it
-- waits for the next hit. A number follows the body that MobyWidok draws; when the body is gone, it stays where the body was.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local C = require(RS:WaitForChild("DamageNumbersConfig")) :: any
local Piksele = require(RS:WaitForChild("Piksele")) :: any
local damageEvent = RS:WaitForChild("DamageNumbers") :: UnreliableRemoteEvent
local enemies = workspace:WaitForChild("Moby") -- the bodies from MobyWidok, attribute "Id" = enemy id
local player = Players.LocalPlayer

local STEP = 8 -- pixels, one step of the text size
local LANES = { 0, 1, -1 } -- quick hits on one body stand next to each other: in the middle, to the right, to the left
local MAX = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then C.MAX_TOUCH else C.MAX

local gui = Instance.new("ScreenGui")
gui.Name = "DamageNumbers"
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- the same coordinates as in Camera:WorldToViewportPoint
gui.DisplayOrder = -2 -- under the whole HUD
gui.AutoLocalize = false
gui.Parent = player:WaitForChild("PlayerGui")

---------------------------------------------------------------- whose number it is
local bodies: { [number]: BasePart } = {} -- [enemy id] = body

local function addBody(body: Instance)
	local id = body:GetAttribute("Id")
	if id and body:IsA("BasePart") then
		bodies[id] = body
	end
end
enemies.ChildAdded:Connect(addBody)
enemies.ChildRemoved:Connect(function(body)
	-- the number of the last hit comes after the body is gone, and a destroyed part still knows where it was
	task.delay(C.KEEP_BODY, function()
		local id = body:GetAttribute("Id")
		if id and bodies[id] == body then
			bodies[id] = nil
		end
	end)
end)
for _, body in enemies:GetChildren() do
	addBody(body)
end

---------------------------------------------------------------- the numbers
type Number = {
	label: TextLabel,
	outline: UIStroke,
	textSize: number, fade: number, -- what the label shows now
	look: any, -- one of the looks in the config
	ofEnemy: boolean, -- above an enemy, not above the player
	body: BasePart,
	height: number, -- studs from the middle of the body up to the number
	place: Vector3, -- in the world
	size: number, -- of the text, in pixels
	lane: number, -- index in LANES
	top: number, -- it starts at least this many pixels below the top of the screen
	age: number,
}
local numbers: { Number } = {} -- on the screen now, the oldest first
local aboveEnemies = 0 -- how many of them are above enemies
local spare: { Number } = {}

local function newNumber(): Number
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromOffset(320, 80)
	label.FontFace = Piksele.CZCIONKA
	label.TextYAlignment = Enum.TextYAlignment.Bottom
	label.Visible = false
	local outline = Instance.new("UIStroke")
	outline.Color = Piksele.CIEMNY
	outline.LineJoinMode = Enum.LineJoinMode.Miter -- square corners, like the font
	outline.Parent = label
	label.Parent = gui
	return { label = label, outline = outline, textSize = 0, fade = 0 } :: any
end

local function release(number: Number)
	number.label.Visible = false
	table.insert(spare, number)
	if number.ofEnemy then
		aboveEnemies -= 1
	end
end

-- false when the screen is full of numbers that have only just appeared
local function makeRoom(): boolean
	if aboveEnemies < MAX then
		return true
	end
	local oldest = 1
	while not numbers[oldest].ofEnemy do
		oldest += 1
	end
	if numbers[oldest].age < C.MIN_TIME then
		return false
	end
	release(table.remove(numbers, oldest) :: Number)
	return true
end

-- height of the bar at the top of the screen, as in MobyHUD
local function barHeight(): number
	local free = GuiService.TopbarInset
	return if free.Width > 0 then math.max(free.Max.Y, 44) else 58
end

local function popUp(body: BasePart, amount: number, look: any)
	local ofEnemy = look == C.ENEMY or look == C.CRIT
	local camera = workspace.CurrentCamera
	local view = camera.ViewportSize
	-- the visible golem is taller than its body
	local height = (body:GetAttribute("WysokoscWidoku") or body.Size.Y) - body.Size.Y / 2 + C.GAP
	local place = body.Position + Vector3.new(0, height, 0)
	local p = camera:WorldToViewportPoint(place)
	local steps = math.clamp(math.round(view.Y / C.SCREEN_PER_STEP), C.MIN_STEPS, C.MAX_STEPS) + look.BIGGER
	local bar = barHeight()
	if ofEnemy then
		if p.Z < 1 or p.X < 0 or p.X > view.X or p.Y > view.Y then
			return -- this enemy is not on the screen
		end
		-- near a golem only its head is above the screen, but an enemy that is up there as a whole is out of sight
		if p.Y < bar and camera:WorldToViewportPoint(body.Position).Y < bar then
			return
		end
		if p.Z > C.FAR then
			steps -= 1
		end
		if not makeRoom() then
			return
		end
		aboveEnemies += 1
	end
	local lane = 1
	for i = #numbers, 1, -1 do
		if numbers[i].body == body then
			lane = numbers[i].lane % #LANES + 1
			break
		end
	end

	local number = table.remove(spare) or newNumber()
	local size = steps * STEP
	number.look, number.ofEnemy, number.body, number.height, number.place = look, ofEnemy, body, height, place
	number.size, number.lane, number.age = size, lane, 0
	number.top = if p.Y < bar then bar + math.ceil((1 + C.RISE) * size) else -math.huge
	number.label.Text = math.max(1, math.round(amount)) .. (look.END or "")
	number.label.TextColor3 = look.COLOR
	number.label.ZIndex = if ofEnemy then math.max(1, 999 - math.round(p.Z)) else 1000 -- the nearest one on top
	number.outline.Thickness = math.max(2, math.round(size / 14))
	table.insert(numbers, number)
end

damageEvent.OnClientEvent:Connect(function(taken: number, dealt: buffer?, blocked: number)
	if dealt then
		for o = 0, buffer.len(dealt) - 6, 6 do
			local body = bodies[buffer.readu16(dealt, o)]
			if body then
				local amount = buffer.readf32(dealt, o + 2) -- below zero = a crit
				popUp(body, math.abs(amount), if amount < 0 then C.CRIT else C.ENEMY)
			end
		end
	end
	local character = player.Character
	local head = character and (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart"))
	if head and head:IsA("BasePart") then
		if blocked > 0 then
			popUp(head, blocked, C.SHIELD)
		end
		if taken > 0 then
			popUp(head, taken, C.PLAYER)
		end
	end
end)

local function draw(number: Number, camera: Camera)
	local label, size, body = number.label, number.size, number.body
	if body.Parent then
		number.place = body.Position + Vector3.new(0, number.height, 0)
	end
	local p = camera:WorldToViewportPoint(number.place)
	local x, y = p.X, p.Y
	if p.Z < 1 then
		if number.ofEnemy then
			label.Visible = false -- behind the camera
			return
		end
		x, y = camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2 -- the player looks through the eyes of the character
	end
	local left = 1 - number.age / number.look.TIME -- from 1 to 0
	local fade = math.clamp(1 - left * number.look.TIME / C.FADE_TIME, 0, 1)
	fade = math.floor(fade * 4) / 4 -- in steps, like the rest of the pixel look
	label.Position = UDim2.fromOffset(
		math.round(x + LANES[number.lane] * C.SPREAD * size),
		math.round(math.max(y, number.top) - C.RISE * size * (1 - left * left))
	)
	-- the rest changes only a few times in the life of a number
	local textSize = if number.age < C.POP_TIME then size + STEP else size
	if number.textSize ~= textSize then
		number.textSize = textSize
		label.TextSize = textSize
	end
	if number.fade ~= fade then
		number.fade = fade
		label.TextTransparency = fade
		number.outline.Transparency = fade
	end
	label.Visible = true
end

-- after the camera has moved (MouseCamera), otherwise the numbers would swim when the player looks around
RunService:BindToRenderStep("DamageNumbers", Enum.RenderPriority.Last.Value, function(dt)
	if #numbers == 0 then
		return
	end
	if workspace:GetAttribute("MobyPauza") == true then
		dt = 0
	end
	local camera = workspace.CurrentCamera
	local kept = 0
	for i = 1, #numbers do
		local number = numbers[i]
		number.age += dt
		if number.age >= number.look.TIME then
			release(number)
		else
			kept += 1
			numbers[kept] = number
			draw(number, camera)
		end
	end
	for i = #numbers, kept + 1, -1 do
		numbers[i] = nil
	end
end)
