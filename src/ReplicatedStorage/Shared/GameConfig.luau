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
	Popularity = {
		Icon = "👑",
		Color = Color3.fromRGB(255, 196, 45),
		WinAnimKey = "Popularity_Win",
		LoseAnimKey = "Popularity_Lose",
	},
	Wealth = {
		Icon = "💵",
		Color = Color3.fromRGB(68, 214, 98),
		WinAnimKey = "Wealth_Win",
		LoseAnimKey = "Wealth_Lose",
	},
	Comedy = {
		Icon = "🎤",
		Color = Color3.fromRGB(255, 132, 56),
		WinAnimKey = "Comedy_Win",
		LoseAnimKey = "Comedy_Lose",
	},
	Influence = {
		Icon = "💬",
		Color = Color3.fromRGB(82, 178, 255),
		WinAnimKey = "Influence_Win",
		LoseAnimKey = "Influence_Lose",
	},
	Drama = {
		Icon = "🚨",
		Color = Color3.fromRGB(255, 62, 85),
		WinAnimKey = "Drama_Win",
		LoseAnimKey = "Drama_Lose",
	},
	Grind = {
		Icon = "🎧",
		Color = Color3.fromRGB(178, 102, 255),
		WinAnimKey = "Grind_Win",
		LoseAnimKey = "Grind_Lose",
	},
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
	Common = Color3.fromRGB(195, 203, 214),
	Rare = Color3.fromRGB(64, 210, 255),
	Epic = Color3.fromRGB(178, 92, 255),
	Legendary = Color3.fromRGB(255, 174, 36),
	Mythic = Color3.fromRGB(255, 58, 212),
	Secret = Color3.fromRGB(255, 255, 120),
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
	FreeStealEveryNStreak = 3, -- +1 Free Steal at streak 3, 6, 9... (capped at 1 free held)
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
	{ Name = "Garage Streamer", MinTrophies = 0, CashMultiplier = 1.00 },
	{ Name = "Affiliate", MinTrophies = 100, CashMultiplier = 1.10 },
	{ Name = "Partner", MinTrophies = 250, CashMultiplier = 1.25 },
	{ Name = "Mainstage Icon", MinTrophies = 600, CashMultiplier = 1.35 },
	{ Name = "Hall of Clout", MinTrophies = 1500, CashMultiplier = 1.50 },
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
	{
		Count = 25,
		RewardType = "CosmeticAndSteal",
		CosmeticId = "Chair_RGBRingLight",
		FreeSteals = 1,
		Label = "RGB Ring-Light Chair & +1 Free Steal",
	},
	{ Count = 50, RewardType = "CollectorLuck", BonusLuck = 0.25, Label = "Permanent +0.25x Collector Luck" },
	{
		Count = 75,
		RewardType = "MaxIndexFlex",
		CosmeticId = "Chair_DiamondFeastDesk",
		Title = "100% INDEXED",
		Label = "Diamond Feast Desk & Golden Title",
	},
}
GameConfig.INDEX_MILESTONES = INDEX_MILESTONES

export type GamepassInfo = { Id: number, PriceRobux: number, Name: string }

-- Replace 0 placeholders with real Studio Developer Product & GamePass IDs before publishing
local GAMEPASSES: { [string]: GamepassInfo } = {
	ProRooftopVIP = { Id = 0, PriceRobux = 99, Name = "Instant Pro Rooftop VIP" },
	MythicLuck2x = { Id = 0, PriceRobux = 149, Name = "2x Mythic Luck" },
	ClipItBazooka = { Id = 0, PriceRobux = 199, Name = "Clip-It Paparazzi Bazooka" },
}
GameConfig.GAMEPASSES = GAMEPASSES

