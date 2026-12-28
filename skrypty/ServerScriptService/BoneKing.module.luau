--!strict
-- ServerScriptService.BoneKing: makes the boss. SSS.BossSummon calls it once for every king that should come:
--   BoneKing.spawn(place on the ground, which one of them, how many) -> true when he has come, false when he could not
-- `total` already has the kings from the totems in it, nothing is added here. From then on he is an enemy like all others
-- (SSS.Moby, kind "BoneKing"): he comes out of the ground by himself, dies through Moby.obrazenia, leaves a free chest, and
-- goes away with everybody else when a new run begins. What he does is in SSS.BoneKingBrain.
local RS = game:GetService("ReplicatedStorage")
local C = (require(RS:WaitForChild("BoneKingConfig")) :: any).FIGHT
local Moby = require(script.Parent:WaitForChild("Moby")) :: any

local BoneKing = {}

function BoneKing.spawn(position: Vector3, index: number, total: number): boolean
	return Moby.spawnBoss("BoneKing", position, (index - 1) * C.NEXT_KING) ~= nil
end

return BoneKing
