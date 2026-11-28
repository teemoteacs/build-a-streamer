--!strict
-- Studio-Grade Client HUD, Twin-Card VS Reel, 3D Stage Camera & SFX Controller (v3.0)
-- Modeled 1:1 on the viral reference video layout + roblox-game GUI/VFX best practices:
-- - Responsive UIScale across mobile phones, tablets, and desktop monitors
-- - Center Stage Twin Square Portrait Cards (Player Card ⚡ VS ⚡ Opponent Card) with Avatar Headshots perched on top
-- - Decelerating Slot-Machine "ROLLING..." Portrait Reel + Tilted Yellow "NEW!" Stamp + "NEW STREAMER! INDEX N/75" Banner
-- - Dual-Layer Portrait Stack: Real Photos (rbxgameasset://Images/STR_001..075) + Instant High-Res Roblox Bust Fallback
-- - Left & Right 6-Slot Columns with Square Mini-Portrait Boxes, Cyan Top-2 Tells, & Overlaid Red "STEAL" Badges
-- - Hybrid 2D + 3D Stage Showdown Sequence, 75-Card Photo Index, Cash Shop, Streak Redemption, & Odds Compliance Modal

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local OddsCalculator = require(Shared:WaitForChild("OddsCalculator"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RigAndGagGenerator = require(Shared:WaitForChild("RigAndGagGenerator"))
local StreamerPublicConfig = require(Shared:WaitForChild("StreamerPublicConfig"))
local UIKit = require(script.Parent:WaitForChild("UI"):WaitForChild("UIKit"))
local BattlePlayback = require(script.Parent:WaitForChild("UI"):WaitForChild("BattlePlayback"))
local DraftActionBar = require(script.Parent:WaitForChild("UI"):WaitForChild("DraftActionBar"))
local LobbyHud = require(script.Parent:WaitForChild("UI"):WaitForChild("LobbyHud"))
local MetaScreens = require(script.Parent:WaitForChild("UI"):WaitForChild("MetaScreens"))

local ALL_STREAMER_IDS: { string } = {}
for id in pairs(StreamerPublicConfig.ROSTER) do
	table.insert(ALL_STREAMER_IDS, id)
end
table.sort(ALL_STREAMER_IDS)

-- Built-in engine audio (zero external asset permission errors)
local function makeSound(name: string, soundId: string, volume: number, pitch: number): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = soundId
	s.Volume = volume
	s.PlaybackSpeed = pitch
	s.Parent = SoundService
	return s
end

-- v5: every HUD sound comes from the shared GameConfig.AUDIO set (original ElevenLabs SFX once uploaded,
-- soft fallbacks until then). The old electronic pings are gone.
local function uiSound(key: string, fallbackName: string): Sound
	return UIKit.Sound(key) or makeSound(fallbackName, "rbxasset://sounds/button.wav", 0.3, 0.9)
end
local SFX = {
	Click = uiSound("Click", "ClickSFX"),
	Tick = uiSound("ReelTick", "ReelTickSFX"),
	LockPop = uiSound("Lock", "LockPopSFX"),
	Steal = uiSound("Open", "StealSFX"),
	Clash = uiSound("Lock", "ClashSFX"),
	Victory = uiSound("Victory", "VictorySFX"),
}

local myProfile: any = {
	Cash = 100,
	Trophies = 0,
	Wins = 0,
	MatchesPlayed = 0,
	WinStreak = 0,
	LossStreak = 0,
	PendingBrokenStreak = 0,
	RedemptionUsedThisRun = false,
	DiscoveredCount = 0,
	DiscoveredStreamers = {},
	ClaimedMilestones = {},
	OwnedCosmetics = { Chair_PlasticLawn = true },
	EquippedChair = "Chair_PlasticLawn",
	EquippedTitle = "",
	HasCollectorLuck = false,
	Has2xLuckPass = false,
	ArePaidRandomItemsRestricted = false,
	FreeTokens = { Steal = 0, Reroll = 1 },
	PaidCredits = { SeeBest = 0, Reroll = 0, Shuffle = 0, RevealAll = 0, Steal = 0, ExtraSpin = 0 },
}

local currentDraftState: any = nil
local bestCategoryHint: string? = nil
local revealedStatsForCurrent: { [string]: number }? = nil
local pendingShuffleSlot: string? = nil
local hintsPopoverOpen = false
local isRollingAnimPlaying = false
local lastRolledRoundKey = ""

local matchBlur = Instance.new("BlurEffect")
matchBlur.Name = "BuildAStreamerMatchBlur"
matchBlur.Size = 0
matchBlur.Parent = Lighting

-- Root ScreenGui + Responsive UIScale (gui-systems.md best practice)
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BuildAStreamerHUD"
screenGui.IgnoreGuiInset = true
screenGui.ResetOnSpawn = false
screenGui.DisplayOrder = 10
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

local uiScale = Instance.new("UIScale")
uiScale.Parent = screenGui

local function updateResponsiveScale()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	if vp.X > 0 and vp.Y > 0 then
		uiScale.Scale = math.clamp(math.min(vp.X / 1100, vp.Y / 660), 0.56, 1.15)
	end
end
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
	updateResponsiveScale()
end

local function corner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function stroke(parent: GuiObject, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function applyTextOutline(lbl: TextLabel | TextButton, thickness: number?)
	local ts = Instance.new("UIStroke")
	ts.Color = Color3.fromRGB(10, 12, 20)
	ts.Thickness = thickness or 2
	ts.Parent = lbl
end

-- Dual-Layer Portrait Helper:
-- Bottom = Instant high-res Roblox Creator Bust (works immediately on F5 with zero uploads!)
-- Top = Real Streamer Photo (rbxgameasset://Images/STR_XXX or PortraitAssetId — auto-renders once dragged into Studio Asset Manager!)
type PortraitPair = {
	Container: Frame,
	FallbackBust: ImageLabel,
	RealPhoto: ImageLabel,
}

local function createPortraitBox(parent: Instance, size: UDim2, pos: UDim2, radius: number): PortraitPair
	local box = Instance.new("Frame")
	box.Size = size
	box.Position = pos
	box.BackgroundColor3 = Color3.fromRGB(22, 28, 46)
	box.ClipsDescendants = true
	box.Parent = parent
	corner(box, radius)

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.fromRGB(48, 58, 92), Color3.fromRGB(18, 22, 36))
	grad.Rotation = 90
	grad.Parent = box

	local bust = Instance.new("ImageLabel")
	bust.Name = "FallbackBust"
	bust.Size = UDim2.new(1, 0, 1, 0)
	bust.BackgroundTransparency = 1
	bust.ScaleType = Enum.ScaleType.Crop
	bust.Parent = box
	corner(bust, radius)

	local real = Instance.new("ImageLabel")
	real.Name = "RealPhoto"
	real.Size = UDim2.new(1, 0, 1, 0)
	real.BackgroundTransparency = 1
	real.ScaleType = Enum.ScaleType.Crop
	real.ZIndex = 2
	real.Parent = box
	corner(real, radius)

	-- Stylized monogram placeholder shown until original card art (PortraitAssetId) is uploaded.
	local mono = Instance.new("TextLabel")
	mono.Name = "Monogram"
	mono.Size = UDim2.new(1, 0, 1, 0)
	mono.BackgroundTransparency = 1
	mono.Font = Enum.Font.FredokaOne
	mono.TextScaled = true
	mono.TextColor3 = Color3.new(1, 1, 1)
	mono.Text = ""
	mono.ZIndex = 1
	mono.Parent = bust
	local monoPad = Instance.new("UIPadding")
	monoPad.PaddingTop = UDim.new(0.18, 0)
	monoPad.PaddingBottom = UDim.new(0.18, 0)
	monoPad.PaddingLeft = UDim.new(0.12, 0)
	monoPad.PaddingRight = UDim.new(0.12, 0)
	monoPad.Parent = mono
	applyTextOutline(mono, 2)

	return { Container = box, FallbackBust = bust, RealPhoto = real }
end

local function monogramFor(displayName: string): string
	local letters = {}
	for word in string.gmatch(displayName, "[%w]+") do
		table.insert(letters, string.upper(string.sub(word, 1, 1)))
		if #letters == 2 then
			break
		end
	end
	if #letters == 1 then
		return string.upper(string.sub(displayName, 1, 2))
	end
	return table.concat(letters)
end

local function setPortraitStreamer(pair: PortraitPair, streamerId: string?)
	local mono = pair.FallbackBust:FindFirstChild("Monogram") :: TextLabel?
	if not streamerId then
		pair.FallbackBust.Image = ""
		pair.RealPhoto.Image = ""
		if mono then
			mono.Text = ""
		end
		return
	end
	local pub = StreamerPublicConfig.ROSTER[streamerId]
	if not pub then
		return
	end
	-- Likeness guardrail: no real-account headshots and no real photos. Original card art only.
	pair.FallbackBust.Image = if GameConfig.LIKENESS.UseRealAccountAvatars
		then string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=420&h=420", pub.RobloxUserId)
		else ""
	pair.FallbackBust.BackgroundTransparency = 0
	pair.FallbackBust.BackgroundColor3 = (GameConfig.RARITY_COLORS :: any)[pub.Rarity] or Color3.fromRGB(60, 70, 96)
	if mono then
		mono.Text = monogramFor(pub.DisplayName)
	end
	if pub.PortraitAssetId ~= "rbxassetid://0" and pub.PortraitAssetId ~= "" then
		pair.RealPhoto.Image = pub.PortraitAssetId
	elseif GameConfig.LIKENESS.UseRealPhotoGameAssets then
		pair.RealPhoto.Image = pub.RealPhotoGameAsset
	else
		pair.RealPhoto.Image = ""
	end
end

-- Top Persistent Lobby Bar
local topLobbyBar = Instance.new("Frame")
topLobbyBar.Size = UDim2.new(1, -28, 0, 42)
topLobbyBar.Position = UDim2.new(0, 14, 0, 10)
topLobbyBar.BackgroundTransparency = 1
topLobbyBar.Parent = screenGui

local statsPill = Instance.new("TextLabel")
statsPill.Size = UDim2.new(0, 350, 1, 0)
statsPill.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
statsPill.TextColor3 = Color3.new(1, 1, 1)
statsPill.Font = Enum.Font.GothamBold
statsPill.TextSize = 13
statsPill.Text = "💵 100  |  🏆 0  |  🔥 Streak: 0  |  📖 0/75"
statsPill.Parent = topLobbyBar
corner(statsPill, 10)
stroke(statsPill, Color3.fromRGB(65, 78, 110), 1.5)

local function makeTopBtn(text: string, xRightOffset: number, width: number, bg: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, width, 1, 0)
	b.Position = UDim2.new(1, xRightOffset, 0, 0)
	b.BackgroundColor3 = bg
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBlack
	b.TextSize = 13
	b.Text = text
	b.Parent = topLobbyBar
	corner(b, 10)
	applyTextOutline(b, 1.4)
	return b
end

local quick1v1Btn = makeTopBtn("⚔️ 1v1", -576, 98, Color3.fromRGB(42, 188, 96))
local quick4PBtn = makeTopBtn("👑 4P FFA", -470, 106, Color3.fromRGB(66, 135, 255))
local indexBtn = makeTopBtn("📖 INDEX", -356, 104, Color3.fromRGB(224, 148, 36))
local shopBtn = makeTopBtn("🪑 SHOP", -244, 102, Color3.fromRGB(228, 72, 132))
local oddsBtn = makeTopBtn("🍀 LUCK 1x [?]", -134, 134, Color3.fromRGB(145, 72, 255))
local helpBtn = makeTopBtn("❓", 0, 96, Color3.fromRGB(70, 84, 120))

-- LOBBY LAYOUT
-- Roblox's own topbar (menu/chat buttons) sits in the top-left ~58px, and the old full-width bar collided with it.
-- Currency moves to a top-center pill; actions move to a left-side icon dock (standard Roblox lobby layout).
statsPill.Parent = screenGui
statsPill.AnchorPoint = Vector2.new(0.5, 0)
statsPill.Size = UDim2.new(0, 440, 0, 40)
statsPill.Position = UDim2.new(0.5, 0, 0, math.max(8, GuiService:GetGuiInset().Y - 50))
statsPill.Font = Enum.Font.GothamBlack
statsPill.TextSize = 15
UIKit.Shade(statsPill, 0.8)

local lobbyDock = Instance.new("Frame")
lobbyDock.Name = "LobbyDock"
lobbyDock.AnchorPoint = Vector2.new(0, 0.5)
lobbyDock.Position = UDim2.new(0, 12, 0.5, 24)
lobbyDock.Size = UDim2.new(0, 96, 0, 84 + 5 * 68 + 5 * 8)
lobbyDock.BackgroundTransparency = 1
lobbyDock.Parent = screenGui

local dockLayout = Instance.new("UIListLayout")
dockLayout.SortOrder = Enum.SortOrder.LayoutOrder
dockLayout.Padding = UDim.new(0, 8)
dockLayout.Parent = lobbyDock

local function dockify(btn: TextButton, order: number, label: string, height: number)
	btn.Parent = lobbyDock
	btn.LayoutOrder = order
	btn.Size = UDim2.new(1, 0, 0, height)
	btn.Text = label
	btn.TextSize = if height > 70 then 15 else 13
	btn.TextWrapped = true
	UIKit.Shade(btn, 0.7)
end

dockify(quick1v1Btn, 1, "⚔️\nPLAY 1v1", 84)
dockify(quick4PBtn, 2, "👑\n4P FFA", 68)
dockify(indexBtn, 3, "📖\nINDEX", 68)
dockify(shopBtn, 4, "🪑\nSHOP", 68)
dockify(oddsBtn, 5, "🍀\nLUCK 1x", 68)
dockify(helpBtn, 6, "❓\nHOW TO", 68)
topLobbyBar:Destroy()

-- v4: the Figma lobby HUD (UI/LobbyHud) replaces the old left dock + stats pill. The old buttons are kept
-- (hidden) because existing handlers below still reference them.
local lobbyHud: LobbyHud.Hud? = nil

-- The lobby HUD hides during drafting/showdown so the match has the whole screen.
local function setLobbyHudVisible(visible: boolean)
	lobbyDock.Visible = false
	statsPill.Visible = false
	if lobbyHud then
		lobbyHud:SetVisible(visible)
	end
	-- v2: the W/L/CLIP reaction bar only shows during the battle (ShowdownSequence), never in the lobby or draft.
	local reactions = screenGui:FindFirstChild("ChatReactionBar")
	if reactions and reactions:IsA("GuiObject") then
		reactions.Visible = false
	end
end
setLobbyHudVisible(true)

-- Toast Notification
local toastLabel = Instance.new("TextLabel")
toastLabel.Size = UDim2.new(0, 520, 0, 38)
toastLabel.Position = UDim2.new(0.5, -260, 0, 58)
toastLabel.BackgroundColor3 = Color3.fromRGB(24, 28, 44)
toastLabel.TextColor3 = Color3.fromRGB(255, 224, 92)
toastLabel.Font = Enum.Font.GothamBold
toastLabel.TextSize = 14
toastLabel.Visible = false
toastLabel.ZIndex = 35
toastLabel.Parent = screenGui
corner(toastLabel, 8)
stroke(toastLabel, Color3.fromRGB(255, 210, 75), 1.5)

-- Toasts now stack and animate instead of overwriting one label.
toastLabel:Destroy()
local toaster = UIKit.NewToaster(screenGui)
local function showToast(msg: string)
	toaster:Push(msg)
end

local modals = UIKit.NewModalManager(screenGui)

-- Modal Builder
-- v5: give an old flat label/button/frame a beveled, glossy surface. Text moves to an outlined child on top
-- (a GuiObject's children draw over its own text); Text / TextColor3 / BackgroundColor3 changes keep working.
local WHITE = Color3.new(1, 1, 1)
local function skinFlat(obj: GuiObject, kind: ("Button" | "Panel")?)
	if obj:GetAttribute("UIKitFlatSkinned") then
		return
	end
	obj:SetAttribute("UIKitFlatSkinned", true)
	local k = kind or "Button"
	local base = obj.BackgroundColor3
	obj.BackgroundTransparency = 1
	for _, st in ipairs(obj:GetChildren()) do
		if st:IsA("UIStroke") and st.ApplyStrokeMode == Enum.ApplyStrokeMode.Border and k == "Button" then
			st.Enabled = false
		end
	end
	local bev = UIKit.Bevel(obj, k, base:Lerp(WHITE, if k == "Panel" then 0.08 else 0.32), base, obj.ZIndex, {
		Shadow = false,
		Stripes = k == "Button",
	})
	obj:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		local c = obj.BackgroundColor3
		bev:SetColors(c:Lerp(WHITE, if k == "Panel" then 0.08 else 0.32), c)
	end)
	if obj:IsA("TextLabel") or obj:IsA("TextButton") then
		local src = obj :: any
		local lbl = UIKit.Text(obj, {
			Text = src.Text,
			Size = src.TextSize,
			Color = src.TextColor3,
			Outline = 2.5,
			XAlign = src.TextXAlignment,
			ZIndex = obj.ZIndex + 3,
		})
		lbl.TextWrapped = src.TextWrapped
		lbl.TextYAlignment = src.TextYAlignment
		local ownStroke = obj:FindFirstChildOfClass("UIStroke")
		if ownStroke and ownStroke.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual then
			ownStroke.Enabled = false
		end
		src.TextTransparency = 1
		obj:GetPropertyChangedSignal("Text"):Connect(function()
			lbl.Text = src.Text
		end)
		obj:GetPropertyChangedSignal("TextColor3"):Connect(function()
			lbl.TextColor3 = src.TextColor3
		end)
		obj:GetPropertyChangedSignal("TextSize"):Connect(function()
			lbl.TextSize = src.TextSize
		end)
	end
end

local function createModalFrame(name: string, w: number, h: number, strokeColor: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = UDim2.new(0, w, 0, h)
	f.Position = UDim2.new(0.5, -w / 2, 0.5, -h / 2)
	f.BackgroundColor3 = Color3.fromRGB(15, 19, 30)
	f.Visible = false
	f.ZIndex = 25
	f.Parent = screenGui
	corner(f, 14)
	stroke(f, strokeColor, 2.2)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 110, 0, 34)
	closeBtn.Position = UDim2.new(0.5, -55, 1, -44)
	closeBtn.BackgroundColor3 = Color3.fromRGB(58, 68, 94)
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 13
	closeBtn.Text = "CLOSE"
	closeBtn.ZIndex = 27
	closeBtn.Parent = f
	corner(closeBtn, 8)
	closeBtn.Name = "CloseBtn"
	closeBtn.Activated:Connect(function()
		SFX.Click:Play()
		modals:Close()
	end)

	local xBtn = Instance.new("TextButton")
	xBtn.Name = "XBtn"
	xBtn.Size = UDim2.new(0, 32, 0, 32)
	xBtn.Position = UDim2.new(1, -40, 0, 8)
	xBtn.BackgroundColor3 = Color3.fromRGB(205, 52, 70)
	xBtn.TextColor3 = Color3.new(1, 1, 1)
	xBtn.Font = Enum.Font.GothamBlack
	xBtn.TextSize = 16
	xBtn.Text = "X"
	xBtn.ZIndex = 28
	xBtn.Parent = f
	corner(xBtn, 8)
	xBtn.Activated:Connect(function()
		SFX.Click:Play()
		modals:Close()
	end)

	UIKit.Shade(f, 0.85)
	modals:Register(f)
	return f
end

-- 1. Odds Compliance Modal
local oddsModal = createModalFrame("OddsModal", 430, 330, Color3.fromRGB(156, 92, 255))
local oddsBody = Instance.new("TextLabel")
oddsBody.Size = UDim2.new(1, -32, 1, -68)
oddsBody.Position = UDim2.new(0, 16, 0, 16)
oddsBody.BackgroundTransparency = 1
oddsBody.TextColor3 = Color3.new(1, 1, 1)
oddsBody.Font = Enum.Font.GothamMedium
oddsBody.TextSize = 14
oddsBody.TextXAlignment = Enum.TextXAlignment.Left
oddsBody.TextYAlignment = Enum.TextYAlignment.Top
oddsBody.ZIndex = 26
oddsBody.Parent = oddsModal

local function refreshOddsModal()
	local ctx: OddsCalculator.PlayerLuckContext = {
		Has2xLuckPass = myProfile.Has2xLuckPass == true,
		HasCollectorBonus = myProfile.HasCollectorLuck == true,
		ComebackPityActive = (myProfile.LossStreak or 0) >= GameConfig.PITY.ConsecutiveLossesForComeback,
		FirstMatchPityActive = (myProfile.MatchesPlayed or 0) == 0,
	}
	local mult = if GameConfig.LUCK.Model == "TierTables"
		then select(2, OddsCalculator.ResolveTierKey(ctx))
		else OddsCalculator.GetLuckMultiplier(ctx)
	oddsBtn.Text = string.format("🍀\nLUCK %.2gx", mult)
	if lobbyHud then
		lobbyHud:SetLuck(mult)
	end

	local dist = OddsCalculator.GetExactPercentages(ctx, false, false)
	local lines = {
		string.format("LIVE STREAMER ROLL ODDS (Active Luck: %.2gx)", mult),
		"----------------------------------------",
	}
	for _, rarity in ipairs(GameConfig.RARITY_ORDER) do
		table.insert(lines, string.format("• %-10s : %5.1f%%", rarity, (dist :: any)[rarity] :: number))
	end
	table.insert(lines, "----------------------------------------")
	if ctx.ComebackPityActive then
		table.insert(lines, "🔥 COMEBACK PITY ACTIVE: Round 3 is 100% Epic+!")
	else
		table.insert(lines, "Pity Rule: 2 losses in a row guarantees Epic+ on Round 3.")
	end
	if myProfile.ArePaidRandomItemsRestricted then
		table.insert(lines, "🛡️ Region Policy: Paid random spins hidden; Free Tokens active.")
	end
	oddsBody.Text = table.concat(lines, "\n")
end

-- 2. 75-Streamer Portrait Index Modal
local indexModal = createModalFrame("IndexModal", 680, 460, Color3.fromRGB(235, 168, 42))
local indexHeader = Instance.new("TextLabel")
indexHeader.Size = UDim2.new(1, -24, 0, 28)
indexHeader.Position = UDim2.new(0, 12, 0, 10)
indexHeader.BackgroundTransparency = 1
indexHeader.TextColor3 = Color3.new(1, 1, 1)
indexHeader.Font = Enum.Font.GothamBlack
indexHeader.TextSize = 18
indexHeader.ZIndex = 26
indexHeader.Parent = indexModal

local milestoneRow = Instance.new("Frame")
milestoneRow.Size = UDim2.new(1, -24, 0, 38)
milestoneRow.Position = UDim2.new(0, 12, 0, 42)
milestoneRow.BackgroundTransparency = 1
milestoneRow.ZIndex = 26
milestoneRow.Parent = indexModal

local milestoneButtons: { [number]: TextButton } = {}
for idx, m in ipairs(GameConfig.INDEX_MILESTONES) do
	local mb = Instance.new("TextButton")
	mb.Size = UDim2.new(0.25, -6, 1, 0)
	mb.Position = UDim2.new((idx - 1) * 0.25, 3, 0, 0)
	mb.BackgroundColor3 = Color3.fromRGB(36, 44, 68)
	mb.TextColor3 = Color3.new(1, 1, 1)
	mb.Font = Enum.Font.GothamBold
	mb.TextSize = 11
	mb.TextWrapped = true
	mb.Text = string.format("🎁 %d/75\n%s", m.Count, m.Label)
	mb.ZIndex = 27
	mb.Parent = milestoneRow
	corner(mb, 8)
	milestoneButtons[m.Count] = mb
	mb.Activated:Connect(function()
		SFX.Click:Play()
		Remotes.GetEvent("ClaimMilestone"):FireServer({ MilestoneCount = m.Count })
	end)
end

local indexScroll = Instance.new("ScrollingFrame")
indexScroll.Size = UDim2.new(1, -24, 1, -142)
indexScroll.Position = UDim2.new(0, 12, 0, 88)
indexScroll.BackgroundColor3 = Color3.fromRGB(10, 14, 24)
indexScroll.BorderSizePixel = 0
indexScroll.ScrollBarThickness = 6
indexScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
indexScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
indexScroll.ZIndex = 26
indexScroll.Parent = indexModal
corner(indexScroll, 8)

local indexGrid = Instance.new("UIGridLayout")
indexGrid.CellSize = UDim2.new(0, 122, 0, 138)
indexGrid.CellPadding = UDim2.new(0, 8, 0, 8)
indexGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
indexGrid.Parent = indexScroll

local indexCards: { [string]: { Card: Frame, Stroke: UIStroke, Portrait: PortraitPair, Label: TextLabel } } = {}
for i = 1, 75 do
	local id = string.format("STR_%03d", i)
	local cell = Instance.new("Frame")
	cell.LayoutOrder = i
	cell.BackgroundColor3 = Color3.fromRGB(20, 26, 42)
	cell.ZIndex = 27
	cell.Parent = indexScroll
	corner(cell, 10)
	local cStroke = stroke(cell, Color3.fromRGB(48, 56, 78), 1.5)

	local port = createPortraitBox(cell, UDim2.new(0, 92, 0, 92), UDim2.new(0.5, -46, 0, 8), 8)
	port.Container.ZIndex = 27
	port.FallbackBust.ZIndex = 27
	port.RealPhoto.ZIndex = 28

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -8, 0, 32)
	lbl.Position = UDim2.new(0, 4, 1, -34)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = Color3.fromRGB(150, 160, 185)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.ZIndex = 28
	lbl.Parent = cell

	indexCards[id] = { Card = cell, Stroke = cStroke, Portrait = port, Label = lbl }
end

local function refreshIndexModal()
	indexHeader.Text = string.format("📖 STREAMER INDEX (%d / 75 DISCOVERED)", myProfile.DiscoveredCount or 0)
	local disc = myProfile.DiscoveredStreamers or {}
	for i = 1, 75 do
		local id = string.format("STR_%03d", i)
		local entry = indexCards[id]
		local pub = StreamerPublicConfig.ROSTER[id]
		if disc[id] and pub then
			setPortraitStreamer(entry.Portrait, id)
			entry.Portrait.FallbackBust.ImageColor3 = Color3.new(1, 1, 1)
			entry.Portrait.RealPhoto.ImageColor3 = Color3.new(1, 1, 1)
			entry.Label.Text = pub.DisplayName
			entry.Label.TextColor3 = (GameConfig.RARITY_COLORS :: any)[pub.Rarity] or Color3.new(1, 1, 1)
			entry.Stroke.Color = (GameConfig.RARITY_COLORS :: any)[pub.Rarity] or Color3.new(1, 1, 1)
		else
			setPortraitStreamer(entry.Portrait, id)
			-- Dark silhouette tease for undiscovered streamers!
			entry.Portrait.FallbackBust.ImageColor3 = Color3.new(0, 0, 0)
			entry.Portrait.RealPhoto.ImageColor3 = Color3.new(0, 0, 0)
			entry.Label.Text = "???"
			entry.Label.TextColor3 = Color3.fromRGB(115, 125, 148)
			entry.Stroke.Color = Color3.fromRGB(45, 52, 72)
		end
	end

	local claimed = myProfile.ClaimedMilestones or {}
	for count, mb in pairs(milestoneButtons) do
		if claimed[tostring(count)] then
			mb.BackgroundColor3 = Color3.fromRGB(42, 130, 74)
		elseif (myProfile.DiscoveredCount or 0) >= count then
			mb.BackgroundColor3 = Color3.fromRGB(235, 168, 38)
		else
			mb.BackgroundColor3 = Color3.fromRGB(36, 44, 68)
		end
	end
end

-- 3. Cash Cosmetics Shop Modal
local shopModal = createModalFrame("ShopModal", 500, 390, Color3.fromRGB(228, 72, 132))
local shopHeader = Instance.new("TextLabel")
shopHeader.Size = UDim2.new(1, -24, 0, 30)
shopHeader.Position = UDim2.new(0, 12, 0, 10)
shopHeader.BackgroundTransparency = 1
shopHeader.TextColor3 = Color3.new(1, 1, 1)
shopHeader.Font = Enum.Font.GothamBlack
shopHeader.TextSize = 18
shopHeader.Text = "🪑 STREAMER SETUP & TITLE SHOP (F2P CASH)"
shopHeader.ZIndex = 26
shopHeader.Parent = shopModal

local shopScroll = Instance.new("ScrollingFrame")
shopScroll.Size = UDim2.new(1, -24, 1, -98)
shopScroll.Position = UDim2.new(0, 12, 0, 44)
shopScroll.BackgroundTransparency = 1
shopScroll.BorderSizePixel = 0
shopScroll.ScrollBarThickness = 6
shopScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
shopScroll.ZIndex = 26
shopScroll.Parent = shopModal

local shopLayout = Instance.new("UIListLayout")
shopLayout.Padding = UDim.new(0, 6)
shopLayout.Parent = shopScroll

local shopItemBtns: { [string]: TextButton } = {}
for cosId, _info in pairs(GameConfig.COSMETIC_SHOP) do
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -10, 0, 40)
	b.BackgroundColor3 = Color3.fromRGB(26, 32, 50)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.ZIndex = 27
	b.Parent = shopScroll
	corner(b, 8)
	shopItemBtns[cosId] = b
	b.Activated:Connect(function()
		SFX.Click:Play()
		Remotes.GetEvent("BuyCosmetic"):FireServer({ CosmeticId = cosId })
	end)
end

local function refreshShopModal()
	local owned = myProfile.OwnedCosmetics or {}
	for cosId, btn in pairs(shopItemBtns) do
		local info = (GameConfig.COSMETIC_SHOP :: any)[cosId]
		if myProfile.EquippedChair == cosId or myProfile.EquippedTitle == info.Name then
			btn.Text = "✅ EQUIPPED: " .. info.Name
			btn.BackgroundColor3 = Color3.fromRGB(38, 148, 82)
		elseif owned[cosId] then
			btn.Text = "EQUIP " .. info.Name
			btn.BackgroundColor3 = Color3.fromRGB(52, 88, 165)
		else
			btn.Text = string.format("%s [%s] — 💵 %d Cash", info.Name, info.Category, info.CostCash)
			btn.BackgroundColor3 = Color3.fromRGB(26, 32, 50)
		end
	end
end

-- 4. Streak Redemption Modal
local streakModal = createModalFrame("StreakModal", 440, 230, Color3.fromRGB(255, 78, 92))
local streakTitle = Instance.new("TextLabel")
streakTitle.Size = UDim2.new(1, -24, 0, 54)
streakTitle.Position = UDim2.new(0, 12, 0, 14)
streakTitle.BackgroundTransparency = 1
streakTitle.TextColor3 = Color3.new(1, 1, 1)
streakTitle.Font = Enum.Font.GothamBlack
streakTitle.TextSize = 16
streakTitle.TextWrapped = true
streakTitle.ZIndex = 26
streakTitle.Parent = streakModal

local freeBotRedeemBtn = Instance.new("TextButton")
freeBotRedeemBtn.Size = UDim2.new(1, -32, 0, 44)
freeBotRedeemBtn.Position = UDim2.new(0, 16, 0, 76)
freeBotRedeemBtn.BackgroundColor3 = Color3.fromRGB(38, 186, 92)
freeBotRedeemBtn.TextColor3 = Color3.new(1, 1, 1)
freeBotRedeemBtn.Font = Enum.Font.GothamBlack
freeBotRedeemBtn.TextSize = 14
freeBotRedeemBtn.Text = "⚔️ BEAT REDEMPTION BOSS BOT (FREE)"
freeBotRedeemBtn.ZIndex = 27
freeBotRedeemBtn.Parent = streakModal
corner(freeBotRedeemBtn, 10)

local paidRestoreBtn = Instance.new("TextButton")
paidRestoreBtn.Size = UDim2.new(1, -32, 0, 42)
paidRestoreBtn.Position = UDim2.new(0, 16, 0, 128)
paidRestoreBtn.BackgroundColor3 = Color3.fromRGB(235, 148, 32)
paidRestoreBtn.TextColor3 = Color3.new(1, 1, 1)
paidRestoreBtn.Font = Enum.Font.GothamBlack
paidRestoreBtn.TextSize = 14
paidRestoreBtn.ZIndex = 27
paidRestoreBtn.Parent = streakModal
corner(paidRestoreBtn, 10)

freeBotRedeemBtn.Activated:Connect(function()
	modals:Close()
	Remotes.GetEvent("TableAction"):FireServer({ Action = "StreakChoice", Choice = "FreeBotRedemption" })
end)
paidRestoreBtn.Activated:Connect(function()
	modals:Close()
	Remotes.GetEvent("TableAction"):FireServer({ Action = "StreakChoice", Choice = "PaidRestore" })
end)

-- 5. How To Play (auto-opens on a player's very first visit)
local howToModal = createModalFrame("HowToModal", 540, 380, Color3.fromRGB(66, 140, 255))
local howTitle = Instance.new("TextLabel")
howTitle.Size = UDim2.new(1, -24, 0, 36)
howTitle.Position = UDim2.new(0, 12, 0, 12)
howTitle.BackgroundTransparency = 1
howTitle.TextColor3 = Color3.new(1, 1, 1)
howTitle.Font = Enum.Font.GothamBlack
howTitle.TextSize = 24
howTitle.Text = "HOW TO PLAY"
howTitle.ZIndex = 26
howTitle.Parent = howToModal
applyTextOutline(howTitle, 2)

local HOW_TO_STEPS = {
	{
		Icon = "🎲",
		Color = Color3.fromRGB(66, 140, 255),
		Title = "SPIN",
		Body = "Each round rolls a random streamer. Cyan-glowing slots are that streamer's TOP 2 stats.",
	},
	{
		Icon = "📌",
		Color = Color3.fromRGB(46, 204, 96),
		Title = "LOCK",
		Body = if GameConfig.BATTLE_MODE == "ArenaAutoBattle"
			then "Put every streamer in ONE of 6 slots. The 🔥 Trending stat has 2x effect in battle!"
			else "Put every streamer in ONE of 6 slots. The 🔥 Trending slot is worth 2x points!",
	},
	{
		Icon = "⚡",
		Color = Color3.fromRGB(255, 206, 52),
		Title = if GameConfig.BATTLE_MODE == "ArenaAutoBattle" then "AUTO-BATTLE" else "SHOWDOWN",
		Body = if GameConfig.BATTLE_MODE == "ArenaAutoBattle"
			then "Your 6-stat fighter battles on its own. Last one standing wins Cash, Trophies and a win streak."
			else "Slots clash one by one. Most points wins Cash, Trophies and a win streak.",
	},
}
for i, stepInfo in ipairs(HOW_TO_STEPS) do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -40, 0, 72)
	row.Position = UDim2.new(0, 20, 0, 56 + (i - 1) * 80)
	row.BackgroundColor3 = Color3.fromRGB(24, 30, 48)
	row.ZIndex = 26
	row.Parent = howToModal
	corner(row, 12)

	local badge = Instance.new("TextLabel")
	badge.Size = UDim2.new(0, 56, 0, 56)
	badge.Position = UDim2.new(0, 8, 0.5, -28)
	badge.BackgroundColor3 = stepInfo.Color
	badge.Text = stepInfo.Icon
	badge.TextSize = 28
	badge.Font = Enum.Font.GothamBlack
	badge.ZIndex = 27
	badge.Parent = row
	corner(badge, 12)

	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, -80, 0, 22)
	t.Position = UDim2.new(0, 74, 0, 6)
	t.BackgroundTransparency = 1
	t.TextColor3 = stepInfo.Color
	t.Font = Enum.Font.GothamBlack
	t.TextSize = 17
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Text = string.format("%d. %s", i, stepInfo.Title)
	t.ZIndex = 27
	t.Parent = row

	local b = Instance.new("TextLabel")
	b.Size = UDim2.new(1, -84, 0, 40)
	b.Position = UDim2.new(0, 74, 0, 28)
	b.BackgroundTransparency = 1
	b.TextColor3 = Color3.fromRGB(205, 214, 238)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.TextWrapped = true
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.TextYAlignment = Enum.TextYAlignment.Top
	b.Text = stepInfo.Body
	b.ZIndex = 27
	b.Parent = row
end
local howClose = howToModal:FindFirstChild("CloseBtn") :: TextButton?
if howClose then
	howClose.Text = "LET'S GO!"
	howClose.BackgroundColor3 = Color3.fromRGB(46, 204, 96)
end

-- 6. Match Results (shown after every showdown)
local resultsModal = createModalFrame("ResultsModal", 440, 330, Color3.fromRGB(255, 206, 52))
local resultsTitle = Instance.new("TextLabel")
resultsTitle.Size = UDim2.new(1, -24, 0, 48)
resultsTitle.Position = UDim2.new(0, 12, 0, 16)
resultsTitle.BackgroundTransparency = 1
resultsTitle.TextColor3 = Color3.fromRGB(255, 206, 52)
resultsTitle.Font = Enum.Font.GothamBlack
resultsTitle.TextSize = 34
resultsTitle.ZIndex = 26
resultsTitle.Parent = resultsModal
applyTextOutline(resultsTitle, 2.6)

local resultsSub = Instance.new("TextLabel")
resultsSub.Size = UDim2.new(1, -24, 0, 22)
resultsSub.Position = UDim2.new(0, 12, 0, 64)
resultsSub.BackgroundTransparency = 1
resultsSub.TextColor3 = Color3.fromRGB(200, 210, 235)
resultsSub.Font = Enum.Font.GothamBold
resultsSub.TextSize = 15
resultsSub.ZIndex = 26
resultsSub.Parent = resultsModal

local function makeRewardRow(y: number, color: Color3): TextLabel
	local r = Instance.new("TextLabel")
	r.Size = UDim2.new(1, -60, 0, 42)
	r.Position = UDim2.new(0, 30, 0, y)
	r.BackgroundColor3 = Color3.fromRGB(24, 30, 48)
	r.TextColor3 = color
	r.Font = Enum.Font.GothamBlack
	r.TextSize = 19
	r.ZIndex = 26
	r.Parent = resultsModal
	corner(r, 10)
	return r
end
local cashRow = makeRewardRow(100, Color3.fromRGB(92, 240, 128))
local trophyRow = makeRewardRow(150, Color3.fromRGB(255, 206, 52))
local streakRow = makeRewardRow(200, Color3.fromRGB(255, 132, 72))
local resultsContinue = resultsModal:FindFirstChild("CloseBtn") :: TextButton?
if resultsContinue then
	resultsContinue.Text = "CONTINUE"
	resultsContinue.BackgroundColor3 = Color3.fromRGB(46, 204, 96)
end

local resultsState: any = nil
local pendingStreakPrompt: number? = nil
local lastPromptedBroken = 0
local shownOnboarding = false

local function openStreakPrompt()
	local broken = pendingStreakPrompt
	if not broken then
		return
	end
	pendingStreakPrompt = nil
	streakTitle.Text =
		string.format("💔 %d-WIN STREAK BROKEN!\nSave it now or win a Free Boss Bot Redemption match!", broken)
	freeBotRedeemBtn.Visible = not myProfile.RedemptionUsedThisRun
	local robuxCost = if broken >= 25 then 99 elseif broken >= 10 then 59 else 29
	paidRestoreBtn.Text = string.format("⚡ INSTANT RESTORE (%d R$)", robuxCost)
	modals:Open(streakModal)
end

local function beginResultsTracking(result: any)
	local myId = tostring(localPlayer.UserId)
	resultsState = nil
	for _, row in ipairs(result.Standings) do
		if row.SeatId == myId then
			resultsState = {
				Placement = row.Placement,
				Points = row.TotalPoints,
				Avg = row.AvgScore,
				Count = #result.Standings,
				IsArena = result.Mode == "ArenaAutoBattle",
				Pre = {
					Cash = myProfile.Cash or 0,
					Trophies = myProfile.Trophies or 0,
					Streak = myProfile.WinStreak or 0,
				},
			}
		end
	end
end

local function signed(n: number): string
	return (if n >= 0 then "+" else "") .. tostring(n)
end

local function refreshResultsRewards()
	if not resultsState then
		return
	end
	local pre = resultsState.Pre
	local dCash = (myProfile.Cash or 0) - pre.Cash
	local dTrophies = (myProfile.Trophies or 0) - pre.Trophies
	-- Payouts land a moment after the showdown ends; this refreshes again when ProfileUpdated arrives.
	cashRow.Text = if dCash ~= 0 then ("💵 " .. signed(dCash) .. " Cash") else "💵 Counting cash..."
	trophyRow.Text = "🏆 " .. signed(dTrophies) .. " Trophies"
	streakRow.Text = string.format("🔥 Win Streak: %d → %d", pre.Streak, myProfile.WinStreak or 0)
end

local function showResults()
	if not resultsState then
		setLobbyHudVisible(true)
		return
	end
	local placement = resultsState.Placement
	if placement == 1 then
		resultsTitle.Text = "🏆 VICTORY!"
		resultsTitle.TextColor3 = Color3.fromRGB(255, 206, 52)
		SFX.Victory:Play()
	elseif placement == 2 and resultsState.Count > 2 then
		resultsTitle.Text = "🥈 2ND PLACE"
		resultsTitle.TextColor3 = Color3.fromRGB(205, 215, 235)
	else
		resultsTitle.Text = "💀 DEFEAT"
		resultsTitle.TextColor3 = Color3.fromRGB(255, 82, 96)
	end
	local placeText = if resultsState.Count > 2
		then string.format("Place %d of %d  •  ", placement, resultsState.Count)
		else ""
	resultsSub.Text = if resultsState.IsArena
		then string.format("%s%d HP left  •  AVG STAT %.1f", placeText, resultsState.Points, resultsState.Avg)
		else string.format("%s%.1f pts  •  AVG %.1f", placeText, resultsState.Points, resultsState.Avg)
	refreshResultsRewards()
	modals:Open(resultsModal)

	local token = resultsState
	task.delay(10, function()
		if modals.Current == resultsModal and resultsState == token then
			modals:Close()
		end
	end)
end

modals:SetOnClose(resultsModal, function()
	resultsState = nil
	setLobbyHudVisible(true)
	if pendingStreakPrompt and modals.Current == nil then
		openStreakPrompt()
	end
end)

oddsBtn.Activated:Connect(function()
	SFX.Click:Play()
	refreshOddsModal()
	modals:Toggle(oddsModal)
end)
indexBtn.Activated:Connect(function()
	SFX.Click:Play()
	refreshIndexModal()
	modals:Toggle(indexModal)
end)
shopBtn.Activated:Connect(function()
	SFX.Click:Play()
	refreshShopModal()
	modals:Toggle(shopModal)
end)
helpBtn.Activated:Connect(function()
	SFX.Click:Play()
	modals:Toggle(howToModal)
end)

-- v4 lobby HUD + meta screens (Figma kit). Existing Shop / Index / Odds modals are reused.
local metaScreens = MetaScreens.new({
	Manager = modals,
	ScreenGui = screenGui,
	Toast = showToast,
	BuyOrEquip = function(cosmeticId: string)
		Remotes.GetEvent("BuyCosmetic"):FireServer({ CosmeticId = cosmeticId })
	end,
})
lobbyHud = LobbyHud.new(playerGui :: PlayerGui, {
	OnOpen = function(name: string)
		if name == "Shop" then
			refreshShopModal()
			modals:Open(shopModal)
		elseif name == "Index" then
			refreshIndexModal()
			modals:Open(indexModal)
		elseif name == "Luck" then
			refreshOddsModal()
			modals:Open(oddsModal)
		elseif name == "HowTo" then
			modals:Open(howToModal)
		elseif not metaScreens:Open(name) then
			showToast("Coming soon!")
		end
	end,
	OnPlay1v1 = function()
		Remotes.GetEvent("TableAction"):FireServer({ Action = "QuickJoin1v1" })
	end,
	OnPlay4P = function()
		Remotes.GetEvent("TableAction"):FireServer({ Action = "QuickJoin4P" })
	end,
})
lobbyHud:SetBadge("Free", 1)
lobbyHud:SetBadge("Quests", #GameConfig.DAILY_QUESTS)
setLobbyHudVisible(true)

--------------------------------------------------------------------------------
-- VIDEO-EXACT MATCH DRAFTING HUD (Modeled 1:1 on final_step_100.png!)
--------------------------------------------------------------------------------
local matchOverlay = Instance.new("Frame")
matchOverlay.Name = "MatchOverlay"
matchOverlay.Size = UDim2.new(0, 1020, 0, 560)
matchOverlay.Position = UDim2.new(0.5, 0, 0.5, 18)
matchOverlay.AnchorPoint = Vector2.new(0.5, 0.5)
matchOverlay.BackgroundTransparency = 1
matchOverlay.Visible = false
matchOverlay.Parent = screenGui

-- Broadcast Mode + Title + Trending + Countdown (Top Center)
local modeSubtitle = Instance.new("TextLabel")
modeSubtitle.Size = UDim2.new(0, 320, 0, 18)
modeSubtitle.Position = UDim2.new(0.5, -160, 0, 0)
modeSubtitle.BackgroundTransparency = 1
modeSubtitle.TextColor3 = Color3.fromRGB(220, 230, 255)
modeSubtitle.Font = Enum.Font.GothamBlack
modeSubtitle.TextSize = 12
modeSubtitle.Text = "DEFAULT 1V1 MODE"
modeSubtitle.Parent = matchOverlay
applyTextOutline(modeSubtitle, 1.6)

local gameTitleHeader = Instance.new("TextLabel")
gameTitleHeader.Size = UDim2.new(0, 520, 0, 34)
gameTitleHeader.Position = UDim2.new(0.5, -260, 0, 16)
gameTitleHeader.BackgroundTransparency = 1
gameTitleHeader.TextColor3 = Color3.new(1, 1, 1)
gameTitleHeader.Font = Enum.Font.GothamBlack
gameTitleHeader.TextSize = 28
gameTitleHeader.Text = "BUILD A STREAMER"
gameTitleHeader.Parent = matchOverlay
applyTextOutline(gameTitleHeader, 2.8)

local trendingPill = Instance.new("TextLabel")
trendingPill.Size = UDim2.new(0, 320, 0, 24)
trendingPill.Position = UDim2.new(0.5, -160, 0, 52)
trendingPill.BackgroundColor3 = Color3.fromRGB(255, 52, 82)
trendingPill.TextColor3 = Color3.new(1, 1, 1)
trendingPill.Font = Enum.Font.GothamBlack
trendingPill.TextSize = 13
trendingPill.Text = "🔥 TRENDING: POPULARITY (2x PTS!)"
trendingPill.Parent = matchOverlay
corner(trendingPill, 99)
stroke(trendingPill, Color3.new(1, 1, 1), 1.5)

local timerLabel = Instance.new("TextLabel")
timerLabel.Size = UDim2.new(0, 90, 0, 42)
timerLabel.Position = UDim2.new(0.5, -45, 0, 78)
timerLabel.BackgroundTransparency = 1
timerLabel.TextColor3 = Color3.new(1, 1, 1)
timerLabel.Font = Enum.Font.GothamBlack
timerLabel.TextSize = 36
timerLabel.Text = "15"
timerLabel.Parent = matchOverlay
local timerOutline = Instance.new("UIStroke")
timerOutline.Color = Color3.fromRGB(16, 18, 28)
timerOutline.Thickness = 3.2
timerOutline.Parent = timerLabel

-- Draining timer bar under the countdown (kept narrower than the gap between the two avatar heads)
local timerBar = UIKit.NewProgressBar(matchOverlay, UDim2.new(0, 170, 0, 8), UDim2.new(0.5, -85, 0, 120))
local phaseMaxTime: { [string]: number } = {}

-- TWIN SQUARE PORTRAIT CARDS + GOLDEN COMIC "VS" BADGE (Center Stage!)
type BigHeroCardWidget = {
	Root: Frame,
	Scale: UIScale,
	OuterGlow: UIStroke,
	AvatarHead: ImageLabel,
	PlayerNameTag: TextLabel,
	Portrait: PortraitPair,
	StreamerName: TextLabel,
	PlatformTag: TextLabel,
	RarityTag: TextLabel,
	NewBadge: TextLabel,
}

local function createBigSquareCard(xCenterOffset: number): BigHeroCardWidget
	local root = Instance.new("Frame")
	root.Size = UDim2.new(0, 206, 0, 206)
	root.Position = UDim2.new(0.5, xCenterOffset, 0, 258)
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.BackgroundColor3 = Color3.fromRGB(24, 28, 44)
	root.Parent = matchOverlay
	corner(root, 12)

	local cScale = Instance.new("UIScale")
	cScale.Parent = root

	local outerGlow = stroke(root, Color3.fromRGB(235, 240, 255), 4)

	-- Player / Opponent Avatar Headshot perched right on top of the card (just like final_step_100.png!)
	local headAvatar = Instance.new("ImageLabel")
	headAvatar.Size = UDim2.new(0, 52, 0, 52)
	headAvatar.Position = UDim2.new(0.5, -26, 0, -48)
	headAvatar.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
	headAvatar.BackgroundTransparency = 0.2
	headAvatar.Parent = root
	corner(headAvatar, 99)
	stroke(headAvatar, Color3.new(1, 1, 1), 2)

	local pName = Instance.new("TextLabel")
	pName.Size = UDim2.new(0, 160, 0, 16)
	pName.Position = UDim2.new(0.5, -80, 0, -64)
	pName.BackgroundTransparency = 1
	pName.TextColor3 = Color3.fromRGB(235, 240, 255)
	pName.Font = Enum.Font.GothamBold
	pName.TextSize = 11
	pName.Parent = root
	applyTextOutline(pName, 1.4)

	local port = createPortraitBox(root, UDim2.new(1, -10, 1, -10), UDim2.new(0, 5, 0, 5), 9)

	-- Dark bottom vignette inside card so white outlined comic text pops over real photos!
	local bottomShade = Instance.new("Frame")
	bottomShade.Size = UDim2.new(1, -10, 0, 74)
	bottomShade.Position = UDim2.new(0, 5, 1, -79)
	bottomShade.BackgroundColor3 = Color3.fromRGB(8, 10, 18)
	bottomShade.BackgroundTransparency = 0.22
	bottomShade.ZIndex = 4
	bottomShade.Parent = root
	corner(bottomShade, 9)

	local sName = Instance.new("TextLabel")
	sName.Size = UDim2.new(1, -12, 0, 28)
	sName.Position = UDim2.new(0, 6, 1, -74)
	sName.BackgroundTransparency = 1
	sName.TextColor3 = Color3.new(1, 1, 1)
	sName.Font = Enum.Font.GothamBlack
	sName.TextScaled = true
	sName.ZIndex = 5
	sName.Parent = root
	applyTextOutline(sName, 2.2)

	local platLbl = Instance.new("TextLabel")
	platLbl.Size = UDim2.new(1, -12, 0, 18)
	platLbl.Position = UDim2.new(0, 6, 1, -45)
	platLbl.BackgroundTransparency = 1
	platLbl.TextColor3 = Color3.fromRGB(205, 220, 255)
	platLbl.Font = Enum.Font.GothamBold
	platLbl.TextSize = 12
	platLbl.ZIndex = 5
	platLbl.Parent = root
	applyTextOutline(platLbl, 1.5)

	local rarLbl = Instance.new("TextLabel")
	rarLbl.Size = UDim2.new(1, -12, 0, 18)
	rarLbl.Position = UDim2.new(0, 6, 1, -26)
	rarLbl.BackgroundTransparency = 1
	rarLbl.TextColor3 = Color3.fromRGB(255, 214, 64)
	rarLbl.Font = Enum.Font.GothamBlack
	rarLbl.TextSize = 13
	rarLbl.ZIndex = 5
	rarLbl.Parent = root
	applyTextOutline(rarLbl, 1.6)

	-- Tilted Yellow "NEW!" Corner Badge (exact match to reference video!)
	local newBadge = Instance.new("TextLabel")
	newBadge.Size = UDim2.new(0, 68, 0, 24)
	newBadge.Position = UDim2.new(1, -52, 0, -8)
	newBadge.Rotation = 14
	newBadge.BackgroundColor3 = Color3.fromRGB(255, 218, 36)
	newBadge.TextColor3 = Color3.fromRGB(18, 18, 24)
	newBadge.Font = Enum.Font.GothamBlack
	newBadge.TextSize = 14
	newBadge.Text = "NEW!"
	newBadge.Visible = false
	newBadge.ZIndex = 7
	newBadge.Parent = root
	corner(newBadge, 6)
	stroke(newBadge, Color3.new(1, 1, 1), 2)

	return {
		Root = root,
		Scale = cScale,
		OuterGlow = outerGlow,
		AvatarHead = headAvatar,
		PlayerNameTag = pName,
		Portrait = port,
		StreamerName = sName,
		PlatformTag = platLbl,
		RarityTag = rarLbl,
		NewBadge = newBadge,
	}
end

local myCenterCard = createBigSquareCard(-126)
local oppCenterCard = createBigSquareCard(126)

-- Center Comic "VS" Lightning Badge
local vsBadge = Instance.new("TextLabel")
vsBadge.Size = UDim2.new(0, 64, 0, 64)
vsBadge.Position = UDim2.new(0.5, -32, 0, 226)
vsBadge.Rotation = -8
vsBadge.BackgroundColor3 = Color3.fromRGB(255, 208, 38)
vsBadge.TextColor3 = Color3.fromRGB(16, 18, 26)
vsBadge.Font = Enum.Font.GothamBlack
vsBadge.TextSize = 28
vsBadge.Text = "VS"
vsBadge.ZIndex = 8
vsBadge.Parent = matchOverlay
corner(vsBadge, 14)
stroke(vsBadge, Color3.fromRGB(16, 18, 26), 4)

-- 4-PLAYER RIVAL SWITCHER
-- 4P FFA used to show only the first rival. Tap a rival chip to view (and steal from) their board.
local focusedOppSeatId: string? = nil
local requestRerender: () -> () = function() end

local oppStrip = Instance.new("Frame")
oppStrip.Size = UDim2.new(0, 3 * 156 + 2 * 8, 0, 54)
oppStrip.Position = UDim2.new(0.5, -(3 * 156 + 2 * 8) / 2, 0, 432)
oppStrip.BackgroundTransparency = 1
oppStrip.Visible = false
oppStrip.Parent = matchOverlay

local stripLayout = Instance.new("UIListLayout")
stripLayout.FillDirection = Enum.FillDirection.Horizontal
stripLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
stripLayout.SortOrder = Enum.SortOrder.LayoutOrder
stripLayout.Padding = UDim.new(0, 8)
stripLayout.Parent = oppStrip

type OppChip = { Button: TextButton, Avatar: ImageLabel, NameLbl: TextLabel, Info: TextLabel, Stroke: UIStroke }
local oppChips: { OppChip } = {}
for i = 1, 3 do
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, 156, 1, 0)
	b.BackgroundColor3 = Color3.fromRGB(22, 27, 44)
	b.AutoButtonColor = false
	b.Text = ""
	b.LayoutOrder = i
	b.Visible = false
	b.Parent = oppStrip
	corner(b, 10)
	local st = stroke(b, Color3.fromRGB(70, 80, 110), 2)

	local av = Instance.new("ImageLabel")
	av.Size = UDim2.new(0, 40, 0, 40)
	av.Position = UDim2.new(0, 7, 0.5, -20)
	av.BackgroundColor3 = Color3.fromRGB(14, 18, 30)
	av.Parent = b
	corner(av, 99)

	local nm = Instance.new("TextLabel")
	nm.Size = UDim2.new(1, -60, 0, 20)
	nm.Position = UDim2.new(0, 54, 0, 7)
	nm.BackgroundTransparency = 1
	nm.TextColor3 = Color3.new(1, 1, 1)
	nm.Font = Enum.Font.GothamBlack
	nm.TextSize = 13
	nm.TextXAlignment = Enum.TextXAlignment.Left
	nm.TextTruncate = Enum.TextTruncate.AtEnd
	nm.Parent = b

	local info = Instance.new("TextLabel")
	info.Size = UDim2.new(1, -60, 0, 18)
	info.Position = UDim2.new(0, 54, 0, 27)
	info.BackgroundTransparency = 1
	info.TextColor3 = Color3.fromRGB(180, 192, 222)
	info.Font = Enum.Font.GothamBold
	info.TextSize = 11
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.Parent = b

	oppChips[i] = { Button = b, Avatar = av, NameLbl = nm, Info = info, Stroke = st }
	b.Activated:Connect(function()
		local sid = b:GetAttribute("SeatId")
		if type(sid) == "string" then
			SFX.Click:Play()
			focusedOppSeatId = sid
			requestRerender()
		end
	end)
end

local function refreshOpponentStrip(opponents: { any }, focused: any)
	local multi = #opponents > 1
	oppStrip.Visible = multi
	for i, chip in ipairs(oppChips) do
		local o = opponents[i]
		if o and multi then
			chip.Button.Visible = true
			chip.Button:SetAttribute("SeatId", o.SeatId)
			chip.NameLbl.Text = o.DisplayName
			local locked = 0
			for _ in pairs(o.Slots) do
				locked += 1
			end
			chip.Info.Text = string.format("%d/6 locked%s", locked, if o.StealShielded then "  •  🛡️" else "")
			local uid = tonumber(o.SeatId)
			chip.Avatar.Image = if uid
				then string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", uid)
				else ""
			local isFocus = focused ~= nil and focused.SeatId == o.SeatId
			chip.Stroke.Color = if isFocus then Color3.fromRGB(255, 208, 48) else Color3.fromRGB(70, 80, 110)
			chip.Stroke.Thickness = if isFocus then 3 else 2
		else
			chip.Button.Visible = false
		end
	end
end

-- "NEW STREAMER! INDEX N / 75" Discovery Banner (below cards)
local discoveryBanner = Instance.new("TextLabel")
discoveryBanner.Size = UDim2.new(0, 320, 0, 26)
discoveryBanner.Position = UDim2.new(0.5, -160, 0, 370)
discoveryBanner.BackgroundColor3 = Color3.fromRGB(255, 204, 38)
discoveryBanner.TextColor3 = Color3.fromRGB(18, 20, 28)
discoveryBanner.Font = Enum.Font.GothamBlack
discoveryBanner.TextSize = 13
discoveryBanner.Text = "✨ NEW STREAMER! INDEX 1 / 75"
discoveryBanner.Visible = false
discoveryBanner.Parent = matchOverlay
corner(discoveryBanner, 8)
stroke(discoveryBanner, Color3.new(1, 1, 1), 1.8)

local statusPrompt = Instance.new("TextLabel")
statusPrompt.Size = UDim2.new(0, 480, 0, 26)
statusPrompt.Position = UDim2.new(0.5, -240, 0, 402)
statusPrompt.BackgroundTransparency = 1
statusPrompt.TextColor3 = Color3.new(1, 1, 1)
statusPrompt.Font = Enum.Font.GothamBlack
statusPrompt.TextSize = 16
statusPrompt.Text = "CLICK A GLOWING SLOT TO LOCK IN!"
statusPrompt.Parent = matchOverlay
applyTextOutline(statusPrompt, 2)

-- Pulse animation for Mythic / Secret / Legendary auras
RunService.RenderStepped:Connect(function()
	if not matchOverlay.Visible then
		return
	end
	local t = os.clock()
	local pulse = 3.8 + math.sin(t * 6.5) * 1.4
	myCenterCard.OuterGlow.Thickness = pulse
	oppCenterCard.OuterGlow.Thickness = pulse
end)

local function styleBigCard(widget: BigHeroCardWidget, streamerId: string?, isNew: boolean)
	if not streamerId then
		setPortraitStreamer(widget.Portrait, nil)
		widget.StreamerName.Text = "..."
		widget.PlatformTag.Text = ""
		widget.RarityTag.Text = ""
		widget.OuterGlow.Color = Color3.fromRGB(90, 102, 135)
		widget.NewBadge.Visible = false
		return
	end
	local pub = StreamerPublicConfig.ROSTER[streamerId]
	if not pub then
		return
	end
	setPortraitStreamer(widget.Portrait, streamerId)
	widget.StreamerName.Text = pub.DisplayName
	widget.PlatformTag.Text = pub.Platform
	widget.RarityTag.Text = string.upper(pub.Rarity)
	local rCol = (GameConfig.RARITY_COLORS :: any)[pub.Rarity] or Color3.new(1, 1, 1)
	widget.RarityTag.TextColor3 = rCol
	widget.OuterGlow.Color = rCol
	widget.NewBadge.Visible = isNew
end

-- LEFT & RIGHT 6-SLOT BOARDS WITH SQUARE PORTRAIT BOXES (Exact Match to Video!)
type SlotRowWidget = {
	Button: TextButton,
	TitleLbl: TextLabel,
	SubLbl: TextLabel,
	SquareBox: PortraitPair,
	BoxStroke: UIStroke,
	PlusLbl: TextLabel,
	OverlayBadge: TextLabel,
}

local mySlotRows: { [string]: SlotRowWidget } = {}
local oppSlotRows: { [string]: SlotRowWidget } = {}

for idx, statKey in ipairs(GameConfig.STAT_ORDER) do
	local yPos = 122 + (idx - 1) * 48
	local meta = (GameConfig.STAT_META :: any)[statKey]

	-- LEFT (Player Slot: Label on left, Square Portrait Box on inner-right next to card!)
	local lBtn = Instance.new("TextButton")
	lBtn.Size = UDim2.new(0, 236, 0, 44)
	lBtn.Position = UDim2.new(0, 12, 0, yPos)
	lBtn.BackgroundTransparency = 1
	lBtn.Text = ""
	lBtn.Parent = matchOverlay

	local lTitle = Instance.new("TextLabel")
	lTitle.Size = UDim2.new(1, -54, 0, 22)
	lTitle.Position = UDim2.new(0, 0, 0, 3)
	lTitle.BackgroundTransparency = 1
	lTitle.TextColor3 = Color3.new(1, 1, 1)
	lTitle.Font = Enum.Font.GothamBlack
	lTitle.TextSize = 15
	lTitle.TextXAlignment = Enum.TextXAlignment.Right
	lTitle.Text = statKey .. " " .. meta.Icon
	lTitle.Parent = lBtn
	applyTextOutline(lTitle, 1.8)

	local lSub = Instance.new("TextLabel")
	lSub.Size = UDim2.new(1, -54, 0, 16)
	lSub.Position = UDim2.new(0, 0, 0, 24)
	lSub.BackgroundTransparency = 1
	lSub.TextColor3 = Color3.fromRGB(185, 198, 228)
	lSub.Font = Enum.Font.GothamBold
	lSub.TextSize = 11
	lSub.TextXAlignment = Enum.TextXAlignment.Right
	lSub.Text = "Please Select"
	lSub.Parent = lBtn
	applyTextOutline(lSub, 1.3)

	local lBox = createPortraitBox(lBtn, UDim2.new(0, 42, 0, 42), UDim2.new(1, -44, 0, 1), 7)
	local lStroke = stroke(lBox.Container, Color3.fromRGB(72, 84, 114), 2.2)

	local lPlus = Instance.new("TextLabel")
	lPlus.Size = UDim2.new(1, 0, 1, 0)
	lPlus.BackgroundTransparency = 1
	lPlus.TextColor3 = Color3.fromRGB(190, 204, 235)
	lPlus.Font = Enum.Font.GothamBlack
	lPlus.TextSize = 22
	lPlus.Text = "+"
	lPlus.ZIndex = 4
	lPlus.Parent = lBox.Container

	local lBadge = Instance.new("TextLabel")
	lBadge.Size = UDim2.new(1, 4, 0, 15)
	lBadge.Position = UDim2.new(0, -2, 1, -13)
	lBadge.BackgroundColor3 = Color3.fromRGB(36, 198, 255)
	lBadge.TextColor3 = Color3.fromRGB(12, 16, 26)
	lBadge.Font = Enum.Font.GothamBlack
	lBadge.TextSize = 9
	lBadge.Visible = false
	lBadge.ZIndex = 6
	lBadge.Parent = lBox.Container
	corner(lBadge, 4)

	mySlotRows[statKey] = {
		Button = lBtn,
		TitleLbl = lTitle,
		SubLbl = lSub,
		SquareBox = lBox,
		BoxStroke = lStroke,
		PlusLbl = lPlus,
		OverlayBadge = lBadge,
	}

	lBtn.Activated:Connect(function()
		if not currentDraftState then
			return
		end
		SFX.Click:Play()
		if currentDraftState.Phase == "LastChance" and not currentDraftState.MyExtraSpin then
			if not pendingShuffleSlot then
				pendingShuffleSlot = statKey
				showToast("🔀 Click second slot to swap with " .. statKey)
			else
				Remotes.GetEvent("TableAction"):FireServer({
					Action = "SwapSlots",
					SlotA = pendingShuffleSlot,
					SlotB = statKey,
				})
				pendingShuffleSlot = nil
			end
		else
			Remotes.GetEvent("TableAction"):FireServer({
				Action = "SelectSlot",
				StatKey = statKey,
			})
		end
	end)

	-- RIGHT (Opponent Slot: Square Portrait Box on inner-left with red "STEAL" overlay, Label on right!)
	local rBtn = Instance.new("TextButton")
	rBtn.Size = UDim2.new(0, 236, 0, 44)
	rBtn.Position = UDim2.new(1, -248, 0, yPos)
	rBtn.BackgroundTransparency = 1
	rBtn.Text = ""
	rBtn.Parent = matchOverlay

	local rBox = createPortraitBox(rBtn, UDim2.new(0, 42, 0, 42), UDim2.new(0, 2, 0, 1), 7)
	local rStroke = stroke(rBox.Container, Color3.fromRGB(88, 62, 82), 2)

	local rPlus = Instance.new("TextLabel")
	rPlus.Size = UDim2.new(1, 0, 1, 0)
	rPlus.BackgroundTransparency = 1
	rPlus.TextColor3 = Color3.fromRGB(130, 118, 145)
	rPlus.Font = Enum.Font.GothamBlack
	rPlus.TextSize = 16
	rPlus.Text = "?"
	rPlus.ZIndex = 4
	rPlus.Parent = rBox.Container

	-- Red "STEAL" tag overlaid directly on Opponent's portrait box (matches video!)
	local rStealBadge = Instance.new("TextLabel")
	rStealBadge.Size = UDim2.new(1, 6, 0, 16)
	rStealBadge.Position = UDim2.new(0, -3, 1, -13)
	rStealBadge.BackgroundColor3 = Color3.fromRGB(238, 42, 62)
	rStealBadge.TextColor3 = Color3.new(1, 1, 1)
	rStealBadge.Font = Enum.Font.GothamBlack
	rStealBadge.TextSize = 10
	rStealBadge.Text = "STEAL"
	rStealBadge.Visible = false
	rStealBadge.ZIndex = 6
	rStealBadge.Parent = rBox.Container
	corner(rStealBadge, 4)
	stroke(rStealBadge, Color3.new(1, 1, 1), 1.2)

	local rTitle = Instance.new("TextLabel")
	rTitle.Size = UDim2.new(1, -54, 0, 22)
	rTitle.Position = UDim2.new(0, 52, 0, 3)
	rTitle.BackgroundTransparency = 1
	rTitle.TextColor3 = Color3.new(1, 1, 1)
	rTitle.Font = Enum.Font.GothamBlack
	rTitle.TextSize = 15
	rTitle.TextXAlignment = Enum.TextXAlignment.Left
	rTitle.Text = meta.Icon .. " " .. statKey
	rTitle.Parent = rBtn
	applyTextOutline(rTitle, 1.8)

	local rSub = Instance.new("TextLabel")
	rSub.Size = UDim2.new(1, -54, 0, 16)
	rSub.Position = UDim2.new(0, 52, 0, 24)
	rSub.BackgroundTransparency = 1
	rSub.TextColor3 = Color3.fromRGB(195, 185, 215)
	rSub.Font = Enum.Font.GothamBold
	rSub.TextSize = 11
	rSub.TextXAlignment = Enum.TextXAlignment.Left
	rSub.Text = "Waiting..."
	rSub.Parent = rBtn
	applyTextOutline(rSub, 1.3)

	oppSlotRows[statKey] = {
		Button = rBtn,
		TitleLbl = rTitle,
		SubLbl = rSub,
		SquareBox = rBox,
		BoxStroke = rStroke,
		PlusLbl = rPlus,
		OverlayBadge = rStealBadge,
	}

	rBtn.Activated:Connect(function()
		local targetSeatId = rBtn:GetAttribute("TargetSeatId")
		if type(targetSeatId) == "string" and targetSeatId ~= "" then
			SFX.Steal:Play()
			Remotes.GetEvent("UsePowerup"):FireServer({
				Powerup = "Steal",
				TargetSeatId = targetSeatId,
				StatKey = statKey,
			})
		end
	end)
end

-- Contextual 3-Button Mobile Action Bar (Bottom Center)
local actionBar = Instance.new("Frame")
actionBar.Size = UDim2.new(0, 580, 0, 54)
actionBar.Position = UDim2.new(0.5, -290, 1, -58)
actionBar.BackgroundTransparency = 1
actionBar.Parent = matchOverlay

local btnLeft = Instance.new("TextButton")
btnLeft.Size = UDim2.new(0, 174, 0, 48)
btnLeft.Position = UDim2.new(0, 0, 0, 3)
btnLeft.BackgroundColor3 = Color3.fromRGB(238, 166, 34)
btnLeft.TextColor3 = Color3.new(1, 1, 1)
btnLeft.Font = Enum.Font.GothamBlack
btnLeft.TextSize = 15
btnLeft.Text = "🔍 HINTS ▾"
btnLeft.Parent = actionBar
corner(btnLeft, 10)
stroke(btnLeft, Color3.new(1, 1, 1), 1.8)
applyTextOutline(btnLeft, 1.6)

local btnCenter = Instance.new("TextButton")
btnCenter.Size = UDim2.new(0, 212, 0, 54)
btnCenter.Position = UDim2.new(0, 184, 0, 0)
btnCenter.BackgroundColor3 = Color3.fromRGB(36, 208, 88)
btnCenter.TextColor3 = Color3.new(1, 1, 1)
btnCenter.Font = Enum.Font.GothamBlack
btnCenter.TextSize = 17
btnCenter.Text = "🎲 REROLL"
btnCenter.Parent = actionBar
corner(btnCenter, 12)
stroke(btnCenter, Color3.new(1, 1, 1), 2.2)
applyTextOutline(btnCenter, 1.8)

local btnRight = Instance.new("TextButton")
btnRight.Size = UDim2.new(0, 174, 0, 48)
btnRight.Position = UDim2.new(0, 406, 0, 3)
btnRight.BackgroundColor3 = Color3.fromRGB(235, 48, 68)
btnRight.TextColor3 = Color3.new(1, 1, 1)
btnRight.Font = Enum.Font.GothamBlack
btnRight.TextSize = 15
btnRight.Text = "🧲 STEAL"
btnRight.Parent = actionBar
corner(btnRight, 10)
stroke(btnRight, Color3.new(1, 1, 1), 1.8)
applyTextOutline(btnRight, 1.6)

local hintsPopover = Instance.new("Frame")
hintsPopover.Size = UDim2.new(0, 195, 0, 94)
hintsPopover.Position = UDim2.new(0.5, -290, 1, -160)
hintsPopover.BackgroundColor3 = Color3.fromRGB(20, 24, 40)
hintsPopover.Visible = false
hintsPopover.ZIndex = 15
hintsPopover.Parent = matchOverlay
corner(hintsPopover, 10)
stroke(hintsPopover, Color3.fromRGB(238, 166, 34), 1.8)

local seeBestSubBtn = Instance.new("TextButton")
seeBestSubBtn.Size = UDim2.new(1, -16, 0, 36)
seeBestSubBtn.Position = UDim2.new(0, 8, 0, 8)
seeBestSubBtn.BackgroundColor3 = Color3.fromRGB(215, 148, 28)
seeBestSubBtn.TextColor3 = Color3.new(1, 1, 1)
seeBestSubBtn.Font = Enum.Font.GothamBlack
seeBestSubBtn.TextSize = 13
seeBestSubBtn.Text = "👑 SEE #1 BEST (15 R$)"
seeBestSubBtn.ZIndex = 16
seeBestSubBtn.Parent = hintsPopover
corner(seeBestSubBtn, 8)

local revealAllSubBtn = Instance.new("TextButton")
revealAllSubBtn.Size = UDim2.new(1, -16, 0, 36)
revealAllSubBtn.Position = UDim2.new(0, 8, 0, 48)
revealAllSubBtn.BackgroundColor3 = Color3.fromRGB(142, 68, 235)
revealAllSubBtn.TextColor3 = Color3.new(1, 1, 1)
revealAllSubBtn.Font = Enum.Font.GothamBlack
revealAllSubBtn.TextSize = 13
revealAllSubBtn.Text = "👁️ REVEAL ALL (39 R$)"
revealAllSubBtn.ZIndex = 16
revealAllSubBtn.Parent = hintsPopover
corner(revealAllSubBtn, 8)

seeBestSubBtn.Activated:Connect(function()
	hintsPopover.Visible = false
	Remotes.GetEvent("UsePowerup"):FireServer({ Powerup = "SeeBest" })
end)
revealAllSubBtn.Activated:Connect(function()
	hintsPopover.Visible = false
	Remotes.GetEvent("UsePowerup"):FireServer({ Powerup = "RevealAll" })
end)

-- v4 draft action bar (UI/DraftActionBar): 5 buttons on desktop, 3 contextual on touch.
-- The old 3-button bar stays in the tree (hidden) because its handlers are still connected.
actionBar.Visible = false
local function firePowerup(key: string)
	Remotes.GetEvent("UsePowerup"):FireServer({ Powerup = key })
end
local draftBar = DraftActionBar.new(playerGui :: PlayerGui, {
	OnRevealAll = function()
		firePowerup("RevealAll")
	end,
	OnSeeBest = function()
		firePowerup("SeeBest")
	end,
	OnHints = function()
		hintsPopoverOpen = not hintsPopoverOpen
		hintsPopover.Visible = hintsPopoverOpen
	end,
	OnReroll = function()
		firePowerup("Reroll")
	end,
	OnSteal = function()
		showToast("👉 Tap a red STEAL portrait on your rival's board!")
	end,
	OnShuffle = function()
		firePowerup("Shuffle")
	end,
	OnExtraSpin = function()
		firePowerup("ExtraSpin")
	end,
	OnReady = function()
		Remotes.GetEvent("TableAction"):FireServer({ Action = "ReadyShowdown" })
	end,
	OnPlayAI = function()
		Remotes.GetEvent("TableAction"):FireServer({ Action = "PlayAINow" })
	end,
})
local function draftBarContext(hasStealTarget: boolean): DraftActionBar.Context
	local free = myProfile.FreeTokens or {}
	local paid = myProfile.PaidCredits or {}
	return {
		Restricted = myProfile.ArePaidRandomItemsRestricted == true,
		Rerolls = (free.Reroll or 0) + (paid.Reroll or 0),
		Steals = (free.Steal or 0) + (paid.Steal or 0),
		SeeBest = paid.SeeBest or 0,
		RevealAll = paid.RevealAll or 0,
		Shuffle = paid.Shuffle or 0,
		ExtraSpin = paid.ExtraSpin or 0,
		HasStealTarget = hasStealTarget,
	}
end

-- Live Showdown Scoreboard Overlay (Positioned cleanly along bottom while 3D Stage Cameos clash above!)
local showdownHudBanner = Instance.new("Frame")
showdownHudBanner.Size = UDim2.new(0, 680, 0, 142)
showdownHudBanner.Position = UDim2.new(0.5, -340, 1, -160)
showdownHudBanner.BackgroundColor3 = Color3.fromRGB(14, 18, 30)
showdownHudBanner.BackgroundTransparency = 0.12
showdownHudBanner.Visible = false
showdownHudBanner.ZIndex = 20
showdownHudBanner.Parent = screenGui
corner(showdownHudBanner, 14)
stroke(showdownHudBanner, Color3.fromRGB(255, 204, 48), 2.5)

local showdownBannerTitle = Instance.new("TextLabel")
showdownBannerTitle.Size = UDim2.new(1, -24, 0, 36)
showdownBannerTitle.Position = UDim2.new(0, 12, 0, 8)
showdownBannerTitle.BackgroundTransparency = 1
showdownBannerTitle.TextColor3 = Color3.fromRGB(255, 218, 68)
showdownBannerTitle.Font = Enum.Font.GothamBlack
showdownBannerTitle.TextSize = 21
showdownBannerTitle.ZIndex = 21
showdownBannerTitle.Parent = showdownHudBanner
applyTextOutline(showdownBannerTitle, 2)

local showdownBannerDetails = Instance.new("TextLabel")
showdownBannerDetails.Size = UDim2.new(1, -24, 0, 88)
showdownBannerDetails.Position = UDim2.new(0, 12, 0, 44)
showdownBannerDetails.BackgroundTransparency = 1
showdownBannerDetails.TextColor3 = Color3.new(1, 1, 1)
showdownBannerDetails.Font = Enum.Font.GothamBold
showdownBannerDetails.TextSize = 15
showdownBannerDetails.TextWrapped = true
showdownBannerDetails.ZIndex = 21
showdownBannerDetails.Parent = showdownHudBanner

-- Caught in 4K Overlay
local clippedOverlay = Instance.new("TextLabel")
clippedOverlay.Size = UDim2.new(0, 520, 0, 120)
clippedOverlay.Position = UDim2.new(0.5, -260, 0.25, 0)
clippedOverlay.BackgroundColor3 = Color3.fromRGB(255, 48, 92)
clippedOverlay.TextColor3 = Color3.new(1, 1, 1)
clippedOverlay.Font = Enum.Font.GothamBlack
clippedOverlay.TextSize = 28
clippedOverlay.Visible = false
clippedOverlay.ZIndex = 40
clippedOverlay.Parent = screenGui
corner(clippedOverlay, 16)
stroke(clippedOverlay, Color3.new(1, 1, 1), 4)

-- Spawns Dressed 3D Streamer Rig on Center Stage & triggers procedural R15/Beam/Sparkle Gag!
local function spawnTagInCameoRig(streamerId: string, category: GameConfig.StatKey, isWinner: boolean)
	local rigsFolder = ReplicatedStorage:FindFirstChild("StreamerRigs")
	local stageAnchors = Workspace:FindFirstChild("StageRigAnchors")
	if not rigsFolder or not stageAnchors then
		return
	end
	local template = rigsFolder:FindFirstChild(streamerId)
	local anchor = stageAnchors:FindFirstChild(if isWinner then "WinnerAnchor" else "LoserAnchor") :: BasePart?
	if not template or not anchor or not template:IsA("Model") then
		return
	end

	local clone = template:Clone()
	clone:PivotTo(anchor.CFrame)
	clone.Parent = Workspace

	RigAndGagGenerator.PlayCameoGag(clone, category, isWinner)

	task.delay(GameConfig.TIMING.ClashCategorySeconds - 0.08, function()
		if clone.Parent then
			clone:Destroy()
		end
	end)
end

-- Decelerating Slot-Machine Portrait Reel Animation (matches "ROLLING..." transition in video!)
local function playSlotMachineReel(finalMyId: string?, finalOppId: string?, isNew: boolean)
	if not finalMyId then
		return
	end
	isRollingAnimPlaying = true
	discoveryBanner.Visible = false
	statusPrompt.Text = "🎲 ROLLING STREAMERS..."

	local delays = { 0.05, 0.06, 0.07, 0.08, 0.10, 0.12 }
	for stepIdx, waitTime in ipairs(delays) do
		if not matchOverlay.Visible then
			break
		end
		SFX.Tick:Play()
		local randA = ALL_STREAMER_IDS[((stepIdx * 13 + math.random(1, 75)) % #ALL_STREAMER_IDS) + 1]
		local randB = ALL_STREAMER_IDS[((stepIdx * 29 + math.random(1, 75)) % #ALL_STREAMER_IDS) + 1]
		styleBigCard(myCenterCard, randA, false)
		if finalOppId then
			styleBigCard(oppCenterCard, randB, false)
		end
		task.wait(waitTime)
	end

	SFX.LockPop:Play()
	styleBigCard(myCenterCard, finalMyId, isNew)
	styleBigCard(oppCenterCard, finalOppId, false)

	-- Punchy Back.Out Scale Pop on Card Reveal!
	myCenterCard.Scale.Scale = 0.84
	oppCenterCard.Scale.Scale = 0.84
	TweenService
		:Create(
			myCenterCard.Scale,
			TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1.0 }
		)
		:Play()
	TweenService
		:Create(
			oppCenterCard.Scale,
			TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1.0 }
		)
		:Play()

	if isNew then
		discoveryBanner.Text = string.format("✨ NEW STREAMER! INDEX %d / 75", myProfile.DiscoveredCount or 1)
		discoveryBanner.Visible = true
	end

	local pub = StreamerPublicConfig.ROSTER[finalMyId]
	statusPrompt.Text = if pub
		then ("YOU ROLLED " .. string.upper(pub.DisplayName) .. " — CLICK A SLOT!")
		else "CLICK A SLOT!"
	isRollingAnimPlaying = false
end

--------------------------------------------------------------------------------
-- v5 skin pass for the draft screen (reference look): bigger chunky text, textured Trending banner,
-- big yellow/white VS, rarity glow behind the cards, beveled "+" slots. Runs once after the widgets exist.
--------------------------------------------------------------------------------
do
	local T = UIKit.Tokens
	-- A TextLabel's children draw over its text, so banner bevels live in a sibling frame behind the label.
	local function bevelBehind(label: TextLabel, top: Color3, bottom: Color3)
		local holder = Instance.new("Frame")
		holder.Name = label.Name .. "_Bevel"
		holder.BackgroundTransparency = 1
		holder.AnchorPoint = label.AnchorPoint
		holder.Size = label.Size
		holder.Position = label.Position
		holder.Rotation = label.Rotation
		holder.Visible = label.Visible
		holder.ZIndex = math.max(1, label.ZIndex - 1)
		holder.Parent = label.Parent
		label.ZIndex = holder.ZIndex + 3
		UIKit.Bevel(holder, "Button", top, bottom, holder.ZIndex, { Shadow = false })
		label:GetPropertyChangedSignal("Visible"):Connect(function()
			holder.Visible = label.Visible
		end)
		label:GetPropertyChangedSignal("Position"):Connect(function()
			holder.Position = label.Position
		end)
		label:GetPropertyChangedSignal("Size"):Connect(function()
			holder.Size = label.Size
		end)
	end

	local overlayScale = Instance.new("UIScale")
	overlayScale.Scale = 1.1
	overlayScale.Parent = matchOverlay

	gameTitleHeader.TextSize = 40
	gameTitleHeader.Size = UDim2.new(0, 620, 0, 44)
	gameTitleHeader.Position = UDim2.new(0.5, -310, 0, 12)
	modeSubtitle.TextSize = 15
	timerLabel.TextSize = 60
	timerLabel.Size = UDim2.new(0, 120, 0, 60)
	timerLabel.Position = UDim2.new(0.5, -60, 0, 82)
	timerLabel.Font = T.Font.Display
	timerOutline.Thickness = 4.5
	statusPrompt.TextSize = 22

	-- Trending pill -> textured red/orange banner.
	trendingPill.BackgroundTransparency = 1
	trendingPill.Size = UDim2.new(0, 360, 0, 30)
	trendingPill.Position = UDim2.new(0.5, -180, 0, 54)
	local tpStroke = trendingPill:FindFirstChildOfClass("UIStroke")
	if tpStroke then
		tpStroke.Enabled = false
	end
	bevelBehind(trendingPill, Color3.fromRGB(255, 120, 80), Color3.fromRGB(226, 38, 72))
	local tpText = Instance.new("UIStroke")
	tpText.Color = T.Color.Outline
	tpText.Thickness = 2.5
	tpText.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	tpText.Parent = trendingPill
	trendingPill.TextSize = 16

	-- Discovery banner -> textured gold.
	discoveryBanner.BackgroundTransparency = 1
	local dbStroke = discoveryBanner:FindFirstChildOfClass("UIStroke")
	if dbStroke then
		dbStroke.Enabled = false
	end
	bevelBehind(discoveryBanner, Color3.fromRGB(255, 236, 120), Color3.fromRGB(255, 176, 30))

	-- VS: big chunky yellow-to-white letters with a heavy ink outline (no box).
	vsBadge.BackgroundTransparency = 1
	local vsBox = vsBadge:FindFirstChildOfClass("UIStroke")
	if vsBox then
		vsBox.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		vsBox.Thickness = 5
	end
	vsBadge.Font = T.Font.Display
	vsBadge.TextSize = 76
	vsBadge.Size = UDim2.new(0, 120, 0, 90)
	vsBadge.Position = UDim2.new(0.5, -60, 0, 214)
	vsBadge.TextColor3 = Color3.new(1, 1, 1)
	local vsGrad = Instance.new("UIGradient")
	vsGrad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 200, 30))
	vsGrad.Rotation = 90
	vsGrad.Parent = vsBadge

	-- Rarity glow behind each big card (recoloured in styleBigCard via OuterGlow color).
	for _, card in ipairs({ myCenterCard, oppCenterCard }) do
		local glow = Instance.new("ImageLabel")
		glow.Name = "RarityGlow"
		glow.BackgroundTransparency = 1
		glow.Image = T.Texture.Glow
		glow.ImageTransparency = 0.35
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Size = UDim2.new(1.7, 0, 1.7, 0)
		glow.Position = UDim2.fromScale(0.5, 0.5)
		glow.ZIndex = 0
		glow.Parent = matchOverlay
		card.Root:GetPropertyChangedSignal("Position"):Connect(function()
			glow.Position = card.Root.Position
		end)
		glow.Size = UDim2.fromOffset(card.Root.Size.X.Offset * 1.75, card.Root.Size.Y.Offset * 1.75)
		glow.Position = card.Root.Position
		card.OuterGlow:GetPropertyChangedSignal("Color"):Connect(function()
			glow.ImageColor3 = card.OuterGlow.Color
		end)
		card.Root.BackgroundColor3 = Color3.fromRGB(30, 26, 48)
	end

	-- Beveled grey "+" slots (and stat title sizes).
	for _, rows in ipairs({ mySlotRows, oppSlotRows }) do
		for _, row in pairs(rows) do
			local c = row.SquareBox.Container
			c.BackgroundTransparency = 1
			local g = c:FindFirstChildOfClass("UIGradient")
			if g then
				g.Enabled = false
			end
			local slotBevel =
				UIKit.Bevel(c, "Button", Color3.fromRGB(176, 174, 196), Color3.fromRGB(104, 100, 128), 1, {
					Shadow = false,
					Stripes = false,
					Corner = 8,
				})
			slotBevel.Base.ZIndex = 1
			row.SquareBox.FallbackBust.ZIndex = 2
			row.SquareBox.RealPhoto.ZIndex = 3
			row.BoxStroke.Thickness = 0
			row.PlusLbl.TextColor3 = Color3.new(1, 1, 1)
			row.PlusLbl.TextSize = 28
			local ps = Instance.new("UIStroke")
			ps.Color = T.Color.Outline
			ps.Thickness = 2.5
			ps.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			ps.Parent = row.PlusLbl
			row.TitleLbl.TextSize = 20
			row.SubLbl.TextSize = 13
		end
	end

	UIKit.Reskin(matchOverlay)
end

local function renderDraftHud(state: any)
	currentDraftState = state
	if state.Phase == "Idle" or state.Phase == "Showdown" then
		matchOverlay.Visible = false
		draftBar:Hide()
		if state.Phase == "Idle" then
			matchBlur.Size = 0
			setLobbyHudVisible(true)
		end
		return
	end

	matchOverlay.Visible = true
	matchBlur.Size = 15
	setLobbyHudVisible(false)
	if modals.Current and modals.Current ~= resultsModal then
		modals:Close()
	end
	modeSubtitle.Text = if state.MaxSeats == 4 then "4-PLAYER FFA MODE" else "DEFAULT 1V1 MODE"
	trendingPill.Text = "🔥 TRENDING: "
		.. string.upper(state.TrendingCategory)
		.. (if GameConfig.BATTLE_MODE == "ArenaAutoBattle" then " (2x EFFECT!)" else " (2x PTS!)")
	timerLabel.Text = tostring(state.TimeRemaining)
	timerLabel.TextColor3 = if state.TimeRemaining <= 5 then Color3.fromRGB(255, 68, 68) else Color3.new(1, 1, 1)

	local phaseKey = tostring(state.TableId) .. "_" .. tostring(state.Phase) .. "_" .. tostring(state.Round)
	local maxT: number = phaseMaxTime[phaseKey] or 0
	if maxT == 0 or state.TimeRemaining > maxT then
		maxT = math.max(state.TimeRemaining, 1)
		phaseMaxTime[phaseKey] = maxT
	end
	timerBar:Set(state.TimeRemaining / maxT)

	if state.Phase == "Queueing" then
		statusPrompt.Text = "WAITING FOR PLAYERS... (AI BOT IN " .. tostring(state.TimeRemaining) .. "s)"
		styleBigCard(myCenterCard, nil, false)
		styleBigCard(oppCenterCard, nil, false)
		myCenterCard.StreamerName.Text = "READY"
		oppCenterCard.StreamerName.Text = "JOINING..."
		btnLeft.Visible = false
		btnRight.Visible = false
		btnCenter.Visible = true
		btnCenter.Text = "🤖 PLAY AI NOW"
		draftBar:Render("Queueing", draftBarContext(false))
		return
	end

	local mySeat: any = nil
	local opponents: { any } = {}
	for _, s in ipairs(state.Seats) do
		if s.SeatId == tostring(localPlayer.UserId) then
			mySeat = s
		else
			table.insert(opponents, s)
		end
	end
	if not mySeat then
		return
	end

	local primaryOpp: any = opponents[1]
	for _, o in ipairs(opponents) do
		if o.SeatId == focusedOppSeatId then
			primaryOpp = o
		end
	end
	refreshOpponentStrip(opponents, primaryOpp)

	-- Avatar Headshots above Twin Cards
	myCenterCard.PlayerNameTag.Text = mySeat.DisplayName
	myCenterCard.AvatarHead.Image =
		string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", localPlayer.UserId)

	if primaryOpp then
		oppCenterCard.PlayerNameTag.Text = primaryOpp.DisplayName
		local oppUid = tonumber(primaryOpp.SeatId) or 140258990 -- KreekCraft avatar for AI bot portrait
		oppCenterCard.AvatarHead.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", oppUid)
	end

	currentDraftState.MyExtraSpin = (mySeat.ExtraSpinCardId ~= nil)
	local activeCardId = mySeat.ExtraSpinCardId or mySeat.CurrentCardId
	local oppCardId = primaryOpp and primaryOpp.CurrentCardId or nil

	local rollKey = tostring(state.TableId) .. "_" .. tostring(state.Round) .. "_" .. tostring(activeCardId)
	if activeCardId and rollKey ~= lastRolledRoundKey then
		lastRolledRoundKey = rollKey
		bestCategoryHint = nil
		revealedStatsForCurrent = nil
		task.spawn(playSlotMachineReel, activeCardId, oppCardId, mySeat.IsCurrentCardNew == true)
	elseif not isRollingAnimPlaying then
		styleBigCard(myCenterCard, activeCardId, mySeat.IsCurrentCardNew == true)
		styleBigCard(oppCenterCard, oppCardId, false)
		if state.Phase == "LastChance" then
			statusPrompt.Text = "⚡ LAST CHANCE! SHUFFLE SLOTS OR ROLL +1 EXTRA SPIN!"
		elseif mySeat.SelectedSlotThisRound then
			statusPrompt.Text = "CLICK ANOTHER OPEN SLOT TO SWAP..."
		end
	end

	-- Update Left 6-Slot Board (Square Portrait Thumbnails + Cyan Top-2 Tells!)
	local topTwoSet = {}
	if mySeat.CurrentTopTwo then
		for _, k in ipairs(mySeat.CurrentTopTwo) do
			topTwoSet[k] = true
		end
	end

	for _, statKey in ipairs(GameConfig.STAT_ORDER) do
		local row = mySlotRows[statKey]
		local meta = (GameConfig.STAT_META :: any)[statKey]
		local lockedId = mySeat.Slots[statKey]
		local isSelectedNow = (mySeat.SelectedSlotThisRound == statKey)
		local displayId = lockedId or (if isSelectedNow then activeCardId else nil)
		local trendTag = if statKey == state.TrendingCategory then " 🔥2x " else " "

		row.TitleLbl.Text = statKey .. trendTag .. meta.Icon

		if displayId then
			local pub = StreamerPublicConfig.ROSTER[displayId]
			setPortraitStreamer(row.SquareBox, displayId)
			row.PlusLbl.Visible = false
			row.SubLbl.Text = if lockedId
				then ("LOCKED: " .. (if pub then pub.DisplayName else ""))
				else "CLICK TO SWAP"
			row.BoxStroke.Color = if isSelectedNow
				then Color3.fromRGB(255, 224, 48) -- Yellow swap border just like video!
				else ((pub and (GameConfig.RARITY_COLORS :: any)[pub.Rarity]) or Color3.fromRGB(80, 200, 110))
			row.BoxStroke.Thickness = 2.6
			row.OverlayBadge.Visible = false
		else
			setPortraitStreamer(row.SquareBox, nil)
			row.PlusLbl.Visible = true
			row.SubLbl.Text = "Please Select"

			if revealedStatsForCurrent and revealedStatsForCurrent[statKey] then
				row.OverlayBadge.Visible = true
				row.OverlayBadge.BackgroundColor3 = Color3.fromRGB(162, 82, 255)
				row.OverlayBadge.TextColor3 = Color3.new(1, 1, 1)
				row.OverlayBadge.Text = tostring(revealedStatsForCurrent[statKey])
				row.BoxStroke.Color = Color3.fromRGB(162, 82, 255)
				row.BoxStroke.Thickness = 2.6
			elseif bestCategoryHint == statKey then
				row.OverlayBadge.Visible = true
				row.OverlayBadge.BackgroundColor3 = Color3.fromRGB(255, 212, 42)
				row.OverlayBadge.TextColor3 = Color3.fromRGB(16, 18, 26)
				row.OverlayBadge.Text = "👑 #1"
				row.BoxStroke.Color = Color3.fromRGB(255, 212, 42)
				row.BoxStroke.Thickness = 3.2
			elseif topTwoSet[statKey] then
				row.OverlayBadge.Visible = true
				row.OverlayBadge.BackgroundColor3 = Color3.fromRGB(56, 224, 255)
				row.OverlayBadge.TextColor3 = Color3.fromRGB(12, 16, 26)
				row.OverlayBadge.Text = "TOP 2"
				row.BoxStroke.Color = Color3.fromRGB(56, 224, 255)
				row.BoxStroke.Thickness = 3.0
			else
				row.OverlayBadge.Visible = false
				row.BoxStroke.Color = Color3.fromRGB(62, 72, 98)
				row.BoxStroke.Thickness = 1.8
			end
		end
	end

	-- Update Right Opponent 6-Slot Board + Overlaid Red "STEAL" Badges!
	local hasValidStealTarget = false
	for _, statKey in ipairs(GameConfig.STAT_ORDER) do
		local row = oppSlotRows[statKey]
		local oppLockedId = primaryOpp and primaryOpp.Slots[statKey] or nil
		if oppLockedId then
			local pub = StreamerPublicConfig.ROSTER[oppLockedId]
			setPortraitStreamer(row.SquareBox, oppLockedId)
			row.PlusLbl.Visible = false
			row.SubLbl.Text = if pub then pub.DisplayName else oppLockedId
			row.BoxStroke.Color = (pub and (GameConfig.RARITY_COLORS :: any)[pub.Rarity])
				or Color3.fromRGB(220, 80, 100)
			row.OverlayBadge.Visible = true

			if primaryOpp.StealShielded then
				row.OverlayBadge.Text = "SHIELD"
				row.OverlayBadge.BackgroundColor3 = Color3.fromRGB(228, 168, 34)
				row.Button:SetAttribute("TargetSeatId", "")
			else
				row.OverlayBadge.Text = "STEAL"
				row.OverlayBadge.BackgroundColor3 = Color3.fromRGB(238, 42, 62)
				row.Button:SetAttribute("TargetSeatId", primaryOpp.SeatId)
				hasValidStealTarget = true
			end
		else
			setPortraitStreamer(row.SquareBox, nil)
			row.PlusLbl.Visible = true
			row.SubLbl.Text = "Waiting..."
			row.BoxStroke.Color = Color3.fromRGB(78, 56, 78)
			row.OverlayBadge.Visible = false
			row.Button:SetAttribute("TargetSeatId", "")
		end
	end

	-- Contextual 3-Button Mobile Bar (respects ArePaidRandomItemsRestricted)
	local restricted = myProfile.ArePaidRandomItemsRestricted == true
	local freeRerolls = (myProfile.FreeTokens and myProfile.FreeTokens.Reroll) or 0
	local creditRerolls = (myProfile.PaidCredits and myProfile.PaidCredits.Reroll) or 0
	local freeSteals = (myProfile.FreeTokens and myProfile.FreeTokens.Steal) or 0
	local creditSteals = (myProfile.PaidCredits and myProfile.PaidCredits.Steal) or 0

	if state.Phase == "Drafting" then
		btnLeft.Visible = true
		btnLeft.Text = "🔍 HINTS ▾"

		if freeRerolls + creditRerolls > 0 then
			btnCenter.Visible = true
			btnCenter.Text = string.format("🎲 REROLL (FREE x%d)", freeRerolls + creditRerolls)
		elseif not restricted then
			btnCenter.Visible = true
			btnCenter.Text = "🎲 REROLL (29 R$)"
		else
			btnCenter.Visible = false
		end

		btnRight.Visible = hasValidStealTarget
		btnRight.Text = if (freeSteals + creditSteals > 0)
			then string.format("🧲 STEAL (FREE x%d)", freeSteals + creditSteals)
			else "🧲 STEAL (49 R$)"
	elseif state.Phase == "LastChance" then
		hintsPopover.Visible = false
		btnLeft.Visible = true
		btnLeft.Text = "🔀 SHUFFLE (29 R$)"
		btnCenter.Visible = not restricted
		btnCenter.Text = "➕ +1 SPIN (49 R$)"
		btnRight.Visible = true
		btnRight.Text = "▶ SHOWDOWN!"
	end
	draftBar:Render(state.Phase, draftBarContext(hasValidStealTarget))
end

requestRerender = function()
	if currentDraftState then
		renderDraftHud(currentDraftState)
	end
end

quick1v1Btn.Activated:Connect(function()
	SFX.Click:Play()
	Remotes.GetEvent("TableAction"):FireServer({ Action = "QuickJoin1v1" })
end)
quick4PBtn.Activated:Connect(function()
	SFX.Click:Play()
	Remotes.GetEvent("TableAction"):FireServer({ Action = "QuickJoin4P" })
end)

btnLeft.Activated:Connect(function()
	if not currentDraftState then
		return
	end
	SFX.Click:Play()
	if currentDraftState.Phase == "Drafting" then
		hintsPopoverOpen = not hintsPopoverOpen
		hintsPopover.Visible = hintsPopoverOpen
	elseif currentDraftState.Phase == "LastChance" then
		Remotes.GetEvent("UsePowerup"):FireServer({ Powerup = "Shuffle" })
	end
end)

btnCenter.Activated:Connect(function()
	if not currentDraftState then
		return
	end
	SFX.Click:Play()
	if currentDraftState.Phase == "Queueing" then
		Remotes.GetEvent("TableAction"):FireServer({ Action = "PlayAINow" })
	elseif currentDraftState.Phase == "Drafting" then
		Remotes.GetEvent("UsePowerup"):FireServer({ Powerup = "Reroll" })
	elseif currentDraftState.Phase == "LastChance" then
		Remotes.GetEvent("UsePowerup"):FireServer({ Powerup = "ExtraSpin" })
	end
end)

btnRight.Activated:Connect(function()
	if not currentDraftState then
		return
	end
	SFX.Click:Play()
	if currentDraftState.Phase == "LastChance" then
		Remotes.GetEvent("TableAction"):FireServer({ Action = "ReadyShowdown" })
	elseif currentDraftState.Phase == "Drafting" then
		showToast("👉 Click any red STEAL portrait on the opponent's right board!")
	end
end)

-- Remote Listeners
Remotes.GetEvent("ProfileUpdated").OnClientEvent:Connect(function(profile)
	myProfile = profile
	statsPill.Text = string.format(
		"💵 %d  |  🏆 %d  |  🔥 Streak: %d  |  📖 %d/75",
		profile.Cash,
		profile.Trophies,
		profile.WinStreak,
		profile.DiscoveredCount
	)
	refreshOddsModal()
	if lobbyHud then
		lobbyHud:UpdateProfile(profile)
	end
	metaScreens:Refresh(profile)
	if indexModal.Visible then
		refreshIndexModal()
	end
	if shopModal.Visible then
		refreshShopModal()
	end

	-- Only prompt once per broken streak (this handler fires on every profile sync, which used to re-open
	-- the streak modal on every card roll), and never on top of the results screen.
	local broken = profile.PendingBrokenStreak or 0
	if broken >= 5 and broken ~= lastPromptedBroken then
		lastPromptedBroken = broken
		pendingStreakPrompt = broken
		if modals.Current == nil and not resultsState then
			openStreakPrompt()
		end
	elseif broken == 0 then
		lastPromptedBroken = 0
		pendingStreakPrompt = nil
	end

	if resultsState and modals.Current == resultsModal then
		refreshResultsRewards()
	end

	if not shownOnboarding then
		shownOnboarding = true
		if (profile.MatchesPlayed or 0) == 0 and modals.Current == nil then
			modals:Open(howToModal)
		end
	end
end)

Remotes.GetEvent("DraftStateUpdate").OnClientEvent:Connect(renderDraftHud)

Remotes.GetEvent("PrivateStatReveal").OnClientEvent:Connect(function(payload)
	if payload.Type == "SeeBest" then
		bestCategoryHint = payload.BestCategory
	elseif payload.Type == "RevealAll" then
		revealedStatsForCurrent = payload.Stats
	end
	if currentDraftState then
		renderDraftHud(currentDraftState)
	end
end)

Remotes.GetEvent("OpenClientModal").OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	if payload.Modal == "Shop" then
		refreshShopModal()
		modals:Open(shopModal)
	elseif payload.Modal == "Odds" then
		refreshOddsModal()
		modals:Open(oddsModal)
	elseif payload.Modal == "Index" then
		refreshIndexModal()
		modals:Open(indexModal)
	end
end)

