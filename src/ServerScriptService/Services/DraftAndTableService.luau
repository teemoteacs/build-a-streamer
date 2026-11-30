--!strict
-- Tables, matchmaking, draft and battle (server authority).
--
-- Flow per table:  Idle → Queueing (countdown, bot backfill / "needs an opponent" invite)
--   → Drafting (6 spins: each card's identity is revealed but its stats stay hidden until the showdown; the player
--     locks the card into ONE empty stat slot. Power-ups: REVEAL ALL, SEE BEST, REROLL, SWAP, SHUFFLE)
--   → LastChance (SWAP / SHUFFLE / STEAL, READY) → Battle (mode) → payouts → Idle.
-- Battle modes (per table):  "StatShowdown"    stat rows revealed one by one, highest average score wins
--                            "PickShowdown"    legacy pick-a-stat rounds, first to 3 (ShowdownRules)
--                            "ArenaAutoBattle" seeded HP auto-battle (BattleService)
-- Power-ups run on tokens: bought in cheap Robux packs or earned (starter tokens, quests, Win Road, streaks).
-- Disconnects become bots so the remaining players always finish.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local OddsCalculator = require(ReplicatedStorage.Shared.OddsCalculator)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShowdownRules = require(ReplicatedStorage.Shared.ShowdownRules)
local StreamerPublicConfig = require(ReplicatedStorage.Shared.StreamerPublicConfig)
local StreamerSecretStats = require(ServerStorage.Private.StreamerSecretStats)

local BattleService = require(script.Parent.BattleService)
local ComplianceAndAnalytics = require(script.Parent.ComplianceAndAnalytics)
local DataService = require(script.Parent.DataService)
local ProgressionService = require(script.Parent.ProgressionService)
local RateLimiter = require(script.Parent.RateLimiter)
local RosterService = require(script.Parent.RosterService)
local ShowdownService = require(script.Parent.ShowdownService)

local DraftAndTableService = {}

type StatMap = { [string]: number }
type SlotCard = { Id: string, Stats: StatMap }

type SeatState = {
	SeatId: string,
	Player: Player?,
	UserId: number,
	DisplayName: string,
	IsBot: boolean,
	MainId: string,
	SlotCards: { [string]: SlotCard }, -- StatKey -> card that fills it
	CurrentCard: SlotCard?,
	IsCurrentCardNew: boolean,
	SelectedSlotThisRound: string?,
	StealShielded: boolean,
	FreeRerollsLeft: number,
	FreeSwapsLeft: number,
	FreeRevealsLeft: number,
	FreeBestLeft: number,
	CardRevealed: boolean, -- REVEAL ALL used on the current card: its six numbers go to this player only
	BestSlotHint: string?, -- SEE BEST used on the current card
	CardSerial: number, -- bumps on every new card (lets the client spot rerolls without seeing stats)
	ReadyForShowdown: boolean,
	BotSkill: string?,
	Forfeited: boolean,
}

type Phase = "Idle" | "Queueing" | "Trending" | "Drafting" | "LastChance" | "Battle" | "Results"

type TableSession = {
	TableId: string,
	MaxSeats: number,
	Mode: string,
	Area: string, -- "Plaza" | "Rooftop" | "Virtual"
	Phase: Phase,
	Round: number,
	TimeRemaining: number,
	TrendingCategory: string,
	IsRedemptionMatch: boolean,
	Seats: { SeatState },
	Chairs: { Seat },
	Showdown: ShowdownRules.State?,
	PickDeadline: number,
	PendingPick: string?,
	MatchToken: number,
}

local tables: { [string]: TableSession } = {}
local tableOrder: { string } = {}
local playerTableMap: { [number]: string } = {}
local changeListeners: { (tableId: string) -> () } = {}
local rng = Random.new()

local BOT_NAMES = { "ClipBot_99", "StreamSniperAI", "ChatMod_Bot", "SubGifterAI", "VibeCheckBot", "LagSwitch_AI" }

---------------------------------------------------------------------------------------------------- helpers
local function notifyChanged(session: TableSession)
	for _, cb in ipairs(changeListeners) do
		task.spawn(cb, session.TableId)
	end
end

local function slotValue(seat: SeatState, stat: string): number
	local card = seat.SlotCards[stat]
	return if card then (card.Stats[stat] or 0) else 0
end

local function slotIds(seat: SeatState): { [string]: string }
	local out = {}
	for stat, card in pairs(seat.SlotCards) do
		out[stat] = card.Id
	end
	return out
end

local function slotValues(seat: SeatState): { [string]: number }
	local out = {}
	for stat in pairs(seat.SlotCards) do
		out[stat] = slotValue(seat, stat)
	end
	return out
end

local function getOpenSlots(seat: SeatState): { string }
	local open = {}
	for _, stat in ipairs(GameConfig.STAT_ORDER) do
		if not seat.SlotCards[stat] then
			table.insert(open, stat)
		end
	end
	return open
end

-- Best empty slot for a card: the biggest value, with a small boost for the trending stat.
local function bestOpenSlot(seat: SeatState, card: SlotCard, trending: string): string
	local open = getOpenSlots(seat)
	local best = open[1]
	local bestScore = -math.huge
	for _, stat in ipairs(open) do
		local score = (card.Stats[stat] or 0) + (if stat == trending then 6 else 0)
		if score > bestScore then
			bestScore = score
			best = stat
		end
	end
	return best
end

