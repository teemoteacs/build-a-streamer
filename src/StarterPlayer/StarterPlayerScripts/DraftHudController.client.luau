--!strict
-- Mobile-Clean Client HUD & 3D Tag-In Clash Controller for BUILD A STREAMER (v2.0)
-- Works immediately in Roblox Studio with zero pre-built GUI instances required:
-- - Lobby Quick-Join bar (1v1 / 4P FFA / Index / Odds [?])
-- - Symmetric Drafting Board with Top-2 Glowing Stat Tells, 2x TRENDING badge, & Shield/Steal overlays
-- - Contextual 3-Button Mobile Action Bar (hides restricted paid random items automatically)
-- - 9-Second Hybrid Clash Sequencer (spawns 3D rigs from ReplicatedStorage.StreamerRigs if present)
-- - 2-Second "CAUGHT IN 4K / CLIPPED!" Paparazzi overlay

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local OddsCalculator = require(Shared:WaitForChild("OddsCalculator"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local StreamerPublicConfig = require(Shared:WaitForChild("StreamerPublicConfig"))

-- Client state cache
local myProfile: any = {
	Cash = 100,
	Trophies = 0,
	Wins = 0,
	WinStreak = 0,
	LossStreak = 0,
	DiscoveredCount = 0,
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

-- Depth-of-field blur during active matches
local matchBlur = Instance.new("BlurEffect")
matchBlur.Name = "BuildAStreamerMatchBlur"
matchBlur.Size = 0
matchBlur.Parent = Lighting

-- Root ScreenGui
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

-- Top Lobby Bar (Always visible outside Showdown)
local topLobbyBar = Instance.new("Frame")
topLobbyBar.Size = UDim2.new(1, -32, 0, 44)
topLobbyBar.Position = UDim2.new(0, 16, 0, 12)
topLobbyBar.BackgroundTransparency = 1
topLobbyBar.Parent = screenGui

local statsPill = Instance.new("TextLabel")
statsPill.Size = UDim2.new(0, 360, 1, 0)
statsPill.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
statsPill.TextColor3 = Color3.fromRGB(255, 255, 255)
statsPill.Font = Enum.Font.GothamBold
statsPill.TextSize = 14
statsPill.Text = "💵 100  |  🏆 0  |  🔥 Streak: 0  |  📖 0/75"
statsPill.Parent = topLobbyBar
corner(statsPill, 10)
stroke(statsPill, Color3.fromRGB(65, 78, 110), 1.5)

local quick1v1Btn = Instance.new("TextButton")
quick1v1Btn.Size = UDim2.new(0, 130, 1, 0)
quick1v1Btn.Position = UDim2.new(1, -410, 0, 0)
quick1v1Btn.BackgroundColor3 = Color3.fromRGB(42, 188, 96)
quick1v1Btn.TextColor3 = Color3.new(1, 1, 1)
quick1v1Btn.Font = Enum.Font.GothamBlack
quick1v1Btn.TextSize = 14
quick1v1Btn.Text = "⚔️ PLAY 1v1"
quick1v1Btn.Parent = topLobbyBar
corner(quick1v1Btn, 10)

local quick4PBtn = Instance.new("TextButton")
quick4PBtn.Size = UDim2.new(0, 130, 1, 0)
quick4PBtn.Position = UDim2.new(1, -270, 0, 0)
quick4PBtn.BackgroundColor3 = Color3.fromRGB(66, 135, 255)
quick4PBtn.TextColor3 = Color3.new(1, 1, 1)
quick4PBtn.Font = Enum.Font.GothamBlack
quick4PBtn.TextSize = 14
quick4PBtn.Text = "👑 PLAY 4P FFA"
quick4PBtn.Parent = topLobbyBar
corner(quick4PBtn, 10)

local oddsBtn = Instance.new("TextButton")
oddsBtn.Size = UDim2.new(0, 130, 1, 0)
oddsBtn.Position = UDim2.new(1, -130, 0, 0)
oddsBtn.BackgroundColor3 = Color3.fromRGB(145, 72, 255)
oddsBtn.TextColor3 = Color3.new(1, 1, 1)
oddsBtn.Font = Enum.Font.GothamBold
oddsBtn.TextSize = 13
oddsBtn.Text = "🍀 LUCK 1x [?]"
oddsBtn.Parent = topLobbyBar
corner(oddsBtn, 10)

-- Toast Banner
local toastLabel = Instance.new("TextLabel")
toastLabel.Size = UDim2.new(0, 480, 0, 38)
toastLabel.Position = UDim2.new(0.5, -240, 0, 64)
toastLabel.BackgroundColor3 = Color3.fromRGB(28, 32, 48)
toastLabel.TextColor3 = Color3.fromRGB(255, 224, 92)
toastLabel.Font = Enum.Font.GothamBold
toastLabel.TextSize = 15
toastLabel.Visible = false
toastLabel.Parent = screenGui
corner(toastLabel, 8)
stroke(toastLabel, Color3.fromRGB(255, 210, 75), 1.5)

local function showToast(msg: string)
	toastLabel.Text = msg
	toastLabel.Visible = true
	task.delay(3, function()
		if toastLabel.Text == msg then
			toastLabel.Visible = false
		end
	end)
end

-- Mandatory Pre-Purchase Dynamic Odds Modal (Risk A Compliance)
local oddsModal = Instance.new("Frame")
oddsModal.Size = UDim2.new(0, 420, 0, 330)
oddsModal.Position = UDim2.new(0.5, -210, 0.5, -165)
oddsModal.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
oddsModal.Visible = false
oddsModal.ZIndex = 20
oddsModal.Parent = screenGui
corner(oddsModal, 14)
stroke(oddsModal, Color3.fromRGB(156, 92, 255), 2)

local oddsBody = Instance.new("TextLabel")
oddsBody.Size = UDim2.new(1, -32, 1, -70)
oddsBody.Position = UDim2.new(0, 16, 0, 16)
oddsBody.BackgroundTransparency = 1
oddsBody.TextColor3 = Color3.new(1, 1, 1)
oddsBody.Font = Enum.Font.GothamMedium
oddsBody.TextSize = 14
oddsBody.TextXAlignment = Enum.TextXAlignment.Left
oddsBody.TextYAlignment = Enum.TextYAlignment.Top
oddsBody.ZIndex = 21
oddsBody.Parent = oddsModal

local closeOddsBtn = Instance.new("TextButton")
closeOddsBtn.Size = UDim2.new(0, 120, 0, 36)
closeOddsBtn.Position = UDim2.new(0.5, -60, 1, -46)
closeOddsBtn.BackgroundColor3 = Color3.fromRGB(60, 70, 96)
closeOddsBtn.TextColor3 = Color3.new(1, 1, 1)
closeOddsBtn.Font = Enum.Font.GothamBold
closeOddsBtn.TextSize = 14
closeOddsBtn.Text = "CLOSE"
closeOddsBtn.ZIndex = 21
closeOddsBtn.Parent = oddsModal
corner(closeOddsBtn, 8)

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

oddsBtn.Activated:Connect(function()
	refreshOddsModal()
	oddsModal.Visible = not oddsModal.Visible
end)
closeOddsBtn.Activated:Connect(function()
	oddsModal.Visible = false
end)

-- Main Match Container
local matchFrame = Instance.new("Frame")
matchFrame.Size = UDim2.new(0, 860, 0, 500)
matchFrame.Position = UDim2.new(0.5, -430, 0.5, -235)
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
trendingBanner.Size = UDim2.new(0, 340, 0, 28)
trendingBanner.Position = UDim2.new(0.5, -170, 0, 42)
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

-- Center Rolled Card Display
local centerCard = Instance.new("Frame")
centerCard.Size = UDim2.new(0, 210, 0, 230)
centerCard.Position = UDim2.new(0.5, -105, 0, 120)
centerCard.BackgroundColor3 = Color3.fromRGB(26, 32, 50)
centerCard.Parent = matchFrame
corner(centerCard, 14)
local centerCardStroke = stroke(centerCard, Color3.new(1, 1, 1), 3)

local cardNameLabel = Instance.new("TextLabel")
cardNameLabel.Size = UDim2.new(1, -16, 0, 32)
cardNameLabel.Position = UDim2.new(0, 8, 0, 14)
cardNameLabel.BackgroundTransparency = 1
cardNameLabel.TextColor3 = Color3.new(1, 1, 1)
cardNameLabel.Font = Enum.Font.GothamBlack
cardNameLabel.TextSize = 20
cardNameLabel.TextScaled = true
cardNameLabel.Text = "ROLLING..."
cardNameLabel.Parent = centerCard

local cardMetaLabel = Instance.new("TextLabel")
cardMetaLabel.Size = UDim2.new(1, -16, 0, 24)
cardMetaLabel.Position = UDim2.new(0, 8, 0, 48)
cardMetaLabel.BackgroundTransparency = 1
cardMetaLabel.TextColor3 = Color3.fromRGB(185, 200, 235)
cardMetaLabel.Font = Enum.Font.GothamBold
cardMetaLabel.TextSize = 14
cardMetaLabel.Text = ""
cardMetaLabel.Parent = centerCard

local cardTaglineLabel = Instance.new("TextLabel")
cardTaglineLabel.Size = UDim2.new(1, -24, 0, 90)
cardTaglineLabel.Position = UDim2.new(0, 12, 0, 84)
cardTaglineLabel.BackgroundTransparency = 1
cardTaglineLabel.TextColor3 = Color3.fromRGB(220, 228, 245)
cardTaglineLabel.Font = Enum.Font.GothamMedium
cardTaglineLabel.TextWrapped = true
cardTaglineLabel.TextSize = 14
cardTaglineLabel.Text = ""
cardTaglineLabel.Parent = centerCard

local statusPrompt = Instance.new("TextLabel")
statusPrompt.Size = UDim2.new(0, 420, 0, 26)
statusPrompt.Position = UDim2.new(0.5, -210, 0, 362)
statusPrompt.BackgroundTransparency = 1
statusPrompt.TextColor3 = Color3.fromRGB(255, 230, 110)
statusPrompt.Font = Enum.Font.GothamBold
statusPrompt.TextSize = 15
statusPrompt.Text = "GLOWING SLOTS = TOP 2 STATS!"
statusPrompt.Parent = matchFrame

-- Left Column (My 6 Stat Slots) & Right Column (Primary Opponent Slots + STEAL tags)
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
	btn.Text = "  " .. meta.Icon .. " " .. statKey .. " — [Select]"
	btn.Parent = matchFrame
	corner(btn, 8)
	mySlotStrokes[statKey] = stroke(btn, Color3.fromRGB(58, 70, 98), 2)
	mySlotButtons[statKey] = btn

	btn.Activated:Connect(function()
		if not currentDraftState then
			return
		end
		if currentDraftState.Phase == "LastChance" and not currentDraftState.MyExtraSpin then
			-- Shuffle swap mode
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
	oppBtn.Text = statKey .. " — Empty  "
	oppBtn.Parent = matchFrame
	corner(oppBtn, 8)
	stroke(oppBtn, Color3.fromRGB(90, 52, 72), 1.5)
	oppSlotButtons[statKey] = oppBtn

	oppBtn.Activated:Connect(function()
		local targetSeatId = oppBtn:GetAttribute("TargetSeatId")
		if type(targetSeatId) == "string" and targetSeatId ~= "" then
			Remotes.GetEvent("UsePowerup"):FireServer({
				Powerup = "Steal",
				TargetSeatId = targetSeatId,
				StatKey = statKey,
			})
		end
	end)
end

-- Contextual 3-Button Mobile Action Bar (Bottom of Match Frame)
local actionBar = Instance.new("Frame")
actionBar.Size = UDim2.new(0, 560, 0, 52)
actionBar.Position = UDim2.new(0.5, -280, 1, -66)
actionBar.BackgroundTransparency = 1
actionBar.Parent = matchFrame

local btnLeft = Instance.new("TextButton")
btnLeft.Size = UDim2.new(0, 170, 1, 0)
btnLeft.Position = UDim2.new(0, 0, 0, 0)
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
btnCenter.Text = "🎲 REROLL (29 R$)"
btnCenter.Parent = actionBar
corner(btnCenter, 12)

local btnRight = Instance.new("TextButton")
btnRight.Size = UDim2.new(0, 170, 1, 0)
btnRight.Position = UDim2.new(0, 390, 0, 0)
btnRight.BackgroundColor3 = Color3.fromRGB(228, 52, 72)
btnRight.TextColor3 = Color3.new(1, 1, 1)
btnRight.Font = Enum.Font.GothamBlack
btnRight.TextSize = 14
btnRight.Text = "🧲 STEAL (49 R$)"
btnRight.Parent = actionBar
corner(btnRight, 10)

-- Hints Popover (See Best 15 R$ | Reveal All 39 R$)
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

-- Caught in 4K / Clipped! Overlay (Clip-It Bazooka Safe Effect)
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

-- Optional 3D Tag-In Rig Spawner (uses ReplicatedStorage.StreamerRigs if populated by Builder)
local function spawnTagInCameoRig(streamerId: string, category: string, isWinner: boolean)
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

	local hum = clone:FindFirstChildOfClass("Humanoid")
	local animId = (GameConfig.SHARED_GAGS :: any)[category .. (if isWinner then "_Win" else "_Lose")]
	if hum and type(animId) == "string" and animId ~= "rbxassetid://0" then
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
		local anim = Instance.new("Animation")
		anim.AnimationId = animId
		local track = animator:LoadAnimation(anim)
		track:Play()
	end

	task.delay(GameConfig.TIMING.ClashCategorySeconds - 0.1, function()
		clone:Destroy()
	end)
end

local function renderDraftHud(state: any)
	currentDraftState = state
	if state.Phase == "Idle" then
		matchFrame.Visible = false
		matchBlur.Size = 0
		return
	end

	matchFrame.Visible = true
	matchBlur.Size = 14
	trendingBanner.Text = "🔥 TRENDING: " .. string.upper(state.TrendingCategory) .. " (2x PTS!)"
	timerLabel.Text = tostring(state.TimeRemaining)
	timerLabel.TextColor3 = if state.TimeRemaining <= 5 then Color3.fromRGB(255, 72, 72) else Color3.new(1, 1, 1)

	if state.Phase == "Queueing" then
		headerLabel.Text = "WAITING FOR PLAYERS... (AI IN " .. tostring(state.TimeRemaining) .. "s)"
		cardNameLabel.Text = "GET READY"
		cardMetaLabel.Text = "Click Center Button to Start AI Now"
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

	-- Update My 6 Stat Slots + Top-2 Glowing Tells!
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
		local isTrending = (statKey == state.TrendingCategory)
		local trendTag = if isTrending then " 🔥2x" else ""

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

	-- Update Opponent Slots + STEAL / SHIELDED badges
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

	-- Contextual 3-Button Mobile Bar (respects ArePaidRandomItemsRestricted!)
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
		if freeSteals + creditSteals > 0 then
			btnRight.Text = string.format("🧲 STEAL (FREE x%d)", freeSteals + creditSteals)
		else
			btnRight.Text = "🧲 STEAL (49 R$)"
		end

	elseif state.Phase == "LastChance" then
		headerLabel.Text = "⚡ LAST CHANCE BEFORE SHOWDOWN!"
		hintsPopover.Visible = false
		btnLeft.Visible = true
		btnLeft.Text = "🔀 SHUFFLE (29 R$)"

		if not restricted then
			btnCenter.Visible = true
			btnCenter.Text = "➕ +1 SPIN (49 R$)"
		else
			btnCenter.Visible = false
		end

		btnRight.Visible = true
		btnRight.Text = "▶ READY!"
	end
end

-- Button Actions
quick1v1Btn.Activated:Connect(function()
	Remotes.GetEvent("TableAction"):FireServer({ Action = "QuickJoin1v1" })
end)
quick4PBtn.Activated:Connect(function()
	Remotes.GetEvent("TableAction"):FireServer({ Action = "QuickJoin4P" })
end)

btnLeft.Activated:Connect(function()
	if not currentDraftState then
		return
	end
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
	if currentDraftState.Phase == "LastChance" then
		Remotes.GetEvent("TableAction"):FireServer({ Action = "ReadyShowdown" })
	elseif currentDraftState.Phase == "Drafting" then
		showToast("Tap any red 🧲 STEAL slot on the right board!")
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
end)

Remotes.GetEvent("DraftStateUpdate").OnClientEvent:Connect(function(state)
	-- Reset single-card hints when card changes
	bestCategoryHint = nil
	revealedStatsForCurrent = nil
	renderDraftHud(state)
end)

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
	actionBar.Visible = false
	headerLabel.Text = "⚡ SHOWDOWN!"

	task.spawn(function()
		local runningPts: { [string]: number } = {}
		for _, step in ipairs(result.Steps) do
			local multTag = if step.IsTrending then " (🔥 2x PTS!)" else ""
			trendingBanner.Text = "CLASHING: " .. string.upper(step.Category) .. multTag

			local lines = {}
			for _, entry in ipairs(step.Entries) do
				runningPts[entry.SeatId] = (runningPts[entry.SeatId] or 0) + entry.PointsAwarded
				local pub = StreamerPublicConfig.ROSTER[entry.StreamerId]
				local sName = if pub then pub.DisplayName else entry.StreamerId
				local syn = if #entry.SynergyTags > 0 then (" [" .. table.concat(entry.SynergyTags, ", ") .. "]") else ""
				table.insert(lines, string.format("%s: %d (+%.1f pts)%s", sName, entry.EffectiveStat, entry.PointsAwarded, syn))

				local isWinner = table.find(step.WinningSeatIds, entry.SeatId) ~= nil
				spawnTagInCameoRig(entry.StreamerId, step.Category, isWinner)
			end

			cardNameLabel.Text = step.Category
			cardMetaLabel.Text = if step.IsTrending then "🔥 DOUBLE POINTS!" else "1 PT TO WINNER"
			cardTaglineLabel.Text = table.concat(lines, "\n")
			task.wait(GameConfig.TIMING.ClashCategorySeconds)
		end

		local winner = result.Standings[1]
		headerLabel.Text = string.format("🏆 WINNER: %s (%.1f PTS | AVG %.1f)", winner.DisplayName, winner.TotalPoints, winner.AvgScore)
		task.wait(1.4)
		actionBar.Visible = true
		matchFrame.Visible = false
		matchBlur.Size = 0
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
