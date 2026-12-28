--!strict
-- ReplicatedStorage.GolemSpikes: where the spikes of STONE SPIKES come out of the ground and when. SSS.GolemBrain counts who is hit
-- with it, and StarterPlayerScripts.GolemView.Spikes draws the same places. The numbers are in RS.GolemConfig.
local GolemSpikes = {}

local FIRST = 4 -- studs from the fist to the beginning of a lane
local BETWEEN = 4.3 -- studs between two spikes

export type Spike = { x: number, z: number, after: number, size: number } -- after = seconds from the slam
export type Lane = { corners: { Vector3 }, spikes: { Spike } } -- corners of the zigzag, Y = 0

-- the middle of the lanes is where the fist hits the ground
function GolemSpikes.middle(attack: any, volley: any, x: number, z: number, forward: Vector3): (number, number)
	return x + forward.X * attack.forward - forward.Z * volley.side, z + forward.Z * attack.forward + forward.X * volley.side
end

function GolemSpikes.lanes(attack: any, volley: any, x: number, z: number, forward: Vector3): { Lane }
	x, z = GolemSpikes.middle(attack, volley, x, z, forward)
	local lanes = {}
	for _, degrees in attack.lanes do
		local angle = math.rad(degrees)
		local s, c = math.sin(angle), math.cos(angle)
		-- `along` the lane and `aside` from it
		local function at(along: number, aside: number): Vector3
			local ahead, right = c * along - s * aside, s * along + c * aside
			return Vector3.new(x + forward.X * ahead - forward.Z * right, 0, z + forward.Z * ahead + forward.X * right)
		end
		local corners = { at(FIRST, 0) }
		for i = 1, attack.turns do
			local side = if i % 2 == 0 then 1 else -1
			table.insert(corners, at(FIRST + (i - 0.5) * attack.step, side * volley.first * attack.swing))
		end
		table.insert(corners, at(FIRST + attack.turns * attack.step, 0))
		local spikes, length = {}, 0
		for i = 2, #corners do
			local from, to = corners[i - 1], corners[i]
			local piece = (to - from).Magnitude
			local count = math.max(1, math.round(piece / BETWEEN))
			for k = 0, count - 1 do
				local p = from:Lerp(to, k / count)
				table.insert(spikes, {
					x = p.X, z = p.Z,
					after = attack.warn + (length + piece * k / count) / attack.speed,
					size = 0.62 + 0.012 * #spikes,
				})
			end
			length += piece
		end
		table.insert(lanes, { corners = corners, spikes = spikes })
	end
	return lanes
end

return GolemSpikes
