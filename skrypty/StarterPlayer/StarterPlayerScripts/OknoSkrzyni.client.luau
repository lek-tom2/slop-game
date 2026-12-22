-- StarterPlayerScripts.OknoSkrzyni: po otwarciu skrzynki serwer przysyła wylosowany łup (RS.Lup),
-- tu pokazujemy okno z animacją (ReplicatedStorage.OknoSkrzyni) i odsyłamy wybór: "zabierz" / "wyrzuc".
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local OknoSkrzyni = require(RS:WaitForChild("OknoSkrzyni"))
local lup = RS:WaitForChild("Lup")

local gui = Instance.new("ScreenGui")
gui.Name = "OknoSkrzyni"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 20 -- nad HUD-em
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

lup.OnClientEvent:Connect(function(d)
	if type(d) ~= "table" or d.komunikat then
		return
	end
	OknoSkrzyni.pokaz(gui, d, {
		wybor = function(w)
			lup:FireServer(w)
		end,
	})
end)
