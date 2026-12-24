-- Run by hand in the editor: puts the models and the body of the golem enemy into the place. Safe to run again.
-- Source: ServerStorage.GolemyAnimowane, three animated models in full size ("Golem 1", "Golem 5", "Golem 5A").
-- Makes ReplicatedStorage.GolemModels (drawn by StarterPlayerScripts.GolemView, which also scales them)
-- and ServerScriptService.Moby.Golem (invisible box for collisions).
local RS = game:GetService("ReplicatedStorage")
local C = require(RS.GolemConfig:Clone())
local HEIGHT = 10 -- of the box; the golem is taller, but weapons aim at the middle of the box

local old = RS:FindFirstChild("GolemModels")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "GolemModels"
for _, look in C.LOOKS do
	local model = game:GetService("ServerStorage").GolemyAnimowane[look.model]:Clone()
	model.Animacje.Name = "Animations"
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false -- like all enemies
		elseif d:IsA("Attachment") then -- dust and sparks
			d:RemoveTag("TestPartikle")
			d.Name = string.gsub(d.Name, "TestPartikle_", "Impact_")
		end
	end
	model.PrimaryPart.Transparency = 1
	model.PrimaryPart.Anchored = true
	model:PivotTo(CFrame.new(0, C.ROOT_HEIGHT, 0))
	model.Parent = folder
end
folder.Parent = RS

local moby = game:GetService("ServerScriptService").Moby
if moby:FindFirstChild("Golem") then
	moby.Golem:Destroy()
end
local body = Instance.new("Part")
body.Name = "Golem"
body.Size = Vector3.new(C.BODY, HEIGHT, C.BODY)
body.CFrame = CFrame.new(0, HEIGHT / 2, 0)
body.Transparency = 1
body.Anchored = true
body.CanCollide = false
body.CanTouch = false
body.CanQuery = false
body.CastShadow = false
body:SetAttribute("WysokoscWidoku", math.round(28 * C.SCALE)) -- how tall it looks: that deep it starts when it comes out of the ground
body.Parent = moby
