-- The rules of the chambers without Roblox: lune run lobby/testy/Parties.test.luau (from the main folder of the repository)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Parties = luau.load(fs.readFile("lobby/skrypty/ServerScriptService/Parties.module.luau"), { debugName = "Parties" })()
local CONFIG = { MAX_PLAYERS = 4, CHOOSE_SECONDS = 45, WAIT_SECONDS = 20, FULL_SECONDS = 3 }

local time, gone, trips = 0, {}, {}
local function new()
	time, gone, trips = 0, {}, {}
	return Parties.new(3, CONFIG, function()
		return time
	end, {
		changed = function() end,
		out = function(player, _, reason)
			gone[player] = reason or "own"
		end,
		depart = function(chamber, members)
			table.insert(trips, { id = chamber.id, members = members })
		end,
	})
end
local function run(p, seconds)
	for _ = 1, seconds * 10 do
		time += 0.1
		p:step()
	end
end
local count = 0
local function test(name, f)
	f(new())
	count += 1
	print("ok  " .. name)
end

test("one player goes after 3 seconds", function(p)
	assert(p:enter("a", 1) and p:choose("a", 1))
	run(p, 2.8)
	assert(#trips == 0)
	run(p, 0.4)
	assert(#trips == 1 and trips[1].members[1] == "a" and p.chambers[1].leaving)
end)
test("a full party goes together, nobody else gets in", function(p)
	p:enter("a", 1)
	p:choose("a", 2)
	run(p, 10)
	assert(#trips == 0 and p:enter("b", 1) and not p:enter("c", 1))
	run(p, 3.2)
	assert(#trips == 1 and #trips[1].members == 2)
	assert(not p:enter("c", 1) and not p:leave("a") and not p:choose("a", 4))
end)
test("when the time is up, those who came go", function(p)
	p:enter("a", 1)
	p:choose("a", 4)
	p:enter("b", 1)
	run(p, 19.5)
	assert(#trips == 0)
	run(p, 0.7)
	assert(#trips[1].members == 2)
end)
test("START: only the host, and it does not wait for more players", function(p)
	p:enter("a", 1)
	p:enter("b", 1)
	p:choose("a", 4)
	assert(not p:startNow("b") and p:startNow("a"))
	run(p, 3.2)
	assert(#trips == 1)
end)
test("START without a chosen number: those who are inside go", function(p)
	p:enter("a", 1)
	p:enter("b", 1)
	assert(not p:startNow("b") and p:startNow("a") and p.chambers[1].size == 2)
	assert(not p:enter("c", 1)) -- full now
	run(p, 3.2)
	assert(#trips == 1 and #trips[1].members == 2)
	assert(not p:startNow("a")) -- leaving already
end)
test("bad sizes from a client", function(p)
	p:enter("a", 1)
	p:enter("b", 1)
	for _, bad in { 0, 1, 5, 2.5, -1, 0 / 0, math.huge, "2", {}, true } do
		assert(not p:choose("a", bad), tostring(bad))
	end
	assert(not p:choose("a", nil) and not p:choose("b", 3) and not p:choose("nobody", 2) and p:choose("a", 3) and not p:choose("a", 3))
end)
test("nobody chooses: the chamber lets everybody out", function(p)
	p:enter("a", 1)
	p:enter("b", 1)
	run(p, 45.2)
	assert(gone.a == "TIME IS UP" and gone.b == "TIME IS UP" and #p.chambers[1].members == 0 and #trips == 0)
	assert(p:enter("c", 1))
end)
test("the next player becomes the host with the whole time", function(p)
	p:enter("a", 1)
	p:enter("b", 1)
	run(p, 40)
	assert(p:leave("a") and gone.a == "own")
	run(p, 40)
	assert(p:choose("b", 1))
end)
test("somebody leaves a full party: it waits again", function(p)
	p:enter("a", 1)
	p:choose("a", 2)
	p:enter("b", 1)
	run(p, 2)
	p:leave("b")
	run(p, 5)
	assert(#trips == 0 and p:enter("c", 1))
	run(p, 3.2)
	assert(#trips == 1)
end)
test("failed teleport: everybody stays and the host chooses again", function(p)
	p:enter("a", 1)
	p:choose("a", 1)
	run(p, 3.2)
	p:fail(p.chambers[1])
	assert(not p.chambers[1].leaving and p.of.a and not p.chambers[1].size)
	assert(p:choose("a", 1))
	run(p, 3.2)
	assert(#trips == 2)
end)
test("the chamber is free again when the party has gone", function(p)
	p:enter("a", 1)
	p:enter("b", 1)
	p:choose("a", 2)
	run(p, 3.2)
	p:leave("a", true)
	assert(p.chambers[1].leaving and not p:enter("c", 1))
	p:leave("b", true)
	assert(not p.chambers[1].leaving and p:enter("c", 1))
end)
test("one player in one chamber, wrong numbers of chambers", function(p)
	assert(p:enter("a", 1) and not p:enter("a", 2) and not p:enter("b", 9))
end)
test("FRIENDS: only friends of the host come in", function(p)
	p:enter("a", 1)
	assert(p.chambers[1].access == "Public" and p:setAccess("a", "Friends"))
	assert(not p:enter("b", 1) and not p:enter("b", 1, false) and p:enter("b", 1, true))
	p:choose("a", 3)
	assert(p:leave("a") and p.chambers[1].access == "Friends" and p.chambers[1].size == 3) -- b is the host now
	assert(not p:enter("c", 1) and p:enter("c", 1, true))
	p:leave("b")
	p:leave("c")
	assert(p.chambers[1].access == "Public" and p:enter("d", 1))
end)
test("PRIVATE: closed for everybody and goes at once", function(p)
	p:enter("a", 1)
	assert(p:setAccess("a", "Private") and p:isFull(p.chambers[1]))
	assert(not p:enter("b", 1) and not p:enter("b", 1, true) and not p:choose("a", 4))
	run(p, 3.2)
	assert(#trips == 1 and #trips[1].members == 1)
	assert(not p:setAccess("a", "Public")) -- too late
end)
test("PRIVATE with friends inside: all of them go, and it does not wait for somebody who leaves", function(p)
	p:enter("a", 1)
	p:choose("a", 4)
	p:enter("b", 1)
	p:enter("c", 1)
	p:setAccess("a", "Private")
	run(p, 1)
	assert(p.chambers[1].size == 3 and p:leave("c") and p.chambers[1].size == 2)
	run(p, 3.2)
	assert(#trips == 1 and #trips[1].members == 2)
end)
test("back from PRIVATE: the host chooses again with the whole time", function(p)
	p:enter("a", 1)
	p:setAccess("a", "Private")
	run(p, 2)
	assert(p:setAccess("a", "Public") and not p.chambers[1].size)
	run(p, 40)
	assert(#trips == 0 and p:enter("b", 1) and p:choose("a", 2))
	run(p, 3.2)
	assert(#trips == 1)
end)
test("the host of a private chamber leaves: the next one chooses, strangers stay outside", function(p)
	p:enter("a", 1)
	p:enter("b", 1)
	p:setAccess("a", "Private")
	p:leave("a")
	local c = p.chambers[1]
	assert(c.access == "Friends" and not c.size and not p:enter("c", 1))
	run(p, 40)
	assert(#trips == 0 and p:setAccess("b", "Private"))
end)
test("failed teleport of a private chamber: strangers stay outside", function(p)
	p:enter("a", 1)
	p:setAccess("a", "Private")
	run(p, 3.2)
	p:fail(p.chambers[1])
	assert(p.chambers[1].access == "Friends" and not p.chambers[1].size and not p:enter("b", 1))
	run(p, 2)
	assert(#trips == 1 and p:setAccess("a", "Private"))
	run(p, 3.2)
	assert(#trips == 2)
end)
test("bad choices of who may join", function(p)
	p:enter("a", 1)
	p:enter("b", 1)
	for _, bad in { 0, 1, true, "public", "", {}, 0 / 0, "Public" } do
		assert(not p:setAccess("a", bad), tostring(bad))
	end
	assert(not p:setAccess("a", nil) and not p:setAccess("b", "Friends") and not p:setAccess("nobody", "Friends"))
end)
test("20 000 random actions keep the rules", function(p)
	local random = 5
	local function r(n)
		random = random * 16807 % 2147483647
		return random % n + 1
	end
	local people = { "a", "b", "c", "d", "e", "f", "g", "h", "i" }
	for _ = 1, 20000 do
		local who, what = people[r(9)], r(10)
		if what <= 4 then
			local chamber, friend = p.chambers[r(3)], r(2) == 1
			local access, inside = chamber.access, #chamber.members
			if p:enter(who, chamber.id, friend) then
				assert(inside == 0 or access == "Public" or access == "Friends" and friend)
			end
		elseif what == 5 then
			p:choose(who, r(6) - 1)
		elseif what == 6 then
			p:startNow(who)
		elseif what == 7 then
			p:leave(who, r(2) == 1)
		elseif what == 8 then
			p:fail(p.chambers[r(3)])
		elseif what == 9 then
			p:setAccess(who, ({ "Public", "Friends", "Private" })[r(3)])
		end
		time += 0.5
		p:step()
		local seen = 0
		for _, c in p.chambers do
			seen += #c.members
			assert(#c.members <= (c.size or 4))
			assert(#c.members > 0 or not c.size and not c.deadline and not c.leaving and c.access == "Public")
			assert(c.access ~= "Private" or c.leaving or c.size == #c.members)
			assert(#c.members == 0 or c.leaving or c.deadline)
			for _, m in c.members do
				assert(p.of[m] == c)
			end
		end
		for _ in p.of do
			seen -= 1
		end
		assert(seen == 0)
	end
	assert(#trips > 100)
end)
print(count .. " tests passed")
