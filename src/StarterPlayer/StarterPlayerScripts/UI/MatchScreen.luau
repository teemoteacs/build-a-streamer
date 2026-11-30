--!strict
-- MatchScreen: everything that happens at a table, on one full-screen canvas (1000x600, scaled to fit).
--   QUEUE     "Finding an opponent…" countdown, PLAY AI NOW, LEAVE
--   DRAFT     your 6 stat slots (left) · your rolled card and the rival's (centre, big portraits) · rival's slots.
--             Stats are HIDDEN: you place each streamer by what you know about them. Filled slots show the
--             streamer's portrait. Power-up bar: REVEAL ALL (see this card's numbers), SEE BEST, REROLL, SWAP,
--             and in Last Chance SWAP / STEAL / READY.
--             Roll sequence: silhouette → reel → rarity-specific reveal (flash/burst/shake by tier).
--   SHOWDOWN  pick-a-stat rounds: player headshots + score, both builds (portrait + name + number per stat), the
--             picker chooses, numbers clash, points land.
--   RESULTS   victory/defeat, reward count-up, next Win Road goal, PLAY AGAIN / LOBBY.
-- Display + intents only: every number comes from the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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

local function text(
	parent: Instance,
	str: string,
	size: number,
	color: Color3?,
	outline: number?,
	xa: Enum.TextXAlignment?,
	z: number?
): TextLabel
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

local function tween(
	obj: Instance,
	seconds: number,
	props: { [string]: any },
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
)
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
	s.Thickness = 2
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
	NewBadge: TextLabel,
	Flash: Frame,
	Frame: Frame,
	Stroke: UIStroke,
}

local CARD_W, CARD_H, CARD_Y = 170, 168, 232 -- reference: 305x302 cards at y 418 (1080p)

-- letter spacing: Roblox has no tracking property, so a hair space (U+200A) goes between letters. spaced() keeps a
-- label tracked whenever its Text changes (the shadow layer mirrors it onto Main).
local HAIR = utf8.char(0x200A)
local function track(str: string): string
	if str:find(HAIR, 1, true) then
		return str
	end
	local out = {}
	for _, cp in utf8.codes(str) do
		local ch = utf8.char(cp)
		table.insert(out, ch)
		table.insert(out, if ch == " " then HAIR .. HAIR else HAIR)
	end
	if #out > 0 then
		table.remove(out)
	end
	return table.concat(out)
end
local function spaced(lbl: TextLabel)
	lbl.Text = track(lbl.Text)
	lbl:GetPropertyChangedSignal("Text"):Connect(function()
		local t = track(lbl.Text)
		if t ~= lbl.Text then
			lbl.Text = t
		end
	end)
end

---------------------------------------------------------------------------------------------------- reference button
-- Flat bright slab like the reference power-up row: two-tone vertical gradient, dark outline, light inner rim,
-- label + count + icon. Same API as UIKit.Button (Root, Face, Activated, SetLabel/SetCount/SetEnabled/SetColor).
local REF_BTN: { [string]: { Top: Color3, Base: Color3, Rim: Color3 } } = {
	Purple = { Top = Color3.fromRGB(170, 140, 255), Base = Color3.fromRGB(120, 84, 238), Rim = Color3.fromRGB(205, 190, 255) },
	Gold = { Top = Color3.fromRGB(255, 212, 70), Base = Color3.fromRGB(255, 160, 14), Rim = Color3.fromRGB(255, 236, 150) },
	Green = { Top = Color3.fromRGB(22, 150, 40), Base = Color3.fromRGB(6, 108, 22), Rim = Color3.fromRGB(70, 226, 80) },
	Red = { Top = Color3.fromRGB(248, 70, 50), Base = Color3.fromRGB(214, 22, 20), Rim = Color3.fromRGB(255, 150, 130) },
	Blue = { Top = Color3.fromRGB(120, 210, 255), Base = Color3.fromRGB(50, 170, 250), Rim = Color3.fromRGB(190, 235, 255) },
	Grey = { Top = Color3.fromRGB(150, 152, 160), Base = Color3.fromRGB(105, 108, 118), Rim = Color3.fromRGB(190, 192, 200) },
}
local function refButton(props: {
	Color: string,
	Label: string,
	Icon: string?,
	Width: number,
	Height: number,
	TextSize: number?,
	LayoutOrder: number?,
	Parent: Instance,
	ZIndex: number?,
	OnActivated: (() -> ())?,
	}): any
	local z = props.ZIndex or 10
	local palette = REF_BTN[props.Color] or REF_BTN.Grey
	local enabled = true
	local root = Instance.new("Frame")
	root.Name = "RefButton_" .. props.Label
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(props.Width, props.Height)
	root.LayoutOrder = props.LayoutOrder or 0
	root.ZIndex = z
	root.Parent = props.Parent
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local face = Instance.new("TextButton")
	face.Name = "Face"
	face.Text = ""
	face.AutoButtonColor = false
	face:SetAttribute("UIKitNoFx", true)
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.Size = UDim2.fromScale(1, 1)
	face.ZIndex = z + 1
	face.Parent = root
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = face
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Parent = face
	local outer = Instance.new("UIStroke")
	outer.Color = Color3.fromRGB(24, 22, 28)
	outer.Thickness = 2.5
	outer.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outer.Parent = face
	local rimF = Instance.new("Frame")
	rimF.Name = "Rim"
	rimF.BackgroundTransparency = 1
	rimF.Position = UDim2.fromOffset(2, 2)
	rimF.Size = UDim2.new(1, -4, 1, -4)
	rimF.ZIndex = z + 2
	rimF.Parent = face
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0, 3)
	rc.Parent = rimF
	local rim = Instance.new("UIStroke")
	rim.Thickness = 1.5
	rim.Transparency = 0.15
	rim.Parent = rimF
	-- shine sweep (moves across now and then so the row never sits still)
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 1
	shine.Size = UDim2.fromScale(1, 1)
	shine.ZIndex = z + 3
	shine.ClipsDescendants = true
	shine.Parent = face
	Instance.new("UICorner").Parent = shine
	local sweep = Instance.new("Frame")
	sweep.BackgroundColor3 = Color3.new(1, 1, 1)
	sweep.BackgroundTransparency = 0.7
	sweep.BorderSizePixel = 0
	sweep.Rotation = 20
	sweep.Size = UDim2.new(0, 14, 2, 0)
	sweep.Position = UDim2.new(-0.3, 0, -0.5, 0)
	sweep.ZIndex = z + 3
	sweep.Parent = shine

	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Position = UDim2.fromScale(0.5, 0.5)
	row.AutomaticSize = Enum.AutomaticSize.XY
	row.ZIndex = z + 4
	row.Parent = face
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 4)
	-- always fit inside the button and stay centred: shrink the whole row when it would overflow
	local fit = Instance.new("UIScale")
	fit.Parent = row
	local function refit()
		local natural = row.AbsoluteSize.X / math.max(fit.Scale, 0.01)
		local room = face.AbsoluteSize.X - 16
		if natural > 0 and room > 0 then
			fit.Scale = math.clamp(room / natural, 0.5, 1)
		end
	end
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	face:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	local ts = props.TextSize or 17
	local label = UIKit.Text(row, { Text = props.Label, Size = ts, Outline = 1.8, Shadow = false, Name = "Label", ZIndex = z + 5 })
	spaced(label)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, props.Height)
	label.LayoutOrder = 1
	local count = UIKit.Text(row, { Text = "", Size = math.floor(ts * 0.7), Outline = 1.4, Shadow = false, Name = "Count", ZIndex = z + 5 })
	count.AutomaticSize = Enum.AutomaticSize.X
	count.Size = UDim2.fromOffset(0, props.Height)
	count.LayoutOrder = 2
	count.Visible = false
	if props.Icon then
		local icon = UIKit.Text(row, { Text = props.Icon, Size = math.floor(ts * 0.9), Outline = 0, Shadow = false, Name = "Icon", ZIndex = z + 5 })
		icon.Size = UDim2.fromOffset(ts + 2, props.Height)
		icon.LayoutOrder = 3
	end

	local function paint(boost: number)
		local p = if enabled then palette else REF_BTN.Grey
		grad.Color = ColorSequence.new(p.Top:Lerp(Color3.new(1, 1, 1), boost), p.Base:Lerp(Color3.new(1, 1, 1), boost * 0.6))
		rim.Color = p.Rim
	end
	paint(0)
	local hovering, pressing = false, false
	local function settle()
		local target = if pressing then 0.93 elseif hovering then 1.06 else 1
		TweenService:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target }):Play()
		paint(if pressing then 0.08 elseif hovering then 0.14 else 0)
	end
	face.MouseEnter:Connect(function()
		hovering = true
		settle()
	end)
	face.MouseLeave:Connect(function()
		hovering, pressing = false, false
		settle()
	end)
	face.MouseButton1Down:Connect(function()
		pressing = true
		settle()
	end)
	face.MouseButton1Up:Connect(function()
		pressing = false
		settle()
	end)
	face.Activated:Connect(function()
		if not enabled then
			UIKit.Play("Deny")
			return
		end
		UIKit.Play("Click")
		if props.OnActivated then
			props.OnActivated()
		end
	end)
	task.spawn(function()
		task.wait(math.random() * 3)
		while root.Parent do
			if root.Visible and enabled then
				sweep.Position = UDim2.new(-0.3, 0, -0.5, 0)
				TweenService:Create(sweep, TweenInfo.new(0.55, Enum.EasingStyle.Quad), { Position = UDim2.new(1.2, 0, -0.5, 0) }):Play()
			end
			task.wait(3.2 + math.random() * 1.6)
		end
	end)

	local btn: any = {}
	btn.Root = root
	btn.Face = face
	btn.Activated = face.Activated
	function btn.SetLabel(_self: any, t: string)
		label.Text = t
	end
	function btn.SetCount(_self: any, c: string?)
		count.Visible = c ~= nil and c ~= ""
		count.Text = c or ""
	end
	function btn.SetEnabled(_self: any, on: boolean)
		enabled = on
		paint(0)
	end
	function btn.SetColor(_self: any, color: string)
		palette = REF_BTN[color] or palette
		paint(0)
	end
	return btn
end

-- gentle idle bob for any GuiObject (keeps the screen alive)
local function bob(g: GuiObject, px: number, period: number, rot: number?)
	local base = g.Position
	local baseRot = g.Rotation
	local t0 = math.random() * period
	return RunService.RenderStepped:Connect(function()
		if not g.Visible then
			return
		end
		local t = (os.clock() + t0) / period * math.pi * 2
		g.Position = base + UDim2.fromOffset(0, math.sin(t) * px)
		if rot then
			g.Rotation = baseRot + math.sin(t * 0.5) * rot
		end
	end)
end

