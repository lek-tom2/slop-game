-- only for a test in Studio (Play, server): a very fast player who jumps tries to leave the lobby in 16 directions
local player = game:GetService("Players"):GetPlayers()[1]
local character = player.Character
local human, root = character.Humanoid, character.HumanoidRootPart
local speed, jump, useJump = human.WalkSpeed, human.JumpPower, human.UseJumpPower
human.WalkSpeed, human.UseJumpPower, human.JumpPower = 90, true, 130
local out, worst = {}, 0
for i = 0, 15 do
	local a = i / 16 * 2 * math.pi
	local way = Vector3.new(math.sin(a), 0, math.cos(a))
	character:PivotTo(CFrame.new(0, 4, -5))
	root.AssemblyLinearVelocity = Vector3.zero
	local began, far, high = os.clock(), 0, 0
	while os.clock() - began < 3.5 do
		human:MoveTo(root.Position + way * 30)
		human.Jump = true
		task.wait(0.05)
		far = math.max(far, Vector3.new(root.Position.X, 0, root.Position.Z).Magnitude)
		high = math.max(high, root.Position.Y)
	end
	worst = math.max(worst, far)
	table.insert(out, string.format("%3d degrees: %.0f studs from the middle, up to y = %.0f, ends at %.0f, %.0f, %.0f", math.deg(a), far, high, root.Position.X, root.Position.Y, root.Position.Z))
end
human.WalkSpeed, human.UseJumpPower, human.JumpPower = speed, useJump, jump
player:LoadCharacter()
table.insert(out, string.format("the farthest: %.0f studs", worst))
print(table.concat(out, "\n"))
return table.concat(out, "\n")
