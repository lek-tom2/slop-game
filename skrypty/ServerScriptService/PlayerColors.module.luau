-- ServerScriptService.PlayerColors: an outline around every player in his own color, up to 4 different ones.
-- A player gets the first free color when he joins and keeps it until he leaves, also after a death.
-- The color is his attribute PlayerColor, so other scripts can use it too. SSS.Ataki starts it.
local Players = game:GetService("Players")

local PlayerColors = {}
PlayerColors.COLORS = {
	Color3.fromRGB(55, 135, 255), -- blue
	Color3.fromRGB(235, 55, 55), -- red
	Color3.fromRGB(255, 215, 50), -- yellow
	Color3.fromRGB(70, 215, 80), -- green
}

local taken: { [Player]: number } = {} -- place on the list

-- the first color that the fewest players have (a fifth player shares one with somebody)
local function freeColor(): number
	local counts = table.create(#PlayerColors.COLORS, 0)
	for _, i in taken do
		counts[i] += 1
	end
	local best = 1
	for i, count in counts do
		if count < counts[best] then
			best = i
		end
	end
	return best
end

local function outline(player: Player, character: Model)
	local old = character:FindFirstChild("PlayerOutline")
	if old then
		old:Destroy()
	end
	local highlight = Instance.new("Highlight")
	highlight.Name = "PlayerOutline"
	highlight.FillTransparency = 1 -- only the edge, the character looks as before
	highlight.OutlineTransparency = 0
	highlight.OutlineColor = PlayerColors.COLORS[taken[player]]
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded -- not through walls
	highlight.Parent = character
end

local function join(player: Player)
	if taken[player] then
		return
	end
	taken[player] = freeColor()
	player:SetAttribute("PlayerColor", PlayerColors.COLORS[taken[player]])
	player.CharacterAdded:Connect(function(character)
		if taken[player] then
			outline(player, character)
		end
	end)
	if player.Character then
		outline(player, player.Character)
	end
end

function PlayerColors.start()
	Players.PlayerAdded:Connect(join)
	Players.PlayerRemoving:Connect(function(player)
		taken[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		join(player)
	end
end

return PlayerColors
