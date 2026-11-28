--!strict
-- Complete Table & 6-Spin Draft State Machine (1v1 + 4P FFA):
-- - 3s (1v1) / 8s (4P) AI Bot backfill + AFK auto-slot + mid-match disconnect bot takeover
-- - Round-1 2x TRENDING category reveal
-- - Hidden server stats + randomized Top-2 Glowing Stat Tells
-- - Match-1 Mythic Pity + 2-Loss Epic+ Comeback Pity
-- - Swap + Steal Shield + Victim +1 Free Reroll Consolation
-- - 6s Last-Chance Window (Shuffle & +1 Extra Spin) + Free Boss Bot Streak Redemption

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local OddsCalculator = require(ReplicatedStorage.Shared.OddsCalculator)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StreamerPublicConfig = require(ReplicatedStorage.Shared.StreamerPublicConfig)
local StreamerSecretStats = require(ServerStorage.Private.StreamerSecretStats)

local BattleService = require(script.Parent.BattleService)
local ComplianceAndAnalytics = require(script.Parent.ComplianceAndAnalytics)
local DataService = require(script.Parent.DataService)
local MonetizationService = require(script.Parent.MonetizationService)
local RateLimiter = require(script.Parent.RateLimiter)
local ShowdownService = require(script.Parent.ShowdownService)

local DraftAndTableService = {}

type SeatState = {
	SeatId: string,
	Player: Player?,
	DisplayName: string,
	IsBot: boolean,
	Slots: { [GameConfig.StatKey]: string },
	CurrentCardId: string?,
	IsCurrentCardNew: boolean,
	CurrentTopTwo: { GameConfig.StatKey }?,
	SelectedSlotThisRound: GameConfig.StatKey?,
	StealShielded: boolean,
	StealsUsedThisMatch: number,
	RevealAllActive: boolean,
	ShuffleUnlocked: boolean,
	ExtraSpinCardId: string?,
	ReadyForShowdown: boolean,
	BotSkill: string?, -- "Easy" | "Normal" | "Hard" (GameConfig.BOT_SKILL), bots only
}

type TableSession = {
	TableId: string,
	MaxSeats: number, -- 2 for 1v1, 4 for 4P FFA
	Phase: "Idle" | "Queueing" | "Trending" | "Drafting" | "LastChance" | "Showdown",
	Round: number,
	TimeRemaining: number,
	TrendingCategory: GameConfig.StatKey,
	IsRedemptionMatch: boolean,
	Seats: { SeatState },
	PendingStealIntent: { [number]: { TargetSeatId: string, StatKey: GameConfig.StatKey } },
	MutexLocked: boolean,
}

local tables: { [string]: TableSession } = {}
local playerTableMap: { [number]: string } = {}
local rng = Random.new()

local BOT_NAMES = { "ClipBot_99", "StreamSniperAI", "ChatMod_Bot", "SubGifterAI", "VibeCheckBot" }

local function buildLuckContext(player: Player?): OddsCalculator.PlayerLuckContext
	if not player then
		return {
			Has2xLuckPass = false,
			HasCollectorBonus = false,
			ComebackPityActive = false,
			FirstMatchPityActive = false,
		}
	end
	local profile = DataService.GetProfile(player)
	return {
		Has2xLuckPass = DataService.HasPass(player, "MythicLuck2x"),
		HasCollectorBonus = if profile then profile.HasCollectorLuck else false,
		ComebackPityActive = if profile
			then (profile.LossStreak >= GameConfig.PITY.ConsecutiveLossesForComeback)
			else false,
		FirstMatchPityActive = if profile then (profile.MatchesPlayed == 0) else false,
	}
end

