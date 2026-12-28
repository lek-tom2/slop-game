-- Builds ReplicatedStorage.GoldCoin: a golden coin with the same drawing as on the bar at the top (RS.PasekHUD), one solid with its
-- colours inside, nothing is uploaded. Run it in Edit; it can be run again. Neon makes colours much brighter, so the numbers in
-- COLORS are darker than on the screen (the curve is in KrysztalExp.build.luau).
local DRAWING = {
	"...######...",
	".##LLLLYY##.",
	".#LYYYYYYO#.",
	"#LYYOOOOYYO#",
	"#LYOOYYYYYO#",
	"#LYOOYYYYYO#",
	"#LYOOYYYYYO#",
	"#LYOOYYYYYO#",
	"#YYYOOOOYYO#",
	".#YYYYYYYO#.",
	".##OOOOOO##.",
	"...######...",
}
local COLORS = {
	["#"] = Color3.fromRGB(84, 71, 36), -- edge
	L = Color3.fromRGB(215, 153, 99),
	Y = Color3.fromRGB(215, 122, 66),
	O = Color3.fromRGB(123, 94, 48),
}
local PIXEL = 0.09 -- studs; the coin is 12 pixels wide
local EDGE, FACE = 0.18, 0.12 -- thickness

local RS = game:GetService("ReplicatedStorage")
local SIZE = #DRAWING
local work = Instance.new("Folder")
work.Name = "_CoinWork"
work.Archivable = false
work.Parent = workspace
local parts, taken = {}, {}
local function free(x, y, letter)
	return x <= SIZE and y <= SIZE and DRAWING[y]:sub(x, x) == letter and not taken[y * 100 + x]
end
for y = 1, SIZE do
	for x = 1, SIZE do
		local letter = DRAWING[y]:sub(x, x)
		if not COLORS[letter] or taken[y * 100 + x] then
			continue
		end
		-- the biggest rectangle of one colour
		local best, wide, high, limit = 0, 1, 1, SIZE
		for h = 1, SIZE - y + 1 do
			local w = 0
			while w < limit and free(x + w, y + h - 1, letter) do
				w += 1
			end
			if w == 0 then
				break
			end
			limit = w
			if w * h > best then
				best, wide, high = w * h, w, h
			end
		end
		for yy = y, y + high - 1 do
			for xx = x, x + wide - 1 do
				taken[yy * 100 + xx] = true
			end
		end
		local p = Instance.new("Part")
		p.Anchored = true
		p.Material = Enum.Material.Neon
		p.Color = COLORS[letter]
		p.Size = Vector3.new(wide * PIXEL, high * PIXEL, if letter == "#" then EDGE else FACE)
		p.CFrame = CFrame.new(1150 + (x + (wide - 1) / 2 - (SIZE + 1) / 2) * PIXEL, 60 + ((SIZE + 1) / 2 - y - (high - 1) / 2) * PIXEL, 480)
		p.Parent = work
		table.insert(parts, p)
	end
end
local first = table.remove(parts, 1)
local ok, coin = pcall(function()
	return first:UnionAsync(parts, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Performance)
end)
work:Destroy()
if not ok then
	return "error " .. tostring(coin)
end
local old = RS:FindFirstChild("GoldCoin")
if old then
	old:Destroy()
end
coin.Name = "GoldCoin"
coin.UsePartColor = false
coin.Anchored = true
coin.CanCollide = false
coin.CanTouch = false
coin.CanQuery = false
coin.CastShadow = false
coin.Material = Enum.Material.Neon
coin.CFrame = CFrame.new()
coin.Parent = RS
return tostring(coin.Size) .. " tri " .. coin.TriangleCount
