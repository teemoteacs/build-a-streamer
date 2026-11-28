--!strict
-- Shared deterministic Odds Calculator used by BOTH the Server RNG and Client [?] Pre-Purchase Odds Modal.
-- Guarantees 100% mathematical parity for Roblox Paid Random Items & Probability Modifier compliance.

local GameConfig = require(script.Parent.GameConfig)

local OddsCalculator = {}

export type LuckTierKey = string

export type RarityDistribution = {
	Common: number,
	Rare: number,
	Epic: number,
	Legendary: number,
	Mythic: number,
	Secret: number,
}

local WEIGHT_TABLES: { [LuckTierKey]: RarityDistribution } = {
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
	ComebackPityActive: boolean,
	FirstMatchPityActive: boolean,
}

function OddsCalculator.ResolveTierKey(ctx: PlayerLuckContext): (LuckTierKey, number)
	local key: LuckTierKey = "Base_1x"
	local mult = 1.0
	if ctx.Has2xLuckPass and ctx.HasCollectorBonus then
		key = "PassAndCollector_2_25x"
		mult = 2.25
	elseif ctx.Has2xLuckPass then
		key = "Pass_2x"
		mult = 2.0
	elseif ctx.HasCollectorBonus then
		key = "Collector_1_25x"
		mult = 1.25
	end
	return key, mult
end

function OddsCalculator.GetExactPercentages(
	ctx: PlayerLuckContext,
	isComebackPityRound: boolean?,
	isFirstMatchMythicRound: boolean?
): RarityDistribution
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
		total += (dist :: any)[rarity] :: number
	end

	local roll = rng:NextNumber(0, total)
	local cumulative = 0
	for _, rarity in ipairs(GameConfig.RARITY_ORDER) do
		local w = (dist :: any)[rarity] :: number
		cumulative += w
		if roll <= cumulative and w > 0 then
			return rarity
		end
	end
	return "Common"
end

return OddsCalculator
