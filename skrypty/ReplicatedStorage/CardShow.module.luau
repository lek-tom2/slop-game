--!strict
-- ReplicatedStorage.CardShow: how the window with cards looks and moves. A hand of nine cards slides in and deals up to three of
-- them, they turn over from the worst to the best, and then the player takes one or uses a button: REMOVE (one card is torn up),
-- SKIP (a gust sweeps them all away) or SHUFFLE (they go back to the deck and new ones come).
-- StarterPlayerScripts.CardWindow opens it, moves it in time and passes on what the player and the server do.
-- Everything is worked out from the time alone (t, seconds since the window opened): a choice only writes down when it was made
-- and when the cards that come after it will move, and then draw() shows the moment t. The sounds (RS.CardSounds) were made for
-- these times.
-- Sizes are pixels of a 1280 x 720 screen: resize() scales the whole stage and says where the rows are.
local RS = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local Piksele = require(RS:WaitForChild("Piksele")) :: any
local CardArt = require(RS:WaitForChild("CardArt"))
local CardFx = require(RS:WaitForChild("CardFx"))
local CardOdds = require(RS:WaitForChild("CardOdds"))
local CardSounds = require(RS:WaitForChild("CardSounds"))

local seg, lerp, snap, stepped, noise = CardFx.seg, CardFx.lerp, CardFx.snap, CardFx.stepped, CardFx.noise
local smooth, slowDown, overshoot = CardFx.smooth, CardFx.slowDown, CardFx.overshoot
local rect, dot, burst = CardFx.rect, CardFx.dot, CardFx.burst

type Data = CardArt.Data
-- a button under the cards: uses left, gold for the next one and, when there are none left, for how many Robux he gets new ones
export type Tool = { left: number, price: number, buy: { robux: number, uses: number }? }
export type Tools = { [string]: Tool }
-- the chances behind ODDS; nil = nothing can be bought, so there is no such button
export type Odds = { CardOdds.Group }?

local CardShow = {}

-- set by CardWindow
CardShow.send = function(_what: number | string, _more: (number | string)?) end -- to the server
CardShow.gold = function(): number -- how much he has
	return 0
end
CardShow.showGold = function(_amount: number?, _color: Color3?) end -- on the bar at the top; nil = as usual
CardShow.purse = function(): Vector2? -- where the coin on that bar is, pixels of the screen
	return nil
end
CardShow.slot = function(_card: Data): (Vector2, number) -- the middle and the size of the place on the HUD where a card ends up
	return Vector2.new(43, 97), 58
end

local WHITE = Color3.new(1, 1, 1)
local NIGHT = Color3.fromRGB(6, 6, 18)
local GOLD, CREAM, RED, EDGE = CardArt.GOLD, CardArt.CREAM, CardArt.RED, CardArt.EDGE
local PALE = { Color3.fromRGB(226, 230, 255), EDGE }
local WIDTH, HEIGHT = CardArt.WIDTH, CardArt.HEIGHT
local BUTTON_HEIGHT = CardArt.BUTTON_HEIGHT

---------------------------------------------------------------- times (seconds) and places
local STEP_X = 224 -- from one card on the table to the next
local BUTTON_GAP = 10
local HAND = 9
local TAKEN = { { 5 }, { 4, 6 }, { 3, 5, 7 } } -- which cards of the hand are dealt when there is one, two or three to choose from
local RADIUS, FAN_STEP, HAND_SCALE = 430, 0.2, 0.88
local LOW = 158 -- the hand goes down by this much when it has nothing to do

local FAN = { 0.07, 0.24 } -- the hand opens
local THROW, FLIGHT = { 0.21, 0.27, 0.33 }, 0.2 -- the cards leave it
local FIRST_TURN = 0.44
-- by tier: how long a card trembles before it turns, how long it turns, when the next one begins, when the face stays in sight
local CHARGE, TURN, NEXT = { 0, 0, 0.16, 0.36 }, { 0.22, 0.22, 0.27, 0.36 }, { 0.09, 0.1, 0.13, 0.13 }
local FACE_AT = { 0.42, 0.42, 0.42, 0.6 }

local OVER = { pick = 0.92, skip = 0.56, remove = 1.12 } -- the window closes so long after the choice
-- The server hears about a choice when most of it has been seen, because then the game goes on
local TELL = { pick = 0.48, skip = 0.22, remove = 0.72, shuffle = 0 }
local LANDING = 0.62 -- the chosen card reaches the HUD
local STAMP, RIP, REST = 0.08, 0.2, 0.3 -- REMOVE: the cross, the tear, the other two cards go away
-- SHUFFLE: the deck is closed, its halves fall into each other, it is knocked even and the new cards are dealt
local CLOSED, MIX_FROM, MIX_TO, MIX_DROP, SQUARE, DEAL = 0.41, 0.45, 0.69, 0.1, 0.76, 0.72

local KINDS = { "remove", "skip", "shuffle", "odds" } -- the buttons, from left to right
-- ZIndex on the stage: who covers whom
local Z = {
	hand = 10,
	light = 30,
	dots = 34,
	button = 36,
	card = 40,
	torn = 60,
	front = 62,
	title = 70,
	picked = 80,
	gold = 84,
	hit = 90,
	odds = 95,
}

---------------------------------------------------------------- what is on the stage; made once, in build()
local root: GuiObject
local dim: Frame
local stage: Frame
local stageScale: UIScale
local faces: { CardArt.Card } = {} -- the three that can be dealt
local plain: { CardArt.Card } = {} -- six that never show their face
local lights: { CardFx.Light } = {}
local buttons: { [string]: CardArt.Button } = {} -- without ODDS
local oddsButton: CardArt.Plate
local oddsList: CardOdds.List
local cross: CardArt.Cross
local halves: { CardArt.Half }? = nil -- of the torn card
local letters: { TextLabel } = {}
local hint: TextLabel
local cost: TextLabel
local backDots: CardFx.Dots
local frontDots: CardFx.Dots
local backGhosts: CardFx.Ghosts
local frontGhosts: CardFx.Ghosts
local hits: { TextButton } = {} -- 1-3 = cards, 4-7 = KINDS

---------------------------------------------------------------- the window that is open now
type Choice = { kind: string, at: number, card: number, button: string } -- button = what he has used, kind = what is seen
local open = false
local calm = false -- less motion, from the settings of Roblox
local t = 0
local cards: { Data } = {}
local tiers: { number } = {}
local level = 0
local tools: Tools = {}
local odds: Odds = nil
local row: { [string]: number } = {} -- buttons that are on the screen: how far from the middle each of them is
local using = "" -- the button that he has just used; its new number of uses has not come from the server yet
local places: { CardArt.Card } = {} -- the hand, from left to right
local from = 0 -- when this deal began; math.huge = the deck waits for new cards from the server
local born = 0 -- when the buttons come up
local plan = {
	out = {} :: { number },
	charge = {} :: { number },
	flip = {} :: { number },
	face = {} :: { number },
	up = {} :: { number },
	order = {} :: { number },
	done = 0,
}
local choice: Choice? = nil
local answer: { cards: { Data }, tools: Tools, odds: Odds }? = nil -- new cards that came while the old ones were still on the way to the deck
local kicks: { CardFx.Kick } = {}
local sounds: { { name: string, at: number } } = {}
local message: { what: number | string, number: number?, at: number }? = nil -- to the server
local removing, removingAt = false, -9 -- he has clicked REMOVE and has to point at a card
local red = 0 -- how far that has begun, 0..1
local HINT = {
	new = "GONE FOR THIS RUN, BUT NO PICK THIS TIME",
	mixed = "OWNED CARDS ARE SKIPPED, NEW ONES ARE GONE",
	owned = "OWNED CARDS ARE ONLY SKIPPED",
}
local pointed = 0 -- what is under the mouse, like in hits
local raised: { number } = { 0, 0, 0 } -- how far a card has risen under the mouse, 0..1
local lit: { number } = { 0, 0, 0, 0 } -- the same for a button
local pressed: { number } = { 0, 0, 0, 0 } -- how long it stays down
local paid: { at: number, price: number, before: number }? = nil
local popped: { [string]: number } = {} -- when the number of uses changed
local refusal = { kind = "", at = -9, poor = false }
local target, targetSize = Vector2.zero, 58 -- of the chosen card, on the stage
local titleText = ""

