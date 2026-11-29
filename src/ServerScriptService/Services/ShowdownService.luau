--!strict
-- Showdown v2.0 Scoring Engine:
-- Resolves Platform Set Bonuses (+5), 15 Collab (+8) & Beef (+5 Drama drain) pairs,
-- 2x TRENDING category points (1v1 = 7 pts total; 4P FFA = 3/2/1/0 rank pts), and AVG SCORE tiebreaker.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local StreamerPublicConfig = require(ReplicatedStorage.Shared.StreamerPublicConfig)
local StreamerSecretStats = require(ServerStorage.Private.StreamerSecretStats)

local ShowdownService = {}

export type SeatBoardInput = {
	SeatId: string, -- UserId string or "BOT_1"
	DisplayName: string,
	IsBot: boolean,
	Slots: { [GameConfig.StatKey]: string }, -- StatKey -> StreamerId
	SlotValues: { [GameConfig.StatKey]: number }?, -- rolled value per slot (falls back to the base stat)
}

export type CategoryClashStep = {
	Category: GameConfig.StatKey,
	IsTrending: boolean,
	PointMultiplier: number,
	Entries: {
		{
			SeatId: string,
			StreamerId: string,
			BaseStat: number,
			EffectiveStat: number,
			PointsAwarded: number,
			SynergyTags: { string },
		}
	},
	WinningSeatIds: { string },
}

export type ShowdownResult = {
	TrendingCategory: GameConfig.StatKey,
	Steps: { CategoryClashStep },
	Standings: {
		{
			Placement: number,
			SeatId: string,
			DisplayName: string,
			IsBot: boolean,
			TotalPoints: number,
			AvgScore: number,
			TopSingleStat: number,
		}
	},
}

local function getPlatformCounts(slots: { [GameConfig.StatKey]: string }): { [GameConfig.PlatformKey]: number }
	local counts: any = { Twich = 0, Kickoff = 0, BloxTube = 0, Shorts = 0 }
	for _, streamerId in pairs(slots) do
		local pub = StreamerPublicConfig.ROSTER[streamerId]
		if pub then
			counts[pub.Platform] = (counts[pub.Platform] or 0) + 1
		end
	end
	return counts
end

local function getTeamStreamerSet(slots: { [GameConfig.StatKey]: string }): { [string]: boolean }
	local set = {}
	for _, streamerId in pairs(slots) do
		set[streamerId] = true
	end
	return set
end