GameConfig.DEV_PRODUCTS = {
	SeeBest = { Id = 0, PriceRobux = 15, Name = "See Best Stat", IsRandom = false },
	Reroll = { Id = 0, PriceRobux = 29, Name = "Reroll Streamer", IsRandom = true },
	Shuffle = { Id = 0, PriceRobux = 29, Name = "Shuffle Slots", IsRandom = false },
	RevealAll = { Id = 0, PriceRobux = 39, Name = "Reveal All Stats (Match)", IsRandom = false },
	Steal = { Id = 0, PriceRobux = 49, Name = "Steal & Swap Slot", IsRandom = false },
	ExtraSpin = { Id = 0, PriceRobux = 49, Name = "+1 Extra Spin", IsRandom = true },
	SaveStreakTier1 = { Id = 0, PriceRobux = 29, Name = "Save Streak (5-9)", IsRandom = false },
	SaveStreakTier2 = { Id = 0, PriceRobux = 59, Name = "Save Streak (10-24)", IsRandom = false },
	SaveStreakTier3 = { Id = 0, PriceRobux = 99, Name = "Save Streak (25+)", IsRandom = false },
}

GameConfig.COSMETIC_SHOP = {
	Chair_PlasticLawn = { Name = "Plastic Lawn Chair", CostCash = 0, Category = "Chair" },
	Chair_GamingRGB = { Name = "RGB Pro Throne", CostCash = 750, Category = "Chair" },
	Chair_KiddiePool = { Name = "Hot-Tub Stream Pool", CostCash = 2200, Category = "Chair" },
	Chair_GoldVault = { Name = "Mr. Feast Gold Desk", CostCash = 6500, Category = "Chair" },
	Emote_ClipThatSign = { Name = "Neon CLIP THAT Finisher", CostCash = 1200, Category = "Finisher" },
	Emote_SadViolin = { Name = "Tiny Violin on Loser", CostCash = 1800, Category = "Finisher" },
	Title_ClipFarmer = { Name = "Clip Farmer", CostCash = 500, Category = "Title" },
	Title_Cancelled10x = { Name = "Cancelled 10x", CostCash = 2500, Category = "Title" },
}

-- Shared placeholder animation IDs (Builder swaps in 12 uploaded R15 Animation asset IDs)
GameConfig.SHARED_GAGS = {
	Popularity_Win = "rbxassetid://0",
	Popularity_Lose = "rbxassetid://0",
	Wealth_Win = "rbxassetid://0",
	Wealth_Lose = "rbxassetid://0",
	Comedy_Win = "rbxassetid://0",
	Comedy_Lose = "rbxassetid://0",
	Influence_Win = "rbxassetid://0",
	Influence_Lose = "rbxassetid://0",
	Drama_Win = "rbxassetid://0", -- Red "CANCELLED" lightning strike pose
	Drama_Lose = "rbxassetid://0",
	Grind_Win = "rbxassetid://0",
	Grind_Lose = "rbxassetid://0",
}

-- ===================================================================================
-- v4 additions (Phase 1-2). Old behavior is kept behind the flags below; see docs/DESIGN_DECISIONS.md.
-- ===================================================================================

-- "ArenaAutoBattle" (default): HP auto-battle driven by the 6 drafted stats (BattleEngine.luau).
-- "CategoryClash": legacy v2 6-category point clash (ShowdownService.luau), kept as a fast mode.
GameConfig.BATTLE_MODE = "ArenaAutoBattle"

-- Parody / likeness guardrails. Both MUST stay false for release: no real photos of real people
-- and no avatars cloned from real creators' Roblox accounts. Cards use original illustrated art.
GameConfig.LIKENESS = {
	UseRealAccountAvatars = false, -- legacy: Players:CreateHumanoidModelFromUserId / rbxthumb headshots
	UseRealPhotoGameAssets = false, -- legacy: rbxgameasset://Images/STR_xxx real photographs
}

