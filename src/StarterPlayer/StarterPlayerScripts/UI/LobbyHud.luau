--!strict
-- INFLUENCER BATTLE lobby HUD (reference layout, original art). Everything hugs the screen edges so the centre stays open
-- for the 3D rooftop:
--   Left edge:   FREE / SHOP / SKINS / TITLES square icon tiles.
--   Right edge:  floating STARTER PACK (price chip) · PROFILE / WIN ROAD / INDEX / CRATES tiles · floating LUCK dice.
--   Top-right:   slim chips  ⏱ daily timer · PREMIUM · QUESTS.     Top-left (after Roblox buttons): ⚙ settings.
--   Bottom-left: level + trophies, FRIENDS BOOST, big cash readout.  Bottom-centre: PLAY + VS AI.
-- Phones get smaller tiles at 1:1 scale (touch targets >= 44px). Display only: buttons call back into the HUD.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local UIFolder = script.Parent
local Theme = require(UIFolder:WaitForChild("Theme"))
local UIKit = require(UIFolder:WaitForChild("UIKit"))
local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local LobbyHud = {}

export type Callbacks = {
	OnOpen: (name: string) -> (),
	OnPlay1v1: () -> (),
	OnPlay4P: () -> (),
	OnPractice: () -> (),
}

export type Hud = {
	Gui: ScreenGui,
	SetVisible: (self: Hud, visible: boolean) -> (),
	UpdateProfile: (self: Hud, profile: any) -> (),
	SetLuck: (self: Hud, multiplier: number) -> (),
	SetBadge: (self: Hud, name: string, count: number) -> (),
	PlayButton: GuiObject,
	FreeTile: GuiObject,
}

local ICON = GameConfig.UI_ICONS

-- Tile gradients (top, bottom), picked to match each icon.
local TILE_COLORS: { [string]: { Color3 } } = {
	Free = { Color3.fromRGB(255, 95, 210), Color3.fromRGB(123, 44, 245) },
	Shop = { Color3.fromRGB(255, 228, 92), Color3.fromRGB(255, 138, 31) },
	Skins = { Color3.fromRGB(127, 227, 255), Color3.fromRGB(47, 123, 255) },
	Titles = { Color3.fromRGB(215, 255, 92), Color3.fromRGB(37, 184, 74) },
	Profile = { Color3.fromRGB(255, 107, 138), Color3.fromRGB(59, 107, 255) },
	WinRoad = { Color3.fromRGB(255, 228, 92), Color3.fromRGB(232, 155, 12) },
	Index = { Color3.fromRGB(191, 240, 255), Color3.fromRGB(58, 160, 232) },
	Crates = { Color3.fromRGB(199, 125, 255), Color3.fromRGB(91, 33, 182) },
}

