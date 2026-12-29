-- only for a test in Studio (Play, server): walks the character around the lobby like a player and prints where it could not get
local player = game:GetService("Players"):GetPlayers()[1]
local character = player.Character or player.CharacterAdded:Wait()
local human, root = character:WaitForChild("Humanoid"), character:WaitForChild("HumanoidRootPart")
local lobby = workspace.Lobby
local out = {}
local function say(...)
	table.insert(out, string.format(...))
end
local function go(name, x, z, limit)
	local began, best = os.clock(), math.huge
	while os.clock() - began < (limit or 14) do
		human:MoveTo(Vector3.new(x, root.Position.Y, z))
		task.wait(0.1)
		local away = (Vector3.new(x, 0, z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude
		best = math.min(best, away)
		if away < 2 then
			say("ok     %-22s %.1f s, feet at y = %.2f", name, os.clock() - began, root.Position.Y - root.Size.Y / 2 - human.HipHeight)
			return true
		end
	end
	say("STUCK  %-22s stands at %.1f, %.1f, %.1f, missing %.1f studs", name, root.Position.X, root.Position.Y, root.Position.Z, best)
	return false
end
say("start at %.1f, %.1f, %.1f", root.Position.X, root.Position.Y, root.Position.Z)
go("stairs down", 0, 18)
go("path to the gate", 0, -52)
go("back to the middle", 0, 5)
go("path to the shop", -70, 6)
go("counter of the shop", -89, 7)
go("wheel", -87, -34)
go("lawn for the classes", 70, -4)
go("stairs up", 0, 18)
go("door of the keep", 0, 58)
go("left end of the terrace", 22, 50)
go("side of the stairs", 0, 18)
print(table.concat(out, "\n"))
return table.concat(out, "\n")
