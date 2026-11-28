--!strict
-- Shared constants, economy tuning, compliance settings, and product IDs for BUILD A STREAMER (v2.0)

local GameConfig = {}

export type StatKey = string
export type PlatformKey = string
export type RarityKey = string

local STAT_ORDER: { StatKey } = {
	"Popularity",
	"Wealth",
	"Comedy",
	"Influence",
	"Drama",
	"Grind",
}
GameConfig.STAT_ORDER = STAT_ORDER

GameConfig.STAT_META = {
	Popularity = { Icon = "👑", Color = Color3.fromRGB(255, 196, 45), WinAnimKey = "Popularity_Win", LoseAnimKey = "Popularity_Lose" },
	Wealth     = { Icon = "💵", Color = Color3.fromRGB(68, 214, 98),  WinAnimKey = "Wealth_Win",     LoseAnimKey = "Wealth_Lose" },
	Comedy     = { Icon = "🎤", Color = Color3.fromRGB(255, 132, 56), WinAnimKey = "Comedy_Win",     LoseAnimKey = "Comedy_Lose" },
	Influence  = { Icon = "💬", Color = Color3.fromRGB(82, 178, 255), WinAnimKey = "Influence_Win",  LoseAnimKey = "Influence_Lose" },
	Drama      = { Icon = "🚨", Color = Color3.fromRGB(255, 62, 85),  WinAnimKey = "Drama_Win",      LoseAnimKey = "Drama_Lose" },
	Grind      = { Icon = "🎧", Color = Color3.fromRGB(178, 102, 255),WinAnimKey = "Grind_Win",      LoseAnimKey = "Grind_Lose" },
}

local RARITY_ORDER: { RarityKey } = {
	"Common",
	"Rare",
	"Epic",
	"Legendary",
	"Mythic",
	"Secret",
}
GameConfig.RARITY_ORDER = RARITY_ORDER

GameConfig.RARITY_COLORS = {
	Common    = Color3.fromRGB(195, 203, 214),
	Rare      = Color3.fromRGB(64, 210, 255),
	Epic      = Color3.fromRGB(178, 92, 255),
	Legendary = Color3.fromRGB(255, 174, 36),
	Mythic    = Color3.fromRGB(255, 58, 212),
	Secret    = Color3.fromRGB(255, 255, 120),
}

-- Timing constants (~70s total match budget)
GameConfig.TIMING = {
	BotBackfill1v1Seconds = 3,
	BotBackfill4PSeconds = 8,
	TrendingRevealSeconds = 2,
	RoundDraftSeconds = 15,
	LastChanceWindowSeconds = 6,
	ExtraSpinPickSeconds = 8,
	ClashCategorySeconds = 1.5, -- 6 * 1.5s = 9s total Showdown
	StreakDecisionSeconds = 8,
}

-- Synergy & Scoring constants (v2.0)
GameConfig.SYNERGY = {
	PlatformSetMinimum = 3,
	PlatformSetBonus = 5,
	CollabBonus = 8,
	BeefDrainAmount = 5, -- Higher Drama card drains +5 from rival in head-to-head Beef clash
	TrendingPointMultiplier = 2,
	FFA_RankPoints = { 3, 2, 1, 0 },
}

-- Pity & F2P Loop constants
GameConfig.PITY = {
	FirstMatchGuaranteedMythicRound = 4,
	ConsecutiveLossesForComeback = 2,
	ComebackGuaranteedRound = 3, -- Guarantees Epic+ on Round 3 when LossStreak >= 2
	FreeStealEveryNStreak = 3,   -- +1 Free Steal at streak 3, 6, 9... (capped at 1 free held)
	MaxHeldFreeStealTokens = 1,
}

-- Payouts & Progression
GameConfig.REWARDS = {
	Match1v1WinCash = 150,
	Match1v1LossCash = 40,
	Match1v1WinTrophies = 15,
	Match4P_CashByPlace = { 300, 150, 40, 40 },
	Match4P_TrophiesByPlace = { 25, 10, 0, 0 },
	ProRooftopMinWins = 10,
	ProRooftopMinTrophies = 250,
}

GameConfig.TROPHY_RANKS = {
	{ Name = "Garage Streamer", MinTrophies = 0,    CashMultiplier = 1.00 },
	{ Name = "Affiliate",       MinTrophies = 100,  CashMultiplier = 1.10 },
	{ Name = "Partner",         MinTrophies = 250,  CashMultiplier = 1.25 },
	{ Name = "Mainstage Icon",  MinTrophies = 600,  CashMultiplier = 1.35 },
	{ Name = "Hall of Clout",   MinTrophies = 1500, CashMultiplier = 1.50 },
}