local middle, titleY, titleSize, hintY, cardY, buttonY, handY, mixY = 640, 164, 40, 216, 396, 564, 660, 572
local scale = 1
local screen = { width = 1280, height = 720, bar = 58 }

---------------------------------------------------------------- small things
local function since(): number -- the choice
	return if choice then t - choice.at else -1
end
local function chose(kind: string): boolean
	return choice ~= nil and choice.kind == kind
end
-- every choice but SHUFFLE ends the window
local function leaving(): boolean
	return choice ~= nil and choice.kind ~= "shuffle"
end
-- he has taken this card before: REMOVE does not take it out of the run, it only skips the choice
local function owned(i: number): boolean
	return cards[i].level > 1
end
local function ready(): boolean
	return open and t >= plan.done - 0.12 and not leaving() and not oddsList.isOpen()
end
local function homeX(i: number): number
	return middle + (i - (#cards + 1) / 2) * STEP_X
end
-- 0, 1, 2 = left, middle, right
local function side(i: number): number
	return if #cards == 1 then 1 elseif #cards == 2 then (i - 1) * 2 else i - 1
end
local function sound(name: string, at: number)
	table.insert(sounds, { name = name, at = at - CardSounds.lead(name) })
end
local function kick(at: number, power: number, long: number)
	table.insert(kicks, { at = at, power = power, long = long })
end
local function onStage(point: Vector2): Vector2
	return point / scale
end
local function widthOf(kind: string): number -- of a button
	return if kind == "odds" then oddsButton.width else CardArt.BUTTON_WIDTH
end

---------------------------------------------------------------- a deal
-- who stands where in the hand
local function arrange()
	local count = #cards
	local rest = table.clone(plain)
	for i = count + 1, #faces do
		table.insert(rest, faces[i])
	end
	places = {}
	for n = 1, HAND do
		local i = table.find(TAKEN[count], n)
		places[n] = if i then faces[i] else table.remove(rest, 1) :: CardArt.Card
	end
end

local function dress(new: { Data })
	cards = new
	for i, data in cards do
		tiers[i] = CardArt.tier(data)
		CardArt.dress(faces[i], data, i)
		raised[i] = 0
	end
	arrange()
end

-- When every card leaves the hand, lands, trembles and turns over: the worst one first, the best one last
local function schedule()
	table.clear(plan.order)
	for i = 1, #cards do
		plan.order[i] = i
		plan.out[i] = from + THROW[i]
		sound("throw" .. side(i), plan.out[i])
		sound("land" .. side(i), plan.out[i] + FLIGHT)
		kick(plan.out[i] + FLIGHT, 3, 0.1)
	end
	table.sort(plan.order, function(a, b)
		return if tiers[a] == tiers[b] then a < b else tiers[a] < tiers[b]
	end)
	local at = from + FIRST_TURN
	plan.done = 0
	for n, i in plan.order do
		local tier = tiers[i]
		plan.charge[i] = math.max(at, plan.out[i] + FLIGHT + 0.02)
		plan.flip[i] = plan.charge[i] + CHARGE[tier]
		plan.face[i] = plan.flip[i] + TURN[tier] * FACE_AT[tier]
		plan.up[i] = plan.flip[i] + TURN[tier]
		plan.done = math.max(plan.done, plan.up[i])
		at = plan.flip[i] + NEXT[tier]
		if tier > 2 then
			sound("charge" .. tier, plan.face[i])
		end
		if tier == 4 then
			kick(plan.face[i], 9, 0.24)
		end
		sound("reveal" .. tier .. (n - 1), plan.face[i])
	end
	born = plan.done - 0.08
	sound("fan", from + FAN[1])
end

local layOut: () -> () -- see the end of this file
local function setTools(new: Tools, newOdds: Odds)
	local before = odds ~= nil
	tools, using = new, ""
	odds = if newOdds and #newOdds > 0 then newOdds else nil
	table.clear(row)
	local list, width = {}, -BUTTON_GAP
	for _, kind in KINDS do
		local tool = tools[kind]
		if tool and (tool.left > 0 or tool.buy) or kind == "odds" and odds then
			table.insert(list, kind)
			width += widthOf(kind) + BUTTON_GAP
		end
	end
	local x = -width / 2
	for _, kind in list do
		row[kind] = x + widthOf(kind) / 2
		x += widthOf(kind) + BUTTON_GAP
	end
	if before ~= (odds ~= nil) then
		layOut() -- a longer row needs a smaller scale on a narrow screen
	end
end

---------------------------------------------------------------- the hand
-- where the middle of its circle is, how far it is open (1 = a fan) and how wide the gaps after the dealt cards are
local function fan(): (number, number, number)
	local d, s = t - from, since()
	local low, spread, gap
	if chose("shuffle") and d < 0 then
		low = LOW * (1 - smooth(seg(s, 0, 0.17)))
		gap = smooth(seg(s, 0.02, 0.16))
		spread = 1 - smooth(seg(s, 0.33, CLOSED))
	else
		low = LOW * smooth(seg(d, 0.38, 0.6))
		if from > 0 then
			low += (mixY - handY) * (1 - smooth(seg(d, 0.05, 0.17))) -- it comes from the shuffled deck
		else
			low += 260 * (1 - overshoot(seg(d, 0, 0.13), 1.5))
		end
		spread = overshoot(seg(d, FAN[1], FAN[2]), 1.5)
		gap = 1 - smooth(seg(d, 0.36, 0.56))
	end
	if chose("pick") or chose("remove") then -- it takes back the cards that nobody wanted
		local p = if chose("pick") then s else s - REST
		spread *= 1 - smooth(seg(p, 0.36, 0.5))
		low += 170 * seg(p, 0.46, 0.62) ^ 2 - 34 * math.sin(seg(p, 0.05, 0.46) * math.pi)
	elseif chose("skip") then
		spread *= 1 - smooth(seg(s, 0.06, 0.2))
		low += 170 * seg(s, 0.16, 0.34) ^ 2
	end
	return handY + RADIUS + low, spread, gap
end

-- place n of the hand: x, y and angle; more = pulled out by so many pixels
local function inHand(n: number, more: number): (number, number, number)
	local y, spread, gap = fan()
	local taken = TAKEN[#cards]
	local angle = (n - (HAND + 1) / 2) * FAN_STEP
	if not table.find(taken, n) then
		local left, place = HAND - #taken, n -- the others close the gaps
		for _, other in taken do
			if other < n then
				place -= 1
			end
		end
		angle = lerp((place - (left + 1) / 2) * FAN_STEP * 6 / (left - 1), angle, gap)
	end
	angle *= spread
	if not calm then
		angle += 0.012 * math.sin(t * 2.2 + n * 0.7) * (1 - gap)
	end
	return middle + math.sin(angle) * (RADIUS + more), y - math.cos(angle) * (RADIUS + more), angle
end

-- is dealt card i out of the hand now
local function isOut(i: number): boolean
	if chose("shuffle") and t < from then
		return since() < 0.25 + i * 0.03
	end
	return t >= plan.out[i]
end

-- half of the shuffled deck: side = -1 or 1
local function halfDeck(s: number, way: number): (number, number, number)
	local k, gone = smooth(seg(s, CLOSED, 0.48)), seg(s, MIX_TO, MIX_TO + 0.05) ^ 2
	return middle + way * 168 * k * (1 - gone * 0.28), lerp(handY, mixY + 26, k), way * 0.3 * k * (1 - gone * 0.6)
end

-- the two halves of the deck fall into each other card by card, then it is knocked even and waits for the deal
local function drawShuffle(s: number)
	local function leaves(n: number): number
		return lerp(MIX_FROM, MIX_TO, n / 9)
	end
	local used = 0
	local function put(pose: CardArt.Pose)
		if used < HAND then
			used += 1
			CardArt.pose(places[used], pose)
		end
	end
	if s < MIX_TO + 0.05 then
		local left = math.ceil(5 * (1 - seg(s, MIX_FROM, MIX_TO)))
		if left > 0 then
			for _, way in { -1, 1 } do
				local x, y, angle = halfDeck(s, way)
				put({ x = x, y = y, z = Z.hand, angle = angle, scale = HAND_SCALE, under = left - 1 })
			end
		end
	end
	local down = 0
	for n = 0, 9 do
		if s >= leaves(n) + MIX_DROP then
			down += 1
		end
	end
	if down > 0 then
		local hit = s - SQUARE
		local flat = if hit < -0.05 then 0 elseif hit < 0 then 0.16 * seg(hit, -0.05, 0) else 0.2 * math.exp(-16 * hit) * math.cos(hit * 42)
		local jump = if hit < 0 then 26 * seg(s, MIX_TO, SQUARE - 0.03) * (1 - seg(hit, -0.03, 0)) else 0
		put({
			x = middle,
			y = mixY - jump,
			z = Z.hand + 1,
			scale = HAND_SCALE,
			wide = 1 + flat * 0.7,
			tall = 1 - flat,
			under = math.ceil(down * 0.8) - 1,
		})
	end
	for n = 0, 9 do
		local k = seg(s, leaves(n), leaves(n) + MIX_DROP)
		if k > 0 and k < 1 then
			local way = if n % 2 == 1 then 1 else -1
			local x, y, angle = halfDeck(s, way)
			local arc = math.sin(k * math.pi)
			put({
				x = lerp(x - way * 34, middle, smooth(k)),
				y = lerp(y - 20, mixY - down, k * k) - arc * 76,
				z = Z.hand + 2 + n,
				angle = angle * (1 - k) - way * 0.62 * arc,
				scale = HAND_SCALE,
				tall = 1 - 0.34 * arc,
				under = 1,
			})
		end
	end
	for n = used + 1, HAND do
		CardArt.pose(places[n], nil)
	end
end

local function drawHand()
	local s = since()
	if chose("shuffle") then
		for _, way in { -1, 1 } do -- pixels fly out when the deck is knocked even
			burst(backDots, s - SQUARE, {
				count = 14,
				x = middle + way * 90,
				y = mixY + 118,
				height = 14,
				from = if way > 0 then -0.5 else math.pi - 0.1,
				to = if way > 0 then 0.1 else math.pi + 0.5,
				slow = 160,
				fast = 620,
				drag = 7,
				life = 0.32,
				small = 4,
				big = 12,
				colors = PALE,
				seed = 44 + way,
			})
		end
		if s >= CLOSED and t < from + FAN[1] then
			drawShuffle(s)
			return
		end
	end
	for n, card in places do
		local i = table.find(TAKEN[#cards], n)
		if not (i and isOut(i)) then
			local pull = if i and t >= from then 34 * slowDown(seg(t, plan.out[i] - 0.06, plan.out[i])) else 0
			local x, y, angle = inHand(n, pull)
			CardArt.pose(card, {
				x = x,
				y = y,
				z = Z.hand + n,
				angle = angle,
				scale = HAND_SCALE,
				cover = if n % 2 == 1 then 0.18 else 0.06,
				coverColor = NIGHT,
			})
		end
	end
end

---------------------------------------------------------------- cards on the table
-- trembling before the turn: how far it has begun and how far the card is thrown
local function chargeOf(i: number): (number, number, number)
	local tier = tiers[i]
	local k = if tier > 2 then seg(t, plan.charge[i], plan.flip[i]) else 0
	if k <= 0 or t > plan.flip[i] + 0.06 then
		return 0, 0, 0
	end
	local step, power = math.floor(t * 45), (if tier == 4 then 5 else 3) * k
	return k,
		snap((noise(step, i, 3) - 0.5) * 2 * power),
		snap(-(if tier == 4 then 22 else 12) * slowDown(k) + (noise(step, i, 4) - 0.5) * power)
end

-- the turn: 0..1, angle, size, height
local function turnOf(i: number): (number, number, number, number)
	local tier = tiers[i]
	local k = seg(t, plan.flip[i], plan.flip[i] + TURN[tier])
	local hop = math.sin(k * math.pi)
	-- a legendary one makes a whole turn more
	local angle = if tier == 4 then 3 * math.pi * (1 - k) ^ 2 else math.pi * (1 - overshoot(k, 1.1))
	local size = 1 + ({ 0.14, 0.15, 0.2, 0.28 })[tier] * hop + (if tier > 2 then 0.03 * chargeOf(i) * (1 - k) else 0)
	return k, angle, size, ({ 14, 16, 22, 30 })[tier] * hop
end

-- the light behind a card, by its tier; fade = 1..0 after a choice
local function drawLight(i: number, fade: number)
	local light, tier, color = lights[i], tiers[i], CardArt.color(cards[i])
	light.root.Visible = tier > 1 and fade > 0 and t >= plan.charge[i]
	if not light.root.Visible then
		return
	end
	light.root.ZIndex = Z.light
	local best = tier == 4
	local gold = if best then Color3.fromRGB(255, 200, 70) else color
	local age = t - plan.face[i]
	local charge, cx, cy = chargeOf(i)
	local _, angle, size, jump = turnOf(i)
	local x, y = homeX(i), cardY - 16 * slowDown(raised[i]) - jump
	local w, h = WIDTH * size * math.max(0.04, math.abs(math.cos(angle))), HEIGHT * size
	if age < 0 then -- it leaks out while the card trembles
		local k = if tier > 2 then seg(t, plan.charge[i], plan.flip[i]) else 0
		CardFx.shine(light, x + cx, y + cy, 9, t * 1.4, 150 + 170 * k, gold, if best then 0.42 * k * fade else 0)
		CardFx.glow(light, w, h, k * (if best then 1.3 else 0.9) * fade, gold)
		for n = 1, if k <= 0 then 0 elseif best then 26 else 12 do -- and sparks are pulled into it
			local at = noise(n, i, 5) * 0.7
			local own = seg(charge, at, at + 0.3)
			if own > 0 and own < 1 then
				local way, far = noise(n, i, 6) * 2 * math.pi, lerp(300, 90, own * own)
				dot(
					backDots,
					x + math.cos(way) * far,
					y + math.sin(way) * far * 1.15,
					4 + 4 * (n % 2),
					if n % 3 == 0 then WHITE else color,
					0.9 * fade
				)
			end
		end
		return
	end
	local pop = 1 - seg(age, 0.12, ({ 0.3, 0.42, 0.55, 0.75 })[tier])
	local turned = if calm then 0 else age * ({ 0, 0, 0.25, 0.5 })[tier]
	local reach = ({ 0, 250, 310, 400 })[tier] * (0.55 + 0.45 * slowDown(seg(age, 0, 0.16), 3))
	CardFx.shine(
		light,
		x,
		y,
		({ 0, 3, 5, 9 })[tier],
		turned - math.pi / 2,
		reach,
		if best then Color3.fromRGB(255, 196, 60) else color,
		(0.75 * pop + ({ 0, 0, 0.1, 0.3 })[tier] * (1 - pop)) * fade
	)
	CardFx.glow(
		light,
		w,
		h,
		if tier > 2 then ((if best then 0.62 else 0.4) + 0.12 * math.sin(t * 5 + i)) * fade else 0,
		if best then Color3.fromRGB(255, 190, 50) else color
	)
	for n = 1, if tier < 3 then 0 elseif best then 12 else 6 do -- sparks keep rising from the best ones
		local life = age * (0.8 + 0.4 * noise(n, i, 8)) + noise(n, i, 9) * 1.1
		local lap, k = life // 1.1, life % 1.1 / 1.1
		dot(
			backDots,
			x + (noise(n, lap, 10 + i) - 0.5) * 230,
			y + 140 - k * 330,
			if k < 0.5 then 6 else 4,
			if n % 3 == 0 then Color3.fromRGB(255, 246, 200) else color,
			stepped(math.sin(k * math.pi), 4) * 0.8 * fade
		)
	end
end

-- pixels and a ring fly out when the face appears
local function drawReveal(i: number)
	local tier, color, age = tiers[i], CardArt.color(cards[i]), t - plan.face[i]
	local x, y = homeX(i), cardY
	burst(frontDots, age, {
		count = ({ 20, 28, 38, 50 })[tier],
		x = x,
		y = y,
		width = 150,
		height = 260,
		slow = 140,
		fast = 430 + 130 * tier,
		drag = 5.5,
		life = 0.35 + 0.1 * tier,
		small = 4,
		big = 12,
		colors = { color, color:Lerp(WHITE, 0.5), WHITE },
		seed = 20 + i,
	})
	if tier > 2 and age >= 0 and age < 0.32 then
		local k = age / 0.32
		local far, count = slowDown(k, 3) * (if tier == 4 then 420 else 280), if tier == 4 then 36 else 24
		for n = 1, count do
			local way = n / count * 2 * math.pi
			dot(
				frontDots,
				x + math.cos(way) * far,
				y + math.sin(way) * far * 0.86,
				snap(lerp(12, 4, k)),
				if n % 3 == 0 then WHITE else color,
				stepped(1 - k, 4)
			)
		end
	end
	if tier == 4 then
		burst(frontDots, age - 0.03, {
			count = 28,
			x = x,
			y = y - 60,
			width = 180,
			height = 120,
			from = -math.pi * 0.92,
			to = -math.pi * 0.08,
			slow = 260,
			fast = 780,
			gravity = 1300,
			life = 1,
			small = 4,
			big = 12,
			colors = { GOLD, Color3.fromRGB(255, 170, 0), Color3.fromRGB(255, 246, 200) },
			seed = 90 + i,
		})
	end
end

-- how high a card lies above the others: the better, the higher, and the one under the mouse on top
local function zOf(i: number): number
	return Z.card + (if pointed == i then 9 else table.find(plan.order, i) or 0)
end

-- it slides out of the hand and flies to its place
local function flyIn(i: number, k: number)
	local x0, y0, angle0 = inHand(TAKEN[#cards][i], 34)
	local function at(u: number): (number, number, number, number)
		return lerp(x0, homeX(i), u), lerp(y0, cardY, u), angle0 * (1 - u) * (1 + u), lerp(HAND_SCALE, 1, u)
	end
	for n = 2, 1, -1 do
		if k > n * 0.1 then
			local x, y, angle, size = at(overshoot(k - n * 0.1, 0.9))
			CardFx.ghost(backGhosts, x, y, size, angle, EDGE, 0.16 / n)
		end
	end
	local x, y, angle, size = at(overshoot(k, 0.9))
	CardArt.pose(faces[i], { x = x, y = y, z = zOf(i), angle = angle, scale = size, lift = 26 * math.sin(k * math.pi) })
end

-- it waits for the player: it bobs and rises under the mouse, and while a card to remove is being chosen, the ones that he does not
-- have yet shiver
local function drawWaiting(i: number)
	local danger = if owned(i) then 0 else red
	local age, h = t - plan.up[i], slowDown(raised[i])
	local bob = if calm then 0 else snap(math.sin(t * 2.6 + i * 1.1) * 3 * seg(age, 0, 0.5) * (1 - danger), 1)
	local y = cardY + bob - 16 * h * (1 - danger * 0.6)
	local aside = i - (#cards + 1) / 2
	local angle = h * (if aside == 0 then -0.6 else aside) * 0.035 * (1 - danger)
	if not calm then
		angle += danger * math.sin(t * (24 + 14 * h) + i * 2) * (0.011 + 0.012 * h)
	end
	CardArt.mark(faces[i], h > 0.4, danger > 0.5)
	CardArt.pose(
		faces[i],
		{ x = homeX(i), y = y, z = zOf(i), turn = 0, angle = angle, lift = 20 * h, cover = stepped(1 - seg(age, 0, 0.1), 3) * 0.4 }
	)
	if h == 0 and danger == 0 and not calm then
		CardArt.glint(faces[i], (t - plan.done - 0.09 - i * 0.16) % 3.2 / 0.5)
	end
	if danger > 0 and h > 0 then
		cross.root.ZIndex = Z.card + 10
		cross.root.Position = UDim2.fromOffset(homeX(i), y)
		cross.root.Rotation = math.deg(angle)
		cross.scale.Scale = 0.8 + 0.2 * h
		CardArt.fadeCross(cross, 0.8 * h * danger)
	end
end

local function drawOnTable(i: number)
	local landed = plan.out[i] + FLIGHT
	if t < landed then
		flyIn(i, seg(t, plan.out[i], landed))
	elseif t < plan.charge[i] then
		CardArt.pose(faces[i], { x = homeX(i), y = cardY, z = zOf(i), scale = 1 + 0.05 * (1 - seg(t, landed, landed + 0.1)) })
	elseif t < plan.up[i] then
		local k, angle, size, jump = turnOf(i)
		local charge, cx, cy = chargeOf(i)
		CardArt.pose(faces[i], {
			x = homeX(i) + cx * (1 - k),
			y = cardY + cy * (1 - k) - jump,
			z = zOf(i),
			scale = size,
			turn = angle,
			backs = angle > math.pi,
			lift = 22 * math.sin(k * math.pi) - cy * 0.6,
			cover = if k > 0.3 and k < 0.7 then 0.4 elseif k <= 0 then 0.3 * charge * (if tiers[i] == 4 then 1 else 0.6) else 0,
		})
	else
		drawWaiting(i)
	end
end

---------------------------------------------------------------- after a choice
-- a card that nobody took turns its back and slides into the hand
local function putAway(i: number, s: number)
	local x, y = homeX(i), cardY
	local late = if choice and i > choice.card then 0.05 else 0
	local k, go = seg(s, 0, 0.14), seg(s, 0.12 + late, 0.34 + late) ^ 2
	if go >= 1 then
		CardArt.pose(faces[i], nil)
	elseif k < 1 then
		CardArt.pose(faces[i], { x = x, y = y, z = zOf(i), turn = smooth(k) * math.pi })
	else
		local hx, hy = inHand(TAKEN[#cards][i], 0)
		CardArt.pose(faces[i], {
			x = lerp(x, hx, go),
			y = lerp(y, hy + 20, go) - math.sin(go * math.pi) * 20,
			z = zOf(i),
			scale = lerp(1, 0.96, go),
			angle = (if x > middle then 1 elseif x < middle then -1 else 0.3) * go * math.pi,
		})
	end
end

-- before a shuffle: they turn over one after another and slide back to their places in the hand
local function collect(i: number, s: number)
	local late = (i - 1) * 0.03
	local k, go = seg(s, late, late + 0.13), seg(s, 0.12 + late, 0.28 + late) ^ 2
	local hop = math.sin(k * math.pi)
	if k < 1 then
		CardArt.pose(
			faces[i],
			{ x = homeX(i), y = cardY - 14 * hop, z = zOf(i), turn = smooth(k) * math.pi, scale = 1 + 0.06 * hop, lift = 20 * hop }
		)
	else
		local x, y, angle = inHand(TAKEN[#cards][i], 0)
		CardArt.pose(
			faces[i],
			{ x = lerp(homeX(i), x, go), y = lerp(cardY, y, go), z = zOf(i), angle = angle * go, scale = lerp(1, HAND_SCALE, go) }
		)
	end
end

-- a gust sweeps them off the table to the right
local function sweep(i: number, s: number)
	local late = (#cards - i) * 0.045
	local function at(moment: number): (number, number, number, number)
		local k = seg(moment, 0.05 + late, 0.31 + late)
		local x = homeX(i) - 18 * math.sin(seg(moment, 0, 0.08 + late) * math.pi) + (2 * middle + 260 - homeX(i)) * k ^ 1.9
		return k, x, cardY - 40 * k * k, 0.42 * k * k - 0.03 * math.sin(seg(moment, 0, 0.08) * math.pi)
	end
	local k, x, y, angle = at(s)
	if k >= 1 then
		CardArt.pose(faces[i], nil)
		return
	end
	for n = 3, 1, -1 do
		local before, gx, gy, turned = at(s - n * 0.018)
		if before > 0.02 then
			CardFx.ghost(backGhosts, gx, gy, 1, turned, CardArt.color(cards[i]), 0.2 / n)
		end
	end
	CardArt.pose(faces[i], { x = x, y = y, z = zOf(i), turn = 0, angle = angle, lift = 26 * k })
end
local function drawGust(s: number)
	for n = 1, 26 do
		local at = 0.03 + noise(n, 1, 9) * 0.2
		local k = seg(s, at, at + 0.2)
		if k > 0 and k < 1 then
			rect(
				backDots,
				snap(lerp(-220, 2 * middle + 40, k)),
				snap(cardY - 166 + noise(n, 2, 9) * 340, 4),
				lerp(60, 230, noise(n, 3, 9)),
				if n % 3 == 0 then 8 else 4,
				if n % 4 == 0 then Color3.fromRGB(170, 190, 255) else WHITE,
				0.5 * math.sin(k * math.pi)
			)
		end
	end
end

-- the chosen card rises, spins and flies to its place on the HUD
local function drawPicked(i: number, s: number)
	local card, tier, color = faces[i], tiers[i], CardArt.color(cards[i])
	local x0, y0 = homeX(i), cardY
	local lift, go = overshoot(seg(s, 0, 0.16), 1.4), seg(s, 0.36, LANDING) ^ 2
	local small = targetSize / WIDTH -- as wide as the slot
	local light = lights[i]
	light.root.Visible = s < 0.44
	if s < 0.44 then
		light.root.ZIndex = Z.picked - 1
		CardFx.shine(
			light,
			x0,
			y0 - 26 * lift,
			({ 4, 5, 7, 9 })[tier],
			s * 1.6 - math.pi / 2,
			({ 230, 270, 320, 400 })[tier] * slowDown(seg(s, 0, 0.14), 3),
			color,
			0.6 * (1 - seg(s, 0.3, 0.44))
		)
		CardFx.glow(light, 0, 0, 0, color)
	end
	if s >= LANDING then
		CardArt.pose(card, nil)
	elseif go == 0 then
		local turn = smooth(seg(s, 0.06, 0.4)) * 2 * math.pi
		CardArt.pose(card, {
			x = x0,
			y = y0 - 26 * lift,
			z = Z.picked,
			turn = turn,
			scale = 1 + 0.12 * lift,
			lift = 26 * lift,
			cover = if s < 0.05 then 0.6 else 0,
		})
	else
		local function at(u: number): (number, number)
			return lerp(x0, target.X, u), lerp(y0 - 26 * lift, target.Y, u) - math.sin(u * math.pi) * 60
		end
		for n = 3, 1, -1 do
			local u = math.max(seg(s, 0.36, LANDING) - n * 0.06, 0) ^ 2
			local x, y = at(u)
			CardFx.ghost(frontGhosts, x, y, lerp(1.1, small, u), -u * 0.5, color, 0.16)
		end
		local x, y = at(go)
		CardArt.pose(card, { x = x, y = y, z = Z.picked, turn = 0, angle = -go * 0.5, scale = lerp(1 + 0.12 * lift, small, go) })
	end
	local colors = { color, WHITE, color:Lerp(WHITE, 0.5) }
	burst(frontDots, s - 0.02, {
		count = 20 + 8 * tier,
		x = x0,
		y = y0,
		width = 170,
		height = 260,
		slow = 160,
		fast = 560,
		drag = 5,
		life = 0.42,
		small = 4,
		big = 10,
		colors = colors,
		seed = 70,
	})
	burst(frontDots, s - LANDING, {
		count = 12 + 6 * tier,
		x = target.X,
		y = target.Y,
		slow = 80,
		fast = 360,
		drag = 5,
		life = 0.34,
		small = 4,
		big = 8,
		colors = colors,
		seed = 78,
	})
	local flash = (s - LANDING) / 0.22
	if flash >= 0 and flash < 0.5 then
		local size = targetSize + 8
		rect(frontDots, target.X - size / 2, target.Y - size / 2, size, size, WHITE, stepped(1 - flash * 2, 3) * 0.7)
	end
end

-- REMOVE: a cross is stamped on the card, it tears in two and falls apart into pixels, from the top down
local BIT = 18
local ROWS, COLUMNS = math.ceil(HEIGHT / BIT), math.ceil(WIDTH / BIT)
local function drawRemoved(i: number, s: number)
	local card, data = faces[i], cards[i]
	local x0, y0 = homeX(i), cardY
	if s < RIP then
		local hit = s - STAMP
		local flat = if hit > 0 then 0.09 * math.exp(-22 * hit) * math.cos(hit * 46) else 0
		local x = x0 + (if hit > 0 then snap((noise(math.floor(s * 45), i, 3) - 0.5) * 9) else 0)
		CardArt.pose(card, {
			x = x,
			y = y0 + 80 * flat,
			z = Z.card + 9,
			turn = 0,
			wide = 1 + flat,
			tall = 1 - flat,
			lift = 12,
			cover = if hit > 0 and hit < 0.035 then 0.55 else 0,
		})
		local k = seg(s, 0, STAMP) ^ 2
		cross.root.ZIndex = Z.card + 10
		cross.root.Position = UDim2.fromOffset(x, y0 + 80 * flat)
		cross.root.Rotation = math.deg(0.35 * (1 - k))
		cross.scale.Scale = lerp(2.7, 1, k)
		CardArt.fadeCross(cross, 0.35 + 0.65 * k)
		local torn = CardArt.TEETH * seg(s, 0.12, RIP) -- the tear runs down
		for row = 0, math.ceil(torn) - 1 do
			rect(
				frontDots,
				x + CardArt.tearAt(row) - 5,
				y0 - HEIGHT / 2 + row * 10,
				10,
				10,
				if row > torn - 4 then WHITE else Color3.fromRGB(255, 226, 190),
				1
			)
		end
	else
		CardArt.pose(card, nil)
		local age = s - RIP
		local function at(way: number, moment: number): (number, number, number) -- of one half
			local fall, apart = math.max(0, moment - 0.05) / 0.5, slowDown(seg(moment, 0, 0.13), 3)
			return x0 + way * (20 * apart + 84 * fall * fall), y0 + 230 * fall * fall, way * (0.09 * apart + 0.42 * fall * fall)
		end
		if halves then
			for n, half in halves do
				local x, y, angle = at(if n == 1 then -1 else 1, age)
				local gone = seg(age, 0.19, 0.41)
				half.root.Visible = gone < 1
				half.root.Position = UDim2.fromOffset(x, y)
				half.root.Rotation = math.deg(angle)
				CardArt.wipe(half, gone)
			end
		end
		for row = 0, ROWS - 1 do
			for column = 0, COLUMNS - 1 do
				local n = row * COLUMNS + column
				local start = 0.15 + 0.3 * (row / ROWS * 0.72 + noise(n, i, 40) * 0.28)
				local own, life = age - start, 0.22 + 0.24 * noise(n, i, 50)
				if own >= 0 and own <= life then -- up and away, then down
					local bx, by = column * BIT + BIT / 2, row * BIT + BIT / 2
					local way = if bx < WIDTH / 2 + CardArt.tearAt(by // 10) then -1 else 1
					local x, y, angle = at(way, start)
					local ux, uy, k = bx - WIDTH / 2, by - HEIGHT / 2, own / life
					x += ux * math.cos(angle) - uy * math.sin(angle) + (way * lerp(30, 230, noise(n, i, 51)) + (noise(n, i, 52) - 0.5) * 160) * own
					y += ux * math.sin(angle) + uy * math.cos(angle) - lerp(60, 420, noise(n, i, 53)) * own + 900 * own * own
					dot(
						frontDots,
						x,
						y,
						if k < 0.35 then BIT - 2 elseif k < 0.7 then 12 else 6,
						CardArt.colorAt(data, bx, by, noise(n, i, 54)),
						1
					)
				end
			end
		end
	end
	burst(frontDots, s - STAMP, {
		count = 34,
		x = x0,
		y = y0,
		width = 150,
		height = 170,
		slow = 180,
		fast = 720,
		drag = 5.5,
		life = 0.4,
		small = 4,
		big = 12,
		colors = { Color3.fromRGB(255, 74, 74), Color3.fromRGB(214, 40, 58), WHITE },
		seed = 31,
	})
end

---------------------------------------------------------------- the buttons
-- how far a button has come up: 0 = away, 1 = in its place
local function risen(kind: string, k: number): number
	if not row[kind] then
		return 0
	end
	local s = since()
	local bye = if choice then 1 - seg(s, 0.05 + k * 0.02, 0.17 + k * 0.02) ^ 2 else 1
	if t < born then
		return if choice then bye else 0
	end
	return overshoot(seg(t, born + (k - 1) * 0.05, born + 0.12 + k * 0.05), 1.5) * (if leaving() then bye else 1)
end
local function drawButtons()
	for k, kind in KINDS do
		local up = risen(kind, k)
		local plate = if kind == "odds" then oddsButton else buttons[kind]
		plate.root.Visible = up > 0
		if up > 0 then
			local h = slowDown(lit[k])
			local no = if refusal.kind == kind then t - refusal.at else 9
			local jolt = if no < 0.32 then snap(math.sin(no * 62) * 9 * (1 - no / 0.32)) else 0
			plate.root.Position = UDim2.fromOffset(middle + row[kind] + jolt, buttonY + (1 - up) * 150 - 3 * h)
			if kind == "odds" then
				CardArt.dressOddsButton(oddsButton, h, pressed[k] > 0)
				continue
			end
			local tool = tools[kind]
			local cancel = kind == "remove" and red > 0.5 and not leaving()
			CardArt.dressButton(buttons[kind], {
				cancel = cancel,
				price = tool.price,
				left = if using == kind then tool.left - 1 else tool.left,
				buy = tool.buy,
				poor = not cancel and using ~= kind and tool.left > 0 and tool.price > CardShow.gold(),
				hover = h,
				pressed = pressed[k] > 0,
				pop = t - (popped[kind] or -9) < 0.22,
				pulse = math.floor(t * 5) % 2 == 1,
			})
		end
	end
end

---------------------------------------------------------------- the title and the gold
local function fadeText(label: TextLabel, alpha: number)
	label.Visible = alpha > 0
	if alpha > 0 then
		label.TextTransparency = 1 - alpha;
		(label:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = 1 - alpha
	end
end

local function drawTitle()
	local text = if removing then "REMOVE WHICH CARD?" else `LEVEL {level}! PICK A CARD`
	local size = titleSize
	while #text * size > 2 * middle - 16 and size > 16 do
		size -= 8
	end
	if text ~= titleText then
		titleText = text
		for n, letter in letters do
			letter.Text = string.sub(text, n, n)
			letter.Visible = false
		end
	end
	local s, color = since(), if removing then RED else GOLD
	local ended, swept = chose("pick") or chose("remove"), chose("skip")
	for n = 1, #text do
		local letter = letters[n]
		local start = if removingAt > 0 then removingAt + (n - 1) * 0.007 else 0.34 + (n - 1) * 0.017
		local k = seg(t, start, start + (if removingAt > 0 then 0.1 else 0.16))
		local x, y, angle, big = middle + (n - (#text + 1) / 2) * size, titleY + size * 0.44, 0, 1
		if k < 1 then -- the letters pop in one after another, in the few sizes in which this font is sharp
			big = if k <= 0 then 0 elseif k < 0.12 then 0.4 elseif k < 0.25 then 0.8 elseif k < 0.35 then 1 elseif k < 0.85 then 1.2 else 1
		elseif ended then
			local q = seg(s, 0.014 + n * 0.006, 0.114 + n * 0.006)
			big = if q < 0.25 then 1 elseif q < 0.5 then 0.8 elseif q < 1 then 0.4 else 0
		elseif swept then
			local late = (1 - x / (2 * middle)) * 0.12
			local q = seg(s, 0.04 + late, 0.24 + late)
			x += 1500 * q ^ 2.2
			y -= 30 * q
			angle = q * 0.5
			big = if q < 1 then 1 else 0
		elseif not calm then
			y += snap(math.sin(t * 5 - n * 0.45) * 2.4)
		end
		letter.Visible = big > 0
		if big > 0 then
			CardArt.seat(letter, math.max(8, snap(size * big, 8)), x - 30, y - 30, 60, 60)
			letter.Rotation = math.deg(angle)
			letter.TextColor3 = if k > 0 and k < 0.6 then WHITE else color
		end
	end
	local alpha = red * (if chose("remove") then 1 - seg(s, 0, 0.1) else 1)
	CardArt.seat(hint, 16, middle - 350, hintY - 5, 700, 24)
	fadeText(hint, alpha)
end

-- what he has just paid: coins and the price fall from the bar at the top; with too little gold the number flashes red
local function drawGold()
	local age = if paid then t - paid.at else 9
	local no = if refusal.poor then t - refusal.at else 9
	if paid and paid.price > 0 and (age < 0.4 or CardShow.gold() == paid.before) then -- until the server has taken it
		CardShow.showGold(math.round(lerp(paid.before, paid.before - paid.price, seg(age, 0.03, 0.36))), if age < 0.36 then CREAM else nil)
	else
		CardShow.showGold(nil, if no < 0.5 and math.floor(no * 12) % 2 == 0 then RED else nil)
	end
	local purse = CardShow.purse()
	if not (paid and purse and paid.price > 0 and age < 0.8) then
		cost.Visible = false
		return
	end
	local at = onStage(purse)
	cost.Text = "-" .. paid.price
	CardArt.seat(cost, 24, at.X + 14, at.Y + 30 + 26 * slowDown(seg(age, 0, 0.5)), 200, 24)
	fadeText(cost, 1 - seg(age, 0.5, 0.8))
	for n = 1, 7 do
		local own = age - n * 0.025
		if own > 0 and own < 0.5 then
			local x = at.X + (noise(n, 1, 6) - 0.5) * 20 + (noise(n, 2, 6) - 0.5) * 240 * own
			local y = at.Y + 6 - 190 * noise(n, 3, 6) * own + 900 * own * own
			dot(
				frontDots,
				x,
				y,
				if own < 0.3 then 8 else 6,
				if n % 3 == 0 then Color3.fromRGB(255, 240, 150) else Color3.fromRGB(255, 205, 50),
				1 - seg(own, 0.35, 0.5)
			)
		end
	end
end

---------------------------------------------------------------- one frame
local function placeHits()
	local on = ready() and t >= born
	for i = 1, 3 do
		hits[i].Visible = on and i <= #cards
		hits[i].Position = UDim2.fromOffset(homeX(i), cardY)
	end
	for k, kind in KINDS do
		hits[3 + k].Visible = on and row[kind] ~= nil
		hits[3 + k].Position = UDim2.fromOffset(middle + (row[kind] or 0), buttonY + BUTTON_HEIGHT / 2)
	end
end

local function draw()
	local s = since()
	local kind = if choice then choice.kind else ""
	local x, y = 0, 0
	if not calm then
		x, y = CardFx.shake(t, kicks)
	end
	stage.Position = UDim2.fromOffset(x * scale, y * scale)
	local dark = if kind == "pick"
		then 1 - seg(s, 0.5, 0.72)
		elseif kind == "remove" then 1 - seg(s, REST + 0.44, REST + 0.66)
		elseif kind == "skip" then 1 - seg(s, 0.24, 0.46)
		else seg(t, 0, 0.12)
	dim.BackgroundTransparency = 1 - stepped(dark, 6) * 0.6

	cross.root.Visible = false
	drawHand()
	local fade = if choice and s >= 0 and t < from then 1 - s / 0.12 elseif leaving() then 1 - s / 0.12 else 1
	for i = 1, 3 do
		if i > #cards or t < plan.out[i] and not chose("shuffle") then
			lights[i].root.Visible = false
		else
			drawLight(i, math.max(fade, 0))
		end
	end
	for i in cards do
		if kind == "pick" or kind == "remove" then
			if choice and i ~= choice.card then
				local wait = if kind == "remove" then REST else 0
				if s < wait then
					drawWaiting(i)
				else
					putAway(i, s - wait)
				end
			elseif kind == "pick" then
				drawPicked(i, s)
			else
				drawRemoved(i, s)
			end
		elseif kind == "skip" then
			sweep(i, s)
		elseif isOut(i) then
			if kind == "shuffle" and t < from then
				collect(i, s)
			else
				drawOnTable(i)
				drawReveal(i)
			end
		end
	end
	if kind == "skip" then
		drawGust(s)
	end
	drawButtons()
	drawTitle()
	drawGold()
	placeHits()
	CardFx.flush(backDots)
	CardFx.flush(frontDots)
	CardFx.flushGhosts(backGhosts)
	CardFx.flushGhosts(frontGhosts)
end

---------------------------------------------------------------- what the player does
local function refuse(kind: string, poor: boolean)
	refusal = { kind = kind, at = t, poor = poor }
	sound("deny", t)
end
local function setRemoving(on: boolean)
	removing, removingAt = on, t
	if on then
		local mine = 0
		for i in cards do
			mine += if owned(i) then 1 else 0
		end
		hint.Text = if mine == 0 then HINT.new elseif mine < #cards then HINT.mixed else HINT.owned
	end
end

-- look = what is seen, when it is not the same as what he has used
local function choose(kind: string, i: number, look: string?)
	t = math.max(t, plan.done) -- a click may come a moment before the last card is still
	local seen = look or kind
	choice = { kind = seen, at = t, card = i, button = kind }
	pointed = 0
	message = { what = if kind == "pick" then i else kind, number = if kind == "remove" then i else nil, at = t + (TELL :: any)[seen] }
	if kind ~= "pick" then
		using = kind
		paid = { at = t, price = tools[kind].price, before = CardShow.gold() }
		popped[kind] = t
	end
end

-- card i: he takes it, or it is the one to remove
function CardShow.chooseCard(i: number)
	if not ready() or not cards[i] then
		return
	end
	if removing and owned(i) then -- the server leaves it in the run, so it is not torn up
		setRemoving(false)
		choose("remove", i, "skip")
		sound("skip", t)
	elseif removing then
		choose("remove", i)
		CardArt.mark(faces[i], false, false)
		CardArt.pose(faces[i], { x = homeX(i), y = cardY, z = Z.card, turn = 0 })
		halves = CardArt.tear(faces[i], cross, stage)
		for _, half in halves :: { CardArt.Half } do
			half.root.ZIndex = Z.torn
			half.root.Visible = false
		end
		sound("stamp", t + STAMP)
		sound("rip", t + 0.14)
		sound("turn", t + REST + 0.05)
		sound("gather", t + REST + 0.33)
		kick(t + STAMP, 10, 0.24)
		kick(t + RIP, 5, 0.16)
	else
		choose("pick", i)
		local place, size = CardShow.slot(cards[i])
		target, targetSize = onStage(place), size / scale
		sound("pick" .. tiers[i], t)
		sound("turn", t + 0.05)
		sound("gather", t + 0.33)
		sound("fly", t + 0.4)
		sound("slot" .. tiers[i], t + LANDING)
	end
end

function CardShow.useButton(kind: string)
	local k = table.find(KINDS, kind)
	if not ready() or not k or not row[kind] then
		return
	end
	pressed[k] = 0.09
	if kind == "odds" then
		sound("press", t)
		if odds then
			oddsList.open(odds, #cards)
		end
		return
	end
	local tool = tools[kind]
	if kind == "remove" and removing then -- CANCEL
		setRemoving(false)
		sound("press", t)
		return
	end
	if tool.left <= 0 then
		CardShow.send("buy", kind) -- the server opens Roblox's window; what comes of it, comes back to update()
		sound("press", t)
		return
	end
	if tool.price > CardShow.gold() then
		refuse(kind, true)
		return
	end
	sound("press", t)
	if kind == "remove" then
		setRemoving(true)
		sound("aim", t)
		return
	end
	if removing then
		setRemoving(false)
	end
	choose(kind, 0)
	if kind == "skip" then
		sound("skip", t)
	else
		from, born, plan.done = math.huge, math.huge, math.huge
		sound("collect", t + 0.07)
		sound("gather", t + 0.29)
		sound("riffle", t + MIX_FROM)
		sound("square", t + SQUARE)
		kick(t + SQUARE, 6, 0.14)
	end
end

-- what is under this point of the screen, like in hits; 0 = nothing
function CardShow.at(point: Vector2): number
	local p = onStage(point)
	if ready() then
		for i in cards do
			if math.abs(p.X - homeX(i)) <= WIDTH / 2 and math.abs(p.Y - cardY) <= HEIGHT / 2 + 6 then
				return i
			end
		end
		for k, kind in KINDS do
			local x = row[kind]
			if
				x
				and math.abs(p.X - middle - x) <= widthOf(kind) / 2 + 4
				and math.abs(p.Y - buttonY - BUTTON_HEIGHT / 2) <= BUTTON_HEIGHT / 2 + 4
			then
				return 3 + k
			end
		end
	end
	return 0
end
-- where the keyboard goes from hit n: x = -1 left, 1 right; y = -1 up to the cards, 1 down to the buttons. 0 = nothing is pointed at
-- yet, then it goes out from the middle of the cards
function CardShow.beside(n: number, x: number, y: number): number
	if not ready() then
		return n
	end
	local places: { [number]: number } = {} -- [hit] = how far from the middle of the screen it is
	for i in cards do
		places[i] = homeX(i) - middle
	end
	for k, kind in KINDS do
		places[3 + k] = row[kind]
	end
	local here = if places[n] then n else 0
	local at, low = places[here] or 0, here > 3
	if y ~= 0 then
		if low == (y > 0) and here ~= 0 then
			return here
		end
		low = y > 0
	end
	local best, nearest = here, math.huge
	for m, place in places do
		local far = math.abs(place - at)
		if (m > 3) == low and m ~= here and (y ~= 0 or (place - at) * x > 0) and far < nearest then
			best, nearest = m, far
		end
	end
	return if best == 0 then 1 else best
end
function CardShow.point(n: number)
	local now = if ready() then n else 0
	if now ~= pointed then
		pointed = now
		if now > 0 then
			sound("hover", t)
		end
	end
end
-- the invisible buttons over the cards and the buttons, for touch, clicks and a gamepad
function CardShow.hits(): { TextButton }
	return hits
end
-- the list that opens with ODDS
function CardShow.oddsList(): CardOdds.List
	return oddsList
end

---------------------------------------------------------------- what the server says
-- opens the window with new cards
function CardShow.open(newCards: { Data }, newLevel: number, newTools: Tools, newOdds: Odds)
	CardShow.close()
	open, calm = true, GuiService.ReducedMotionEnabled
	t, from, level = 0, 0, newLevel
	choice, answer, message, paid = nil, nil, nil, nil
	removing, removingAt, red, pointed = false, -9, 0, 0
	refusal = { kind = "", at = -9, poor = false }
	titleText = ""
	table.clear(kicks)
	table.clear(sounds)
	table.clear(popped)
	for k in KINDS do
		lit[k], pressed[k] = 0, 0
	end
	dress(newCards)
	setTools(newTools, newOdds)
	sound("deck", 0)
	schedule()
	draw()
	root.Visible = true
end

-- the cards that come after a SHUFFLE; they wait until the old ones are back in the deck
function CardShow.deal(newCards: { Data }, newTools: Tools, newOdds: Odds)
	answer = { cards = newCards, tools = newTools, odds = newOdds }
end
function CardShow.awaitsCards(): boolean
	return open and choice ~= nil and from == math.huge and answer == nil
end

local function dropHalves()
	for _, half in halves or {} do
		half.root:Destroy()
	end
	halves = nil
end

-- The same cards, only the buttons are different now. note = why: "bought", "cancelled", or "limit" and "poor" when the server
-- did not let him use a button; then everything goes back to its place
function CardShow.update(newCards: { Data }, newTools: Tools, note: string, newOdds: Odds)
	for kind, tool in newTools do
		local old = tools[kind]
		if old and tool.left > old.left then
			popped[kind] = t
		end
	end
	setTools(newTools, newOdds)
	if note == "bought" then
		sound("slot2", t)
	elseif note == "limit" or note == "poor" then
		local kind = if choice then choice.button else ""
		choice, answer, message, paid = nil, nil, nil, nil
		removing, removingAt, red = false, t, 0
		dropHalves()
		dress(newCards)
		from = t - 3 -- as if they had been dealt some time ago
		schedule()
		table.clear(sounds)
		table.clear(kicks)
		refuse(kind, note == "poor")
	end
end

function CardShow.isOpen(): boolean
	return open
end
-- the player has chosen and the window is closing
function CardShow.isLeaving(): boolean
	return open and leaving()
end

function CardShow.close()
	if not open then
		return
	end
	open = false
	root.Visible = false
	oddsList.close()
	dropHalves()
	for _, card in faces do
		CardArt.pose(card, nil)
	end
	CardShow.showGold(nil, nil)
end

function CardShow.step(dt: number)
	if not open then
		return
	end
	t += dt
	if message and t >= message.at then
		CardShow.send(message.what, message.number)
		message = nil
	end
	for i in raised do
		raised[i] = math.clamp(raised[i] + (if pointed == i then dt else -dt) / 0.12, 0, 1)
	end
	for k in KINDS do
		lit[k] = math.clamp(lit[k] + (if pointed == 3 + k then dt else -dt) / 0.1, 0, 1)
		pressed[k] = math.max(0, pressed[k] - dt)
	end
	red = math.clamp(red + (if removing then dt else -dt) / 0.12, 0, 1)
	if choice and answer and since() >= CLOSED then
		from = math.max(choice.at + DEAL, t)
		dress(answer.cards)
		setTools(answer.tools, answer.odds)
		answer = nil
		schedule()
	end
	if choice and leaving() and since() >= (OVER :: any)[choice.kind] then
		CardShow.close()
		return
	end
	draw()
	for i = #sounds, 1, -1 do
		if t >= sounds[i].at then
			CardSounds.play(sounds[i].name)
			table.remove(sounds, i)
		end
	end
end

---------------------------------------------------------------- the stage
function layOut()
	local width, height, bar = screen.width, screen.height, screen.bar
	local like = math.min(height / 720, width / 940) -- of the screen it was made for
	if like >= 1 then
		scale = math.floor(like * 2) / 2 -- whole pixels, or halves on a big screen
	else
		scale = math.min(1, (height - bar) / 426, width / (if odds then 760 else 704))
	end
	scale = math.max(scale, 0.1)
	stageScale.Scale = scale
	stage.Size = UDim2.fromScale(1 / scale, 1 / scale)
	dim.Position = UDim2.fromOffset(-200, bar) -- more than the window, for phones with a notch
	dim.Size = UDim2.new(1, 400, 1, 200)
	CardArt.setScale(scale)

	local top, tall = bar / scale, height / scale
	-- 0 = no room to spare, everything stands close together; 1 = as on a screen 720 high
	local room = seg(tall - top, 426, 662)
	local more = math.max(tall - 720, 0) / 2
	middle = width / scale / 2
	titleSize = if room < 0.35 then 24 else 40
	titleY = lerp(top + 4, 164 + more, room)
	hintY = lerp(top + 34, 216 + more, room)
	cardY = lerp(top + 200, 396 + more, room)
	buttonY = lerp(top + 354, 564 + more, room)
	handY, mixY = tall - 60, tall - 148
	oddsList.place(middle, top + (tall - top) / 2)
end
-- fits the window to the screen; bar = height of the bar at the top, all in pixels
function CardShow.resize(width: number, height: number, bar: number)
	screen = { width = width, height = height, bar = bar }
	layOut()
end
-- the numbers of the keys on the cards, only for those who have a keyboard
function CardShow.showKeys(on: boolean)
	for _, card in faces do
		CardArt.showKey(card, on)
	end
end

-- makes everything (about 2000 frames), a part in every step of the game so that it does not stop
function CardShow.build(gui: ScreenGui)
	root = Piksele.kostka(gui, WHITE, UDim2.new(), UDim2.fromScale(1, 1), 1)
	root.Name = "Window"
	root.BackgroundTransparency = 1
	root.Visible = false
	dim = Piksele.kostka(root, NIGHT, UDim2.new(), UDim2.fromScale(1, 1))
	stage = Piksele.kostka(root, WHITE, UDim2.new(), UDim2.fromScale(1, 1))
	stage.BackgroundTransparency = 1
	stageScale = Instance.new("UIScale")
	stageScale.Parent = stage
	local function layer(z: number): Frame
		local f = Piksele.kostka(stage, WHITE, UDim2.new(), UDim2.fromScale(1, 1), z)
		f.BackgroundTransparency = 1
		return f
	end
	backGhosts, backDots = CardFx.newGhosts(layer(Z.dots)), CardFx.newDots(layer(Z.dots))
	frontGhosts, frontDots = CardFx.newGhosts(layer(Z.picked - 1)), CardFx.newDots(layer(Z.front))
	for i = 1, 3 do
		lights[i] = CardFx.newLight(stage)
	end
	for n = 1, HAND do
		local card = CardArt.newCard(stage, n <= 3)
		table.insert(if n <= 3 then faces else plain, card)
		task.wait()
	end
	cross = CardArt.newCross(stage)
	for _, kind in { "remove", "skip", "shuffle" } do
		buttons[kind] = CardArt.newButton(stage, kind)
		buttons[kind].root.ZIndex = Z.button
		task.wait()
	end
	oddsButton = CardArt.newOddsButton(stage)
	oddsButton.root.ZIndex = Z.button
	oddsList = CardOdds.new(stage, Z.odds)
	local function label(letter: number, color: Color3, outline: number, z: number): TextLabel
		local l = CardArt.text(stage, letter, color, outline)
		l.ZIndex = z
		l.Visible = false
		return l
	end
	for n = 1, 26 do
		letters[n] = label(40, GOLD, 3, Z.title)
	end
	hint = label(16, Color3.fromRGB(255, 214, 208), 2, Z.title)
	hint.Text = HINT.new
	cost = label(24, CREAM, 2, Z.gold)
	cost.TextXAlignment = Enum.TextXAlignment.Left
	for n = 1, 3 + #KINDS do
		local kind = KINDS[n - 3]
		local hit = Instance.new("TextButton")
		hit.Name = if kind then kind else "card" .. n
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.AutoButtonColor = false
		hit.AnchorPoint = Vector2.new(0.5, 0.5)
		hit.Size = if kind then UDim2.fromOffset(widthOf(kind) + 8, BUTTON_HEIGHT + 8) else UDim2.fromOffset(WIDTH, HEIGHT)
		hit.ZIndex = Z.hit
		hit.Visible = false
		hit.Parent = stage
		hits[n] = hit
	end
	CardShow.showKeys(true)
end

return CardShow
