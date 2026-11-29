--!strict
-- Client playback of a server-resolved Arena Auto-Battle (BattleService result.Battle).
-- Showcases each fighter's 6 drafted real streamer portraits + spotlights the active streamer's real photo & real name
-- on every attack, crit, dodge, stun, swarm, and cancellation event.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local StreamerPublicConfig = require(Shared:WaitForChild("StreamerPublicConfig"))
local CharacterArt = require(script.Parent:WaitForChild("CharacterArt"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local BattlePlayback = {}

type FighterCard = {
	Root: Frame,
	HpFill: Frame,
	ShieldFill: Frame,
	HpText: TextLabel,
	Status: TextLabel,
	SlotStrokes: { [string]: UIStroke },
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

local EVENT_STAT: { [string]: string } = {
	Hit = "Popularity",
	Crit = "Wealth",
	ShieldBreak = "Wealth",
	MultiHit = "Influence",
	Swarm = "Influence",
	DotApply = "Drama",
	DotTick = "Drama",
	Cleanse = "Drama",
	Dodge = "Comedy",
	Stun = "Comedy",
	KO = "Popularity",
}

local function corner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function outline(parent: GuiObject, color: Color3, thickness: number, mode: Enum.ApplyStrokeMode?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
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

local function streamerNameOf(streamerId: string?): string?
	if not streamerId then
		return nil
	end
	local info = StreamerPublicConfig.ROSTER[streamerId]
	return if info then info.DisplayName else nil
end

local function buildCard(
	parent: Frame,
	name: string,
	isYou: boolean,
	maxHp: number,
	shield: number,
	xScale: number,
	lineup: { [string]: string }?
): FighterCard
	local root = Instance.new("Frame")
	root.Size = UDim2.new(0.41, 0, 0, 148)
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = UDim2.new(xScale, 0, 0, 10)
	root.BackgroundTransparency = 1
	root.Parent = parent
	UIKit.Bevel(root, "Panel", Color3.fromRGB(64, 56, 104), Color3.fromRGB(30, 26, 54), 0, { Stripes = false })
	corner(root, 14)
	outline(root, if isYou then Color3.fromRGB(70, 170, 255) else Color3.fromRGB(255, 86, 96), 3)

	local nameLbl = label(root, (if isYou then "YOU • " else "") .. name, 18, Color3.new(1, 1, 1))
	nameLbl.Size = UDim2.new(1, -16, 0, 22)
	nameLbl.Position = UDim2.new(0, 8, 0, 5)
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(1, -16, 0, 22)
	barBack.Position = UDim2.new(0, 8, 0, 30)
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

	-- 6-streamer real portrait squad strip
	local strip = Instance.new("Frame")
	strip.Name = "SquadStrip"
	strip.BackgroundTransparency = 1
	strip.Position = UDim2.new(0, 8, 0, 58)
	strip.Size = UDim2.new(1, -16, 0, 58)
	strip.ZIndex = 4
	strip.Parent = root
	local stripLayout = Instance.new("UIListLayout")
	stripLayout.FillDirection = Enum.FillDirection.Horizontal
	stripLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stripLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	stripLayout.Padding = UDim.new(0, 6)
	stripLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stripLayout.Parent = strip

	local slotStrokes: { [string]: UIStroke } = {}
	for idx, stat in ipairs(GameConfig.STAT_ORDER) do
		local streamerId = if lineup then lineup[stat] else nil
		local cell = Instance.new("Frame")
		cell.Name = "Slot_" .. stat
		cell.Size = UDim2.fromOffset(46, 56)
		cell.BackgroundTransparency = 1
		cell.LayoutOrder = idx
		cell.ZIndex = 4
		cell.Parent = strip

		local box = Instance.new("Frame")
		box.Size = UDim2.fromOffset(44, 44)
		box.Position = UDim2.fromOffset(1, 0)
		box.BackgroundColor3 = Color3.fromRGB(24, 26, 36)
		box.ClipsDescendants = true
		box.ZIndex = 5
		box.Parent = cell
		corner(box, 6)
		local meta = (GameConfig.STAT_META :: any)[stat]
		local statCol = if meta then meta.Color else Color3.new(1, 1, 1)
		local st = outline(box, statCol, 2)
		slotStrokes[stat] = st

		local art = CharacterArt.new(box, 5)
		art:Set(streamerId)

		local who = label(cell, streamerNameOf(streamerId) or stat, 10, Color3.fromRGB(235, 238, 248))
		who.Position = UDim2.fromOffset(0, 45)
		who.Size = UDim2.fromOffset(46, 12)
		who.TextScaled = true
		who.ZIndex = 6
	end

	local status = label(
		root,
		if shield > 0 then string.format("🛡️ SPONSOR SHIELD %d", shield) else "",
		13,
		Color3.fromRGB(170, 220, 255)
	)
	status.Size = UDim2.new(1, -16, 0, 20)
	status.Position = UDim2.new(0, 8, 0, 122)
	status.TextXAlignment = Enum.TextXAlignment.Left

	return {
		Root = root,
		HpFill = hpFill,
		ShieldFill = shieldFill,
		HpText = hpText,
		Status = status,
		SlotStrokes = slotStrokes,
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
	local xOff = (math.random() - 0.5) * 0.5
	pop.Position = UDim2.new(0.5 + xOff, 0, 0.35, 0)
	pop.ZIndex = 20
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

	-- Extract each seat's 6 drafted StreamerIds from result.Steps
	local lineups: { [string]: { [string]: string } } = {}
	for _, stepData in ipairs(result.Steps or {}) do
		local cat = stepData.Category
		for _, e in ipairs(stepData.Entries or {}) do
			if e.SeatId and e.StreamerId then
				lineups[e.SeatId] = lineups[e.SeatId] or {}
				lineups[e.SeatId][cat] = e.StreamerId
			end
		end
	end

	local panel = Instance.new("Frame")
	panel.Name = "ArenaBattleHud"
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Size = UDim2.new(0, 820, 0, 286)
	panel.Position = UDim2.new(0.5, 0, 0, 66)
	panel.BackgroundTransparency = 1
	UIKit.Bevel(panel, "Panel", Color3.fromRGB(46, 40, 76), Color3.fromRGB(20, 18, 36), 0, { Stripes = false })
	panel.ZIndex = 30
	panel.Parent = parent
	corner(panel, 18)
	outline(panel, Color3.fromRGB(255, 206, 52), 3)
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(820, 286)
	sizeLimit.Parent = panel

	local cards: { [string]: FighterCard } = {}
	local order: { string } = {}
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
			cards[id] = buildCard(
				panel,
				names[id] or id,
				id == mySeatId,
				d.MaxHp,
				d.Shield,
				if idx == 1 then 0.22 else 0.78,
				lineups[id]
			)
		end
	end

	-- Center Active Streamer Spotlight (shows the real streamer image & name executing each move)
	local spotlight = Instance.new("Frame")
	spotlight.Name = "ActiveStreamer"
	spotlight.AnchorPoint = Vector2.new(0.5, 0)
	spotlight.Position = UDim2.new(0.5, 0, 0, 14)
	spotlight.Size = UDim2.fromOffset(112, 136)
	spotlight.BackgroundColor3 = Color3.fromRGB(24, 22, 42)
	spotlight.ZIndex = 32
	spotlight.Parent = panel
	corner(spotlight, 10)
	local spotStroke = outline(spotlight, Color3.fromRGB(255, 214, 64), 3)

	local spotArtFrame = Instance.new("Frame")
	spotArtFrame.Size = UDim2.fromOffset(102, 102)
	spotArtFrame.Position = UDim2.fromOffset(5, 5)
	spotArtFrame.BackgroundTransparency = 1
	spotArtFrame.ClipsDescendants = true
	spotArtFrame.ZIndex = 33
	spotArtFrame.Parent = spotlight
	corner(spotArtFrame, 8)
	local spotPortrait = CharacterArt.new(spotArtFrame, 33)

	local spotName = label(spotlight, "VS", 16, Color3.fromRGB(255, 225, 90))
	spotName.Position = UDim2.fromOffset(4, 109)
	spotName.Size = UDim2.fromOffset(104, 22)
	spotName.TextScaled = true
	spotName.ZIndex = 35

	-- Seed initial spotlight with your Popularity lead streamer if available
	local myLead = lineups[mySeatId] and lineups[mySeatId].Popularity
	if myLead then
		spotPortrait:Set(myLead)
		spotName.Text = streamerNameOf(myLead) or "FIGHT!"
	end

	local feed = label(panel, "ROUND 1 — FIGHT!", 22, Color3.new(1, 1, 1))
	feed.Size = UDim2.new(1, -24, 0, 34)
	feed.Position = UDim2.new(0, 12, 0, 172)
	feed.TextScaled = true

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
	sub.Position = UDim2.new(0, 12, 0, 214)

	local function highlightActor(seatId: string?, statKey: string?)
		for sid, c in pairs(cards) do
			for stKey, stroke in pairs(c.SlotStrokes) do
				local meta = (GameConfig.STAT_META :: any)[stKey]
				local active = (sid == seatId and stKey == statKey)
				stroke.Color = if active
					then Color3.fromRGB(255, 235, 80)
					else (if meta then meta.Color else Color3.new(1, 1, 1))
				stroke.Thickness = if active then 4 else 2
			end
		end
		if seatId and statKey and lineups[seatId] and lineups[seatId][statKey] then
			local strId = lineups[seatId][statKey]
			spotPortrait:Set(strId)
			spotName.Text = streamerNameOf(strId) or statKey
			spotStroke.Color = if seatId == mySeatId then Color3.fromRGB(80, 200, 255) else Color3.fromRGB(255, 96, 106)
			spotlight.Size = UDim2.fromOffset(122, 146)
			TweenService:Create(
				spotlight,
				TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Size = UDim2.fromOffset(112, 136) }
			):Play()
		end
	end

	local function actorCallout(seatId: string?, statKey: string?): string
		if not seatId then
			return "?"
		end
		if seatId == "DoT" then
			return "Drama"
		end
		local pName = names[seatId] or seatId
		local strId = if statKey and lineups[seatId] then lineups[seatId][statKey] else nil
		local sName = streamerNameOf(strId)
		if sName then
			return string.format("%s (%s)", sName, pName)
		end
		return pName
	end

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
		local statKey = EVENT_STAT[t]
		local actorSeat = if t == "Dodge" or t == "Cleanse" then ev.Dst else ev.Src
		if actorSeat and actorSeat ~= "DoT" then
			highlightActor(actorSeat, statKey)
		end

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
					actorCallout(ev.Src, statKey),
					EVENT_LABEL[t] or t,
					nameOf(ev.Dst),
					(ev.Amount or 0) + (ev.Absorbed or 0)
				)
			end
		elseif t == "Dodge" then
			if dst then
				popNumber(dst, "DODGE!", Color3.fromRGB(180, 255, 140), false)
			end
			feed.Text = string.format("🎤 %s dodges %s with a joke!", actorCallout(ev.Dst, "Comedy"), nameOf(ev.Src))
		elseif t == "Stun" then
			feed.Text = string.format("🎤 %s ROASTS & STUNS %s!", actorCallout(ev.Src, "Comedy"), nameOf(ev.Dst))
			if dst then
				dst.Status.Text = "💫 STUNNED"
			end
		elseif t == "Stunned" then
			feed.Text = string.format("💫 %s loses a turn", nameOf(ev.Dst))
			if dst then
				dst.Status.Text = ""
			end
		elseif t == "DotApply" then
			feed.Text = string.format("🚨 %s CANCELS %s (DoT)!", actorCallout(ev.Src, "Drama"), nameOf(ev.Dst))
			if dst then
				dst.Status.Text = "🚨 CANCELLED"
			end
		elseif t == "Cleanse" then
			feed.Text = string.format("🧯 %s shrugs off the drama!", actorCallout(ev.Dst, "Drama"))
			if dst then
				dst.Status.Text = ""
			end
		elseif t == "ShieldBreak" then
			if dst then
				dst.Status.Text = "🛡️ SHIELD BROKEN"
			end
		elseif t == "KO" then
			feed.Text = string.format("💥 K.O.! %s takes down %s", actorCallout(ev.Src, "Popularity"), nameOf(ev.Dst))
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
	highlightActor(winnerId, "Popularity")
	feed.Text = string.format("🏆 %s WINS THE ARENA!", nameOf(winnerId))
	task.wait(1.4)
	panel:Destroy()
end

return BattlePlayback
