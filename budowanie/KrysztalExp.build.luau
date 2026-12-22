-- Buduje ReplicatedStorage.KrysztalExp: płaski, pikselowy kryształek expa (jedna bryła, kolory w środku, bez wgrywania).
-- Uruchamiać w Edit przez execute_luau. Neon mocno podbija kolory, dlatego liczby w K są ciemniejsze niż na ekranie.
local S = {
	"...###...",
	"..#WSD#..",
	".#WSSMD#.",
	"#WCCCCMM#",
	"#CMSSCSW#",
	"#CDSSCSW#",
	"#CDSSCMW#",
	"#CDSSCMC#",
	"#SDSSCMC#",
	"#SCCCCCS#",
	".#DSSCC#.",
	"..#DCW#..",
	"...###...",
}
local K = {
	["#"] = Color3.fromRGB(60, 74, 86), -- kontur
	D = Color3.fromRGB(71, 88, 105),
	M = Color3.fromRGB(81, 105, 145),
	S = Color3.fromRGB(90, 126, 175),
	C = Color3.fromRGB(102, 165, 200),
	W = Color3.fromRGB(200, 220, 230),
}
local PX = 0.13
local NX, NY = #S[1], #S
local tmp = Instance.new("Folder")
tmp.Name = "_KulkaTmp"
tmp.Archivable = false
tmp.Parent = workspace
local parts, zaj = {}, {}
for y = 1, NY do
	for x = 1, NX do
		local c = S[y]:sub(x, x)
		if K[c] and not zaj[y * 100 + x] then
			-- największy prostokąt tego samego koloru
			local best, bw, bh, maxw = 0, 1, 1, NX
			for h = 1, NY - y + 1 do
				local w = 0
				while w < maxw and x + w <= NX and S[y + h - 1]:sub(x + w, x + w) == c and not zaj[(y + h - 1) * 100 + x + w] do
					w += 1
				end
				if w == 0 then
					break
				end
				maxw = w
				if w * h > best then
					best, bw, bh = w * h, w, h
				end
			end
			for yy = y, y + bh - 1 do
				for xx = x, x + bw - 1 do
					zaj[yy * 100 + xx] = true
				end
			end
			local p = Instance.new("Part")
			p.Anchored = true
			p.Material = Enum.Material.Neon
			p.Color = K[c]
			p.Size = Vector3.new(bw * PX, bh * PX, 0.05)
			p.CFrame = CFrame.new(1150 + (x + (bw - 1) / 2 - (NX + 1) / 2) * PX, 60 + ((NY + 1) / 2 - y - (bh - 1) / 2) * PX, 480)
			p.Parent = tmp
			table.insert(parts, p)
		end
	end
end
local a = table.remove(parts, 1)
local ok, u = pcall(function()
	return a:UnionAsync(parts, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Performance)
end)
tmp:Destroy()
if not ok then
	return "błąd " .. tostring(u)
end
local RS = game:GetService("ReplicatedStorage")
local stary = RS:FindFirstChild("KrysztalExp")
if stary then
	stary:Destroy()
end
u.Name = "KrysztalExp"
u.UsePartColor = false
u.Anchored = true
u.CanCollide = false
u.CanTouch = false
u.CanQuery = false
u.CastShadow = false
u.Material = Enum.Material.Neon
u.CFrame = CFrame.new()
u.Parent = RS
return tostring(u.Size) .. " tri " .. u.TriangleCount
-- Kolory pozostałych kryształków (ten sam rysunek S; tak mają wyglądać NA EKRANIE, dla Neonu trzeba je przyciemnić
-- krzywą ekran<-Color: 0<-20, 36<-60, 60<-70, 110<-85, 168<-105, 210<-125, 252<-165, 255<-215):
-- KrysztalExp5 (fioletowy):  # 60,28,100  D 120,60,165  M 165,95,235  S 200,135,255  C 230,185,255  W 255,245,255
-- KrysztalExp25 (czerwony):  # 95,20,36   D 160,45,60   M 215,60,70   S 255,100,95   C 255,165,150  W 255,245,235
