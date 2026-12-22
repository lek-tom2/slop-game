-- StarterPlayerScripts.KulkiWidok: rysuje u gracza kulki z expem (serwer: SSS.Kulki).
-- Kulka wyskakuje z zabitego moba i leży; w pobliżu kamery lekko się unosi i obraca, dalej stoi w miejscu.
-- Zebrana leci do gracza i znika. Wygląd: ReplicatedStorage.KulkaExp.
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local ZDALNE = RS:WaitForChild("KulkiZdarzenia")
local WZOR = RS:WaitForChild("KulkaExp")

local SKALA = 32
local BLISKO = 70 -- dalej od kamery kulki się nie ruszają
local WYSKOK = 0.35 -- sekund
local LOT = 0.18 -- sekund od zebrania do gracza

local folder = Instance.new("Folder")
folder.Name = "Kulki"
folder.Parent = workspace

local kulki = {} -- [id] = { czesc, p, faza, od }
local lecace = {} -- { czesc, p, gracz, od }

local function usun(id)
	local k = kulki[id]
	if k then
		kulki[id] = nil
		k.czesc:Destroy()
	end
end

-- połączone kulki (dużo expa) są trochę większe
local function wielkosc(exp)
	return WZOR.Size * math.clamp(0.9 + exp * 0.05, 1, 1.8)
end

ZDALNE.OnClientEvent:Connect(function(wszystko, usuniete, zebrane, nowe)
	local zegar = os.clock()
	if wszystko then
		for id in kulki do
			usun(id)
		end
	end
	for _, id in usuniete do
		usun(id)
	end
	for _, z in zebrane do
		for _, id in z[2] do
			local k = kulki[id]
			if k then
				kulki[id] = nil
				table.insert(lecace, { czesc = k.czesc, p = k.czesc.Position, gracz = z[1], od = zegar })
			end
		end
	end
	for o = 0, buffer.len(nowe) - 10, 10 do
		local id = buffer.readu16(nowe, o)
		local p = Vector3.new(buffer.readi16(nowe, o + 2), buffer.readi16(nowe, o + 4), buffer.readi16(nowe, o + 6)) / SKALA
		local exp = buffer.readu16(nowe, o + 8)
		local k = kulki[id]
		if k then
			k.czesc.Size = wielkosc(exp) -- ta sama kulka, dostała exp od innej
		else
			local c = WZOR:Clone()
			c.Size = wielkosc(exp)
			c.CFrame = CFrame.new(p)
			c.Parent = folder
			-- przy pełnej liście (wejście do gry) bez wyskoku
			kulki[id] = { czesc = c, p = p, faza = math.random() * 6.28, od = if wszystko then 0 else zegar }
		end
	end
end)
ZDALNE:FireServer() -- jestem gotowy: poproszę o kulki, które już leżą

local czesci, ramki = {}, {}
RunService.PreRender:Connect(function()
	local zegar = os.clock()
	local kam = workspace.CurrentCamera.CFrame.Position
	local pauza = workspace:GetAttribute("MobyPauza") == true
	table.clear(czesci)
	table.clear(ramki)
	if not pauza then
		for _, k in kulki do
			local wiek = zegar - k.od
			if wiek < WYSKOK or (k.p - kam).Magnitude < BLISKO then
				local y = math.sin(zegar * 2.5 + k.faza) * 0.2
				if wiek < WYSKOK then
					local u = wiek / WYSKOK
					y = y * u + 4 * u * (1 - u) * 2.5
				end
				table.insert(czesci, k.czesc)
				table.insert(ramki, CFrame.new(k.p.X, k.p.Y + y, k.p.Z) * CFrame.Angles(0, zegar * 1.5 + k.faza, 0))
			end
		end
	end
	for i = #lecace, 1, -1 do
		local l = lecace[i]
		local u = (zegar - l.od) / LOT
		local postac = l.gracz and l.gracz.Character
		local hrp = postac and postac:FindFirstChild("HumanoidRootPart")
		if u >= 1 or not hrp then
			l.czesc:Destroy()
			table.remove(lecace, i)
		else
			table.insert(czesci, l.czesc)
			table.insert(ramki, CFrame.new(l.p:Lerp(hrp.Position, u * u)))
		end
	end
	if #czesci > 0 then
		workspace:BulkMoveTo(czesci, ramki, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
