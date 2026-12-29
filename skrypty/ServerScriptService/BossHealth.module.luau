--!strict
-- ServerScriptService.BossHealth: tells the players how much health every living boss has. SSS.Moby calls it.
-- RS.BossHealth holds one Configuration per boss, named after its enemy id, with the attributes Boss (the name on the bar),
-- Health and MaxHealth. StarterPlayerScripts.BossBar draws them. Attributes reach also who joins later, and many hits in one
-- moment are one message.
local RS = game:GetService("ReplicatedStorage")

local STAYS = 3 -- seconds after death, so that the players surely see the 0 before it goes away

local folder = RS:FindFirstChild("BossHealth") or Instance.new("Folder")
folder.Name = "BossHealth"
folder.Parent = RS

local entries: { [number]: Configuration } = {}

local BossHealth = {}

function BossHealth.set(id: number, name: string, health: number, max: number)
	local entry = entries[id]
	local new = not entry
	if new then
		entry = Instance.new("Configuration")
		entry.Name = tostring(id)
		entry:SetAttribute("Boss", name)
		entries[id] = entry
	end
	entry:SetAttribute("MaxHealth", max)
	entry:SetAttribute("Health", math.clamp(health, 0, max))
	if new then
		entry.Parent = folder
	end
end

function BossHealth.died(id: number)
	local entry = entries[id]
	if entry then
		entries[id] = nil
		entry:SetAttribute("Health", 0)
		task.delay(STAYS, function()
			entry:Destroy()
		end)
	end
end

-- a new run
function BossHealth.clear()
	table.clear(entries)
	folder:ClearAllChildren()
end

return BossHealth