export type IndexMilestone = {
	Count: number,
	RewardType: string,
	Label: string,
	Cash: number?,
	FreeRerolls: number?,
	FreeSteals: number?,
	CosmeticId: string?,
	BonusLuck: number?,
	Title: string?,
}

local INDEX_MILESTONES: { IndexMilestone } = {
	{ Count = 10, RewardType = "CashAndReroll", Cash = 1000, FreeRerolls = 1, Label = "+1,000 Cash & +1 Free Reroll" },
	{ Count = 25, RewardType = "CosmeticAndSteal", CosmeticId = "Chair_RGBRingLight", FreeSteals = 1, Label = "RGB Ring-Light Chair & +1 Free Steal" },
	{ Count = 50, RewardType = "CollectorLuck", BonusLuck = 0.25, Label = "Permanent +0.25x Collector Luck" },
	{ Count = 75, RewardType = "MaxIndexFlex", CosmeticId = "Chair_DiamondFeastDesk", Title = "100% INDEXED", Label = "Diamond Feast Desk & Golden Title" },
}
GameConfig.INDEX_MILESTONES = INDEX_MILESTONES

export type GamepassInfo = { Id: number, PriceRobux: number, Name: string }

-- Replace 0 placeholders with real Studio Developer Product & GamePass IDs before publishing
local GAMEPASSES: { [string]: GamepassInfo } = {
	ProRooftopVIP = { Id = 0, PriceRobux = 99,  Name = "Instant Pro Rooftop VIP" },
	MythicLuck2x  = { Id = 0, PriceRobux = 149, Name = "2x Mythic Luck" },
	ClipItBazooka = { Id = 0, PriceRobux = 199, Name = "Clip-It Paparazzi Bazooka" },
}
GameConfig.GAMEPASSES = GAMEPASSES

GameConfig.DEV_PRODUCTS = {
	SeeBest          = { Id = 0, PriceRobux = 15, Name = "See Best Stat", IsRandom = false },
	Reroll           = { Id = 0, PriceRobux = 29, Name = "Reroll Streamer", IsRandom = true },
	Shuffle          = { Id = 0, PriceRobux = 29, Name = "Shuffle Slots", IsRandom = false },
	RevealAll        = { Id = 0, PriceRobux = 39, Name = "Reveal All Stats (Match)", IsRandom = false },
	Steal            = { Id = 0, PriceRobux = 49, Name = "Steal & Swap Slot", IsRandom = false },
	ExtraSpin        = { Id = 0, PriceRobux = 49, Name = "+1 Extra Spin", IsRandom = true },
	SaveStreakTier1  = { Id = 0, PriceRobux = 29, Name = "Save Streak (5-9)", IsRandom = false },
	SaveStreakTier2  = { Id = 0, PriceRobux = 59, Name = "Save Streak (10-24)", IsRandom = false },
	SaveStreakTier3  = { Id = 0, PriceRobux = 99, Name = "Save Streak (25+)", IsRandom = false },
}

GameConfig.COSMETIC_SHOP = {
	Chair_PlasticLawn   = { Name = "Plastic Lawn Chair",     CostCash = 0,     Category = "Chair" },
	Chair_GamingRGB     = { Name = "RGB Pro Throne",         CostCash = 750,   Category = "Chair" },
	Chair_KiddiePool    = { Name = "Hot-Tub Stream Pool",    CostCash = 2200,  Category = "Chair" },
	Chair_GoldVault     = { Name = "Mr. Feast Gold Desk",    CostCash = 6500,  Category = "Chair" },
	Emote_ClipThatSign  = { Name = "Neon CLIP THAT Finisher",CostCash = 1200,  Category = "Finisher" },
	Emote_SadViolin     = { Name = "Tiny Violin on Loser",   CostCash = 1800,  Category = "Finisher" },
	Title_ClipFarmer    = { Name = "Clip Farmer",            CostCash = 500,   Category = "Title" },
	Title_Cancelled10x  = { Name = "Cancelled 10x",          CostCash = 2500,  Category = "Title" },
}

-- Shared placeholder animation IDs (Builder swaps in 12 uploaded R15 Animation asset IDs)
GameConfig.SHARED_GAGS = {
	Popularity_Win  = "rbxassetid://0",
	Popularity_Lose = "rbxassetid://0",
	Wealth_Win      = "rbxassetid://0",
	Wealth_Lose     = "rbxassetid://0",
	Comedy_Win      = "rbxassetid://0",
	Comedy_Lose     = "rbxassetid://0",
	Influence_Win   = "rbxassetid://0",
	Influence_Lose  = "rbxassetid://0",
	Drama_Win       = "rbxassetid://0", -- Red "CANCELLED" lightning strike pose
	Drama_Lose      = "rbxassetid://0",
	Grind_Win       = "rbxassetid://0",
	Grind_Lose      = "rbxassetid://0",
}

return GameConfig
