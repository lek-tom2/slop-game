--!strict
-- StarterPlayerScripts.LobbyMotion (place "Lobby"): turns the light in the teleports and waves the flags. Only for the eyes: every client
-- moves its own copies of these parts, the server knows nothing about it.
local RunService = game:GetService("RunService")
if not game:IsLoaded() then
	game.Loaded:Wait() -- the parts below have to be here already
end
local lobby = workspace:WaitForChild("Lobby")
local TURN, WAVE = 0.9, 3 -- radians per second

local swirls, centers, offsets = {} :: { BasePart }, {} :: { CFrame }, {} :: { CFrame }
for _, chamber in lobby:WaitForChild("Chambers"):GetChildren() do
	local center = (chamber:WaitForChild("Door") :: BasePart).CFrame
	for _, part in chamber:GetChildren() do
		if part.Name == "Swirl" then
			table.insert(swirls, part :: BasePart)
			table.insert(centers, center)
			table.insert(offsets, center:ToObjectSpace((part :: BasePart).CFrame))
		end
	end
end
local flags, rest, order = {} :: { BasePart }, {} :: { CFrame }, {} :: { number }
for _, part in lobby:GetDescendants() do
	if part.Name == "Flag" and part:IsA("BasePart") then
		table.insert(flags, part)
		table.insert(rest, part.CFrame)
		table.insert(order, part:GetAttribute("Order") :: number)
	end
end

local swirlsAt, flagsAt = table.create(#swirls) :: { CFrame }, table.create(#flags) :: { CFrame }
RunService.Heartbeat:Connect(function()
	local t = os.clock()
	local turn = CFrame.Angles(0, 0, -t * TURN % (2 * math.pi))
	for i, center in centers do
		swirlsAt[i] = center * turn * offsets[i]
	end
	for i, frame in rest do -- the end of a flag moves more than the part at its pole
		local a = t * WAVE - order[i] * 1.3
		flagsAt[i] = frame * CFrame.new(0, 0, math.sin(a) * 0.3 * order[i]) * CFrame.Angles(0, math.cos(a) * 0.35, 0)
	end
	workspace:BulkMoveTo(swirls, swirlsAt, Enum.BulkMoveMode.FireCFrameChanged)
	workspace:BulkMoveTo(flags, flagsAt, Enum.BulkMoveMode.FireCFrameChanged)
end)
