--!strict
-- Client playback of a server-resolved Arena Auto-Battle (BattleService result.Battle).
-- Display only: every number shown here was computed by the server. All motion uses TweenService
-- with durations from GameConfig.ANIM, so it looks the same at 30 / 60 / 120 / 240 FPS.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local BattlePlayback = {}

type FighterCard = {
	Root: Frame,
	HpFill: Frame,
	ShieldFill: Frame,
	HpText: TextLabel,
	Status: TextLabel,
	MaxHp: number,
	MaxShield: number,
	Hp: number,
	Shield: number,
}

local EVENT_LABEL: { [string]: string } = {
	Hit = "hits",
	Crit = "CRITS",
	MultiHit = "combo-hits",
	Swarm = "CHAT SWARMS",
	DotTick = "is CANCELLED for",
}

local function corner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function outline(parent: GuiObject, color: Color3, thickness: number, mode: Enum.ApplyStrokeMode?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function label(parent: Instance, text: string, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextSize = size
	l.TextColor3 = color
	l.Text = text
	l.Parent = parent
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(12, 14, 24)
	s.Thickness = 2
	s.Parent = l
	return l
end

local function buildCard(
	parent: Frame,
	name: string,
	isYou: boolean,
	maxHp: number,
	shield: number,
	xScale: number
): FighterCard
	local root = Instance.new("Frame")
	root.Size = UDim2.new(0.44, 0, 0, 92)
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = UDim2.new(xScale, 0, 0, 8)
	root.BackgroundTransparency = 1
	root.Parent = parent
	UIKit.Bevel(root, "Panel", Color3.fromRGB(64, 56, 104), Color3.fromRGB(30, 26, 54), 0, { Stripes = false })
	corner(root, 14)
	outline(root, if isYou then Color3.fromRGB(70, 170, 255) else Color3.fromRGB(255, 86, 96), 3)

	local nameLbl = label(root, (if isYou then "YOU • " else "") .. name, 18, Color3.new(1, 1, 1))
	nameLbl.Size = UDim2.new(1, -16, 0, 24)
	nameLbl.Position = UDim2.new(0, 8, 0, 6)
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(1, -16, 0, 22)
	barBack.Position = UDim2.new(0, 8, 0, 34)
	barBack.BackgroundColor3 = Color3.fromRGB(10, 12, 20)
	barBack.ClipsDescendants = true
	barBack.Parent = root
	corner(barBack, 8)

	local hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.new(1, 0, 1, 0)
	hpFill.BackgroundColor3 = Color3.fromRGB(80, 230, 110)
	hpFill.Parent = barBack
	corner(hpFill, 8)
	local hpGloss = Instance.new("ImageLabel")
	hpGloss.BackgroundTransparency = 1
	hpGloss.Image = UIKit.Tokens.Texture.Gloss
	hpGloss.ScaleType = Enum.ScaleType.Slice
	hpGloss.SliceCenter = UIKit.Tokens.SliceCenter
	hpGloss.Size = UDim2.fromScale(1, 1)
	hpGloss.Parent = hpFill

	local shieldFill = Instance.new("Frame")
	shieldFill.Size = UDim2.new(if shield > 0 then 1 else 0, 0, 0.35, 0)
	shieldFill.Position = UDim2.new(0, 0, 0.65, 0)
	shieldFill.BackgroundColor3 = Color3.fromRGB(90, 200, 255)
	shieldFill.Parent = barBack

	local hpText = label(barBack, string.format("%d / %d", maxHp, maxHp), 15, Color3.new(1, 1, 1))
	hpText.Size = UDim2.new(1, 0, 1, 0)
	hpText.ZIndex = 3

	local status = label(
		root,
		if shield > 0 then string.format("🛡️ SPONSOR SHIELD %d", shield) else "",
		14,
		Color3.fromRGB(170, 220, 255)
	)
	status.Size = UDim2.new(1, -16, 0, 22)
	status.Position = UDim2.new(0, 8, 0, 62)
	status.TextXAlignment = Enum.TextXAlignment.Left

	return {
		Root = root,
		HpFill = hpFill,
		ShieldFill = shieldFill,
		HpText = hpText,
		Status = status,
		MaxHp = maxHp,
		MaxShield = math.max(shield, 1),
		Hp = maxHp,
		Shield = shield,
	}
end

local function popNumber(card: FighterCard, text: string, color: Color3, big: boolean)
	local anim = GameConfig.ANIM
	local pop = label(card.Root, text, if big then 34 else 24, color)
	pop.AnchorPoint = Vector2.new(0.5, 0.5)
	pop.Size = UDim2.new(0, 160, 0, 40)
	-- Slight horizontal scatter so stacked numbers stay readable; arcs up and fades.
	local xOff = (math.random() - 0.5) * 0.5
	pop.Position = UDim2.new(0.5 + xOff, 0, 0.45, 0)
	pop.ZIndex = 10
	local info = TweenInfo.new(anim.DamagePopRiseSeconds, anim.DamagePopEasing, Enum.EasingDirection.Out)
	TweenService:Create(pop, info, {
		Position = UDim2.new(0.5 + xOff * 1.6, 0, -0.35, 0),
		TextTransparency = 1,
	}):Play()
	local stroke = pop:FindFirstChildOfClass("UIStroke")
	if stroke then
		TweenService:Create(stroke, info, { Transparency = 1 }):Play()
	end
	task.delay(anim.DamagePopRiseSeconds + 0.05, function()
		pop:Destroy()
	end)
end

local function refreshBars(card: FighterCard)
	local t = TweenInfo.new(GameConfig.ANIM.HpBarTweenSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local pct = math.clamp(card.Hp / card.MaxHp, 0, 1)
	TweenService:Create(card.HpFill, t, { Size = UDim2.new(pct, 0, 1, 0) }):Play()
	TweenService
		:Create(card.ShieldFill, t, { Size = UDim2.new(math.clamp(card.Shield / card.MaxShield, 0, 1), 0, 0.35, 0) })
		:Play()
	card.HpFill.BackgroundColor3 = if pct > 0.5
		then Color3.fromRGB(80, 230, 110)
		elseif pct > 0.25 then Color3.fromRGB(255, 196, 50)
		else Color3.fromRGB(255, 70, 80)
	card.HpText.Text = string.format("%d / %d", card.Hp, card.MaxHp)
end

-- Plays the battle and yields until it finishes. `names` maps SeatId -> display name.
function BattlePlayback.Play(parent: Instance, result: any, names: { [string]: string }, mySeatId: string)
	local battle = result.Battle
	if type(battle) ~= "table" then
		return
	end
	local anim = GameConfig.ANIM

	local panel = Instance.new("Frame")
	panel.Name = "ArenaBattleHud"
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Size = UDim2.new(0, 720, 0, 230)
	panel.Position = UDim2.new(0.5, 0, 0, 70)
	panel.BackgroundTransparency = 1
	UIKit.Bevel(panel, "Panel", Color3.fromRGB(46, 40, 76), Color3.fromRGB(20, 18, 36), 0, { Stripes = false })
	panel.ZIndex = 30
	panel.Parent = parent
	corner(panel, 18)
	outline(panel, Color3.fromRGB(255, 206, 52), 3)
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(720, 230)
	sizeLimit.Parent = panel

	local cards: { [string]: FighterCard } = {}
	local order: { string } = {}
	-- 1v1 layout: you on the left. FFA shows you + the first rival as cards; everyone appears in the feed.
	for _, f in ipairs(battle.Fighters) do
		if f.Id == mySeatId then
			table.insert(order, 1, f.Id)
		else
			table.insert(order, f.Id)
		end
	end
	for idx, id in ipairs(order) do
		if idx <= 2 then
			local d = battle.Derived[id]
			cards[id] =
				buildCard(panel, names[id] or id, id == mySeatId, d.MaxHp, d.Shield, if idx == 1 then 0.25 else 0.75)
		end
	end

	local vs = label(panel, "VS", 40, Color3.fromRGB(255, 214, 64))
	vs.Size = UDim2.new(0, 80, 0, 50)
	vs.AnchorPoint = Vector2.new(0.5, 0)
	vs.Position = UDim2.new(0.5, 0, 0, 28)

	local feed = label(panel, "ROUND 1 — FIGHT!", 22, Color3.new(1, 1, 1))
	feed.Size = UDim2.new(1, -24, 0, 34)
	feed.Position = UDim2.new(0, 12, 0, 112)

	local sub = label(
		panel,
		string.format(
			"🔥 TRENDING: %s (2x effect)   •   SEED %d",
			string.upper(tostring(battle and result.TrendingCategory or "")),
			battle.Seed
		),
		14,
		Color3.fromRGB(255, 160, 90)
	)
	sub.Size = UDim2.new(1, -24, 0, 22)
	sub.Position = UDim2.new(0, 12, 0, 150)

	task.wait(anim.BattleIntroSeconds)

	local events = battle.Events
	local step = anim.BattleEventSeconds
	if #events * step > anim.BattleMaxPlaybackSeconds then
		step = anim.BattleMaxPlaybackSeconds / math.max(#events, 1)
	end

	local function nameOf(id: string?): string
		if not id then
			return "?"
		end
		if id == "DoT" then
			return "Drama"
		end
		return names[id] or id
	end

	for i, ev in ipairs(events) do
		local dst = if ev.Dst then cards[ev.Dst] else nil
		local t = ev.Type
		if t == "Hit" or t == "Crit" or t == "MultiHit" or t == "Swarm" or t == "DotTick" then
			if dst then
				dst.Hp = ev.DstHp or dst.Hp
				dst.Shield = ev.DstShield or dst.Shield
				refreshBars(dst)
				local amt = ev.Amount or 0
				local absorbed = ev.Absorbed or 0
				local color = if t == "Crit"
					then Color3.fromRGB(255, 214, 64)
					elseif t == "Swarm" then Color3.fromRGB(120, 200, 255)
					elseif t == "DotTick" then Color3.fromRGB(255, 90, 120)
					else Color3.new(1, 1, 1)
				popNumber(dst, (if t == "Crit" then "CRIT " else "") .. "-" .. tostring(amt), color, t == "Crit")
				if absorbed > 0 then
					popNumber(dst, "🛡️" .. tostring(absorbed), Color3.fromRGB(90, 200, 255), false)
				end
			end
			if t == "DotTick" then
				feed.Text = string.format("🚨 %s is CANCELLED: -%d", nameOf(ev.Dst), ev.Amount or 0)
			else
				feed.Text = string.format(
					"%s %s %s for %d",
					nameOf(ev.Src),
					EVENT_LABEL[t] or t,
					nameOf(ev.Dst),
					(ev.Amount or 0) + (ev.Absorbed or 0)
				)
			end
		elseif t == "Dodge" then
			if dst then
				popNumber(dst, "DODGE!", Color3.fromRGB(180, 255, 140), false)
			end
			feed.Text = string.format("🎤 %s dodges %s with a joke!", nameOf(ev.Dst), nameOf(ev.Src))
		elseif t == "Stun" then
			feed.Text = string.format("🎤 ROASTED! %s is stunned", nameOf(ev.Dst))
			if dst then
				dst.Status.Text = "💫 STUNNED"
			end
		elseif t == "Stunned" then
			feed.Text = string.format("💫 %s loses a turn", nameOf(ev.Dst))
			if dst then
				dst.Status.Text = ""
			end
		elseif t == "DotApply" then
			feed.Text = string.format("🚨 %s gets CANCELLED (DoT)", nameOf(ev.Dst))
			if dst then
				dst.Status.Text = "🚨 CANCELLED"
			end
		elseif t == "Cleanse" then
			feed.Text = string.format("🧯 %s shrugs off the drama", nameOf(ev.Dst))
			if dst then
				dst.Status.Text = ""
			end
		elseif t == "ShieldBreak" then
			if dst then
				dst.Status.Text = "🛡️ SHIELD BROKEN"
			end
		elseif t == "KO" then
			feed.Text = string.format("💥 K.O.! %s takes down %s", nameOf(ev.Src), nameOf(ev.Dst))
			if dst then
				TweenService:Create(dst.Root, TweenInfo.new(0.3), { BackgroundTransparency = 0.6 }):Play()
			end
			if i == #events or (events[i + 1] and events[i + 1].Type ~= "KO") then
				task.wait(anim.BattleFinalBlowSlowMo)
			end
		elseif t == "Timeout" then
			feed.Text = "⏱️ TIME! Highest HP% wins"
		end
		task.wait(step)
	end

	local winnerId = battle.Placements[1]
	feed.Text = string.format("🏆 %s WINS THE ARENA!", nameOf(winnerId))
	task.wait(1.4)
	panel:Destroy()
end

return BattlePlayback