--------------------------------------------------------------------------------
-- SHOWDOWN SCOREBOARD
-- Replaces the old text dump: one column per player with avatar, live points, and a 3x2 grid of
-- category cells that fill in (portrait + stat, green = won, red = lost) as each clash resolves.
--------------------------------------------------------------------------------
local scoreboardPanel = Instance.new("Frame")
scoreboardPanel.Name = "ShowdownScoreboard"
scoreboardPanel.Size = UDim2.new(0, 680, 0, 200)
scoreboardPanel.Position = UDim2.new(0.5, -340, 1, -210)
scoreboardPanel.BackgroundColor3 = Color3.fromRGB(14, 18, 30)
scoreboardPanel.BackgroundTransparency = 0.08
scoreboardPanel.Visible = false
scoreboardPanel.ZIndex = 20
scoreboardPanel.Parent = screenGui
corner(scoreboardPanel, 14)
stroke(scoreboardPanel, Color3.fromRGB(255, 204, 48), 2)

type ScoreCell = { Frame: Frame, Stroke: UIStroke, Portrait: PortraitPair, Value: TextLabel, Synergy: TextLabel }
type ScoreColumn = {
	Root: Frame,
	Stroke: UIStroke,
	Points: TextLabel,
	PointsScale: UIScale,
	Cells: { [string]: ScoreCell },
}
local scoreColumns: { [string]: ScoreColumn } = {}