local function chooseBotSlot(seat: SeatState, card: SlotCard, trending: string): string
	local skill = (GameConfig.BOT_SKILL :: any)[seat.BotSkill or GameConfig.BOT_SKILL.DefaultSkill]
	if rng:NextNumber() < skill.BestPickChance then
		return bestOpenSlot(seat, card, trending)
	end
	local open = getOpenSlots(seat)
	return open[rng:NextInteger(1, #open)]
end

local function newSeat(player: Player?, seatId: string, displayName: string, botSkill: string?): SeatState
	local main = ""
	if player then
		local profile = DataService.GetProfile(player)
		main = if profile then profile.EquippedMain else ""
	else
		local ids = StreamerPublicConfig.GetIdsByRarity("Common")
		main = ids[rng:NextInteger(1, #ids)]
	end
	return {
		SeatId = seatId,
		Player = player,
		UserId = if player then player.UserId else 0,
		DisplayName = displayName,
		IsBot = player == nil,
		MainId = main,
		SlotCards = {},
		CurrentCard = nil,
		IsCurrentCardNew = false,
		SelectedSlotThisRound = nil,
		StealShielded = false,
		FreeRerollsLeft = GameConfig.POWERUPS.Reroll.FreePerMatch,
		FreeSwapsLeft = GameConfig.POWERUPS.Swap.FreePerMatch,
		FreeRevealsLeft = GameConfig.POWERUPS.Reveal.FreePerMatch,
		FreeBestLeft = GameConfig.POWERUPS.SeeBest.FreePerMatch,
		CardRevealed = false,
		BestSlotHint = nil,
		CardSerial = 0,
		ReadyForShowdown = false,
		BotSkill = botSkill,
		Forfeited = false,
	}
end

local function findSeatForPlayer(player: Player): (TableSession?, SeatState?)
	local tableId = playerTableMap[player.UserId]
	local session = if tableId then tables[tableId] else nil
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

local function powerupCounts(seat: SeatState): { [string]: number }
	local profile = if seat.Player then DataService.GetProfile(seat.Player) else nil
	local tokens: any = if profile then profile.FreeTokens else {}
	local function t(k: string): number
		return tonumber(tokens[k]) or 0
	end
	return {
		Reroll = seat.FreeRerollsLeft + t("Reroll"),
		Swap = seat.FreeSwapsLeft + t("Swap"),
		Steal = t("Steal"),
		Reveal = seat.FreeRevealsLeft + t("Reveal"),
		SeeBest = seat.FreeBestLeft + t("SeeBest"),
		Shuffle = t("Shuffle"),
	}
end

---------------------------------------------------------------------------------------------------- chairs
-- Equipped chair cosmetics restyle the table chair you sit in; restored when the table resets.
local function styleChair(chair: Seat, styleId: string?)
	local style = if styleId then (GameConfig.CHAIR_STYLES :: any)[styleId] else nil
	local parts: { BasePart } = { chair }
	for _, d in ipairs(chair:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	for _, p in ipairs(parts) do
		if p:GetAttribute("OrigColor") == nil then
			p:SetAttribute("OrigColor", p.Color)
			p:SetAttribute("OrigMaterial", p.Material.Name)
		end
		if p:GetAttribute("IB_NoStyle") then
			continue -- wheels, metal frame, arm pads keep their look
		elseif style then
			if p.Name == "BackStripe" or p:GetAttribute("IB_Accent") then
				p.Color = style.Accent
			else
				p.Color = style.Color
				p.Material = style.Material
			end
		else
			p.Color = p:GetAttribute("OrigColor") :: Color3
			p.Material = (Enum.Material :: any)[p:GetAttribute("OrigMaterial")]
		end
	end
end

local function sitInChair(session: TableSession, player: Player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local profile = DataService.GetProfile(player)
	local styleId = if profile then profile.EquippedChair else nil
	if hum.SeatPart and table.find(session.Chairs, hum.SeatPart :: Seat) then
		styleChair(hum.SeatPart :: Seat, styleId) -- walked into the chair themselves
		return
	end
	if hum.Sit then
		return
	end
	for _, chair in ipairs(session.Chairs) do
		if not chair.Occupant and not chair.Disabled then
			chair:Sit(hum)
			styleChair(chair, styleId)
			return
		end
	end
end

-- Humanoids are client-owned, so `Sit = false` alone can bounce back. Destroy the weld, step the avatar off the
-- chair (seats re-sit on touch) and remember when, so a bounce-back sit doesn't auto-queue a new match.
local recentlyStood: { [number]: number } = {}
local function standUp(player: Player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seatPart = hum and hum.SeatPart
	recentlyStood[player.UserId] = os.clock()
	if hum and seatPart then
		local weld = seatPart:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		hum.Sit = false
		if char then
			char:PivotTo(seatPart.CFrame * CFrame.new(0, 3, 7)) -- step well clear of the chair so you don't land back on it
		end
	end
end

---------------------------------------------------------------------------------------------------- broadcast
-- Stats stay secret during the draft: clients only learn who was rolled. Numbers come out at the showdown
-- (or for your own current card after REVEAL ALL).
local function publicCard(card: SlotCard?, serial: number): any
	if not card then
		return nil
	end
	return { Id = card.Id, Serial = serial }
end

local function broadcastTableState(session: TableSession)
	local publicSeats = {}
	for _, s in ipairs(session.Seats) do
		local slots = {}
		for stat, card in pairs(s.SlotCards) do
			slots[stat] = { Id = card.Id }
		end
		table.insert(publicSeats, {
			SeatId = s.SeatId,
			UserId = s.UserId,
			DisplayName = s.DisplayName,
			IsBot = s.IsBot,
			MainId = s.MainId,
			Slots = slots,
			CurrentCard = publicCard(s.CurrentCard, s.CardSerial),
			HasPicked = s.SelectedSlotThisRound ~= nil,
			StealShielded = s.StealShielded,
			Ready = s.ReadyForShowdown,
		})
	end
	for _, recipient in ipairs(session.Seats) do
		if recipient.Player then
			Remotes.GetEvent("DraftStateUpdate"):FireClient(recipient.Player, {
				TableId = session.TableId,
				Mode = session.Mode,
				MaxSeats = session.MaxSeats,
				Phase = session.Phase,
				Round = session.Round,
				TimeRemaining = session.TimeRemaining,
				TrendingCategory = session.TrendingCategory,
				IsRedemption = session.IsRedemptionMatch,
				MySeatId = recipient.SeatId,
				IsCurrentCardNew = recipient.IsCurrentCardNew,
				SelectedSlot = recipient.SelectedSlotThisRound,
				Powerups = powerupCounts(recipient),
				MyCardStats = if recipient.CardRevealed and recipient.CurrentCard
					then recipient.CurrentCard.Stats
					else nil,
				MyBestSlot = if recipient.CurrentCard then recipient.BestSlotHint else nil,
				Seats = publicSeats,
			})
		end
	end
	notifyChanged(session)
end

local function sendLeftTable(player: Player)
	Remotes.GetEvent("DraftStateUpdate"):FireClient(player, { Phase = "Idle", Left = true })
end

---------------------------------------------------------------------------------------------------- rolling
local function rollCardForSeat(seat: SeatState, roundNum: number, excludeId: string?): SlotCard
	local ctx = RosterService.LuckContext(seat.Player)
	local isFirstMatchMythic = ctx.FirstMatchPityActive and roundNum == GameConfig.PITY.FirstMatchGuaranteedMythicRound
	local isComebackRound = not isFirstMatchMythic
		and ctx.ComebackPityActive
		and roundNum == GameConfig.PITY.ComebackGuaranteedRound
	local rarity = OddsCalculator.RollRarity(rng, ctx, isComebackRound, isFirstMatchMythic)
	-- never the same streamer twice on one board (nor the card being rerolled)
	local banned: { [string]: boolean } = {}
	for _, card in pairs(seat.SlotCards) do
		banned[card.Id] = true
	end
	if excludeId then
		banned[excludeId] = true
	end
	local id = RosterService.RollCharacterId(rng, rarity, banned)
	local stats = StreamerSecretStats.RollStats(id, rng)
	return { Id = id, Stats = stats :: any }
end

local function giveCard(seat: SeatState, card: SlotCard)
	seat.CurrentCard = card
	seat.SelectedSlotThisRound = nil
	seat.IsCurrentCardNew = false
	seat.CardRevealed = false
	seat.BestSlotHint = nil
	seat.CardSerial += 1
	if seat.Player then
		seat.IsCurrentCardNew = RosterService.RecordRoll(seat.Player, card.Id, card.Stats)
		DataService.SyncToClient(seat.Player)
	end
end

local function lockCurrentCard(session: TableSession, seat: SeatState)
	local card = seat.CurrentCard
	if not card then
		return
	end
	local chosen = seat.SelectedSlotThisRound
	-- Timed-out humans get a random open slot (stats are hidden, so auto-picking the best would be free info).
	local finalSlot = if chosen and not seat.SlotCards[chosen]
		then chosen
		elseif seat.IsBot then bestOpenSlot(seat, card, session.TrendingCategory)
		else (function()
			local open = getOpenSlots(seat)
			return open[rng:NextInteger(1, #open)]
		end)()
	seat.SlotCards[finalSlot] = card
	seat.CurrentCard = nil
	seat.SelectedSlotThisRound = nil
	if seat.Player and (card.Stats[finalSlot] or 0) >= 90 then
		ProgressionService.Track(seat.Player, "Locked90", 1)
	end
end

---------------------------------------------------------------------------------------------------- powerups
-- Per-match free charges first (config currently gives none), then the player's tokens (bought or earned).
local FREE_FIELD = {
	Reroll = "FreeRerollsLeft",
	Swap = "FreeSwapsLeft",
	Reveal = "FreeRevealsLeft",
	SeeBest = "FreeBestLeft",
}
local function consumePowerup(seat: SeatState, key: string): boolean
	local s = seat :: any
	local field = FREE_FIELD[key]
	if field and (s[field] or 0) > 0 then
		s[field] -= 1
		return true
	end
	local profile = if seat.Player then DataService.GetProfile(seat.Player) else nil
	local tokens = if profile then profile.FreeTokens :: any else nil
	if tokens and (tonumber(tokens[key]) or 0) > 0 then
		tokens[key] -= 1
		return true
	end
	return false
end

local function refundPowerup(seat: SeatState, key: string)
	local profile = if seat.Player then DataService.GetProfile(seat.Player) else nil
	if profile then
		local tokens = profile.FreeTokens :: any
		tokens[key] = (tonumber(tokens[key]) or 0) + 1
	end
end

local function outOfTokens(player: Player, label: string)
	DataService.Toast(player, "No " .. label .. " left! Grab more from the power-up button.", "Deny")
end

local function handlePowerup(player: Player, payload: any)
	local session, seat = findSeatForPlayer(player)
	if not session or not seat then
		return
	end
	local key = payload.Powerup
	if key == "Reveal" or key == "SeeBest" then
		if session.Phase ~= "Drafting" or not seat.CurrentCard or seat.SelectedSlotThisRound then
			return
		end
		if key == "Reveal" then
			if seat.CardRevealed then
				return
			end
			if not consumePowerup(seat, "Reveal") then
				outOfTokens(player, "Reveal All")
				return
			end
			seat.CardRevealed = true
		else
			if seat.BestSlotHint then
				return
			end
			if not consumePowerup(seat, "SeeBest") then
				outOfTokens(player, "See Best")
				return
			end
			seat.BestSlotHint = bestOpenSlot(seat, seat.CurrentCard, session.TrendingCategory)
		end
		broadcastTableState(session)
	elseif key == "Reroll" then
		if session.Phase ~= "Drafting" or not seat.CurrentCard or seat.SelectedSlotThisRound then
			return
		end
		if not consumePowerup(seat, "Reroll") then
			outOfTokens(player, "Rerolls")
			return
		end
		giveCard(seat, rollCardForSeat(seat, session.Round, seat.CurrentCard.Id))
		broadcastTableState(session)
	elseif key == "Swap" then
		do return end -- 2026-11-30: SWAP feature removed (config, tokens and product kept so saves and purchases still load)
		local a, b = payload.SlotA, payload.SlotB
		if session.Phase ~= "LastChance" and session.Phase ~= "Drafting" then
			return
		end
		if not table.find(GameConfig.STAT_ORDER, a) or not table.find(GameConfig.STAT_ORDER, b) or a == b then
			return
		end
		if not seat.SlotCards[a] or not seat.SlotCards[b] then
			return
		end
		if not consumePowerup(seat, "Swap") then
			outOfTokens(player, "Swaps")
			return
		end
		seat.SlotCards[a], seat.SlotCards[b] = seat.SlotCards[b], seat.SlotCards[a]
		broadcastTableState(session)
	elseif key == "Shuffle" then
		if session.Phase ~= "LastChance" and session.Phase ~= "Drafting" then
			return
		end
		local filled, cards = {}, {}
		for _, stat in ipairs(GameConfig.STAT_ORDER) do
			if seat.SlotCards[stat] then
				table.insert(filled, stat)
				table.insert(cards, seat.SlotCards[stat])
			end
		end
		if #filled < 2 then
			DataService.Toast(player, "Place at least 2 characters before shuffling!", "Deny")
			return
		end
		if not consumePowerup(seat, "Shuffle") then
			outOfTokens(player, "Shuffles")
			return
		end
		for i = #cards, 2, -1 do
			local j = rng:NextInteger(1, i)
			cards[i], cards[j] = cards[j], cards[i]
		end
		for i, stat in ipairs(filled) do
			seat.SlotCards[stat] = cards[i]
		end
		broadcastTableState(session)
	elseif key == "Steal" then
		local stat = payload.StatKey
		if session.Phase ~= "LastChance" or not table.find(GameConfig.STAT_ORDER, stat) then
			return
		end
		local target: SeatState? = nil
		for _, s in ipairs(session.Seats) do
			if s.SeatId == payload.TargetSeatId and s ~= seat then
				target = s
			end
		end
		if not target or not target.SlotCards[stat] or not seat.SlotCards[stat] then
			return
		end
		if target.StealShielded then
			DataService.Toast(player, "🛡️ That rival is shielded!", "Deny")
			return
		end
		if not consumePowerup(seat, "Steal") then
			outOfTokens(player, "Steals")
			return
		end
		seat.SlotCards[stat], target.SlotCards[stat] = target.SlotCards[stat], seat.SlotCards[stat]
		target.StealShielded = true
		if target.Player then
			DataService.Toast(target.Player, "🦹 " .. seat.DisplayName .. " stole your " .. stat .. "!", "Deny")
		end
		local _ = refundPowerup
		broadcastTableState(session)
	end
	DataService.SyncToClient(player)
end

---------------------------------------------------------------------------------------------------- showdown
local function broadcastShowdown(session: TableSession, extra: { [string]: any })
	local st = session.Showdown
	if not st then
		return
	end
	local payload: { [string]: any } = {
		TableId = session.TableId,
		Trending = st.Trending,
		Points = st.Points,
		Used = st.Used,
		Picker = st.Picker,
		Round = st.Round,
		PointsToWin = st.PointsToWin,
		Values = st.Values,
		SeatIds = st.SeatIds,
	}
	for k, v in pairs(extra) do
		payload[k] = v
	end
	for _, seat in ipairs(session.Seats) do
		if seat.Player then
			payload.MySeatId = seat.SeatId
			Remotes.GetEvent("ShowdownState"):FireClient(seat.Player, payload)
		end
	end
end

local function seatById(session: TableSession, seatId: string): SeatState?
	for _, s in ipairs(session.Seats) do
		if s.SeatId == seatId then
			return s
		end
	end
	return nil
end

local function botShowdownPick(session: TableSession, seat: SeatState): string
	local st = session.Showdown :: ShowdownRules.State
	local skill = (GameConfig.BOT_SKILL :: any)[seat.BotSkill or GameConfig.BOT_SKILL.DefaultSkill]
	if rng:NextNumber() < skill.ShowdownSmartChance then
		return ShowdownRules.BestPickFor(st, seat.SeatId)
	end
	local avail = ShowdownRules.AvailableStats(st)
	return avail[rng:NextInteger(1, #avail)]
end

-- Runs the interactive Stat Showdown. Returns placements (SeatIds) and the effective-stat clash result.
local function runStatShowdown(session: TableSession, boards: { any }): ({ string }, any)
	local clash = ShowdownService.ResolveMatch(boards, session.TrendingCategory) -- synergies → effective values
	local values: { [string]: { [string]: number } } = {}
	local seatIds = {}
	for _, s in ipairs(session.Seats) do
		values[s.SeatId] = {}
		table.insert(seatIds, s.SeatId)
	end
	for _, step in ipairs(clash.Steps) do
		for _, e in ipairs(step.Entries) do
			values[e.SeatId][step.Category] = e.EffectiveStat
		end
	end

	local firstPicker = seatIds[rng:NextInteger(1, #seatIds)]
	local cfg = GameConfig.SHOWDOWN
	local st = ShowdownRules.New(seatIds, values, GameConfig.STAT_ORDER, session.TrendingCategory, firstPicker, {
		PointsToWin = cfg.PointsToWin,
		TrendingPoints = cfg.TrendingPoints,
		NormalPoints = cfg.NormalPoints,
	})
	session.Showdown = st

	-- Synergy banners for the intro
	local synergies = {}
	for _, step in ipairs(clash.Steps) do
		for _, e in ipairs(step.Entries) do
			for _, tag in ipairs(e.SynergyTags) do
				table.insert(synergies, { SeatId = e.SeatId, Category = step.Category, Tag = tag })
			end
		end
	end
	broadcastShowdown(session, { Phase = "Intro", Synergies = synergies, Steps = clash.Steps })
	task.wait(cfg.IntroSeconds)

	local coin = function(n: number): number
		return rng:NextInteger(1, n)
	end

	while not st.Winner do
		local pickerSeat = seatById(session, st.Picker)
		session.PendingPick = nil
		session.PickDeadline = os.clock() + cfg.PickSeconds
		broadcastShowdown(session, {
			Phase = "Pick",
			Available = ShowdownRules.AvailableStats(st),
			PickSeconds = cfg.PickSeconds,
		})

		local botDelay = rng:NextNumber(1.1, 2.4)
		local started = os.clock()
		while os.clock() < session.PickDeadline do
			if session.PendingPick and ShowdownRules.IsValidPick(st, session.PendingPick) then
				break
			end
			if pickerSeat and pickerSeat.IsBot and os.clock() - started >= botDelay then
				session.PendingPick = botShowdownPick(session, pickerSeat)
				break
			end
			task.wait(0.1)
		end
		local stat = session.PendingPick
		if not stat or not ShowdownRules.IsValidPick(st, stat) then
			stat = ShowdownRules.BestPickFor(st, st.Picker) -- timeout: the picker's strongest option
		end
		assert(stat, "showdown pick")
		local round = ShowdownRules.ResolveRound(st, stat, coin)

		-- Quest + lifetime tracking
		for _, winnerId in ipairs(round.Winners) do
			local ws = seatById(session, winnerId)
			if ws and ws.Player then
				local profile = DataService.GetProfile(ws.Player)
				if profile then
					profile.Lifetime.RoundsWon += 1
					if round.IsTrending then
						profile.Lifetime.TrendingRoundsWon += 1
						ProgressionService.Track(ws.Player, "TrendingRoundWon", 1)
					end
				end
				if round.Picker == winnerId then
					ProgressionService.Track(ws.Player, "PickedRoundWon", 1)
				end
			end
		end

		broadcastShowdown(session, { Phase = "Reveal", Result = round })
		task.wait(cfg.RevealSeconds)
	end
	session.PendingPick = nil
	return ShowdownRules.Placements(st), clash
end

-- Average-score showdown (the default): every stat row is revealed in order, then the highest six-stat average
-- wins. Ties on the average go to the higher single best stat, then a coin flip.
local function sendShowdownState(session: TableSession, payload: { [string]: any })
	payload.TableId = session.TableId
	for _, seat in ipairs(session.Seats) do
		if seat.Player then
			payload.MySeatId = seat.SeatId
			Remotes.GetEvent("ShowdownState"):FireClient(seat.Player, payload)
		end
	end
end

local function runAvgShowdown(session: TableSession, boards: { any }): ({ string }, any)
	local clash = ShowdownService.ResolveMatch(boards, "None" :: any) -- synergies → effective values
	local values: { [string]: { [string]: number } } = {}
	local seatIds, names, slots = {}, {}, {}
	for _, s in ipairs(session.Seats) do
		values[s.SeatId] = {}
		table.insert(seatIds, s.SeatId)
		names[s.SeatId] = s.DisplayName
		slots[s.SeatId] = slotIds(s)
	end
	for _, step in ipairs(clash.Steps) do
		for _, e in ipairs(step.Entries) do
			values[e.SeatId][step.Category] = math.round(e.EffectiveStat)
		end
	end
	local synergies = {}
	for _, step in ipairs(clash.Steps) do
		for _, e in ipairs(step.Entries) do
			for _, tag in ipairs(e.SynergyTags) do
				table.insert(synergies, { SeatId = e.SeatId, Category = step.Category, Tag = tag })
			end
		end
	end

	local cfg = GameConfig.SHOWDOWN
	local stats = GameConfig.STAT_ORDER
	sendShowdownState(session, {
		Phase = "Intro",
		Mode = "Average",
		SeatIds = seatIds,
		Names = names,
		Slots = slots,
		Synergies = synergies,
		Values = {},
		Points = {},
	})
	task.wait(cfg.IntroSeconds)

	local sums: { [string]: number } = {}
	for _, id in ipairs(seatIds) do
		sums[id] = 0
	end
	local revealed: { [string]: { [string]: number } } = {}
	for _, id in ipairs(seatIds) do
		revealed[id] = {}
	end
	for i, stat in ipairs(stats) do
		local rowValues, best, winners = {}, -1, {}
		for _, id in ipairs(seatIds) do
			local v = values[id][stat] or 0
			rowValues[id] = v
			revealed[id][stat] = v
			sums[id] += v
			if v > best then
				best, winners = v, { id }
			elseif v == best then
				table.insert(winners, id)
			end
		end
		if #winners == #seatIds and #seatIds > 1 then
			winners = {} -- everyone tied
		end
		local avgAfter = {}
		for _, id in ipairs(seatIds) do
			avgAfter[id] = math.round(sums[id] / #stats * 10) / 10
		end
		for _, winnerId in ipairs(winners) do
			local ws = seatById(session, winnerId)
			local profile = if ws and ws.Player then DataService.GetProfile(ws.Player) else nil
			if profile then
				profile.Lifetime.RoundsWon += 1
				ProgressionService.Track(ws.Player, "StatRowWon", 1)
			end
		end
		sendShowdownState(session, {
			Phase = "Reveal",
			Mode = "Average",
			SeatIds = seatIds,
			Names = names,
			Slots = slots,
			Values = revealed,
			Points = avgAfter,
			Result = {
				Stat = stat,
				Index = i,
				Values = rowValues,
				Winners = winners,
				Points = 0,
				IsTrending = false,
				PointsAfter = avgAfter,
			},
		})
		task.wait(cfg.RowRevealSeconds)
	end

	local avg: { [string]: number } = {}
	local top: { [string]: number } = {}
	local tiebreak: { [string]: number } = {}
	for _, id in ipairs(seatIds) do
		avg[id] = math.round(sums[id] / #stats * 10) / 10
		local t = 0
		for _, stat in ipairs(stats) do
			t = math.max(t, values[id][stat] or 0)
		end
		top[id] = t
		tiebreak[id] = rng:NextNumber()
		local s = seatById(session, id)
		if s and s.Player and avg[id] >= 70 then
			ProgressionService.Track(s.Player, "Avg70", 1)
		end
	end
	local placements = table.clone(seatIds)
	table.sort(placements, function(a, b)
		if avg[a] ~= avg[b] then
			return avg[a] > avg[b]
		end
		if top[a] ~= top[b] then
			return top[a] > top[b]
		end
		return tiebreak[a] > tiebreak[b]
	end)
	return placements,
		{
			Mode = "AvgShowdown",
			Steps = clash.Steps,
			Values = values,
			Avg = avg,
			Slots = slots,
			Names = names,
			Winner = placements[1],
			Placements = placements,
		}
end

---------------------------------------------------------------------------------------------------- payouts
local function payOut(session: TableSession, placements: { string })
	local isFFA = session.MaxSeats >= 3
	local humans = 0
	for _, s in ipairs(session.Seats) do
		if s.Player then
			humans += 1
		end
	end
	for place, seatId in ipairs(placements) do
		local seat = seatById(session, seatId)
		local player = seat and seat.Player
		local profile = if player then DataService.GetProfile(player) else nil
		if seat and player and profile and not seat.Forfeited then
			profile.MatchesPlayed += 1
			ComplianceAndAnalytics.LogOnboardingStep(player, "3_FirstMatchCompleted")
			local mult = DataService.GetCashMultiplier(player, profile)
			local cash, trophies
			if isFFA then
				cash = GameConfig.REWARDS.Match4P_CashByPlace[place] or 40
				trophies = GameConfig.REWARDS.Match4P_TrophiesByPlace[place] or 0
			else
				cash = if place == 1 then GameConfig.REWARDS.Match1v1WinCash else GameConfig.REWARDS.Match1v1LossCash
				trophies = if place == 1
					then GameConfig.REWARDS.Match1v1WinTrophies
					else GameConfig.REWARDS.Match1v1LossTrophies
			end
			cash = math.round(cash * mult)
			profile.Cash += cash
			profile.Trophies += trophies

			if place == 1 then
				profile.Wins += 1
				profile.LossStreak = 0
				if session.IsRedemptionMatch and profile.PendingBrokenStreak > 0 then
					profile.WinStreak = profile.PendingBrokenStreak
					profile.PendingBrokenStreak = 0
					profile.RedemptionUsedThisRun = true
				else
					profile.WinStreak += 1
				end
				profile.BestStreak = math.max(profile.BestStreak, profile.WinStreak)
				-- (free Steal every 3-win streak removed: power-ups are paid only)
				if profile.Wins == 1 then
					ComplianceAndAnalytics.LogOnboardingStep(player, "4_FirstMatchWon")
				end
			elseif isFFA and place == 2 then
				profile.LossStreak = 0 -- 2nd in FFA keeps the streak
			else
				profile.LossStreak += 1
				if profile.WinStreak >= 5 then
					profile.PendingBrokenStreak = profile.WinStreak
					DataService.Toast(
						player,
						"💔 Streak of "
							.. profile.WinStreak
							.. " broken! Beat the Redemption Bot to restore it (free).",
						"Defeat"
					)
				else
					profile.PendingBrokenStreak = 0
					profile.RedemptionUsedThisRun = false
				end
				profile.WinStreak = 0
			end

			ProgressionService.OnMatchFinished(player, place, humans >= 2)
			DataService.SyncToClient(player) -- profile first, so the results screen reads fresh trophies
			Remotes.GetEvent("RewardPopup"):FireClient(player, {
				Kind = "MatchRewards",
				Placement = place,
				Cash = cash,
				Trophies = trophies,
				XP = if place == 1 then GameConfig.REWARDS.WinXP else GameConfig.REWARDS.LossXP,
			})
		end
	end
end

---------------------------------------------------------------------------------------------------- match loop
local function fillBots(session: TableSession)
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
		local name = if session.IsRedemptionMatch
			then "RedemptionBoss_AI"
			else BOT_NAMES[rng:NextInteger(1, #BOT_NAMES)]
		table.insert(session.Seats, newSeat(nil, "BOT_" .. tostring(botIndex), name, botSkill))
		botIndex += 1
	end
end

local function resetSession(session: TableSession)
	for _, seat in ipairs(session.Seats) do
		if seat.Player then
			playerTableMap[seat.Player.UserId] = nil
			standUp(seat.Player)
		end
	end
	for _, chair in ipairs(session.Chairs) do
		styleChair(chair, nil)
	end
	session.Seats = {}
	session.Phase = "Idle"
	session.Round = 0
	session.TimeRemaining = 0
	session.IsRedemptionMatch = false
	session.Showdown = nil
	session.PendingPick = nil
	notifyChanged(session)
	if session.Area == "Virtual" then
		tables[session.TableId] = nil
	end
end

local function anyHumans(session: TableSession): boolean
	for _, s in ipairs(session.Seats) do
		if s.Player then
			return true
		end
	end
	return false
end

local function runMatchLoop(session: TableSession)
	session.MatchToken += 1
	fillBots(session)

	-- 1. No trending stat any more: every stat counts the same toward the average score.
	session.TrendingCategory = ""

	-- 2. Draft: 6 spins
	session.Phase = "Drafting"
	for roundNum = 1, #GameConfig.STAT_ORDER do
		session.Round = roundNum
		session.TimeRemaining = GameConfig.TIMING.RoundDraftSeconds
		for _, seat in ipairs(session.Seats) do
			if #getOpenSlots(seat) > 0 then
				giveCard(seat, rollCardForSeat(seat, roundNum, nil))
				if seat.IsBot and seat.CurrentCard then
					seat.SelectedSlotThisRound = chooseBotSlot(seat, seat.CurrentCard, session.TrendingCategory)
				end
			end
		end
		broadcastTableState(session)

		while session.TimeRemaining > 0 do
			local allPicked = true
			for _, seat in ipairs(session.Seats) do
				if not seat.IsBot and seat.CurrentCard and not seat.SelectedSlotThisRound then
					allPicked = false
					break
				end
			end
			if allPicked then
				task.wait(0.6) -- let the lock animation land
				break
			end
			task.wait(1)
			session.TimeRemaining -= 1
			broadcastTableState(session)
		end
		for _, seat in ipairs(session.Seats) do
			lockCurrentCard(session, seat)
		end
		broadcastTableState(session)
		if not anyHumans(session) then
			resetSession(session)
			return
		end
	end

	-- 3. Last chance: free swap + steal tokens, READY to skip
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

	-- 4. Battle
	session.Phase = "Battle"
	session.TimeRemaining = 0
	broadcastTableState(session)

	local boards = {}
	for _, seat in ipairs(session.Seats) do
		table.insert(boards, {
			SeatId = seat.SeatId,
			DisplayName = seat.DisplayName,
			IsBot = seat.IsBot,
			Slots = slotIds(seat),
			SlotValues = slotValues(seat),
			StealShielded = seat.StealShielded,
		})
	end

	local placements: { string }
	local result: any
	if session.Mode == "ArenaAutoBattle" then
		result = BattleService.ResolveMatch(boards, session.TrendingCategory)
		placements = {}
		for _, row in ipairs(result.Standings) do
			table.insert(placements, row.SeatId)
		end
		for _, seat in ipairs(session.Seats) do
			if seat.Player then
				Remotes.GetEvent("ShowdownSequence"):FireClient(seat.Player, result)
			end
		end
		local anim = GameConfig.ANIM
		task.wait(
			anim.BattleIntroSeconds
				+ #GameConfig.STAT_ORDER * anim.BattleStatRevealSeconds
				+ math.min(#result.Battle.Events * anim.BattleEventSeconds, anim.BattleMaxPlaybackSeconds)
				+ 2.5
		)
	elseif session.Mode ~= "PickShowdown" then
		placements, result = runAvgShowdown(session, boards)
		for _, seat in ipairs(session.Seats) do
			if seat.Player then
				Remotes.GetEvent("ShowdownSequence"):FireClient(seat.Player, result)
			end
		end
		task.wait(GameConfig.SHOWDOWN.OutroSeconds)
	else
		local clash
		placements, clash = runStatShowdown(session, boards)
		local st = session.Showdown :: ShowdownRules.State
		result = {
			Mode = "StatShowdown",
			TrendingCategory = session.TrendingCategory,
			Steps = clash.Steps,
			Rounds = st.Rounds,
			Points = st.Points,
			Winner = st.Winner,
			WinReason = st.WinReason,
			Placements = placements,
			Names = {},
		}
		for _, seat in ipairs(session.Seats) do
			result.Names[seat.SeatId] = seat.DisplayName
		end
		for _, seat in ipairs(session.Seats) do
			if seat.Player then
				Remotes.GetEvent("ShowdownSequence"):FireClient(seat.Player, result)
			end
		end
		task.wait(GameConfig.SHOWDOWN.OutroSeconds)
	end

	-- 5. Rewards + reset
	session.Phase = "Results"
	payOut(session, placements)
	task.wait(0.25)
	resetSession(session)
end

---------------------------------------------------------------------------------------------------- public API
function DraftAndTableService.CreateTable(tableId: string, maxSeats: number, mode: string?, area: string?)
	tables[tableId] = {
		TableId = tableId,
		MaxSeats = maxSeats,
		Mode = mode or GameConfig.BATTLE_MODE,
		Area = area or "Plaza",
		Phase = "Idle",
		Round = 0,
		TimeRemaining = 0,
		TrendingCategory = "Popularity",
		IsRedemptionMatch = false,
		Seats = {},
		Chairs = {},
		Showdown = nil,
		PickDeadline = 0,
		PendingPick = nil,
		MatchToken = 0,
	}
	if area ~= "Virtual" then
		table.insert(tableOrder, tableId)
	end
end

function DraftAndTableService.RegisterChairs(tableId: string, chairs: { Seat })
	local session = tables[tableId]
	if session then
		session.Chairs = chairs
	end
end

function DraftAndTableService.OnTableChanged(cb: (tableId: string) -> ())
	table.insert(changeListeners, cb)
end

function DraftAndTableService.GetTableStatus(tableId: string): any
	local s = tables[tableId]
	if not s then
		return nil
	end
	local humans = {}
	for _, seat in ipairs(s.Seats) do
		table.insert(humans, seat.DisplayName)
	end
	return {
		TableId = s.TableId,
		Mode = s.Mode,
		Area = s.Area,
		MaxSeats = s.MaxSeats,
		Phase = s.Phase,
		Seated = #s.Seats,
		Names = humans,
		TimeRemaining = s.TimeRemaining,
	}
end

function DraftAndTableService.GetTableIds(): { string }
	return table.clone(tableOrder)
end

function DraftAndTableService.IsSeated(player: Player): boolean
	return playerTableMap[player.UserId] ~= nil
end

-- True for a few seconds after the server stood this player up (chair bounce-back guard).
function DraftAndTableService.RecentlyStood(player: Player): boolean
	local t = recentlyStood[player.UserId]
	return t ~= nil and os.clock() - t < 10 -- long enough to read the results screen without re-sitting by accident
end

local function canUseTable(player: Player, session: TableSession): (boolean, string?)
	local profile = DataService.GetProfile(player)
	if not profile then
		return false, "Still loading your profile…"
	end
	if session.Area == "Rooftop" and not DataService.HasRooftopAccess(player, profile) then
		return false, "🔒 Pro Rooftop: win 10 battles or reach 250 trophies"
	end
	if
		session.Mode == "ArenaAutoBattle"
		and not (profile.Unlocks.Arena or profile.Wins >= GameConfig.ARENA_UNLOCK_WINS)
	then
		return false, "🔒 Arena mode unlocks at " .. GameConfig.ARENA_UNLOCK_WINS .. " wins"
	end
	return true, nil
end

function DraftAndTableService.SeatPlayer(player: Player, tableId: string, isRedemptionMatch: boolean?): boolean
	if playerTableMap[player.UserId] then
		return false
	end
	local session = tables[tableId]
	if not session or (session.Phase ~= "Idle" and session.Phase ~= "Queueing") then
		return false
	end
	if #session.Seats >= session.MaxSeats then
		return false
	end
	local ok, reason = canUseTable(player, session)
	if not ok then
		DataService.Toast(player, reason or "Can't join that table", "Deny")
		return false
	end

	playerTableMap[player.UserId] = tableId
	ComplianceAndAnalytics.LogOnboardingStep(player, "2_SeatedAtTable")
	table.insert(session.Seats, newSeat(player, tostring(player.UserId), player.DisplayName, nil))
	sitInChair(session, player)

	if isRedemptionMatch then
		session.IsRedemptionMatch = true
		session.Phase = "Queueing"
		task.spawn(runMatchLoop, session)
		return true
	end

	if session.Phase == "Idle" then
		session.Phase = "Queueing"
		session.TimeRemaining = if session.MaxSeats == 2
			then GameConfig.TIMING.BotBackfill1v1Seconds
			else GameConfig.TIMING.BotBackfill4PSeconds
		broadcastTableState(session)
		-- Invite everyone else in the lobby ("X needs an opponent…")
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player and not playerTableMap[other.UserId] then
				Remotes.GetEvent("OpponentWanted"):FireClient(other, {
					TableId = tableId,
					DisplayName = player.DisplayName,
					UserId = player.UserId,
					Mode = session.Mode,
					MaxSeats = session.MaxSeats,
				})
			end
		end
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
	return true
end

-- Quick Match: an open table in the lobby with someone waiting first, else an empty one.
local function quickJoin(player: Player, maxSeats: number, mode: string?)
	local best: string? = nil
	for _, id in ipairs(tableOrder) do
		local s = tables[id]
		local ok = canUseTable(player, s)
		if ok and s.MaxSeats == maxSeats and (mode == nil or s.Mode == mode) and #s.Seats < s.MaxSeats then
			if s.Phase == "Queueing" then
				best = id
				break
			elseif s.Phase == "Idle" and not best then
				best = id
			end
		end
	end
	if best then
		DraftAndTableService.SeatPlayer(player, best, false)
	else
		DataService.Toast(player, "All tables are busy. Try again in a moment!", "Deny")
	end
end

local function restoreEmptyChairs(session: TableSession)
	task.delay(0.4, function()
		for _, chair in ipairs(session.Chairs) do
			if not chair.Occupant then
				styleChair(chair, nil)
			end
		end
	end)
end

local function leaveTable(player: Player)
	local session, seat = findSeatForPlayer(player)
	if not session or not seat then
		playerTableMap[player.UserId] = nil
		return
	end
	if session.Phase == "Queueing" then
		local idx = table.find(session.Seats, seat)
		if idx then
			table.remove(session.Seats, idx)
		end
		playerTableMap[player.UserId] = nil
		standUp(player)
		restoreEmptyChairs(session)
		if #session.Seats == 0 then
			session.Phase = "Idle"
			session.TimeRemaining = 0
		end
		broadcastTableState(session)
		sendLeftTable(player)
	elseif session.Phase ~= "Idle" and session.Phase ~= "Results" then
		-- Forfeit: a bot finishes the match in your seat, no rewards.
		seat.Forfeited = true
		seat.Player = nil
		seat.IsBot = true
		seat.DisplayName = seat.DisplayName .. " (left)"
		seat.ReadyForShowdown = true
		if seat.CurrentCard and not seat.SelectedSlotThisRound then
			seat.SelectedSlotThisRound = chooseBotSlot(seat, seat.CurrentCard, session.TrendingCategory)
		end
		playerTableMap[player.UserId] = nil
		standUp(player)
		restoreEmptyChairs(session)
		sendLeftTable(player)
		DataService.Toast(player, "You left the battle (no rewards).", "Close")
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
		local idx = table.find(session.Seats, seat)
		if idx then
			table.remove(session.Seats, idx)
		end
		if #session.Seats == 0 then
			session.Phase = "Idle"
		end
		notifyChanged(session)
	else
		seat.Player = nil
		seat.IsBot = true
		seat.Forfeited = true
		seat.DisplayName = seat.DisplayName .. " (bot)"
		seat.ReadyForShowdown = true
		if seat.CurrentCard and not seat.SelectedSlotThisRound then
			seat.SelectedSlotThisRound = chooseBotSlot(seat, seat.CurrentCard, session.TrendingCategory)
		end
	end
end

function DraftAndTableService.Init()
	local actionLimiter = RateLimiter.New(14, 1.5)
	local powerupLimiter = RateLimiter.New(6, 1.5)

	-- Virtual tables (no chairs) back the Quick Match buttons when every physical table is busy.
	Remotes.GetEvent("TableAction").OnServerEvent:Connect(function(player, payload)
		if not actionLimiter:Allow(player) or type(payload) ~= "table" then
			return
		end
		local action = payload.Action

		if action == "QuickJoin1v1" then
			quickJoin(player, 2, nil)
		elseif action == "QuickJoin4P" then
			quickJoin(player, 4, nil)
		elseif action == "Practice" then
			quickJoin(player, 2, GameConfig.BATTLE_MODE)
			local session = findSeatForPlayer(player)
			if session and session.Phase == "Queueing" then
				session.TimeRemaining = 0
			end
		elseif action == "JoinTable" and type(payload.TableId) == "string" then
			DraftAndTableService.SeatPlayer(player, payload.TableId, false)
		elseif action == "PlayAINow" then
			local session = findSeatForPlayer(player)
			if session and session.Phase == "Queueing" then
				session.TimeRemaining = 0
			end
		elseif action == "LeaveTable" then
			leaveTable(player)
		elseif action == "SelectSlot" then
			local session, seat = findSeatForPlayer(player)
			local slotKey = payload.StatKey
			if
				not session
				or not seat
				or type(slotKey) ~= "string"
				or not table.find(GameConfig.STAT_ORDER, slotKey)
			then
				return
			end
			if session.Phase == "Drafting" and seat.CurrentCard and not seat.SlotCards[slotKey] then
				seat.SelectedSlotThisRound = slotKey
				broadcastTableState(session)
			end
		elseif action == "ReadyShowdown" then
			local session, seat = findSeatForPlayer(player)
			if session and seat and session.Phase == "LastChance" then
				seat.ReadyForShowdown = true
				broadcastTableState(session)
			end
		elseif action == "PickStat" then
			local session, seat = findSeatForPlayer(player)
			local st = session and session.Showdown
			if
				session
				and seat
				and st
				and st.Picker == seat.SeatId
				and ShowdownRules.IsValidPick(st, payload.StatKey)
			then
				session.PendingPick = payload.StatKey
			end
		elseif action == "StreakChoice" then
			local profile = DataService.GetProfile(player)
			if not profile or profile.PendingBrokenStreak < 5 or playerTableMap[player.UserId] then
				return
			end
			if payload.Choice == "FreeBotRedemption" and not profile.RedemptionUsedThisRun then
				local redId = "Redemption_" .. tostring(player.UserId) .. "_" .. tostring(os.time())
				DraftAndTableService.CreateTable(redId, 2, GameConfig.BATTLE_MODE, "Virtual")
				DraftAndTableService.SeatPlayer(player, redId, true)
			end
		end
	end)

	Remotes.GetEvent("UsePowerup").OnServerEvent:Connect(function(player, payload)
		if not powerupLimiter:Allow(player) or type(payload) ~= "table" or type(payload.Powerup) ~= "string" then
			return
		end
		handlePowerup(player, payload)
	end)

	Players.PlayerRemoving:Connect(DraftAndTableService.HandleMidMatchDisconnect)
end

-- Jumping out of a chair while still queueing = leave the queue. (Mid-match the seat is kept.)
function DraftAndTableService.ChairVacated(player: Player)
	local session = findSeatForPlayer(player)
	if session and session.Phase == "Queueing" then
		leaveTable(player)
	elseif session and session.Phase ~= "Idle" and not DraftAndTableService.RecentlyStood(player) then
		-- mid-match the chair is locked: put them straight back (the client also blocks the jump)
		task.delay(0.1, function()
			if player.Parent and findSeatForPlayer(player) == session and session.Phase ~= "Idle" then
				sitInChair(session, player)
			end
		end)
	end
end

-- Clients read this attribute to block jumping out of the chair while a match is running.
local function isLocked(session: TableSession?): boolean
	return session ~= nil and session.Phase ~= "Idle" and session.Phase ~= "Queueing"
end
task.spawn(function()
	while true do
		for _, player in ipairs(Players:GetPlayers()) do
			local session, seat = findSeatForPlayer(player)
			local locked = seat ~= nil and isLocked(session)
			if player:GetAttribute("InMatch") ~= locked then
				player:SetAttribute("InMatch", locked)
			end
		end
		task.wait(0.2)
	end
end)

return DraftAndTableService
