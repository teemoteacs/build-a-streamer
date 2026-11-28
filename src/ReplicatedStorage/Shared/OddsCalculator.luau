--!strict
-- Shared deterministic Odds Calculator used by BOTH the Server RNG and Client [?] Pre-Purchase Odds Modal.
-- Guarantees 100% mathematical parity for Roblox Paid Random Items & Probability Modifier compliance.

local GameConfig = require(script.Parent.GameConfig)

local OddsCalculator = {}

export type LuckTierKey = "Base_1x" | "Collector_1_25x" | "Pass_2x" | "PassAndCollector_2_25x"

-- Exact percentage tables (each row sums to exactly 100.0%)
local WEIGHT_TABLES: { [LuckTierKey]: { [GameConfig.RarityKey]: number } } = {
	Base_1x = {
		Common = 48.0,
		Rare = 28.0,
		Epic = 15.0,
		Legendary = 6.5,
		Mythic = 2.2,
		Secret = 0.3,
	},
	Collector_1_25x = {
		Common = 43.5,
		Rare = 28.5,
		Epic = 17.0,
		Legendary = 7.8,
		Mythic = 2.8,
		Secret = 0.4,
	},
	Pass_2x = {
		Common = 33.0,
		Rare = 28.0,
		Epic = 21.0,
		Legendary = 12.5,
		Mythic = 4.8,
		Secret = 0.7,
	},
	PassAndCollector_2_25x = {
		Common = 29.5,
		Rare = 27.5,
		Epic = 22.5,
		Legendary = 14.0,
		Mythic = 5.6,
		Secret = 0.9,
	},
}

export type PlayerLuckContext = {
	Has2xLuckPass: boolean,
	HasCollectorBonus: boolean,
	ComebackPityActive: boolean, -- True when LossStreak >= 2 (Round 3 guaranteed Epic+)
	FirstMatchPityActive: boolean, -- True on Match #1 vs AI (Round 4 guaranteed Mythic)
}

function OddsCalculator.ResolveTierKey(ctx: PlayerLuckContext): (LuckTierKey, number)
	if ctx.Has2xLuckPass and ctx.HasCollectorBonus then
		return "PassAndCollector_2_25x", 2.25
	elseif ctx.Has2xLuckPass then
		return "Pass_2x", 2.0
	elseif ctx.HasCollectorBonus then
		return "Collector_1_25x", 1.25
	end
	return "Base_1x", 1.0
end

-- Returns exact percentage distribution (summing to 100.0) for a given round & player state.
-- If isComebackPityRound is true, Common & Rare become 0% and Epic+ weights are normalized to 100%.
function OddsCalculator.GetExactPercentages(
	ctx: PlayerLuckContext,
	isComebackPityRound: boolean?,
	isFirstMatchMythicRound: boolean?
): { [GameConfig.RarityKey]: number }
	if isFirstMatchMythicRound then
		return {
			Common = 0,
			Rare = 0,
			Epic = 0,
			Legendary = 0,
			Mythic = 100.0,
			Secret = 0,
		}
	end

	local tierKey = OddsCalculator.ResolveTierKey(ctx)
	local base = WEIGHT_TABLES[tierKey]

	if not isComebackPityRound then
		return table.clone(base)
	end

	-- Normalize Epic, Legendary, Mythic, Secret to 100%
	local epicPlusSum = base.Epic + base.Legendary + base.Mythic + base.Secret
	return {
		Common = 0,
		Rare = 0,
		Epic = math.round((base.Epic / epicPlusSum) * 1000) / 10,
		Legendary = math.round((base.Legendary / epicPlusSum) * 1000) / 10,
		Mythic = math.round((base.Mythic / epicPlusSum) * 1000) / 10,
		Secret = math.round((base.Secret / epicPlusSum) * 1000) / 10,
	}
end

function OddsCalculator.RollRarity(
	rng: Random,
	ctx: PlayerLuckContext,
	isComebackPityRound: boolean?,
	isFirstMatchMythicRound: boolean?
): GameConfig.RarityKey
	local dist = OddsCalculator.GetExactPercentages(ctx, isComebackPityRound, isFirstMatchMythicRound)
	local total = 0
	for _, rarity in ipairs(GameConfig.RARITY_ORDER) do
		total += dist[rarity]
	end

	local roll = rng:NextNumber(0, total)
	local cumulative = 0
	for _, rarity in ipairs(GameConfig.RARITY_ORDER) do
		cumulative += dist[rarity]
		if roll <= cumulative and dist[rarity] > 0 then
			return rarity
		end
	end
	return "Common"
end

return OddsCalculator
