--!strict
-- MatchScreen: everything that happens at a table, on one full-screen canvas (1000x600, scaled to fit).
--   QUEUE     "Finding an opponent…" countdown, PLAY AI NOW, LEAVE
--   DRAFT     your 6 stat slots (left) · your rolled card + all six stats (centre) · rival's slots (right).
--             Empty slots preview exactly what this card would give ("+78"), the best one glows.
--             Roll sequence: silhouette → reel → rarity-specific reveal (flash/burst/shake by tier) → stat count-up.
--   SHOWDOWN  pick-a-stat rounds: score pips, both builds, the picker chooses, numbers clash, points land.
--   RESULTS   victory/defeat, reward count-up, next Win Road goal, PLAY AGAIN / LOBBY.
-- Display + intents only: every number comes from the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local StreamerPublicConfig = require(Shared:WaitForChild("StreamerPublicConfig"))

local UIFolder = script.Parent
local Theme = require(UIFolder:WaitForChild("Theme"))
local UIKit = require(UIFolder:WaitForChild("UIKit"))
local CharacterArt = require(UIFolder:WaitForChild("CharacterArt"))
local BattlePlayback = require(UIFolder:WaitForChild("BattlePlayback"))

local MatchScreen = {}

local W, H = 1000, 600
local INK = Color3.fromRGB(17, 18, 23)
local STATS = GameConfig.STAT_ORDER
local ROW_H, ROW_GAP, ROWS_Y = 52, 7, 156

local RARITY_RANK: { [string]: number } = {}
for i, r in ipairs(GameConfig.RARITY_ORDER) do
	RARITY_RANK[r] = i
end

export type Deps = {
	OnShow: () -> (), -- hide lobby HUD
	OnExit: () -> (), -- back to lobby
	GetProfile: () -> any,
}

export type Screen = {
	OnDraftState: (self: Screen, s: any) -> (),
	OnShowdownState: (self: Screen, s: any) -> (),
	OnShowdownSequence: (self: Screen, r: any) -> (),
	OnMatchRewards: (self: Screen, r: any) -> (),
	IsActive: (self: Screen) -> boolean,
	Gui: ScreenGui,
}

---------------------------------------------------------------------------------------------------- tiny helpers
local function frame(parent: Instance, name: string, size: UDim2, pos: UDim2, z: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.Size = size
	f.Position = pos
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end

local function text(parent: Instance, str: string, size: number, color: Color3?, outline: number?, xa: Enum.TextXAlignment?, z: number?): TextLabel
	local t = UIKit.Text(parent, {
		Text = str,
		Size = size,
		Color = color or Theme.Color.Text,
		Outline = outline or 3,
		XAlign = xa,
		ZIndex = z or 5,
	})
	return t
end

local function place(g: GuiObject, x: number, y: number, w: number, h: number)
	g.Position = UDim2.fromOffset(x, y)
	g.Size = UDim2.fromOffset(w, h)
end

local function tween(obj: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local t = TweenService:Create(obj, Theme.Tween(seconds, style, dir), props)
	t:Play()
	return t
end

local function statColor(stat: string): Color3
	return ((GameConfig.STAT_META :: any)[stat] or {}).Color or Color3.new(1, 1, 1)
end

local function statGlyph(stat: string): string
	return ((GameConfig.STAT_META :: any)[stat] or {}).Glyph or "?"
end

local function rarityOf(id: string?): string
	local info = if id then StreamerPublicConfig.ROSTER[id] else nil
	return if info then info.Rarity else "Common"
end

local function nameOf(id: string?): string
	local info = if id then StreamerPublicConfig.ROSTER[id] else nil
	return if info then info.DisplayName else "???"
end

local function pop(g: GuiObject, from: number?, seconds: number?)
	local s = g:FindFirstChild("PopScale") :: UIScale?
	if not s then
		local created = Instance.new("UIScale")
		created.Name = "PopScale"
		created.Parent = g
		s = created
	end
	assert(s, "pop scale")
	s.Scale = from or 1.25
	tween(s, seconds or 0.28, { Scale = 1 }, Enum.EasingStyle.Back)
end

local function shake(g: GuiObject, amount: number, seconds: number)
	local origin = g.Position
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < seconds do
			local k = 1 - (os.clock() - t0) / seconds
			g.Position = origin + UDim2.fromOffset(math.random(-amount, amount) * k, math.random(-amount, amount) * k)
			task.wait()
		end
		g.Position = origin
	end)
end

---------------------------------------------------------------------------------------------------- stat badge
local function statBadge(parent: Instance, stat: string, size: number, z: number): Frame
	local b = Instance.new("Frame")
	b.Name = "StatBadge"
	b.Size = UDim2.fromOffset(size, size)
	b.BackgroundColor3 = statColor(stat)
	b.ZIndex = z
	b.Parent = parent
	UIKit.Corner(b, math.floor(size * 0.3))
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = 3
	s.Parent = b
	local g = text(b, statGlyph(stat), math.floor(size * 0.55), Color3.new(1, 1, 1), 2, nil, z + 1)
	g.Size = UDim2.fromScale(1, 1)
	return b
end

---------------------------------------------------------------------------------------------------- card widget
type Card = {
	Root: Frame,
	Portrait: CharacterArt.Portrait,
	Name: TextLabel,
	Rarity: TextLabel,
	Bars: { [string]: { Fill: Frame, Value: TextLabel } },
	NewBadge: TextLabel,
	Flash: Frame,
	Frame: Frame,
	Stroke: UIStroke,
}

local function buildCard(parent: Instance, x: number, z: number, compactStats: boolean): Card
	local root = frame(parent, "Card", UDim2.fromOffset(176, 330), UDim2.fromOffset(x, ROWS_Y - 6), z)
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundColor3 = Color3.fromRGB(44, 47, 57)
	body.ZIndex = z
	body.Parent = root
	UIKit.Corner(body, 14)
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 5
	stroke.Parent = body

	local art = frame(body, "Art", UDim2.fromOffset(160, 140), UDim2.fromOffset(8, 8), z + 1)
	local portrait = CharacterArt.new(art, z + 1)
	portrait:SetSpin(true)

	local nm = text(body, "", 20, Color3.new(1, 1, 1), 3, nil, z + 3)
	place(nm, 4, 150, 168, 26)
	nm.TextScaled = true
	local rar = text(body, "", 14, Theme.Rarity.Common, 2, nil, z + 3)
	place(rar, 4, 175, 168, 18)

	local bars: { [string]: { Fill: Frame, Value: TextLabel } } = {}
	for i, stat in ipairs(STATS) do
		local y = 198 + (i - 1) * 21
		local glyph = text(body, statGlyph(stat), 12, statColor(stat), 2, nil, z + 3)
		place(glyph, 6, y, 22, 18)
		local track = Instance.new("Frame")
		track.BackgroundColor3 = Color3.fromRGB(26, 28, 34)
		track.Position = UDim2.fromOffset(30, y + 3)
		track.Size = UDim2.fromOffset(100, 12)
		track.ZIndex = z + 2
		track.Parent = body
		UIKit.Corner(track, 6)
		local fill = Instance.new("Frame")
		fill.BackgroundColor3 = statColor(stat)
		fill.Size = UDim2.fromScale(0, 1)
		fill.ZIndex = z + 3
		fill.Parent = track
		UIKit.Corner(fill, 6)
		local val = text(body, "–", 15, Color3.new(1, 1, 1), 2, Enum.TextXAlignment.Right, z + 3)
		place(val, 132, y - 1, 38, 20)
		bars[stat] = { Fill = fill, Value = val }
		if compactStats then
			glyph.Visible = true
		end
	end

	local newBadge = text(root, "NEW!", 18, Color3.new(1, 1, 1), 3, nil, z + 6)
	newBadge.BackgroundColor3 = Theme.Color.Badge
	newBadge.BackgroundTransparency = 0
	place(newBadge, 108, 6, 70, 28)
	newBadge.Rotation = 10
	UIKit.Corner(newBadge, 10)
	newBadge.Visible = false

	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.ZIndex = z + 7
	flash.Parent = body
	UIKit.Corner(flash, 14)

	return {
		Root = root,
		Portrait = portrait,
		Name = nm,
		Rarity = rar,
		Bars = bars,
		NewBadge = newBadge,
		Flash = flash,
		Frame = body,
		Stroke = stroke,
	}
end

local function setCardIdentity(card: Card, id: string?)
	card.Portrait:Set(id)
	local rarity = rarityOf(id)
	card.Name.Text = if id then nameOf(id) else "…"
	card.Rarity.Text = if id
		then string.format("%s %s", (Theme.RarityGlyph :: any)[rarity] or "", string.upper(rarity))
		else ""
	card.Rarity.TextColor3 = (Theme.Rarity :: any)[rarity] or Color3.new(1, 1, 1)
	card.Stroke.Color = if id then ((Theme.Rarity :: any)[rarity] or INK) else INK
end

local function setCardStats(card: Card, stats: { [string]: number }?, animate: boolean)
	for i, stat in ipairs(STATS) do
		local bar = card.Bars[stat]
		local v = if stats then (stats[stat] or 0) else 0
		if not stats then
			bar.Fill.Size = UDim2.fromScale(0, 1)
			bar.Value.Text = "–"
		elseif animate then
			bar.Fill.Size = UDim2.fromScale(0, 1)
			bar.Value.Text = "0"
			task.delay((i - 1) * 0.06, function()
				tween(bar.Fill, 0.35, { Size = UDim2.fromScale(v / 100, 1) })
				UIKit.CountUp(bar.Value, 0, v, 0.35)
			end)
		else
			bar.Fill.Size = UDim2.fromScale(v / 100, 1)
			bar.Value.Text = tostring(v)
		end
	end
end

---------------------------------------------------------------------------------------------------- slot row widget
type SlotRow = {
	Root: Frame,
	Box: TextButton,
	Value: TextLabel,
	Sub: TextLabel,
	Glow: UIStroke,
	Label: TextLabel,
}

local function buildSlotRow(parent: Instance, stat: string, index: number, mirrored: boolean, z: number): SlotRow
	local y = ROWS_Y + (index - 1) * (ROW_H + ROW_GAP)
	local root = frame(parent, "Slot_" .. stat, UDim2.fromOffset(300, ROW_H), UDim2.fromOffset(if mirrored then 690 else 10, y), z)
	local badge = statBadge(root, stat, 34, z + 1)
	badge.Position = if mirrored then UDim2.fromOffset(92, 9) else UDim2.fromOffset(172, 9)
	local label = text(root, string.upper(stat), 20, Color3.new(1, 1, 1), 3, if mirrored then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right, z + 1)
	place(label, if mirrored then 132 else 0, 4, 166, 26)
	local sub = text(root, "Please select…", 12, Theme.Color.TextMuted, 2, if mirrored then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right, z + 1)
	place(sub, if mirrored then 132 else 0, 29, 166, 16)

	-- Raised slab: dark lip 4px under the slot box
	local boxLip = Instance.new("Frame")
	boxLip.Name = "Lip"
	boxLip.BackgroundColor3 = Color3.fromRGB(17, 18, 23)
	boxLip.Position = if mirrored then UDim2.fromOffset(10, 4) else UDim2.fromOffset(214, 4)
	boxLip.Size = UDim2.fromOffset(76, ROW_H)
	boxLip.ZIndex = z + 1
	boxLip.Parent = root
	UIKit.Corner(boxLip, 10)
	local box = Instance.new("TextButton")
	box.Name = "Box"
	box.Text = ""
	box.AutoButtonColor = false
	box.BackgroundColor3 = Color3.fromRGB(82, 86, 100)
	box.Position = if mirrored then UDim2.fromOffset(10, 0) else UDim2.fromOffset(214, 0)
	box.Size = UDim2.fromOffset(76, ROW_H)
	box.ZIndex = z + 2
	box.Parent = root
	UIKit.Corner(box, 10)
	local st = Instance.new("UIStroke")
	st.Color = INK
	st.Thickness = 4
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = box
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 190))
	grad.Parent = box
	local boxShine = Instance.new("Frame")
	boxShine.Name = "Shine"
	boxShine.BackgroundColor3 = Color3.new(1, 1, 1)
	boxShine.Position = UDim2.fromOffset(4, 3)
	boxShine.Size = UDim2.new(1, -8, 0.42, 0)
	boxShine.ZIndex = z + 2
	boxShine.Parent = box
	UIKit.Corner(boxShine, 7)
	local bsg = Instance.new("UIGradient")
	bsg.Rotation = 90
	bsg.Transparency = NumberSequence.new(0.6, 0.95)
	bsg.Parent = boxShine
	local value = text(box, "+", 30, Color3.new(1, 1, 1), 3, nil, z + 3)
	value.Size = UDim2.fromScale(1, 1)
	local glow = Instance.new("UIStroke")
	glow.Name = "Glow"
	glow.Color = Color3.fromRGB(255, 230, 80)
	glow.Thickness = 0
	glow.Transparency = 0.1
	glow.Parent = root
	return { Root = root, Box = box, Value = value, Sub = sub, Glow = glow, Label = label }