local function formatPoints(v: number): string
	return if v % 1 == 0 then string.format("%d", v) else string.format("%.1f", v)
end

local function buildScoreboard(result: any)
	for _, child in ipairs(scoreboardPanel:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	table.clear(scoreColumns)

	local names: { [string]: string } = {}
	for _, row in ipairs(result.Standings) do
		names[row.SeatId] = row.DisplayName
	end
	local order: { string } = {}
	local firstStep = result.Steps[1]
	if firstStep then
		for _, e in ipairs(firstStep.Entries) do
			table.insert(order, e.SeatId)
		end
	end

	local n = math.max(#order, 1)
	local gap = 8
	local colW = math.floor((680 - 16 - gap * (n - 1)) / n)
	local myId = tostring(localPlayer.UserId)

	for idx, seatId in ipairs(order) do
		local col = Instance.new("Frame")
		col.Size = UDim2.new(0, colW, 1, -16)
		col.Position = UDim2.new(0, 8 + (idx - 1) * (colW + gap), 0, 8)
		col.BackgroundColor3 = Color3.fromRGB(24, 30, 48)
		col.Parent = scoreboardPanel
		corner(col, 10)
		local colStroke =
			stroke(col, if seatId == myId then Color3.fromRGB(66, 160, 255) else Color3.fromRGB(60, 70, 96), 2)

		local avatar = Instance.new("ImageLabel")
		avatar.Size = UDim2.new(0, 34, 0, 34)
		avatar.Position = UDim2.new(0, 6, 0, 6)
		avatar.BackgroundColor3 = Color3.fromRGB(14, 18, 30)
		avatar.Parent = col
		corner(avatar, 99)
		local uid = tonumber(seatId)
		if uid then
			avatar.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", uid)
		end

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -104, 0, 18)
		nameLbl.Position = UDim2.new(0, 46, 0, 6)
		nameLbl.BackgroundTransparency = 1
		nameLbl.TextColor3 = Color3.new(1, 1, 1)
		nameLbl.Font = Enum.Font.GothamBlack
		nameLbl.TextSize = 13
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.Text = names[seatId] or seatId
		nameLbl.Parent = col

		local tagLbl = Instance.new("TextLabel")
		tagLbl.Size = UDim2.new(1, -104, 0, 14)
		tagLbl.Position = UDim2.new(0, 46, 0, 24)
		tagLbl.BackgroundTransparency = 1
		tagLbl.TextColor3 = if seatId == myId then Color3.fromRGB(110, 180, 255) else Color3.fromRGB(160, 170, 195)
		tagLbl.Font = Enum.Font.GothamBold
		tagLbl.TextSize = 11
		tagLbl.TextXAlignment = Enum.TextXAlignment.Left
		tagLbl.Text = if seatId == myId then "YOU" elseif uid == nil then "AI BOT" else "RIVAL"
		tagLbl.Parent = col

		local pts = Instance.new("TextLabel")
		pts.Size = UDim2.new(0, 54, 0, 34)
		pts.Position = UDim2.new(1, -60, 0, 6)
		pts.BackgroundTransparency = 1
		pts.TextColor3 = Color3.fromRGB(255, 214, 64)
		pts.Font = Enum.Font.GothamBlack
		pts.TextSize = 28
		pts.TextXAlignment = Enum.TextXAlignment.Right
		pts.Text = "0"
		pts.Parent = col
		applyTextOutline(pts, 2)
		local ptsScale = Instance.new("UIScale")
		ptsScale.Parent = pts

		local cells: { [string]: ScoreCell } = {}
		local cellGap = 4
		local cellW = math.floor((colW - 12 - cellGap * 2) / 3)
		local cellH = 66
		for ci, statKey in ipairs(GameConfig.STAT_ORDER) do
			local r = math.floor((ci - 1) / 3)
			local c = (ci - 1) % 3
			local isTrending = statKey == result.TrendingCategory

			local cell = Instance.new("Frame")
			cell.Size = UDim2.new(0, cellW, 0, cellH)
			cell.Position = UDim2.new(0, 6 + c * (cellW + cellGap), 0, 46 + r * (cellH + cellGap))
			cell.BackgroundColor3 = Color3.fromRGB(18, 22, 36)
			cell.Parent = col
			corner(cell, 8)
			local cellStroke =
				stroke(cell, if isTrending then Color3.fromRGB(255, 120, 60) else Color3.fromRGB(48, 56, 78), 1.5)

			local side = math.max(16, math.min(cellW - 8, cellH - 24))
			local port = createPortraitBox(cell, UDim2.new(0, side, 0, side), UDim2.new(0.5, -side / 2, 0, 3), 6)

			local icon = Instance.new("TextLabel")
			icon.Size = UDim2.new(0, 18, 0, 18)
			icon.Position = UDim2.new(0, 1, 0, 1)
			icon.BackgroundTransparency = 1
			icon.TextSize = 12
			icon.Text = (GameConfig.STAT_META :: any)[statKey].Icon .. (if isTrending then "2x" else "")
			icon.TextColor3 = Color3.new(1, 1, 1)
			icon.Font = Enum.Font.GothamBlack
			icon.TextXAlignment = Enum.TextXAlignment.Left
			icon.ZIndex = 5
			icon.Parent = cell

			local value = Instance.new("TextLabel")
			value.Size = UDim2.new(1, 0, 0, 18)
			value.Position = UDim2.new(0, 0, 1, -19)
			value.BackgroundTransparency = 1
			value.TextColor3 = Color3.fromRGB(110, 120, 145)
			value.Font = Enum.Font.GothamBlack
			value.TextSize = 14
			value.Text = "?"
			value.ZIndex = 5
			value.Parent = cell
			applyTextOutline(value, 1.4)

			local syn = Instance.new("TextLabel")
			syn.Size = UDim2.new(0, 16, 0, 16)
			syn.Position = UDim2.new(1, -17, 0, 1)
			syn.BackgroundTransparency = 1
			syn.Text = "✦"
			syn.TextColor3 = Color3.fromRGB(255, 120, 230)
			syn.Font = Enum.Font.GothamBlack
			syn.TextSize = 14
			syn.Visible = false
			syn.ZIndex = 6
			syn.Parent = cell

			cells[statKey] = { Frame = cell, Stroke = cellStroke, Portrait = port, Value = value, Synergy = syn }
		end

		scoreColumns[seatId] = { Root = col, Stroke = colStroke, Points = pts, PointsScale = ptsScale, Cells = cells }
	end
	scoreboardPanel.Visible = true
end

local function applyScoreboardStep(step: any, runningPts: { [string]: number })
	local synergyNote: string? = nil
	for _, entry in ipairs(step.Entries) do
		local col = scoreColumns[entry.SeatId]
		if col then
			local cell = col.Cells[step.Category]
			if cell then
				local won = table.find(step.WinningSeatIds, entry.SeatId) ~= nil
				setPortraitStreamer(cell.Portrait, entry.StreamerId)
				cell.Value.Text = tostring(entry.EffectiveStat)
				cell.Value.TextColor3 = Color3.new(1, 1, 1)
				cell.Stroke.Color = if won then Color3.fromRGB(70, 230, 120) else Color3.fromRGB(150, 60, 75)
				cell.Stroke.Thickness = if won then 2.6 else 1.6
				cell.Frame.BackgroundColor3 = if won then Color3.fromRGB(24, 58, 40) else Color3.fromRGB(44, 22, 30)
				if #entry.SynergyTags > 0 then
					cell.Synergy.Visible = true
					synergyNote = synergyNote or entry.SynergyTags[1]
				end
			end
			col.Points.Text = formatPoints(runningPts[entry.SeatId] or 0)
			col.PointsScale.Scale = 1.35
			TweenService
				:Create(
					col.PointsScale,
					TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Scale = 1 }
				)
				:Play()
		end
	end
	if synergyNote then
		showdownBannerTitle.Text ..= "   " .. synergyNote
	end
