-- Buduje workspace.Auto (wersja testowa: wygląd się nie liczy, ma jeździć).
-- Jazda: VehicleSeat (W/S gaz/wsteczny, A/D skręt). Ruch robią ograniczenia fizyczne,
-- a nie tarcie kół, więc kierunki zależą tylko od tego, gdzie patrzy fotel.

local START = CFrame.new(0, 2.6, 25)

if workspace:FindFirstChild("Auto") then
	workspace.Auto:Destroy()
end
local auto = Instance.new("Model")
auto.Name = "Auto"

local function czesc(nazwa, rozmiar, cf, kolor)
	local p = Instance.new("Part")
	p.Name = nazwa
	p.Size = rozmiar
	p.CFrame = START * cf
	p.Color = kolor
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = auto
	return p
end

-- podwozie (przód auta = -Z)
local podwozie = czesc("Podwozie", Vector3.new(6, 1, 10), CFrame.new(), Color3.fromRGB(200, 40, 40))
local fotel = Instance.new("VehicleSeat")
fotel.Name = "Fotel"
fotel.Size = Vector3.new(2, 1, 2)
fotel.CFrame = START * CFrame.new(0, 1, 1)
fotel.Color = Color3.fromRGB(30, 30, 30)
fotel.HeadsUpDisplay = true
fotel.Parent = auto
czesc("Maska", Vector3.new(6, 1, 3), CFrame.new(0, 1, -3.5), Color3.fromRGB(220, 60, 60))

local function spawaj(a, b)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end
spawaj(podwozie, fotel)
spawaj(podwozie, auto.Maska)

-- koła: bez tarcia, tylko trzymają auto nad ziemią
local bezTarcia = PhysicalProperties.new(0.7, 0, 0, 100, 1)
for _, x in { -3.4, 3.4 } do
	for _, z in { -3.3, 3.3 } do
		local k = czesc("Kolo", Vector3.new(1, 3, 3), CFrame.new(x, -0.6, z), Color3.fromRGB(20, 20, 20))
		k.Shape = Enum.PartType.Cylinder
		k.CustomPhysicalProperties = bezTarcia
		spawaj(podwozie, k)
	end
end

-- ograniczenia, które napędzają auto
local at = Instance.new("Attachment")
at.Name = "Naped"
at.Parent = podwozie

local gaz = Instance.new("LinearVelocity")
gaz.Name = "Gaz"
gaz.Attachment0 = at
gaz.RelativeTo = Enum.ActuatorRelativeTo.Attachment0
gaz.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
gaz.LineDirection = Vector3.new(0, 0, -1)
gaz.LineVelocity = 0
gaz.MaxForce = 60000
gaz.Parent = podwozie

local przyczepnosc = Instance.new("LinearVelocity")
przyczepnosc.Name = "Przyczepnosc"
przyczepnosc.Attachment0 = at
przyczepnosc.RelativeTo = Enum.ActuatorRelativeTo.Attachment0
przyczepnosc.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
przyczepnosc.LineDirection = Vector3.new(1, 0, 0)
przyczepnosc.LineVelocity = 0
przyczepnosc.MaxForce = 40000
przyczepnosc.Parent = podwozie

local skret = Instance.new("AngularVelocity")
skret.Name = "Skret"
skret.Attachment0 = at
skret.RelativeTo = Enum.ActuatorRelativeTo.Attachment0
skret.AngularVelocity = Vector3.zero
skret.MaxTorque = 200000
skret.Parent = podwozie

auto.PrimaryPart = podwozie

-- skrypt jazdy
local s = Instance.new("Script")
s.Name = "Jazda"
s.Source = [==[
local RunService = game:GetService("RunService")
local auto = script.Parent
local fotel = auto:WaitForChild("Fotel")
local podwozie = auto:WaitForChild("Podwozie")
local gaz = podwozie:WaitForChild("Gaz")
local skret = podwozie:WaitForChild("Skret")

local MAX_PRZOD = 60   -- studów/s
local MAX_TYL = 20
local PRZYSPIESZENIE = 30
local HAMOWANIE = 60
local SKRET = 1.6     -- rad/s przy pełnej prędkości

local predkosc = 0
RunService.Heartbeat:Connect(function(dt)
	local g = fotel.ThrottleFloat
	local cel = g > 0 and g * MAX_PRZOD or g * MAX_TYL
	if fotel.Occupant == nil then
		cel = 0
	end
	local zmiana = (cel == 0 or math.sign(cel) ~= math.sign(predkosc)) and HAMOWANIE or PRZYSPIESZENIE
	if predkosc < cel then
		predkosc = math.min(cel, predkosc + zmiana * dt)
	else
		predkosc = math.max(cel, predkosc - zmiana * dt)
	end
	gaz.LineVelocity = predkosc

	-- skręt rośnie z prędkością, a na wstecznym działa odwrotnie (jak w aucie)
	local czynnik = math.clamp(math.abs(predkosc) / 15, 0, 1) * math.sign(predkosc)
	skret.AngularVelocity = Vector3.new(0, -fotel.SteerFloat * SKRET * czynnik, 0)
end)
]==]
s.Parent = auto

auto.Parent = workspace
return auto
