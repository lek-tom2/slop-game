-- only for a test in Studio (Play, client): the numbers of the lobby, then the state of the top bar and of the teleport window.
-- Run it again after every click and compare the lines.
local player = game:GetService("Players").LocalPlayer
local gui, camera = player.PlayerGui, workspace.CurrentCamera
local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
local head = player.Character and player.Character:FindFirstChild("Head")
local out = {
	string.format("run %s, zoom at most %s, camera now %.1f studs from the head, type %s", tostring(human and human.WalkSpeed), tostring(player.CameraMaxZoomDistance),
		head and (camera.CFrame.Position - head.Position).Magnitude or -1, camera.CameraType.Name),
	"Window = " .. tostring(player:GetAttribute("Window")) .. ", touch controls " .. tostring(game:GetService("GuiService").TouchControlsEnabled),
}
local function describe(name, box)
	local g = gui:FindFirstChild(name)
	table.insert(out, name .. (if g and g.Enabled then " is shown" else " is hidden"))
	if not g or not g.Enabled then
		return
	end
	for _, b in g[box]:GetChildren() do
		if b:IsA("TextButton") and b.Visible then
			local at = b.AbsolutePosition + b.AbsoluteSize / 2
			table.insert(out, string.format("  %-9s %s, kind %s, middle at %.1f, %.1f of the gui, %d x %d", b.Name, if b.Interactable then "works" else "off", tostring(b:GetAttribute("Kind")), at.X, at.Y, b.AbsoluteSize.X, b.AbsoluteSize.Y))
		elseif b:IsA("TextLabel") and b.Text ~= "" then
			table.insert(out, "  text " .. b.Name .. ": " .. b.Text)
		end
	end
end
describe("LobbyBar", "Bar")
do -- the bar against the edges of the screen, the buttons of Roblox and the counter of silver
	local bar, free = gui:FindFirstChild("LobbyBar"), game:GetService("GuiService").TopbarInset
	local counter = gui:FindFirstChild("Silver") and gui.Silver:FindFirstChild("Counter")
	if bar then
		local b = bar.Bar
		table.insert(out, string.format("  screen %d x %d from %d, %d; middle %.1f; bar %d to %d, scale %.3f, top %d; free of Roblox %d to %d, down to %d; counter from %s",
			bar.AbsoluteSize.X, bar.AbsoluteSize.Y, bar.AbsolutePosition.X, bar.AbsolutePosition.Y, bar.AbsolutePosition.X + bar.AbsoluteSize.X / 2,
			b.AbsolutePosition.X, b.AbsolutePosition.X + b.AbsoluteSize.X, b.UIScale.Scale, b.AbsolutePosition.Y, free.Min.X, free.Max.X, free.Max.Y,
			if counter then tostring(counter.AbsolutePosition) else "none"))
	end
end
describe("ChamberWindow", "Panel")
local note = gui:FindFirstChild("ChamberNote")
if note and note.Note.Visible then
	table.insert(out, "note: " .. note.Note.Text)
end
for n = 1, 8 do
	local screen = workspace.Lobby.Chambers["Chamber" .. n].Sign.Screen
	if screen.Status.Text ~= "WALK IN" then
		table.insert(out, "teleport " .. n .. ": " .. screen.Count.Text .. " " .. screen.Status.Text)
	end
end
print(table.concat(out, "\n"))
return table.concat(out, "\n")
