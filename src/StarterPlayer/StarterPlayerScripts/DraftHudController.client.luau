--!strict
-- Complete Client Game UI, 3D Stage Camera, & Sound Controller for BUILD A STREAMER (v2.0)
-- Includes:
-- 1. Top Bar: Live Stats + Quick 1v1 / Quick 4P / 75-Streamer Index / Cash Shop / Dynamic Odds [?]
-- 2. Drafting HUD: 2x TRENDING banner, Top-2 Glowing Stat Tells, Shield/Steal overlays, 3-Button Mobile Bar
-- 3. 3D Showdown Camera + Procedural Motor6D/Particle Gag Cameos on Center Stage
-- 4. 75-Streamer Index + Milestone Claim Modal, Cash Cosmetics Shop Modal, & Streak Redemption Modal
-- 5. Zero-permission built-in rbxasset://sounds/* audio feedback

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

-- Built-in engine audio (works offline & across all accounts without asset permission issues)
local function makeSound(name: string, soundId: string, volume: number, pitch: number): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = soundId
	s.Volume = volume
	s.PlaybackSpeed = pitch
	s.Parent = SoundService
	return s
end

local SFX = {
	Click = makeSound("ClickSFX", "rbxasset://sounds/electronicpingshort.wav", 0.45, 1.25),
	Roll = makeSound("RollSFX", "rbxasset://sounds/electronicpingshort.wav", 0.55, 0.92),
	Steal = makeSound("StealSFX", "rbxasset://sounds/uuhhh.mp3", 0.7, 1.15),
	Clash = makeSound("ClashSFX", "rbxasset://sounds/button.wav", 0.65, 1.05),
	Victory = makeSound("VictorySFX", "rbxasset://sounds/victory.wav", 0.7, 1.0),
}

-- Client state cache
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

local matchBlur = Instance.new("BlurEffect")
matchBlur.Name = "BuildAStreamerMatchBlur"
matchBlur.Size = 0
matchBlur.Parent = Lighting

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BuildAStreamerHUD"
screenGui.IgnoreGuiInset = true
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local function corner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function stroke(parent: GuiObject, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Parent = parent
	return s
end

local function makeTopBtn(parent: Instance, text: string, xRightOffset: number, width: number, bg: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, width, 1, 0)
	b.Position = UDim2.new(1, xRightOffset, 0, 0)
	b.BackgroundColor3 = bg
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBlack
	b.TextSize = 13
	b.Text = text
	b.Parent = parent
	corner(b, 10)
	return b
end

-- Top Persistent Bar
local topLobbyBar = Instance.new("Frame")
topLobbyBar.Size = UDim2.new(1, -24, 0, 42)
topLobbyBar.Position = UDim2.new(0, 12, 0, 10)
topLobbyBar.BackgroundTransparency = 1
topLobbyBar.Parent = screenGui

local statsPill = Instance.new("TextLabel")
statsPill.Size = UDim2.new(0, 340, 1, 0)
statsPill.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
statsPill.TextColor3 = Color3.new(1, 1, 1)
statsPill.Font = Enum.Font.GothamBold
statsPill.TextSize = 13
statsPill.Text = "💵 100  |  🏆 0  |  🔥 Streak: 0  |  📖 0/75"
statsPill.Parent = topLobbyBar
corner(statsPill, 10)
stroke(statsPill, Color3.fromRGB(65, 78, 110), 1.5)

local quick1v1Btn = makeTopBtn(topLobbyBar, "⚔️ 1v1", -576, 98, Color3.fromRGB(42, 188, 96))
local quick4PBtn = makeTopBtn(topLobbyBar, "👑 4P FFA", -470, 106, Color3.fromRGB(66, 135, 255))
local indexBtn = makeTopBtn(topLobbyBar, "📖 INDEX", -356, 104, Color3.fromRGB(224, 148, 36))
local shopBtn = makeTopBtn(topLobbyBar, "🪑 SHOP", -244, 102, Color3.fromRGB(228, 72, 132))
local oddsBtn = makeTopBtn(topLobbyBar, "🍀 LUCK 1x [?]", -134, 134, Color3.fromRGB(145, 72, 255))

-- Toast Banner
local toastLabel = Instance.new("TextLabel")
toastLabel.Size = UDim2.new(0, 500, 0, 38)
toastLabel.Position = UDim2.new(0.5, -250, 0, 60)
toastLabel.BackgroundColor3 = Color3.fromRGB(24, 28, 44)
toastLabel.TextColor3 = Color3.fromRGB(255, 224, 92)
toastLabel.Font = Enum.Font.GothamBold
toastLabel.TextSize = 14
toastLabel.Visible = false
toastLabel.ZIndex = 25
toastLabel.Parent = screenGui
corner(toastLabel, 8)
stroke(toastLabel, Color3.fromRGB(255, 210, 75), 1.5)

local function showToast(msg: string)
	toastLabel.Text = msg
	toastLabel.Visible = true
	task.delay(3.2, function()
		if toastLabel.Text == msg then
			toastLabel.Visible = false
		end
	end)
end

-- Modal Helper
local function createModalFrame(name: string, w: number, h: number, strokeColor: Color3): (Frame, TextButton)
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = UDim2.new(0, w, 0, h)
	f.Position = UDim2.new(0.5, -w / 2, 0.5, -h / 2)
	f.BackgroundColor3 = Color3.fromRGB(15, 19, 30)
	f.Visible = false
	f.ZIndex = 20
	f.Parent = screenGui
	corner(f, 14)
	stroke(f, strokeColor, 2)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 110, 0, 34)
	closeBtn.Position = UDim2.new(0.5, -55, 1, -44)
	closeBtn.BackgroundColor3 = Color3.fromRGB(58, 68, 94)
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 13
	closeBtn.Text = "CLOSE"
	closeBtn.ZIndex = 22
	closeBtn.Parent = f
	corner(closeBtn, 8)
	closeBtn.Activated:Connect(function()
		SFX.Click:Play()
		f.Visible = false
	end)
	return f, closeBtn
