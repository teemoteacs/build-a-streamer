--!strict
-- Lobby HUD (Figma: Screens / "Lobby HUD — 1280x720").
-- Left: FREE / SHOP / SKINS / TITLES. Right: STARTER PACK / PROFILE / WIN ROAD / INDEX / CRATES + LUCK chip.
-- Top-right: PREMIUM / QUESTS. Top-center: event timer. Bottom-left: FRIENDS BOOST + cash + "+".
-- Bottom-center: quick PLAY buttons (tables in the world also seat you).
-- Phones (short viewports) get a compact layout that keeps every button >= 44px tall. Display only:
-- every button just calls back into the HUD controller, which talks to the server.

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local UIFolder = script.Parent
local Theme = require(UIFolder:WaitForChild("Theme"))
local UIKit = require(UIFolder:WaitForChild("UIKit"))

local LobbyHud = {}

export type Callbacks = {
	OnOpen: (name: string) -> (),
	OnPlay1v1: () -> (),
	OnPlay4P: () -> (),
}

export type Hud = {
	Gui: ScreenGui,
	SetVisible: (self: Hud, visible: boolean) -> (),
	UpdateProfile: (self: Hud, profile: any) -> (),
	SetLuck: (self: Hud, multiplier: number) -> (),
	SetBadge: (self: Hud, name: string, count: number) -> (),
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

local function badge(parent: GuiObject): (Frame, TextLabel)
	local b = Instance.new("Frame")
	b.Name = "NotifBadge"
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.new(1, -6, 0, 6)
	b.Size = UDim2.fromOffset(24, 24)
	b.BackgroundColor3 = Theme.Color.Badge
	b.ZIndex = 20
	b.Visible = false
	b.Parent = parent
	UIKit.Corner(b, 12)
	UIKit.Outline(b, 3)
	local t = UIKit.Text(b, { Text = "0", Size = Theme.TextSize.LabelS, ZIndex = 21 })
	return b, t
end

function LobbyHud.new(playerGui: PlayerGui, callbacks: Callbacks): Hud
	local gui = Instance.new("ScreenGui")
	gui.Name = "BuildAStreamerLobbyHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 9
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = playerGui

	-- Roblox's player list sits on top of the right column; leaderboards live on the in-world towers instead.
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
	local btnH = if compact then 44 else 56
	local btnText = if compact then 17 else 24
	local gap = if compact then 6 else 12
	local edge = if compact then 8 else 20
	-- IgnoreGuiInset stays false, so y = 0 already sits below Roblox's top bar.
	local topY = if compact then 6 else 8

	local function updateScale()
		local c = Workspace.CurrentCamera
		if not c then
			return
		end
		local v = c.ViewportSize
		-- Compact layout is authored at 1:1 so touch targets stay >= 44px. Desktop scales with the screen.
		scale.Scale = if compact then 1 else math.clamp(math.min(v.X / 1280, v.Y / 720), 0.8, 1.3)
	end
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	end
	updateScale()

	local badges: { [string]: { Frame: Frame, Label: TextLabel } } = {}

	local function mk(
		parent: Instance,
		color: Theme.ButtonColor,
		label: string,
		icon: string,
		order: number,
		open: string?,
		count: string?
	)
		local b = UIKit.Button({
			Color = color,
			Label = label,
			Icon = icon,
			Count = count,
			Height = btnH,
			TextSize = btnText,
			LayoutOrder = order,
			Parent = parent,
			OnActivated = function()
				callbacks.OnOpen(open or label)
			end,
		})
		local bf, bl = badge(b.Root)
		badges[open or label] = { Frame = bf, Label = bl }
		return b
	end

	-- Left column
	local left = column(gui, "LeftColumn", Enum.HorizontalAlignment.Left, gap)
	-- On phones Roblox's floating menu buttons sit top-left, so the column starts lower.
	left.Position = UDim2.fromOffset(edge, topY + (if compact then 52 else 48))
	mk(left, "Green", "FREE", "🎁", 1, "Free")
	mk(left, "Gold", "SHOP", "🛒", 2, "Shop")
	mk(left, "Purple", "SKINS", "🪑", 3, "Skins")
	mk(left, "Blue", "TITLES", "🏷", 4, "Titles")

	-- Right column
	local right = column(gui, "RightColumn", Enum.HorizontalAlignment.Right, gap)
	right.AnchorPoint = Vector2.new(1, 0)
	right.Position = UDim2.new(1, -edge, 0, topY + (if compact then 40 else 64))
	mk(right, "Red", "STARTER PACK", "🎉", 1, "StarterPack", "SALE")
	mk(right, "Blue", "PROFILE", "👤", 2, "Profile")
	mk(right, "Gold", "WIN ROAD", "🏁", 3, "WinRoad")
	mk(right, "Purple", "INDEX", "📖", 4, "Index")
	mk(right, "Green", "CRATES", "📦", 5, "Crates")
	local luckBtn = UIKit.Button({
		Color = "Purple",
		Label = "1X LUCK",
		Icon = "🎲",
		Height = btnH,
		TextSize = btnText,
		LayoutOrder = 6,
		Parent = right,
		OnActivated = function()
			callbacks.OnOpen("Luck")
		end,
	})

	-- Top-right row
	local topRight = row(gui, "TopRight", gap)
	topRight.AnchorPoint = Vector2.new(1, 0)
	topRight.Position = UDim2.new(1, -edge, 0, topY)
	if compact then
		-- On phones the top-right row would collide with the right column: QUESTS moves to the left column
		-- (which has room) and PREMIUM is reachable from the Starter Pack screen.
		topRight.Visible = false
		mk(left, "Gold", "QUESTS", "📜", 5, "Quests")
	else
		mk(topRight, "Gold", "PREMIUM", "⭐", 1, "Premium")
		mk(topRight, "Purple", "QUESTS", "📜", 2, "Quests")
	end

	-- Top-center event timer
	local timer = UIKit.Chip({ Icon = "⏱", Label = "DAILY 00:00:00", Color = Theme.Button.Blue.Base, Parent = gui })
	timer.Root.AnchorPoint = Vector2.new(0.5, 0)
	timer.Root.Position = UDim2.new(0.5, 0, 0, if compact then 4 else 10)

	-- Bottom-left: friends boost + cash
	local bottomLeft = column(gui, "BottomLeft", Enum.HorizontalAlignment.Left, 6)
	bottomLeft.AnchorPoint = Vector2.new(0, 1)
	bottomLeft.Position = UDim2.new(0, edge, 1, -edge)
	local boost = UIKit.Text(bottomLeft, {
		Text = "FRIENDS BOOST: +0%",
		Font = Theme.Font.Label,
		Size = Theme.TextSize.LabelS,
		Color = Theme.Color.TextGold,
		Outline = 2,
		XAlign = Enum.TextXAlignment.Left,
		Name = "FriendsBoost",
	})
	boost.AutomaticSize = Enum.AutomaticSize.X
	boost.Size = UDim2.fromOffset(0, 20)
	boost.LayoutOrder = 1
	boost.Visible = not compact -- phones: keep the bottom-left clear of the left column
	local cashRow = row(bottomLeft, "CashRow", 6)
	cashRow.LayoutOrder = 2
	local cash =
		UIKit.Chip({ Icon = "$", Label = "0", Color = Theme.Button.Green.Base, Parent = cashRow, LayoutOrder = 1 })
	UIKit.Button({
		Color = "Green",
		Label = "+",
		Width = 48,
		Height = 44,
		TextSize = 26,
		LayoutOrder = 2,
		Parent = cashRow,
		OnActivated = function()
			callbacks.OnOpen("Shop")
		end,
	})
	local trophies =
		UIKit.Chip({ Icon = "🏆", Label = "0", Color = Theme.Button.Gold.Base, Parent = cashRow, LayoutOrder = 3 })
	UIKit.Button({
		Color = "Blue",
		Label = "⚙",
		Width = 48,
		Height = 44,
		TextSize = 22,
		LayoutOrder = 4,
		Parent = cashRow,
		OnActivated = function()
			callbacks.OnOpen("Settings")
		end,
	})

	-- Bottom-center quick play
	local play = row(gui, "QuickPlay", gap)
	play.AnchorPoint = Vector2.new(0.5, 1)
	play.Position = UDim2.new(0.5, 0, 1, -edge)
	UIKit.Button({
		Color = "Green",
		Label = "PLAY 1v1",
		Icon = "⚔",
		Height = btnH + 4,
		TextSize = btnText + 2,
		LayoutOrder = 1,
		Parent = play,
		OnActivated = callbacks.OnPlay1v1,
	})
	UIKit.Button({
		Color = "Blue",
		Label = "4P FFA",
		Icon = "👑",
		Height = btnH + 4,
		TextSize = btnText + 2,
		LayoutOrder = 2,
		Parent = play,
		OnActivated = callbacks.OnPlay4P,
	})
	if compact then
		-- Keep the centre clear of the cash row on narrow phones.
		play.Position = UDim2.new(0.5, 40, 1, -edge)
	end

	-- Daily countdown to next UTC midnight (display only).
	task.spawn(function()
		while gui.Parent do
			local now = os.time()
			local secs = 86400 - (now % 86400)
			timer:SetLabel(
				string.format("DAILY %02d:%02d:%02d", math.floor(secs / 3600), math.floor(secs / 60) % 60, secs % 60)
			)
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

	local hud = {} :: Hud
	hud.Gui = gui
	function hud.SetVisible(_self: Hud, visible: boolean)
		gui.Enabled = visible
	end
	function hud.UpdateProfile(_self: Hud, profile: any)
		cash:SetLabel(tostring(profile.Cash or 0))
		trophies:SetLabel(tostring(profile.Trophies or 0))
	end
	function hud.SetLuck(_self: Hud, multiplier: number)
		luckBtn:SetLabel(string.format("%sX LUCK", (string.format("%.2f", multiplier):gsub("%.?0+$", ""))))
	end
	function hud.SetBadge(_self: Hud, name: string, count: number)
		local b = badges[name]
		if b then
			b.Frame.Visible = count > 0
			b.Label.Text = tostring(count)
		end
	end
	return hud
end

return LobbyHud
