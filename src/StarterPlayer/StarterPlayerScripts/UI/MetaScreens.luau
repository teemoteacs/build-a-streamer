--!strict
-- Lobby meta screens (Figma: Screens / Daily Rewards + Components / Modal). Built from UIKit.Modal.
-- Live today: Skins + Titles (BuyCosmetic remote), Profile, Settings, Invite (SocialService prompt).
-- Display-only until Phase 6 wires the server: Daily / Playtime / Group claims, Win Road claims, Quests,
-- Crates, Starter Pack. Those buttons are disabled and labelled SOON so nothing pretends to work.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local UIFolder = script.Parent
local Theme = require(UIFolder:WaitForChild("Theme"))
local UIKit = require(UIFolder:WaitForChild("UIKit"))
local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local MetaScreens = {}

export type Deps = {
	Manager: UIKit.ModalManager,
	ScreenGui: ScreenGui,
	Toast: (message: string) -> (),
	BuyOrEquip: (cosmeticId: string) -> (),
}

export type Screens = {
	Open: (self: Screens, name: string) -> boolean,
	Refresh: (self: Screens, profile: any) -> (),
}

local function scrollList(parent: Instance, gap: number): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Name = "List"
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Size = UDim2.new(1, -24, 1, -24)
	s.Position = UDim2.fromOffset(12, 12)
	s.ScrollBarThickness = 8
	s.ScrollBarImageColor3 = Theme.Color.OutlineSoft
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.ZIndex = 27
	s.Parent = parent
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, gap)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = s
	local p = Instance.new("UIPadding")
	p.PaddingRight = UDim.new(0, 12)
	p.PaddingBottom = UDim.new(0, 8)
	p.Parent = s
	return s
end

-- One list row: title + subtitle on the left, optional button on the right.
local function listRow(parent: Instance, order: number, title: string, sub: string?, accent: Color3?): Frame
	local r = Instance.new("Frame")
	r.Name = "Row_" .. title
	r.Size = UDim2.new(1, 0, 0, 68)
	r.BackgroundColor3 = Theme.Color.Panel
	r.LayoutOrder = order
	r.ZIndex = 28
	r.Parent = parent
	UIKit.Corner(r, Theme.Radius.MD)
	UIKit.Outline(r, 3, accent)
	local t = UIKit.Text(r, {
		Text = title,
		Size = Theme.TextSize.LabelL,
		Outline = 2,
		XAlign = Enum.TextXAlignment.Left,
		Name = "Title",
		ZIndex = 29,
	})
	t.Size = UDim2.new(1, -220, 0, 30)
	t.Position = UDim2.fromOffset(16, if sub then 6 else 19)
	if sub then
		local s = UIKit.Text(r, {
			Text = sub,
			Size = Theme.TextSize.BodyS,
			Color = Theme.Color.TextMuted,
			XAlign = Enum.TextXAlignment.Left,
			Name = "Sub",
			ZIndex = 29,
		})
		s.Size = UDim2.new(1, -220, 0, 22)
		s.Position = UDim2.fromOffset(16, 38)
	end
	return r
end

local function rowButton(row: Frame, color: Theme.ButtonColor, label: string, onActivated: (() -> ())?): UIKit.Button
	local b = UIKit.Button({
		Color = color,
		Label = label,
		Height = 44,
		TextSize = 18,
		ZIndex = 29,
		OnActivated = onActivated,
	})
	b.Root.AnchorPoint = Vector2.new(1, 0.5)
	b.Root.Position = UDim2.new(1, -12, 0.5, -2)
	b.Root.Parent = row
	return b
end

local function soon(row: Frame): UIKit.Button
	local b = rowButton(row, "Purple", "SOON")
	b:SetEnabled(false)
	return b
end

local function rankName(trophies: number): string
	local name = GameConfig.TROPHY_RANKS[1].Name
	for _, r in ipairs(GameConfig.TROPHY_RANKS) do
		if trophies >= r.MinTrophies then
			name = r.Name
		end
	end
	return name
end

