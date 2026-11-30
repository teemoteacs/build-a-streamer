--!strict
-- Lobby meta screens, all LIVE (server-validated through remotes):
--   Free (Daily 7-day streak + Playtime gifts) · Quests (daily + long-term) · Win Road (trophy milestones)
--   Shop (Chairs / Titles / Finishers / Passes) · Index (collection, best rolls, equip Main, exact odds, milestones)
--   Crates (earned Fan Mail, rarity reveal) · Profile · Leaderboards · Settings (music / SFX / motion / text size)
-- Every screen is a UIKit.Modal inside its own ScreenGui, scaled to the viewport.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local OddsCalculator = require(Shared:WaitForChild("OddsCalculator"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local StreamerPublicConfig = require(Shared:WaitForChild("StreamerPublicConfig"))

local UIFolder = script.Parent
local Theme = require(UIFolder:WaitForChild("Theme"))
local UIKit = require(UIFolder:WaitForChild("UIKit"))
local CharacterArt = require(UIFolder:WaitForChild("CharacterArt"))

local MetaScreens = {}

export type Deps = {
	Toast: (message: string) -> (),
	OnSettingsChanged: (settings: any) -> (),
	OnReplayTutorial: () -> (),
}

export type Screens = {
	Gui: ScreenGui,
	Open: (self: Screens, name: string) -> boolean,
	Close: (self: Screens) -> (),
	IsOpen: (self: Screens) -> boolean,
	Refresh: (self: Screens, profile: any) -> (),
	SetLeaderboards: (self: Screens, boards: any) -> (),
	OnCrateResult: (self: Screens, result: any) -> (),
}

local INK = Color3.fromRGB(17, 18, 23)
local Z = 30

---------------------------------------------------------------------------------------------------- helpers
local function txt(
	parent: Instance,
	s: string,
	size: number,
	color: Color3?,
	outline: number?,
	xa: Enum.TextXAlignment?,
	z: number?
): TextLabel
	return UIKit.Text(
		parent,
		{ Text = s, Size = size, Color = color, Outline = outline or 2, XAlign = xa, ZIndex = z or Z + 3 }
	)
end

local function place(g: GuiObject, x: number, y: number, w: number, h: number)
	g.Position = UDim2.fromOffset(x, y)
	g.Size = UDim2.fromOffset(w, h)
end

local function card(parent: Instance, color: Color3?, z: number?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color or Color3.fromRGB(64, 68, 82)
	f.ZIndex = z or Z + 2
	f.Parent = parent
	UIKit.Corner(f, 14)
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = f
	return f
end

local function scroll(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	horizontal: boolean?
): ScrollingFrame
	local sf = Instance.new("ScrollingFrame")
	sf.BackgroundTransparency = 1
	sf.BorderSizePixel = 0
	sf.Position = UDim2.fromOffset(x, y)
	sf.Size = UDim2.fromOffset(w, h)
	sf.ScrollBarThickness = 8
	sf.ScrollBarImageColor3 = Color3.fromRGB(255, 210, 60)
	sf.AutomaticCanvasSize = if horizontal then Enum.AutomaticSize.X else Enum.AutomaticSize.Y
	sf.CanvasSize = UDim2.new()
	sf.ScrollingDirection = if horizontal then Enum.ScrollingDirection.X else Enum.ScrollingDirection.Y
	sf.ZIndex = Z + 2
	sf.Parent = parent
	local l = Instance.new("UIListLayout")
	l.FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	l.Padding = UDim.new(0, 10)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = sf
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, 6)
	p.PaddingLeft = UDim.new(0, 6)
	p.PaddingRight = UDim.new(0, 14)
	p.PaddingBottom = UDim.new(0, 6)
	p.Parent = sf
	return sf
end

local function clear(container: Instance)
	for _, c in ipairs(container:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function fmtTime(secs: number): string
	secs = math.max(0, math.floor(secs))
	return string.format("%02d:%02d:%02d", secs // 3600, (secs // 60) % 60, secs % 60)
end

local function fmtCash(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return "$" .. out
end

local function progressBar(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	frac: number,
	color: Color3
): Frame
	local track = Instance.new("Frame")
	track.BackgroundColor3 = Color3.fromRGB(26, 28, 34)
	track.Position = UDim2.fromOffset(x, y)
	track.Size = UDim2.fromOffset(w, h)
	track.ZIndex = Z + 3
	track.Parent = parent
	UIKit.Corner(track, h // 2)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = color
	fill.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
	fill.ZIndex = Z + 4
	fill.Parent = track
	UIKit.Corner(fill, h // 2)
	return track
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

-- UIKit.Tabs builds its row at (0,0) with ZIndex 1; lift it above the page and centre it at y.
local function placeTabs(body: Instance, y: number)
	local r = body:FindFirstChild("Tabs") :: Frame?
	if r then
		r.ZIndex = Z + 6
		r.AnchorPoint = Vector2.new(0.5, 0)
		r.Position = UDim2.new(0.5, 0, 0, y)
	end
end

---------------------------------------------------------------------------------------------------- MAIN
function MetaScreens.new(playerGui: PlayerGui, deps: Deps): Screens
	local gui = Instance.new("ScreenGui")
	gui.Name = "IB_Meta"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 30
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	-- A centred holder sized viewport/scale with a UIScale: children at (0.5, 0.5) stay centred at any size.
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Parent = gui
	local scaler = Instance.new("UIScale")
	scaler.Parent = holder
	local function rescale()
		local cam = Workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		local s = math.clamp(math.min(vp.X / 1100, vp.Y / 760), 0.42, 1.4) -- leaves room for the tallest menu (Index) + header icon
		scaler.Scale = s
		holder.Size = UDim2.fromOffset(vp.X / s, vp.Y / s)
	end
	rescale()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end
	local manager = UIKit.NewModalManager(holder :: any)

	local profile: any = {}
	local modals: { [string]: UIKit.Modal } = {}
	local refreshers: { [string]: () -> () } = {}
	local openName: string? = nil

	-- Studs style: every screen has its own header colour + icon.
	local ICONS = GameConfig.UI_ICONS
	local HEADERS: { [string]: { any } } = {
		Free = { Color3.fromRGB(120, 230, 90), Color3.fromRGB(40, 165, 60), ICONS.Free },
		Quests = { Color3.fromRGB(255, 220, 80), Color3.fromRGB(235, 150, 20), ICONS.Quests },
		WinRoad = { Color3.fromRGB(255, 205, 70), Color3.fromRGB(225, 130, 20), ICONS.WinRoad },
		Shop = { Color3.fromRGB(255, 95, 120), Color3.fromRGB(215, 30, 70), ICONS.Shop },
		Cash = { Color3.fromRGB(120, 235, 110), Color3.fromRGB(30, 160, 60), "rbxassetid://126299816332417" },
		Index = { Color3.fromRGB(110, 200, 255), Color3.fromRGB(35, 120, 230), ICONS.Index },
		Crates = { Color3.fromRGB(190, 120, 255), Color3.fromRGB(110, 45, 210), ICONS.Crates },
		Profile = { Color3.fromRGB(255, 120, 190), Color3.fromRGB(205, 50, 140), ICONS.Profile },
		Offer = { Color3.fromRGB(230, 120, 255), Color3.fromRGB(150, 40, 230), ICONS.StarterPack },
		Leaderboards = { Color3.fromRGB(110, 225, 130), Color3.fromRGB(30, 150, 80), ICONS.WinRoad },
		Settings = { Color3.fromRGB(150, 165, 190), Color3.fromRGB(80, 92, 118), nil },
	}
	local function modal(key: string, title: string, w: number, h: number): UIKit.Modal
		local style = HEADERS[key] or {}
		local m = UIKit.Modal(manager, holder :: any, {
			Title = title,
			Width = w,
			Height = h,
			ZIndex = Z,
			HeaderTop = style[1],
			HeaderBottom = style[2],
			Icon = style[3],
		})
		modals[key] = m
		manager:SetOnClose(m.Frame, function()
			if openName == key then
				openName = nil
			end
		end)
		return m
	end

	local function claim(action: string, extra: { [string]: any }?)
		local payload: { [string]: any } = { Action = action }
		if extra then
			for k, v in pairs(extra) do
				payload[k] = v
			end
		end
		Remotes.GetEvent("ProgressionAction"):FireServer(payload)
		UIKit.Play("Click")
	end

	------------------------------------------------------------------------------------------ FREE (Daily / Playtime)
	do
		local m = modal("Free", "DAILY REWARDS", 980, 560)
		local body = m.Body
		local pages: { [string]: Frame } = {}
		local function page(name: string): Frame
			local p = Instance.new("Frame")
			p.BackgroundTransparency = 1
			p.Size = UDim2.new(1, 0, 1, -70)
			p.ZIndex = Z + 1
			p.Visible = false
			p.Parent = body
			pages[name] = p
			return p
		end
		local daily = page("DAILY")
		-- Every row in this page is centred on the body (list layout / anchor 0.5), whatever its exact width.
		local strip = Instance.new("Frame")
		strip.BackgroundTransparency = 1
		strip.Position = UDim2.fromOffset(0, 6)
		strip.Size = UDim2.new(1, 0, 0, 230)
		strip.ZIndex = Z + 1
		strip.Parent = daily
		local sl = Instance.new("UIListLayout")
		sl.FillDirection = Enum.FillDirection.Horizontal
		sl.HorizontalAlignment = Enum.HorizontalAlignment.Center
		sl.Padding = UDim.new(0, 10)
		sl.SortOrder = Enum.SortOrder.LayoutOrder
		sl.Parent = strip
		local tiles = {}
		for i, reward in ipairs(GameConfig.DAILY_REWARDS) do
			local t = card(strip, Theme.Color.Panel)
			t.Size = UDim2.fromOffset(122, 220)
			t.LayoutOrder = i
			local d = txt(t, "DAY " .. i, 24, nil, 3)
			place(d, 0, 8, 122, 30)
			local icon = Instance.new("ImageLabel")
			icon.BackgroundTransparency = 1
			icon.ScaleType = Enum.ScaleType.Fit
			icon.Image = if reward.CosmeticId
				then GameConfig.UI_ICONS.Skins
				elseif reward.Crates then GameConfig.UI_ICONS.Crates
				elseif reward.Rerolls then GameConfig.UI_ICONS.Luck
				else GameConfig.UI_ICONS.StarterPack
			place(icon, 16, 44, 90, 90)
			icon.ZIndex = Z + 3
			icon.Parent = t
			local lbl = txt(t, reward.Label, 20, Theme.Color.TextGold, 3)
			place(lbl, 4, 140, 114, 40)
			lbl.TextWrapped = true
			local state = txt(t, "", 18, Color3.new(1, 1, 1), 2)
			place(state, 4, 184, 114, 26)
			tiles[i] = { Frame = t, State = state }
		end
		local streakLbl = txt(daily, "", 20, Theme.Color.TextMuted, 2)
		streakLbl.Position = UDim2.fromOffset(0, 246)
		streakLbl.Size = UDim2.new(1, 0, 0, 26)
		local timer = card(daily, Color3.fromRGB(80, 80, 96))
		timer.AnchorPoint = Vector2.new(0.5, 0)
		timer.Position = UDim2.new(0.5, 0, 0, 276)
		timer.Size = UDim2.fromOffset(300, 54)
		local timerLbl = txt(timer, "00:00:00", 36, nil, 4)
		timerLbl.Size = UDim2.fromScale(1, 1)
		local claimBtn = UIKit.Button({
			Color = "Gold",
			Label = "CLAIM!",
			Width = 260,
			Height = 64,
			Parent = daily,
			ZIndex = Z + 4,
			OnActivated = function()
				claim("ClaimDaily")
			end,
		})
		claimBtn.Root.AnchorPoint = Vector2.new(0.5, 0)
		claimBtn.Root.Position = UDim2.new(0.5, 0, 0, 338)

		local playtime = page("PLAYTIME")
		local ptList = scroll(playtime, 0, 0, 948, 400)
		local ptRows = {}
		for i, r in ipairs(GameConfig.PLAYTIME_REWARDS) do
			local row = card(ptList)
			row.Size = UDim2.fromOffset(920, 80)
			row.LayoutOrder = i
			local t1 = txt(row, string.format("Play %d minutes", r.Minutes), 24, nil, 3, Enum.TextXAlignment.Left)
			place(t1, 20, 6, 500, 36)
			local t2 = txt(row, r.Label, 20, Theme.Color.TextGold, 2, Enum.TextXAlignment.Left)
			place(t2, 20, 42, 500, 28)
			local b = UIKit.Button({
				Color = "Green",
				Label = "CLAIM",
				Width = 200,
				Height = 56,
				Parent = row,
				ZIndex = Z + 4,
				OnActivated = function()
					claim("ClaimPlaytime", { Minutes = r.Minutes })
				end,
			})
			b.Root.Position = UDim2.fromOffset(700, 12)
			ptRows[i] = b
		end

		local setTab = UIKit.Tabs(body, { "DAILY", "PLAYTIME" }, function(name)
			for n, p in pairs(pages) do
				p.Visible = n == name
			end
		end)
		setTab("DAILY")
		placeTabs(body, 410)

		refreshers.Free = function()
			local d = profile.Daily or {}
			local nextDay = d.NextDay or 1
			for i, t in ipairs(tiles) do
				local isToday = i == nextDay and d.CanClaim
				local done = i < nextDay
				t.Frame.BackgroundColor3 = if isToday
					then Theme.Button.Gold.Base
					elseif done then Color3.fromRGB(40, 110, 70)
					else Theme.Color.Panel
				t.State.Text = if done
					then "✔ CLAIMED"
					elseif isToday then "TODAY!"
					elseif i == nextDay then "TOMORROW"
					else ""
			end
			streakLbl.Text = string.format(
				"🔥 Streak: %d day%s · miss a day and it restarts at Day 1",
				d.Streak or 0,
				if (d.Streak or 0) == 1 then "" else "s"
			)
			claimBtn:SetEnabled(d.CanClaim == true)
			claimBtn:SetLabel(if d.CanClaim then "CLAIM DAY " .. tostring(nextDay) .. "!" else "COME BACK SOON")
			local joined = profile.SessionJoinedAt or os.time()
			for i, r in ipairs(GameConfig.PLAYTIME_REWARDS) do
				local done = profile.PlaytimeClaimed and profile.PlaytimeClaimed[tostring(r.Minutes)]
				local remaining = joined + r.Minutes * 60 - serverNow()
				local b = ptRows[i]
				if done then
					b:SetLabel("✔ CLAIMED")
					b:SetEnabled(false)
				elseif remaining > 0 then
					b:SetLabel(fmtTime(remaining))
					b:SetEnabled(false)
				else
					b:SetLabel("CLAIM")
					b:SetEnabled(true)
				end
			end
		end
		task.spawn(function()
			while gui.Parent do
				local d = profile.Daily or {}
				if d.CanClaim then
					timerLbl.Text = "READY!"
				else
					timerLbl.Text = fmtTime((d.NextClaimAt or 0) - serverNow())
				end
				if openName == "Free" then
					refreshers.Free()
				end
				task.wait(1)
			end
		end)
	end

	------------------------------------------------------------------------------------------ QUESTS
	do
		local m = modal("Quests", "QUESTS", 900, 600)
		local resetLbl = txt(m.Body, "", 18, Theme.Color.TextMuted, 2, Enum.TextXAlignment.Right)
		place(resetLbl, 400, -6, 460, 24)
		local list = scroll(m.Body, 0, 22, 868, 484)
		local questDefs: { [string]: any } = {}
		for _, q in ipairs(GameConfig.DAILY_QUEST_POOL) do
			questDefs[q.Id] = q
		end
		for _, q in ipairs(GameConfig.LONG_QUESTS) do
			questDefs[q.Id] = q
		end
		local function header(textStr: string, order: number)
			local h = txt(list, textStr, 24, Theme.Color.TextGold, 3, Enum.TextXAlignment.Left)
			h.Size = UDim2.fromOffset(840, 32)
			h.LayoutOrder = order
		end
		local function questRow(entry: any, order: number)
			local def = questDefs[entry.Id]
			if not def then
				return
			end
			local row = card(list)
			row.Size = UDim2.fromOffset(840, 84)
			row.LayoutOrder = order
			local t1 = txt(row, def.Label, 22, nil, 3, Enum.TextXAlignment.Left)
			place(t1, 18, 6, 520, 30)
			local t2 = txt(
				row,
				"Reward: " .. def.RewardLabel .. (if def.XP then string.format("  ·  +%d XP", def.XP) else ""),
				16,
				Theme.Color.TextGold,
				2,
				Enum.TextXAlignment.Left
			)
			place(t2, 18, 36, 520, 20)
			progressBar(row, 18, 60, 480, 14, entry.Progress / def.Goal, Theme.Color.HpFull)
			local pl = txt(
				row,
				string.format("%d / %d", math.min(entry.Progress, def.Goal), def.Goal),
				16,
				nil,
				2,
				Enum.TextXAlignment.Left
			)
			place(pl, 506, 56, 100, 22)
			local ready = entry.Progress >= def.Goal and not entry.Claimed
			local b = UIKit.Button({
				Color = if ready then "Gold" else "Purple",
				Label = if entry.Claimed then "✔ DONE" elseif ready then "CLAIM!" else "IN PROGRESS",
				Width = 190,
				Height = 56,
				TextSize = 20,
				Parent = row,
				ZIndex = Z + 4,
				OnActivated = function()
					claim("ClaimQuest", { QuestId = entry.Id })
				end,
			})
			b.Root.Position = UDim2.fromOffset(632, 14)
			b:SetEnabled(ready)
		end
		refreshers.Quests = function()
			clear(list)
			local q = profile.Quests or { Daily = {}, Long = {} }
			header("📅 DAILY QUESTS", 1)
			for i, e in ipairs(q.Daily) do
				questRow(e, 1 + i)
			end
			header("🏆 MILESTONE QUESTS", 20)
			for i, e in ipairs(q.Long) do
				questRow(e, 20 + i)
			end
			resetLbl.Text = "Daily quests reset in " .. fmtTime((profile.QuestsResetAt or 0) - serverNow())
		end
	end

	------------------------------------------------------------------------------------------ WIN ROAD
	do
		local m = modal("WinRoad", "WIN ROAD", 980, 470)
		local trophyLbl = txt(m.Body, "", 24, Theme.Color.TextGold, 3, Enum.TextXAlignment.Left)
		place(trophyLbl, 0, -4, 600, 30)
		local track = scroll(m.Body, 0, 34, 948, 330, true)
		refreshers.WinRoad = function()
			clear(track)
			local trophies = profile.Trophies or 0
			trophyLbl.Text = string.format("🏆 %d trophies · rank: %s", trophies, profile.RankName or "")
			local prev = 0
			for i, r in ipairs(GameConfig.WIN_ROAD) do
				local node = card(track, Theme.Color.Panel)
				node.Size = UDim2.fromOffset(170, 300)
				node.LayoutOrder = i
				local reached = trophies >= r.Trophies
				local claimed = profile.WinRoadClaimed and profile.WinRoadClaimed[tostring(r.Trophies)]
				node.BackgroundColor3 = if claimed
					then Color3.fromRGB(40, 110, 70)
					elseif reached then Theme.Button.Gold.Shade
					else Theme.Color.Panel
				local top = txt(node, string.format("🏆 %d", r.Trophies), 24, nil, 3)
				place(top, 0, 10, 170, 30)
				local icon = Instance.new("ImageLabel")
				icon.BackgroundTransparency = 1
				icon.ScaleType = Enum.ScaleType.Fit
				icon.Image = if r.Unlock
					then GameConfig.UI_ICONS.Premium
					elseif r.CosmeticId then GameConfig.UI_ICONS.Titles
					elseif r.Crates then GameConfig.UI_ICONS.Crates
					elseif r.Steals or r.Rerolls then GameConfig.UI_ICONS.Luck
					else GameConfig.UI_ICONS.StarterPack
				place(icon, 35, 46, 100, 100)
				icon.ZIndex = Z + 3
				icon.ImageTransparency = if reached then 0 else 0.45
				icon.Parent = node
				local lbl = txt(node, r.Label, 18, Theme.Color.TextGold, 2)
				place(lbl, 6, 150, 158, 50)
				lbl.TextWrapped = true
				progressBar(
					node,
					15,
					206,
					140,
					12,
					(trophies - prev) / math.max(1, r.Trophies - prev),
					Theme.Color.HpMid
				)
				local b = UIKit.Button({
					Color = if reached and not claimed then "Gold" else "Purple",
					Label = if claimed then "✔" elseif reached then "CLAIM" else "🔒",
					Width = 140,
					Height = 52,
					Parent = node,
					ZIndex = Z + 4,
					OnActivated = function()
						claim("ClaimWinRoad", { Trophies = r.Trophies })
					end,
				})
				b.Root.Position = UDim2.fromOffset(15, 232)
				b:SetEnabled(reached and not claimed)
				prev = r.Trophies
			end
		end
	end

	------------------------------------------------------------------------------------------ SHOP
	local setShopTab: (name: string) -> () = function(_) end
	do
		local m = modal("Shop", "SHOP", 940, 600)
		local cashLbl = txt(m.Body, "", 24, Color3.fromRGB(91, 255, 107), 3, Enum.TextXAlignment.Right)
		place(cashLbl, 560, -6, 340, 30)
		local note = txt(
			m.Body,
			"Chairs, titles and finishers are cosmetic. Power-up packs (Robux) are in PASSES.",
			15,
			Theme.Color.TextMuted,
			2,
			Enum.TextXAlignment.Left
		)
		place(note, 0, 410, 900, 22)
		local list = scroll(m.Body, 0, 26, 908, 376)
		local category = "Chair"
		local function itemRow(id: string, item: any, order: number)
			local owned = profile.OwnedCosmetics and profile.OwnedCosmetics[id]
			if item.CostCash < 0 and not owned then
				return
			end
			local equipped = (item.Category == "Chair" and profile.EquippedChair == id)
				or (item.Category == "Title" and profile.EquippedTitle == item.Name)
				or (item.Category == "Finisher" and profile.EquippedFinisher == id)
			local row = card(list)
			row.Size = UDim2.fromOffset(880, 72)
			row.LayoutOrder = order
			local t1 = txt(row, item.Name, 24, nil, 3, Enum.TextXAlignment.Left)
			place(t1, 20, 6, 520, 34)
			local t2 = txt(
				row,
				if owned then "Owned" elseif item.CostCash == 0 then "Free" else fmtCash(item.CostCash),
				18,
				if owned then Theme.Color.TextMuted else Color3.fromRGB(91, 255, 107),
				2,
				Enum.TextXAlignment.Left
			)
			place(t2, 20, 40, 520, 24)
			local b = UIKit.Button({
				Color = if equipped then "Purple" elseif owned then "Blue" else "Green",
				Label = if equipped then "EQUIPPED" elseif owned then "EQUIP" else "BUY",
				Width = 200,
				Height = 56,
				Parent = row,
				ZIndex = Z + 4,
				OnActivated = function()
					Remotes.GetEvent("BuyCosmetic"):FireServer({ CosmeticId = id })
					UIKit.Play("Click")
				end,
			})
			b.Root.Position = UDim2.fromOffset(664, 8)
		end
		local function passRow(kind: string, key: string, info: any, order: number)
			local row = card(list, Color3.fromRGB(70, 40, 110))
			row.Size = UDim2.fromOffset(880, 96)
			row.LayoutOrder = order
			local t1 = txt(row, info.Name, 24, nil, 3, Enum.TextXAlignment.Left)
			place(t1, 20, 6, 600, 32)
			local t2 = txt(row, info.Description, 15, Theme.Color.TextMuted, 2, Enum.TextXAlignment.Left)
			place(t2, 20, 38, 620, 50)
			t2.TextWrapped = true
			local owned = kind == "Pass" and ((key == "ProRooftopVIP" and profile.HasProRooftopPass) or false)
			local b = UIKit.Button({
				Color = "Gold",
				Label = if owned then "OWNED" else ("R$ " .. tostring(info.PriceRobux)),
				Width = 190,
				Height = 56,
				Parent = row,
				ZIndex = Z + 4,
				OnActivated = function()
					Remotes.GetEvent("PromptPurchase"):FireServer({ Kind = kind, Key = key })
				end,
			})
			b.Root.Position = UDim2.fromOffset(674, 20)
			b:SetEnabled(not owned)
		end
		local function render()
			clear(list)
			cashLbl.Text = fmtCash(profile.Cash or 0)
			if category == "Passes" then
				local i = 0
				for key, info in pairs(GameConfig.DEV_PRODUCTS) do
					if not (info :: any).Cash and not (info :: any).LuckMinutes then -- cash packs: GET CASH; luck: the dice
						i += 1
						passRow("Product", key, info, i)
					end
				end
				for key, info in pairs(GameConfig.GAMEPASSES) do
					i += 1
					passRow("Pass", key, info, i)
				end
				return
			end
			local ids = {}
			for id, item in pairs(GameConfig.COSMETIC_SHOP) do
				if item.Category == category then
					table.insert(ids, id)
				end
			end
			table.sort(ids, function(a, b)
				return (GameConfig.COSMETIC_SHOP :: any)[a].CostCash < (GameConfig.COSMETIC_SHOP :: any)[b].CostCash
			end)
			for i, id in ipairs(ids) do
				itemRow(id, (GameConfig.COSMETIC_SHOP :: any)[id], i)
			end
		end
		local tabMap = { CHAIRS = "Chair", TITLES = "Title", FINISHERS = "Finisher", PASSES = "Passes" }
		local setTab = UIKit.Tabs(m.Body, { "CHAIRS", "TITLES", "FINISHERS", "PASSES" }, function(name)
			category = tabMap[name] or "Chair"
			render()
		end)
		setShopTab = setTab
		placeTabs(m.Body, 440)
		refreshers.Shop = render
	end

	------------------------------------------------------------------------------------------ GET CASH (Robux cash packs)
	do
		local m = modal("Cash", "GET CASH", 1000, 500)
		local cashLbl = txt(m.Body, "", 24, Color3.fromRGB(91, 255, 107), 3, Enum.TextXAlignment.Right)
		place(cashLbl, 600, -6, 340, 30)
		local note = txt(
			m.Body,
			"Cash buys chairs, titles and finishers. It never changes your stats.",
			15,
			Theme.Color.TextMuted,
			2,
			Enum.TextXAlignment.Left
		)
		place(note, 0, -2, 600, 22)
		local TIER_COLORS = {
			Color3.fromRGB(70, 150, 90),
			Color3.fromRGB(60, 140, 200),
			Color3.fromRGB(140, 90, 220),
			Color3.fromRGB(220, 140, 40),
			Color3.fromRGB(230, 70, 110),
		}
		local W, H, GAP = 180, 360, 12
		-- centred row of cards (a list layout keeps it centred whatever the body width is)
		local rowHolder = Instance.new("Frame")
		rowHolder.Name = "Packs"
		rowHolder.BackgroundTransparency = 1
		rowHolder.Position = UDim2.fromOffset(0, 30)
		rowHolder.Size = UDim2.new(1, 0, 0, H)
		rowHolder.ZIndex = Z + 2
		rowHolder.Parent = m.Body
		local rl = Instance.new("UIListLayout")
		rl.FillDirection = Enum.FillDirection.Horizontal
		rl.HorizontalAlignment = Enum.HorizontalAlignment.Center
		rl.Padding = UDim.new(0, GAP)
		rl.SortOrder = Enum.SortOrder.LayoutOrder
		rl.Parent = rowHolder
		for i, key in ipairs(GameConfig.CASH_PACK_ORDER) do
			local info = (GameConfig.DEV_PRODUCTS :: any)[key]
			local c = card(rowHolder, TIER_COLORS[i])
			c.Size = UDim2.fromOffset(W, H)
			c.LayoutOrder = i
			local g = Instance.new("UIGradient")
			g.Rotation = 90
			g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 170))
			g.Parent = c
			if info.Bonus then
				local tag = txt(c, info.Bonus, 14, Color3.new(1, 1, 1), 2)
				place(tag, 10, -12, W - 20, 26)
				tag.BackgroundTransparency = 0
				tag.BackgroundColor3 = Color3.fromRGB(235, 50, 70)
				tag.ZIndex = Z + 6
				local tc = Instance.new("UICorner")
				tc.CornerRadius = UDim.new(0, 8)
				tc.Parent = tag
			end
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Image = info.Icon or ""
			img.ScaleType = Enum.ScaleType.Fit
			img.ZIndex = Z + 4
			img.Parent = c
			place(img, 6, 18, W - 12, W - 12)
			local nm = txt(c, info.Name, 20, Color3.new(1, 1, 1), 3)
			place(nm, 4, W + 8, W - 8, 26)
			local amt = txt(c, fmtCash(info.Cash or 0), 30, Color3.fromRGB(110, 255, 120), 4)
			place(amt, 4, W + 34, W - 8, 38)
			local b = UIKit.Button({
				Color = "Gold",
				Label = "R$ " .. tostring(info.PriceRobux),
				Width = W - 24,
				Height = 54,
				Parent = c,
				ZIndex = Z + 5,
				OnActivated = function()
					Remotes.GetEvent("PromptPurchase"):FireServer({ Kind = "Product", Key = key })
					UIKit.Play("Click")
				end,
			})
			-- centre on the card (the kit draws buttons a little narrower than Width)
			b.Root.AnchorPoint = Vector2.new(0.5, 0)
			b.Root.Position = UDim2.new(0.5, 0, 0, H - 66)
		end
		refreshers.Cash = function()
			cashLbl.Text = "YOU HAVE " .. fmtCash(profile.Cash or 0)
		end
	end

	------------------------------------------------------------------------------------------ LUCK (timed 2x Luck boosts)
	do
		local m = modal("Luck", "LUCK BOOST", 820, 480)
		local status = txt(m.Body, "", 24, Color3.fromRGB(110, 255, 120), 3)
		place(status, 0, -6, 760, 30)
		local note = txt(
			m.Body,
			"2x Luck doubles your Mythic and Secret odds on every draft spin and Fan Mail. Time stacks.",
			15,
			Theme.Color.TextMuted,
			2
		)
		place(note, 0, 24, 760, 22)
		local TIER_COLORS = {
			Color3.fromRGB(60, 170, 90),
			Color3.fromRGB(60, 140, 210),
			Color3.fromRGB(220, 150, 40),
		}
		local W, H, GAP = 220, 330, 18
		local rowHolder = Instance.new("Frame")
		rowHolder.Name = "Boosts"
		rowHolder.BackgroundTransparency = 1
		rowHolder.Position = UDim2.fromOffset(0, 62)
		rowHolder.Size = UDim2.new(1, 0, 0, H)
		rowHolder.ZIndex = Z + 2
		rowHolder.Parent = m.Body
		local rl = Instance.new("UIListLayout")
		rl.FillDirection = Enum.FillDirection.Horizontal
		rl.HorizontalAlignment = Enum.HorizontalAlignment.Center
		rl.Padding = UDim.new(0, GAP)
		rl.SortOrder = Enum.SortOrder.LayoutOrder
		rl.Parent = rowHolder
		for i, key in ipairs(GameConfig.LUCK_PACK_ORDER) do
			local info = (GameConfig.DEV_PRODUCTS :: any)[key]
			local c = card(rowHolder, TIER_COLORS[i])
			c.Size = UDim2.fromOffset(W, H)
			c.LayoutOrder = i
			local g = Instance.new("UIGradient")
			g.Rotation = 90
			g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 170))
			g.Parent = c
			if info.Bonus then
				local tag = txt(c, info.Bonus, 14, Color3.new(1, 1, 1), 2)
				place(tag, 20, -12, W - 40, 26)
				tag.BackgroundTransparency = 0
				tag.BackgroundColor3 = Color3.fromRGB(235, 50, 70)
				tag.ZIndex = Z + 6
				local tc = Instance.new("UICorner")
				tc.CornerRadius = UDim.new(0, 8)
				tc.Parent = tag
			end
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Image = ICONS.Luck
			img.ScaleType = Enum.ScaleType.Fit
			img.ZIndex = Z + 4
			img.Parent = c
			place(img, (W - 110) / 2, 22, 110, 110)
			local mult = txt(c, "2X LUCK", 20, Color3.fromRGB(255, 230, 90), 3)
			place(mult, 4, 136, W - 8, 24)
			local mins = info.LuckMinutes or 0
			local dur = txt(
				c,
				if mins >= 60
					then string.format("%d HOUR%s", mins // 60, if mins >= 120 then "S" else "")
					else mins .. " MIN",
				32,
				Color3.new(1, 1, 1),
				4
			)
			place(dur, 4, 162, W - 8, 40)
			local nm = txt(c, info.Name, 17, Color3.fromRGB(220, 230, 255), 2)
			place(nm, 4, 204, W - 8, 22)
			local b = UIKit.Button({
				Color = "Gold",
				Label = "R$ " .. tostring(info.PriceRobux),
				Width = W - 30,
				Height = 54,
				Parent = c,
				ZIndex = Z + 5,
				OnActivated = function()
					Remotes.GetEvent("PromptPurchase"):FireServer({ Kind = "Product", Key = key })
					UIKit.Play("Click")
				end,
			})
			b.Root.AnchorPoint = Vector2.new(0.5, 0)
			b.Root.Position = UDim2.new(0.5, 0, 0, H - 68)
		end
		refreshers.Luck = function()
			local left = (profile.LuckBoostUntil or 0) - serverNow()
			if left > 0 then
				status.Text = "🍀 2X LUCK ACTIVE · " .. fmtTime(left) .. " LEFT"
				status.TextColor3 = Color3.fromRGB(110, 255, 120)
			else
				status.Text = "YOUR LUCK: 1X · BOOST IT BELOW"
				status.TextColor3 = Theme.Color.TextGold
			end
		end
		task.spawn(function()
			while gui.Parent do
				if openName == "Luck" then
					refreshers.Luck()
				end
				task.wait(1)
			end
		end)
	end

	------------------------------------------------------------------------------------------ INDEX (collection)
	local indexBuilt = false
	local selectedId: string? = nil
	do
		local m = modal("Index", "INFLUENCER INDEX", 1000, 672)
		local body = m.Body
		local countLbl = txt(body, "", 22, Theme.Color.TextGold, 3, Enum.TextXAlignment.Left)
		place(countLbl, 0, -6, 380, 30)
		local oddsBtn = UIKit.Button({
			Color = "Blue",
			Label = "ODDS [?]",
			Width = 140,
			Height = 44,
			TextSize = 18,
			Parent = body,
			ZIndex = Z + 4,
		})
		oddsBtn.Root.Position = UDim2.fromOffset(392, -6)
		local grid = Instance.new("ScrollingFrame")
		grid.BackgroundTransparency = 1
		grid.BorderSizePixel = 0
		place(grid, 0, 34, 560, 480)
		grid.ScrollBarThickness = 8
		grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
		grid.CanvasSize = UDim2.new()
		grid.ZIndex = Z + 2
		grid.Parent = body
		local gl = Instance.new("UIGridLayout")
		gl.CellSize = UDim2.fromOffset(100, 124)
		gl.CellPadding = UDim2.fromOffset(8, 8)
		gl.SortOrder = Enum.SortOrder.LayoutOrder
		gl.Parent = grid

		-- Detail panel
		local detail = card(body, Color3.fromRGB(48, 52, 62))
		place(detail, 576, 0, 392, 514)
		local artHolder = Instance.new("Frame")
		artHolder.BackgroundTransparency = 1
		place(artHolder, 106, 12, 180, 180)
		artHolder.ZIndex = Z + 3
		artHolder.Parent = detail
		local bigArt = CharacterArt.new(artHolder, Z + 3)
		bigArt:SetSpin(true)
		local dName = txt(detail, "", 28, nil, 3)
		place(dName, 10, 196, 372, 34)
		local dRarity = txt(detail, "", 18, nil, 2)
		place(dRarity, 10, 228, 372, 22)
		local dTag = txt(detail, "", 15, Theme.Color.TextMuted, 2)
		place(dTag, 14, 250, 364, 36)
		dTag.TextWrapped = true
		local statRows = {}
		for i, stat in ipairs(GameConfig.STAT_ORDER) do
			local y = 290 + (i - 1) * 26
			local nm = txt(
				detail,
				string.upper(stat),
				15,
				(GameConfig.STAT_META :: any)[stat].Color,
				2,
				Enum.TextXAlignment.Left
			)
			place(nm, 16, y, 110, 22)
			local base = progressBar(detail, 126, y + 5, 170, 12, 0, (GameConfig.STAT_META :: any)[stat].Color)
			local val = txt(detail, "", 15, nil, 2, Enum.TextXAlignment.Right)
			place(val, 296, y, 80, 22)
			statRows[stat] = { Bar = base, Value = val }
		end
		local dCount = txt(detail, "", 15, Theme.Color.TextMuted, 2)
		place(dCount, 10, 446, 372, 20)
		local equipBtn = UIKit.Button({
			Color = "Green",
			Label = "SET AS MAIN",
			Width = 240,
			Height = 50,
			TextSize = 20,
			Parent = detail,
			ZIndex = Z + 5,
			OnActivated = function()
				if selectedId then
					Remotes.GetEvent("CollectionAction"):FireServer({ Action = "EquipMain", CharacterId = selectedId })
				end
			end,
		})
		equipBtn.Root.Position = UDim2.fromOffset(76, 452)

		-- Milestones strip
		local ms = Instance.new("Frame")
		ms.BackgroundTransparency = 1
		place(ms, 0, 520, 968, 40)
		ms.ZIndex = Z + 2
		ms.Parent = body
		local msButtons = {}
		for i, mstone in ipairs(GameConfig.INDEX_MILESTONES) do
			local b = UIKit.Button({
				Color = "Purple",
				Label = string.format("%d: %s", mstone.Count, mstone.Label),
				Width = 236,
				Height = 44,
				TextSize = 13,
				Parent = ms,
				ZIndex = Z + 4,
				OnActivated = function()
					Remotes.GetEvent("ClaimMilestone"):FireServer({ MilestoneCount = mstone.Count })
				end,
			})
			b.Root.Position = UDim2.fromOffset((i - 1) * 244, 0)
			msButtons[i] = b
		end

		-- Odds overlay
		local odds = card(body, Color3.fromRGB(40, 43, 52), Z + 10)
		place(odds, 200, 60, 560, 380)
		odds.Visible = false
		local oddsTitle = txt(odds, "EXACT ROLL ODDS", 26, Theme.Color.TextGold, 3, nil, Z + 11)
		place(oddsTitle, 0, 10, 560, 32)
		local oddsText = txt(odds, "", 20, nil, 2, Enum.TextXAlignment.Left, Z + 11)
		place(oddsText, 40, 50, 480, 260)
		oddsText.TextYAlignment = Enum.TextYAlignment.Top
		oddsText.TextWrapped = true
		local oddsClose = UIKit.Button({
			Color = "Red",
			Label = "CLOSE",
			Width = 160,
			Height = 48,
			Parent = odds,
			ZIndex = Z + 12,
			OnActivated = function()
				odds.Visible = false
			end,
		})
		oddsClose.Root.Position = UDim2.fromOffset(200, 318)
		oddsBtn.Activated:Connect(function()
			local ctx = {
				Has2xLuckPass = (profile.LuckBoostUntil or 0) > serverNow(),
				HasCollectorBonus = profile.HasCollectorLuck == true,
				ComebackPityActive = false,
				FirstMatchPityActive = false,
			}
			local dist = OddsCalculator.GetExactPercentages(ctx, false, false)
			local lines = {}
			for _, r in ipairs(GameConfig.RARITY_ORDER) do
				local n = #StreamerPublicConfig.GetIdsByRarity(r)
				table.insert(
					lines,
					string.format(
						"%s %s: %.1f%%  (%d influencers)",
						(Theme.RarityGlyph :: any)[r],
						r,
						(dist :: any)[r],
						n
					)
				)
			end
			table.insert(lines, "")
			table.insert(lines, "Same odds for draft spins and Fan Mail. Rolls are free and can't be bought.")
			if profile.HasCollectorLuck then
				table.insert(lines, "Includes your earned Collector Luck (+0.25x Mythic/Secret).")
			end
			if (profile.LuckBoostUntil or 0) > serverNow() then
				table.insert(lines, "Includes your 2x Luck boost (Mythic/Secret doubled).")
			end
			oddsText.Text = table.concat(lines, "\n")
			odds.Visible = true
		end)

		local tiles: { [string]: { Root: TextButton, Portrait: CharacterArt.Portrait, Name: TextLabel } } = {}

		local function showDetail(id: string)
			selectedId = id
			local info = StreamerPublicConfig.ROSTER[id]
			local entry = profile.Collection and profile.Collection[id]
			if not info then
				return
			end
			if entry then
				bigArt:Set(id)
				bigArt:SetSilhouette(false)
				dName.Text = info.DisplayName
				dTag.Text = "“" .. info.Tagline .. "”"
			else
				bigArt:Set(id)
				bigArt:SetSilhouette(true)
				dName.Text = "???"
				dTag.Text = "Roll this influencer in a battle or from Fan Mail to unlock."
			end
			dRarity.Text = string.format(
				"%s %s · %s",
				(Theme.RarityGlyph :: any)[info.Rarity],
				string.upper(info.Rarity),
				(GameConfig.PLATFORM_LABELS :: any)[info.Platform] or info.Platform
			)
			dRarity.TextColor3 = (Theme.Rarity :: any)[info.Rarity]
			for _, stat in ipairs(GameConfig.STAT_ORDER) do
				local base = (info.Stats :: any)[stat]
				local best = entry and entry.Best and entry.Best[stat]
				local row = statRows[stat]
				local fill = row.Bar:FindFirstChildOfClass("Frame")
				if fill then
					fill.Size = UDim2.fromScale(base / 100, 1)
				end
				row.Value.Text = if best and best > 0 then string.format("%d (best %d)", base, best) else tostring(base)
			end
			dCount.Text = if entry
				then string.format("Rolled %d time%s", entry.Count or 1, if (entry.Count or 1) == 1 then "" else "s")
				else "Not collected yet"
			equipBtn.Root.Visible = entry ~= nil
			equipBtn:SetLabel(if profile.EquippedMain == id then "⭐ YOUR MAIN" else "SET AS MAIN")
			equipBtn:SetEnabled(profile.EquippedMain ~= id)
		end

		local function buildGrid()
			if indexBuilt then
				return
			end
			indexBuilt = true
			local ids = {}
			for id in pairs(StreamerPublicConfig.ROSTER) do
				table.insert(ids, id)
			end
			local rank = {}
			for i, r in ipairs(GameConfig.RARITY_ORDER) do
				rank[r] = i
			end
			table.sort(ids, function(a, b)
				local ra = rank[StreamerPublicConfig.ROSTER[a].Rarity]
				local rb = rank[StreamerPublicConfig.ROSTER[b].Rarity]
				if ra ~= rb then
					return ra > rb
				end
				return a < b
			end)
			for i, id in ipairs(ids) do
				local b = Instance.new("TextButton")
				b.Text = ""
				b.AutoButtonColor = false
				b.LayoutOrder = i
				-- UI-kit rarity card: light-to-saturated face, black 3px outline, dark name strip at the bottom.
				local rar = StreamerPublicConfig.ROSTER[id].Rarity
				local ramp = (Theme :: any).RarityGradient[rar]
				b.BackgroundColor3 = Color3.new(1, 1, 1)
				b.ZIndex = Z + 3
				b.Parent = grid
				local tg = Instance.new("UIGradient")
				tg.Rotation = 90
				tg.Color = ColorSequence.new(ramp[1], ramp[2])
				tg.Parent = b
				local st = Instance.new("UIStroke")
				st.Color = Color3.new(0, 0, 0)
				st.Thickness = 2
				st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				st.Parent = b
				local art = Instance.new("Frame")
				art.BackgroundTransparency = 1
				place(art, 6, 6, 88, 88)
				art.ZIndex = Z + 3
				art.Parent = b
				local p = CharacterArt.new(art, Z + 4)
				local strip = Instance.new("Frame")
				strip.Name = "StatStrip"
				strip.BackgroundColor3 = Color3.new(0, 0, 0)
				strip.BackgroundTransparency = 0.45
				strip.BorderSizePixel = 0
				strip.Position = UDim2.fromOffset(0, 96)
				strip.Size = UDim2.new(1, 0, 0, 28)
				strip.ZIndex = Z + 4
				strip.Parent = b
				local nm = txt(b, "", 12, nil, 2, nil, Z + 5)
				place(nm, 2, 96, 96, 24)
				nm.TextScaled = true
				b.Activated:Connect(function()
					UIKit.Play("Click")
					showDetail(id)
				end)
				tiles[id] = { Root = b, Portrait = p, Name = nm }
			end
		end

		refreshers.Index = function()
			buildGrid()
			local count = profile.DiscoveredCount or 0
			countLbl.Text = string.format("COLLECTED %d / %d", count, StreamerPublicConfig.Count())
			for id, t in pairs(tiles) do
				local owned = profile.Collection and profile.Collection[id]
				t.Portrait:Set(id)
				t.Portrait:SetSilhouette(not owned)
				t.Name.Text = if owned then StreamerPublicConfig.ROSTER[id].DisplayName else "???"
				local tileStroke = t.Root:FindFirstChildOfClass("UIStroke")
				if tileStroke then
					tileStroke.Color = if profile.EquippedMain == id
						then Color3.fromRGB(255, 225, 60)
						else Color3.new(0, 0, 0)
				end
			end
			for i, mstone in ipairs(GameConfig.INDEX_MILESTONES) do
				local claimedM = profile.ClaimedMilestones and profile.ClaimedMilestones[tostring(mstone.Count)]
				local b = msButtons[i]
				b:SetEnabled(count >= mstone.Count and not claimedM)
				b:SetColor(if claimedM then "Purple" elseif count >= mstone.Count then "Gold" else "Purple")
				b:SetLabel(string.format("%s%d: %s", if claimedM then "✔ " else "", mstone.Count, mstone.Label))
			end
			showDetail(selectedId or profile.EquippedMain ~= "" and profile.EquippedMain or "STR_001")
		end
	end

	------------------------------------------------------------------------------------------ CRATES (Fan Mail)
	local crateApi: { OnResult: (r: any) -> () } = { OnResult = function(_) end }
	do
		local m = modal("Crates", "FAN MAIL", 760, 560)
		local body = m.Body
		local info =
			txt(body, "Earned from Daily, Quests, Playtime and the Win Road. Never sold.", 16, Theme.Color.TextMuted, 2)
		place(info, 0, -4, 728, 22)
		local count = txt(body, "", 30, Theme.Color.TextGold, 3)
		place(count, 0, 22, 728, 36)
		local stage = Instance.new("Frame")
		stage.BackgroundTransparency = 1
		place(stage, 274, 70, 180, 180)
		stage.ZIndex = Z + 3
		stage.Parent = body
		local art = CharacterArt.new(stage, Z + 3)
		art:SetSpin(true)
		art:SetSilhouette(true)
		local rName = txt(body, "", 28, nil, 3)
		place(rName, 0, 258, 728, 34)
		local rSub = txt(body, "", 18, nil, 2)
		place(rSub, 0, 290, 728, 24)
		local statLine = txt(body, "", 16, Color3.new(1, 1, 1), 2)
		place(statLine, 0, 318, 728, 44)
		statLine.TextWrapped = true
		local openBtn = UIKit.Button({
			Color = "Gold",
			Label = "OPEN FAN MAIL",
			Icon = "💌",
			Width = 320,
			Height = 64,
			Parent = body,
			ZIndex = Z + 5,
			OnActivated = function()
				Remotes.GetEvent("CollectionAction"):FireServer({ Action = "OpenCrate" })
				UIKit.Play("RollStart")
			end,
		})
		openBtn.Root.Position = UDim2.fromOffset(204, 380)
		local busy = false
		refreshers.Crates = function()
			count.Text = string.format("💌 x%d", profile.Crates or 0)
			openBtn:SetEnabled((profile.Crates or 0) > 0 and not busy)
		end
		local ids = {}
		for id in pairs(StreamerPublicConfig.ROSTER) do
			table.insert(ids, id)
		end
		crateApi.OnResult = function(r: any)
			busy = true
			openBtn:SetEnabled(false)
			rName.Text, rSub.Text, statLine.Text = "", "", ""
			art:SetSilhouette(false)
			local rank = table.find(GameConfig.RARITY_ORDER, r.Rarity) or 1
			local t0 = os.clock()
			local dur = 1 + rank * 0.18
			while os.clock() - t0 < dur do
				art:Set(ids[math.random(1, #ids)])
				UIKit.Play("ReelTick")
				task.wait(0.06 + ((os.clock() - t0) / dur) ^ 2 * 0.16)
			end
			art:Set(r.CharacterId)
			local ri = StreamerPublicConfig.ROSTER[r.CharacterId]
			rName.Text = (if r.IsNew then "NEW! " else "") .. (ri and ri.DisplayName or "?")
			rSub.Text = string.format(
				"%s %s%s",
				(Theme.RarityGlyph :: any)[r.Rarity],
				string.upper(r.Rarity),
				if r.DupCash > 0 then string.format("  ·  duplicate +$%d", r.DupCash) else ""
			)
			rSub.TextColor3 = (Theme.Rarity :: any)[r.Rarity]
			local parts = {}
			for _, stat in ipairs(GameConfig.STAT_ORDER) do
				table.insert(parts, string.format("%s %d", string.sub(stat, 1, 3):upper(), r.Stats[stat] or 0))
			end
			statLine.Text = table.concat(parts, "  ·  ")
			UIKit.Play(
				if rank >= 5
					then "RevealMythic"
					elseif rank >= 4 then "RevealLegendary"
					elseif rank >= 2 then "RevealRare"
					else "Reveal"
			)
			if rank >= 3 then
				UIKit.Celebrate(
					if rank >= 5 then "Big" elseif rank >= 4 then "Medium" else "Small",
					(Theme.Rarity :: any)[r.Rarity]
				)
			end
			local s = Instance.new("UIScale")
			s.Scale = 1.3
			s.Parent = stage
			TweenService:Create(s, Theme.Tween(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			task.delay(0.5, function()
				s:Destroy()
			end)
			busy = false
			refreshers.Crates()
		end
	end

	------------------------------------------------------------------------------------------ PROFILE
	do
		local m = modal("Profile", "PROFILE", 820, 540)
		local body = m.Body
		local avatar = Instance.new("ImageLabel")
		avatar.BackgroundColor3 = Color3.fromRGB(64, 68, 82)
		place(avatar, 10, 10, 150, 150)
		avatar.ZIndex = Z + 3
		avatar.Parent = body
		UIKit.Corner(avatar, 20)
		task.spawn(function()
			local ok, img = pcall(function()
				return Players:GetUserThumbnailAsync(
					Players.LocalPlayer.UserId,
					Enum.ThumbnailType.HeadShot,
					Enum.ThumbnailSize.Size180x180
				)
			end)
			if ok then
				avatar.Image = img
			end
		end)
		local name = txt(body, Players.LocalPlayer.DisplayName, 34, nil, 4, Enum.TextXAlignment.Left)
		place(name, 180, 10, 400, 42)
		local rank = txt(body, "", 20, Theme.Color.TextGold, 2, Enum.TextXAlignment.Left)
		place(rank, 180, 54, 400, 26)
		local lvl = txt(body, "", 18, nil, 2, Enum.TextXAlignment.Left)
		place(lvl, 180, 86, 400, 24)
		local xpHolder = Instance.new("Frame")
		xpHolder.BackgroundTransparency = 1
		place(xpHolder, 180, 114, 400, 20)
		xpHolder.ZIndex = Z + 2
		xpHolder.Parent = body
		local mainHolder = Instance.new("Frame")
		mainHolder.BackgroundTransparency = 1
		place(mainHolder, 618, 10, 150, 150)
		mainHolder.ZIndex = Z + 3
		mainHolder.Parent = body
		local mainArt = CharacterArt.new(mainHolder, Z + 3)
		mainArt:SetSpin(true)
		local mainLbl = txt(body, "", 16, Theme.Color.TextMuted, 2)
		place(mainLbl, 600, 162, 186, 22)
		local statsGrid = Instance.new("Frame")
		statsGrid.BackgroundTransparency = 1
		place(statsGrid, 10, 196, 768, 240)
		statsGrid.ZIndex = Z + 2
		statsGrid.Parent = body
		local g = Instance.new("UIGridLayout")
		g.CellSize = UDim2.fromOffset(182, 104)
		g.CellPadding = UDim2.fromOffset(12, 12)
		g.Parent = statsGrid
		local statCards: { [string]: TextLabel } = {}
		for i, key in ipairs({
			"Trophies",
			"Wins",
			"Matches",
			"Win rate",
			"Best streak",
			"Collected",
			"Rolls",
			"Rounds won",
		}) do
			local c = card(statsGrid)
			c.LayoutOrder = i
			local cap = txt(c, string.upper(key), 15, Theme.Color.TextMuted, 2)
			place(cap, 0, 10, 182, 20)
			local v = txt(c, "0", 34, nil, 3)
			place(v, 0, 36, 182, 50)
			statCards[key] = v
		end
		refreshers.Profile = function()
			rank.Text = string.format(
				"🎬 %s%s",
				profile.RankName or "",
				if (profile.EquippedTitle or "") ~= "" then "  ·  [" .. profile.EquippedTitle .. "]" else ""
			)
			lvl.Text =
				string.format("LEVEL %d  ·  %d / %d XP", profile.Level or 1, profile.XP or 0, profile.XPNeeded or 100)
			clear(xpHolder)
			progressBar(
				xpHolder,
				0,
				0,
				400,
				18,
				(profile.XP or 0) / math.max(1, profile.XPNeeded or 100),
				Color3.fromRGB(120, 200, 255)
			)
			mainArt:Set(if (profile.EquippedMain or "") ~= "" then profile.EquippedMain else nil)
			mainLbl.Text = if (profile.EquippedMain or "") ~= ""
				then "MAIN: " .. StreamerPublicConfig.ROSTER[profile.EquippedMain].DisplayName
				else "No Main yet"
			local life = profile.Lifetime or {}
			statCards.Trophies.Text = tostring(profile.Trophies or 0)
			statCards.Wins.Text = tostring(profile.Wins or 0)
			statCards.Matches.Text = tostring(profile.MatchesPlayed or 0)
			statCards["Win rate"].Text = if (profile.MatchesPlayed or 0) > 0
				then string.format("%d%%", math.floor(100 * (profile.Wins or 0) / profile.MatchesPlayed + 0.5))
				else "–"
			statCards["Best streak"].Text = tostring(profile.BestStreak or 0)
			statCards.Collected.Text =
				string.format("%d/%d", profile.DiscoveredCount or 0, StreamerPublicConfig.Count())
			statCards.Rolls.Text = tostring(life.Rolls or 0)
			statCards["Rounds won"].Text = tostring(life.RoundsWon or 0)
		end
	end

	------------------------------------------------------------------------------------------ LEADERBOARDS
	local boardsData: any = {}
	do
		local m = modal("Leaderboards", "LEADERBOARDS", 980, 560)
		local cols = {}
		local specs = {
			{ Key = "TopCash", Title = "💵 TOP CASH", Color = Color3.fromRGB(60, 190, 80) },
			{ Key = "TopWins", Title = "🏆 TOP WINS", Color = Color3.fromRGB(230, 170, 30) },
			{ Key = "TopStreaks", Title = "🔥 TOP STREAKS", Color = Color3.fromRGB(240, 110, 30) },
		}
		for i, s in ipairs(specs) do
			local c = card(m.Body, Color3.fromRGB(48, 52, 62))
			place(c, (i - 1) * 320, 0, 308, 460)
			local h = card(c, s.Color)
			place(h, 0, 0, 308, 48)
			local ht = txt(h, s.Title, 24, nil, 3)
			ht.Size = UDim2.fromScale(1, 1)
			local list = Instance.new("Frame")
			list.BackgroundTransparency = 1
			place(list, 10, 56, 288, 396)
			list.ZIndex = Z + 3
			list.Parent = c
			local l = Instance.new("UIListLayout")
			l.Padding = UDim.new(0, 4)
			l.Parent = list
			cols[s.Key] = list
		end
		local scopeLbl = txt(m.Body, "", 14, Theme.Color.TextMuted, 2)
		place(scopeLbl, 0, 466, 948, 20)
		refreshers.Leaderboards = function()
			for key, list in pairs(cols) do
				clear(list)
				for i, r in ipairs((boardsData.Boards or {})[key] or {}) do
					local row = txt(
						list,
						string.format(
							"#%d  %s  ·  %s",
							i,
							string.sub(r.Name, 1, 14),
							if key == "TopCash" then fmtCash(r.Value) else tostring(r.Value)
						),
						17,
						if r.UserId == Players.LocalPlayer.UserId then Theme.Color.TextGold else nil,
						2,
						Enum.TextXAlignment.Left
					)
					row.Size = UDim2.fromOffset(288, 34)
					row.LayoutOrder = i
				end
			end
			scopeLbl.Text = if boardsData.Global
				then "Global leaderboards · refresh every minute"
				else "This server (global boards turn on in a published game)"
		end
	end

	------------------------------------------------------------------------------------------ SETTINGS
	do
		local m = modal("Settings", "SETTINGS", 700, 470)
		local body = m.Body
		local settings = { Music = 0.5, SFX = 0.8, ReduceMotion = false, TextScale = 1 }
		local pushQueued = false
		local function push()
			deps.OnSettingsChanged(settings)
			if not pushQueued then
				pushQueued = true
				task.delay(0.6, function()
					pushQueued = false
					Remotes.GetEvent("ProgressionAction"):FireServer({ Action = "SaveSettings", Settings = settings })
				end)
			end
		end
		-- each slider row is a fixed-width strip centred in the body (label · track · percent)
		local function slider(y: number, label: string, key: string)
			local row = Instance.new("Frame")
			row.Name = "SliderRow"
			row.BackgroundTransparency = 1
			row.AnchorPoint = Vector2.new(0.5, 0)
			row.Position = UDim2.new(0.5, 0, 0, y)
			row.Size = UDim2.fromOffset(600, 40)
			row.ZIndex = Z + 2
			row.Parent = body
			local l = txt(row, label, 24, nil, 3, Enum.TextXAlignment.Left)
			place(l, 0, 0, 190, 40)
			local track = Instance.new("Frame")
			track.BackgroundColor3 = Color3.fromRGB(26, 28, 34)
			place(track, 200, 12, 320, 16)
			track.ZIndex = Z + 3
			track.Parent = row
			UIKit.Corner(track, 8)
			local fill = Instance.new("Frame")
			fill.BackgroundColor3 = Color3.fromRGB(255, 205, 50)
			fill.Size = UDim2.fromScale(0.5, 1)
			fill.ZIndex = Z + 4
			fill.Parent = track
			UIKit.Corner(fill, 8)
			local knob = Instance.new("TextButton")
			knob.Text = ""
			knob.AutoButtonColor = false
			knob.AnchorPoint = Vector2.new(0.5, 0.5)
			knob.Size = UDim2.fromOffset(40, 40)
			knob.Position = UDim2.fromScale(0.5, 0.5)
			knob.BackgroundColor3 = Color3.new(1, 1, 1)
			knob.ZIndex = Z + 5
			knob.Parent = track
			UIKit.Corner(knob, 20)
			local ks = Instance.new("UIStroke")
			ks.Color = INK
			ks.Thickness = 2
			ks.Parent = knob
			local pct = txt(row, "50%", 20, nil, 2)
			place(pct, 530, 0, 70, 40)
			local function set(v: number)
				v = math.clamp(v, 0, 1);
				(settings :: any)[key] = v
				fill.Size = UDim2.fromScale(v, 1)
				knob.Position = UDim2.fromScale(v, 0.5)
				pct.Text = string.format("%d%%", math.floor(v * 100 + 0.5))
			end
			local dragging = false
			local function fromInput(pos: Vector3)
				local absX = track.AbsolutePosition.X
				local w = track.AbsoluteSize.X
				set((pos.X - absX) / math.max(1, w))
				push()
			end
			knob.InputBegan:Connect(function(input)
				if
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				then
					dragging = true
				end
			end)
			track.InputBegan:Connect(function(input)
				if
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				then
					dragging = true
					fromInput(input.Position)
				end
			end)
			UserInputService.InputChanged:Connect(function(input)
				if
					dragging
					and (
						input.UserInputType == Enum.UserInputType.MouseMovement
						or input.UserInputType == Enum.UserInputType.Touch
					)
				then
					fromInput(input.Position)
				end
			end)
			UserInputService.InputEnded:Connect(function(input)
				if
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				then
					dragging = false
				end
			end)
			return set
		end
		local setMusic = slider(10, "🎵 MUSIC", "Music")
		local setSfx = slider(70, "🔊 SOUND FX", "SFX")
		local motionBtn: UIKit.Button
		motionBtn = UIKit.Button({
			Color = "Blue",
			Label = "REDUCE MOTION: OFF",
			Width = 400,
			Height = 56,
			Parent = body,
			ZIndex = Z + 4,
			OnActivated = function()
				settings.ReduceMotion = not settings.ReduceMotion
				motionBtn:SetLabel("REDUCE MOTION: " .. (if settings.ReduceMotion then "ON" else "OFF"))
				push()
			end,
		})
		motionBtn.Root.AnchorPoint = Vector2.new(0.5, 0)
		motionBtn.Root.Position = UDim2.new(0.5, 0, 0, 140)
		local textBtn: UIKit.Button
		textBtn = UIKit.Button({
			Color = "Blue",
			Label = "TEXT SIZE: 100%",
			Width = 400,
			Height = 56,
			Parent = body,
			ZIndex = Z + 4,
			OnActivated = function()
				settings.TextScale = if settings.TextScale < 1.1
					then 1.15
					elseif settings.TextScale < 1.25 then 1.3
					else 1
				textBtn:SetLabel(string.format("TEXT SIZE: %d%%", math.floor(settings.TextScale * 100 + 0.5)))
				push()
			end,
		})
		textBtn.Root.AnchorPoint = Vector2.new(0.5, 0)
		textBtn.Root.Position = UDim2.new(0.5, 0, 0, 208)
		local tutBtn = UIKit.Button({
			Color = "Purple",
			Label = "REPLAY TUTORIAL",
			Width = 400,
			Height = 56,
			Parent = body,
			ZIndex = Z + 4,
			OnActivated = function()
				manager:Close()
				deps.OnReplayTutorial()
			end,
		})
		tutBtn.Root.AnchorPoint = Vector2.new(0.5, 0)
		tutBtn.Root.Position = UDim2.new(0.5, 0, 0, 276)
		local ver = txt(
			body,
			GameConfig.GAME_TITLE .. " · data v" .. tostring(GameConfig.DATA_VERSION),
			14,
			Theme.Color.TextMuted,
			2
		)
		ver.AnchorPoint = Vector2.new(0.5, 0)
		ver.Position = UDim2.new(0.5, 0, 0, 350)
		ver.Size = UDim2.fromOffset(600, 20)
		local loaded = false
		refreshers.Settings = function()
			if loaded or not profile.Settings then
				return
			end
			loaded = true
			for k, v in pairs(profile.Settings) do
				(settings :: any)[k] = v
			end
			setMusic(settings.Music)
			setSfx(settings.SFX)
			motionBtn:SetLabel("REDUCE MOTION: " .. (if settings.ReduceMotion then "ON" else "OFF"))
			textBtn:SetLabel(string.format("TEXT SIZE: %d%%", math.floor(settings.TextScale * 100 + 0.5)))
			deps.OnSettingsChanged(settings)
		end
	end

	------------------------------------------------------------------------------------------ OFFER (Creator Bundle)
	-- Layout from the offer-popup reference: featured item on a spinning sunburst (left), "+" extra items (right),
	-- green Robux button. Cosmetic only. Drawn with frames + our own icons (no reference assets).
	do
		local prod = GameConfig.DEV_PRODUCTS.CreatorBundle
		local m = modal("Offer", "CREATOR BUNDLE", 780, 470)
		local body = m.Body
		local stage = Instance.new("Frame")
		stage.Name = "Stage"
		stage.BackgroundColor3 = Color3.fromRGB(40, 70, 82)
		stage.ClipsDescendants = true
		place(stage, 0, 0, 320, 330)
		stage.ZIndex = Z + 2
		stage.Parent = body
		local sst = Instance.new("UIStroke")
		sst.Color = Color3.new(0, 0, 0)
		sst.Thickness = 2
		sst.Parent = stage
		local burst = Instance.new("Frame")
		burst.BackgroundTransparency = 1
		burst.AnchorPoint = Vector2.new(0.5, 0.5)
		burst.Position = UDim2.fromScale(0.5, 0.45)
		burst.Size = UDim2.fromOffset(520, 520)
		burst.ZIndex = Z + 2
		burst.Parent = stage
		for i = 0, 11 do
			local ray = Instance.new("Frame")
			ray.BorderSizePixel = 0
			ray.BackgroundColor3 = Color3.new(1, 1, 1)
			ray.BackgroundTransparency = 0.82
			ray.AnchorPoint = Vector2.new(0.5, 0.5)
			ray.Position = UDim2.fromScale(0.5, 0.5)
			ray.Size = UDim2.new(0, 34, 1, 0)
			ray.Rotation = i * 15
			ray.ZIndex = Z + 2
			ray.Parent = burst
		end
		local glow = Instance.new("Frame")
		glow.BackgroundColor3 = Color3.new(1, 1, 1)
		glow.BackgroundTransparency = 0.55
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Position = UDim2.fromScale(0.5, 0.45)
		glow.Size = UDim2.fromOffset(150, 150)
		glow.ZIndex = Z + 2
		glow.Parent = stage
		local gc = Instance.new("UICorner")
		gc.CornerRadius = UDim.new(0.5, 0)
		gc.Parent = glow
		local hero = Instance.new("ImageLabel")
		hero.BackgroundTransparency = 1
		hero.Image = GameConfig.UI_ICONS.Skins
		hero.ScaleType = Enum.ScaleType.Fit
		hero.AnchorPoint = Vector2.new(0.5, 0.5)
		hero.Position = UDim2.fromScale(0.5, 0.43)
		hero.Size = UDim2.fromOffset(190, 190)
		hero.ZIndex = Z + 3
		hero.Parent = stage
		local heroName = txt(stage, "Neon Studio Chair", 30, nil, 3, nil, Z + 4)
		place(heroName, 0, 268, 320, 44)

		local plus = txt(body, "+", 64, nil, 4)
		place(plus, 330, 110, 60, 80)

		local function extra(y: number, icon: string, label: string)
			local tile = Instance.new("Frame")
			tile.BackgroundTransparency = 1
			place(tile, 400, y, 340, 140)
			tile.ZIndex = Z + 2
			tile.Parent = body
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Image = icon
			img.ScaleType = Enum.ScaleType.Fit
			place(img, 0, 6, 110, 110)
			img.ZIndex = Z + 3
			img.Parent = tile
			local l = txt(tile, label, 24, nil, 3, Enum.TextXAlignment.Left, Z + 3)
			place(l, 118, 30, 220, 60)
			l.TextWrapped = true
		end
		extra(0, GameConfig.UI_ICONS.Titles, "Title: Verified Vibes")
		extra(120, GameConfig.UI_ICONS.Free, "Gold Confetti finisher")

		local note = txt(body, "Cosmetic only · no stat boost", 15, Theme.Color.TextMuted, 2, Enum.TextXAlignment.Left)
		place(note, 404, 266, 330, 22)
		local buy: UIKit.Button
		buy = UIKit.Button({
			Color = "Green",
			Label = "R$ " .. tostring(prod.PriceRobux),
			Width = 330,
			Height = 64,
			Parent = body,
			ZIndex = Z + 4,
			OnActivated = function()
				Remotes.GetEvent("PromptPurchase"):FireServer({ Kind = "Product", Key = "CreatorBundle" })
			end,
		})
		buy.Root.Position = UDim2.fromOffset(404, 300)

		local spinning = false
		refreshers.Offer = function()
			local owned = profile.OwnedCosmetics and profile.OwnedCosmetics.Chair_NeonStudio
			buy:SetLabel(if owned then "OWNED" else ("R$ " .. tostring(prod.PriceRobux)))
			buy:SetEnabled(not owned)
			if not spinning then
				spinning = true
				task.spawn(function()
					while gui.Parent do
						if openName == "Offer" then
							burst.Rotation = (burst.Rotation + 0.4) % 360
						end
						task.wait(1 / 30)
					end
				end)
			end
		end
	end

	------------------------------------------------------------------------------------------ API
	local ALIASES: { [string]: string } = {
		Daily = "Free",
		Skins = "Shop",
		Titles = "Shop",
		Premium = "Shop",
		StarterPack = "Offer",
		Odds = "Index",
	}
	local SHOP_TAB: { [string]: string } =
		{ Skins = "CHAIRS", Titles = "TITLES", Premium = "PASSES", StarterPack = "PASSES", Shop = "CHAIRS" }

	local screens = {} :: Screens
	screens.Gui = gui

	function screens.Open(_self: Screens, name: string): boolean
		local key = ALIASES[name] or name
		local m = modals[key]
		if not m then
			return false
		end
		if key == "Shop" then
			setShopTab(SHOP_TAB[name] or "CHAIRS")
		end
		openName = key
		local r = refreshers[key]
		if r then
			r()
		end
		manager:Open(m.Frame)
		return true
	end

	function screens.Close(_self: Screens)
		manager:Close()
	end

	function screens.IsOpen(_self: Screens): boolean
		return openName ~= nil
	end

	function screens.Refresh(_self: Screens, p: any)
		profile = p
		if refreshers.Settings then
			refreshers.Settings()
		end
		if openName and refreshers[openName] then
			refreshers[openName]()
		end
	end

	function screens.SetLeaderboards(_self: Screens, boards: any)
		boardsData = boards
		if openName == "Leaderboards" then
			refreshers.Leaderboards()
		end
	end

	function screens.OnCrateResult(_self: Screens, r: any)
		if openName ~= "Crates" then
			screens:Open("Crates")
		end
		task.spawn(crateApi.OnResult, r)
	end

	return screens
end

return MetaScreens
