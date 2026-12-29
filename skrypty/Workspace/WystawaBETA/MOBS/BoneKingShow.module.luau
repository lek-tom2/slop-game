--!strict
-- WystawaBETA.MOBS.BoneKingShow: the Bone King on the exhibition plays all his animations one after another, with their names above him.
-- Only looks, for everyone separately; nothing in the game is connected with it. The script BoneKingShowStart next to it turns it on.
-- Scripts do not run in the editor, so there: require(BoneKingShow:Clone())(folder MOBS), from a copy that stands in MOBS.
local RS = game:GetService("ReplicatedStorage")
local Motion = require(RS:WaitForChild("BoneKingMotion"))
local View = require(RS:WaitForChild("BoneKingView"))
local Config = require(RS:WaitForChild("BoneKingConfig")) :: any

local RANGE = 350 -- farther from the camera he stands still
local GRIPS = 3 -- how many times he pulls himself forward
local BLEND = 0.35 -- seconds from one animation to the next
local SHOW = {
	{ clip = "Emerge", text = "EMERGE" },
	{ clip = "Idle", text = "IDLE" },
	{ clip = "Slash", text = "SWORD SLASH" },
	{ clip = "Slam", text = "HAND SLAM" },
	{ clip = "Spin", text = "SWORD SPIN" },
	{ clip = "Wave", text = "BONE WAVE" },
	{ clip = "Dive", text = "UNDERGROUND ATTACK" },
	{ clip = "Summon", text = "SUMMON SKELETONS" },
	{ clip = "Crawl", text = "CRAWL", length = GRIPS * Config.CRAWL_CYCLE },
	{ clip = "Death", text = "DEATH" },
}
local whole = 0
for _, s in SHOW do
	whole += s.length or Motion.length(s.clip)
end

local function which(clock: number): (number, number)
	local t = clock % whole
	for i, s in SHOW do
		local length = s.length or Motion.length(s.clip)
		if t < length then
			return i, t
		end
		t -= length
	end
	return #SHOW, Motion.length("Death")
end

return function(folder: Instance): RBXScriptConnection
	local view: View.View?, home: CFrame, sign: TextLabel?
	local look, shown = 0, 0
	local connection: RBXScriptConnection
	connection = game:GetService("RunService").PreRender:Connect(function(dt)
		if not folder:IsDescendantOf(workspace) then
			connection:Disconnect()
			return
		end
		look -= dt
		if look <= 0 then -- the model may come later or go away (streaming)
			look = 0.5
			local model = folder:FindFirstChild("Bone King")
			if not view or view.model ~= model then
				view, shown = nil, 0
				local root = model and model:FindFirstChild("Root")
				if root and root:IsA("BasePart") then
					view, home = View.new(model :: Model), root.CFrame
					sign = (model :: Model):FindFirstChild("Animation", true) :: TextLabel?
				end
			end
		end
		if not view or (home.Position - workspace.CurrentCamera.CFrame.Position).Magnitude > RANGE then
			return
		end
		local i, t = which(folder:GetAttribute("BoneKingTime") or os.clock()) -- the attribute stops the time, for pictures
		local s = SHOW[i]
		local from, x
		if i > 1 and t < BLEND then
			local last = SHOW[i - 1]
			from, x = Motion.params(last.clip, last.length or Motion.length(last.clip)), t / BLEND
		end
		local pose, o = Motion.pose(s.clip, t, from, x)
		local way = if s.clip == "Crawl" then Motion.crawled(t) elseif s.clip == "Death" then GRIPS * Config.CRAWL_STRIDE else 0
		view:show(home * CFrame.new(0, 0, -way * Config.SCALE), pose, o)
		if shown ~= i and sign then
			shown = i
			sign.Text = s.text
		end
	end)
	return connection
end