function MetaScreens.new(deps: Deps): Screens
	local manager = deps.Manager
	local gui = deps.ScreenGui
	local profile: any = {}
	local modals: { [string]: UIKit.Modal } = {}
	local refreshers: { () -> () } = {}

	local function modal(key: string, title: string, w: number, h: number): UIKit.Modal
		local m = UIKit.Modal(manager, gui, { Title = title, Width = w, Height = h })
		modals[key] = m
		return m
	end

	----------------------------------------------------------------- DAILY / GROUP / PLAYTIME / INVITE
	local daily = modal("Free", "DAILY REWARDS", 1000, 600)
	local tabBody = Instance.new("Frame")
	tabBody.Name = "TabBody"
	tabBody.BackgroundTransparency = 1
	tabBody.Size = UDim2.new(1, -24, 0, 300)
	tabBody.Position = UDim2.fromOffset(12, 12)
	tabBody.ZIndex = 27
	tabBody.Parent = daily.Body

	local pages: { [string]: Frame } = {}
	local function page(name: string): Frame
		local p = Instance.new("Frame")
		p.Name = name
		p.BackgroundTransparency = 1
		p.Size = UDim2.fromScale(1, 1)
		p.Visible = false
		p.ZIndex = 27
		p.Parent = tabBody
		pages[name] = p
		return p
	end

	-- DAILY: 7-day strip
	local dailyPage = page("DAILY")
	local strip = Instance.new("Frame")
	strip.BackgroundTransparency = 1
	strip.Size = UDim2.new(1, 0, 0, 180)
	strip.ZIndex = 27
	strip.Parent = dailyPage
	local stripLayout = Instance.new("UIListLayout")
	stripLayout.FillDirection = Enum.FillDirection.Horizontal
	stripLayout.Padding = UDim.new(0, 10)
	stripLayout.Parent = strip
	for i, reward in ipairs(GameConfig.DAILY_REWARDS) do
		local tile = Instance.new("Frame")
		tile.Name = "Day" .. i
		tile.Size = UDim2.new(1 / 7, -9, 1, 0)
		tile.BackgroundColor3 = if i == 1 then Theme.Button.Gold.Base else Theme.Color.Panel
		tile.ZIndex = 28
		tile.Parent = strip
		UIKit.Corner(tile, Theme.Radius.LG)
		UIKit.Outline(tile, 4, if i == 7 then Theme.Rarity.Legendary else nil)
		local d = UIKit.Text(tile, { Text = "DAY " .. i, Size = Theme.TextSize.LabelL, Outline = 2, ZIndex = 29 })
		d.Size = UDim2.new(1, 0, 0, 34)
		d.Position = UDim2.fromOffset(0, 10)
		local rw = UIKit.Text(tile, {
			Text = reward.Label,
			Font = Theme.Font.Display,
			Size = 22,
			Color = if i == 1 then Theme.Color.Text else Theme.Color.TextGold,
			Outline = 3,
			ZIndex = 29,
		})
		rw.Size = UDim2.new(1, -8, 0, 30)
		rw.Position = UDim2.fromOffset(4, 104)
		rw.TextWrapped = true
		-- Reward art (original icons): cash bundle, dice for rerolls, chair for cosmetics.
		local art = Instance.new("ImageLabel")
		art.Name = "RewardArt"
		art.BackgroundTransparency = 1
		art.ScaleType = Enum.ScaleType.Fit
		art.Image = if reward.CosmeticId
			then GameConfig.UI_ICONS.Skins
			elseif reward.FreeRerolls then GameConfig.UI_ICONS.Luck
			else GameConfig.UI_ICONS.StarterPack
		art.AnchorPoint = Vector2.new(0.5, 0)
		art.Size = UDim2.fromOffset(62, 62)
		art.Position = UDim2.new(0.5, 0, 0, 42)
		art.ZIndex = 29
		art.Parent = tile
		if reward.Cash or reward.FreeRerolls or reward.CosmeticId then
			rw.Text = (rw.Text:gsub("^[^%w%$]+%s*", ""))
		end
		local st = UIKit.Text(tile, {
			Text = if i == 1 then "TODAY" else "LOCKED",
			Size = Theme.TextSize.LabelS,
			ZIndex = 29,
		})
		st.Size = UDim2.new(1, 0, 0, 24)
		st.Position = UDim2.new(0, 0, 1, -34)
	end
	local dailyCtas = Instance.new("Frame")
	dailyCtas.BackgroundTransparency = 1
	dailyCtas.Size = UDim2.new(1, 0, 0, 64)
	dailyCtas.Position = UDim2.fromOffset(0, 196)
	dailyCtas.ZIndex = 27
	dailyCtas.Parent = dailyPage
	local ctaLayout = Instance.new("UIListLayout")
	ctaLayout.SortOrder = Enum.SortOrder.LayoutOrder
	ctaLayout.FillDirection = Enum.FillDirection.Horizontal
	ctaLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	ctaLayout.Padding = UDim.new(0, 12)
	ctaLayout.Parent = dailyCtas
	local claimBtn =
		UIKit.Button({ Color = "Green", Label = "CLAIM DAY 1", Icon = "🎁", Parent = dailyCtas, ZIndex = 28 })
	claimBtn:SetCount("SOON")
	claimBtn:SetEnabled(false)
	local skipBtn =
		UIKit.Button({ Color = "Purple", Label = "SKIP DAY", Icon = "⏭", Parent = dailyCtas, ZIndex = 28 })
	skipBtn:SetCount("R$")
	skipBtn:SetEnabled(false)
	local nextLbl = UIKit.Text(dailyCtas, {
		Text = "Claims go live in the next update",
		Size = Theme.TextSize.LabelM,
		Color = Theme.Color.TextMuted,
		ZIndex = 28,
	})
	nextLbl.AutomaticSize = Enum.AutomaticSize.X
	nextLbl.Size = UDim2.fromOffset(0, 40)
	nextLbl.LayoutOrder = 3
	claimBtn.Root.LayoutOrder = 1
	skipBtn.Root.LayoutOrder = 2

	-- GROUP
	local groupPage = page("GROUP")
	local gl = scrollList(groupPage, 10)
	soon(listRow(gl, 1, "👥 Join the group", "+$500 once, +5% cash while in the group"))
	-- PLAYTIME
	local playPage = page("PLAYTIME")
	local pl = scrollList(playPage, 10)
	for i, t in ipairs(GameConfig.PLAYTIME_REWARDS) do
		soon(listRow(pl, i, string.format("⏳ Play %d min", t.Minutes), "Reward: " .. t.Label))
	end
	-- INVITE (live: native Roblox invite prompt)
	local invPage = page("INVITE")
	local il = scrollList(invPage, 10)
	local invRow = listRow(il, 1, "📨 Invite friends", "Play together for the Friends Boost (+10% cash each)")
	rowButton(invRow, "Green", "INVITE", function()
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(Players.LocalPlayer)
		end)
		if ok and can then
			pcall(function()
				SocialService:PromptGameInvite(Players.LocalPlayer)
			end)
		else
			deps.Toast("Invites aren't available right now.")
		end
	end)

	local tabsHolder = Instance.new("Frame")
	tabsHolder.BackgroundTransparency = 1
	tabsHolder.Size = UDim2.new(1, -24, 0, 52)
	tabsHolder.Position = UDim2.fromOffset(12, 318)
	tabsHolder.ZIndex = 27
	tabsHolder.Parent = daily.Body
	local selectTab = UIKit.Tabs(tabsHolder, { "DAILY", "GROUP", "PLAYTIME", "INVITE" }, function(name)
		for n, p in pairs(pages) do
			p.Visible = n == name
		end
	end)
	selectTab("DAILY")

	-- Pro Rooftop gate
	local gate = UIKit.Panel(
		daily.Body,
		UDim2.new(1, -24, 0, 110),
		UDim2.new(0, 12, 1, -122),
		Theme.Color.Panel,
		Theme.Rarity.Legendary
	)
	gate.ZIndex = 27
	local gateTitle = UIKit.Text(gate, {
		Text = "🔒 PRO ROOFTOP",
		Font = Theme.Font.Display,
		Size = 28,
		Color = Theme.Rarity.Legendary,
		Outline = 3,
		XAlign = Enum.TextXAlignment.Left,
		ZIndex = 28,
	})
	gateTitle.Size = UDim2.new(0.5, 0, 0, 36)
	gateTitle.Position = UDim2.fromOffset(16, 8)
	local gateProg = UIKit.Text(gate, {
		Text = "WIN 10 MATCHES 0/10",
		Size = Theme.TextSize.LabelL,
		Outline = 2,
		XAlign = Enum.TextXAlignment.Left,
		ZIndex = 28,
	})
	gateProg.Size = UDim2.new(0.5, 0, 0, 26)
	gateProg.Position = UDim2.fromOffset(16, 46)
	local barBg = Instance.new("Frame")
	barBg.BackgroundColor3 = Theme.Color.Outline
	barBg.Size = UDim2.new(0.42, 0, 0, 14)
	barBg.Position = UDim2.fromOffset(16, 80)
	barBg.ZIndex = 28
	barBg.Parent = gate
	UIKit.Corner(barBg, 7)
	local barFill = Instance.new("Frame")
	barFill.BackgroundColor3 = Theme.Button.Gold.Base
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.ZIndex = 29
	barFill.Parent = barBg
	UIKit.Corner(barFill, 7)
	local perks = UIKit.Text(gate, {
		Text = "✔ 2v2 Team Tables\n✔ Better odds  ✔ VIP studio",
		Size = Theme.TextSize.BodyM,
		Color = Theme.Color.TextMuted,
		XAlign = Enum.TextXAlignment.Left,
		ZIndex = 28,
	})
	perks.Size = UDim2.new(0.28, 0, 0, 50)
	perks.Position = UDim2.new(0.47, 0, 0, 28)
	local unlock = UIKit.Button({
		Color = "Gold",
		Label = "UNLOCK",
		Icon = "⚡",
		Count = "99 R$",
		ZIndex = 28,
		OnActivated = function()
			local pass = GameConfig.GAMEPASSES.ProRooftopVIP
			if pass.Id ~= 0 then
				MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, pass.Id)
			else
				deps.Toast("Pro Rooftop pass isn't on sale yet.")
			end
		end,
	})
	unlock.Root.AnchorPoint = Vector2.new(1, 0.5)
	unlock.Root.Position = UDim2.new(1, -16, 0.5, 0)
	unlock.Root.Parent = gate
	table.insert(refreshers, function()
		local wins = profile.Wins or 0
		local owned = profile.HasProRooftopPass == true
		local unlocked = owned or wins >= GameConfig.REWARDS.ProRooftopMinWins
		gateTitle.Text = if unlocked then "🔓 PRO ROOFTOP UNLOCKED" else "🔒 PRO ROOFTOP"
		gateProg.Text = string.format("WIN 10 MATCHES %d/10", math.min(wins, 10))
		barFill.Size = UDim2.fromScale(math.clamp(wins / GameConfig.REWARDS.ProRooftopMinWins, 0, 1), 1)
		unlock.Root.Visible = not unlocked
	end)

	----------------------------------------------------------------- SKINS (chairs) & TITLES — live
	local function cosmeticScreen(key: string, title: string, category: string)
		local m = modal(key, title, 620, 520)
		local list = scrollList(m.Body, 10)
		local rows: { [string]: UIKit.Button } = {}
		local order = 0
		for id, item in pairs(GameConfig.COSMETIC_SHOP :: any) do
			if item.Category == category then
				order += 1
				local r = listRow(
					list,
					item.CostCash * 10 + order,
					item.Name,
					if item.CostCash > 0 then ("$" .. tostring(item.CostCash)) else "Free"
				)
				rows[id] = rowButton(r, "Green", "BUY", function()
					deps.BuyOrEquip(id)
				end)
			end
		end
		table.insert(refreshers, function()
			local owned = profile.OwnedCosmetics or {}
			for id, b in pairs(rows) do
				local item = (GameConfig.COSMETIC_SHOP :: any)[id]
				local equipped = (category == "Chair" and profile.EquippedChair == id)
					or (category == "Title" and profile.EquippedTitle == item.Name)
				if equipped then
					b:SetLabel("EQUIPPED")
					b:SetColor("Gold")
					b:SetEnabled(false)
				elseif owned[id] then
					b:SetLabel("EQUIP")
					b:SetColor("Blue")
					b:SetEnabled(true)
				else
					b:SetLabel("BUY")
					b:SetColor("Green")
					b:SetEnabled((profile.Cash or 0) >= item.CostCash)
				end
			end
		end)
	end
	cosmeticScreen("Skins", "CHAIR SKINS", "Chair")
	cosmeticScreen("Titles", "TITLES", "Title")

	----------------------------------------------------------------- PROFILE — live
	local prof = modal("Profile", "PROFILE", 560, 520)
	local profList = scrollList(prof.Body, 8)
	local profRows: { [string]: TextLabel } = {}
	for i, k in ipairs({ "Rank", "Cash", "Trophies", "Wins", "Matches", "Win Streak", "Best Streak", "Index" }) do
		local r = listRow(profList, i, k)
		local v = UIKit.Text(r, {
			Text = "-",
			Font = Theme.Font.Display,
			Size = 24,
			Color = Theme.Color.TextGold,
			Outline = 3,
			XAlign = Enum.TextXAlignment.Right,
			ZIndex = 29,
		})
		v.Size = UDim2.new(0.6, 0, 1, 0)
		v.AnchorPoint = Vector2.new(1, 0)
		v.Position = UDim2.new(1, -16, 0, 0)
		profRows[k] = v
	end
	table.insert(refreshers, function()
		profRows["Rank"].Text = rankName(profile.Trophies or 0)
		profRows["Cash"].Text = "$" .. tostring(profile.Cash or 0)
		profRows["Trophies"].Text = tostring(profile.Trophies or 0)
		profRows["Wins"].Text = tostring(profile.Wins or 0)
		profRows["Matches"].Text = tostring(profile.MatchesPlayed or 0)
		profRows["Win Streak"].Text = "🔥 " .. tostring(profile.WinStreak or 0)
		profRows["Best Streak"].Text = tostring(profile.BestStreak or 0)
		profRows["Index"].Text = string.format("%d/75", profile.DiscoveredCount or 0)
	end)

	----------------------------------------------------------------- WIN ROAD (claims Phase 6)
	local road = modal("WinRoad", "WIN ROAD", 620, 560)
	local roadList = scrollList(road.Body, 10)
	local roadRows: { { Row: Frame, Wins: number } } = {}
	for i, step in ipairs(GameConfig.WIN_ROAD) do
		local r = listRow(roadList, i, string.format("%d WINS", step.Wins), step.Label)
		soon(r)
		table.insert(roadRows, { Row = r, Wins = step.Wins })
	end
	table.insert(refreshers, function()
		local wins = profile.Wins or 0
		for _, rr in ipairs(roadRows) do
			local stroke = rr.Row:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = if wins >= rr.Wins then Theme.Button.Gold.Base else Theme.Color.Outline
			end
		end
	end)

	----------------------------------------------------------------- QUESTS (tracking Phase 6)
	local quests = modal("Quests", "DAILY QUESTS", 620, 420)
	local ql = scrollList(quests.Body, 10)
	for i, q in ipairs(GameConfig.DAILY_QUESTS) do
		soon(listRow(ql, i, q.Label, string.format("0/%d  •  Reward %s", q.Goal, q.Reward)))
	end

	----------------------------------------------------------------- CRATES (Phase 6; odds will show in [?])
	local crates = modal("Crates", "CRATES", 620, 420)
	local cl = scrollList(crates.Body, 10)
	soon(listRow(cl, 1, "📦 Streamer Crate", "Exact odds shown in [?] before opening"))
	soon(listRow(cl, 2, "🪑 Chair Crate", "Exact odds shown in [?] before opening"))

	----------------------------------------------------------------- STARTER PACK / PREMIUM
	local starter = modal("StarterPack", "STARTER PACK", 560, 420)
	local sl = scrollList(starter.Body, 10)
	listRow(sl, 1, "💵 $5,000 Cash", nil, Theme.Rarity.Legendary)
	listRow(sl, 2, "🎲 3 Free Rerolls", nil, Theme.Rarity.Legendary)
	listRow(sl, 3, "🪑 RGB Pro Throne chair", nil, Theme.Rarity.Legendary)
	soon(listRow(sl, 4, "One-time offer", "Price set from the Creator Dashboard"))

	local premium = modal("Premium", "PREMIUM PERKS", 560, 380)
	local pml = scrollList(premium.Body, 10)
	listRow(pml, 1, "⭐ +10% cash every match", "Coming soon for Roblox Premium members")
	listRow(pml, 2, "⭐ Exclusive Premium title", "Coming soon")

	----------------------------------------------------------------- SETTINGS — live (client-side)
	local settings = modal("Settings", "SETTINGS", 560, 420)
	local stl = scrollList(settings.Body, 10)
	local motionRow = listRow(stl, 1, "Reduce motion", "Shortens screen shake, pops and slides")
	local motionBtn: UIKit.Button
	motionBtn = rowButton(motionRow, "Purple", "OFF", function()
		Theme.Settings.ReduceMotion = not Theme.Settings.ReduceMotion
		motionBtn:SetLabel(if Theme.Settings.ReduceMotion then "ON" else "OFF")
		motionBtn:SetColor(if Theme.Settings.ReduceMotion then "Green" else "Purple")
	end)
	local textRow = listRow(stl, 2, "Text size", "100% / 115% / 130%")
	local textBtn: UIKit.Button
	textBtn = rowButton(textRow, "Blue", "100%", function()
		local s = Theme.Settings.TextScale
		Theme.Settings.TextScale = if s < 1.1 then 1.15 elseif s < 1.25 then 1.3 else 1.0
		textBtn:SetLabel(string.format("%d%%", math.floor(Theme.Settings.TextScale * 100 + 0.5)))
		local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if playerGui then
			UIKit.ApplyTextScale(playerGui)
		end
	end)
	listRow(
		stl,
		3,
		"Colorblind rarity shapes",
		"Always on: ● Common ◆ Rare ▲ Epic ★ Legendary ❖ Mythic ✿ Secret"
	)

	local screens = {} :: Screens
	function screens.Open(_self: Screens, name: string): boolean
		local m = modals[name]
		if not m then
			return false
		end
		for _, r in ipairs(refreshers) do
			r()
		end
		manager:Open(m.Frame)
		return true
	end
	function screens.Refresh(_self: Screens, p: any)
		profile = p
		for _, r in ipairs(refreshers) do
			r()
		end
	end
	return screens
end

return MetaScreens