end

-- 1. Mandatory Dynamic Odds Modal
local oddsModal = createModalFrame("OddsModal", 420, 330, Color3.fromRGB(156, 92, 255))
local oddsBody = Instance.new("TextLabel")
oddsBody.Size = UDim2.new(1, -32, 1, -68)
oddsBody.Position = UDim2.new(0, 16, 0, 16)
oddsBody.BackgroundTransparency = 1
oddsBody.TextColor3 = Color3.new(1, 1, 1)
oddsBody.Font = Enum.Font.GothamMedium
oddsBody.TextSize = 14
oddsBody.TextXAlignment = Enum.TextXAlignment.Left
oddsBody.TextYAlignment = Enum.TextYAlignment.Top
oddsBody.ZIndex = 21
oddsBody.Parent = oddsModal

local function refreshOddsModal()
	local ctx: OddsCalculator.PlayerLuckContext = {
		Has2xLuckPass = myProfile.Has2xLuckPass == true,
		HasCollectorBonus = myProfile.HasCollectorLuck == true,
		ComebackPityActive = (myProfile.LossStreak or 0) >= GameConfig.PITY.ConsecutiveLossesForComeback,
		FirstMatchPityActive = (myProfile.MatchesPlayed or 0) == 0,
	}
	local _, mult = OddsCalculator.ResolveTierKey(ctx)
	oddsBtn.Text = string.format("🍀 LUCK %.2gx [?]", mult)

	local dist = OddsCalculator.GetExactPercentages(ctx, false, false)
	local lines = {
		string.format("LIVE STREAMER ROLL ODDS (Active Luck: %.2gx)", mult),
		"----------------------------------------",
	}
	for _, rarity in ipairs(GameConfig.RARITY_ORDER) do
		table.insert(lines, string.format("• %-10s : %5.1f%%", rarity, dist[rarity]))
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

-- 2. 75-Streamer Index & Milestone Modal
local indexModal = createModalFrame("IndexModal", 640, 440, Color3.fromRGB(235, 168, 42))
local indexHeader = Instance.new("TextLabel")
indexHeader.Size = UDim2.new(1, -24, 0, 28)
indexHeader.Position = UDim2.new(0, 12, 0, 10)
indexHeader.BackgroundTransparency = 1
indexHeader.TextColor3 = Color3.new(1, 1, 1)
indexHeader.Font = Enum.Font.GothamBlack
indexHeader.TextSize = 18
indexHeader.Text = "📖 STREAMER INDEX (0 / 75)"
indexHeader.ZIndex = 21
indexHeader.Parent = indexModal

local milestoneRow = Instance.new("Frame")
milestoneRow.Size = UDim2.new(1, -24, 0, 38)
milestoneRow.Position = UDim2.new(0, 12, 0, 42)
milestoneRow.BackgroundTransparency = 1
milestoneRow.ZIndex = 21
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
	mb.ZIndex = 22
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
indexScroll.CanvasSize = UDim2.new(0, 0, 0, 25 * 44 + 12)
indexScroll.ZIndex = 21
indexScroll.Parent = indexModal
corner(indexScroll, 8)

local indexGrid = Instance.new("UIGridLayout")
indexGrid.CellSize = UDim2.new(0.32, 0, 0, 38)
indexGrid.CellPadding = UDim2.new(0.015, 0, 0, 6)
indexGrid.Parent = indexScroll

