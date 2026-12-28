-- StarterPlayerScripts.PikselPrompt: pikselowy przycisk "Open" nad skrzynią i paczką
-- (dla każdego ProximityPrompt ze stylem Custom)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Piksele = require(RS:WaitForChild("Piksele"))

local ZLOTY = Color3.fromRGB(255, 205, 50)

local gui = Instance.new("ScreenGui")
gui.Name = "PikselPrompt"
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local function klawisz(prompt, wejscie)
	if wejscie == Enum.ProximityPromptInputType.Touch then
		return "TAP"
	elseif wejscie == Enum.ProximityPromptInputType.Gamepad then
		return (prompt.GamepadKeyCode.Name:gsub("^Button", ""))
	end
	local znak = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
	return znak ~= "" and string.upper(znak) or prompt.KeyboardKeyCode.Name
end

local function napis(rodzic, tekst, rozmiar, kolor, pozycja, wielkosc)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.FontFace = Piksele.CZCIONKA
	t.Text = tekst
	t.TextSize = rozmiar
	t.TextColor3 = kolor
	t.Position = pozycja
	t.Size = wielkosc
	t.ZIndex = 3
	t.Parent = rodzic
	return t
end

ProximityPromptService.PromptShown:Connect(function(prompt, wejscie)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
		return
	end
	local tekstKlawisza = klawisz(prompt, wejscie)
	local szerKlawisza = math.max(40, #tekstKlawisza * 16 + 16)
	local akcja, obiekt = string.upper(prompt.ActionText), string.upper(prompt.ObjectText)
	local szer = szerKlawisza + math.max(#akcja * 16, #obiekt * 10) + 44

	local tablica = Instance.new("BillboardGui")
	tablica.Name = "Prompt"
	tablica.Adornee = prompt.Parent
	tablica.AlwaysOnTop = true
	tablica.Active = true
	tablica.ResetOnSpawn = false
	tablica.Size = UDim2.fromOffset(szer + 8, 72)
	if prompt.Parent:IsA("Attachment") then
		tablica.SizeOffset = Vector2.new(0, 0.5) -- the whole button is above the attachment, on every screen (vases)
	end
	tablica.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.Text = ""
	b.BorderSizePixel = 0
	b.BackgroundColor3 = Piksele.PANEL
	b.Position = UDim2.fromOffset(4, 4)
	b.Size = UDim2.new(1, -8, 1, -8)
	b.Parent = tablica
	Piksele.obrys(b, Piksele.CIEMNY, 4)

	local k = Piksele.kostka(b, Color3.fromRGB(235, 235, 240), UDim2.fromOffset(12, 10), UDim2.fromOffset(szerKlawisza, 36), 2)
	Piksele.wypuklosc(k, 4)
	napis(k, tekstKlawisza, 28, Piksele.CIEMNY, UDim2.new(), UDim2.fromScale(1, 1))
	local x = 12 + szerKlawisza + 14
	local a = napis(b, akcja, 28, Color3.new(1, 1, 1), UDim2.fromOffset(x, 6), UDim2.new(1, -x, 0, 28))
	a.TextXAlignment = Enum.TextXAlignment.Left
	local o = napis(b, obiekt, 16, ZLOTY, UDim2.fromOffset(x, 36), UDim2.new(1, -x, 0, 16))
	o.TextXAlignment = Enum.TextXAlignment.Left

	-- pasek przytrzymania na dole
	local postep = Piksele.kostka(b, ZLOTY, UDim2.new(0, 0, 1, -6), UDim2.new(0, 0, 0, 6), 4)
	local ruch
	local polaczenia = {
		prompt.PromptButtonHoldBegan:Connect(function()
			ruch = TweenService:Create(postep, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.new(1, 0, 0, 6) })
			ruch:Play()
		end),
		prompt.PromptButtonHoldEnded:Connect(function()
			if ruch then
				ruch:Cancel()
			end
			postep.Size = UDim2.new(0, 0, 0, 6)
		end),
	}

	-- dotyk i mysz: przytrzymanie przycisku
	local trzymany = false
	b.InputBegan:Connect(function(w)
		if w.UserInputType == Enum.UserInputType.Touch or w.UserInputType == Enum.UserInputType.MouseButton1 then
			trzymany = true
			prompt:InputHoldBegin()
		end
	end)
	b.InputEnded:Connect(function(w)
		if trzymany and (w.UserInputType == Enum.UserInputType.Touch or w.UserInputType == Enum.UserInputType.MouseButton1) then
			trzymany = false
			prompt:InputHoldEnd()
		end
	end)
	tablica.Parent = gui

	prompt.PromptHidden:Wait()
	for _, p in polaczenia do
		p:Disconnect()
	end
	tablica:Destroy()
end)
