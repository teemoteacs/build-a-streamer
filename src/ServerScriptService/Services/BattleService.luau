--!strict
-- Server-authoritative Arena Auto-Battle resolver (GameConfig.BATTLE_MODE = "ArenaAutoBattle").
--
-- Pipeline:
--   1. ShowdownService.ResolveMatch computes per-slot effective stats with the v2 synergies already applied
--      (Platform Trio +5, Collab +8, Beef +5 head-to-head). Its Steps double as the 6-stat "reveal" the HUD plays.
--   2. Synergies are converted into battle modifiers:
--        Collab   -> team damage buff per active pair
--        Beef     -> Beef winner drains Drama from the rival
--        Trending -> doubles the scaling term of that stat for everyone (inside BattleEngine)
--        STEAL    -> the victim's Steal Shield carries into the arena as extra Sponsor Shield
--   3. BattleEngine.Simulate runs the seeded HP fight. The seed + inputs are returned so it can be replayed.
--
-- The returned table keeps the ShowdownResult shape (TrendingCategory, Steps, Standings) so payouts in
-- DraftAndTableService and the legacy HUD keep working, plus Mode = "ArenaAutoBattle" and Battle = {...}.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleEngine = require(ReplicatedStorage.Shared.BattleEngine)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local StreamerPublicConfig = require(ReplicatedStorage.Shared.StreamerPublicConfig)
local ShowdownService = require(script.Parent.ShowdownService)

local BattleService = {}

export type BattleBoardInput = ShowdownService.SeatBoardInput & {
	StealShielded: boolean?,
	Team: number?,
}

local seedRng = Random.new()

local function countCollabPairs(slots: { [string]: string }): number
	local set: { [string]: boolean } = {}
	for _, id in pairs(slots) do
		set[id] = true
	end
	local n = 0
	for _, pair in ipairs(StreamerPublicConfig.SYNERGY_PAIRS) do
		if pair.Type == "Collab" and set[pair.StreamerA] and set[pair.StreamerB] then
			n += 1
		end
	end
	return n
end

local function isBeefBanner(tag: string): boolean
	for _, pair in ipairs(StreamerPublicConfig.SYNERGY_PAIRS) do
		if pair.Type == "Beef" and pair.BannerText == tag then
			return true
		end
	end
	return false
end

-- Builds BattleEngine fighters from boards. Exposed so the balance sim uses the exact same conversion.
function BattleService.BuildFighters(
	boards: { BattleBoardInput },
	trending: GameConfig.StatKey
): ({ BattleEngine.FighterInput }, any)
	local showdown = ShowdownService.ResolveMatch(boards, trending)
	local cfg = GameConfig.BATTLE

	local statsBySeat: { [string]: { [string]: number } } = {}
	for _, b in ipairs(boards) do
		statsBySeat[b.SeatId] = {}
	end

	for _, step in ipairs(showdown.Steps) do
		local beefWinner: string? = nil
		for _, entry in ipairs(step.Entries) do
			statsBySeat[entry.SeatId][step.Category] = entry.EffectiveStat
			for _, tag in ipairs(entry.SynergyTags) do
				if isBeefBanner(tag) then
					beefWinner = entry.SeatId
				end
			end
		end
		-- Beef -> Drama drain: the winner of the beef clash steals Drama from every other seat in that clash.
		if beefWinner then
			for _, entry in ipairs(step.Entries) do
				local s = statsBySeat[entry.SeatId]
				if entry.SeatId == beefWinner then
					s.Drama = (s.Drama or 0) + cfg.BeefDramaDrain
				else
					s.Drama = math.max(0, (s.Drama or 0) - cfg.BeefDramaDrain)
				end
			end
		end
	end

	local fighters: { BattleEngine.FighterInput } = {}
	for idx, b in ipairs(boards) do
		local st = statsBySeat[b.SeatId]
		table.insert(fighters, {
			Id = b.SeatId,
			Team = b.Team or idx,
			Stats = {
				Popularity = st.Popularity or 0,
				Wealth = st.Wealth or 0,
				Comedy = st.Comedy or 0,
				Influence = st.Influence or 0,
				Drama = st.Drama or 0,
				Grind = st.Grind or 0,
			},
			DamageBuffPct = countCollabPairs(b.Slots) * cfg.CollabDamageBuffPerPair,
			BonusShield = if b.StealShielded then cfg.StealShieldBattleShield else 0,
		})
	end
	return fighters, showdown
end

function BattleService.ResolveMatch(boards: { BattleBoardInput }, trending: GameConfig.StatKey, seed: number?): any
	local fighters, showdown = BattleService.BuildFighters(boards, trending)
	local battleSeed = seed or seedRng:NextInteger(1, 2 ^ 31 - 1)
	local battle = BattleEngine.Simulate(fighters, {
		Seed = battleSeed,
		Trending = trending,
		RecordEvents = true,
	})

	-- Re-rank Standings by battle placement. TotalPoints = HP left so the legacy HUD shows something meaningful.
	local placeOf: { [string]: number } = {}
	for i, id in ipairs(battle.Placements) do
		placeOf[id] = i
	end
	local standings = {}
	for _, row in ipairs(showdown.Standings) do
		local r = table.clone(row)
		r.Placement = placeOf[row.SeatId] or #battle.Placements
		r.TotalPoints = battle.FinalHp[row.SeatId] or 0
		table.insert(standings, r)
	end
	table.sort(standings, function(a, b)
		return a.Placement < b.Placement
	end)

	-- Reveal steps carry no points in this mode.
	for _, step in ipairs(showdown.Steps) do
		for _, entry in ipairs(step.Entries) do
			entry.PointsAwarded = 0
		end
	end

	return {
		Mode = "ArenaAutoBattle",
		TrendingCategory = trending,
		Steps = showdown.Steps,
		Standings = standings,
		Battle = {
			Seed = battle.Seed,
			Rounds = battle.Rounds,
			EndedByTimeout = battle.EndedByTimeout,
			Placements = battle.Placements,
			FinalHp = battle.FinalHp,
			Derived = battle.Derived,
			Events = battle.Events,
			Fighters = fighters, -- full replay input: BattleEngine.Simulate(Fighters, { Seed, Trending })
		},
	}
end

return BattleService