local indexCells: { [string]: TextLabel } = {}
for i = 1, 75 do
	local id = string.format("STR_%03d", i)
	local cell = Instance.new("TextLabel")
	cell.BackgroundColor3 = Color3.fromRGB(22, 28, 44)
	cell.TextColor3 = Color3.fromRGB(140, 150, 175)
	cell.Font = Enum.Font.GothamBold
	cell.TextSize = 12
	cell.Text = "🔒 ???"
	cell.ZIndex = 22
	cell.Parent = indexScroll
	corner(cell, 6)
	indexCells[id] = cell
end

local function refreshIndexModal()
	indexHeader.Text = string.format("📖 STREAMER INDEX (%d / 75 DISCOVERED)", myProfile.DiscoveredCount or 0)
	local disc = myProfile.DiscoveredStreamers or {}
	for i = 1, 75 do
		local id = string.format("STR_%03d", i)
		local cell = indexCells[id]
		local pub = StreamerPublicConfig.ROSTER[id]
		if disc[id] and pub then
			cell.Text = pub.DisplayName .. " (" .. pub.Rarity .. ")"
			cell.TextColor3 = (GameConfig.RARITY_COLORS :: any)[pub.Rarity] or Color3.new(1, 1, 1)
			cell.BackgroundColor3 = Color3.fromRGB(28, 38, 58)
		else
			cell.Text = id .. " • ???"
			cell.TextColor3 = Color3.fromRGB(115, 125, 148)
			cell.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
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
shopHeader.ZIndex = 21
shopHeader.Parent = shopModal

local shopScroll = Instance.new("ScrollingFrame")
shopScroll.Size = UDim2.new(1, -24, 1, -98)
shopScroll.Position = UDim2.new(0, 12, 0, 44)
shopScroll.BackgroundTransparency = 1
shopScroll.BorderSizePixel = 0
shopScroll.ScrollBarThickness = 6
shopScroll.CanvasSize = UDim2.new(0, 0, 0, 380)
shopScroll.ZIndex = 21
shopScroll.Parent = shopModal

local shopLayout = Instance.new("UIListLayout")
shopLayout.Padding = UDim.new(0, 6)
shopLayout.Parent = shopScroll

local shopItemBtns: { [string]: TextButton } = {}
for cosId, info in pairs(GameConfig.COSMETIC_SHOP) do
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -10, 0, 40)
	b.BackgroundColor3 = Color3.fromRGB(26, 32, 50)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.Text = string.format("%s [%s] — 💵 %d", info.Name, info.Category, info.CostCash)
	b.ZIndex = 22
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

-- 4. Loss-Screen Streak Redemption Modal (Free Boss Bot vs Paid Instant Restore)
local streakModal = createModalFrame("StreakModal", 440, 230, Color3.fromRGB(255, 78, 92))
local streakTitle = Instance.new("TextLabel")
streakTitle.Size = UDim2.new(1, -24, 0, 54)
streakTitle.Position = UDim2.new(0, 12, 0, 14)
streakTitle.BackgroundTransparency = 1
streakTitle.TextColor3 = Color3.new(1, 1, 1)
streakTitle.Font = Enum.Font.GothamBlack
streakTitle.TextSize = 17
streakTitle.TextWrapped = true
streakTitle.Text = "💔 YOUR WIN STREAK IS AT RISK!"
streakTitle.ZIndex = 21
streakTitle.Parent = streakModal

local freeBotRedeemBtn = Instance.new("TextButton")
freeBotRedeemBtn.Size = UDim2.new(1, -32, 0, 44)
freeBotRedeemBtn.Position = UDim2.new(0, 16, 0, 76)
freeBotRedeemBtn.BackgroundColor3 = Color3.fromRGB(38, 186, 92)
freeBotRedeemBtn.TextColor3 = Color3.new(1, 1, 1)
freeBotRedeemBtn.Font = Enum.Font.GothamBlack
freeBotRedeemBtn.TextSize = 14
freeBotRedeemBtn.Text = "⚔️ BEAT REDEMPTION BOSS BOT (FREE)"
freeBotRedeemBtn.ZIndex = 22
freeBotRedeemBtn.Parent = streakModal
corner(freeBotRedeemBtn, 10)

local paidRestoreBtn = Instance.new("TextButton")
paidRestoreBtn.Size = UDim2.new(1, -32, 0, 42)
paidRestoreBtn.Position = UDim2.new(0, 16, 0, 128)
paidRestoreBtn.BackgroundColor3 = Color3.fromRGB(235, 148, 32)
paidRestoreBtn.TextColor3 = Color3.new(1, 1, 1)
paidRestoreBtn.Font = Enum.Font.GothamBlack
paidRestoreBtn.TextSize = 14
paidRestoreBtn.Text = "⚡ INSTANT RESTORE (29 R$)"
paidRestoreBtn.ZIndex = 22
paidRestoreBtn.Parent = streakModal
corner(paidRestoreBtn, 10)