local function rollStreamerForSeat(seat: SeatState, roundNum: number, excludeId: string?): string
	local ctx = buildLuckContext(seat.Player)
	local isFirstMatchMythic = ctx.FirstMatchPityActive
		and (roundNum == GameConfig.PITY.FirstMatchGuaranteedMythicRound)
	local isComebackRound = not isFirstMatchMythic
		and ctx.ComebackPityActive
		and (roundNum == GameConfig.PITY.ComebackGuaranteedRound)

	local rarity = OddsCalculator.RollRarity(rng, ctx, isComebackRound, isFirstMatchMythic)
	local pool = StreamerPublicConfig.GetIdsByRarity(rarity)
	if #pool == 0 then
		pool = StreamerPublicConfig.GetIdsByRarity("Common")
	end

	local chosen = pool[rng:NextInteger(1, #pool)]
	if excludeId and #pool > 1 and chosen == excludeId then
		for _, candidate in ipairs(pool) do
			if candidate ~= excludeId then
				chosen = candidate
				break
			end
		end
	end
	return chosen
end

local function getOpenSlots(seat: SeatState): { GameConfig.StatKey }
	local open = {}
	for _, key in ipairs(GameConfig.STAT_ORDER) do
		if not seat.Slots[key] then
			table.insert(open, key)
		end
	end
	return open
end

-- Roster-wide mean per stat, used by Hard bots to judge comparative advantage ("this card is unusually good at X").
local ROSTER_STAT_MEAN: { [string]: number } = {}
do
	local n = 0
	for _, stats in pairs(StreamerSecretStats.STATS) do
		n += 1
		for _, key in ipairs(GameConfig.STAT_ORDER) do
			ROSTER_STAT_MEAN[key] = (ROSTER_STAT_MEAN[key] or 0) + (stats :: any)[key]
		end
	end
	for _, key in ipairs(GameConfig.STAT_ORDER) do
		ROSTER_STAT_MEAN[key] /= math.max(n, 1)
	end
end

-- Best open slot for a card. `useAdvantage` scores (value - roster mean) instead of raw value.
local function bestOpenSlot(
	seat: SeatState,
	streamerId: string,
	trending: GameConfig.StatKey,
	useAdvantage: boolean
): GameConfig.StatKey
	local open = getOpenSlots(seat)
	local stats = StreamerSecretStats.GetStats(streamerId)
	local bestSlot = open[1]
	local bestVal = -math.huge
	for _, slotKey in ipairs(open) do
		local v = (stats :: any)[slotKey] :: number
		if useAdvantage then
			v -= ROSTER_STAT_MEAN[slotKey]
		end
		if slotKey == trending then
			v += 8
		end
		if v > bestVal then
			bestVal = v
			bestSlot = slotKey
		end
	end
	return bestSlot
end

-- Bot slot choice by skill level (GameConfig.BOT_SKILL): Easy / Normal / Hard.
local function chooseSmartBotSlot(seat: SeatState, streamerId: string, trending: GameConfig.StatKey): GameConfig.StatKey
	local skill = (GameConfig.BOT_SKILL :: any)[seat.BotSkill or GameConfig.BOT_SKILL.DefaultSkill]
		or GameConfig.BOT_SKILL.Normal
	if rng:NextNumber() < skill.BestPickChance then
		return bestOpenSlot(seat, streamerId, trending, skill.UsesBattleWeights)
	end
	local open = getOpenSlots(seat)
	return open[rng:NextInteger(1, #open)]
end

local function broadcastTableState(session: TableSession)
	for _, recipientSeat in ipairs(session.Seats) do
		if recipientSeat.Player then
			local publicSeats = {}
			for _, s in ipairs(session.Seats) do
				local isSelf = (s.SeatId == recipientSeat.SeatId)
				table.insert(publicSeats, {
					SeatId = s.SeatId,
					DisplayName = s.DisplayName,
					IsBot = s.IsBot,
					Slots = s.Slots,
					StealShielded = s.StealShielded,
					CurrentCardId = s.CurrentCardId,
					IsCurrentCardNew = if isSelf then s.IsCurrentCardNew else false,
					-- Top-2 Tells are sent ONLY to the card owner
					CurrentTopTwo = if isSelf then s.CurrentTopTwo else nil,
					SelectedSlotThisRound = if isSelf then s.SelectedSlotThisRound else nil,
					ShuffleUnlocked = if isSelf then s.ShuffleUnlocked else false,
					ExtraSpinCardId = if isSelf then s.ExtraSpinCardId else nil,
					ReadyForShowdown = s.ReadyForShowdown,
				})
			end

			Remotes.GetEvent("DraftStateUpdate"):FireClient(recipientSeat.Player, {
				TableId = session.TableId,
				MaxSeats = session.MaxSeats,
				Phase = session.Phase,
				Round = session.Round,
				TimeRemaining = session.TimeRemaining,
				TrendingCategory = session.TrendingCategory,
				Seats = publicSeats,
			})

			-- If player bought RevealAll for this match, privately send exact numbers for their current card
			if recipientSeat.RevealAllActive and recipientSeat.CurrentCardId then
				Remotes.GetEvent("PrivateStatReveal"):FireClient(recipientSeat.Player, {
					Type = "RevealAll",
					StreamerId = recipientSeat.CurrentCardId,
					Stats = StreamerSecretStats.GetStats(recipientSeat.CurrentCardId),
				})
			end
		end
	end
end

local function findSeatForPlayer(player: Player): (TableSession?, SeatState?)
	local tableId = playerTableMap[player.UserId]
	if not tableId then
		return nil, nil
	end
	local session = tables[tableId]
	if not session then
		return nil, nil
	end
	for _, s in ipairs(session.Seats) do
		if s.Player == player then
			return session, s
		end
	end
	return session, nil
end

-- Executes a STEAL (Swap + Steal Shield + Victim +1 Free Reroll Next Match) inside session mutex
local function executeStealSwap(
	session: TableSession,
	thiefSeat: SeatState,
	targetSeatId: string,
	statKey: GameConfig.StatKey
): boolean
	if session.MutexLocked or (session.Phase ~= "Drafting" and session.Phase ~= "LastChance") then
		return false
	end
	session.MutexLocked = true

	local targetSeat: SeatState? = nil
	for _, s in ipairs(session.Seats) do
		if s.SeatId == targetSeatId then
			targetSeat = s
			break
		end
	end

	if not targetSeat or targetSeat == thiefSeat or targetSeat.StealShielded then
		session.MutexLocked = false
		return false
	end

	local targetCard = targetSeat.Slots[statKey]
	if not targetCard then
		session.MutexLocked = false
		return false
	end

	-- Determine swap card from thief: either thief's existing locked card in statKey, or thief's current rolled card
	local thiefExisting = thiefSeat.Slots[statKey]
	if thiefExisting then
		thiefSeat.Slots[statKey] = targetCard
		targetSeat.Slots[statKey] = thiefExisting
	elseif thiefSeat.CurrentCardId then
		local givenCard = thiefSeat.CurrentCardId
		thiefSeat.Slots[statKey] = targetCard
		targetSeat.Slots[statKey] = givenCard
		thiefSeat.CurrentCardId = nil
		thiefSeat.SelectedSlotThisRound = statKey
	else
		session.MutexLocked = false
		return false
	end

	targetSeat.StealShielded = true
	thiefSeat.StealsUsedThisMatch += 1

	-- Victim Consolation: +1 Free Reroll Token for next match!
	if targetSeat.Player then
		local victimProfile = DataService.GetProfile(targetSeat.Player)
		if victimProfile then
			victimProfile.FreeTokens.Reroll += 1
			DataService.SyncToClient(targetSeat.Player)
		end
		Remotes.GetEvent("ToastNotification"):FireClient(targetSeat.Player, {
			Message = "🛡️ ROBBED by " .. thiefSeat.DisplayName .. "! Steal Shield Active + 1 FREE Reroll!",
		})
	end

	if thiefSeat.Player then
		DataService.MarkStreamerDiscovered(thiefSeat.Player, targetCard)
		DataService.SyncToClient(thiefSeat.Player)
	end

	session.MutexLocked = false
	broadcastTableState(session)
	return true
end

-- Consumes Free Token or Paid Credit first; otherwise returns false so caller prompts Robux purchase
local function tryConsumeFreeOrCredit(player: Player, powerupKey: string): boolean
	local profile = DataService.GetProfile(player)
	if not profile then
		return false
	end
	if powerupKey == "Reroll" and profile.FreeTokens.Reroll > 0 then
		profile.FreeTokens.Reroll -= 1
		DataService.SyncToClient(player)
		return true
	elseif powerupKey == "Steal" and profile.FreeTokens.Steal > 0 then
		profile.FreeTokens.Steal -= 1
		DataService.SyncToClient(player)
		return true
	end

	local credits: any = profile.PaidCredits
	if credits[powerupKey] and credits[powerupKey] > 0 then
		credits[powerupKey] -= 1
		DataService.SyncToClient(player)
		return true
	end
	return false
end

local function applyPowerupInMatch(player: Player, productKey: string): boolean
	local session, seat = findSeatForPlayer(player)
	if not session or not seat then
		return false
	end

	if productKey == "SeeBest" then
		if session.Phase ~= "Drafting" or not seat.CurrentCardId then
			return false
		end
		local bestCat = StreamerSecretStats.GetBestCategory(seat.CurrentCardId)
		Remotes.GetEvent("PrivateStatReveal"):FireClient(player, {
			Type = "SeeBest",
			StreamerId = seat.CurrentCardId,
			BestCategory = bestCat,
		})
		return true
	elseif productKey == "RevealAll" then
		if session.Phase ~= "Drafting" then
			return false
		end
		seat.RevealAllActive = true
		if seat.CurrentCardId then
			Remotes.GetEvent("PrivateStatReveal"):FireClient(player, {
				Type = "RevealAll",
				StreamerId = seat.CurrentCardId,
				Stats = StreamerSecretStats.GetStats(seat.CurrentCardId),
			})
		end
		return true
	elseif productKey == "Reroll" then
		if session.Phase ~= "Drafting" or not seat.CurrentCardId then
			return false
		end
		local newId = rollStreamerForSeat(seat, session.Round, seat.CurrentCardId)
		seat.CurrentCardId = newId
		seat.CurrentTopTwo = StreamerSecretStats.GetTopTwoTells(newId, rng)
		local isNew = DataService.MarkStreamerDiscovered(player, newId)
		seat.IsCurrentCardNew = isNew
		if isNew then
			DataService.SyncToClient(player)
		end
		broadcastTableState(session)
		return true
	elseif productKey == "Shuffle" then
		if session.Phase ~= "LastChance" and session.Phase ~= "Drafting" then
			return false
		end
		seat.ShuffleUnlocked = true
		broadcastTableState(session)
		return true
	elseif productKey == "ExtraSpin" then
		if session.Phase ~= "LastChance" or seat.ExtraSpinCardId ~= nil then
			return false
		end
		local bonusId = rollStreamerForSeat(seat, 7, nil)
		seat.ExtraSpinCardId = bonusId
		session.TimeRemaining = math.max(session.TimeRemaining, GameConfig.TIMING.ExtraSpinPickSeconds)
		DataService.MarkStreamerDiscovered(player, bonusId)
		DataService.SyncToClient(player)
		broadcastTableState(session)
		return true
	elseif productKey == "Steal" then
		local intent = session.PendingStealIntent[player.UserId]
		if not intent then
			return false
		end
		session.PendingStealIntent[player.UserId] = nil
		return executeStealSwap(session, seat, intent.TargetSeatId, intent.StatKey)
	end

	return false
end

local function runMatchLoop(session: TableSession)
	-- Fill remaining open seats with AI Bots. Skill: Hard for Redemption, Easy if any human is on match 1.
	local botSkill = GameConfig.BOT_SKILL.DefaultSkill
	if session.IsRedemptionMatch then
		botSkill = GameConfig.BOT_SKILL.RedemptionSkill
	else
		for _, s in ipairs(session.Seats) do
			local profile = if s.Player then DataService.GetProfile(s.Player) else nil
			if profile and profile.MatchesPlayed == 0 then
				botSkill = GameConfig.BOT_SKILL.FirstMatchSkill
				break
			end
		end
	end
	local botIndex = 1
	while #session.Seats < session.MaxSeats do
		local botName = if session.IsRedemptionMatch
			then "RedemptionBoss_AI"
			else BOT_NAMES[((botIndex - 1) % #BOT_NAMES) + 1]
		table.insert(session.Seats, {
			SeatId = "BOT_" .. tostring(botIndex),
			Player = nil,
			DisplayName = botName,
			IsBot = true,
			Slots = {},
			CurrentCardId = nil,
			IsCurrentCardNew = false,
			CurrentTopTwo = nil,
			SelectedSlotThisRound = nil,
			StealShielded = false,
			StealsUsedThisMatch = 0,
			RevealAllActive = false,
			ShuffleUnlocked = false,
			ExtraSpinCardId = nil,
			ReadyForShowdown = false,
			BotSkill = botSkill,
		})
		botIndex += 1
	end

	-- Phase 1: Announce 2x TRENDING Category (2s)
	session.Phase = "Trending"
	session.TrendingCategory = GameConfig.STAT_ORDER[rng:NextInteger(1, #GameConfig.STAT_ORDER)]
	session.TimeRemaining = GameConfig.TIMING.TrendingRevealSeconds
	broadcastTableState(session)
	task.wait(GameConfig.TIMING.TrendingRevealSeconds)

	-- Phase 2: 6 Simultaneous Spin Rounds (15s shared clock, auto-advances early when all humans pick)
	session.Phase = "Drafting"
	for roundNum = 1, 6 do
		session.Round = roundNum
		session.TimeRemaining = GameConfig.TIMING.RoundDraftSeconds

		for _, seat in ipairs(session.Seats) do
			-- Only roll if seat hasn't already filled a slot via swap
			if #getOpenSlots(seat) > (6 - roundNum) then
				local rolled = rollStreamerForSeat(seat, roundNum, nil)
				seat.CurrentCardId = rolled
				seat.IsCurrentCardNew = false
				seat.CurrentTopTwo = StreamerSecretStats.GetTopTwoTells(rolled, rng)
				seat.SelectedSlotThisRound = nil
				if seat.Player then
					local isNew = DataService.MarkStreamerDiscovered(seat.Player, rolled)
					seat.IsCurrentCardNew = isNew
					DataService.SyncToClient(seat.Player)
				else
					seat.SelectedSlotThisRound = chooseSmartBotSlot(seat, rolled, session.TrendingCategory)
				end
			end
		end

		broadcastTableState(session)

		while session.TimeRemaining > 0 do
			local allHumansSelected = true
			for _, seat in ipairs(session.Seats) do
				if not seat.IsBot and seat.CurrentCardId and not seat.SelectedSlotThisRound then
					allHumansSelected = false
					break
				end
			end
			if allHumansSelected then
				break
			end
			task.wait(1)
			session.TimeRemaining -= 1
			broadcastTableState(session)
		end

		-- Lock slots. Timeout / AFK auto-picks the card's best open slot so the table never stalls
		-- and an AFK player is not punished with a random placement.
		for _, seat in ipairs(session.Seats) do
			if seat.CurrentCardId then
				local chosen = seat.SelectedSlotThisRound
				local finalSlot: string = if chosen and not seat.Slots[chosen]
					then chosen
					else bestOpenSlot(seat, seat.CurrentCardId, session.TrendingCategory, false)
				seat.Slots[finalSlot] = seat.CurrentCardId
				seat.CurrentCardId = nil
				seat.CurrentTopTwo = nil
				seat.SelectedSlotThisRound = nil
			end
		end
	end

	-- Phase 3: 6-Second "Last Chance" Window (Shuffle & +1 Extra Spin)
	session.Phase = "LastChance"
	session.TimeRemaining = GameConfig.TIMING.LastChanceWindowSeconds
	broadcastTableState(session)

	while session.TimeRemaining > 0 do
		local allReady = true
		for _, seat in ipairs(session.Seats) do
			if not seat.IsBot and not seat.ReadyForShowdown then
				allReady = false
				break
			end
		end
		if allReady then
			break
		end
		task.wait(1)
		session.TimeRemaining -= 1
		broadcastTableState(session)
	end

	-- Phase 4: Hybrid Clash Showdown & Scoring
	session.Phase = "Showdown"
	local boardInputs: { BattleService.BattleBoardInput } = {}
	for _, seat in ipairs(session.Seats) do
		table.insert(boardInputs, {
			SeatId = seat.SeatId,
			DisplayName = seat.DisplayName,
			IsBot = seat.IsBot,
			Slots = seat.Slots,
			StealShielded = seat.StealShielded,
		})
	end

	local result: any
	local showdownSeconds: number
	if GameConfig.BATTLE_MODE == "ArenaAutoBattle" then
		result = BattleService.ResolveMatch(boardInputs, session.TrendingCategory)
		local anim = GameConfig.ANIM
		local eventSeconds = math.min(#result.Battle.Events * anim.BattleEventSeconds, anim.BattleMaxPlaybackSeconds)
		showdownSeconds = anim.BattleIntroSeconds
			+ #GameConfig.STAT_ORDER * anim.BattleStatRevealSeconds
			+ eventSeconds
			+ 2.5
	else
		result = ShowdownService.ResolveMatch(boardInputs, session.TrendingCategory)
		showdownSeconds = #GameConfig.STAT_ORDER * GameConfig.TIMING.ClashCategorySeconds + 1.5
	end

	for _, seat in ipairs(session.Seats) do
		if seat.Player then
			Remotes.GetEvent("ShowdownSequence"):FireClient(seat.Player, result)
		end
	end

	task.wait(showdownSeconds)

	-- Phase 5: Payouts, Trophies, Free Steal Milestones & Streak Redemption Check
	local isFFA = (session.MaxSeats == 4)
	for _, standing in ipairs(result.Standings) do
		for _, seat in ipairs(session.Seats) do
			if seat.SeatId == standing.SeatId and seat.Player then
				local player = seat.Player
				local profile = DataService.GetProfile(player)
				if profile then
					profile.MatchesPlayed += 1
					ComplianceAndAnalytics.LogOnboardingStep(player, "3_FirstMatchCompleted")

					local mult = DataService.GetCashMultiplier(player, profile)
					if standing.Placement == 1 then
						local baseCash = if isFFA
							then GameConfig.REWARDS.Match4P_CashByPlace[1]
							else GameConfig.REWARDS.Match1v1WinCash
						local trophies = if isFFA
							then GameConfig.REWARDS.Match4P_TrophiesByPlace[1]
							else GameConfig.REWARDS.Match1v1WinTrophies
						profile.Cash += math.round(baseCash * mult)
						profile.Trophies += trophies
						profile.Wins += 1
						profile.LossStreak = 0

						if session.IsRedemptionMatch and profile.PendingBrokenStreak > 0 then
							profile.WinStreak = profile.PendingBrokenStreak
							profile.PendingBrokenStreak = 0
							profile.RedemptionUsedThisRun = true
						else
							profile.WinStreak += 1
						end

						if profile.WinStreak > profile.BestStreak then
							profile.BestStreak = profile.WinStreak
						end

						-- Earnable Free Steal Token every 3-win streak!
						if
							profile.WinStreak > 0 and (profile.WinStreak % GameConfig.PITY.FreeStealEveryNStreak == 0)
						then
							if profile.FreeTokens.Steal < GameConfig.PITY.MaxHeldFreeStealTokens then
								profile.FreeTokens.Steal += 1
								Remotes.GetEvent("ToastNotification"):FireClient(player, {
									Message = "🔥 "
										.. tostring(profile.WinStreak)
										.. "-Streak! Earned +1 FREE STEAL Token!",
								})
							end
						end

						if profile.Wins == 1 then
							ComplianceAndAnalytics.LogOnboardingStep(player, "4_FirstMatchWon")
						elseif profile.Wins == 10 then
							ComplianceAndAnalytics.LogOnboardingStep(player, "5_Reached10Wins")
						end
					elseif isFFA and standing.Placement == 2 then
						-- 2nd Place in 4P FFA preserves WinStreak!
						profile.Cash += math.round(GameConfig.REWARDS.Match4P_CashByPlace[2] * mult)
						profile.Trophies += GameConfig.REWARDS.Match4P_TrophiesByPlace[2]
						profile.LossStreak = 0
					else
						-- Loss handling & softer Save Streak / Free Bot Redemption offer
						local baseCash = if isFFA
							then (GameConfig.REWARDS.Match4P_CashByPlace[standing.Placement] or 40)
							else GameConfig.REWARDS.Match1v1LossCash
						profile.Cash += math.round(baseCash * mult)
						profile.LossStreak += 1

						if profile.WinStreak >= 5 then
							profile.PendingBrokenStreak = profile.WinStreak
							profile.WinStreak = 0
							Remotes.GetEvent("ToastNotification"):FireClient(player, {
								Message = "💔 Streak at risk ("
									.. tostring(profile.PendingBrokenStreak)
									.. ")! Beat Redemption Bot FREE or Instant Restore!",
							})
						else
							profile.WinStreak = 0
							profile.RedemptionUsedThisRun = false
							profile.PendingBrokenStreak = 0
						end
					end

					DataService.SyncToClient(player)
				end
			end
		end
	end

	-- Cleanup table session
	for _, seat in ipairs(session.Seats) do
		if seat.Player then
			playerTableMap[seat.Player.UserId] = nil
		end
	end
	session.Seats = {}
	session.Phase = "Idle"
	session.Round = 0
	session.IsRedemptionMatch = false
end

function DraftAndTableService.CreateTable(tableId: string, maxSeats: number)
	tables[tableId] = {
		TableId = tableId,
		MaxSeats = maxSeats,
		Phase = "Idle",
		Round = 0,
		TimeRemaining = 0,
		TrendingCategory = "Popularity",
		IsRedemptionMatch = false,
		Seats = {},
		PendingStealIntent = {},
		MutexLocked = false,
	}
end

function DraftAndTableService.SeatPlayer(player: Player, tableId: string, isRedemptionMatch: boolean?)
	if playerTableMap[player.UserId] then
		return
	end
	local session = tables[tableId]
	if not session or (session.Phase ~= "Idle" and session.Phase ~= "Queueing") then
		return
	end
	if #session.Seats >= session.MaxSeats then
		return
	end

	playerTableMap[player.UserId] = tableId
	ComplianceAndAnalytics.LogOnboardingStep(player, "2_SeatedAtTable")

	table.insert(session.Seats, {
		SeatId = tostring(player.UserId),
		Player = player,
		DisplayName = player.DisplayName,
		IsBot = false,
		Slots = {},
		CurrentCardId = nil,
		IsCurrentCardNew = false,
		CurrentTopTwo = nil,
		SelectedSlotThisRound = nil,
		StealShielded = false,
		StealsUsedThisMatch = 0,
		RevealAllActive = false,
		ShuffleUnlocked = false,
		ExtraSpinCardId = nil,
		ReadyForShowdown = false,
	})

	if isRedemptionMatch then
		session.IsRedemptionMatch = true
		session.Phase = "Queueing"
		task.spawn(runMatchLoop, session)
		return
	end

	if session.Phase == "Idle" then
		session.Phase = "Queueing"
		local waitSecs = if session.MaxSeats == 2
			then GameConfig.TIMING.BotBackfill1v1Seconds
			else GameConfig.TIMING.BotBackfill4PSeconds
		session.TimeRemaining = waitSecs
		broadcastTableState(session)

		task.spawn(function()
			while
				(session.Phase :: string) == "Queueing"
				and session.TimeRemaining > 0
				and #session.Seats < session.MaxSeats
			do
				task.wait(1)
				session.TimeRemaining -= 1
				broadcastTableState(session)
			end
			if (session.Phase :: string) == "Queueing" and #session.Seats > 0 then
				runMatchLoop(session)
			end
		end)
	else
		broadcastTableState(session)
	end
end

function DraftAndTableService.HandleMidMatchDisconnect(player: Player)
	local session, seat = findSeatForPlayer(player)
	playerTableMap[player.UserId] = nil
	if not session or not seat then
		return
	end

	if session.Phase == "Queueing" then
		for idx, s in ipairs(session.Seats) do
			if s == seat then
				table.remove(session.Seats, idx)
				break
			end
		end
		if #session.Seats == 0 then
			session.Phase = "Idle"
		end
	else
		-- Seamless AI Bot takeover so remaining human players finish the match cleanly
		seat.Player = nil
		seat.IsBot = true
		seat.DisplayName = seat.DisplayName .. " (Bot)"
		seat.ReadyForShowdown = true
		if seat.CurrentCardId and not seat.SelectedSlotThisRound then
			seat.SelectedSlotThisRound = chooseSmartBotSlot(seat, seat.CurrentCardId, session.TrendingCategory)
		end
	end
end

function DraftAndTableService.Init()
	MonetizationService.RegisterMatchHandler(applyPowerupInMatch)
	local actionLimiter = RateLimiter.New(12, 1.5)
	local powerupLimiter = RateLimiter.New(6, 1.5)

	-- Create 6 default 1v1 tables + 3 default 4P FFA tables + virtual Redemption tables
	for i = 1, 6 do
		DraftAndTableService.CreateTable("Table_1v1_" .. tostring(i), 2)
	end
	for i = 1, 3 do
		DraftAndTableService.CreateTable("Table_4P_" .. tostring(i), 4)
	end

	Remotes.GetEvent("TableAction").OnServerEvent:Connect(function(player, payload)
		if not actionLimiter:Allow(player) or type(payload) ~= "table" then
			return
		end
		local action = payload.Action

		if action == "QuickJoin1v1" then
			for i = 1, 6 do
				local id = "Table_1v1_" .. tostring(i)
				if tables[id].Phase == "Queueing" or tables[id].Phase == "Idle" then
					DraftAndTableService.SeatPlayer(player, id, false)
					break
				end
			end
		elseif action == "QuickJoin4P" then
			for i = 1, 3 do
				local id = "Table_4P_" .. tostring(i)
				if tables[id].Phase == "Queueing" or tables[id].Phase == "Idle" then
					DraftAndTableService.SeatPlayer(player, id, false)
					break
				end
			end
		elseif action == "PlayAINow" then
			local session = findSeatForPlayer(player)
			if session and session.Phase == "Queueing" then
				session.TimeRemaining = 0
			end
		elseif action == "SelectSlot" then
			local session, seat = findSeatForPlayer(player)
			local slotKey = payload.StatKey :: GameConfig.StatKey
			if not session or not seat or not table.find(GameConfig.STAT_ORDER, slotKey) then
				return
			end
			if session.Phase == "Drafting" and seat.CurrentCardId and not seat.Slots[slotKey] then
				seat.SelectedSlotThisRound = slotKey
				broadcastTableState(session)
			elseif session.Phase == "LastChance" and seat.ExtraSpinCardId then
				-- Overwrite chosen slot with +1 Extra Spin bonus streamer
				seat.Slots[slotKey] = seat.ExtraSpinCardId
				seat.ExtraSpinCardId = nil
				broadcastTableState(session)
			end
		elseif action == "SwapSlots" then
			local session, seat = findSeatForPlayer(player)
			local slotA = payload.SlotA :: GameConfig.StatKey
			local slotB = payload.SlotB :: GameConfig.StatKey
			if session and seat and seat.ShuffleUnlocked and seat.Slots[slotA] and seat.Slots[slotB] then
				seat.Slots[slotA], seat.Slots[slotB] = seat.Slots[slotB], seat.Slots[slotA]
				broadcastTableState(session)
			end
		elseif action == "ReadyShowdown" then
			local session, seat = findSeatForPlayer(player)
			if session and seat and session.Phase == "LastChance" then
				seat.ReadyForShowdown = true
				broadcastTableState(session)
			end
		elseif action == "StreakChoice" then
			local profile = DataService.GetProfile(player)
			if not profile or profile.PendingBrokenStreak < 5 then
				return
			end
			if payload.Choice == "FreeBotRedemption" and not profile.RedemptionUsedThisRun then
				local redId = "Redemption_" .. tostring(player.UserId)
				DraftAndTableService.CreateTable(redId, 2)
				DraftAndTableService.SeatPlayer(player, redId, true)
			elseif payload.Choice == "PaidRestore" then
				local s = profile.PendingBrokenStreak
				local tier = if s >= 25
					then "SaveStreakTier3"
					elseif s >= 10 then "SaveStreakTier2"
					else "SaveStreakTier1"
				MonetizationService.PromptPowerupPurchase(player, tier)
			end
		end
	end)

	Remotes.GetEvent("UsePowerup").OnServerEvent:Connect(function(player, payload)
		if not powerupLimiter:Allow(player) or type(payload) ~= "table" or type(payload.Powerup) ~= "string" then
			return
		end
		local powerup = payload.Powerup
		local session, seat = findSeatForPlayer(player)
		if not session or not seat then
			return
		end

		if powerup == "Steal" then
			if type(payload.TargetSeatId) ~= "string" or not table.find(GameConfig.STAT_ORDER, payload.StatKey) then
				return
			end
			session.PendingStealIntent[player.UserId] = {
				TargetSeatId = payload.TargetSeatId,
				StatKey = payload.StatKey,
			}
		end

		if tryConsumeFreeOrCredit(player, powerup) then
			local ok = applyPowerupInMatch(player, powerup)
			if not ok then
				-- Refund token/credit if state shifted before execution
				local p = DataService.GetProfile(player)
				if p and (p.PaidCredits :: any)[powerup] ~= nil then
					(p.PaidCredits :: any)[powerup] += 1
					DataService.SyncToClient(player)
				end
			end
		else
			MonetizationService.PromptPowerupPurchase(player, powerup)
		end
	end)

	Players.PlayerRemoving:Connect(DraftAndTableService.HandleMidMatchDisconnect)
end

return DraftAndTableService