end

local function markScoreboardWinner(seatId: string)
	for sid, col in pairs(scoreColumns) do
		if sid == seatId then
			col.Stroke.Color = Color3.fromRGB(255, 206, 52)
			col.Stroke.Thickness = 3.5
		else
			col.Root.BackgroundTransparency = 0.35
		end
	end
end

Remotes.GetEvent("ShowdownSequence").OnClientEvent:Connect(function(result)
	hintsPopover.Visible = false
	matchOverlay.Visible = false
	draftBar:Hide()
	matchBlur.Size = 0
	setLobbyHudVisible(false)
	local reactionBar = screenGui:FindFirstChild("ChatReactionBar")
	if reactionBar and reactionBar:IsA("GuiObject") then
		reactionBar.Visible = true
	end
	if modals.Current then
		modals:Close()
	end
	beginResultsTracking(result)

	-- Banner becomes a slim caption above the scoreboard; the 3D stage stays visible above both.
	showdownHudBanner.Size = UDim2.new(0, 680, 0, 46)
	showdownHudBanner.Position = UDim2.new(0.5, -340, 1, -264)
	showdownBannerDetails.Visible = false
	showdownHudBanner.Visible = true
	buildScoreboard(result)

	local cam = Workspace.CurrentCamera
	local stageAnchors = Workspace:FindFirstChild("StageRigAnchors")
	local camAnchor = stageAnchors and stageAnchors:FindFirstChild("StageCameraAnchor") :: BasePart?
	if cam and camAnchor then
		cam.CameraType = Enum.CameraType.Scriptable
		TweenService:Create(cam, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = camAnchor.CFrame,
		}):Play()
	end

	local isArena = result.Mode == "ArenaAutoBattle"

	task.spawn(function()
		local runningPts: { [string]: number } = {}
		for _, step in ipairs(result.Steps) do
			SFX.Clash:Play()
			if isArena then
				showdownBannerTitle.Text = "📊 STAT REVEAL: "
					.. string.upper(step.Category)
					.. (if step.IsTrending then " (🔥 TRENDING 2x)" else "")
			else
				local multTag = if step.IsTrending then " (🔥 2x POINTS!)" else " (1 PT)"
				showdownBannerTitle.Text = "⚡ SHOWDOWN: " .. string.upper(step.Category) .. multTag
			end

			local lines = {}
			local spawnedWin = false
			local spawnedLose = false
			for _, entry in ipairs(step.Entries) do
				runningPts[entry.SeatId] = (runningPts[entry.SeatId] or 0) + entry.PointsAwarded
				local pub = StreamerPublicConfig.ROSTER[entry.StreamerId]
				local sName = if pub then pub.DisplayName else entry.StreamerId
				local syn = if #entry.SynergyTags > 0 then (" • " .. table.concat(entry.SynergyTags, " ")) else ""
				if isArena then
					table.insert(lines, string.format("%s: %d%s", sName, entry.EffectiveStat, syn))
				else
					table.insert(
						lines,
						string.format(
							"%s: %d (+%.1f pt | Total: %.1f)%s",
							sName,
							entry.EffectiveStat,
							entry.PointsAwarded,
							runningPts[entry.SeatId],
							syn
						)
					)
				end

				local isWinner = table.find(step.WinningSeatIds, entry.SeatId) ~= nil
				if isWinner and not spawnedWin then
					spawnedWin = true
					spawnTagInCameoRig(entry.StreamerId, step.Category, true)
				elseif (not isWinner) and not spawnedLose then
					spawnedLose = true
					spawnTagInCameoRig(entry.StreamerId, step.Category, false)
				end
			end

			showdownBannerDetails.Text = table.concat(lines, "\n")
			applyScoreboardStep(step, runningPts)
			task.wait(
				if isArena then GameConfig.ANIM.BattleStatRevealSeconds else GameConfig.TIMING.ClashCategorySeconds
			)
		end

		local winner = result.Standings[1]
		if isArena then
			local names: { [string]: string } = {}
			for _, row in ipairs(result.Standings) do
				names[row.SeatId] = row.DisplayName
			end
			showdownBannerTitle.Text = "⚔️ ARENA AUTO-BATTLE!"
			BattlePlayback.Play(screenGui, result, names, tostring(localPlayer.UserId))
		end
		SFX.Victory:Play()
		showdownBannerTitle.Text = string.format("🏆 WINNER: %s!", winner.DisplayName)
		markScoreboardWinner(winner.SeatId)
		showdownBannerDetails.Text = if isArena
			then string.format("HP left: %d  •  Battle seed %d", winner.TotalPoints, result.Battle.Seed)
			else string.format(
				"Final Points: %.1f  •  Tiebreaker AVG SCORE: %.1f",
				winner.TotalPoints,
				winner.AvgScore
			)
		task.wait(1.5)

		showdownHudBanner.Visible = false
		scoreboardPanel.Visible = false
		if cam then
			cam.CameraType = Enum.CameraType.Custom
		end
		showResults()
	end)