freeBotRedeemBtn.Activated:Connect(function()
	streakModal.Visible = false
	Remotes.GetEvent("TableAction"):FireServer({ Action = "StreakChoice", Choice = "FreeBotRedemption" })
end)
paidRestoreBtn.Activated:Connect(function()
	streakModal.Visible = false
	Remotes.GetEvent("TableAction"):FireServer({ Action = "StreakChoice", Choice = "PaidRestore" })
end)

oddsBtn.Activated:Connect(function()
	SFX.Click:Play()
	refreshOddsModal()
	oddsModal.Visible = not oddsModal.Visible
end)
indexBtn.Activated:Connect(function()
	SFX.Click:Play()
	refreshIndexModal()
	indexModal.Visible = not indexModal.Visible
end)
shopBtn.Activated:Connect(function()
	SFX.Click:Play()
	refreshShopModal()
	shopModal.Visible = not shopModal.Visible
end)

-- Main Match Drafting Container
local matchFrame = Instance.new("Frame")
matchFrame.Size = UDim2.new(0, 860, 0, 500)
matchFrame.Position = UDim2.new(0.5, -430, 0.5, -230)
matchFrame.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
matchFrame.BackgroundTransparency = 0.08
matchFrame.Visible = false
matchFrame.Parent = screenGui
corner(matchFrame, 16)
stroke(matchFrame, Color3.fromRGB(70, 88, 130), 2)

local headerLabel = Instance.new("TextLabel")
headerLabel.Size = UDim2.new(1, 0, 0, 34)
headerLabel.Position = UDim2.new(0, 0, 0, 8)
headerLabel.BackgroundTransparency = 1
headerLabel.TextColor3 = Color3.new(1, 1, 1)
headerLabel.Font = Enum.Font.GothamBlack
headerLabel.TextSize = 22
headerLabel.Text = "BUILD A STREAMER"
headerLabel.Parent = matchFrame

local trendingBanner = Instance.new("TextLabel")
trendingBanner.Size = UDim2.new(0, 360, 0, 28)
trendingBanner.Position = UDim2.new(0.5, -180, 0, 42)
trendingBanner.BackgroundColor3 = Color3.fromRGB(255, 62, 85)
trendingBanner.TextColor3 = Color3.new(1, 1, 1)
trendingBanner.Font = Enum.Font.GothamBlack
trendingBanner.TextSize = 14
trendingBanner.Text = "🔥 TRENDING: DRAMA (2x PTS)"
trendingBanner.Parent = matchFrame
corner(trendingBanner, 8)

local timerLabel = Instance.new("TextLabel")
timerLabel.Size = UDim2.new(0, 80, 0, 36)
timerLabel.Position = UDim2.new(0.5, -40, 0, 74)
timerLabel.BackgroundTransparency = 1
timerLabel.TextColor3 = Color3.new(1, 1, 1)
timerLabel.Font = Enum.Font.GothamBlack
timerLabel.TextSize = 28
timerLabel.Text = "15"
timerLabel.Parent = matchFrame

local centerCard = Instance.new("Frame")
centerCard.Size = UDim2.new(0, 210, 0, 230)
centerCard.Position = UDim2.new(0.5, -105, 0, 120)
centerCard.BackgroundColor3 = Color3.fromRGB(26, 32, 50)
centerCard.Parent = matchFrame
corner(centerCard, 14)
local centerCardStroke = stroke(centerCard, Color3.new(1, 1, 1), 3)

local cardNameLabel = Instance.new("TextLabel")
cardNameLabel.Size = UDim2.new(1, -16, 0, 34)
cardNameLabel.Position = UDim2.new(0, 8, 0, 14)
cardNameLabel.BackgroundTransparency = 1
cardNameLabel.TextColor3 = Color3.new(1, 1, 1)
cardNameLabel.Font = Enum.Font.GothamBlack
cardNameLabel.TextScaled = true
cardNameLabel.Text = "ROLLING..."
cardNameLabel.Parent = centerCard

local cardMetaLabel = Instance.new("TextLabel")
cardMetaLabel.Size = UDim2.new(1, -16, 0, 24)
cardMetaLabel.Position = UDim2.new(0, 8, 0, 50)
cardMetaLabel.BackgroundTransparency = 1
cardMetaLabel.TextColor3 = Color3.fromRGB(185, 200, 235)
cardMetaLabel.Font = Enum.Font.GothamBold
cardMetaLabel.TextSize = 14
cardMetaLabel.Text = ""
cardMetaLabel.Parent = centerCard

