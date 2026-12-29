-- only for a test in Studio (Play, server): walks through the light of every teleport and out again
local player = game:GetService("Players"):GetPlayers()[1]
local character = player.Character
local human, root = character.Humanoid, character.HumanoidRootPart
local out = {}
local gui = player.PlayerGui
for number = 1, 8 do
	local chamber = workspace.Lobby.Chambers["Chamber" .. number]
	local door = chamber.Door.CFrame
	character:PivotTo(CFrame.new((door * CFrame.new(0, 0, 12)).Position) + Vector3.new(0, 1, 0))
	task.wait(1.8)
	local began, inside = os.clock(), false
	while os.clock() - began < 6 and not inside do
		human:MoveTo((door * CFrame.new(0, 0, -1)).Position)
		task.wait(0.1)
		local p = chamber.Inside.CFrame:PointToObjectSpace(root.Position)
		inside = math.abs(p.X) < 6 and math.abs(p.Z) < 6
	end
	local sign = chamber.Sign.Screen
	table.insert(out, string.format("teleport %d: %s after %.1f s, sign %s %s", number, inside and "inside" or "NOT INSIDE", os.clock() - began, sign.Count.Text, sign.Status.Text))
	task.wait(0.5)
	human.Health = human.Health
	-- LEAVE is clicked on the client: game.ReplicatedStorage.Chamber:FireServer("leave"); here the time is not wasted on it
	player:LoadCharacter()
	character = player.Character
	human, root = character:WaitForChild("Humanoid"), character:WaitForChild("HumanoidRootPart")
	task.wait(0.6)
end
print(table.concat(out, "\n"))
return table.concat(out, "\n")
