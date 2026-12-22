-- Prism collection display
local root = workspace:FindFirstChild("PrismDisplay")
if root then root:Destroy() end
local pedestal = workspace:FindFirstChild("Piedestal") or workspace:FindFirstChild("Pedestal") or workspace:FindFirstChild("Piedestał")
if not pedestal then return end
local cf, size
if pedestal:IsA("Model") then
	cf, size = pedestal:GetBoundingBox()
elseif pedestal:IsA("BasePart") then
	cf, size = pedestal.CFrame, pedestal.Size
else
	return
end
local center = cf.Position
local floor = center.Y - size.Y / 2
local radius = math.max(size.X, size.Z) / 2 + 0.8
local scale = math.clamp(radius / 4, 0.75, 2)
local folder = Instance.new("Folder")
folder.Name = "PrismDisplay"
folder.Parent = workspace
local dark = Color3.fromRGB(25, 28, 53)
local edge = Color3.fromRGB(71, 76, 112)
local cyan = Color3.fromRGB(74, 232, 255)
local gold = Color3.fromRGB(255, 197, 91)
local violet = Color3.fromRGB(151, 94, 255)
local white = Color3.fromRGB(241, 247, 255)
local function part(parent, name, size, frame, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = frame
	p.Color = color
	p.Material = material or Enum.Material.Metal
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.Parent = parent
	return p
end
local function ring(r, y, color, width, count)
	for i = 0, count - 1 do
		local a = i * math.pi * 2 / count
		local b = (i + 1) * math.pi * 2 / count
		local p = Vector3.new(center.X + r * math.cos(a), y, center.Z + r * math.sin(a))
		local q = Vector3.new(center.X + r * math.cos(b), y, center.Z + r * math.sin(b))
		part(folder, "Light rail", Vector3.new(width, width, (q-p).Magnitude + width * 0.4), CFrame.lookAt((p+q)/2, q), color, Enum.Material.Neon)
	end
end
ring(radius, floor + 0.15, cyan, 0.10 * scale, 48)
ring(radius + 0.35 * scale, floor + 0.10, edge, 0.12 * scale, 48)
for i = 0, 23 do
	local a = i * math.pi / 12
	local pos = Vector3.new(center.X + (radius + 0.62*scale)*math.cos(a), floor + 0.12, center.Z + (radius + 0.62*scale)*math.sin(a))
	part(folder, "Inlay", Vector3.new(0.13*scale,0.07*scale,0.35*scale), CFrame.lookAt(pos,Vector3.new(center.X,pos.Y,center.Z)), i%3==0 and gold or edge, i%3==0 and Enum.Material.Neon or Enum.Material.Metal)
end
local function graphic(parent, face, accent, title, subtitle, pack)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Illustration"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(320,460)
	gui.LightInfluence = 0
	gui.Parent = parent
	local function box(x,y,w,h,col,rot)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5,0.5)
		f.Position = UDim2.fromOffset(x,y)
		f.Size = UDim2.fromOffset(w,h)
		f.BackgroundColor3 = col
		f.BorderSizePixel = 0
		f.Rotation = rot or 0
		f.Parent = gui
		return f
	end
	local function round(f, radius)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0,radius)
		c.Parent = f
	end
	local function label(y,h,txt,col,sz,font)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromOffset(10,y)
		l.Size = UDim2.fromOffset(300,h)
		l.Text = txt
		l.TextColor3 = col
		l.TextSize = sz
		l.Font = font or Enum.Font.GothamBold
		l.Parent = gui
	end
	local bg = box(160,230,316,456,dark)
	round(bg,15)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(48,42,87),Color3.fromRGB(15,21,42))
	gradient.Rotation = 65
	gradient.Parent = bg
	for i = 0, 7 do
		local line = box(160,120+i*29,245,2,accent,-20)
		line.BackgroundTransparency = 0.84
	end
	local border = Instance.new("UIStroke")
	border.Color = accent
	border.Thickness = 3
	border.Parent = bg
	label(13,28,pack and "PRISM  /  PACK" or "PRISM  /  CARD",accent,17)
	box(160,52,254,2,accent)
	local art = {
		AETHER = {id=7584008927, name="RAIDEN"},
		NOVA = {id=6409796601, name="JEAN"},
		SOLAR = {id=6925265468, name="BEIDOU"},
		COSMOS = {id=8881175166, name="YAE MIKO"}
	}
	local portrait = art[title]
	local mount = box(160,185,272,236,accent)
	round(mount,13)
	local inset = box(160,185,267,231,dark)
	round(inset,11)
	local artImage = Instance.new("ImageLabel")
	artImage.Name = "Character artwork"
	artImage.AnchorPoint = Vector2.new(0.5,0.5)
	artImage.Position = UDim2.fromOffset(160,185)
	artImage.Size = UDim2.fromOffset(261,225)
	artImage.BackgroundColor3 = dark
	artImage.BorderSizePixel = 0
	artImage.ScaleType = Enum.ScaleType.Crop
	artImage.Image = "rbxthumb://type=Asset&id=" .. tostring(portrait.id) .. "&w=420&h=420"
	artImage.Parent = gui
	round(artImage,9)
	for _,x in ipairs({34,286}) do
		box(x,81,9,2,accent)
		box(x,289,9,2,accent)
	end
	label(309,44,portrait.name,white,29)
	label(355,28,subtitle,accent,16)
	box(160,397,254,2,accent)
	label(404,32,pack and "COLLECTION  •  SEALED" or "COLLECTION  •  SERIES 01",white,13)