local cardTaglineLabel = Instance.new("TextLabel")
cardTaglineLabel.Size = UDim2.new(1, -24, 0, 120)
cardTaglineLabel.Position = UDim2.new(0, 12, 0, 82)
cardTaglineLabel.BackgroundTransparency = 1
cardTaglineLabel.TextColor3 = Color3.fromRGB(220, 228, 245)
cardTaglineLabel.Font = Enum.Font.GothamMedium
cardTaglineLabel.TextWrapped = true
cardTaglineLabel.TextSize = 14
cardTaglineLabel.Text = ""
cardTaglineLabel.Parent = centerCard

local statusPrompt = Instance.new("TextLabel")
statusPrompt.Size = UDim2.new(0, 440, 0, 26)
statusPrompt.Position = UDim2.new(0.5, -220, 0, 362)
statusPrompt.BackgroundTransparency = 1
statusPrompt.TextColor3 = Color3.fromRGB(255, 230, 110)
statusPrompt.Font = Enum.Font.GothamBold
statusPrompt.TextSize = 14
statusPrompt.Text = "✨ CYAN GLOW = THIS STREAMER'S TOP 2 STATS!"
statusPrompt.Parent = matchFrame

local mySlotButtons: { [string]: TextButton } = {}
local mySlotStrokes: { [string]: UIStroke } = {}
local oppSlotButtons: { [string]: TextButton } = {}