-- Luck. "MythicSecretOnly" (default): the multiplier scales ONLY the Mythic and Secret weights and the
-- extra mass is taken from Common, so every distribution still totals exactly 100%.
-- "TierTables": legacy v2 hand-tuned tier tables in OddsCalculator.
GameConfig.LUCK = {
	Model = "MythicSecretOnly",
	BaseMultiplier = 1.0,
	PassBonus = 1.0, -- 2x Mythic Luck pass: 1.0 + 1.0 = 2x
	CollectorBonus = 0.25, -- Index 50/75 milestone
	MaxMultiplier = 5.0,
}

-- HP auto-battle tuning (pure engine in Shared/BattleEngine.luau). Every number here is tunable and
-- validated by the headless balance simulation (ServerStorage/Tools/BalanceSim.luau).
-- Tuned 2026-11-28 (candidate C3, Influence trimmed): max single-stat dominance ~59% (target <= 60%). See docs/balance/.
GameConfig.BATTLE = {
	MaxRounds = 30,
	-- Grind -> Max HP
	HpBase = 520,
	HpPerGrind = 5.6,
	-- Popularity -> base attack damage
	DamageBase = 30,
	DamagePerPopularity = 0.24,
	-- Wealth -> crit multiplier + Sponsor Shield (absorbs damage before HP)
	CritChance = 0.15,
	CritMultBase = 1.5,
	CritMultPerWealth = 0.0125,
	ShieldPerWealth = 3.0,
	-- Comedy -> dodge chance + Roast Stun (target skips its next turn)
	DodgePerComedy = 0.0032,
	DodgeCap = 0.35,
	StunPerComedy = 0.002,
	StunCap = 0.2,
	-- Influence -> multi-hit chance + Chat Swarm (undodgeable burst every N of the fighter's turns)
	MultiHitPerInfluence = 0.0018,
	MultiHitCap = 0.45,
	SwarmEveryNTurns = 3,
	SwarmPerInfluence = 0.25,
	-- Drama -> applies "CANCELLED" damage-over-time on hit, and cleanses DoT on yourself
	DotApplyPerDrama = 0.0065,
	DotApplyCap = 0.5,
	DotTickPerDrama = 0.42,
	DotTurns = 3,
	CleansePerDrama = 0.0075,
	CleanseCap = 0.75,
	-- Synergy -> battle modifiers
	TrendingScalingMultiplier = 2, -- Trending doubles the scaling term of its stat for everyone
	CollabDamageBuffPerPair = 0.06, -- team buff per active Collab pair
	BeefDramaDrain = 10, -- Beef winner steals this much Drama from the rival
	StealShieldBattleShield = 60, -- STEAL victim enters the arena with this much extra Sponsor Shield
}

-- Bot draft skill (DraftAndTableService). Chance per spin that the bot picks the best open slot.
GameConfig.BOT_SKILL = {
	Easy = { BestPickChance = 0.35, UsesBattleWeights = false },
	Normal = { BestPickChance = 0.75, UsesBattleWeights = false },
	Hard = { BestPickChance = 1.0, UsesBattleWeights = true },
	FirstMatchSkill = "Easy", -- onboarding target: 80%+ Match-1 win rate
	DefaultSkill = "Normal",
	RedemptionSkill = "Hard",
}

-- Original illustrated UI icons (Figma-generated sheet, keyed + sliced by tools/blender/slice_icon_sheet.py,
-- uploaded 2026-11-28). Source PNGs: assets/ui/icons/*.png. Manifest: assets/ui/icons_manifest.json.
GameConfig.UI_ICONS = {
	Free = "rbxassetid://82010825536757",
	Shop = "rbxassetid://102178016588479",
	Skins = "rbxassetid://112225262424238",
	Titles = "rbxassetid://78030608920628",
	Profile = "rbxassetid://76142837150190",
	WinRoad = "rbxassetid://77996514845437",
	Index = "rbxassetid://137961249970867",
	Crates = "rbxassetid://105629869882193",
	Luck = "rbxassetid://77810199457195",
	StarterPack = "rbxassetid://126877278288366",
	Premium = "rbxassetid://73142916230518",
	Quests = "rbxassetid://88242436876365",
}

-- Sound effects. Original ElevenLabs SFX live in assets/audio/sfx/*.mp3; paste each uploaded rbxassetid here.
-- An empty Id uses the Fallback (soft built-in sound) so nothing breaks before upload.
GameConfig.AUDIO = {
	Click = { Id = "", Fallback = "rbxasset://sounds/button.wav", Volume = 0.35, Pitch = 0.85 },
	Hover = { Id = "", Fallback = "", Volume = 0.12, Pitch = 1 },
	Open = { Id = "", Fallback = "rbxasset://sounds/swoosh.wav", Volume = 0.25, Pitch = 1.1 },
	Deny = { Id = "", Fallback = "rbxasset://sounds/button.wav", Volume = 0.3, Pitch = 0.6 },
	RevealRare = { Id = "", Fallback = "rbxasset://sounds/victory.wav", Volume = 0.5, Pitch = 1.2 },
	ReelTick = { Id = "", Fallback = "rbxasset://sounds/button.wav", Volume = 0.2, Pitch = 1.3 },
	Lock = { Id = "", Fallback = "rbxasset://sounds/button.wav", Volume = 0.45, Pitch = 0.7 },
	Victory = { Id = "", Fallback = "rbxasset://sounds/victory.wav", Volume = 0.6, Pitch = 1 },
}

-- Meta progression tables (display data for the Phase 3 screens; server claim logic lands in Phase 6).
GameConfig.DAILY_REWARDS = {
	{ Day = 1, Label = "$500", Cash = 500 },
	{ Day = 2, Label = "$750", Cash = 750 },
	{ Day = 3, Label = "$1,000", Cash = 1000 },
	{ Day = 4, Label = "🎲 Reroll", FreeRerolls = 1 },
	{ Day = 5, Label = "$1,500", Cash = 1500 },
	{ Day = 6, Label = "$2,000", Cash = 2000 },
	{ Day = 7, Label = "🪑 Chair", CosmeticId = "Chair_GamingRGB" },
}
GameConfig.PLAYTIME_REWARDS = {
	{ Minutes = 5, Label = "$150" },
	{ Minutes = 15, Label = "$400" },
	{ Minutes = 30, Label = "🎲 Reroll" },
	{ Minutes = 60, Label = "$1,500" },
}
GameConfig.WIN_ROAD = {
	{ Wins = 1, Label = "$250" },
	{ Wins = 3, Label = "🎲 Free Reroll" },
	{ Wins = 5, Label = "$750" },
	{ Wins = 10, Label = "🏙 PRO ROOFTOP" },
	{ Wins = 15, Label = "🏷 Title: Clip Farmer" },
	{ Wins = 25, Label = "🦹 Free Steal" },
	{ Wins = 50, Label = "🪑 Gold Desk Chair" },
}
GameConfig.DAILY_QUESTS = {
	{ Id = "Q_Play3", Label = "Play 3 matches", Goal = 3, Reward = "$300" },
	{ Id = "Q_Win1Trending", Label = "Win with the Trending stat as your best", Goal = 1, Reward = "$400" },
	{ Id = "Q_Kickoff3", Label = "Draft 3 Kickoff streamers in one match", Goal = 1, Reward = "🎲 Reroll" },
}

-- Every UI / battle animation duration and easing lives here so it is tunable (Phase 5 fills the rest).
GameConfig.ANIM = {
	BattleIntroSeconds = 1.2,
	BattleStatRevealSeconds = 0.45,
	BattleEventSeconds = 0.42,
	BattleFinalBlowSlowMo = 0.35,
	BattleMaxPlaybackSeconds = 22,
	HpBarTweenSeconds = 0.25,
	DamagePopRiseSeconds = 0.7,
	DamagePopEasing = Enum.EasingStyle.Quad,
}

return GameConfig