end)

Remotes.GetEvent("ToastNotification").OnClientEvent:Connect(function(payload)
	if type(payload) == "table" and type(payload.Message) == "string" then
		showToast(payload.Message)
	end
end)

Remotes.GetEvent("ClipItEffect").OnClientEvent:Connect(function(payload)
	local who = (type(payload) == "table" and payload.ClippedBy) or "Someone"
	clippedOverlay.Text = "📸 CAUGHT IN 4K!\nCLIPPED BY " .. string.upper(tostring(who))
	clippedOverlay.Visible = true
	task.delay(2.0, function()
		clippedOverlay.Visible = false
	end)
end)

-- Bottom-Right Live Stream Chat Emote Bar (visible in Lobby & during 3D Showdown!)
local chatReactionBar = Instance.new("Frame")
chatReactionBar.Name = "ChatReactionBar"
chatReactionBar.AnchorPoint = Vector2.new(1, 1)
chatReactionBar.Position = UDim2.new(1, -14, 1, -14)
chatReactionBar.Size = UDim2.new(0, 232, 0, 42)
chatReactionBar.BackgroundTransparency = 1
chatReactionBar.Parent = screenGui
chatReactionBar.Visible = false -- v2: shown only during matches (see setLobbyHudVisible)

local chatLayout = Instance.new("UIListLayout")
chatLayout.FillDirection = Enum.FillDirection.Horizontal
chatLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
chatLayout.Padding = UDim.new(0, 6)
chatLayout.Parent = chatReactionBar

