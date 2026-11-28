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

-- Luck multiplier shown in the HUD as "LUCK: 2x". Only scales Mythic + Secret (see GameConfig.LUCK).
function OddsCalculator.GetLuckMultiplier(ctx: PlayerLuckContext): number
	local cfg = GameConfig.LUCK
	local mult = cfg.BaseMultiplier
	if ctx.Has2xLuckPass then
		mult += cfg.PassBonus
	end
	if ctx.HasCollectorBonus then
		mult += cfg.CollectorBonus
	end
	return math.clamp(mult, 1, cfg.MaxMultiplier)
end

-- Base table with Mythic and Secret scaled by `luck`; the added weight is removed from Common.
local function applyMythicSecretLuck(base: RarityDistribution, luck: number): RarityDistribution
	local mythic = base.Mythic * luck
	local secret = base.Secret * luck
	local added = (mythic - base.Mythic) + (secret - base.Secret)
	local dist = table.clone(base)
	dist.Mythic = mythic
	dist.Secret = secret
	dist.Common = math.max(0, base.Common - added)
	return dist
end

-- Largest-remainder rounding to 0.1% so displayed (and rolled) odds always total exactly 100.0.
local function normalizeToTenths(raw: { [string]: number }): RarityDistribution
	local total = 0
	for _, rarity in ipairs(GameConfig.RARITY_ORDER) do
		total += raw[rarity] or 0
	end
	local tenths: { [string]: number } = {}
	local remainders = {}
	local assigned = 0
	for idx, rarity in ipairs(GameConfig.RARITY_ORDER) do
		local exact = ((raw[rarity] or 0) / total) * 1000
		local floored = math.floor(exact)
		tenths[rarity] = floored
		assigned += floored
		table.insert(remainders, { Rarity = rarity, Rem = exact - floored, Order = idx })
	end
	table.sort(remainders, function(a, b)
		if a.Rem == b.Rem then
			return a.Order < b.Order
		end
		return a.Rem > b.Rem
	end)
	local i = 1
	while assigned < 1000 do
		local r = remainders[i].Rarity
		tenths[r] += 1
		assigned += 1
		i = (i % #remainders) + 1
	end
	return {
		Common = tenths.Common / 10,
		Rare = tenths.Rare / 10,
		Epic = tenths.Epic / 10,
		Legendary = tenths.Legendary / 10,
		Mythic = tenths.Mythic / 10,
		Secret = tenths.Secret / 10,
	}
end
OddsCalculator.NormalizeToTenths = normalizeToTenths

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

	local base: RarityDistribution
	if GameConfig.LUCK.Model == "TierTables" then
		local tierKey = OddsCalculator.ResolveTierKey(ctx)
		base = WEIGHT_TABLES[tierKey]
	else
		base = normalizeToTenths(
			applyMythicSecretLuck(WEIGHT_TABLES.Base_1x, OddsCalculator.GetLuckMultiplier(ctx)) :: any
		)
	end

	if not isComebackPityRound then
		return table.clone(base)
	end

	return normalizeToTenths({
		Common = 0,
		Rare = 0,
		Epic = base.Epic,
		Legendary = base.Legendary,
		Mythic = base.Mythic,
		Secret = base.Secret,
	})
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
