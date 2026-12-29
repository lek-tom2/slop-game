-- StarterPlayerScripts.MobyHUD: górny pasek (exp, czas, złoto, zabite, skrzynka, level)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local gracz = Players.LocalPlayer

-- góra: pasek expa, czas, złoto, zabite, koszt skrzynki i level (wygląd: ReplicatedStorage.PasekHUD)
local GuiService = game:GetService("GuiService")
local PasekHUD = require(RS:WaitForChild("PasekHUD"))
local guiPasek = Instance.new("ScreenGui")
guiPasek.Name = "PasekHUD"
guiPasek.ResetOnSpawn = false
guiPasek.IgnoreGuiInset = true
guiPasek.DisplayOrder = -1 -- pod oknami gry
guiPasek.Parent = gracz:WaitForChild("PlayerGui")
local pasek = PasekHUD.zbuduj(guiPasek)

-- napisy omijają przyciski Robloxa w górnych rogach
local function dopasuj()
	local szer = guiPasek.AbsoluteSize.X
	local wolne = GuiService.TopbarInset
	if wolne.Width > 0 then
		pasek.rozmiar(szer, math.max(wolne.Max.Y, 44), wolne.Min.X, math.max(szer - wolne.Max.X, 0))
	else
		pasek.rozmiar(szer, 58, 0, 0)
	end
end
guiPasek:GetPropertyChangedSignal("AbsoluteSize"):Connect(dopasuj)
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(dopasuj)
dopasuj()

local function odswiez()
	pasek.ustaw({
		czas = workspace:GetAttribute("SurvCzas") or 0,
		koniec = workspace:GetAttribute("FinaleAt") or 0,
		zloto = gracz:GetAttribute("Zloto") or 0,
		zabite = gracz:GetAttribute("Zabite") or 0,
		koszt = gracz:GetAttribute("KosztSkrzynki") or 10,
		level = gracz:GetAttribute("Level") or 1,
	})
end
local function odswiezExp()
	pasek.ustawExp((gracz:GetAttribute("Exp") or 0) / (gracz:GetAttribute("ExpMax") or 10))
end
workspace:GetAttributeChangedSignal("SurvCzas"):Connect(odswiez)
workspace:GetAttributeChangedSignal("FinaleAt"):Connect(odswiez)
for _, a in { "Zloto", "Zabite", "KosztSkrzynki", "Level" } do
	gracz:GetAttributeChangedSignal(a):Connect(odswiez)
end
for _, a in { "Exp", "ExpMax" } do
	gracz:GetAttributeChangedSignal(a):Connect(odswiezExp)
end
odswiez()
odswiezExp()

-- wybór kart po levelu: StarterPlayerScripts.CardWindow, sloty broni i przedmiotów, HP i statystyki: StarterPlayerScripts.LoadoutHUD