end
local function cylinder(name, pos, diameter, height, color, mat)
	local p = part(folder,name,Vector3.new(height,diameter,diameter),CFrame.new(pos)*CFrame.Angles(0,0,math.pi/2),color,mat)
	p.Shape = Enum.PartType.Cylinder
	return p
end
local function exhibit(x, z, accent, title, subtitle, pack, angle)
	local s = scale
	local base = Vector3.new(center.X+x, floor, center.Z+z)
	cylinder("Display base",base+Vector3.new(0,0.18*s,0),3.1*s,0.35*s,dark)
	cylinder("Illuminated rim",base+Vector3.new(0,0.38*s,0),2.95*s,0.09*s,accent,Enum.Material.Neon)
	cylinder("Display top",base+Vector3.new(0,0.48*s,0),2.8*s,0.16*s,edge)
	local model = Instance.new("Model")
	model.Name = title
	model.Parent = folder
	local frame = CFrame.new(base+Vector3.new(0,2.4*s,0))*CFrame.Angles(0,angle,0)
	local body = part(model,pack and "Foil wrapper" or "Card frame",Vector3.new(2.05*s,3.1*s,0.24*s),frame,edge)
	local panel = part(model,"Printed face",Vector3.new(1.94*s,2.93*s,0.03*s),frame*CFrame.new(0,0,0.14*s),dark)
	graphic(panel,Enum.NormalId.Back,accent,title,subtitle,pack)
	local back = part(model,"Reverse face",Vector3.new(1.94*s,2.93*s,0.03*s),frame*CFrame.new(0,0,-0.14*s),dark)
	graphic(back,Enum.NormalId.Front,accent,title,subtitle,pack)
	if pack then
		for _, sign in ipairs({-1,1}) do
			part(model,"Crimp seal",Vector3.new(2.14*s,0.22*s,0.27*s),frame*CFrame.new(0,sign*1.52*s,0),accent)
			for k=0,9 do
				part(model,"Foil rib",Vector3.new(0.035*s,0.17*s,0.015*s),frame*CFrame.new((-0.92+k*0.205)*s,sign*1.52*s,0.145*s),white)
			end
		end
	end
	local light = Instance.new("PointLight")
	light.Color = accent
	light.Brightness = 0.7
	light.Range = 5*s
	light.Parent = body
end
exhibit(-radius-2.1*scale, 0, cyan, "AETHER", "RARE CARD", false, math.rad(12))
exhibit(-radius-5.3*scale, 0.5*scale, violet, "NOVA", "EPIC CARD", false, math.rad(7))
exhibit(radius+2.1*scale, 0, gold, "SOLAR", "GOLD PACK", true, math.rad(-12))
exhibit(radius+5.3*scale, 0.5*scale, violet, "COSMOS", "MYSTERY PACK", true, math.rad(-7))