end

---------------------------------------------------------------------------------------------------- MAIN
function MatchScreen.new(playerGui: PlayerGui, deps: Deps): Screen
	local localPlayer = Players.LocalPlayer

	local gui = Instance.new("ScreenGui")
	gui.Name = "IB_Match"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = playerGui

	local dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.fromRGB(12, 13, 18)
	dim.BackgroundTransparency = 0.35
	dim.ZIndex = 1
	dim.Parent = gui
	local dimGrad = Instance.new("UIGradient")
	dimGrad.Rotation = 90
	dimGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(0.5, 0.55),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	dimGrad.Parent = dim

	local canvas = frame(gui, "Canvas", UDim2.fromOffset(W, H), UDim2.fromScale(0.5, 0.5), 2)
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	local scale = Instance.new("UIScale")
	scale.Parent = canvas
	local function rescale()
		local cam = Workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(W, H)
		scale.Scale = math.clamp(math.min(vp.X / W, vp.Y / H) * 0.98, 0.45, 1.6)
	end
	rescale()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end

	local blur = Instance.new("BlurEffect")
	blur.Size = 0
	blur.Name = "IB_MatchBlur"

	-------------------------------------------------------------------- header (shared)
	local modeLbl = text(canvas, "SHOWDOWN MODE", 16, Theme.Color.TextMuted, 2, nil, 5)
	place(modeLbl, 300, 2, 400, 20)
	local title = text(canvas, GameConfig.GAME_TITLE, 44, Color3.new(1, 1, 1), 5, nil, 5)
	place(title, 200, 20, 600, 52)
	local timerLbl = text(canvas, "", 50, Color3.new(1, 1, 1), 5, nil, 5)
	place(timerLbl, 420, 70, 160, 54)
	local trendChip = Instance.new("Frame")
	trendChip.BackgroundColor3 = Theme.Color.Trending
	trendChip.Position = UDim2.fromOffset(350, 122)
	trendChip.Size = UDim2.fromOffset(300, 28)
	trendChip.ZIndex = 5
	trendChip.Parent = canvas
	UIKit.Corner(trendChip, 14)
	local tcs = Instance.new("UIStroke")
	tcs.Color = INK
	tcs.Thickness = 3
	tcs.Parent = trendChip
	local trendLbl = text(trendChip, "🔥 TRENDING: —", 16, Color3.new(1, 1, 1), 2, nil, 6)
	trendLbl.Size = UDim2.fromScale(1, 1)

	local leaveBtn = UIKit.Button({
		Color = "Red",
		Label = "LEAVE",
		Width = 96,
		Height = 44,
		TextSize = 18,
		Parent = canvas,
		ZIndex = 8,
		OnActivated = function()
			Remotes.GetEvent("TableAction"):FireServer({ Action = "LeaveTable" })
		end,
	})
	leaveBtn.Root.Position = UDim2.fromOffset(4, 4)

	-------------------------------------------------------------------- QUEUE view
	local queueView = frame(canvas, "Queue", UDim2.fromScale(1, 1), UDim2.new(), 4)
	local qTitle = text(queueView, "FINDING A RIVAL…", 40, Color3.fromRGB(255, 225, 80), 4, nil, 6)
	place(qTitle, 150, 220, 700, 50)
	local qSub = text(queueView, "A bot joins automatically if nobody sits down.", 18, Theme.Color.TextMuted, 2, nil, 6)
	place(qSub, 150, 272, 700, 24)
	local qCount = text(queueView, "", 70, Color3.new(1, 1, 1), 5, nil, 6)
	place(qCount, 400, 300, 200, 80)
	local playAi = UIKit.Button({
		Color = "Green",
		Label = "PLAY VS AI NOW",
		Icon = "🤖",
		Width = 300,
		Height = 60,
		Parent = queueView,
		ZIndex = 7,
		OnActivated = function()
			Remotes.GetEvent("TableAction"):FireServer({ Action = "PlayAINow" })
		end,
	})
	playAi.Root.Position = UDim2.fromOffset(350, 400)

	-------------------------------------------------------------------- DRAFT view
	local draftView = frame(canvas, "Draft", UDim2.fromScale(1, 1), UDim2.new(), 4)
	local mySlots: { [string]: SlotRow } = {}
	local oppSlots: { [string]: SlotRow } = {}
	for i, stat in ipairs(STATS) do
		mySlots[stat] = buildSlotRow(draftView, stat, i, false, 6)
		oppSlots[stat] = buildSlotRow(draftView, stat, i, true, 6)
	end
	local myName = text(draftView, "YOU", 18, Color3.fromRGB(120, 230, 255), 3, Enum.TextXAlignment.Right, 6)
	place(myName, 10, 128, 290, 24)
	local oppName = text(draftView, "RIVAL", 18, Color3.fromRGB(255, 140, 140), 3, Enum.TextXAlignment.Left, 6)
	place(oppName, 700, 128, 290, 24)

	local myCard = buildCard(draftView, 318, 10, false)
	local oppCard = buildCard(draftView, 506, 10, true)
	local vs = text(draftView, "VS", 56, Color3.fromRGB(255, 210, 50), 5, nil, 20)
	place(vs, 450, 236, 100, 70)
	vs.Rotation = -8

	-- FFA rival switcher
	local prevOpp = UIKit.Button({ Color = "Purple", Label = "◀", Width = 46, Height = 44, TextSize = 20, Parent = draftView, ZIndex = 12 })
	prevOpp.Root.Position = UDim2.fromOffset(640, 118)
	local nextOpp = UIKit.Button({ Color = "Purple", Label = "▶", Width = 46, Height = 44, TextSize = 20, Parent = draftView, ZIndex = 12 })
	nextOpp.Root.Position = UDim2.fromOffset(940, 118)

	local status = text(draftView, "", 26, Color3.new(1, 1, 1), 4, nil, 8)
	place(status, 150, 494, 700, 32)

	-- Action bar
	local bar = frame(draftView, "Actions", UDim2.fromOffset(760, 60), UDim2.fromOffset(120, 532), 10)
	local barLayout = Instance.new("UIListLayout")
	barLayout.FillDirection = Enum.FillDirection.Horizontal
	barLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	barLayout.Padding = UDim.new(0, 12)
	barLayout.SortOrder = Enum.SortOrder.LayoutOrder
	barLayout.Parent = bar

	local swapMode = false
	local swapFirst: string? = nil
	local stealMode = false

	local rerollBtn = UIKit.Button({
		Color = "Green",
		Label = "REROLL",
		Icon = "🎲",
		Width = 190,
		Height = 56,
		LayoutOrder = 1,
		Parent = bar,
		ZIndex = 11,
		OnActivated = function()
			Remotes.GetEvent("UsePowerup"):FireServer({ Powerup = "Reroll" })
		end,
	})
	local swapBtn = UIKit.Button({ Color = "Blue", Label = "SWAP", Icon = "🔀", Width = 170, Height = 56, LayoutOrder = 2, Parent = bar, ZIndex = 11 })
	local stealBtn = UIKit.Button({ Color = "Red", Label = "STEAL", Icon = "🦹", Width = 170, Height = 56, LayoutOrder = 3, Parent = bar, ZIndex = 11 })
	local readyBtn = UIKit.Button({
		Color = "Gold",
		Label = "READY!",
		Width = 170,
		Height = 56,
		LayoutOrder = 4,
		Parent = bar,
		ZIndex = 11,
		OnActivated = function()
			Remotes.GetEvent("TableAction"):FireServer({ Action = "ReadyShowdown" })
		end,
	})

	-------------------------------------------------------------------- SHOWDOWN view
	local sdView = frame(canvas, "Showdown", UDim2.fromScale(1, 1), UDim2.new(), 4)
	local sdMyName = text(sdView, "YOU", 24, Color3.fromRGB(120, 230, 255), 3, Enum.TextXAlignment.Left, 6)
	place(sdMyName, 40, 128, 300, 30)
	local sdMyPips = frame(sdView, "MyPips", UDim2.fromOffset(160, 30), UDim2.fromOffset(40, 158), 6)
	local sdOppName = text(sdView, "RIVAL", 24, Color3.fromRGB(255, 140, 140), 3, Enum.TextXAlignment.Right, 6)
	place(sdOppName, 660, 128, 300, 30)
	local sdOppPips = frame(sdView, "OppPips", UDim2.fromOffset(160, 30), UDim2.fromOffset(800, 158), 6)

	local function buildPips(holder: Frame, count: number, rightAlign: boolean): { Frame }
		for _, c in ipairs(holder:GetChildren()) do
			c:Destroy()
		end
		local pips = {}
		for i = 1, count do
			local p = Instance.new("Frame")
			p.Size = UDim2.fromOffset(28, 28)
			local idx = if rightAlign then (count - i) else (i - 1)
			p.Position = UDim2.fromOffset(if rightAlign then 160 - 28 - idx * 34 else idx * 34, 0)
			p.BackgroundColor3 = Color3.fromRGB(58, 62, 74)
			p.ZIndex = 7
			p.Parent = holder
			UIKit.Corner(p, 14)
			local s = Instance.new("UIStroke")
			s.Color = INK
			s.Thickness = 3
			s.Parent = p
			table.insert(pips, p)
		end
		return pips
	end
	local myPips = buildPips(sdMyPips, 3, false)
	local oppPips = buildPips(sdOppPips, 3, true)

	type SdRow = { Root: TextButton, Value: TextLabel, Mark: TextLabel, Stroke: UIStroke }
	local sdMine: { [string]: SdRow } = {}
	local sdOppCols: { { [string]: SdRow } } = {}
	local sdOppHolder = frame(sdView, "OppGrid", UDim2.fromOffset(340, 380), UDim2.fromOffset(620, 196), 6)

	local function sdRow(parent: Instance, stat: string, i: number, x: number, w: number, showName: boolean, z: number): SdRow
		local rowLip = Instance.new("Frame")
		rowLip.Name = "Lip_" .. stat
		rowLip.BackgroundColor3 = Color3.fromRGB(17, 18, 23)
		rowLip.Position = UDim2.fromOffset(x, (i - 1) * 62 + 4)
		rowLip.Size = UDim2.fromOffset(w, 54)
		rowLip.ZIndex = z - 1
		rowLip.Parent = parent
		UIKit.Corner(rowLip, 12)
		local b = Instance.new("TextButton")
		b.Name = "Row_" .. stat
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundColor3 = Color3.fromRGB(60, 64, 76)
		b.Position = UDim2.fromOffset(x, (i - 1) * 62)
		b.Size = UDim2.fromOffset(w, 54)
		b.ZIndex = z
		b.Parent = parent
		UIKit.Corner(b, 12)
		local st = Instance.new("UIStroke")
		st.Color = INK
		st.Thickness = 4
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = b
		if showName then
			local badge = statBadge(b, stat, 36, z + 1)
			badge.Position = UDim2.fromOffset(9, 9)
			local nm = text(b, string.upper(stat), 20, Color3.new(1, 1, 1), 3, Enum.TextXAlignment.Left, z + 1)
			place(nm, 54, 0, w - 140, 54)
		end
		local v = text(b, "0", if showName then 30 else 26, Color3.new(1, 1, 1), 3, if showName then Enum.TextXAlignment.Right else nil, z + 1)
		place(v, if showName then w - 86 else 0, 0, if showName then 76 else w, 54)
		local mark = text(b, "", 15, Color3.new(1, 1, 1), 2, nil, z + 3)
		place(mark, if showName then w - 150 else 2, if showName then 15 else 2, 58, 24)
		mark.BackgroundTransparency = 1
		UIKit.Corner(mark, 8)
		return { Root = b, Value = v, Mark = mark, Stroke = st }
	end

	local sdMyHolder = frame(sdView, "MyGrid", UDim2.fromOffset(340, 380), UDim2.fromOffset(40, 196), 6)
	for i, stat in ipairs(STATS) do
		sdMine[stat] = sdRow(sdMyHolder, stat, i, 0, 340, true, 7)
	end

	-- centre clash area
	local clash = frame(sdView, "Clash", UDim2.fromOffset(220, 380), UDim2.fromOffset(390, 196), 8)
	local clashStat = text(clash, "", 26, Color3.new(1, 1, 1), 4, nil, 9)
	place(clashStat, 0, 10, 220, 34)
	local clashMine = text(clash, "", 54, Color3.fromRGB(120, 230, 255), 5, nil, 9)
	place(clashMine, 0, 70, 220, 64)
	local clashVs = text(clash, "", 22, Theme.Color.TextMuted, 3, nil, 9)
	place(clashVs, 0, 134, 220, 28)
	local clashOpp = text(clash, "", 54, Color3.fromRGB(255, 140, 140), 5, nil, 9)
	place(clashOpp, 0, 162, 220, 64)
	local clashResult = text(clash, "", 28, Color3.fromRGB(255, 225, 80), 4, nil, 10)
	place(clashResult, -40, 238, 300, 40)
	local pickerLbl = text(clash, "", 20, Color3.new(1, 1, 1), 3, nil, 9)
	place(pickerLbl, -40, 290, 300, 50)
	pickerLbl.TextWrapped = true
	local pickTrack = Instance.new("Frame")
	pickTrack.BackgroundColor3 = Color3.fromRGB(26, 28, 34)
	pickTrack.Position = UDim2.fromOffset(10, 346)
	pickTrack.Size = UDim2.fromOffset(200, 14)
	pickTrack.ZIndex = 9
	pickTrack.Parent = clash
	UIKit.Corner(pickTrack, 7)
	local pickFill = Instance.new("Frame")
	pickFill.BackgroundColor3 = Color3.fromRGB(255, 210, 50)
	pickFill.Size = UDim2.fromScale(1, 1)
	pickFill.ZIndex = 10
	pickFill.Parent = pickTrack
	UIKit.Corner(pickFill, 7)

	-------------------------------------------------------------------- RESULTS view
	local resView = frame(canvas, "Results", UDim2.fromScale(1, 1), UDim2.new(), 4)
	local resBanner = text(resView, "VICTORY!", 84, Color3.fromRGB(255, 225, 60), 6, nil, 8)
	place(resBanner, 100, 120, 800, 100)
	local resSub = text(resView, "", 22, Color3.new(1, 1, 1), 3, nil, 8)
	place(resSub, 100, 216, 800, 30)
	local rewardRow = frame(resView, "Rewards", UDim2.fromOffset(700, 90), UDim2.fromOffset(150, 262), 8)
	local function rewardChip(i: number, color: Color3, label: string): TextLabel
		local chip = Instance.new("Frame")
		chip.BackgroundColor3 = Color3.fromRGB(48, 52, 62)
		chip.Position = UDim2.fromOffset((i - 1) * 236, 0)
		chip.Size = UDim2.fromOffset(220, 86)
		chip.ZIndex = 8
		chip.Parent = rewardRow
		UIKit.Corner(chip, 16)
		local s = Instance.new("UIStroke")
		s.Color = INK
		s.Thickness = 4
		s.Parent = chip
		local cap = text(chip, label, 16, Theme.Color.TextMuted, 2, nil, 9)
		place(cap, 0, 6, 220, 20)
		local v = text(chip, "+0", 40, color, 4, nil, 9)
		place(v, 0, 28, 220, 50)
		return v
	end
	local resCash = rewardChip(1, Color3.fromRGB(91, 255, 107), "CASH")
	local resTrophy = rewardChip(2, Color3.fromRGB(255, 205, 50), "TROPHIES")
	local resXP = rewardChip(3, Color3.fromRGB(120, 200, 255), "XP")
	local nextGoal = text(resView, "", 18, Theme.Color.TextMuted, 2, nil, 8)
	place(nextGoal, 150, 362, 700, 24)
	local goalBar = UIKit.NewProgressBar(resView, UDim2.fromOffset(500, 18), UDim2.fromOffset(250, 390))
	local recap = text(resView, "", 16, Color3.new(1, 1, 1), 2, nil, 8)
	place(recap, 100, 418, 800, 40)
	recap.TextWrapped = true
	local resButtons = frame(resView, "Buttons", UDim2.fromOffset(700, 64), UDim2.fromOffset(150, 470), 9)
	local rbl = Instance.new("UIListLayout")
	rbl.FillDirection = Enum.FillDirection.Horizontal
	rbl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rbl.Padding = UDim.new(0, 16)
	rbl.Parent = resButtons
	local redemptionBtn = UIKit.Button({
		Color = "Purple",
		Label = "SAVE STREAK (FREE)",
		Width = 250,
		Height = 60,
		Parent = resButtons,
		ZIndex = 10,
		OnActivated = function()
			Remotes.GetEvent("TableAction"):FireServer({ Action = "StreakChoice", Choice = "FreeBotRedemption" })
		end,
	})
	UIKit.Button({
		Color = "Green",
		Label = "PLAY AGAIN",
		Icon = "⚔️",
		Width = 230,
		Height = 60,
		Parent = resButtons,
		ZIndex = 10,
		OnActivated = function()
			Remotes.GetEvent("TableAction"):FireServer({ Action = "QuickJoin1v1" })
		end,
	})
	local lobbyBtn = UIKit.Button({ Color = "Blue", Label = "LOBBY", Width = 170, Height = 60, Parent = resButtons, ZIndex = 10 })

	-- Big centre flash for rare reveals
	local screenFlash = Instance.new("Frame")
	screenFlash.Name = "ScreenFlash"
	screenFlash.Size = UDim2.fromScale(1, 1)
	screenFlash.BackgroundColor3 = Color3.new(1, 1, 1)
	screenFlash.BackgroundTransparency = 1
	screenFlash.ZIndex = 50
	screenFlash.Parent = gui

	-------------------------------------------------------------------- state
	local active = false
	local view = ""
	local current: any = nil -- last draft state
	local mySeatId = ""
	local focusedOpp = 1
	local displayedCardKey = ""
	local reeling = false
	local sdState: any = nil
	local lastResult: any = nil
	local lastRewards: any = nil

	local function setView(name: string)
		view = name
		queueView.Visible = name == "Queue"
		draftView.Visible = name == "Draft"
		sdView.Visible = name == "Showdown"
		resView.Visible = name == "Results"
		trendChip.Visible = name == "Draft" or name == "Showdown"
		timerLbl.Visible = name == "Draft" or name == "Queue"
		leaveBtn.Root.Visible = name ~= "Results"
		modeLbl.Visible = name ~= "Results"
		title.Visible = name ~= "Results"
	end

	local function show()
		if active then
			return
		end
		active = true
		gui.Enabled = true
		deps.OnShow()
		local cam = Workspace.CurrentCamera
		if cam then
			blur.Parent = cam
			tween(blur, 0.3, { Size = 14 })
		end
		canvas.Position = UDim2.new(0.5, 0, 0.56, 0)
		tween(canvas, 0.35, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Back)
	end

	local function hide()
		if not active then
			return
		end
		active = false
		gui.Enabled = false
		blur.Size = 0
		blur.Parent = nil
		current = nil
		sdState = nil
		displayedCardKey = ""
		swapMode, stealMode, swapFirst = false, false, nil
		deps.OnExit()
	end
	lobbyBtn.Activated:Connect(hide)

	local function flashScreen(color: Color3, strength: number, seconds: number)
		screenFlash.BackgroundColor3 = color
		screenFlash.BackgroundTransparency = 1 - strength
		tween(screenFlash, seconds, { BackgroundTransparency = 1 })
	end

	local function seatsById(state: any): { [string]: any }
		local m = {}
		for _, s in ipairs(state.Seats or {}) do
			m[s.SeatId] = s
		end
		return m
	end

	local function rivals(state: any): { any }
		local list = {}
		for _, s in ipairs(state.Seats or {}) do
			if s.SeatId ~= state.MySeatId then
				table.insert(list, s)
			end
		end
		return list
	end

	-------------------------------------------------------------------- draft rendering
	local function myCurrentCard(state: any): any
		local me = seatsById(state)[state.MySeatId]
		return me and me.CurrentCard
	end

	local function bestOpenFor(state: any, card: any): string?
		local me = seatsById(state)[state.MySeatId]
		if not me or not card then
			return nil
		end
		local best, bestV = nil, -1
		for _, stat in ipairs(STATS) do
			if not me.Slots[stat] then
				local v = (card.Stats[stat] or 0) + (if stat == state.TrendingCategory then 6 else 0)
				if v > bestV then
					best, bestV = stat, v
				end
			end
		end
		return best
	end

	local function paintSlots(state: any)
		local me = seatsById(state)[state.MySeatId]
		local rivalList = rivals(state)
		focusedOpp = math.clamp(focusedOpp, 1, math.max(1, #rivalList))
		local opp = rivalList[focusedOpp]
		local card = myCurrentCard(state)
		local best = if state.Phase == "Drafting" and not state.SelectedSlot and not reeling then bestOpenFor(state, card) else nil

		for _, stat in ipairs(STATS) do
			local row = mySlots[stat]
			local filled = me and me.Slots[stat]
			local trending = stat == state.TrendingCategory
			row.Label.Text = string.upper(stat) .. (if trending then " 🔥x2" else "")
			row.Glow.Thickness = 0
			if filled then
				row.Value.Text = tostring(filled.Value)
				row.Value.TextColor3 = Color3.new(1, 1, 1)
				row.Sub.Text = nameOf(filled.Id)
				row.Box.BackgroundColor3 = statColor(stat):Lerp(Color3.new(0, 0, 0), 0.25)
				if swapMode then
					row.Glow.Thickness = if swapFirst == stat then 5 else 2
					row.Glow.Color = Color3.fromRGB(80, 200, 255)
				end
			elseif state.SelectedSlot == stat and card then
				row.Value.Text = "🔒" .. tostring(card.Stats[stat] or 0)
				row.Value.TextColor3 = Color3.fromRGB(255, 230, 80)
				row.Sub.Text = "Locking " .. nameOf(card.Id)
				row.Box.BackgroundColor3 = Color3.fromRGB(110, 90, 30)
			elseif card and state.Phase == "Drafting" and not state.SelectedSlot and not reeling then
				local v = card.Stats[stat] or 0
				row.Value.Text = "+" .. tostring(v)
				row.Value.TextColor3 = if v >= 80 then Color3.fromRGB(120, 255, 140) elseif v >= 55 then Color3.new(1, 1, 1) else Color3.fromRGB(255, 160, 160)
				row.Sub.Text = if stat == best then "★ BEST PICK" else "Tap to keep " .. tostring(v)
				row.Box.BackgroundColor3 = Color3.fromRGB(96, 102, 118)
				if stat == best then
					row.Glow.Thickness = 4
					row.Glow.Color = Color3.fromRGB(255, 230, 80)
				end
			else
				row.Value.Text = "+"
				row.Value.TextColor3 = Color3.new(1, 1, 1)
				row.Sub.Text = "Please select…"
				row.Box.BackgroundColor3 = Color3.fromRGB(82, 86, 100)
			end

			local orow = oppSlots[stat]
			local ofilled = opp and opp.Slots[stat]
			orow.Label.Text = string.upper(stat)
			orow.Glow.Thickness = 0
			if ofilled then
				orow.Value.Text = tostring(ofilled.Value)
				orow.Sub.Text = nameOf(ofilled.Id)
				orow.Box.BackgroundColor3 = statColor(stat):Lerp(Color3.new(0, 0, 0), 0.35)
				if stealMode and me and me.Slots[stat] and not opp.StealShielded then
					orow.Glow.Thickness = 3
					orow.Glow.Color = Color3.fromRGB(255, 80, 80)
				end
			else
				orow.Value.Text = "?"
				orow.Sub.Text = "Waiting…"
				orow.Box.BackgroundColor3 = Color3.fromRGB(82, 86, 100)
			end
		end
		oppName.Text = if opp then (opp.DisplayName .. (if opp.IsBot then " 🤖" else "")) else "RIVAL"
		prevOpp.Root.Visible = #rivalList > 1
		nextOpp.Root.Visible = #rivalList > 1
		if opp then
			setCardIdentity(oppCard, if opp.CurrentCard then opp.CurrentCard.Id else nil)
			setCardStats(oppCard, if opp.CurrentCard then opp.CurrentCard.Stats else nil, false)
		end
	end

	local function revealFx(card: Card, rarity: string)
		local rank = RARITY_RANK[rarity] or 1
		local color = (Theme.Rarity :: any)[rarity] or Color3.new(1, 1, 1)
		card.Portrait:SetSilhouette(false)
		card.Flash.BackgroundColor3 = color
		card.Flash.BackgroundTransparency = 0
		tween(card.Flash, 0.45 + rank * 0.08, { BackgroundTransparency = 1 })
		pop(card.Root, 1 + rank * 0.05, 0.3 + rank * 0.03)
		if rank >= 6 then
			UIKit.Play("RevealMythic")
			flashScreen(color, 0.75, 0.9)
			shake(canvas, 10, 0.5)
		elseif rank >= 5 then
			UIKit.Play("RevealMythic")
			flashScreen(color, 0.6, 0.8)
			shake(canvas, 8, 0.45)
		elseif rank >= 4 then
			UIKit.Play("RevealLegendary")
			flashScreen(color, 0.45, 0.6)
			shake(canvas, 5, 0.3)
		elseif rank >= 3 then
			UIKit.Play("RevealRare")
			flashScreen(color, 0.2, 0.35)
		elseif rank >= 2 then
			UIKit.Play("RevealRare")
		else
			UIKit.Play("Reveal")
		end
	end

	local allIds: { string } = {}
	for id in pairs(StreamerPublicConfig.ROSTER) do
		table.insert(allIds, id)
	end

	local function playReel(card: any, isNew: boolean, short: boolean)
		reeling = true
		local rarity = rarityOf(card.Id)
		local rank = RARITY_RANK[rarity] or 1
		local anim = GameConfig.ANIM
		local duration = if rank >= 5 then anim.ReelSecondsLegendary + 0.3 elseif rank >= 4 then anim.ReelSecondsLegendary elseif rank >= 3 then anim.ReelSecondsRare else anim.ReelSeconds
		if short then
			duration *= 0.6
		end
		myCard.NewBadge.Visible = false
		setCardStats(myCard, nil, false)
		status.Text = "ROLLING…"
		UIKit.Play("RollStart")
		myCard.Portrait:SetSilhouette(true)
		task.wait(0.2)
		myCard.Portrait:SetSilhouette(false)
		local t0 = os.clock()
		local interval = 0.05
		while os.clock() - t0 < duration do
			local id = allIds[math.random(1, #allIds)]
			setCardIdentity(myCard, id)
			UIKit.Play("ReelTick")
			task.wait(interval)
			local k = (os.clock() - t0) / duration
			interval = 0.05 + k * k * 0.18
			if rank >= 4 and k > 0.7 then
				-- anticipation: the frame starts glowing in the real rarity colour
				myCard.Stroke.Color = (Theme.Rarity :: any)[rarity]
				myCard.Stroke.Thickness = 5 + math.sin(os.clock() * 30) * 2
			end
		end
		myCard.Stroke.Thickness = 5
		if rank >= 4 then
			myCard.Portrait:SetSilhouette(true)
			task.wait(0.25)
		end
		setCardIdentity(myCard, card.Id)
		revealFx(myCard, rarity)
		setCardStats(myCard, card.Stats, true)
		myCard.NewBadge.Visible = isNew
		if isNew then
			pop(myCard.NewBadge, 1.6, 0.4)
		end
		task.wait(0.35)
		reeling = false
	end

	local function renderActions(state: any)
		local p = state.Powerups or {}
		local drafting = state.Phase == "Drafting"
		local last = state.Phase == "LastChance"
		rerollBtn.Root.Visible = drafting
		rerollBtn:SetCount("x" .. tostring(p.Reroll or 0))
		rerollBtn:SetEnabled((p.Reroll or 0) > 0 and myCurrentCard(state) ~= nil and not state.SelectedSlot and not reeling)
		swapBtn.Root.Visible = drafting or last
		swapBtn:SetCount("x" .. tostring(p.Swap or 0))
		swapBtn:SetEnabled((p.Swap or 0) > 0)
		swapBtn:SetLabel(if swapMode then "CANCEL" else "SWAP")
		stealBtn.Root.Visible = last
		stealBtn:SetCount("x" .. tostring(p.Steal or 0))
		stealBtn:SetEnabled((p.Steal or 0) > 0)
		stealBtn:SetLabel(if stealMode then "CANCEL" else "STEAL")
		readyBtn.Root.Visible = last
		local me = seatsById(state)[state.MySeatId]
		readyBtn:SetEnabled(not (me and me.Ready))
	end

	local function renderDraft(state: any)
		setView("Draft")
		modeLbl.Text = string.format(
			"%s · %s",
			if state.Mode == "ArenaAutoBattle" then "ARENA MODE" else "SHOWDOWN MODE",
			if (state.MaxSeats or 2) >= 4 then "4-PLAYER" else "1v1"
		)
		trendLbl.Text = string.format(
			"🔥 TRENDING: %s (%s)",
			string.upper(state.TrendingCategory or "—"),
			if state.Mode == "ArenaAutoBattle" then "x2 EFFECT" else "x2 POINTS"
		)
		local me = seatsById(state)[state.MySeatId]
		myName.Text = (me and me.DisplayName or "YOU") .. " (YOU)"

		if state.Phase == "Trending" then
			timerLbl.Text = ""
			status.Text = "🔥 " .. string.upper(state.TrendingCategory) .. " is TRENDING this match!"
			pop(trendChip, 1.4, 0.4)
			setCardIdentity(myCard, nil)
			setCardStats(myCard, nil, false)
		elseif state.Phase == "Drafting" then
			timerLbl.Text = tostring(state.TimeRemaining or 0)
			if (state.TimeRemaining or 0) <= 5 then
				timerLbl.TextColor3 = Color3.fromRGB(255, 90, 90)
				UIKit.Play("Countdown")
			else
				timerLbl.TextColor3 = Color3.new(1, 1, 1)
			end
			local card = myCurrentCard(state)
			local key = if card then (tostring(state.Round) .. ":" .. card.Id .. ":" .. tostring(card.Stats.Popularity)) else ""
			if card and key ~= displayedCardKey then
				local rerolled = displayedCardKey ~= "" and string.split(displayedCardKey, ":")[1] == tostring(state.Round)
				displayedCardKey = key
				task.spawn(function()
					playReel(card, state.IsCurrentCardNew == true, rerolled)
					if current then
						paintSlots(current)
						renderActions(current)
						if not current.SelectedSlot then
							status.Text = string.format("SPIN %d/6 · TAP A SLOT TO KEEP A STAT", current.Round or 1)
						end
					end
				end)
			elseif not reeling then
				if state.SelectedSlot then
					status.Text = "LOCKED IN! Waiting for rivals…"
				elseif card then
					status.Text = string.format("SPIN %d/6 · TAP A SLOT TO KEEP A STAT", state.Round or 1)
				else
					status.Text = "Waiting…"
				end
			end
		elseif state.Phase == "LastChance" then
			timerLbl.Text = tostring(state.TimeRemaining or 0)
			status.Text = "LAST CHANCE! Swap slots, steal, or hit READY"
			setCardIdentity(myCard, nil)
			setCardStats(myCard, nil, false)
			myCard.NewBadge.Visible = false
		elseif state.Phase == "Battle" then
			timerLbl.Text = ""
			status.Text = if state.Mode == "ArenaAutoBattle" then "⚔️ TO THE ARENA!" else "⚔️ SHOWDOWN TIME!"
			swapMode, stealMode = false, false
		end
		paintSlots(state)
		renderActions(state)
	end

	-- Slot taps
	for _, stat in ipairs(STATS) do
		mySlots[stat].Box.Activated:Connect(function()
			if not current then
				return
			end
			local me = seatsById(current)[current.MySeatId]
			if swapMode then
				if me and me.Slots[stat] then
					if not swapFirst then
						swapFirst = stat
						UIKit.Play("Click")
					elseif swapFirst ~= stat then
						Remotes.GetEvent("UsePowerup"):FireServer({ Powerup = "Swap", SlotA = swapFirst, SlotB = stat })
						swapFirst = nil
						swapMode = false
						UIKit.Play("Lock")
					end
					paintSlots(current)
					renderActions(current)
				end
				return
			end
			if current.Phase ~= "Drafting" or reeling or current.SelectedSlot then
				return
			end
			if me and not me.Slots[stat] and myCurrentCard(current) then
				Remotes.GetEvent("TableAction"):FireServer({ Action = "SelectSlot", StatKey = stat })
				UIKit.Play("Lock")
				pop(mySlots[stat].Box, 1.3, 0.25)
			else
				UIKit.Play("Deny")
			end
		end)
		oppSlots[stat].Box.Activated:Connect(function()
			if not current or not stealMode then
				return
			end
			local opp = rivals(current)[focusedOpp]
			if opp then
				Remotes.GetEvent("UsePowerup"):FireServer({ Powerup = "Steal", TargetSeatId = opp.SeatId, StatKey = stat })
				stealMode = false
				UIKit.Play("Lock")
				paintSlots(current)
				renderActions(current)
			end
		end)
	end
	swapBtn.Activated:Connect(function()
		swapMode = not swapMode
		swapFirst = nil
		stealMode = false
		if current then
			if swapMode then
				status.Text = "SWAP: tap two of your filled slots"
			end
			paintSlots(current)
			renderActions(current)
		end
	end)
	stealBtn.Activated:Connect(function()
		stealMode = not stealMode
		swapMode = false
		if current then
			if stealMode then
				status.Text = "STEAL: tap a rival slot to trade it for yours"
			end
			paintSlots(current)
			renderActions(current)
		end
	end)
	prevOpp.Activated:Connect(function()
		focusedOpp -= 1
		if focusedOpp < 1 and current then
			focusedOpp = #rivals(current)
		end
		if current then
			paintSlots(current)
		end
	end)
	nextOpp.Activated:Connect(function()
		focusedOpp += 1
		if current and focusedOpp > #rivals(current) then
			focusedOpp = 1
		end
		if current then
			paintSlots(current)
		end
	end)

	-------------------------------------------------------------------- showdown rendering
	local function rebuildOppGrid(s: any)
		for _, c in ipairs(sdOppHolder:GetChildren()) do
			c:Destroy()
		end
		sdOppCols = {}
		local opps = {}
		for _, id in ipairs(s.SeatIds) do
			if id ~= s.MySeatId then
				table.insert(opps, id)
			end
		end
		local n = #opps
		local colW = math.floor((340 - (n - 1) * 8) / n)
		for ci, id in ipairs(opps) do
			local col = {}
			for i, stat in ipairs(STATS) do
				col[stat] = sdRow(sdOppHolder, stat, i, (ci - 1) * (colW + 8), colW, n == 1, 7)
				col[stat].Root:SetAttribute("SeatId", id)
			end
			table.insert(sdOppCols, col)
		end
		return opps
	end

	local sdOpps: { string } = {}
	local outcomes: { [string]: string } = {} -- stat -> "W" | "L" | "T" (from my point of view)
	local pickTween: Tween? = nil
	local pickToken = 0

	local function paintShowdown(s: any)
		local names = {}
		if current then
			for _, seat in ipairs(current.Seats or {}) do
				names[seat.SeatId] = seat.DisplayName
			end
		end
		sdMyName.Text = (names[s.MySeatId] or localPlayer.DisplayName) .. " (YOU)"
		if #sdOpps == 1 then
			sdOppName.Text = names[sdOpps[1]] or "RIVAL"
		else
			local list = {}
			for _, id in ipairs(sdOpps) do
				table.insert(list, string.format("%s %d", string.sub(names[id] or "?", 1, 8), s.Points[id] or 0))
			end
			sdOppName.Text = table.concat(list, " · ")
		end
		trendLbl.Text = string.format("🔥 TRENDING: %s (x2 POINTS)", string.upper(s.Trending or "—"))
		local myVals = s.Values[s.MySeatId] or {}
		for _, stat in ipairs(STATS) do
			local row = sdMine[stat]
			row.Value.Text = tostring(myVals[stat] or 0)
			local used = s.Used and s.Used[stat]
			local outcome = outcomes[stat]
			row.Root.BackgroundColor3 = if outcome == "W"
				then Color3.fromRGB(30, 110, 70)
				elseif outcome == "L" then Color3.fromRGB(120, 36, 50)
				elseif used then Color3.fromRGB(46, 49, 58)
				else Color3.fromRGB(60, 64, 76)
			row.Root.BackgroundTransparency = if used then 0.25 else 0
			row.Value.TextTransparency = if used then 0.35 else 0
			row.Mark.Text = if outcome == "W" then "WON" elseif outcome == "L" then "LOST" elseif outcome == "T" then "TIE" else ""
			row.Mark.BackgroundTransparency = if outcome then 0 else 1
			row.Mark.BackgroundColor3 = if outcome == "W"
				then Color3.fromRGB(47, 214, 114)
				elseif outcome == "L" then Color3.fromRGB(255, 61, 99)
				else Color3.fromRGB(110, 100, 168)
			row.Stroke.Color = if stat == s.Trending then Theme.Color.Trending else INK
			for ci, col in ipairs(sdOppCols) do
				local vals = s.Values[sdOpps[ci]] or {}
				col[stat].Value.Text = tostring(vals[stat] or 0)
				col[stat].Root.BackgroundColor3 = if outcome == "L"
					then Color3.fromRGB(30, 110, 70)
					elseif outcome == "W" then Color3.fromRGB(120, 36, 50)
					elseif used then Color3.fromRGB(46, 49, 58)
					else Color3.fromRGB(78, 50, 58)
				col[stat].Root.BackgroundTransparency = if used then 0.25 else 0
				col[stat].Value.TextTransparency = if used then 0.35 else 0
				col[stat].Stroke.Color = if stat == s.Trending then Theme.Color.Trending else INK
			end
		end
		-- pips
		local mine = s.Points[s.MySeatId] or 0
		local theirs = 0
		for _, id in ipairs(sdOpps) do
			theirs = math.max(theirs, s.Points[id] or 0)
		end
		for i, p in ipairs(myPips) do
			p.BackgroundColor3 = if i <= mine then Color3.fromRGB(80, 220, 255) else Color3.fromRGB(58, 62, 74)
		end
		for i, p in ipairs(oppPips) do
			p.BackgroundColor3 = if i <= theirs then Color3.fromRGB(255, 100, 110) else Color3.fromRGB(58, 62, 74)
		end
	end

	local function onPick(s: any)
		pickToken += 1
		local token = pickToken
		local isMine = s.Picker == s.MySeatId
		clashStat.Text = "ROUND " .. tostring((s.Round or 0) + 1)
		clashMine.Text, clashOpp.Text, clashVs.Text, clashResult.Text = "", "", "", ""
		local pickerName = "Rival"
		if current then
			for _, seat in ipairs(current.Seats or {}) do
				if seat.SeatId == s.Picker then
					pickerName = seat.DisplayName
				end
			end
		end
		pickerLbl.Text = if isMine then "YOUR PICK!\nTap your strongest stat" else (pickerName .. " is picking…")
		pickerLbl.TextColor3 = if isMine then Color3.fromRGB(255, 225, 80) else Color3.new(1, 1, 1)
		if isMine then
			pop(pickerLbl, 1.3, 0.3)
			UIKit.Play("Open")
		end
		pickFill.Size = UDim2.fromScale(1, 1)
		pickTween = tween(pickFill, s.PickSeconds or 8, { Size = UDim2.fromScale(0, 1) }, Enum.EasingStyle.Linear)
		for _, stat in ipairs(STATS) do
			local row = sdMine[stat]
			local available = table.find(s.Available or {}, stat) ~= nil
			row.Root.AutoButtonColor = isMine and available
			if isMine and available then
				row.Stroke.Color = Color3.fromRGB(255, 225, 80)
				task.spawn(function()
					while pickToken == token and row.Stroke.Parent do
						row.Stroke.Thickness = 4 + (math.sin(os.clock() * 8) + 1) * 1.5
						task.wait()
					end
					row.Stroke.Thickness = 4
				end)
			end
		end
	end

	for _, stat in ipairs(STATS) do
		sdMine[stat].Root.Activated:Connect(function()
			if not sdState or sdState.Phase ~= "Pick" or sdState.Picker ~= sdState.MySeatId then
				return
			end
			if not table.find(sdState.Available or {}, stat) then
				UIKit.Play("Deny")
				return
			end
			Remotes.GetEvent("TableAction"):FireServer({ Action = "PickStat", StatKey = stat })
			UIKit.Play("Lock")
			pop(sdMine[stat].Root, 1.15, 0.25)
			pickerLbl.Text = "You picked " .. string.upper(stat) .. "!"
		end)
	end

	local function onReveal(s: any)
		pickToken += 1
		local r = s.Result
		local stat = r.Stat
		clashStat.Text = string.upper(stat) .. (if r.IsTrending then " 🔥x2" else "")
		clashStat.TextColor3 = statColor(stat)
		pop(clashStat, 1.5, 0.3)
		pickerLbl.Text = ""
		if pickTween then
			pickTween:Cancel()
		end
		pickFill.Size = UDim2.fromScale(0, 1)
		local mine = r.Values[s.MySeatId] or 0
		local best, bestId = -1, nil
		for _, id in ipairs(sdOpps) do
			if (r.Values[id] or 0) > best then
				best, bestId = r.Values[id] or 0, id
			end
		end
		local _ = bestId
		clashVs.Text = "VS"
		clashMine.TextColor3 = Color3.fromRGB(120, 230, 255)
		clashOpp.TextColor3 = Color3.fromRGB(255, 140, 140)
		UIKit.CountUp(clashMine, 0, mine, 0.7)
		UIKit.CountUp(clashOpp, 0, best, 0.7)
		-- highlight rows
		sdMine[stat].Root.BackgroundColor3 = statColor(stat):Lerp(Color3.new(0, 0, 0), 0.2)
		for _, col in ipairs(sdOppCols) do
			col[stat].Root.BackgroundColor3 = statColor(stat):Lerp(Color3.new(0, 0, 0), 0.35)
		end
		task.delay(0.85, function()
			local iWon = table.find(r.Winners, s.MySeatId) ~= nil
			local tie = #r.Winners == 0
			if tie then
				clashResult.Text = "TIE! No points"
				clashResult.TextColor3 = Color3.new(1, 1, 1)
				UIKit.Play("Click")
				outcomes[stat] = "T"
			elseif iWon then
				clashResult.Text = string.format("+%d YOU!%s", r.Points, if r.IsTrending then " 🔥" else "")
				clashResult.TextColor3 = Color3.fromRGB(120, 255, 140)
				pop(clashMine, 1.6, 0.4)
				UIKit.Play("StatWin")
				outcomes[stat] = "W"
			else
				local wName = "RIVAL"
				if current then
					for _, seat in ipairs(current.Seats or {}) do
						if seat.SeatId == r.Winners[1] then
							wName = string.upper(seat.DisplayName)
						end
					end
				end
				clashResult.Text = string.format("+%d %s", r.Points, wName)
				clashResult.TextColor3 = Color3.fromRGB(255, 120, 120)
				pop(clashOpp, 1.6, 0.4)
				shake(clashMine, 6, 0.3)
				UIKit.Play("StatLose")
				outcomes[stat] = "L"
			end
			pop(clashResult, 1.4, 0.3)
			sdState.Points = r.PointsAfter
			paintShowdown(sdState)
		end)
	end

	-------------------------------------------------------------------- results
	local function nextWinRoadGoal(trophies: number): (any, number)
		local prev = 0
		for _, r in ipairs(GameConfig.WIN_ROAD) do
			if trophies < r.Trophies then
				return r, prev
			end
			prev = r.Trophies
		end
		return nil, prev
	end

	local function paintRewards()
		local r = lastRewards
		if not r then
			resCash.Text, resTrophy.Text, resXP.Text = "…", "…", "…"
			return
		end
		UIKit.CountUp(resCash, 0, r.Cash or 0, 0.8, "+$%d")
		UIKit.CountUp(resTrophy, 0, r.Trophies or 0, 0.8, "+%d")
		UIKit.CountUp(resXP, 0, r.XP or 0, 0.8, "+%d")
		UIKit.Play("Cash")
		local profile = deps.GetProfile() or {}
		local trophies = profile.Trophies or 0
		local goal, prev = nextWinRoadGoal(trophies)
		if goal then
			local claimable = 0
			for _, wr in ipairs(GameConfig.WIN_ROAD) do
				if trophies >= wr.Trophies and not (profile.WinRoadClaimed or {})[tostring(wr.Trophies)] then
					claimable += 1
				end
			end
			nextGoal.Text = if claimable > 0
				then string.format("🎁 %d WIN ROAD reward%s ready to claim!  Next: %s at %d 🏆", claimable, if claimable == 1 then "" else "s", goal.Label, goal.Trophies)
				else string.format("NEXT WIN ROAD: %s at %d 🏆 (%d to go)", goal.Label, goal.Trophies, goal.Trophies - trophies)
			goalBar:Set((trophies - prev) / math.max(1, goal.Trophies - prev))
		else
			nextGoal.Text = "WIN ROAD COMPLETE! You're an Internet Legend."
			goalBar:Set(1)
		end
		redemptionBtn.Root.Visible = (profile.PendingBrokenStreak or 0) >= 5 and not profile.RedemptionUsedThisRun
	end

	local function showResults(result: any)
		setView("Results")
		local won = result.Winner == mySeatId or (result.Placements and result.Placements[1] == mySeatId)
		local myPlace = 1
		for i, id in ipairs(result.Placements or {}) do
			if id == mySeatId then
				myPlace = i
			end
		end
		if won then
			resBanner.Text = "VICTORY!"
			resBanner.TextColor3 = Color3.fromRGB(255, 225, 60)
			UIKit.Play("Victory")
			flashScreen(Color3.fromRGB(255, 225, 60), 0.4, 0.8)
		elseif myPlace == 2 and #(result.Placements or {}) >= 4 then
			resBanner.Text = "2ND PLACE!"
			resBanner.TextColor3 = Color3.fromRGB(180, 220, 255)
			UIKit.Play("Trophy")
		else
			resBanner.Text = "DEFEAT"
			resBanner.TextColor3 = Color3.fromRGB(255, 110, 120)
			UIKit.Play("Defeat")
		end
		pop(resBanner, 1.6, 0.45)
		local names = result.Names or {}
		if result.Mode == "StatShowdown" then
			local parts = {}
			for _, id in ipairs(result.Placements or {}) do
				table.insert(parts, string.format("%s %d", names[id] or "?", (result.Points or {})[id] or 0))
			end
			resSub.Text = table.concat(parts, "  ·  ")
			local recapParts = {}
			for _, r in ipairs(result.Rounds or {}) do
				local mark = if table.find(r.Winners, mySeatId) then "W" elseif #r.Winners == 0 then "=" else "L"
				table.insert(recapParts, string.format("%s %s", mark, string.upper(string.sub(r.Stat, 1, 4))))
			end
			recap.Text = "ROUNDS: " .. table.concat(recapParts, "   ")
			if result.WinReason == "Total" then
				recap.Text ..= "   (tiebreak: higher six-stat total)"
			end
		else
			resSub.Text = "ARENA BATTLE"
			recap.Text = ""
		end
		paintRewards()
	end

	-------------------------------------------------------------------- public API
	local screen = {} :: Screen
	screen.Gui = gui

	function screen.IsActive(_self: Screen): boolean
		return active
	end

	function screen.OnDraftState(_self: Screen, state: any)
		if state.Left or state.Phase == "Idle" then
			if view ~= "Results" then
				hide()
			end
			return
		end
		current = state
		mySeatId = state.MySeatId or mySeatId
		if not active or view == "Results" then
			lastResult, lastRewards = nil, nil
			displayedCardKey = ""
		end
		show()
		if state.Phase == "Queueing" then
			setView("Queue")
			modeLbl.Text = if state.Mode == "ArenaAutoBattle" then "ARENA MODE" else "SHOWDOWN MODE"
			qCount.Text = tostring(state.TimeRemaining or 0)
			timerLbl.Text = ""
			local seated = #(state.Seats or {})
			qTitle.Text = if seated >= (state.MaxSeats or 2) then "STARTING!" else "FINDING A RIVAL…"
			qSub.Text = string.format("%d / %d players seated · a bot fills empty seats", seated, state.MaxSeats or 2)
		elseif state.Phase == "Battle" and view == "Showdown" then
			return -- the showdown view owns the screen now
		else
			renderDraft(state)
		end
	end

	function screen.OnShowdownState(_self: Screen, s: any)
		if not active then
			show()
		end
		mySeatId = s.MySeatId or mySeatId
		if s.Phase == "Intro" then
			sdState = s
			setView("Showdown")
			modeLbl.Text = "SHOWDOWN · FIRST TO " .. tostring(s.PointsToWin or 3)
			sdOpps = rebuildOppGrid(s)
			myPips = buildPips(sdMyPips, s.PointsToWin or 3, false)
			oppPips = buildPips(sdOppPips, s.PointsToWin or 3, true)
			outcomes = {}
			clashStat.Text = "SHOWDOWN!"
			clashStat.TextColor3 = Color3.fromRGB(255, 225, 80)
			pop(clashStat, 1.8, 0.5)
			local tags = {}
			for _, syn in ipairs(s.Synergies or {}) do
				if syn.SeatId == s.MySeatId and not table.find(tags, syn.Tag) then
					table.insert(tags, syn.Tag)
				end
			end
			pickerLbl.Text = if #tags > 0 then table.concat(tags, "\n") else "Pick stats. Higher number wins!"
			clashMine.Text, clashOpp.Text, clashVs.Text, clashResult.Text = "", "", "", ""
			paintShowdown(s)
			UIKit.Play("RollStart")
		elseif s.Phase == "Pick" then
			sdState = s
			paintShowdown(s)
			onPick(s)
		elseif s.Phase == "Reveal" then
			sdState = s
			onReveal(s)
		end
	end

	function screen.OnShowdownSequence(_self: Screen, result: any)
		lastResult = result
		if result.Mode == "ArenaAutoBattle" then
			setView("Draft")
			status.Text = "⚔️ ARENA BATTLE!"
			draftView.Visible = false
			trendChip.Visible = false
			timerLbl.Visible = false
			local names = {}
			for _, step in ipairs(result.Steps or {}) do
				for _, e in ipairs(step.Entries) do
					names[e.SeatId] = names[e.SeatId] or e.SeatId
				end
			end
			if current then
				for _, seat in ipairs(current.Seats or {}) do
					names[seat.SeatId] = seat.DisplayName
				end
			end
			task.spawn(function()
				BattlePlayback.Play(canvas, result, names, mySeatId)
				local placements = {}
				for _, row in ipairs(result.Standings or {}) do
					table.insert(placements, row.SeatId)
				end
				showResults({ Mode = "ArenaAutoBattle", Placements = placements, Names = names })
			end)
		else
			task.delay(1.2, function()
				if lastResult == result then
					showResults(result)
				end
			end)
		end
	end

	function screen.OnMatchRewards(_self: Screen, r: any)
		lastRewards = r
		if view == "Results" then
			paintRewards()
		end
	end

	setView("Queue")
	return screen
end

return MatchScreen
