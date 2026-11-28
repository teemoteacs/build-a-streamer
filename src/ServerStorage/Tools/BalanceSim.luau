--!strict
-- Headless balance simulation for the Arena Auto-Battle.
-- Run from Studio (Edit mode):
--   local r = require(game.ServerStorage.Tools.BalanceSim).Run(100000, 1)
--   print(r.SummaryText) ; r.CsvByStat / r.CsvByRarity hold the CSV text.
--
-- Each simulated match: 2 fighters, random Trending stat, each fighter drafts 6 base-odds spins and places
-- each card in its best open slot (the timeout auto-pick rule). Boards go through BattleService.BuildFighters,
-- so synergies are included exactly as in live play.
--
-- Metrics
--   StatHigherWins[stat]  P(win | your value in that stat is higher than the rival's). ~50% = stat irrelevant,
--                         target <= ~60% for every stat (no single stat dominates).
--   RarityWin[rarity]     P(owner wins) for every drafted card of that rarity.
--   Seat1Win              first-listed fighter win rate (should be ~50%: no seat bias).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local BattleEngine = require(ReplicatedStorage.Shared.BattleEngine)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local OddsCalculator = require(ReplicatedStorage.Shared.OddsCalculator)
local StreamerPublicConfig = require(ReplicatedStorage.Shared.StreamerPublicConfig)
local StreamerSecretStats = require(ServerStorage.Private.StreamerSecretStats)
local BattleService = require(ServerScriptService.Services.BattleService)

local BalanceSim = {}

local BASE_CTX: OddsCalculator.PlayerLuckContext = {
	Has2xLuckPass = false,
	HasCollectorBonus = false,
	ComebackPityActive = false,
	FirstMatchPityActive = false,
}

local poolByRarity: { [string]: { string } } = {}
for _, rarity in ipairs(GameConfig.RARITY_ORDER) do
	poolByRarity[rarity] = StreamerPublicConfig.GetIdsByRarity(rarity)
end

local function draftBoard(rng: Random, trending: string): { [string]: string }
	local slots: { [string]: string } = {}
	for _ = 1, 6 do
		local rarity = OddsCalculator.RollRarity(rng, BASE_CTX)
		local pool = poolByRarity[rarity]
		if #pool == 0 then
			pool = poolByRarity.Common
		end
		local id = pool[rng:NextInteger(1, #pool)]
		local stats = StreamerSecretStats.STATS[id] :: any
		local best: string? = nil
		local bestVal = -math.huge
		for _, key in ipairs(GameConfig.STAT_ORDER) do
			if not slots[key] then
				local v = stats[key] + (if key == trending then 8 else 0)
				if v > bestVal then
					bestVal = v
					best = key
				end
			end
		end
		slots[best :: string] = id
	end
	return slots
end

function BalanceSim.Run(matches: number, seed: number?, yieldEvery: number?, overrides: { [string]: number }?): any
	local rng = Random.new(seed or 1)
	local chunk = yieldEvery or 2000

	local statHigher: { [string]: { Wins: number, Games: number } } = {}
	for _, key in ipairs(GameConfig.STAT_ORDER) do
		statHigher[key] = { Wins = 0, Games = 0 }
	end
	local rarityWin: { [string]: { Wins: number, Cards: number } } = {}
	for _, r in ipairs(GameConfig.RARITY_ORDER) do
		rarityWin[r] = { Wins = 0, Cards = 0 }
	end
	local seat1Wins, timeouts, totalRounds = 0, 0, 0

	local started = os.clock()
	for m = 1, matches do
		local trending = GameConfig.STAT_ORDER[rng:NextInteger(1, 6)]
		local boardA = { SeatId = "A", DisplayName = "A", IsBot = true, Slots = draftBoard(rng, trending) }
		local boardB = { SeatId = "B", DisplayName = "B", IsBot = true, Slots = draftBoard(rng, trending) }
		local fighters = BattleService.BuildFighters({ boardA, boardB } :: any, trending)
		local result = BattleEngine.Simulate(fighters, {
			Seed = rng:NextInteger(1, 2 ^ 31 - 1),
			Trending = trending,
			RecordEvents = false,
			Config = overrides,
		})
		local winner = result.WinnerId
		if winner == "A" then
			seat1Wins += 1
		end
		if result.EndedByTimeout then
			timeouts += 1
		end
		totalRounds += result.Rounds

		local sa, sb = fighters[1].Stats :: any, fighters[2].Stats :: any
		for _, key in ipairs(GameConfig.STAT_ORDER) do
			if sa[key] ~= sb[key] then
				local higher = if sa[key] > sb[key] then "A" else "B"
				local rec = statHigher[key]
				rec.Games += 1
				if higher == winner then
					rec.Wins += 1
				end
			end
		end

		for _, b in ipairs({ boardA, boardB }) do
			for _, id in pairs(b.Slots) do
				local rec = rarityWin[StreamerPublicConfig.ROSTER[id].Rarity]
				rec.Cards += 1
				if b.SeatId == winner then
					rec.Wins += 1
				end
			end
		end

		if m % chunk == 0 then
			task.wait()
		end
	end

	local lines = {
		string.format(
			"Arena Auto-Battle balance sim: %d matches, seed %d, %.1fs",
			matches,
			seed or 1,
			os.clock() - started
		),
	}
	local csvStat = { "stat,higher_stat_win_rate,games" }
	local maxStat, maxStatKey = 0, ""
	for _, key in ipairs(GameConfig.STAT_ORDER) do
		local rec = statHigher[key]
		local rate = rec.Wins / math.max(rec.Games, 1)
		if rate > maxStat then
			maxStat = rate
			maxStatKey = key
		end
		table.insert(csvStat, string.format("%s,%.4f,%d", key, rate, rec.Games))
		table.insert(lines, string.format("  higher %-10s wins %.1f%%", key, rate * 100))
	end
	local csvRarity = { "rarity,card_owner_win_rate,cards" }
	for _, r in ipairs(GameConfig.RARITY_ORDER) do
		local rec = rarityWin[r]
		local rate = rec.Wins / math.max(rec.Cards, 1)
		table.insert(csvRarity, string.format("%s,%.4f,%d", r, rate, rec.Cards))
		table.insert(lines, string.format("  %-9s card owner wins %.1f%% (%d cards)", r, rate * 100, rec.Cards))
	end
	table.insert(
		lines,
		string.format(
			"  seat-1 win rate %.2f%% | timeouts %.2f%% | avg rounds %.2f",
			seat1Wins / matches * 100,
			timeouts / matches * 100,
			totalRounds / matches
		)
	)
	table.insert(
		lines,
		string.format(
			"  MAX single-stat dominance: %s %.1f%% (target <= 60%%) => %s",
			maxStatKey,
			maxStat * 100,
			if maxStat <= 0.6 then "PASS" else "FAIL"
		)
	)

	return {
		Pass = maxStat <= 0.6,
		MaxStat = maxStat,
		MaxStatKey = maxStatKey,
		Seat1WinRate = seat1Wins / matches,
		TimeoutRate = timeouts / matches,
		AvgRounds = totalRounds / matches,
		SummaryText = table.concat(lines, "\n"),
		CsvByStat = table.concat(csvStat, "\n"),
		CsvByRarity = table.concat(csvRarity, "\n"),
	}
end

return BalanceSim