function ShowdownService.ResolveMatch(boards: { SeatBoardInput }, trendingCategory: GameConfig.StatKey): ShowdownResult
	local is1v1 = (#boards == 2)

	-- Precompute team-wide Platform sets & Collab pairs per seat
	local platformCountsBySeat: { [string]: { [GameConfig.PlatformKey]: number } } = {}
	local collabBuffsBySeatAndStreamer: { [string]: { [string]: { string } } } = {}

	for _, board in ipairs(boards) do
		platformCountsBySeat[board.SeatId] = getPlatformCounts(board.Slots)
		collabBuffsBySeatAndStreamer[board.SeatId] = {}
		local teamSet = getTeamStreamerSet(board.Slots)

		for _, pair in ipairs(StreamerPublicConfig.SYNERGY_PAIRS) do
			if pair.Type == "Collab" and teamSet[pair.StreamerA] and teamSet[pair.StreamerB] then
				local map = collabBuffsBySeatAndStreamer[board.SeatId]
				map[pair.StreamerA] = map[pair.StreamerA] or {}
				map[pair.StreamerB] = map[pair.StreamerB] or {}
				table.insert(map[pair.StreamerA], pair.BannerText)
				table.insert(map[pair.StreamerB], pair.BannerText)
			end
		end
	end

	local pointsBySeat: { [string]: number } = {}
	local statSumBySeat: { [string]: number } = {}
	local topStatBySeat: { [string]: number } = {}
	for _, b in ipairs(boards) do
		pointsBySeat[b.SeatId] = 0
		statSumBySeat[b.SeatId] = 0
		topStatBySeat[b.SeatId] = 0
	end

	local steps: { CategoryClashStep } = {}

	for _, category in ipairs(GameConfig.STAT_ORDER) do
		local isTrending = (category == trendingCategory)
		local mult = if isTrending then GameConfig.SYNERGY.TrendingPointMultiplier else 1

		local entries = {}
		for _, board in ipairs(boards) do
			local streamerId = board.Slots[category]
			local rolled = if board.SlotValues then board.SlotValues[category] else nil
			local baseStat = if type(rolled) == "number"
				then rolled
				else (StreamerSecretStats.GetStats(streamerId) :: any)[category] :: number
			local effective = baseStat
			local tags: { string } = {}

			-- 1. Platform Trio Set Bonus (+5)
			local pub = StreamerPublicConfig.ROSTER[streamerId]
			if pub and platformCountsBySeat[board.SeatId][pub.Platform] >= GameConfig.SYNERGY.PlatformSetMinimum then
				effective += GameConfig.SYNERGY.PlatformSetBonus
				local platLabel = (GameConfig.PLATFORM_LABELS :: any)[pub.Platform] or pub.Platform
				table.insert(tags, string.upper(platLabel) .. " SET +" .. tostring(GameConfig.SYNERGY.PlatformSetBonus))
			end

			-- 2. Same-Team Collab Bonus (+8 per matched partner)
			local collabs = collabBuffsBySeatAndStreamer[board.SeatId][streamerId]
			if collabs then
				for _, banner in ipairs(collabs) do
					effective += GameConfig.SYNERGY.CollabBonus
					table.insert(tags, banner)
				end
			end

			table.insert(entries, {
				SeatId = board.SeatId,
				StreamerId = streamerId,
				DramaStat = StreamerSecretStats.GetStats(streamerId).Drama, -- Beef compares the cards' base Drama
				BaseStat = baseStat,
				EffectiveStat = effective,
				PointsAwarded = 0,
				SynergyTags = tags,
			})
		end

		-- 3. Head-to-Head Beef Check across opposing entries in this same category
		for i = 1, #entries do
			for j = i + 1, #entries do
				local a = entries[i]
				local b = entries[j]
				for _, pair in ipairs(StreamerPublicConfig.SYNERGY_PAIRS) do
					if pair.Type == "Beef" then
						local matched = (a.StreamerId == pair.StreamerA and b.StreamerId == pair.StreamerB)
							or (a.StreamerId == pair.StreamerB and b.StreamerId == pair.StreamerA)
						if matched then
							if a.DramaStat >= b.DramaStat then
								a.EffectiveStat += GameConfig.SYNERGY.BeefDrainAmount
								b.EffectiveStat = math.max(0, b.EffectiveStat - GameConfig.SYNERGY.BeefDrainAmount)
								table.insert(a.SynergyTags, pair.BannerText)
							else
								b.EffectiveStat += GameConfig.SYNERGY.BeefDrainAmount
								a.EffectiveStat = math.max(0, a.EffectiveStat - GameConfig.SYNERGY.BeefDrainAmount)
								table.insert(b.SynergyTags, pair.BannerText)
							end
						end
					end
				end
			end
		end

		-- Award Category Points
		local sorted = table.clone(entries)
		table.sort(sorted, function(x, y)
			return x.EffectiveStat > y.EffectiveStat
		end)

		local winningSeatIds: { string } = {}
		local topScore = sorted[1].EffectiveStat

		if is1v1 then
			if sorted[1].EffectiveStat == sorted[2].EffectiveStat then
				-- Exact tie splits category point (0.5 each, or 1.0 each if Trending)
				local splitPts = 0.5 * mult
				sorted[1].PointsAwarded = splitPts
				sorted[2].PointsAwarded = splitPts
				winningSeatIds = { sorted[1].SeatId, sorted[2].SeatId }
			else
				sorted[1].PointsAwarded = 1 * mult
				sorted[2].PointsAwarded = 0
				winningSeatIds = { sorted[1].SeatId }
			end
		else
			-- 3-4 Player FFA Rank Points (3/2/1/0 * mult), handling exact score ties fairly
			local rankIdx = 1
			while rankIdx <= #sorted do
				local tieGroup = { sorted[rankIdx] }
				local k = rankIdx + 1
				while k <= #sorted and sorted[k].EffectiveStat == sorted[rankIdx].EffectiveStat do
					table.insert(tieGroup, sorted[k])
					k += 1
				end

				local ptsPool = 0
				for r = rankIdx, k - 1 do
					ptsPool += (GameConfig.SYNERGY.FFA_RankPoints[r] or 0) * mult
				end
				local sharedPts = math.round((ptsPool / #tieGroup) * 10) / 10
				for _, tiedEntry in ipairs(tieGroup) do
					tiedEntry.PointsAwarded = sharedPts
				end
				rankIdx = k
			end

			for _, e in ipairs(sorted) do
				if e.EffectiveStat == topScore then
					table.insert(winningSeatIds, e.SeatId)
				end
			end
		end

		-- Accumulate totals & strip internal helper field
		local cleanEntries = {}
		for _, e in ipairs(entries) do
			pointsBySeat[e.SeatId] += e.PointsAwarded
			statSumBySeat[e.SeatId] += e.EffectiveStat
			if e.EffectiveStat > topStatBySeat[e.SeatId] then
				topStatBySeat[e.SeatId] = e.EffectiveStat
			end
			table.insert(cleanEntries, {
				SeatId = e.SeatId,
				StreamerId = e.StreamerId,
				BaseStat = e.BaseStat,
				EffectiveStat = e.EffectiveStat,
				PointsAwarded = e.PointsAwarded,
				SynergyTags = e.SynergyTags,
			})
		end

		table.insert(steps, {
			Category = category,
			IsTrending = isTrending,
			PointMultiplier = mult,
			Entries = cleanEntries,
			WinningSeatIds = winningSeatIds,
		})
	end

	-- Final Standings: Primary = TotalPoints, Tiebreaker 1 = AvgScore, Tiebreaker 2 = TopSingleStat
	local standings = {}
	for _, b in ipairs(boards) do
		local avg = math.round((statSumBySeat[b.SeatId] / 6) * 10) / 10
		table.insert(standings, {
			Placement = 1,
			SeatId = b.SeatId,
			DisplayName = b.DisplayName,
			IsBot = b.IsBot,
			TotalPoints = pointsBySeat[b.SeatId],
			AvgScore = avg,
			TopSingleStat = topStatBySeat[b.SeatId],
		})
	end

	table.sort(standings, function(a, b)
		if a.TotalPoints ~= b.TotalPoints then
			return a.TotalPoints > b.TotalPoints
		end
		if a.AvgScore ~= b.AvgScore then
			return a.AvgScore > b.AvgScore
		end
		return a.TopSingleStat > b.TopSingleStat
	end)

	for idx, row in ipairs(standings) do
		row.Placement = idx
	end

	return {
		TrendingCategory = trendingCategory,
		Steps = steps,
		Standings = standings,
	}
end

return ShowdownService
