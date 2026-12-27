--!strict
-- StarterPlayerScripts.WeaponsView.Hand: the shurikens or the cards of one player that wait for the next throw. There are as
-- many of them as were thrown the last time. The shurikens hang above the right shoulder and turn slowly, the cards are spread
-- like a fan in the left hand.
local RS = game:GetService("ReplicatedStorage")
local WeaponMotion = require(RS:WaitForChild("WeaponMotion")) :: any
local Art = require(script.Parent:WaitForChild("Art")) :: any
local Flying = require(script.Parent:WaitForChild("Flying")) :: any

local SCALE = 0.72 -- they are a little smaller than in the air
local EMPTY, FULL = 0.17, 0.43 -- the next ones appear in this part of the time between two throws

type Kind = { model: string, place: (i: number, count: number, clock: number) -> CFrame } -- place = from the middle of the player
local KINDS: { [string]: Kind } = {
	Shuriken = {
		model = "Shuriken",
		place = function(i, _, clock)
			return CFrame.new(1.2 + 2.1 * i, 4.6 - 0.35 * (i - 1) + math.sin(clock * 3 + i * 2) * 0.2, -0.3)
				* CFrame.Angles(0.8, 0, 0)
				* CFrame.Angles(0, -1.5 * clock - i, 0)
		end,
	},
	Cards = {
		model = "Card",
		place = function(i, count, clock)
			local a = i - (count + 1) / 2
			return CFrame.new(-2.4, -0.6 + math.sin(clock * 3) * 0.16, -0.8)
				* CFrame.Angles(-0.35, 0, 0.12 - a * 0.3)
				* CFrame.new(0, 2.2, 0.1 * a)
				* CFrame.Angles(0, math.pi, 0) -- its picture to the back, where the camera is
		end,
	},
}

local Hand = {}
Hand.__index = Hand

function Hand.new(folder: Instance, weapon: string)
	local self = setmetatable({
		folder = folder, kind = KINDS[weapon],
		models = {} :: { any },
		size = 1,
		at = Vector3.zero, frames = {} :: { CFrame }, -- where the player was and where they were drawn, from the middle of the player
		age = 1, cooldown = 1, -- since the last throw, and to the next one
	}, Hand)
	self:count(1)
	return self
end

export type Hand = typeof(Hand.new(nil :: any, ""))

function Hand.count(self: Hand, count: number)
	for i = #self.models + 1, count do
		local model = Art.model(self.kind.model)
		model.part.Parent = self.folder
		self.models[i] = model
		self.frames[i] = self.kind.place(i, count, 0)
	end
	for i = #self.models, count + 1, -1 do
		self.models[i].part:Destroy()
		self.models[i], self.frames[i] = nil, nil
	end
end

function Hand.attack(self: Hand, look: any)
	self:count(#look.thrown)
	local starts = {}
	for i, frame in self.frames do
		starts[i] = self.at + frame.Position
	end
	Flying.throw(look, starts)
	self.size, self.age, self.cooldown = look.size or 1, 0, look.cooldown
end

function Hand.update(self: Hand, dt: number, stand: any, _: any, move: (BasePart, CFrame) -> ())
	self.age += dt
	self.at = stand.at
	local scale = self.size * SCALE * math.max(0.02, WeaponMotion.part(self.age / self.cooldown, EMPTY, FULL))
	for i, model in self.models do
		local frame = stand.turn * self.kind.place(i, #self.models, stand.clock)
		self.frames[i] = frame
		move(model.part, Art.place(model, frame + stand.at, scale))
	end
end

-- a dead player has nothing to throw
function Hand.show(self: Hand, visible: boolean)
	for _, model in self.models do
		Art.show(model, visible)
	end
end

function Hand.destroy(self: Hand)
	self:count(0)
end

return Hand
