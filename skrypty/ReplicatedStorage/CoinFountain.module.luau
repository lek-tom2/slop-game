-- ReplicatedStorage.CoinFountain: the movement of golden coins. They jump out of a place, bounce once on the ground and are pulled
-- to the player, wherever he is then. It does not know where the coins come from: StarterPlayerScripts.GoldCoinsView gives it parts.
--   local fountain = CoinFountain.new(take, give, most)  -- take() gives a coin (part), give(part) takes it back, most = at once
--   fountain:burst(from, ground, count)                  -- from = Vector3, ground = height of the ground there
--   local arrived = fountain:step(dt, target, parts, frames)  -- adds what has to be moved; target = Vector3 or nil (nobody to fly to)
local C = require(script.Parent:WaitForChild("GoldCoinsConfig"))

local CoinFountain = {}
CoinFountain.__index = CoinFountain

local function between(range)
	return range[1] + (range[2] - range[1]) * math.random()
end

function CoinFountain.new(take, give, most)
	return setmetatable({ take = take, give = give, most = most, coins = {}, time = 0 }, CoinFountain)
end

function CoinFountain:count()
	return #self.coins
end

function CoinFountain:burst(from, ground, count)
	local flying = #self.coins
	count = math.min(count, C.MOST_IN_BURST)
	if flying + count > self.most / 2 then
		count = math.ceil(count / 2)
	end
	count = math.min(count, self.most - flying)
	local floor = ground + C.RADIUS
	from = Vector3.new(from.X, math.max(from.Y, floor), from.Z)
	for i = 1, count do
		local angle, side, up = (i + math.random() * 0.6) / count * 2 * math.pi, between(C.SIDE), between(C.UP)
		table.insert(self.coins, {
			part = self.take(), from = from, floor = floor, born = self.time,
			x = math.cos(angle) * side, z = math.sin(angle) * side, up = up,
			lands = (up + math.sqrt(up * up + 2 * C.GRAVITY * (from.Y - floor))) / C.GRAVITY, -- seconds to the ground
			pull = C.WAIT + (i - 1) * C.NEXT, turn = i,
		})
	end
end

-- where a coin is so many seconds after the jump, before anything pulls it
local function jump(coin, age)
	local g, way, y = C.GRAVITY, age, 0
	if age < coin.lands then
		y = coin.from.Y + coin.up * age - g / 2 * age * age
	else
		local again = (g * coin.lands - coin.up) * C.BOUNCE -- speed up after the bounce
		local b = math.min(age - coin.lands, 2 * again / g)
		y = coin.floor + again * b - g / 2 * b * b
		way = coin.lands + b * C.SLIDE
	end
	return Vector3.new(coin.from.X + coin.x * way, y, coin.from.Z + coin.z * way)
end
CoinFountain.jump = jump -- for tests

-- dt = 0 during a pause: everything stands
function CoinFountain:step(dt, target, parts, frames)
	self.time += dt
	local coins, arrived = self.coins, 0
	for i = #coins, 1, -1 do
		local coin = coins[i]
		local age = self.time - coin.born
		local place, u = nil, 0
		if age < coin.pull then
			place = jump(coin, age)
		elseif target then
			if not coin.start then
				coin.start = jump(coin, coin.pull)
				coin.flight = math.clamp((target - coin.start).Magnitude / C.FAST, C.FLIGHT, C.FLIGHT_FAR)
			end
			u = (age - coin.pull) / coin.flight
			place = coin.start:Lerp(target, u * u) + Vector3.new(0, math.sin(u * math.pi) * C.ARC, 0)
		end
		if not place or u >= 1 then
			self.give(coin.part)
			coins[i] = coins[#coins]
			coins[#coins] = nil
			arrived += if place then 1 else 0
			continue
		end
		if u > 0.5 and not coin.small then
			coin.small = true
			coin.part.Size *= C.SMALLER -- once, because a new size costs more than a new place
		end
		table.insert(parts, coin.part)
		table.insert(frames, CFrame.new(place) * CFrame.Angles(0, age * C.SPIN + coin.turn, 0) * CFrame.Angles(0, 0, C.TILT))
	end
	return arrived
end

return CoinFountain