local function column(parent: Instance, name: string, align: Enum.HorizontalAlignment, gap: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.AutomaticSize = Enum.AutomaticSize.XY
	f.Size = UDim2.new()
	f.Parent = parent
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = align
	list.Padding = UDim.new(0, gap)
	list.Parent = f
	return f
end

local function row(parent: Instance, name: string, gap: number): Frame
	local f = column(parent, name, Enum.HorizontalAlignment.Left, gap)
	local list = f:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	return f
end

local function formatCash(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return "$" .. out:gsub("^,", "")
end

function LobbyHud.new(playerGui: PlayerGui, callbacks: Callbacks): Hud
	local gui = Instance.new("ScreenGui")
	gui.Name = "IB_LobbyHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 9
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = playerGui

	-- Roblox's player list covers the right column; leaderboards live on the in-world towers instead.
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)

	local scale = Instance.new("UIScale")
	scale.Parent = gui

	-- The camera viewport is tiny for the first frames after join; wait for the real size before choosing a layout.
	local cam = Workspace.CurrentCamera
	local waited = 0
	while cam and cam.ViewportSize.Y < 100 and waited < 3 do
		waited += task.wait()
	end
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local compact = vp.Y < 520

	local tileSize = if compact then 52 else 78 -- ~12% smaller than before
	local floatSize = if compact then 48 else 70
	local gap = if compact then 8 else 12
	local edge = if compact then 10 else 22

	local function updateScale()
		local c = Workspace.CurrentCamera
		if not c then
			return
		end
		local v = c.ViewportSize
		-- Phones are authored at 1:1 so touch targets stay >= 44px; desktop scales with the screen height.
		scale.Scale = if compact then 1 else math.clamp(v.Y / 800, 0.75, 1.35)
	end
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	end
	updateScale()

	local tiles: { [string]: UIKit.Tile } = {}
	local chips: { [string]: UIKit.SlimChip } = {}

	local function mkTile(parent: Instance, key: string, label: string, order: number)
		local colors = TILE_COLORS[key]
		tiles[key] = UIKit.Tile({
			Label = label,
			Image = (ICON :: any)[key],
			Top = colors[1],
			Bottom = colors[2],
			Size = tileSize,
			LayoutOrder = order,
			Parent = parent,
			OnActivated = function()
				callbacks.OnOpen(key)
			end,
		})
	end

	-- Left edge: 2x2 tile grid (Studs layout), vertically centred.
	local left = Instance.new("Frame")
	left.Name = "LeftTiles"
	left.BackgroundTransparency = 1
	left.Size = UDim2.fromOffset(tileSize * 2 + gap, tileSize * 2 + gap + 8)
	left.Parent = gui
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(tileSize, tileSize)
	grid.CellPadding = UDim2.fromOffset(gap, gap + 4)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = left
	left.AnchorPoint = Vector2.new(0, 0.5)
	left.Position = UDim2.new(0, edge, 0.5, if compact then -8 else -20)
	mkTile(left, "Free", "FREE", 1)
	mkTile(left, "Shop", "SHOP", 2)
	mkTile(left, "Skins", "SKINS", 3)
	mkTile(left, "Titles", "TITLES", 4)

	-- Right edge: starter pack float, 4 tiles, luck float.
	local right = column(gui, "RightTiles", Enum.HorizontalAlignment.Center, gap)
	right.AnchorPoint = Vector2.new(1, 0.5)
	right.Position = UDim2.new(1, -edge + (if compact then 0 else 6), 0.5, if compact then -14 else -6)
	local starter = UIKit.FloatIcon({
		Label = "BUNDLE",
		Image = ICON.StarterPack,
		Size = floatSize,
		Price = "R$ " .. tostring(GameConfig.DEV_PRODUCTS.CreatorBundle.PriceRobux),
		LayoutOrder = 0,
		Parent = right,
		OnActivated = function()
			callbacks.OnOpen("StarterPack")
		end,
	})
	if compact then
		-- On phones the full column won't fit vertically; the starter pack floats beside the top-right chips.
		starter.Root.Parent = gui
		starter.Root.AnchorPoint = Vector2.new(1, 0)
		starter.Root.Position = UDim2.new(1, -edge - tileSize - 12, 0, 64)
	end
	mkTile(right, "Profile", "PROFILE", 1)
	mkTile(right, "WinRoad", "WIN ROAD", 2)
	mkTile(right, "Index", "INDEX", 3)
	mkTile(right, "Crates", "CRATES", 4)
	-- Luck dice gets its own bottom-right corner so the right column never runs off short screens.
	local luck = UIKit.FloatIcon({
		Label = "1X LUCK",
		Image = ICON.Luck,
		Size = if compact then floatSize else 72,
		Parent = gui,
		OnActivated = function()
			callbacks.OnOpen("Luck")
		end,
	})

	luck.Root.AnchorPoint = Vector2.new(1, 1)
	luck.Root.Position = UDim2.new(1, -edge + 8, 1, -edge + 4)
	if compact then
		-- Phones: Roblox's jump button owns the bottom-right corner, so the dice sits after the cash readout.
		luck.Root.AnchorPoint = Vector2.new(0, 1)
		luck.Root.Position = UDim2.new(0, edge + 196, 1, -edge + 4)
	end

	-- Top-right slim chips.
	local topRight = row(gui, "TopRightChips", 10)
	topRight.AnchorPoint = Vector2.new(1, 0)
	topRight.Position = UDim2.new(1, -edge, 0, if compact then 6 else 12)
	local chipH = if compact then 30 else 34
	chips.Timer = UIKit.SlimChip({
		Label = "⏱ 00:00:00",
		Top = Color3.fromRGB(140, 245, 90),
		Bottom = Color3.fromRGB(47, 179, 58),
		Width = if compact then 104 else 132,
		Height = chipH,
		LayoutOrder = 1,
		Parent = topRight,
		OnActivated = function()
			callbacks.OnOpen("Free")
		end,
	})
	chips.Premium = UIKit.SlimChip({
		Label = "PASSES",
		Top = Color3.fromRGB(192, 132, 252),
		Bottom = Color3.fromRGB(124, 58, 237),
		Width = if compact then 92 else 116,
		Height = chipH,
		LayoutOrder = 2,
		Parent = topRight,
		OnActivated = function()
			callbacks.OnOpen("Premium")
		end,
	})
	chips.Quests = UIKit.SlimChip({
		Label = "QUESTS",
		Top = Color3.fromRGB(255, 228, 92),
		Bottom = Color3.fromRGB(245, 158, 11),
		Width = if compact then 86 else 108,
		Height = chipH,
		LayoutOrder = 3,
		Parent = topRight,
		OnActivated = function()
			callbacks.OnOpen("Quests")
		end,
	})
	if compact then
		chips.Timer.Root.Visible = false
	end

	-- Settings gear, just right of Roblox's own top-left buttons (like the reference).
	local gear = UIKit.Button({
		Color = "Blue",
		Label = "⚙️",
		Width = 46,
		Height = 44,
		TextSize = 24,
		Parent = gui,
		OnActivated = function()
			callbacks.OnOpen("Settings")
		end,
	})
	-- Sit right after Roblox's own top-left buttons, same height and bottom line (GuiService.TopbarInset is the free
	-- topbar space to their right, in screen pixels; this gui uses DeviceSafeInsets so subtract its origin).
	gear.Root.AnchorPoint = Vector2.new(0, 1)
	local function alignGear()
		local inset = GuiService.TopbarInset
		-- AbsolutePosition is measured below the topbar, TopbarInset from the very top of the screen
		local origin = gui.AbsolutePosition + GuiService:GetGuiInset()
		if inset.Height <= 0 then
			gear.Root.Position = UDim2.fromOffset(if compact then 172 else 200, if compact then 48 else 56)
			return
		end
		-- Roblox draws 44px buttons 12px from the top: match that size and bottom edge. The HUD's UIScale shrinks
		-- every offset, so divide by it to land on real screen pixels.
		local s = if scale.Scale > 0 then scale.Scale else 1
		gear.Root.Size = UDim2.fromOffset(44 / s, 44 / s)
		gear.Root.Position = UDim2.fromOffset((inset.Min.X - origin.X + 4) / s, (inset.Max.Y - origin.Y - 2) / s)
	end
	alignGear()
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(alignGear)
	gui:GetPropertyChangedSignal("AbsolutePosition"):Connect(alignGear)
	scale:GetPropertyChangedSignal("Scale"):Connect(alignGear)

	-- (Top-centre SHOP / PROFILE / WIN ROAD tab bar removed 2026-11-30: each duplicated a side tile.)

	-- Bottom-left currency.
	local bottomLeft = column(gui, "Currency", Enum.HorizontalAlignment.Left, 2)
	bottomLeft.AnchorPoint = Vector2.new(0, 1)
	bottomLeft.Position = UDim2.new(0, edge, 1, -edge)
	local levelLbl = UIKit.Text(bottomLeft, {
		Text = "🏆 0",
		Font = Theme.Font.Display,
		Size = if compact then 20 else 26,
		Color = Color3.fromRGB(150, 220, 255),
		Outline = 3.5,
		XAlign = Enum.TextXAlignment.Left,
		Name = "Level",
	})
	levelLbl.AutomaticSize = Enum.AutomaticSize.X
	levelLbl.Size = UDim2.fromOffset(0, if compact then 24 else 32)
	levelLbl.LayoutOrder = -2
	local boost = UIKit.Text(bottomLeft, {
		Text = "FRIENDS BOOST: +0%",
		Font = Theme.Font.Display,
		Size = 26,
		Color = Color3.fromRGB(255, 212, 59),
		Outline = 3.5,
		XAlign = Enum.TextXAlignment.Left,
		Name = "FriendsBoost",
	})
	boost.AutomaticSize = Enum.AutomaticSize.X
	boost.Size = UDim2.fromOffset(0, 32)
	boost.LayoutOrder = 1
	boost.Visible = not compact
	local cashRow = row(bottomLeft, "CashRow", 10)
	cashRow.LayoutOrder = 2
	local cashIcon = Instance.new("ImageLabel")
	cashIcon.Name = "CashIcon"
	cashIcon.BackgroundTransparency = 1
	cashIcon.Image = ICON.StarterPack
	cashIcon.ScaleType = Enum.ScaleType.Fit
	cashIcon.Size = UDim2.fromOffset(if compact then 34 else 48, if compact then 34 else 48)
	cashIcon.LayoutOrder = 1
	cashIcon.Parent = cashRow
	local cash = UIKit.Text(cashRow, {
		Text = "$0",
		Font = Theme.Font.Display,
		Size = if compact then 30 else 44,
		Color = Color3.fromRGB(91, 255, 107),
		Outline = 4,
		XAlign = Enum.TextXAlignment.Left,
		Name = "Cash",
	})
	cash.AutomaticSize = Enum.AutomaticSize.X
	cash.Size = UDim2.fromOffset(0, if compact then 40 else 54)
	cash.LayoutOrder = 2
	UIKit.Button({
		Color = "Green",
		Label = "+",
		Width = 46,
		Height = 44,
		TextSize = 30,
		LayoutOrder = 3,
		Parent = cashRow,
		OnActivated = function()
			callbacks.OnOpen("Cash") -- Robux cash packs (GET CASH)
		end,
	})

	-- Bottom-centre: PLAY (quick match, a real rival if one is waiting) + VS AI (instant practice).
	local playRow = row(gui, "PlayRow", 12)
	playRow.AnchorPoint = Vector2.new(0.5, 1)
	playRow.Position = UDim2.new(0.5, if compact then 70 else 0, 1, -edge)
	-- Wide level bar above PLAY (Studs layout)
	local barW = if compact then 290 else 400
	local xpTrack = Instance.new("Frame")
	xpTrack.Name = "LevelBar"
	xpTrack.AnchorPoint = Vector2.new(0.5, 1)
	xpTrack.Position = UDim2.new(0.5, if compact then 70 else 0, 1, -edge - (if compact then 66 else 82))
	xpTrack.Size = UDim2.fromOffset(barW, if compact then 22 else 26)
	xpTrack.BackgroundColor3 = Color3.fromRGB(44, 47, 56)
	xpTrack.Parent = gui
	UIKit.Corner(xpTrack, 6)
	local xs = Instance.new("UIStroke")
	xs.Color = Color3.fromRGB(17, 18, 23)
	xs.Thickness = 2
	xs.Parent = xpTrack
	local xpFill = Instance.new("Frame")
	xpFill.Name = "Fill"
	xpFill.BackgroundColor3 = Color3.fromRGB(255, 160, 40)
	xpFill.Size = UDim2.fromScale(0, 1)
	xpFill.Parent = xpTrack
	UIKit.Corner(xpFill, 6)
	local xfg = Instance.new("UIGradient")
	xfg.Rotation = 90
	xfg.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200))
	xfg.Parent = xpFill
	local xpText = UIKit.Text(xpTrack, {
		Text = "Level 1",
		Size = if compact then 15 else 18,
		Outline = 2.5,
		Name = "LevelText",
		ZIndex = 3,
	})
	xpText.Size = UDim2.fromScale(1, 1)
	local quick = UIKit.Button({
		Color = "Green",
		Label = "PLAY",
		Icon = "⚔️",
		Width = if compact then 150 else 210,
		Height = if compact then 50 else 62,
		TextSize = if compact then 24 else 30,
		LayoutOrder = 1,
		Parent = playRow,
		OnActivated = callbacks.OnPlay1v1,
	})
	UIKit.Button({
		Color = "Blue",
		Label = "VS AI",
		Icon = "🤖",
		Width = if compact then 120 else 150,
		Height = if compact then 50 else 62,
		TextSize = if compact then 18 else 22,
		LayoutOrder = 2,
		Parent = playRow,
		OnActivated = callbacks.OnPractice,
	})

	-- Daily chip: "CLAIM!" when the server says today's reward is ready, else the server-time countdown.
	local dailyInfo: any = nil
	task.spawn(function()
		while gui.Parent do
			if dailyInfo and dailyInfo.CanClaim then
				chips.Timer:SetLabel("🎁 CLAIM!")
			else
				local target = if dailyInfo then dailyInfo.NextClaimAt else (math.floor(os.time() / 86400) + 1) * 86400
				local secs = math.max(0, math.floor(target - Workspace:GetServerTimeNow()))
				chips.Timer:SetLabel(
					string.format("⏱ %02d:%02d:%02d", math.floor(secs / 3600), math.floor(secs / 60) % 60, secs % 60)
				)
			end
			task.wait(1)
		end
	end)

	-- Friends boost: +10% per friend in this server, capped at +50% (display; payout wiring is Phase 6).
	local function refreshFriends()
		local lp = Players.LocalPlayer
		local n = 0
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= lp then
				local ok, isFriend = pcall(function()
					return lp:IsFriendsWith(p.UserId)
				end)
				if ok and isFriend then
					n += 1
				end
			end
		end
		boost.Text = string.format("FRIENDS BOOST: +%d%%", math.min(n * 10, 50))
	end
	Players.PlayerAdded:Connect(refreshFriends)
	Players.PlayerRemoving:Connect(function()
		task.defer(refreshFriends)
	end)
	task.spawn(refreshFriends)

	local luckBoostUntil = 0
	local baseLuck = 1
	local hud = {} :: Hud
	hud.Gui = gui
	hud.PlayButton = quick.Root
	hud.FreeTile = tiles.Free.Root
	function hud.SetVisible(_self: Hud, visible: boolean)
		gui.Enabled = visible
	end
	function hud.UpdateProfile(_self: Hud, profile: any)
		cash.Text = formatCash(profile.Cash or 0)
		levelLbl.Text = string.format("🏆 %d", profile.Trophies or 0)
		xpText.Text =
			string.format("Level %d  ·  %d / %d XP", profile.Level or 1, profile.XP or 0, profile.XPNeeded or 100)
		xpFill.Size = UDim2.fromScale(math.clamp((profile.XP or 0) / math.max(1, profile.XPNeeded or 100), 0, 1), 1)
		dailyInfo = profile.Daily
		local badges = profile.Badges or {}
		hud:SetBadge("Free", badges.Free or 0)
		hud:SetBadge("Quests", badges.Quests or 0)
		hud:SetBadge("WinRoad", badges.WinRoad or 0)
		hud:SetBadge("Crates", badges.Crates or 0)
		luckBoostUntil = profile.LuckBoostUntil or 0
		hud:SetLuck(
			GameConfig.LUCK.BaseMultiplier + (if profile.HasCollectorLuck then GameConfig.LUCK.CollectorBonus else 0)
		)
	end
	function hud.SetLuck(_self: Hud, multiplier: number)
		baseLuck = multiplier
		local secsLeft = luckBoostUntil - Workspace:GetServerTimeNow()
		local m = multiplier + (if secsLeft > 0 then GameConfig.LUCK.PassBonus else 0)
		local label = string.format("%sX LUCK", (string.format("%.2f", m):gsub("%.?0+$", "")))
		if secsLeft > 0 then
			label = string.format("%s %d:%02d", label, secsLeft // 60, math.floor(secsLeft % 60))
		end
		luck:SetLabel(label)
	end
	task.spawn(function()
		while gui.Parent do
			if luckBoostUntil > 0 then
				hud:SetLuck(baseLuck)
			end
			task.wait(1)
		end
	end)
	function hud.SetBadge(_self: Hud, name: string, count: number)
		local t = tiles[name]
		if t then
			t:SetBadge(count)
			return
		end
		local c = chips[name]
		if c then
			c:SetBadge(count)
		end
	end
	return hud
end

return LobbyHud