for idx, statKey in ipairs(GameConfig.STAT_ORDER) do
	local yPos = 96 + (idx - 1) * 48
	local meta = (GameConfig.STAT_META :: any)[statKey]

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, 260, 0, 42)
	btn.Position = UDim2.new(0, 24, 0, yPos)
	btn.BackgroundColor3 = Color3.fromRGB(24, 30, 46)
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 14
	btn.TextXAlignment = Enum.TextXAlignment.Left
	btn.Text = "  " .. meta.Icon .. " " .. statKey
	btn.Parent = matchFrame
	corner(btn, 8)
	mySlotStrokes[statKey] = stroke(btn, Color3.fromRGB(58, 70, 98), 2)
	mySlotButtons[statKey] = btn

	btn.Activated:Connect(function()
		if not currentDraftState then
			return
		end
		SFX.Click:Play()
		if currentDraftState.Phase == "LastChance" and not currentDraftState.MyExtraSpin then
			if not pendingShuffleSlot then
				pendingShuffleSlot = statKey
				showToast("Click second slot to swap with " .. statKey)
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

	local oppBtn = Instance.new("TextButton")
	oppBtn.Size = UDim2.new(0, 260, 0, 42)
	oppBtn.Position = UDim2.new(1, -284, 0, yPos)
	oppBtn.BackgroundColor3 = Color3.fromRGB(32, 24, 38)
	oppBtn.TextColor3 = Color3.fromRGB(235, 235, 245)
	oppBtn.Font = Enum.Font.GothamBold
	oppBtn.TextSize = 13
	oppBtn.TextXAlignment = Enum.TextXAlignment.Right
	oppBtn.Text = statKey .. " — ...  "
	oppBtn.Parent = matchFrame
	corner(oppBtn, 8)
	stroke(oppBtn, Color3.fromRGB(90, 52, 72), 1.5)
	oppSlotButtons[statKey] = oppBtn

	oppBtn.Activated:Connect(function()
		local targetSeatId = oppBtn:GetAttribute("TargetSeatId")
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

-- Contextual 3-Button Mobile Bar
local actionBar = Instance.new("Frame")
actionBar.Size = UDim2.new(0, 560, 0, 52)
actionBar.Position = UDim2.new(0.5, -280, 1, -66)
actionBar.BackgroundTransparency = 1
actionBar.Parent = matchFrame

local btnLeft = Instance.new("TextButton")
btnLeft.Size = UDim2.new(0, 170, 1, 0)
btnLeft.BackgroundColor3 = Color3.fromRGB(235, 164, 36)
btnLeft.TextColor3 = Color3.new(1, 1, 1)
btnLeft.Font = Enum.Font.GothamBlack
btnLeft.TextSize = 14
btnLeft.Text = "🔍 HINTS ▾"
btnLeft.Parent = actionBar
corner(btnLeft, 10)

local btnCenter = Instance.new("TextButton")
btnCenter.Size = UDim2.new(0, 200, 1, 4)
btnCenter.Position = UDim2.new(0, 180, 0, -2)
btnCenter.BackgroundColor3 = Color3.fromRGB(38, 204, 92)
btnCenter.TextColor3 = Color3.new(1, 1, 1)
btnCenter.Font = Enum.Font.GothamBlack
btnCenter.TextSize = 16
btnCenter.Text = "🎲 REROLL"
btnCenter.Parent = actionBar
corner(btnCenter, 12)

local btnRight = Instance.new("TextButton")
btnRight.Size = UDim2.new(0, 170, 1, 0)
btnRight.Position = UDim2.new(0, 390, 0, 0)
btnRight.BackgroundColor3 = Color3.fromRGB(228, 52, 72)
btnRight.TextColor3 = Color3.new(1, 1, 1)
btnRight.Font = Enum.Font.GothamBlack
btnRight.TextSize = 14
btnRight.Text = "🧲 STEAL"
btnRight.Parent = actionBar
corner(btnRight, 10)

local hintsPopover = Instance.new("Frame")
hintsPopover.Size = UDim2.new(0, 190, 0, 92)
hintsPopover.Position = UDim2.new(0.5, -280, 1, -166)
hintsPopover.BackgroundColor3 = Color3.fromRGB(22, 26, 42)
hintsPopover.Visible = false
hintsPopover.ZIndex = 10
hintsPopover.Parent = matchFrame
corner(hintsPopover, 10)
stroke(hintsPopover, Color3.fromRGB(235, 164, 36), 1.5)

local seeBestSubBtn = Instance.new("TextButton")
seeBestSubBtn.Size = UDim2.new(1, -16, 0, 36)
seeBestSubBtn.Position = UDim2.new(0, 8, 0, 8)
seeBestSubBtn.BackgroundColor3 = Color3.fromRGB(215, 148, 28)
seeBestSubBtn.TextColor3 = Color3.new(1, 1, 1)
seeBestSubBtn.Font = Enum.Font.GothamBold
seeBestSubBtn.TextSize = 13
seeBestSubBtn.Text = "👑 SEE #1 BEST (15 R$)"
seeBestSubBtn.ZIndex = 11
seeBestSubBtn.Parent = hintsPopover
corner(seeBestSubBtn, 8)

local revealAllSubBtn = Instance.new("TextButton")
revealAllSubBtn.Size = UDim2.new(1, -16, 0, 36)
revealAllSubBtn.Position = UDim2.new(0, 8, 0, 48)
revealAllSubBtn.BackgroundColor3 = Color3.fromRGB(142, 68, 235)
revealAllSubBtn.TextColor3 = Color3.new(1, 1, 1)
revealAllSubBtn.Font = Enum.Font.GothamBold
revealAllSubBtn.TextSize = 13
revealAllSubBtn.Text = "👁️ REVEAL ALL (39 R$)"
revealAllSubBtn.ZIndex = 11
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

-- Live 3D Showdown Overlay Banner (leaves center screen clear so players see the 3D Stage Cameos!)
local showdownHudBanner = Instance.new("Frame")
showdownHudBanner.Size = UDim2.new(0, 620, 0, 130)
showdownHudBanner.Position = UDim2.new(0.5, -310, 1, -155)
showdownHudBanner.BackgroundColor3 = Color3.fromRGB(14, 18, 30)
showdownHudBanner.BackgroundTransparency = 0.12
showdownHudBanner.Visible = false
showdownHudBanner.ZIndex = 18
showdownHudBanner.Parent = screenGui
corner(showdownHudBanner, 14)
stroke(showdownHudBanner, Color3.fromRGB(255, 198, 52), 2.5)

local showdownBannerTitle = Instance.new("TextLabel")
showdownBannerTitle.Size = UDim2.new(1, -24, 0, 34)
showdownBannerTitle.Position = UDim2.new(0, 12, 0, 8)
showdownBannerTitle.BackgroundTransparency = 1
showdownBannerTitle.TextColor3 = Color3.fromRGB(255, 218, 68)
showdownBannerTitle.Font = Enum.Font.GothamBlack
showdownBannerTitle.TextSize = 20
showdownBannerTitle.ZIndex = 19
showdownBannerTitle.Parent = showdownHudBanner

local showdownBannerDetails = Instance.new("TextLabel")
showdownBannerDetails.Size = UDim2.new(1, -24, 0, 82)
showdownBannerDetails.Position = UDim2.new(0, 12, 0, 42)
showdownBannerDetails.BackgroundTransparency = 1
showdownBannerDetails.TextColor3 = Color3.new(1, 1, 1)
showdownBannerDetails.Font = Enum.Font.GothamBold
showdownBannerDetails.TextSize = 15
showdownBannerDetails.TextWrapped = true
showdownBannerDetails.ZIndex = 19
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
clippedOverlay.ZIndex = 30
clippedOverlay.Parent = screenGui
corner(clippedOverlay, 16)
stroke(clippedOverlay, Color3.new(1, 1, 1), 4)

-- Spawns 3D Streamer Rig on Center Stage & triggers procedural Motor6D + VFX Gag!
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

local lastRenderedCardId: string? = nil

local function renderDraftHud(state: any)
	currentDraftState = state
	if state.Phase == "Idle" or state.Phase == "Showdown" then
		matchFrame.Visible = false
		if state.Phase == "Idle" then
			matchBlur.Size = 0
		end
		return
	end

	matchFrame.Visible = true
	matchBlur.Size = 12
	trendingBanner.Text = "🔥 TRENDING: " .. string.upper(state.TrendingCategory) .. " (2x PTS!)"
	timerLabel.Text = tostring(state.TimeRemaining)
	timerLabel.TextColor3 = if state.TimeRemaining <= 5 then Color3.fromRGB(255, 72, 72) else Color3.new(1, 1, 1)

	if state.Phase == "Queueing" then
		headerLabel.Text = "WAITING FOR PLAYERS... (AI BOT IN " .. tostring(state.TimeRemaining) .. "s)"
		cardNameLabel.Text = "GET READY!"
		cardMetaLabel.Text = "Tap below to start vs AI immediately"
		cardTaglineLabel.Text = ""
		btnLeft.Visible = false
		btnRight.Visible = false
		btnCenter.Visible = true
		btnCenter.Text = "🤖 PLAY AI NOW"
		return
	end

	local mySeat: any = nil
	local primaryOpp: any = nil
	for _, s in ipairs(state.Seats) do
		if s.SeatId == tostring(localPlayer.UserId) then
			mySeat = s
		elseif not primaryOpp then
			primaryOpp = s
		end
	end
	if not mySeat then
		return
	end

	currentDraftState.MyExtraSpin = (mySeat.ExtraSpinCardId ~= nil)
	local activeCardId = mySeat.ExtraSpinCardId or mySeat.CurrentCardId
	if activeCardId and activeCardId ~= lastRenderedCardId then
		lastRenderedCardId = activeCardId
		bestCategoryHint = nil
		revealedStatsForCurrent = nil
		SFX.Roll:Play()
	end

	if activeCardId then
		local pub = StreamerPublicConfig.ROSTER[activeCardId]
		if pub then
			cardNameLabel.Text = pub.DisplayName
			cardMetaLabel.Text = pub.Platform .. "  •  " .. string.upper(pub.Rarity)
			cardTaglineLabel.Text = pub.Tagline
			centerCardStroke.Color = (GameConfig.RARITY_COLORS :: any)[pub.Rarity] or Color3.new(1, 1, 1)
		end
	else
		cardNameLabel.Text = if state.Phase == "LastChance" then "LAST CHANCE!" else "LOCKED IN"
		cardMetaLabel.Text = if state.Phase == "LastChance" then "Shuffle or +1 Extra Spin before Showdown!" else "Waiting for table..."
		cardTaglineLabel.Text = ""
	end

	local topTwoSet = {}
	if mySeat.CurrentTopTwo then
		for _, k in ipairs(mySeat.CurrentTopTwo) do
			topTwoSet[k] = true
		end
	end

	for _, statKey in ipairs(GameConfig.STAT_ORDER) do
		local btn = mySlotButtons[statKey]
		local strk = mySlotStrokes[statKey]
		local meta = (GameConfig.STAT_META :: any)[statKey]
		local lockedId = mySeat.Slots[statKey]
		local trendTag = if statKey == state.TrendingCategory then " 🔥2x" else ""

		if lockedId then
			local pub = StreamerPublicConfig.ROSTER[lockedId]
			btn.Text = "  " .. meta.Icon .. " " .. statKey .. trendTag .. ": " .. (if pub then pub.DisplayName else lockedId)
			strk.Color = Color3.fromRGB(80, 195, 110)
			strk.Thickness = 2
		else
			local statNumSuffix = ""
			if revealedStatsForCurrent and revealedStatsForCurrent[statKey] then
				statNumSuffix = " [" .. tostring(revealedStatsForCurrent[statKey]) .. "]"
			elseif bestCategoryHint == statKey then
				statNumSuffix = " [👑 #1 BEST]"
			elseif topTwoSet[statKey] then
				statNumSuffix = " [✨ TOP 2]"
			end

			local selectedMark = if mySeat.SelectedSlotThisRound == statKey then " ✅" else ""
			btn.Text = "  " .. meta.Icon .. " " .. statKey .. trendTag .. statNumSuffix .. selectedMark

			if bestCategoryHint == statKey then
				strk.Color = Color3.fromRGB(255, 208, 45)
				strk.Thickness = 3
			elseif topTwoSet[statKey] then
				strk.Color = Color3.fromRGB(64, 224, 255)
				strk.Thickness = 2.8
			else
				strk.Color = Color3.fromRGB(52, 62, 86)
				strk.Thickness = 1.5
			end
		end
	end

	local hasValidStealTarget = false
	for _, statKey in ipairs(GameConfig.STAT_ORDER) do
		local oppBtn = oppSlotButtons[statKey]
		if primaryOpp and primaryOpp.Slots[statKey] then
			local pub = StreamerPublicConfig.ROSTER[primaryOpp.Slots[statKey]]
			local nameStr = if pub then pub.DisplayName else primaryOpp.Slots[statKey]
			if primaryOpp.StealShielded then
				oppBtn.Text = "🛡️ " .. nameStr .. " (" .. statKey .. ")  "
				oppBtn:SetAttribute("TargetSeatId", "")
			else
				oppBtn.Text = "🧲 STEAL " .. nameStr .. " (" .. statKey .. ")  "
				oppBtn:SetAttribute("TargetSeatId", primaryOpp.SeatId)
				hasValidStealTarget = true
			end
		else
			oppBtn.Text = statKey .. " — ...  "
			oppBtn:SetAttribute("TargetSeatId", "")
		end
	end

	local restricted = myProfile.ArePaidRandomItemsRestricted == true
	local freeRerolls = (myProfile.FreeTokens and myProfile.FreeTokens.Reroll) or 0
	local creditRerolls = (myProfile.PaidCredits and myProfile.PaidCredits.Reroll) or 0
	local freeSteals = (myProfile.FreeTokens and myProfile.FreeTokens.Steal) or 0
	local creditSteals = (myProfile.PaidCredits and myProfile.PaidCredits.Steal) or 0

	if state.Phase == "Drafting" then
		headerLabel.Text = string.format("ROUND %d / 6  •  BUILD A STREAMER", state.Round)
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
		headerLabel.Text = "⚡ LAST CHANCE BEFORE SHOWDOWN!"
		hintsPopover.Visible = false
		btnLeft.Visible = true
		btnLeft.Text = "🔀 SHUFFLE (29 R$)"
		btnCenter.Visible = not restricted
		btnCenter.Text = "➕ +1 SPIN (49 R$)"
		btnRight.Visible = true
		btnRight.Text = "▶ READY!"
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
		showToast("Tap any red 🧲 STEAL slot on the right board!")
	end
end)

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
	if indexModal.Visible then
		refreshIndexModal()
	end
	if shopModal.Visible then
		refreshShopModal()
	end

	-- Surface Loss-Screen Streak Redemption Modal when a 5+ streak just broke!
	local broken = profile.PendingBrokenStreak or 0
	if broken >= 5 then
		streakTitle.Text = string.format("💔 %d-WIN STREAK BROKEN!\nSave it now or win a Free Boss Bot Redemption match!", broken)
		freeBotRedeemBtn.Visible = not profile.RedemptionUsedThisRun
		local robuxCost = if broken >= 25 then 99 elseif broken >= 10 then 59 else 29
		paidRestoreBtn.Text = string.format("⚡ INSTANT RESTORE (%d R$)", robuxCost)
		streakModal.Visible = true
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

Remotes.GetEvent("ShowdownSequence").OnClientEvent:Connect(function(result)
	hintsPopover.Visible = false
	matchFrame.Visible = false
	matchBlur.Size = 0
	showdownHudBanner.Visible = true

	-- Swoop camera onto the 3D Showdown Mainstage!
	local cam = Workspace.CurrentCamera
	local stageAnchors = Workspace:FindFirstChild("StageRigAnchors")
	local camAnchor = stageAnchors and stageAnchors:FindFirstChild("StageCameraAnchor") :: BasePart?
	if cam and camAnchor then
		cam.CameraType = Enum.CameraType.Scriptable
		TweenService:Create(cam, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = camAnchor.CFrame,
		}):Play()
	end

	task.spawn(function()
		for _, step in ipairs(result.Steps) do
			SFX.Clash:Play()
			local multTag = if step.IsTrending then " (🔥 2x POINTS!)" else " (1 PT)"
			showdownBannerTitle.Text = "⚡ CLASH: " .. string.upper(step.Category) .. multTag

			local lines = {}
			local spawnedWin = false
			local spawnedLose = false
			for _, entry in ipairs(step.Entries) do
				local pub = StreamerPublicConfig.ROSTER[entry.StreamerId]
				local sName = if pub then pub.DisplayName else entry.StreamerId
				local syn = if #entry.SynergyTags > 0 then (" [" .. table.concat(entry.SynergyTags, ", ") .. "]") else ""
				table.insert(lines, string.format("%s: %d (+%.1f pts)%s", sName, entry.EffectiveStat, entry.PointsAwarded, syn))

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
			task.wait(GameConfig.TIMING.ClashCategorySeconds)
		end

		local winner = result.Standings[1]
		SFX.Victory:Play()
		showdownBannerTitle.Text = string.format("🏆 WINNER: %s!", winner.DisplayName)
		showdownBannerDetails.Text = string.format("Final Points: %.1f  •  Tiebreaker AVG: %.1f", winner.TotalPoints, winner.AvgScore)
		task.wait(1.5)

		showdownHudBanner.Visible = false
		if cam then
			cam.CameraType = Enum.CameraType.Custom
		end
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