-- Big square portrait card: the 3D bust fills the card, the name sits over the bottom, the border shows rarity.
-- No stat numbers here; they stay hidden until the showdown.
local function buildCard(parent: Instance, x: number, z: number): Card
	local root = frame(parent, "Card", UDim2.fromOffset(CARD_W, CARD_H), UDim2.fromOffset(x, CARD_Y), z)
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
	body.ZIndex = z
	body.Parent = root
	UIKit.Corner(body, 5)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(10, 10, 12)
	stroke.Thickness = 4 -- thick black outline, like the reference
	stroke.Parent = body

	local art = frame(body, "Art", UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0), z + 1)
	art.ClipsDescendants = true
	UIKit.Corner(art, 6)
	local portrait = CharacterArt.new(art, z + 1)
	portrait:SetSpin(true)
	-- dark fade behind the name so it reads on any backdrop
	local fade = Instance.new("Frame")
	fade.BackgroundColor3 = Color3.new(0, 0, 0)
	fade.BorderSizePixel = 0
	fade.Position = UDim2.new(0, 0, 1, -54)
	fade.Size = UDim2.new(1, 0, 0, 54)
	fade.ZIndex = z + 3
	fade.Parent = art
	local fg = Instance.new("UIGradient")
	fg.Rotation = 90
	fg.Transparency = NumberSequence.new(1, 0.35)
	fg.Parent = fade

	local nm = text(body, "", 22, Color3.new(1, 1, 1), 3, nil, z + 4)
	place(nm, 6, CARD_H - 44, CARD_W - 12, 30)
	nm.TextScaled = true
	local rar = text(body, "", 15, Theme.Rarity.Common, 2, nil, z + 4)
	place(rar, 4, CARD_H - 32, CARD_W - 8, 26)
	rar.Visible = false -- rarity reads from the border colour

	local newBadge = text(root, "NEW!", 12, Color3.new(1, 1, 1), 2, nil, z + 6)
	newBadge.BackgroundColor3 = Theme.Color.Badge
	newBadge.BackgroundTransparency = 0
	place(newBadge, CARD_W - 44, -6, 48, 18)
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
	UIKit.Corner(flash, 6)

	return {
		Root = root,
		Portrait = portrait,
		Name = nm,
		Rarity = rar,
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
	card.Stroke.Color = INK -- reference: plain black bezel (rarity shows in the backdrop and reveal flash)
end

-- Player head (Roblox avatar headshot thumbnail on a transparent background, no frame; bots get a robot).
-- Thumbnails are cached per user.
type Headshot = { Root: Frame, Image: ImageLabel, Bot: TextLabel }
local headCache: { [number]: string } = {}
local function buildHeadshot(parent: Instance, x: number, y: number, size: number, z: number): Headshot
	local root = frame(parent, "Headshot", UDim2.fromOffset(size, size), UDim2.fromOffset(x, y), z)
	root.BackgroundTransparency = 1
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.ZIndex = z + 1
	img.Parent = root
	local bot = text(root, "🤖", math.floor(size * 0.55), Color3.new(1, 1, 1), 2, nil, z + 2)
	bot.Size = UDim2.fromScale(1, 1)
	bot.Visible = false
	return { Root = root, Image = img, Bot = bot }
end
local function setHeadshot(h: Headshot, userId: number?, isBot: boolean?)
	local key = if isBot then -1 else (userId or 0)
	if h.Root:GetAttribute("ShownUser") == key then
		return
	end
	h.Root:SetAttribute("ShownUser", key)
	h.Bot.Visible = isBot == true or not userId or userId <= 0
	h.Image.Image = ""
	if h.Bot.Visible or not userId then
		return
	end
	local cached = headCache[userId]
	if cached then
		h.Image.Image = cached
		return
	end
	task.spawn(function()
		local ok, url = pcall(function()
			return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
		end)
		if ok and url then
			headCache[userId] = url
			h.Image.Image = url
		end
	end)
end

---------------------------------------------------------------------------------------------------- slot row widget
type SlotRow = {
	Root: Frame,
	Box: TextButton,
	Value: TextLabel,
	Sub: TextLabel,
	Glow: UIStroke,
	Label: TextLabel,
	Portrait: CharacterArt.Portrait, -- mini bust of the streamer that fills this slot
	PlusRing: Frame,
}

-- Reference layout (measured at 1920x1080, mapped to this 1000x600 canvas: x' = (x - 60) * 0.5556, y' = y * 0.5556).
-- Rows: 6 small square boxes per side, centres every ~42.6px from y 203; labels sit outside the boxes.
local SLOT_BOX = 35
local SLOT_Y0, SLOT_STEP = 210, 42.6
local MY_BOX_X, OPP_BOX_X = 231, 731 -- mirror images around the canvas centre (x 500)

local function slotLabel(stat: string, mirrored: boolean, trending: boolean): string
	local icon = ((GameConfig.STAT_META :: any)[stat] or {}).Icon or ""
	local name = stat .. (if trending then " x2" else "")
	return if mirrored then (icon .. " " .. name) else (name .. " " .. icon)
end

local function buildSlotRow(parent: Instance, stat: string, index: number, mirrored: boolean, z: number): SlotRow
	local cy = SLOT_Y0 + (index - 1) * SLOT_STEP
	local rootX = if mirrored then OPP_BOX_X else MY_BOX_X - 171
	local root =
		frame(parent, "Slot_" .. stat, UDim2.fromOffset(206, SLOT_BOX), UDim2.fromOffset(rootX, cy - SLOT_BOX / 2), z)
	local align = if mirrored then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
	local labelX = if mirrored then SLOT_BOX + 6 else 0
	local label = text(root, slotLabel(stat, mirrored, false), 19, Color3.new(1, 1, 1), 2.5, align, z + 1)
	place(label, labelX, -4, 165, 24)
	local sub = text(root, "Please Select...", 10, Color3.fromRGB(235, 235, 240), 1.5, align, z + 1)
	place(sub, labelX, 21, 165, 13)

	local box = Instance.new("TextButton")
	box.Name = "Box"
	box.Text = ""
	box.AutoButtonColor = false
	box.BackgroundColor3 = Color3.fromRGB(205, 206, 212)
	box.BackgroundTransparency = if mirrored then 0.35 else 0
	box.Position = UDim2.fromOffset(if mirrored then 0 else 171, 0)
	box.Size = UDim2.fromOffset(SLOT_BOX, SLOT_BOX)
	box.ZIndex = z + 2
	box.Parent = root
	UIKit.Corner(box, 3)
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(28, 28, 32)
	st.Thickness = 3
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = box
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 152, 160))
	grad.Parent = box
	local mini = frame(box, "Mini", UDim2.new(1, -4, 1, -4), UDim2.fromOffset(2, 2), z + 3)
	mini.ClipsDescendants = true
	UIKit.Corner(mini, 3)
	local portrait = CharacterArt.new(mini, z + 3)
	portrait.Root.Visible = false
	local value = text(box, "+", 24, Color3.new(1, 1, 1), 2.5, nil, z + 6)
	value.Size = UDim2.fromScale(1, 1)
	-- the empty-slot "+" sits inside a white ring
	local ring = Instance.new("Frame")
	ring.Name = "PlusRing"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromOffset(19, 19)
	ring.BackgroundTransparency = 1
	ring.ZIndex = z + 5
	ring.Parent = box
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0.5, 0)
	rc.Parent = ring
	local rs = Instance.new("UIStroke")
	rs.Color = Color3.new(1, 1, 1)
	rs.Thickness = 2
	rs.Parent = ring
	ring.Visible = false -- reference: a bare bold '+', no ring
	local glow = Instance.new("UIStroke")
	glow.Name = "Glow"
	glow.Color = Color3.fromRGB(255, 230, 80)
	glow.Thickness = 0
	glow.Transparency = 0.1
	glow.Parent = box
	return {
		Root = root,
		Box = box,
		Value = value,
		Sub = sub,
		Glow = glow,
		Label = label,
		Portrait = portrait,
		PlusRing = ring,
	}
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
	dim.BackgroundTransparency = 0.7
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
	local modeLbl = text(canvas, "SHOWDOWN MODE", 15, Color3.fromRGB(196, 196, 202), 2.5, nil, 5)
	place(modeLbl, 250, 24, 500, 22)
	local title = text(canvas, GameConfig.GAME_TITLE, 33, Color3.new(1, 1, 1), 4, nil, 5)
	place(title, 100, 46, 800, 42)
	local timerLbl = text(canvas, "", 50, Color3.new(1, 1, 1), 4.5, nil, 5)
	place(timerLbl, 420, 88, 160, 56)
	for _, l in ipairs({ modeLbl, title, timerLbl }) do
		spaced(l)
	end
	local trendChip = Instance.new("Frame")
	trendChip.BackgroundColor3 = Theme.Color.Trending
	trendChip.Position = UDim2.fromOffset(380, 132)
	trendChip.Size = UDim2.fromOffset(240, 24)
	trendChip.ZIndex = 5
	trendChip.Parent = canvas
	UIKit.Corner(trendChip, 14)
	local tcs = Instance.new("UIStroke")
	tcs.Color = INK
	tcs.Thickness = 2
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
	leaveBtn.Root.Position = UDim2.fromOffset(4, 52) -- below the Roblox top-bar buttons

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
	-- Simple layout: player head + name above each card, two big square cards with VS, plain slot columns,
	-- "ROLLING…" + trending line under the cards, one row of power-ups at the bottom.
	local MY_X, OPP_X = 297, 533 -- reference card x 594 / 1018 (1080p)
	local myHead = buildHeadshot(draftView, MY_X + CARD_W / 2 - 34, CARD_Y - 96, 68, 12)
	local oppHead = buildHeadshot(draftView, OPP_X + CARD_W / 2 - 34, CARD_Y - 96, 68, 12)
	-- small name tags beside the heads (reference shows tiny usernames)
	local myName = text(draftView, "YOU", 9, Color3.fromRGB(235, 235, 240), 1.5, Enum.TextXAlignment.Right, 13)
	place(myName, MY_X - 50, CARD_Y - 44, 108, 14)
	local oppName = text(draftView, "RIVAL", 9, Color3.fromRGB(235, 235, 240), 1.5, Enum.TextXAlignment.Left, 13)
	place(oppName, OPP_X + CARD_W - 58, CARD_Y - 44, 108, 14)

	local myCard = buildCard(draftView, MY_X, 10)
	local oppCard = buildCard(draftView, OPP_X, 10)
	-- VS: a white slanted slash between the cards with a gold-to-orange "VS" over it
	local slash = Instance.new("Frame")
	slash.Name = "VsSlash"
	slash.AnchorPoint = Vector2.new(0.5, 0.5)
	slash.Position = UDim2.fromOffset(500, CARD_Y + CARD_H / 2)
	slash.Size = UDim2.fromOffset(28, CARD_H + 16)
	slash.Rotation = 22
	slash.BackgroundColor3 = Color3.new(1, 1, 1)
	slash.BorderSizePixel = 0
	slash.ZIndex = 18
	slash.Parent = draftView
	local sg = Instance.new("UIGradient")
	sg.Rotation = 90
	sg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.5, 0.05),
		NumberSequenceKeypoint.new(1, 0.9),
	})
	sg.Parent = slash
	local vs = text(draftView, "VS", 78, Color3.new(1, 1, 1), 5, nil, 20)
	place(vs, 430, CARD_Y + 40, 140, 88)
	vs.Rotation = -8
	local vsMain = vs:FindFirstChild("Main")
	if vsMain then
		local vg = Instance.new("UIGradient")
		vg.Rotation = 90
		vg.Color = ColorSequence.new(Color3.fromRGB(255, 240, 90), Color3.fromRGB(255, 140, 20))
		vg.Parent = vsMain
	end

	-- idle motion: VS rocks, title floats (never stiff)
	bob(vs, 2, 2.6, 4)
	bob(title, 2, 3.4)
	-- stat boxes bounce when hovered
	for _, rows in ipairs({ mySlots, oppSlots }) do
		for _, row in pairs(rows) do
			row.Box.MouseEnter:Connect(function()
				pop(row.Box, 1.12, 0.22)
			end)
		end
	end

	-- FFA rival switcher (3+ player tables), either side of the rival's head
	local prevOpp = UIKit.Button({
		Color = "Purple",
		Label = "◀",
		Width = 44,
		Height = 44,
		TextSize = 20,
		Parent = draftView,
		ZIndex = 12,
	})
	prevOpp.Root.Position = UDim2.fromOffset(OPP_X + 10, CARD_Y - 80)
	local nextOpp = UIKit.Button({
		Color = "Purple",
		Label = "▶",
		Width = 44,
		Height = 44,
		TextSize = 20,
		Parent = draftView,
		ZIndex = 12,
	})
	nextOpp.Root.Position = UDim2.fromOffset(OPP_X + CARD_W - 54, CARD_Y - 80)

	local status = text(draftView, "", 26, Color3.new(1, 1, 1), 3.5, nil, 8)
	place(status, 250, 462, 500, 32) -- reference: ROLLING at y 868
	local trendSub = text(draftView, "", 11, Color3.fromRGB(255, 200, 60), 1.5, nil, 8)
	place(trendSub, 300, 448, 400, 14)

	-- Power-up bar
	local bar = frame(draftView, "Actions", UDim2.fromOffset(940, 58), UDim2.fromOffset(30, 524), 10) -- reference y 963..1030
	local barLayout = Instance.new("UIListLayout")
	barLayout.FillDirection = Enum.FillDirection.Horizontal
	barLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	barLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	barLayout.Padding = UDim.new(0, 10)
	barLayout.SortOrder = Enum.SortOrder.LayoutOrder
	barLayout.Parent = bar

	local swapMode = false
	local swapFirst: string? = nil
	local stealMode = false

	local function powerBtn(
		color: any,
		label: string,
		icon: string?,
		width: number,
		height: number,
		order: number,
		onTap: (() -> ())?
	)
		return refButton({
			Color = color,
			Label = label,
			Icon = icon,
			Width = width,
			Height = height,
			TextSize = if height > 46 then 20 else 14,
			LayoutOrder = order,
			Parent = bar,
			ZIndex = 11,
			OnActivated = onTap,
		})
	end
	-- Out of tokens: the button shows its Robux price and tapping it opens the purchase prompt.
	local buyMode: { [string]: boolean } = {}
	local function buyPower(key: string)
		local pk = (GameConfig.POWERUPS :: any)[key].ProductKey
		if pk then
			Remotes.GetEvent("PromptPurchase"):FireServer({ Kind = "Product", Key = pk })
		end
	end
	local function usePower(key: string)
		if buyMode[key] then
			buyPower(key)
		else
			Remotes.GetEvent("UsePowerup"):FireServer({ Powerup = key })
		end
	end
	local revealBtn = powerBtn("Purple", "REVEAL ALL", "👁", 132, 44, 1, function()
		usePower("Reveal")
	end)
	local bestBtn = powerBtn("Gold", "SEE BEST", "🔍", 132, 44, 2, function()
		usePower("SeeBest")
	end)
	local rerollBtn = powerBtn("Green", "REROLL", "🎲", 176, 50, 3, function()
		usePower("Reroll")
	end)
	local readyBtn = powerBtn("Green", "READY!", "✅", 176, 50, 3, function()
		Remotes.GetEvent("TableAction"):FireServer({ Action = "ReadyShowdown" })
	end)
	local stealBtn = powerBtn("Red", "STEAL", "😈", 132, 44, 4, nil)
	local swapBtn = powerBtn("Blue", "SWAP", "🔁", 132, 44, 5, nil)
	local shuffleBtn = powerBtn("Blue", "SHUFFLE", "🔀", 132, 44, 6, function()
		usePower("Shuffle")
	end)

	-- "NEW in Index" flame: fire ring around your card plus a banner under it when you roll someone for the first time
	local newFlame = Instance.new("ImageLabel")
	newFlame.Name = "NewFlame"
	newFlame.BackgroundTransparency = 1
	newFlame.Image = "rbxasset://textures/particles/fire_main.dds"
	newFlame.ImageColor3 = Color3.fromRGB(255, 150, 40)
	newFlame.ScaleType = Enum.ScaleType.Stretch
	newFlame.AnchorPoint = Vector2.new(0.5, 1)
	newFlame.Position = UDim2.fromOffset(MY_X + CARD_W / 2, CARD_Y + CARD_H + 6)
	newFlame.Size = UDim2.fromOffset(CARD_W + 70, CARD_H + 90)
	newFlame.ZIndex = 6
	newFlame.Visible = false
	newFlame.Parent = draftView
	local newBanner = text(draftView, "", 12, Color3.fromRGB(255, 225, 90), 2, nil, 14)
	place(newBanner, MY_X - 30, CARD_Y + CARD_H + 4, CARD_W + 60, 18)
	newBanner.BackgroundColor3 = Color3.fromRGB(70, 30, 10)
	newBanner.BackgroundTransparency = 1
	UIKit.Corner(newBanner, 4)
	local luckLbl = text(draftView, "", 14, Color3.fromRGB(255, 190, 40), 2, nil, 8)
	place(luckLbl, 300, 493, 400, 18)

	-------------------------------------------------------------------- SHOWDOWN view
	-- Simple layout: two player panels (you blue, rival red) · round banner · one row per stat with both
	-- streamers' portraits side by side in the middle (labels + numbers outward) · score panels at the bottom.
	local sdView = frame(canvas, "Showdown", UDim2.fromScale(1, 1), UDim2.new(), 4)
	local PANEL_W, PANEL_H, PANEL_Y = 200, 166, 68
	local MY_PX, OPP_PX = 500 - PANEL_W - 2, 502
	local SCORE_Y = 538
	local function playerPanel(x: number, y: number, h: number, top: Color3, bottom: Color3): Frame
		local p = Instance.new("Frame")
		p.Position = UDim2.fromOffset(x, y)
		p.Size = UDim2.fromOffset(PANEL_W, h)
		p.BackgroundColor3 = Color3.new(1, 1, 1)
		p.ZIndex = 6
		p.Parent = sdView
		UIKit.Corner(p, 3)
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Color = ColorSequence.new(top, bottom)
		g.Parent = p
		local st = Instance.new("UIStroke")
		st.Color = INK
		st.Thickness = 2.5
		st.Parent = p
		return p
	end
	local BLUE_T, BLUE_B = Color3.fromRGB(30, 120, 230), Color3.fromRGB(10, 50, 120)
	local RED_T, RED_B = Color3.fromRGB(220, 40, 50), Color3.fromRGB(110, 10, 20)
	playerPanel(MY_PX, PANEL_Y, PANEL_H, BLUE_T, BLUE_B)
	playerPanel(OPP_PX, PANEL_Y, PANEL_H, RED_T, RED_B)
	playerPanel(MY_PX, SCORE_Y, 56, BLUE_T, BLUE_B)
	playerPanel(OPP_PX, SCORE_Y, 56, RED_T, RED_B)
	local sdMyHead = buildHeadshot(sdView, MY_PX + PANEL_W / 2 - 78, PANEL_Y - 4, 156, 7)
	local sdOppHead = buildHeadshot(sdView, OPP_PX + PANEL_W / 2 - 78, PANEL_Y - 4, 156, 7)
	local sdMyName = text(sdView, "YOU", 24, Color3.new(1, 1, 1), 4, nil, 9)
	place(sdMyName, MY_PX - 10, PANEL_Y + PANEL_H - 22, PANEL_W + 20, 38)
	sdMyName.TextScaled = true
	local sdOppName = text(sdView, "RIVAL", 24, Color3.new(1, 1, 1), 4, nil, 9)
	place(sdOppName, OPP_PX - 10, PANEL_Y + PANEL_H - 22, PANEL_W + 20, 38)
	sdOppName.TextScaled = true

	-- Score panels: points to win as pips
	local myScoreLbl = text(sdView, "POINTS", 14, Color3.new(1, 1, 1), 2, nil, 8)
	place(myScoreLbl, MY_PX, SCORE_Y + 3, PANEL_W, 18)
	local oppScoreLbl = text(sdView, "POINTS", 14, Color3.new(1, 1, 1), 2, nil, 8)
	place(oppScoreLbl, OPP_PX, SCORE_Y + 3, PANEL_W, 18)
	local sdMyPips = frame(
		sdView,
		"MyPips",
		UDim2.fromOffset(160, 30),
		UDim2.fromOffset(MY_PX + (PANEL_W - 160) / 2, SCORE_Y + 21),
		8
	)
	local sdOppPips = frame(
		sdView,
		"OppPips",
		UDim2.fromOffset(160, 30),
		UDim2.fromOffset(OPP_PX + (PANEL_W - 160) / 2, SCORE_Y + 21),
		8
	)

	-- Big score number in each bottom panel (the pips stay as hidden state holders)
	sdMyPips.Visible = false
	sdOppPips.Visible = false
	local myScoreNum = text(sdView, "0", 30, Color3.new(1, 1, 1), 4, nil, 9)
	place(myScoreNum, MY_PX, SCORE_Y + 18, PANEL_W, 36)
	local oppScoreNum = text(sdView, "0", 30, Color3.new(1, 1, 1), 4, nil, 9)
	place(oppScoreNum, OPP_PX, SCORE_Y + 18, PANEL_W, 36)

	local function buildPips(holder: Frame, count: number, rightAlign: boolean): { Frame }
		for _, c in ipairs(holder:GetChildren()) do
			c:Destroy()
		end
		local pips = {}
		local size, gap = 24, 8
		local total = count * size + (count - 1) * gap
		local start = (160 - total) / 2
		for i = 1, count do
			local p = Instance.new("Frame")
			p.Size = UDim2.fromOffset(size, size)
			local idx = if rightAlign then (count - i) else (i - 1)
			p.Position = UDim2.fromOffset(start + idx * (size + gap), 3)
			p.BackgroundColor3 = Color3.fromRGB(58, 62, 74)
			p.ZIndex = 9
			p.Parent = holder
			local pc = Instance.new("UICorner")
			pc.CornerRadius = UDim.new(0.5, 0)
			pc.Parent = p
			local s = Instance.new("UIStroke")
			s.Color = INK
			s.Thickness = 2
			s.Parent = p
			table.insert(pips, p)
		end
		return pips
	end
	local myPips = buildPips(sdMyPips, 3, false)
	local oppPips = buildPips(sdOppPips, 3, true)

	-- One stat row: [number] STAT / streamer [portrait] | [portrait] STAT / streamer [number]
	type SdRow = {
		Root: TextButton,
		Value: TextLabel,
		Mark: TextLabel,
		Stroke: UIStroke,
		Thumb: CharacterArt.Portrait?,
		Who: TextLabel?,
	}
	local sdMine: { [string]: SdRow } = {}
	local sdOppCols: { { [string]: SdRow } } = {}
	local ROW_Y0, ROW_STEP, ROW_HH = 302, 39, 36
	local sdMyHolder = frame(sdView, "MyGrid", UDim2.fromOffset(500, 270), UDim2.fromOffset(0, ROW_Y0), 6)
	local sdOppHolder = frame(sdView, "OppGrid", UDim2.fromOffset(500, 270), UDim2.fromOffset(500, ROW_Y0), 6)

	local function sdRow(parent: Instance, stat: string, i: number, mirrored: boolean, z: number): SdRow
		local RW = 262
		local b = Instance.new("TextButton")
		b.Name = "Row_" .. stat
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundColor3 = Color3.fromRGB(60, 64, 76)
		b.BackgroundTransparency = 1 -- no plates: labels float beside the portrait pair (reference look)
		b.Position = UDim2.fromOffset(if mirrored then 2 else 500 - RW - 2, (i - 1) * ROW_STEP)
		b.Size = UDim2.fromOffset(RW, ROW_HH)
		b.ZIndex = z
		b.Parent = parent
		UIKit.Corner(b, 3)
		-- portrait at the inner edge (next to the centre line)
		local holder = frame(
			b,
			"Thumb",
			UDim2.fromOffset(ROW_HH, ROW_HH),
			UDim2.fromOffset(if mirrored then 0 else RW - ROW_HH, 0),
			z + 1
		)
		holder.ClipsDescendants = true
		local st = Instance.new("UIStroke")
		st.Color = INK
		st.Thickness = 2
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = holder
		local thumb = CharacterArt.new(holder, z + 1)
		local badge = statBadge(b, stat, 22, z + 2)
		badge.Position = UDim2.fromOffset(if mirrored then ROW_HH + 6 else RW - ROW_HH - 28, 9)
		local align = if mirrored then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
		local labelX = if mirrored then ROW_HH + 34 else 62
		local labelW = RW - ROW_HH - 34 - 62
		local nm = text(b, string.upper(stat), 16, Color3.new(1, 1, 1), 3, align, z + 2)
		place(nm, labelX, 2, labelW, 20)
		local who = text(b, "", 13, Color3.fromRGB(232, 236, 248), 2, align, z + 2)
		place(who, labelX, 21, labelW, 16)
		who.TextScaled = true
		-- number at the outer edge
		local v = text(b, "0", 24, Color3.new(1, 1, 1), 3, nil, z + 2)
		place(v, if mirrored then RW - 56 else 2, 0, 54, ROW_HH)
		local mark = text(b, "", 12, Color3.new(1, 1, 1), 2, nil, z + 3)
		place(mark, if mirrored then RW - 56 else 2, ROW_HH - 14, 54, 14)
		mark.BackgroundTransparency = 1
		UIKit.Corner(mark, 3)
		return { Root = b, Value = v, Mark = mark, Stroke = st, Thumb = thumb, Who = who }
	end

	for i, stat in ipairs(STATS) do
		sdMine[stat] = sdRow(sdMyHolder, stat, i, false, 7)
	end

	-- Round banner, pick prompt / result line, pick timer, head-to-head streamer clash cards, and clash numbers
	local clash = frame(sdView, "Clash", UDim2.fromScale(1, 1), UDim2.new(), 8)
	local clashStat = text(clash, "", 22, Color3.new(1, 1, 1), 4, nil, 9)
	place(clashStat, 300, PANEL_Y + PANEL_H + 18, 400, 26)
	local pickerLbl = text(clash, "", 18, Color3.new(1, 1, 1), 3, nil, 9)
	place(pickerLbl, 250, PANEL_Y + PANEL_H + 43, 500, 22)
	local clashResult = text(clash, "", 22, Color3.fromRGB(255, 225, 80), 4, nil, 10)
	place(clashResult, 250, PANEL_Y + PANEL_H + 43, 500, 22)
	local clashMine = text(clash, "", 54, Color3.fromRGB(120, 230, 255), 5, nil, 12)
	place(clashMine, MY_PX - 112, PANEL_Y + 38, 104, 64)
	local clashOpp = text(clash, "", 54, Color3.fromRGB(255, 140, 140), 5, nil, 12)
	place(clashOpp, OPP_PX + PANEL_W + 8, PANEL_Y + 38, 104, 64)
	local clashVs = text(clash, "", 22, Theme.Color.TextMuted, 3, nil, 9)
	clashVs.Visible = false

	type ClashStreamer = {
		Root: Frame,
		Stroke: UIStroke,
		Portrait: CharacterArt.Portrait,
		Name: TextLabel,
	}
	local function buildClashStreamer(x: number, y: number, borderColor: Color3): ClashStreamer
		local cw, ch = 136, 158
		local holder = Instance.new("Frame")
		holder.Name = "ClashStreamer"
		holder.Position = UDim2.fromOffset(x, y)
		holder.Size = UDim2.fromOffset(cw, ch)
		holder.BackgroundColor3 = Color3.fromRGB(28, 30, 40)
		holder.Visible = false
		holder.ZIndex = 11
		holder.Parent = clash
		UIKit.Corner(holder, 8)
		local st = Instance.new("UIStroke")
		st.Color = borderColor
		st.Thickness = 3
		st.Parent = holder
		local artBox = frame(holder, "Art", UDim2.fromOffset(cw - 8, cw - 8), UDim2.fromOffset(4, 4), 12)
		artBox.ClipsDescendants = true
		UIKit.Corner(artBox, 6)
		local p = CharacterArt.new(artBox, 12)
		local nm = text(holder, "", 15, Color3.new(1, 1, 1), 2.5, nil, 15)
		place(nm, 4, cw - 2, cw - 8, 22)
		nm.TextScaled = true
		return { Root = holder, Stroke = st, Portrait = p, Name = nm }
	end
	local clashMyStreamer = buildClashStreamer(40, 102, Color3.fromRGB(80, 200, 255))
	local clashOppStreamer = buildClashStreamer(824, 102, Color3.fromRGB(255, 100, 110))
	local pickTrack = Instance.new("Frame")
	pickTrack.BackgroundColor3 = Color3.fromRGB(26, 28, 34)
	pickTrack.Position = UDim2.fromOffset(400, ROW_Y0 - 5)
	pickTrack.Size = UDim2.fromOffset(200, 4)
	pickTrack.ZIndex = 9
	pickTrack.Parent = clash
	UIKit.Corner(pickTrack, 3)
	local pickFill = Instance.new("Frame")
	pickFill.BackgroundColor3 = Color3.fromRGB(255, 210, 50)
	pickFill.Size = UDim2.fromScale(1, 1)
	pickFill.ZIndex = 10
	pickFill.Parent = pickTrack
	UIKit.Corner(pickFill, 3)

	-------------------------------------------------------------------- RESULTS view
	-- Layout: WINNER + name on top · your six picks down the left · winner card, grade and average score in the
	-- middle · hexagon stat chart on the right · rewards, next prize bar and REMATCH / LEAVE along the bottom.
	local resView = frame(canvas, "Results", UDim2.fromScale(1, 1), UDim2.new(), 4)
	local resCap = text(resView, "WINNER", 26, Color3.fromRGB(255, 225, 60), 3, nil, 8)
	place(resCap, 300, 30, 400, 30)
	local resBanner = text(resView, "", 50, Color3.new(1, 1, 1), 5, nil, 8)
	place(resBanner, 200, 58, 600, 56)
	resBanner.TextScaled = true

	-- left: my six picks
	type ResRow = { Label: TextLabel, Who: TextLabel, Thumb: CharacterArt.Portrait, Value: TextLabel }
	local resRows: { [string]: ResRow } = {}
	for i, stat in ipairs(STATS) do
		local y = 128 + (i - 1) * 50
		local meta = (GameConfig.STAT_META :: any)[stat] or {}
		local lbl =
			text(resView, stat .. " " .. (meta.Icon or ""), 20, Color3.new(1, 1, 1), 2.5, Enum.TextXAlignment.Right, 8)
		place(lbl, 40, y, 196, 24)
		local who = text(resView, "", 11, Color3.fromRGB(225, 230, 245), 1.5, Enum.TextXAlignment.Right, 8)
		place(who, 40, y + 24, 196, 14)
		local box = frame(resView, "Pick_" .. stat, UDim2.fromOffset(44, 44), UDim2.fromOffset(244, y), 8)
		box.BackgroundTransparency = 0
		box.BackgroundColor3 = statColor(stat):Lerp(Color3.new(0, 0, 0), 0.3)
		box.ClipsDescendants = true
		UIKit.Corner(box, 6)
		local bs = Instance.new("UIStroke")
		bs.Color = INK
		bs.Thickness = 2
		bs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		bs.Parent = box
		local thumb = CharacterArt.new(box, 9)
		local val = text(resView, "0", 22, Color3.new(1, 1, 1), 3, nil, 11)
		place(val, 292, y + 6, 50, 32)
		resRows[stat] = { Label = lbl, Who = who, Thumb = thumb, Value = val }
	end

	-- middle: winner card, grade badge, average score
	local winCard = frame(resView, "WinnerCard", UDim2.fromOffset(200, 170), UDim2.fromOffset(400, 128), 7)
	winCard.BackgroundTransparency = 0
	winCard.BackgroundColor3 = Color3.new(1, 1, 1)
	UIKit.Corner(winCard, 8)
	local wcGrad = Instance.new("UIGradient")
	wcGrad.Rotation = 90
	wcGrad.Parent = winCard
	local wcStroke = Instance.new("UIStroke")
	wcStroke.Color = INK
	wcStroke.Thickness = 2.5
	wcStroke.Parent = winCard
	local resHead = buildHeadshot(resView, 425, 134, 150, 8)
	local crown = text(resView, "👑", 34, Color3.new(1, 1, 1), 0, nil, 10)
	place(crown, 470, 100, 60, 40)
	local gradeBadge = frame(resView, "Grade", UDim2.fromOffset(62, 62), UDim2.fromOffset(578, 206), 10)
	gradeBadge.BackgroundTransparency = 0
	gradeBadge.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	local gbc = Instance.new("UICorner")
	gbc.CornerRadius = UDim.new(0.5, 0)
	gbc.Parent = gradeBadge
	local gbs = Instance.new("UIStroke")
	gbs.Color = INK
	gbs.Thickness = 2.5
	gbs.Parent = gradeBadge
	local gradeLbl = text(gradeBadge, "C", 40, Color3.fromRGB(255, 120, 200), 3, nil, 11)
	place(gradeLbl, 0, 0, 62, 62)
	local avgBox = frame(resView, "Avg", UDim2.fromOffset(200, 64), UDim2.fromOffset(400, 306), 7)
	avgBox.BackgroundTransparency = 0
	avgBox.BackgroundColor3 = Color3.fromRGB(16, 40, 90)
	UIKit.Corner(avgBox, 6)
	local abs = Instance.new("UIStroke")
	abs.Color = INK
	abs.Thickness = 2.5
	abs.Parent = avgBox
	local avgCap = text(avgBox, "AVG SCORE", 13, Color3.new(1, 1, 1), 2, nil, 8)
	place(avgCap, 0, 4, 200, 16)
	local avgNum = text(avgBox, "0.0", 34, Color3.fromRGB(255, 225, 60), 3, nil, 8)
	place(avgNum, 0, 20, 200, 40)
	local resSub = text(resView, "", 15, Color3.new(1, 1, 1), 2, nil, 8)
	place(resSub, 380, 374, 240, 20)

	-- right: hexagon stat chart (rings, spokes, gold area filled with thin radial lines, outline and dots)
	local RADAR_CX, RADAR_CY, RADAR_R = 805, 258, 112
	local radar = frame(resView, "Radar", UDim2.fromScale(1, 1), UDim2.new(), 7)
	local radarBg = frame(
		resView,
		"RadarBg",
		UDim2.fromOffset(RADAR_R * 2 + 76, RADAR_R * 2 + 64),
		UDim2.fromOffset(RADAR_CX - RADAR_R - 38, RADAR_CY - RADAR_R - 32),
		6
	)
	radarBg.BackgroundTransparency = 0.25
	radarBg.BackgroundColor3 = Color3.fromRGB(30, 34, 48)
	UIKit.Corner(radarBg, 18)
	local function line(
		parent: Instance,
		x1: number,
		y1: number,
		x2: number,
		y2: number,
		thick: number,
		color: Color3,
		z: number,
		tr: number?
	)
		local dx, dy = x2 - x1, y2 - y1
		local len = math.sqrt(dx * dx + dy * dy)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2)
		f.Size = UDim2.fromOffset(len + 1, thick)
		f.Rotation = math.deg(math.atan2(dy, dx))
		f.BorderSizePixel = 0
		f.BackgroundColor3 = color
		f.BackgroundTransparency = tr or 0
		f.ZIndex = z
		f.Parent = parent
		return f
	end
	local function corner(i: number, r: number): (number, number)
		local a = math.rad(-90 + (i - 1) * 60)
		return RADAR_CX + math.cos(a) * r, RADAR_CY + math.sin(a) * r
	end
	for ring = 1, 4 do
		local r = RADAR_R * ring / 4
		for i = 1, 6 do
			local x1, y1 = corner(i, r)
			local x2, y2 = corner(i % 6 + 1, r)
			line(
				radar,
				x1,
				y1,
				x2,
				y2,
				if ring == 4 then 2 else 1,
				Color3.fromRGB(200, 205, 220),
				7,
				if ring == 4 then 0 else 0.5
			)
		end
	end
	for i, stat in ipairs(STATS) do
		local x, y = corner(i, RADAR_R)
		line(radar, RADAR_CX, RADAR_CY, x, y, 1, Color3.fromRGB(200, 205, 220), 7, 0.5)
		local lx, ly = corner(i, RADAR_R + 20)
		local short = string.upper(string.sub(stat, 1, 3))
		local l = text(radar, short, 14, Color3.new(1, 1, 1), 2, nil, 9)
		place(l, lx - 30, ly - 9, 60, 18)
	end
	local radarArea = frame(resView, "RadarArea", UDim2.fromScale(1, 1), UDim2.new(), 8)

	local function drawRadar(vals: { [string]: number })
		for _, c in ipairs(radarArea:GetChildren()) do
			c:Destroy()
		end
		local pts = {}
		for i, stat in ipairs(STATS) do
			local r = RADAR_R * math.clamp((vals[stat] or 0) / 100, 0.02, 1)
			local x, y = corner(i, r)
			pts[i] = { x, y, r }
		end
		local gold = Color3.fromRGB(255, 200, 40)
		-- fill: many thin spokes out to the polygon edge, interpolated between neighbouring corners
		local STEPS = 20
		for i = 1, 6 do
			local a, b = pts[i], pts[i % 6 + 1]
			for k = 0, STEPS - 1 do
				local t = k / STEPS
				line(
					radarArea,
					RADAR_CX,
					RADAR_CY,
					a[1] + (b[1] - a[1]) * t,
					a[2] + (b[2] - a[2]) * t,
					3,
					gold,
					8,
					0.45
				)
			end
		end
		for i = 1, 6 do
			local a, b = pts[i], pts[i % 6 + 1]
			line(radarArea, a[1], a[2], b[1], b[2], 3, Color3.fromRGB(255, 170, 20), 9)
			local dot = Instance.new("Frame")
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Position = UDim2.fromOffset(a[1], a[2])
			dot.Size = UDim2.fromOffset(9, 9)
			dot.BackgroundColor3 = Color3.new(1, 1, 1)
			dot.ZIndex = 10
			dot.Parent = radarArea
			local dc = Instance.new("UICorner")
			dc.CornerRadius = UDim.new(0.5, 0)
			dc.Parent = dot
			local ds = Instance.new("UIStroke")
			ds.Color = INK
			ds.Thickness = 1.5
			ds.Parent = dot
		end
		radarArea.Size = UDim2.fromScale(1, 1)
	end

	-- bottom: rewards line, next prize bar, buttons
	local rewardRow = frame(resView, "Rewards", UDim2.fromOffset(600, 26), UDim2.fromOffset(200, 428), 8)
	local function rewardChip(i: number, color: Color3, label: string): TextLabel
		local cap = text(rewardRow, label, 13, Theme.Color.TextMuted, 2, Enum.TextXAlignment.Right, 9)
		place(cap, (i - 1) * 200, 4, 80, 20)
		local v = text(rewardRow, "+0", 22, color, 3, Enum.TextXAlignment.Left, 9)
		place(v, (i - 1) * 200 + 86, 0, 110, 26)
		return v
	end
	local resCash = rewardChip(1, Color3.fromRGB(91, 255, 107), "CASH")
	local resTrophy = rewardChip(2, Color3.fromRGB(255, 205, 50), "TROPHIES")
	local resXP = rewardChip(3, Color3.fromRGB(120, 200, 255), "XP")
	local nextGoal = text(resView, "", 14, Color3.fromRGB(255, 225, 90), 2, nil, 8)
	place(nextGoal, 200, 458, 600, 18)
	local goalBar = UIKit.NewProgressBar(resView, UDim2.fromOffset(400, 12), UDim2.fromOffset(300, 479))
	local recap = text(resView, "", 13, Color3.new(1, 1, 1), 2, nil, 8)
	place(recap, 100, 494, 800, 16)
	local resButtons = frame(resView, "Buttons", UDim2.fromOffset(700, 56), UDim2.fromOffset(150, 514), 9)
	local rbl = Instance.new("UIListLayout")
	rbl.FillDirection = Enum.FillDirection.Horizontal
	rbl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rbl.Padding = UDim.new(0, 16)
	rbl.SortOrder = Enum.SortOrder.LayoutOrder
	rbl.Parent = resButtons
	local redemptionBtn = UIKit.Button({
		Color = "Purple",
		Label = "SAVE STREAK (FREE)",
		Width = 230,
		Height = 52,
		LayoutOrder = 1,
		Parent = resButtons,
		ZIndex = 10,
		OnActivated = function()
			Remotes.GetEvent("TableAction"):FireServer({ Action = "StreakChoice", Choice = "FreeBotRedemption" })
		end,
	})
	local lastMaxSeats = 2
	UIKit.Button({
		Color = "Gold",
		Label = "REMATCH",
		Width = 200,
		Height = 52,
		LayoutOrder = 2,
		Parent = resButtons,
		ZIndex = 10,
		OnActivated = function()
			Remotes.GetEvent("TableAction")
				:FireServer({ Action = if lastMaxSeats >= 3 then "QuickJoin4P" else "QuickJoin1v1" })
		end,
	})
	local lobbyBtn = UIKit.Button({
		Color = "Red",
		Label = "LEAVE",
		Width = 200,
		Height = 52,
		LayoutOrder = 3,
		Parent = resButtons,
		ZIndex = 10,
	})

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

	local function draftEntrance()
		-- cards slide in from the sides, VS punches in, the power-up row pops up one by one
		for _, c in ipairs({ { myCard, -90, MY_X }, { oppCard, 90, OPP_X } }) do
			local card, dx = c[1], c[2]
			local home = UDim2.fromOffset(c[3], CARD_Y)
			card.Root.Position = home + UDim2.fromOffset(dx, 0)
			tween(card.Root, 0.38, { Position = home }, Enum.EasingStyle.Back)
		end
		pop(vs, 1.8, 0.4)
		for i, b in ipairs(bar:GetChildren()) do
			if b:IsA("GuiObject") then
				task.delay(0.05 * i, function()
					pop(b, 0.6, 0.3)
				end)
			end
		end
	end

	local function setView(name: string)
		if name == "Draft" and view ~= "Draft" then
			task.defer(draftEntrance)
		end
		view = name
		queueView.Visible = name == "Queue"
		draftView.Visible = name == "Draft"
		sdView.Visible = name == "Showdown"
		resView.Visible = name == "Results"
		trendChip.Visible = false -- trending shows in the draft sub-line and the showdown mode label
		timerLbl.Visible = name == "Draft" or name == "Queue"
		leaveBtn.Root.Visible = name ~= "Results"
		modeLbl.Visible = name ~= "Results"
		title.Visible = name ~= "Results"
		title.Text = if name == "Showdown" then "SHOWDOWN" else GameConfig.GAME_TITLE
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

	local lastRevealKey = ""
	-- Rival card spins like yours (assigned after playReel below)
	local oppCardKey = ""
	local oppSpinning = false
	local spinOpp: (card: any, duration: number, pause: number) -> () = function(_card: any, _d: number, _p: number) end
	local reelDuration: (id: string) -> number = function(_id: string): number
		return 1
	end
	local roundTiming: (state: any) -> (number, number) = function(_state: any): (number, number)
		return 1, 0
	end

	local function paintSlots(state: any)
		local me = seatsById(state)[state.MySeatId]
		local rivalList = rivals(state)
		focusedOpp = math.clamp(focusedOpp, 1, math.max(1, #rivalList))
		local opp = rivalList[focusedOpp]
		local card = myCurrentCard(state)
		local choosing = card ~= nil and state.Phase == "Drafting" and not state.SelectedSlot and not reeling
		-- Numbers only exist here after REVEAL ALL; the best-slot hint only after SEE BEST.
		local revealed = if choosing then state.MyCardStats else nil
		local best = if choosing then state.MyBestSlot else nil
		local revealKey = if card and (revealed or best)
			then string.format("%s:%s:%s", tostring(card.Serial), tostring(revealed ~= nil), tostring(best))
			else ""
		local justRevealed = revealKey ~= "" and revealKey ~= lastRevealKey
		lastRevealKey = revealKey

		for _, stat in ipairs(STATS) do
			local row = mySlots[stat]
			local filled = me and me.Slots[stat]
			local trending = stat == state.TrendingCategory
			row.Label.Text = slotLabel(stat, false, trending)
			row.Glow.Thickness = 0
			row.Value.TextColor3 = Color3.new(1, 1, 1)
			if filled then
				row.Portrait.Root.Visible = true
				row.Portrait:Set(filled.Id)
				row.Value.Text = ""
				row.Sub.Text = nameOf(filled.Id)
				row.Box.BackgroundColor3 = statColor(stat):Lerp(Color3.new(0, 0, 0), 0.25)
				if swapMode then
					row.Glow.Thickness = if swapFirst == stat then 5 else 2
					row.Glow.Color = Color3.fromRGB(80, 200, 255)
				end
			elseif state.SelectedSlot == stat and card then
				row.Portrait.Root.Visible = true
				row.Portrait:Set(card.Id)
				row.Value.Text = "🔒"
				row.Sub.Text = "Locking " .. nameOf(card.Id)
				row.Box.BackgroundColor3 = Color3.fromRGB(110, 90, 30)
			elseif choosing then
				row.Portrait.Root.Visible = false
				row.Box.BackgroundColor3 = Color3.fromRGB(205, 206, 212)
				if revealed then
					local v = revealed[stat] or 0
					row.Value.Text = "+" .. tostring(v)
					row.Value.TextColor3 = if v >= 80
						then Color3.fromRGB(120, 255, 140)
						elseif v >= 55 then Color3.new(1, 1, 1)
						else Color3.fromRGB(255, 160, 160)
					if justRevealed then
						pop(row.Value, 1.5, 0.25)
					end
				else
					row.Value.Text = "+"
				end
				row.Sub.Text = if stat == best then "★ BEST PICK" else "Please Select..."
				if stat == best then
					row.Glow.Thickness = 4
					row.Glow.Color = Color3.fromRGB(255, 230, 80)
					if justRevealed then
						pop(row.Box, 1.25, 0.3)
					end
				end
			else
				row.Portrait.Root.Visible = false
				row.Value.Text = "+"
				row.Sub.Text = "Please Select..."
				row.Box.BackgroundColor3 = Color3.fromRGB(185, 186, 194)
			end

			row.PlusRing.Visible = false
			local orow = oppSlots[stat]
			orow.PlusRing.Visible = false
			local ofilled = opp and opp.Slots[stat]
			orow.Label.Text = slotLabel(stat, true, stat == state.TrendingCategory)
			orow.Glow.Thickness = 0
			if ofilled then
				orow.Portrait.Root.Visible = true
				orow.Portrait:Set(ofilled.Id)
				orow.Value.Text = ""
				orow.Sub.Text = nameOf(ofilled.Id)
				orow.Box.BackgroundColor3 = statColor(stat):Lerp(Color3.new(0, 0, 0), 0.35)
				if stealMode and me and me.Slots[stat] and not opp.StealShielded then
					orow.Glow.Thickness = 3
					orow.Glow.Color = Color3.fromRGB(255, 80, 80)
				end
			else
				orow.Portrait.Root.Visible = false
				orow.Value.Text = ""
				orow.Sub.Text = ""
				orow.Box.BackgroundColor3 = Color3.fromRGB(165, 166, 174)
			end
		end
		if justRevealed then
			UIKit.Play(if revealed then "RevealRare" else "Reveal")
		end
		oppName.Text = if opp then (opp.DisplayName .. (if opp.IsBot then " 🤖" else "")) else "RIVAL"
		prevOpp.Root.Visible = #rivalList > 1
		nextOpp.Root.Visible = #rivalList > 1
		if me then
			setHeadshot(myHead, me.UserId, me.IsBot)
		end
		if opp then
			setHeadshot(oppHead, opp.UserId, opp.IsBot)
			local oc = opp.CurrentCard
			local key = if oc and state.Phase == "Drafting"
				then string.format("%s:%s:%s:%s", opp.SeatId, tostring(state.Round), oc.Id, tostring(oc.Serial))
				else ""
			if key ~= "" and key ~= oppCardKey then
				oppCardKey = key
				local d, p = roundTiming(state)
				task.spawn(spinOpp, oc, d, p)
			elseif not oppSpinning then
				setCardIdentity(oppCard, if oc then oc.Id else nil)
			end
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
			UIKit.Celebrate("Big", color)
			flashScreen(color, 0.75, 0.9)
			shake(canvas, 10, 0.5)
		elseif rank >= 5 then
			UIKit.Play("RevealMythic")
			UIKit.Celebrate("Big", color)
			flashScreen(color, 0.6, 0.8)
			shake(canvas, 8, 0.45)
		elseif rank >= 4 then
			UIKit.Play("RevealLegendary")
			UIKit.Celebrate("Medium", color)
			flashScreen(color, 0.45, 0.6)
			shake(canvas, 5, 0.3)
		elseif rank >= 3 then
			UIKit.Play("RevealRare")
			flashScreen(color, 0.2, 0.35)
			UIKit.Celebrate("Small", color)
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

	reelDuration = function(id: string): number
		local rank = RARITY_RANK[rarityOf(id)] or 1
		local anim = GameConfig.ANIM
		return if rank >= 5
			then anim.ReelSecondsLegendary + 0.3
			elseif rank >= 4 then anim.ReelSecondsLegendary
			elseif rank >= 3 then anim.ReelSecondsRare
			else anim.ReelSeconds
	end
	-- Both cards of a round spin for the same time (the longer of the two) so they land together.
	roundTiming = function(state: any): (number, number)
		local dur, maxRank = 0, 0
		local me = seatsById(state)[state.MySeatId]
		local opp = rivals(state)[focusedOpp]
		for _, seat in ipairs({ me, opp }) do
			local c = seat and seat.CurrentCard
			if c then
				dur = math.max(dur, reelDuration(c.Id))
				maxRank = math.max(maxRank, RARITY_RANK[rarityOf(c.Id)] or 1)
			end
		end
		return math.max(dur, GameConfig.ANIM.ReelSeconds), if maxRank >= 4 then 0.25 else 0
	end

	local function playReel(card: any, isNew: boolean, short: boolean, syncDuration: number?, syncPause: number?)
		reeling = true
		local rarity = rarityOf(card.Id)
		local rank = RARITY_RANK[rarity] or 1
		local duration = syncDuration or reelDuration(card.Id)
		if short then
			duration = reelDuration(card.Id) * 0.6
		end
		local endPause = if short
			then (if rank >= 4 then 0.25 else 0)
			else (syncPause or (if rank >= 4 then 0.25 else 0))
		myCard.NewBadge.Visible = false
		newFlame.Visible = false
		newBanner.Visible = false
		status.Text = "ROLLING…"
		UIKit.Play("RollStart")
		myCard.Portrait:SetSilhouette(true)
		task.wait(0.2)
		myCard.Portrait:SetSilhouette(false)
		-- Sliding reel (reference look): two portrait panels scroll sideways through the card, each wrapping to the
		-- right with a new random streamer, fast at first and slowing down before the reveal.
		local art = myCard.Portrait.Root.Parent :: Frame
		local reel = Instance.new("Frame")
		reel.Name = "Reel"
		reel.BackgroundTransparency = 1
		reel.ClipsDescendants = true
		reel.Size = UDim2.fromScale(1, 1)
		reel.ZIndex = art.ZIndex + 2
		reel.Parent = art
		local w = art.AbsoluteSize.X / math.max(scale.Scale, 0.01)
		local items = {}
		for i = 1, 2 do
			local holder = Instance.new("Frame")
			holder.BackgroundTransparency = 1
			holder.ClipsDescendants = true
			holder.Size = UDim2.fromScale(1, 1)
			holder.Position = UDim2.fromOffset((i - 1) * w, 0)
			holder.ZIndex = reel.ZIndex
			holder.Parent = reel
			local pr = CharacterArt.new(holder, reel.ZIndex)
			local id = allIds[math.random(1, #allIds)]
			pr:Set(id)
			local nm = text(holder, nameOf(id), 22, Color3.new(1, 1, 1), 3, nil, reel.ZIndex + 4)
			place(nm, 6, CARD_H - 48, CARD_W - 20, 32)
			nm.TextScaled = true
			table.insert(items, { Holder = holder, Portrait = pr, Name = nm, X = (i - 1) * w })
		end
		myCard.Portrait.Root.Visible = false
		myCard.Name.Visible = false
		local t0 = os.clock()
		local last = os.clock()
		while os.clock() - t0 < duration do
			local now = os.clock()
			local dt = now - last
			last = now
			local k = math.clamp((now - t0) / duration, 0, 1)
			local speed = 160 + 2200 * (1 - k) * (1 - k) -- px per second, eases out
			for _, it in ipairs(items) do
				it.X -= speed * dt
				if it.X <= -w then
					it.X += 2 * w
					local id = allIds[math.random(1, #allIds)]
					it.Portrait:Set(id)
					it.Name.Text = nameOf(id)
					UIKit.Play("ReelTick")
				end
				it.Holder.Position = UDim2.fromOffset(it.X, 0)
			end
			if rank >= 4 and k > 0.7 then
				-- anticipation: the frame starts glowing in the real rarity colour
				myCard.Stroke.Color = (Theme.Rarity :: any)[rarity]
				myCard.Stroke.Thickness = 2 + math.sin(os.clock() * 30) * 1.5
			end
			RunService.RenderStepped:Wait()
		end
		reel:Destroy()
		myCard.Portrait.Root.Visible = true
		myCard.Name.Visible = true
		myCard.Stroke.Thickness = 2
		myCard.Stroke.Color = INK
		if endPause > 0 then
			myCard.Portrait:SetSilhouette(true)
			task.wait(endPause)
		end
		setCardIdentity(myCard, card.Id)
		revealFx(myCard, rarity)
		myCard.NewBadge.Visible = isNew
		newFlame.Visible = isNew
		newBanner.Visible = isNew
		if isNew then
			pop(myCard.NewBadge, 1.6, 0.4)
			local prof = deps.GetProfile() or {}
			newBanner.Text = string.format("NEW IN INDEX! %d/%d", prof.DiscoveredCount or 0, #allIds)
			newBanner.BackgroundTransparency = 0.15
			pop(newBanner, 1.4, 0.35)
			task.spawn(function()
				local t0 = os.clock()
				while newFlame.Visible and os.clock() - t0 < 30 do
					local k = os.clock() * 9
					newFlame.ImageTransparency = 0.15 + (math.sin(k) + 1) * 0.12
					newFlame.Size = UDim2.fromOffset(CARD_W + 70 + math.sin(k * 1.3) * 6, CARD_H + 90 + math.cos(k) * 8)
					RunService.RenderStepped:Wait()
				end
			end)
		end
		task.wait(0.35)
		reeling = false
	end

	-- Same sliding reel on the rival's card (no sounds, so only your own spin ticks).
	spinOpp = function(card: any, duration: number, endPause: number)
		oppSpinning = true
		local rarity = rarityOf(card.Id)
		-- same start beat as your own reel (silhouette flash), so both cards start and stop together
		oppCard.Portrait:SetSilhouette(true)
		task.wait(0.2)
		oppCard.Portrait:SetSilhouette(false)
		local art = oppCard.Portrait.Root.Parent :: Frame
		local reel = Instance.new("Frame")
		reel.Name = "Reel"
		reel.BackgroundTransparency = 1
		reel.ClipsDescendants = true
		reel.Size = UDim2.fromScale(1, 1)
		reel.ZIndex = art.ZIndex + 2
		reel.Parent = art
		local w = art.AbsoluteSize.X / math.max(scale.Scale, 0.01)
		local items = {}
		for i = 1, 2 do
			local holder = Instance.new("Frame")
			holder.BackgroundTransparency = 1
			holder.ClipsDescendants = true
			holder.Size = UDim2.fromScale(1, 1)
			holder.Position = UDim2.fromOffset((i - 1) * w, 0)
			holder.ZIndex = reel.ZIndex
			holder.Parent = reel
			local pr = CharacterArt.new(holder, reel.ZIndex)
			local id = allIds[math.random(1, #allIds)]
			pr:Set(id)
			local nm = text(holder, nameOf(id), 22, Color3.new(1, 1, 1), 3, nil, reel.ZIndex + 4)
			place(nm, 6, CARD_H - 48, CARD_W - 20, 32)
			nm.TextScaled = true
			table.insert(items, { Holder = holder, Portrait = pr, Name = nm, X = (i - 1) * w })
		end
		oppCard.Portrait.Root.Visible = false
		oppCard.Name.Visible = false
		local t0, last = os.clock(), os.clock()
		while os.clock() - t0 < duration and reel.Parent do
			local now = os.clock()
			local dt = now - last
			last = now
			local k = math.clamp((now - t0) / duration, 0, 1)
			local speed = 160 + 2200 * (1 - k) * (1 - k)
			for _, it in ipairs(items) do
				it.X -= speed * dt
				if it.X <= -w then
					it.X += 2 * w
					local id = allIds[math.random(1, #allIds)]
					it.Portrait:Set(id)
					it.Name.Text = nameOf(id)
				end
				it.Holder.Position = UDim2.fromOffset(it.X, 0)
			end
			RunService.RenderStepped:Wait()
		end
		reel:Destroy()
		oppCard.Portrait.Root.Visible = true
		oppCard.Name.Visible = true
		if endPause > 0 then
			oppCard.Portrait:SetSilhouette(true)
			task.wait(endPause)
			oppCard.Portrait:SetSilhouette(false)
		end
		setCardIdentity(oppCard, card.Id)
		local color = (Theme.Rarity :: any)[rarity] or Color3.new(1, 1, 1)
		oppCard.Flash.BackgroundColor3 = color
		oppCard.Flash.BackgroundTransparency = 0.3
		tween(oppCard.Flash, 0.5, { BackgroundTransparency = 1 })
		pop(oppCard.Root, 1.06, 0.25)
		oppSpinning = false
	end

	local function renderActions(state: any)
		local p = state.Powerups or {}
		local drafting = state.Phase == "Drafting"
		local last = state.Phase == "LastChance"
		local choosing = drafting and myCurrentCard(state) ~= nil and not state.SelectedSlot and not reeling
		-- count > 0: "x3", usable when it applies. count 0: "R$25", always tappable (opens the purchase prompt).
		local function setPower(btn: any, key: string, usableNow: boolean)
			local count = p[key] or 0
			if count <= 0 then
				local pk = (GameConfig.POWERUPS :: any)[key].ProductKey
				local prod = pk and (GameConfig.DEV_PRODUCTS :: any)[pk]
				btn:SetCount(if prod then ("R$" .. tostring(prod.PriceRobux)) else "x0")
				btn:SetEnabled(prod ~= nil)
				buyMode[key] = prod ~= nil
			else
				btn:SetCount("x" .. tostring(count))
				-- reference: power-ups keep their colours at all times; the server ignores a tap that does not apply
				local _ = usableNow
				btn:SetEnabled(true)
				buyMode[key] = false
			end
		end
		revealBtn.Root.Visible = drafting or last
		setPower(revealBtn, "Reveal", choosing and state.MyCardStats == nil)
		bestBtn.Root.Visible = drafting or last
		setPower(bestBtn, "SeeBest", choosing and state.MyBestSlot == nil)
		rerollBtn.Root.Visible = drafting
		setPower(rerollBtn, "Reroll", choosing)
		swapBtn.Root.Visible = false -- swap feature removed from the battle UI (2026-11-30)
		setPower(swapBtn, "Swap", true)
		swapBtn:SetLabel(if swapMode then "CANCEL" else "SWAP")
		stealBtn.Root.Visible = drafting or last
		setPower(stealBtn, "Steal", last)
		stealBtn:SetLabel(if stealMode then "CANCEL" else "STEAL")
		shuffleBtn.Root.Visible = drafting or last
		setPower(shuffleBtn, "Shuffle", true)
		readyBtn.Root.Visible = last
		local me = seatsById(state)[state.MySeatId]
		readyBtn:SetEnabled(not (me and me.Ready))
	end

	local function renderDraft(state: any)
		setView("Draft")
		modeLbl.Text = string.format(
			"%s · %s",
			if state.Mode == "ArenaAutoBattle" then "ARENA MODE" else "SHOWDOWN MODE",
			if (state.MaxSeats or 2) >= 4 then "4-PLAYER" elseif (state.MaxSeats or 2) == 3 then "1v1v1" else "1v1"
		)
		trendLbl.Text = string.format(
			"🔥 TRENDING: %s (%s)",
			string.upper(state.TrendingCategory or "—"),
			if state.Mode == "ArenaAutoBattle" then "x2 EFFECT" else "x2 POINTS"
		)
		local me = seatsById(state)[state.MySeatId]
		myName.Text = (me and me.DisplayName or "YOU") .. " (YOU)"
		trendSub.Text = string.format("ROUND %d/6", math.clamp(state.Round or 1, 1, 6))
		local prof = deps.GetProfile() or {}
		local luck = GameConfig.LUCK.BaseMultiplier
			+ (if prof.HasCollectorLuck then GameConfig.LUCK.CollectorBonus else 0)
			+ (if (prof.LuckBoostUntil or 0) > workspace:GetServerTimeNow() then GameConfig.LUCK.PassBonus else 0)
		luckLbl.Text = string.format("🍀 LUCK: %sx", (string.format("%.2f", luck):gsub("%.?0+$", "")))

		if state.Phase == "Trending" then
			timerLbl.Text = ""
			status.Text = "🔥 " .. string.upper(state.TrendingCategory) .. " is TRENDING this match!"
			pop(trendSub, 1.4, 0.4)
			setCardIdentity(myCard, nil)
		elseif state.Phase == "Drafting" then
			timerLbl.Text = tostring(state.TimeRemaining or 0)
			if (state.TimeRemaining or 0) <= 5 then
				timerLbl.TextColor3 = Color3.fromRGB(255, 90, 90)
				UIKit.Play("Countdown")
			else
				timerLbl.TextColor3 = Color3.new(1, 1, 1)
			end
			local card = myCurrentCard(state)
			local key = if card then (tostring(state.Round) .. ":" .. card.Id .. ":" .. tostring(card.Serial)) else ""
			if card and key ~= displayedCardKey then
				local rerolled = displayedCardKey ~= ""
					and string.split(displayedCardKey, ":")[1] == tostring(state.Round)
				displayedCardKey = key
				task.spawn(function()
					local d, p = roundTiming(state)
					playReel(card, state.IsCurrentCardNew == true, rerolled, d, p)
					if current then
						paintSlots(current)
						renderActions(current)
						if not current.SelectedSlot then
							status.Text = "PICK A SLOT!"
						end
					end
				end)
			elseif not reeling then
				if state.SelectedSlot then
					status.Text = "WAITING FOR OPPONENT…"
				elseif card then
					status.Text = "PICK A SLOT!"
				else
					status.Text = "Waiting…"
				end
			end
		elseif state.Phase == "LastChance" then
			timerLbl.Text = tostring(state.TimeRemaining or 0)
			status.Text = "LAST CHANCE! Shuffle, steal, or hit READY"
			setCardIdentity(myCard, nil)
			myCard.NewBadge.Visible = false
			newFlame.Visible = false
			newBanner.Visible = false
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
				Remotes.GetEvent("UsePowerup")
					:FireServer({ Powerup = "Steal", TargetSeatId = opp.SeatId, StatKey = stat })
				stealMode = false
				UIKit.Play("Lock")
				paintSlots(current)
				renderActions(current)
			end
		end)
	end
	swapBtn.Activated:Connect(function()
		if buyMode.Swap then
			buyPower("Swap")
			return
		end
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
		if buyMode.Steal then
			buyPower("Steal")
			return
		end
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
		-- The mirrored column shows the first rival's build; with 3+ players the other rivals' points are in the
		-- score panel label.
		local id = opps[1]
		if id then
			local col = {}
			for i, stat in ipairs(STATS) do
				col[stat] = sdRow(sdOppHolder, stat, i, true, 7)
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
		local seatInfo: { [string]: any } = {}
		if current then
			for _, seat in ipairs(current.Seats or {}) do
				names[seat.SeatId] = seat.DisplayName
				seatInfo[seat.SeatId] = seat
			end
		end
		-- Headshots + which streamer fills each stat (from the last draft state)
		local function fillRow(row: SdRow, seatId: string?, stat: string)
			local seat = if seatId then seatInfo[seatId] else nil
			local slot = seat and seat.Slots and seat.Slots[stat]
			if row.Thumb then
				row.Thumb:Set(if slot then slot.Id else nil)
			end
			if row.Who then
				row.Who.Text = if slot then nameOf(slot.Id) else ""
			end
		end
		local mySeat = seatInfo[s.MySeatId]
		setHeadshot(sdMyHead, if mySeat then mySeat.UserId else localPlayer.UserId, mySeat and mySeat.IsBot)
		local firstOpp = seatInfo[sdOpps[1] or ""]
		setHeadshot(sdOppHead, firstOpp and firstOpp.UserId, firstOpp == nil or firstOpp.IsBot)
		for _, stat in ipairs(STATS) do
			fillRow(sdMine[stat], s.MySeatId, stat)
			for ci, col in ipairs(sdOppCols) do
				fillRow(col[stat], sdOpps[ci], stat)
			end
		end
		sdMyName.Text = names[s.MySeatId] or localPlayer.DisplayName
		sdOppName.Text = names[sdOpps[1] or ""] or "RIVAL"
		local isAvg = s.Mode == "Average"
		local function fmtScore(v: number?): string
			return if isAvg then string.format("%.1f", v or 0) else tostring(v or 0)
		end
		myScoreLbl.Text = if isAvg then "AVG SCORE" else "YOUR POINTS"
		if #sdOpps <= 1 then
			oppScoreLbl.Text = if isAvg then "AVG SCORE" else "RIVAL POINTS"
		else
			local list = {}
			for _, id in ipairs(sdOpps) do
				table.insert(list, string.format("%s %s", string.sub(names[id] or "?", 1, 7), fmtScore(s.Points[id])))
			end
			oppScoreLbl.Text = table.concat(list, " · ")
		end
		if isAvg then
			trendLbl.Text = ""
			modeLbl.Text = "HIGHEST AVERAGE SCORE WINS"
		else
			trendLbl.Text = string.format("🔥 TRENDING: %s (x2 POINTS)", string.upper(s.Trending or "—"))
			modeLbl.Text =
				string.format("FIRST TO %d · 🔥 %s x2", s.PointsToWin or 3, string.upper(s.Trending or "—"))
		end
		local myVals = s.Values[s.MySeatId] or {}
		local WIN, LOSE, TIE = Color3.fromRGB(47, 214, 114), Color3.fromRGB(255, 61, 99), Color3.fromRGB(150, 140, 200)
		-- Numbers stay hidden until that stat's round is played; the outcome colours the portrait frame.
		local function paintRow(row: SdRow, value: number?, outcome: string?, revealed: boolean, trending: boolean)
			row.Root.BackgroundTransparency = 1
			row.Value.Text = if revealed then tostring(value or 0) else ""
			row.Value.TextTransparency = 0
			row.Value.TextColor3 = if outcome == "W" then WIN elseif outcome == "L" then LOSE else Color3.new(1, 1, 1)
			row.Mark.Text = if outcome == "W"
				then "WON"
				elseif outcome == "L" then "LOST"
				elseif outcome == "T" then "TIE"
				else ""
			row.Mark.BackgroundTransparency = if outcome then 0 else 1
			row.Mark.BackgroundColor3 = if outcome == "W" then WIN elseif outcome == "L" then LOSE else TIE
			row.Stroke.Color = if outcome == "W"
				then WIN
				elseif outcome == "L" then LOSE
				elseif trending then Theme.Color.Trending
				else INK
			row.Stroke.Thickness = if outcome or trending then 4 else 3
		end
		local flip = { W = "L", L = "W", T = "T" }
		for _, stat in ipairs(STATS) do
			local used = (s.Used and s.Used[stat]) or outcomes[stat] ~= nil or (isAvg and myVals[stat] ~= nil)
			local outcome = outcomes[stat]
			local trending = stat == s.Trending
			paintRow(sdMine[stat], myVals[stat], outcome, used, trending)
			for ci, col in ipairs(sdOppCols) do
				local vals = s.Values[sdOpps[ci]] or {}
				paintRow(col[stat], vals[stat], if outcome then flip[outcome] else nil, used, trending)
			end
		end
		-- score
		local mine = s.Points[s.MySeatId] or 0
		local theirs = 0
		for _, id in ipairs(sdOpps) do
			theirs = math.max(theirs, s.Points[id] or 0)
		end
		myScoreNum.Text = fmtScore(mine)
		oppScoreNum.Text = fmtScore(theirs)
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
		clashMyStreamer.Root.Visible = false
		clashOppStreamer.Root.Visible = false
		local pickerName = "Rival"
		if current then
			for _, seat in ipairs(current.Seats or {}) do
				if seat.SeatId == s.Picker then
					pickerName = seat.DisplayName
				end
			end
		end
		pickerLbl.Text = if isMine then "YOUR PICK! Tap your strongest stat" else (pickerName .. " is picking…")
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
						row.Stroke.Thickness = 2.5 + (math.sin(os.clock() * 8) + 1) * 1.2
						task.wait()
					end
					row.Stroke.Thickness = 2.5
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

	-- 2D "knock out" for the loser of a stat row (cartoon style):
	--   1. impact: comic "KO!"-style stamp pops at the loser, a red hit-flash, a quick shake
	--   2. launch: the loser is punched up and out, then tumbles down off-screen, spinning and fading away
	-- Everything is remembered and put back by restoreHome() for the next showdown.
	local KO_WORDS = { "KO!", "POW!", "BONK!", "WHAM!", "BOOM!" }
	local KO_COLORS = {
		Color3.fromRGB(255, 225, 60),
		Color3.fromRGB(255, 120, 60),
		Color3.fromRGB(120, 230, 255),
		Color3.fromRGB(255, 110, 200),
	}
	local FADE_PROPS = { "TextTransparency", "ImageTransparency", "BackgroundTransparency" }
	local function remember(g: GuiObject)
		if g:GetAttribute("HomeX") ~= nil then
			return
		end
		g:SetAttribute("HomeX", g.Position.X.Offset)
		g:SetAttribute("HomeY", g.Position.Y.Offset)
		g:SetAttribute("HomeSX", g.Position.X.Scale)
		g:SetAttribute("HomeSY", g.Position.Y.Scale)
		for _, d in ipairs(g:GetDescendants()) do
			if d:IsA("GuiObject") then
				for _, prop in ipairs(FADE_PROPS) do
					local ok, v = pcall(function()
						return (d :: any)[prop]
					end)
					if ok and type(v) == "number" then
						d:SetAttribute("KO_" .. prop, v)
					end
				end
			elseif d:IsA("UIStroke") then
				d:SetAttribute("KO_Transparency", d.Transparency)
			end
		end
	end
	local function fadeOut(g: GuiObject, seconds: number)
		for _, d in ipairs(g:GetDescendants()) do
			if d:IsA("GuiObject") then
				local goal = {}
				for _, prop in ipairs(FADE_PROPS) do
					if d:GetAttribute("KO_" .. prop) ~= nil then
						goal[prop] = 1
					end
				end
				if next(goal) then
					tween(d, seconds, goal)
				end
			elseif d:IsA("UIStroke") then
				tween(d, seconds, { Transparency = 1 })
			end
		end
	end
	local function koStamp(at: GuiObject)
		local scaleK = canvas.AbsoluteSize.X / 1000
		if scaleK <= 0 then
			return
		end
		local centre = (at.AbsolutePosition + at.AbsoluteSize / 2 - canvas.AbsolutePosition) / scaleK
		local word = KO_WORDS[math.random(1, #KO_WORDS)]
		local lbl = text(canvas, word, 46, KO_COLORS[math.random(1, #KO_COLORS)], 5, nil, 30)
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.Size = UDim2.fromOffset(200, 60)
		lbl.Position = UDim2.fromOffset(centre.X, centre.Y)
		lbl.Rotation = math.random(-18, 18)
		local sc = Instance.new("UIScale")
		sc.Scale = 0.2
		sc.Parent = lbl
		tween(sc, 0.16, { Scale = 1.35 }, Enum.EasingStyle.Back)
		task.delay(0.16, function()
			tween(sc, 0.12, { Scale = 1 })
		end)
		task.delay(0.55, function()
			tween(lbl, 0.3, { TextTransparency = 1, Position = lbl.Position + UDim2.fromOffset(0, -30) })
			local st = lbl:FindFirstChildWhichIsA("UIStroke", true)
			if st then
				tween(st, 0.3, { Transparency = 1 })
			end
			task.delay(0.32, function()
				lbl:Destroy()
			end)
		end)
	end
	local lastPunch = 0
	local function knockOff(g: GuiObject, dir: number)
		remember(g)
		-- one punch per knock-out moment (a win can knock the clash card and a row out together)
		if os.clock() - lastPunch > 0.15 then
			lastPunch = os.clock()
			UIKit.Play("KnockOff")
		end
		koStamp(g)
		-- red hit flash
		local flash = Instance.new("Frame")
		flash.Name = "KO_Flash"
		flash.Size = UDim2.fromScale(1, 1)
		flash.BackgroundColor3 = Color3.fromRGB(255, 60, 60)
		flash.BackgroundTransparency = 0.25
		flash.BorderSizePixel = 0
		flash.ZIndex = g.ZIndex + 8
		flash.Parent = g
		tween(flash, 0.3, { BackgroundTransparency = 1 })
		task.delay(0.32, function()
			flash:Destroy()
		end)
		shake(g, 7, 0.18)
		-- launch up-and-out, then tumble down, spinning and fading
		local home = g.Position
		task.delay(0.28, function()
			tween(
				g,
				0.18,
				{ Position = home + UDim2.fromOffset(dir * 120, -45), Rotation = dir * 25 },
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out
			)
			task.delay(0.18, function()
				tween(
					g,
					0.5,
					{ Position = home + UDim2.fromOffset(dir * 330, 220), Rotation = dir * 160 },
					Enum.EasingStyle.Quad,
					Enum.EasingDirection.In
				)
				fadeOut(g, 0.45)
				task.delay(0.5, function()
					g.Visible = false
				end)
			end)
		end)
	end
	local function restoreHome(g: GuiObject)
		local hx = g:GetAttribute("HomeX")
		if hx ~= nil then
			g.Position = UDim2.new(
				g:GetAttribute("HomeSX") or 0,
				hx,
				g:GetAttribute("HomeSY") or 0,
				g:GetAttribute("HomeY") or 0
			)
			for _, d in ipairs(g:GetDescendants()) do
				if d:IsA("GuiObject") then
					for _, prop in ipairs(FADE_PROPS) do
						local v = d:GetAttribute("KO_" .. prop)
						if v ~= nil then
							(d :: any)[prop] = v
						end
					end
				elseif d:IsA("UIStroke") then
					local v = d:GetAttribute("KO_Transparency")
					if v ~= nil then
						d.Transparency = v
					end
				end
			end
		end
		g.Rotation = 0
		g.Visible = true
	end

	local function onReveal(s: any)
		restoreHome(clashMyStreamer.Root)
		restoreHome(clashOppStreamer.Root)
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
		local best, bestId = -1, sdOpps[1]
		for _, id in ipairs(sdOpps) do
			if (r.Values[id] or 0) > best then
				best, bestId = r.Values[id] or 0, id
			end
		end
		-- Show both clashing streamers' real portraits and real names face-to-face
		local myStreamerId: string? = nil
		local oppStreamerId: string? = nil
		if current then
			for _, seat in ipairs(current.Seats or {}) do
				if seat.SeatId == s.MySeatId and seat.Slots and seat.Slots[stat] then
					myStreamerId = seat.Slots[stat].Id
				elseif bestId and seat.SeatId == bestId and seat.Slots and seat.Slots[stat] then
					oppStreamerId = seat.Slots[stat].Id
				end
			end
		end
		if myStreamerId then
			clashMyStreamer.Portrait:Set(myStreamerId)
			clashMyStreamer.Name.Text = nameOf(myStreamerId)
			clashMyStreamer.Stroke.Color = Color3.fromRGB(80, 200, 255)
			clashMyStreamer.Root.Visible = true
			pop(clashMyStreamer.Root, 1.14, 0.28)
		else
			clashMyStreamer.Root.Visible = false
		end
		if oppStreamerId then
			clashOppStreamer.Portrait:Set(oppStreamerId)
			clashOppStreamer.Name.Text = nameOf(oppStreamerId)
			clashOppStreamer.Stroke.Color = Color3.fromRGB(255, 100, 110)
			clashOppStreamer.Root.Visible = true
			pop(clashOppStreamer.Root, 1.14, 0.28)
		else
			clashOppStreamer.Root.Visible = false
		end
		clashVs.Text = "VS"
		clashMine.TextColor3 = Color3.fromRGB(120, 230, 255)
		clashOpp.TextColor3 = Color3.fromRGB(255, 140, 140)
		UIKit.CountUp(clashMine, 0, mine, 0.7)
		UIKit.CountUp(clashOpp, 0, best, 0.7)
		-- highlight the row: portrait frames take the stat colour and both numbers count up into view
		sdMine[stat].Stroke.Color = statColor(stat)
		sdMine[stat].Stroke.Thickness = 3
		UIKit.CountUp(sdMine[stat].Value, 0, mine, 0.7)
		pop(sdMine[stat].Root, 1.08, 0.25)
		for ci, col in ipairs(sdOppCols) do
			col[stat].Stroke.Color = statColor(stat)
			col[stat].Stroke.Thickness = 3
			UIKit.CountUp(col[stat].Value, 0, r.Values[sdOpps[ci]] or 0, 0.7)
		end
		task.delay(0.85, function()
			local iWon = table.find(r.Winners, s.MySeatId) ~= nil
			local tie = #r.Winners == 0
			if tie then
				clashResult.Text = if s.Mode == "Average" then "TIE!" else "TIE! No points"
				clashResult.TextColor3 = Color3.new(1, 1, 1)
				UIKit.Play("Click")
				outcomes[stat] = "T"
			elseif iWon then
				local winnerStreamer = if myStreamerId then (" · " .. nameOf(myStreamerId)) else ""
				clashResult.Text = if s.Mode == "Average"
					then "YOU WIN " .. string.upper(stat) .. "!" .. winnerStreamer
					else string.format(
						"+%d YOU!%s%s",
						r.Points,
						winnerStreamer,
						if r.IsTrending then " 🔥" else ""
					)
				clashResult.TextColor3 = Color3.fromRGB(120, 255, 140)
				clashMyStreamer.Stroke.Color = Color3.fromRGB(80, 255, 130)
				pop(clashMine, 1.6, 0.4)
				pop(clashMyStreamer.Root, 1.12, 0.3)
				shake(clashOppStreamer.Root, 5, 0.25)
				UIKit.Play("StatWin")
				outcomes[stat] = "W"
				if s.Mode == "Average" then
					knockOff(clashOppStreamer.Root, 1)
					for _, col in ipairs(sdOppCols) do
						knockOff(col[stat].Root, 1)
					end
				end
			else
				local wName = "RIVAL"
				if current then
					for _, seat in ipairs(current.Seats or {}) do
						if seat.SeatId == r.Winners[1] then
							wName = string.upper(seat.DisplayName)
						end
					end
				end
				local oppWinnerStreamer = if oppStreamerId then (" · " .. nameOf(oppStreamerId)) else ""
				clashResult.Text = if s.Mode == "Average"
					then wName .. " WINS " .. string.upper(stat) .. oppWinnerStreamer
					else string.format("+%d %s%s", r.Points, wName, oppWinnerStreamer)
				clashResult.TextColor3 = Color3.fromRGB(255, 120, 120)
				clashOppStreamer.Stroke.Color = Color3.fromRGB(255, 210, 60)
				pop(clashOpp, 1.6, 0.4)
				pop(clashOppStreamer.Root, 1.12, 0.3)
				shake(clashMine, 6, 0.3)
				shake(clashMyStreamer.Root, 5, 0.25)
				UIKit.Play("StatLose")
				outcomes[stat] = "L"
				if s.Mode == "Average" then
					knockOff(clashMyStreamer.Root, -1)
					knockOff(sdMine[stat].Root, -1)
				end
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
				then string.format(
					"🎁 %d WIN ROAD reward%s ready to claim!  Next: %s at %d 🏆",
					claimable,
					if claimable == 1 then "" else "s",
					goal.Label,
					goal.Trophies
				)
				else string.format(
					"NEXT PRIZE: %s at %d 🏆 (%d to go)",
					goal.Label,
					goal.Trophies,
					goal.Trophies - trophies
				)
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
		local names = result.Names or {}
		local seatInfo: { [string]: any } = {}
		if current then
			lastMaxSeats = current.MaxSeats or 2
			for _, seat in ipairs(current.Seats or {}) do
				seatInfo[seat.SeatId] = seat
				names[seat.SeatId] = names[seat.SeatId] or seat.DisplayName
			end
		end
		local winnerId = (result.Placements or {})[1] or result.Winner
		local winnerSeat = seatInfo[winnerId or ""]
		local winnerName = names[winnerId or ""] or "?"
		resCap.Text = if won then "WINNER · YOU!" else "WINNER"
		setHeadshot(resHead, winnerSeat and winnerSeat.UserId, winnerSeat == nil or winnerSeat.IsBot)
		wcGrad.Color = if won
			then ColorSequence.new(Color3.fromRGB(40, 140, 240), Color3.fromRGB(12, 50, 120))
			else ColorSequence.new(Color3.fromRGB(220, 40, 50), Color3.fromRGB(110, 10, 20))
		-- my board: picks, values, grade, average and the stat chart
		local myVals = (result.Values or {})[mySeatId] or {}
		local myPicks = (result.Slots or {})[mySeatId] or {}
		if not next(myPicks) and seatInfo[mySeatId] then
			for stat, slot in pairs(seatInfo[mySeatId].Slots or {}) do
				myPicks[stat] = slot.Id
			end
		end
		local sum = 0
		for _, stat in ipairs(STATS) do
			local row = resRows[stat]
			local id = myPicks[stat]
			row.Thumb:Set(id)
			row.Who.Text = if id then nameOf(id) else ""
			local v = myVals[stat] or 0
			sum += v
			row.Value.Text = tostring(v)
			row.Value.TextColor3 = if v >= 80
				then Color3.fromRGB(120, 255, 140)
				elseif v >= 55 then Color3.new(1, 1, 1)
				else Color3.fromRGB(255, 160, 160)
		end
		local myAvg = (result.Avg or {})[mySeatId] or math.round(sum / #STATS * 10) / 10
		UIKit.CountUp(avgNum, 0, myAvg, 0.9, "%.1f")
		local letter = "F"
		for _, g in ipairs(GameConfig.GRADES) do
			if myAvg >= g.Min then
				letter = g.Letter
				break
			end
		end
		gradeLbl.Text = letter
		pop(gradeBadge, 1.5, 0.4)
		drawRadar(myVals)
		local hasValues = next(myVals) ~= nil
		radar.Visible, radarArea.Visible, radarBg.Visible = hasValues, hasValues, hasValues
		if won then
			resBanner.Text = winnerName
			resBanner.TextColor3 = Color3.fromRGB(255, 225, 60)
			UIKit.Play("Victory")
			local prof = deps.GetProfile()
			local fin = prof and prof.EquippedFinisher
			UIKit.Celebrate("Big", if fin and fin ~= "" then (GameConfig.FINISHER_TINTS :: any)[fin] else nil)
			flashScreen(Color3.fromRGB(255, 225, 60), 0.4, 0.8)
		elseif myPlace == 2 and #(result.Placements or {}) >= 3 then
			resBanner.Text = winnerName
			resBanner.TextColor3 = Color3.new(1, 1, 1)
			UIKit.Play("Trophy")
			UIKit.Celebrate("Small")
		else
			resBanner.Text = winnerName
			resBanner.TextColor3 = Color3.fromRGB(255, 110, 120)
			UIKit.Play("Womp") -- womp womp womp
		end
		pop(resBanner, 1.6, 0.45)
		if result.Mode == "AvgShowdown" then
			local parts = {}
			for i, id in ipairs(result.Placements or {}) do
				table.insert(
					parts,
					string.format("%d. %s %.1f", i, string.sub(names[id] or "?", 1, 12), (result.Avg or {})[id] or 0)
				)
			end
			resSub.Text = if myPlace == 1 then "YOU PLACED 1ST!" else string.format("YOU PLACED #%d", myPlace)
			recap.Text = table.concat(parts, "   ·   ")
		elseif result.Mode == "StatShowdown" then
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
			for _, row in pairs(sdMine) do -- bring back rows knocked off last match
				restoreHome(row.Root)
			end
			restoreHome(clashMyStreamer.Root)
			restoreHome(clashOppStreamer.Root)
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
			pickerLbl.Text = if #tags > 0
				then table.concat(tags, "\n")
				elseif s.Mode == "Average" then "Every stat is revealed. Highest AVERAGE wins!"
				else "Pick stats. Higher number wins!"
			pickTrack.Visible = s.Mode ~= "Average"
			clashMine.Text, clashOpp.Text, clashVs.Text, clashResult.Text = "", "", "", ""
			clashMyStreamer.Root.Visible = false
			clashOppStreamer.Root.Visible = false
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