for _, rInfo in ipairs({
	{ Key = "W", Label = "💬 W", Color = Color3.fromRGB(42, 188, 96) },
	{ Key = "L", Label = "💀 L", Color = Color3.fromRGB(218, 54, 72) },
	{ Key = "HYPE", Label = "🔥 CLIP", Color = Color3.fromRGB(238, 154, 34) },
}) do
	local rb = Instance.new("TextButton")
	rb.Size = UDim2.new(0, 72, 1, 0)
	rb.BackgroundColor3 = rInfo.Color
	rb.TextColor3 = Color3.new(1, 1, 1)
	rb.Font = Enum.Font.GothamBlack
	rb.TextSize = 13
	rb.Text = rInfo.Label
	rb.Parent = chatReactionBar
	corner(rb, 10)
	UIKit.Shade(rb, 0.75)
	applyTextOutline(rb, 1.4)
	rb.Activated:Connect(function()
		SFX.Click:Play()
		Remotes.GetEvent("ChatReaction"):FireServer({ Reaction = rInfo.Key })
	end)
end

-- Hover grow + press squish on every button, including ones created later (chips, modal buttons).
UIKit.AutoFeedback(screenGui)
UIKit.Reskin(screenGui) -- v5: chunky Fredoka text + thick outlines on every legacy screen (results, showdown, how-to)

-- v5: beveled surfaces for the legacy modals (frame, close/X buttons, reward rows, shop & streak buttons).
for _, m in ipairs({ resultsModal, oddsModal, indexModal, shopModal, streakModal, howToModal }) do
	skinFlat(m, "Panel")
	for _, d in ipairs(m:GetDescendants()) do
		if
			(d:IsA("TextButton") or d:IsA("TextLabel"))
			and d.BackgroundTransparency < 0.5
			and d:FindFirstChildOfClass("UICorner")
		then
			skinFlat(d, if d:IsA("TextButton") then "Button" else "Panel")
		end
	end
end
