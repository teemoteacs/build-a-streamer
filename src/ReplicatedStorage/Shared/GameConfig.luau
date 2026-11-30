--!strict
-- INFLUENCER BATTLE: shared constants, economy, progression tables and feature flags.
-- Every tunable number lives here. Server and client both read it; the server alone acts on it.

local GameConfig = {}

GameConfig.GAME_TITLE = "INFLUENCER BATTLE"
GameConfig.GAME_TAGLINE = "Build the ultimate internet celebrity"
GameConfig.DATA_VERSION = 3

export type StatKey = string
export type PlatformKey = string
export type RarityKey = string

GameConfig.PLATFORM_LABELS = {
	Twich = "Twitch",
	Kickoff = "Kick",
	BloxTube = "YouTube",
	Shorts = "Shorts",
}

local STAT_ORDER: { StatKey } = { "Popularity", "Wealth", "Comedy", "Influence", "Drama", "Grind" }
GameConfig.STAT_ORDER = STAT_ORDER

-- Display + flavour for each stat (StatDefinitions). Glyphs render in Fredoka One without emoji fonts.
GameConfig.STAT_META = {
	Popularity = {
		Icon = "👑",
		Glyph = "★",
		Color = Color3.fromRGB(255, 196, 45),
		Blurb = "Fame and audience size",
		WinAnimKey = "Popularity_Win",
		LoseAnimKey = "Popularity_Lose",
	},
	Wealth = {
		Icon = "💵",
		Glyph = "$",
		Color = Color3.fromRGB(68, 214, 98),
		Blurb = "Money, sponsors, business",
		WinAnimKey = "Wealth_Win",
		LoseAnimKey = "Wealth_Lose",
	},
	Comedy = {
		Icon = "😂",
		Glyph = "HA",
		Color = Color3.fromRGB(255, 132, 56),
		Blurb = "Memes and humor",
		WinAnimKey = "Comedy_Win",
		LoseAnimKey = "Comedy_Lose",
	},
	Influence = {
		Icon = "📣",
		Glyph = "@",
		Color = Color3.fromRGB(82, 178, 255),
		Blurb = "Starts trends, sways opinion",
		WinAnimKey = "Influence_Win",
		LoseAnimKey = "Influence_Lose",
	},
	Drama = {
		Icon = "⚡",
		Glyph = "!",
		Color = Color3.fromRGB(255, 62, 85),
		Blurb = "Playful internet chaos",
		WinAnimKey = "Drama_Win",
		LoseAnimKey = "Drama_Lose",
	},
	Grind = {
		Icon = "⏰",
		Glyph = "24",
		Color = Color3.fromRGB(178, 102, 255),
		Blurb = "Consistency and work ethic",
		WinAnimKey = "Grind_Win",
		LoseAnimKey = "Grind_Lose",
	},
}

local RARITY_ORDER: { RarityKey } = { "Common", "Rare", "Epic", "Legendary", "Mythic", "Secret" }
GameConfig.RARITY_ORDER = RARITY_ORDER

-- Rarity colours from the 3D-block UI kit cards (Secret = the kit's Prismatic).
GameConfig.RARITY_COLORS = {
	Common = Color3.fromRGB(110, 205, 0),
	Rare = Color3.fromRGB(0, 120, 235),
	Epic = Color3.fromRGB(128, 20, 215),
	Legendary = Color3.fromRGB(245, 160, 0),
	Mythic = Color3.fromRGB(225, 30, 80),
	Secret = Color3.fromRGB(110, 90, 255),
}

-- Per-roll stat variance (server RNG). Base ± Variance, clamped to Min..Max.
GameConfig.ROLL = { Variance = 6, Min = 1, Max = 100 }

-- Timing (seconds).
-- Background props modelled in Blender (tools/blender/build_decor.py → assets/models/*.glb), uploaded as Model
-- assets. 0 = not uploaded yet (CityDecor skips it). DECOR_FIX turns a model upright / facing the right way if the
-- importer rotated it (degrees).
GameConfig.DECOR_ASSETS = {
	Blimp = 0,
	Trophy = 0,
	HotAirBalloon = 0,
	Cloud = 0,
	WaterTower = 0,
	HeartBalloon = 0,
}
GameConfig.DECOR_FIX = {} :: { [string]: { Pitch: number?, Yaw: number? } }

-- Lobby movement: double the Roblox default (16) so players get around the rooftop fast.
GameConfig.PLAYER_WALK_SPEED = 32

GameConfig.TIMING = {
	BotBackfill1v1Seconds = 6,
	BotBackfill4PSeconds = 10,
	TrendingRevealSeconds = 2,
	RoundDraftSeconds = 15,
	LastChanceWindowSeconds = 6,
	ExtraSpinPickSeconds = 8,
	ClashCategorySeconds = 1.5,
	StreakDecisionSeconds = 8,
	ResultsSeconds = 4,
}

GameConfig.SYNERGY = {
	PlatformSetMinimum = 3,
	PlatformSetBonus = 5,
	CollabBonus = 8,
	BeefDrainAmount = 5,
	TrendingPointMultiplier = 2,
	FFA_RankPoints = { 3, 2, 1, 0 },
}

-- Free comeback help (never paid).
GameConfig.PITY = {
	FirstMatchGuaranteedMythicRound = 4,
	ConsecutiveLossesForComeback = 2,
	ComebackGuaranteedRound = 3,
	FreeStealEveryNStreak = 3,
	MaxHeldFreeStealTokens = 2,
}

-- Match payouts.
GameConfig.REWARDS = {
	Match1v1WinCash = 150,
	Match1v1LossCash = 40,
	Match1v1WinTrophies = 15,
	Match1v1LossTrophies = 0,
	Match4P_CashByPlace = { 300, 150, 60, 40 },
	Match4P_TrophiesByPlace = { 25, 10, 0, 0 },
	WinXP = 60,
	LossXP = 25,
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

-- Player level from XP: level N needs XP_PER_LEVEL_BASE + (N-1) * XP_PER_LEVEL_STEP to reach N+1.
GameConfig.LEVELS = {
	BaseXP = 100,
	StepXP = 40,
	MaxLevel = 99,
	CashPerLevelUp = 100,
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
	{ Count = 10, RewardType = "CashAndReroll", Cash = 1500, Label = "+$1,500" },
	{
		Count = 25,
		RewardType = "CosmeticAndSteal",
		CosmeticId = "Chair_RGBRingLight",
		-- (was +1 Steal: power-ups are paid only)
		Label = "Ring-Light Chair",
	},
	{ Count = 50, RewardType = "CollectorLuck", BonusLuck = 0.25, Label = "Permanent +0.25x Collector Luck" },
	{
		Count = 75,
		RewardType = "MaxIndexFlex",
		CosmeticId = "Chair_DiamondFeastDesk",
		Title = "100% INDEXED",
		Label = "Diamond Desk & golden title",
	},
}
GameConfig.INDEX_MILESTONES = INDEX_MILESTONES

-- MONETIZATION: optional. No paid random rolls and no paid stat advantage. The one paid luck item is the timed
-- 2x Luck boost (Luck_*): it only raises Mythic/Secret odds on free rolls, and the odds modal shows it.
-- Replace 0 with real IDs from the Creator Dashboard. A 0 ID is never purchasable on a live server.
export type GamepassInfo = { Id: number, PriceRobux: number, Name: string, Description: string }
local GAMEPASSES: { [string]: GamepassInfo } = {
	ProRooftopVIP = {
		Id = 0,
		PriceRobux = 99,
		Name = "Rooftop VIP",
		Description = "Open the Pro Rooftop now instead of at 10 wins. Same tables, same rules, no stat bonus.",
	},
	ClipItBazooka = {
		Id = 0,
		PriceRobux = 199,
		Name = "Confetti Clip Cannon",
		Description = "A cosmetic camera cannon that pops confetti and a CLIPPED! frame on friends.",
	},
}
GameConfig.GAMEPASSES = GAMEPASSES

export type DevProductInfo = {
	Id: number,
	PriceRobux: number,
	Name: string,
	Description: string,
	IsRandom: boolean,
	Grants: { string },
	Tokens: { [string]: number }?, -- power-up tokens added to the profile (Reroll / Reveal / SeeBest / Swap / Steal)
	Cash: number?, -- cash added to the profile (cash packs)
	Icon: string?, -- shop art
	Bonus: string?, -- shop tag, e.g. "+12% BONUS"
	LuckMinutes: number?, -- minutes of 2x Luck added (luck boosts)
}
-- Power-up packs. Set each Id to the developer product you create in Creator Hub (Monetization > Developer
-- Products) with the same price. Id 0 = not on sale on a live server (Studio grants it free for testing).
local function powerPack(name: string, price: number, key: string, count: number): DevProductInfo
	return {
		Id = 0,
		PriceRobux = price,
		Name = name,
		Description = string.format("+%d %s power-up for your next match.", count, key),
		IsRandom = false,
		Grants = {},
		Tokens = { [key] = count },
	}
end
local DEV_PRODUCTS: { [string]: DevProductInfo } = {
	CreatorBundle = {
		Id = 0,
		PriceRobux = 149,
		Name = "Creator Cosmetic Bundle",
		Description = "Neon Studio chair + 'Verified Vibes' title + Gold Confetti finisher. Cosmetic only.",
		IsRandom = false,
		Grants = { "Chair_NeonStudio", "Title_VerifiedVibes", "Emote_GoldConfetti" },
	},
	-- Every power-up is paid, one use per purchase (no free charges, no starter or earned tokens).
	Power_Reroll = powerPack("Reroll", 20, "Reroll", 1),
	Power_Reveal = powerPack("Reveal All", 10, "Reveal", 1),
	Power_SeeBest = powerPack("See Best", 10, "SeeBest", 1),
	Power_Swap = powerPack("Swap", 10, "Swap", 1),
	Power_Steal = powerPack("Steal", 20, "Steal", 1),
	Power_Shuffle = powerPack("Shuffle", 10, "Shuffle", 1),
}
-- Cash packs (the HUD "+" button). Cash only buys cosmetics, so packs never make anyone stronger in a match.
-- Base rate ~24 cash per Robux with a small bonus on bigger packs; a 1v1 win pays 150, so the top pack is
-- roughly 100 wins and buys a couple of rare cosmetics, not the whole shop.
-- Set each Id to the developer product you create in Creator Hub (same price). Id 0 = Studio test grant only.
local function cashPack(name: string, price: number, cash: number, icon: string, bonus: string?): DevProductInfo
	return {
		Id = 0,
		PriceRobux = price,
		Name = name,
		Description = string.format("+$%s cash for cosmetics.", tostring(cash)),
		IsRandom = false,
		Grants = {},
		Cash = cash,
		Icon = icon,
		Bonus = bonus,
	}
end
DEV_PRODUCTS.Cash_1 = cashPack("Pocket Cash", 25, 600, "rbxassetid://110219273582293", nil)
DEV_PRODUCTS.Cash_2 = cashPack("Cash Bundle", 59, 1500, "rbxassetid://79784701334737", "+6% BONUS")
DEV_PRODUCTS.Cash_3 = cashPack("Cash Pile", 119, 3200, "rbxassetid://126299816332417", "+12% BONUS")
DEV_PRODUCTS.Cash_4 = cashPack("Money Bag", 249, 7000, "rbxassetid://132036320392227", "+17% BONUS")
DEV_PRODUCTS.Cash_5 = cashPack("Treasure Chest", 499, 15000, "rbxassetid://87992090111773", "+25% BEST VALUE")
GameConfig.CASH_PACK_ORDER = { "Cash_1", "Cash_2", "Cash_3", "Cash_4", "Cash_5" }
-- 2x Luck boosts (the bottom-right dice). Time stacks; only Mythic + Secret odds go up, Common pays for it.
local function luckPack(name: string, price: number, minutes: number, bonus: string?): DevProductInfo
	return {
		Id = 0,
		PriceRobux = price,
		Name = name,
		Description = string.format("2x Luck for %d minutes (doubles Mythic and Secret odds). Time stacks.", minutes),
		IsRandom = false,
		Grants = {},
		LuckMinutes = minutes,
		Bonus = bonus,
	}
end
DEV_PRODUCTS.Luck_1 = luckPack("Lucky Break", 25, 15, nil)
DEV_PRODUCTS.Luck_2 = luckPack("Lucky Hour", 69, 60, "SAVE 30%")
DEV_PRODUCTS.Luck_3 = luckPack("Lucky Day", 159, 180, "BEST VALUE")
GameConfig.LUCK_PACK_ORDER = { "Luck_1", "Luck_2", "Luck_3" }

-- One-time reward for joining the Roblox group (and liking the game). The stand in the lobby shows these;
-- claiming is not wired yet (Live = false shows "coming soon"). Set GroupId when the group exists.
GameConfig.GROUP_REWARD = {
	Live = false,
	GroupId = 0,
	Cash = 500,
	LuckMinutes = 300, -- 5 hours of 2x Luck
	CosmeticId = "Chair_Beanbag", -- a cheap chair (400 cash in the shop)
}
GameConfig.DEV_PRODUCTS = DEV_PRODUCTS

-- In-match power-ups run on tokens. Tokens come from Robux packs (ProductKey), plus a few earned ones
-- (new players start with 1 of each; Quests / Win Road / streaks give Reroll and Steal). Nothing is free per match.
GameConfig.POWERUPS = {
	Reroll = { FreePerMatch = 0, TokenKey = "Reroll", ProductKey = "Power_Reroll", Label = "REROLL" },
	Swap = { FreePerMatch = 0, TokenKey = "Swap", ProductKey = "Power_Swap", Label = "SWAP" },
	Steal = { FreePerMatch = 0, TokenKey = "Steal", ProductKey = "Power_Steal", Label = "STEAL" },
	Reveal = { FreePerMatch = 0, TokenKey = "Reveal", ProductKey = "Power_Reveal", Label = "REVEAL ALL" },
	SeeBest = { FreePerMatch = 0, TokenKey = "SeeBest", ProductKey = "Power_SeeBest", Label = "SEE BEST" },
	-- Shuffle: randomly re-deals every character you've placed across your filled slots (stats stay hidden, so it's a gamble).
	Shuffle = { FreePerMatch = 0, TokenKey = "Shuffle", ProductKey = "Power_Shuffle", Label = "SHUFFLE" },
}

-- Cash shop: cosmetics only.
GameConfig.COSMETIC_SHOP = {
	Chair_PlasticLawn = { Name = "Plastic Lawn Chair", CostCash = 0, Category = "Chair" },
	Chair_GamingRGB = { Name = "RGB Pro Throne", CostCash = 750, Category = "Chair" },
	Chair_KiddiePool = { Name = "Hot-Tub Stream Pool", CostCash = 2200, Category = "Chair" },
	Chair_GoldVault = { Name = "MrBeast Gold Desk", CostCash = 6500, Category = "Chair" },
	Chair_Beanbag = { Name = "Comfy Beanbag", CostCash = 400, Category = "Chair" },
	Chair_OfficeSwivel = { Name = "Office Swivel", CostCash = 1000, Category = "Chair" },
	Chair_CandyPop = { Name = "Candy Pop Chair", CostCash = 1500, Category = "Chair" },
	Chair_ToxicSlime = { Name = "Toxic Slime Seat", CostCash = 2600, Category = "Chair" },
	Chair_FrostyChill = { Name = "Frosty Chill Chair", CostCash = 3000, Category = "Chair" },
	Chair_StreamerThrone = { Name = "Streamer Throne", CostCash = 3500, Category = "Chair" },
	Chair_GalaxyGamer = { Name = "Galaxy Gamer", CostCash = 5000, Category = "Chair" },
	Chair_LavaLounge = { Name = "Lava Lounge", CostCash = 8000, Category = "Chair" },
	Chair_ShadowRealm = { Name = "Shadow Realm Seat", CostCash = 12000, Category = "Chair" },
	Chair_RGBRingLight = { Name = "Ring-Light Chair", CostCash = -1, Category = "Chair" }, -- reward only
	Chair_DiamondFeastDesk = { Name = "Diamond Desk", CostCash = -1, Category = "Chair" }, -- reward only
	Chair_NeonStudio = { Name = "Neon Studio Chair", CostCash = -1, Category = "Chair" }, -- bundle only
	Emote_ClipThatSign = { Name = "Neon CLIP THAT Finisher", CostCash = 1200, Category = "Finisher" },
	Emote_SadViolin = { Name = "Tiny Violin on Loser", CostCash = 1800, Category = "Finisher" },
	Emote_GoldConfetti = { Name = "Gold Confetti Finisher", CostCash = -1, Category = "Finisher" }, -- bundle only
	Emote_RainbowConfetti = { Name = "Rainbow Confetti Pop", CostCash = 900, Category = "Finisher" },
	Emote_HeartStorm = { Name = "Heart Storm", CostCash = 2000, Category = "Finisher" },
	Emote_MoneyRain = { Name = "Money Rain", CostCash = 3000, Category = "Finisher" },
	Emote_ToxicSplash = { Name = "Toxic Splash", CostCash = 3800, Category = "Finisher" },
	Emote_LightningStrike = { Name = "Lightning Strike", CostCash = 4500, Category = "Finisher" },
	Title_ClipFarmer = { Name = "Clip Farmer", CostCash = 500, Category = "Title" },
	Title_Cancelled10x = { Name = "Cancelled 10x", CostCash = 2500, Category = "Title" },
	Title_MainCharacter = { Name = "Main Character", CostCash = 4000, Category = "Title" },
	Title_Lurker = { Name = "Professional Lurker", CostCash = 250, Category = "Title" },
	Title_JustChatting = { Name = "Just Chatting", CostCash = 750, Category = "Title" },
	Title_TouchGrass = { Name = "Needs To Touch Grass", CostCash = 1000, Category = "Title" },
	Title_Sponsored = { Name = "#Sponsored", CostCash = 1500, Category = "Title" },
	Title_RatioKing = { Name = "Ratio King", CostCash = 2000, Category = "Title" },
	Title_GoingViral = { Name = "Going Viral", CostCash = 3000, Category = "Title" },
	Title_TopDonor = { Name = "Top Donor", CostCash = 5000, Category = "Title" },
	Title_AlgorithmFav = { Name = "Algorithm's Favourite", CostCash = 6500, Category = "Title" },
	Title_Unbannable = { Name = "Unbannable", CostCash = 10000, Category = "Title" },
	Title_VerifiedVibes = { Name = "Verified Vibes", CostCash = -1, Category = "Title" }, -- bundle only
	Title_Rookie = { Name = "Rookie Creator", CostCash = -1, Category = "Title" }, -- Win Road
	Title_Trendsetter = { Name = "Trendsetter", CostCash = -1, Category = "Title" }, -- Win Road
	Title_Legend = { Name = "Internet Legend", CostCash = -1, Category = "Title" }, -- Win Road
}

-- How an equipped chair cosmetic restyles the table chair you sit in (server-side, everyone sees it).
GameConfig.CHAIR_STYLES = {
	Chair_GamingRGB = {
		Color = Color3.fromRGB(40, 40, 52),
		Material = Enum.Material.SmoothPlastic,
		Accent = Color3.fromRGB(255, 60, 200),
	},
	Chair_KiddiePool = {
		Color = Color3.fromRGB(90, 200, 255),
		Material = Enum.Material.Plastic,
		Accent = Color3.fromRGB(255, 255, 255),
	},
	Chair_GoldVault = {
		Color = Color3.fromRGB(255, 196, 50),
		Material = Enum.Material.Metal,
		Accent = Color3.fromRGB(255, 240, 160),
	},
	Chair_RGBRingLight = {
		Color = Color3.fromRGB(240, 240, 248),
		Material = Enum.Material.SmoothPlastic,
		Accent = Color3.fromRGB(60, 230, 255),
	},
	Chair_DiamondFeastDesk = {
		Color = Color3.fromRGB(170, 235, 255),
		Material = Enum.Material.Glass,
		Accent = Color3.fromRGB(255, 255, 255),
	},
	Chair_NeonStudio = {
		Color = Color3.fromRGB(110, 40, 220),
		Material = Enum.Material.SmoothPlastic,
		Accent = Color3.fromRGB(255, 225, 60),
	},
	Chair_Beanbag = {
		Color = Color3.fromRGB(230, 120, 60),
		Material = Enum.Material.Fabric,
		Accent = Color3.fromRGB(255, 200, 120),
	},
	Chair_OfficeSwivel = {
		Color = Color3.fromRGB(70, 74, 86),
		Material = Enum.Material.Fabric,
		Accent = Color3.fromRGB(160, 165, 180),
	},
	Chair_CandyPop = {
		Color = Color3.fromRGB(255, 150, 210),
		Material = Enum.Material.SmoothPlastic,
		Accent = Color3.fromRGB(120, 230, 255),
	},
	Chair_ToxicSlime = {
		Color = Color3.fromRGB(60, 70, 50),
		Material = Enum.Material.SmoothPlastic,
		Accent = Color3.fromRGB(130, 255, 60),
	},
	Chair_FrostyChill = {
		Color = Color3.fromRGB(200, 235, 255),
		Material = Enum.Material.Ice,
		Accent = Color3.fromRGB(120, 200, 255),
	},
	Chair_StreamerThrone = {
		Color = Color3.fromRGB(150, 30, 50),
		Material = Enum.Material.Fabric,
		Accent = Color3.fromRGB(255, 200, 60),
	},
	Chair_GalaxyGamer = {
		Color = Color3.fromRGB(30, 20, 70),
		Material = Enum.Material.SmoothPlastic,
		Accent = Color3.fromRGB(170, 110, 255),
	},
	Chair_LavaLounge = {
		Color = Color3.fromRGB(40, 20, 20),
		Material = Enum.Material.Basalt,
		Accent = Color3.fromRGB(255, 90, 20),
	},
	Chair_ShadowRealm = {
		Color = Color3.fromRGB(15, 15, 20),
		Material = Enum.Material.SmoothPlastic,
		Accent = Color3.fromRGB(255, 40, 70),
	},
}

-- Finisher = the confetti colour scheme that plays on YOUR victory screen (cosmetic only).
GameConfig.FINISHER_TINTS = {
	Emote_GoldConfetti = Color3.fromRGB(255, 205, 50),
	Emote_ClipThatSign = Color3.fromRGB(60, 220, 255),
	Emote_SadViolin = Color3.fromRGB(150, 160, 190),
	Emote_RainbowConfetti = Color3.fromRGB(255, 255, 255),
	Emote_HeartStorm = Color3.fromRGB(255, 70, 130),
	Emote_MoneyRain = Color3.fromRGB(70, 200, 90),
	Emote_ToxicSplash = Color3.fromRGB(130, 255, 60),
	Emote_LightningStrike = Color3.fromRGB(120, 180, 255),
}

-- Placeholder animation IDs (procedural tweens are used until real R15 animations are uploaded).
GameConfig.SHARED_GAGS = {
	Popularity_Win = "rbxassetid://0",
	Popularity_Lose = "rbxassetid://0",
	Wealth_Win = "rbxassetid://0",
	Wealth_Lose = "rbxassetid://0",
	Comedy_Win = "rbxassetid://0",
	Comedy_Lose = "rbxassetid://0",
	Influence_Win = "rbxassetid://0",
	Influence_Lose = "rbxassetid://0",
	Drama_Win = "rbxassetid://0",
	Drama_Lose = "rbxassetid://0",
	Grind_Win = "rbxassetid://0",
	Grind_Lose = "rbxassetid://0",
}

-- BATTLE MODES (per table):
--   "StatShowdown" (default): pick-a-stat rounds, first to SHOWDOWN.PointsToWin. Loser of a round picks next.
--   "ArenaAutoBattle": seeded HP auto-battle from the 6 drafted stats (BattleEngine). Unlocked at ARENA_UNLOCK_WINS.
--   "CategoryClash": legacy all-6-at-once point clash.
GameConfig.BATTLE_MODE = "StatShowdown"
GameConfig.ARENA_UNLOCK_WINS = 5

GameConfig.SHOWDOWN = {
	PointsToWin = 3,
	TrendingPoints = 2,
	NormalPoints = 1,
	PickSeconds = 8,
	RevealSeconds = 2.6, -- compare animation per round
	IntroSeconds = 2.2,
	OutroSeconds = 2.0,
	-- Average-score showdown: each stat row is revealed in turn and the higher six-stat average wins.
	RowRevealSeconds = 1.4,
}

-- Letter grade for a board's average score on the results screen (checked top to bottom).
GameConfig.GRADES = {
	{ Min = 85, Letter = "S" },
	{ Min = 78, Letter = "A" },
	{ Min = 70, Letter = "B" },
	{ Min = 60, Letter = "C" },
	{ Min = 50, Letter = "D" },
	{ Min = 0, Letter = "F" },
}

GameConfig.LUCK = {
	Model = "MythicSecretOnly",
	BaseMultiplier = 1.0,
	PassBonus = 1.0, -- timed 2x Luck boost (Robux Luck_* products) while LuckBoostUntil is in the future
	CollectorBonus = 0.25, -- Index 50 milestone (earned)
	MaxMultiplier = 5.0,
}

-- Arena auto-battle tuning (see docs/DESIGN_DECISIONS.md + docs/balance).
GameConfig.BATTLE = {
	MaxRounds = 30,
	HpBase = 520,
	HpPerGrind = 5.6,
	DamageBase = 30,
	DamagePerPopularity = 0.24,
	CritChance = 0.15,
	CritMultBase = 1.5,
	CritMultPerWealth = 0.0125,
	ShieldPerWealth = 3.0,
	DodgePerComedy = 0.0032,
	DodgeCap = 0.35,
	StunPerComedy = 0.002,
	StunCap = 0.2,
	MultiHitPerInfluence = 0.0018,
	MultiHitCap = 0.45,
	SwarmEveryNTurns = 3,
	SwarmPerInfluence = 0.25,
	DotApplyPerDrama = 0.0065,
	DotApplyCap = 0.5,
	DotTickPerDrama = 0.42,
	DotTurns = 3,
	CleansePerDrama = 0.0075,
	CleanseCap = 0.75,
	TrendingScalingMultiplier = 2,
	CollabDamageBuffPerPair = 0.06,
	BeefDramaDrain = 10,
	StealShieldBattleShield = 60,
}

GameConfig.BOT_SKILL = {
	Easy = { BestPickChance = 0.35, UsesBattleWeights = false, ShowdownSmartChance = 0.35 },
	Normal = { BestPickChance = 0.75, UsesBattleWeights = false, ShowdownSmartChance = 0.75 },
	Hard = { BestPickChance = 1.0, UsesBattleWeights = true, ShowdownSmartChance = 1.0 },
	FirstMatchSkill = "Easy",
	DefaultSkill = "Normal",
	RedemptionSkill = "Hard",
}

-- Original illustrated UI icons (assets/ui/icons). Uploaded asset ids.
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

-- Sound library. Id = public Roblox library audio (verified to load in Studio 2026-11-28; picked from the SFX reference pack, which names each file by its asset ID). Empty Id plays the built-in Fallback, pitched.
-- Category drives the Settings volume sliders: "SFX" or "Music".
GameConfig.AUDIO = {
	Click = {
		-- 2026-11-30: click removed at the user's request (empty = silent, no UIKit_Click sound is created).
		-- Was SFXMint ready-click-05, rbxassetid://137795940568151.
		Id = "",
		Fallback = "",
		Volume = 0.22, -- new click is loud (-1 dBFS peak)
		Pitch = 0.85,
		Category = "SFX",
	},
	Hover = { Id = "rbxassetid://10066936758", Fallback = "", Volume = 0.12, Pitch = 1, Category = "SFX" },
	Open = {
		Id = "rbxassetid://138245514089037", -- SFXMint page-turn-55: clean page flip, no whoosh (CC0)
		Fallback = "rbxasset://sounds/swoosh.wav",
		Volume = 0.45,
		Pitch = 1.1,
		Category = "SFX",
	},
	Close = {
		Id = "", -- removed: closing a menu is silent (user didn't like the swoosh)
		Fallback = "",
		Volume = 0.18,
		Pitch = 0.8,
		Category = "SFX",
	},
	Deny = {
		Id = "rbxassetid://550209561",
		Fallback = "rbxasset://sounds/button.wav",
		Volume = 0.3,
		Pitch = 0.6,
		Category = "SFX",
	},
	RollStart = {
		Id = "rbxassetid://9120742716",
		Fallback = "rbxasset://sounds/swoosh.wav",
		Volume = 0.35,
		Pitch = 1.4,
		Category = "SFX",
	},
	ReelTick = {
		Id = "rbxassetid://4621722813",
		Fallback = "rbxasset://sounds/clickfast.wav",
		Volume = 0.2,
		Pitch = 1.3,
		Category = "SFX",
	},
	Reveal = {
		Id = "rbxassetid://105928905232558", -- SFXMint card flip (CC0); was 9119668788
		Fallback = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.9, -- soft card flip (-16 dBFS peak)
		Pitch = 1,
		Category = "SFX",
	},
	RevealRare = {
		Id = "rbxassetid://9119834423",
		Fallback = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.5,
		Pitch = 1.25,
		Category = "SFX",
	},
	RevealLegendary = {
		Id = "rbxassetid://182765513",
		Fallback = "rbxasset://sounds/victory.wav",
		Volume = 0.55,
		Pitch = 1.2,
		Category = "SFX",
	},
	RevealMythic = {
		Id = "rbxassetid://9116395085",
		Fallback = "rbxasset://sounds/victory.wav",
		Volume = 0.65,
		Pitch = 1.4,
		Category = "SFX",
	},
	Lock = {
		Id = "rbxassetid://6042053626",
		Fallback = "rbxasset://sounds/button.wav",
		Volume = 0.45,
		Pitch = 0.7,
		Category = "SFX",
	},
	Countdown = {
		Id = "rbxassetid://77680831499142", -- SFXMint wood-block-63: playful tock (CC0)
		Fallback = "rbxasset://sounds/clickfast.wav",
		Volume = 0.4,
		Pitch = 0.9,
		Category = "SFX",
	},
	StatWin = {
		Id = "rbxassetid://102710183817430", -- SFXMint success cue (CC0); was 3785105076
		Fallback = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.5,
		Pitch = 1.5,
		Category = "SFX",
	},
	StatLose = {
		Id = "rbxassetid://2865228231",
		Fallback = "rbxasset://sounds/button.wav",
		Volume = 0.4,
		Pitch = 0.5,
		Category = "SFX",
	},
	Victory = {
		Id = "rbxassetid://74216560469867",
		Fallback = "rbxasset://sounds/victory.wav",
		Volume = 0.6,
		Pitch = 1,
		Category = "SFX",
	},
	Defeat = {
		Id = "rbxassetid://9116406375",
		Fallback = "rbxasset://sounds/swoosh.wav",
		Volume = 0.45,
		Pitch = 0.55,
		Category = "SFX",
	},
	-- "womp womp womp" sad trombone on a loss (free Creator Store audio)
	Womp = {
		Id = "rbxassetid://840996075", -- "Fail Trombone Sound Effect" (public)
		Fallback = "rbxassetid://1846942478", -- APM "Loser Sting Four B"
		Volume = 0.7,
		Pitch = 1,
		Category = "SFX",
	},
	-- the losing streamer gets knocked off its row in the showdown
	KnockOff = {
		Id = "rbxassetid://80701325114942", -- "Punch" (user-supplied clip, first hit, 0.5 s)
		Fallback = "rbxasset://sounds/swoosh.wav",
		Volume = 0.7,
		Pitch = 1,
		Category = "SFX",
	},
	Cash = {
		Id = "rbxassetid://7437419566",
		Fallback = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.35,
		Pitch = 1.8,
		Category = "SFX",
	},
	Trophy = {
		Id = "rbxassetid://6044781309",
		Fallback = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.4,
		Pitch = 1.1,
		Category = "SFX",
	},
	Daily = {
		Id = "rbxassetid://4612375802",
		Fallback = "rbxasset://sounds/victory.wav",
		Volume = 0.5,
		Pitch = 1.3,
		Category = "SFX",
	},
	LevelUp = {
		Id = "rbxassetid://9065783664",
		Fallback = "rbxasset://sounds/victory.wav",
		Volume = 0.55,
		Pitch = 1.1,
		Category = "SFX",
	},
	Quest = {
		Id = "rbxassetid://644569388",
		Fallback = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.45,
		Pitch = 1.6,
		Category = "SFX",
	},
	Music = { Id = "", Fallback = "", Volume = 0.25, Pitch = 1, Category = "Music" },
}

-- DAILY REWARDS: claim once per UTC day (server clock). Missing a day resets the streak to Day 1.
export type DailyReward = {
	Day: number,
	Label: string,
	Cash: number?,
	Crates: number?,
	Rerolls: number?,
	Steals: number?,
	CosmeticId: string?,
}
local DAILY_REWARDS: { DailyReward } = {
	{ Day = 1, Label = "$250", Cash = 250 },
	{ Day = 2, Label = "Fan Mail", Crates = 1 },
	{ Day = 3, Label = "$500", Cash = 500 },
	{ Day = 4, Label = "$750", Cash = 750 },
	{ Day = 5, Label = "$1,000", Cash = 1000 },
	{ Day = 6, Label = "2 Fan Mail", Crates = 2 },
	{ Day = 7, Label = "RGB Throne", CosmeticId = "Chair_GamingRGB", Cash = 1500 },
}
GameConfig.DAILY_REWARDS = DAILY_REWARDS

-- Playtime gifts (per session, server-timed).
GameConfig.PLAYTIME_REWARDS = {
	{ Minutes = 5, Label = "$150", Cash = 150 },
	{ Minutes = 15, Label = "Fan Mail", Crates = 1 },
	{ Minutes = 30, Label = "$400", Cash = 400 },
	{ Minutes = 60, Label = "$1,500", Cash = 1500 },
}

-- WIN ROAD: trophy milestones. Claim each once.
export type WinRoadReward = {
	Trophies: number,
	Label: string,
	Cash: number?,
	Crates: number?,
	Rerolls: number?,
	Steals: number?,
	CosmeticId: string?,
	Unlock: string?,
}
local WIN_ROAD: { WinRoadReward } = {
	{ Trophies = 15, Label = "$250", Cash = 250 },
	{ Trophies = 45, Label = "Fan Mail", Crates = 1 },
	{ Trophies = 75, Label = "Title: Rookie Creator", CosmeticId = "Title_Rookie" },
	{ Trophies = 120, Label = "$1,200", Cash = 1200 },
	{ Trophies = 180, Label = "$1,000", Cash = 1000 },
	{ Trophies = 250, Label = "PRO ROOFTOP", Unlock = "Rooftop" },
	{ Trophies = 350, Label = "3 Fan Mail", Crates = 3 },
	{ Trophies = 500, Label = "Title: Trendsetter", CosmeticId = "Title_Trendsetter" },
	{ Trophies = 750, Label = "Hot-Tub Stream Pool", CosmeticId = "Chair_KiddiePool" },
	{ Trophies = 1000, Label = "$5,000", Cash = 5000 },
	{ Trophies = 1500, Label = "Title: Internet Legend", CosmeticId = "Title_Legend" },
}
GameConfig.WIN_ROAD = WIN_ROAD

-- QUESTS. Daily: 3 drawn each UTC day from the pool (deterministic per player+day). Long-term: always active.
-- Event keys are emitted by the server (ProgressionService.Track).
export type QuestDef = {
	Id: string,
	Label: string,
	Event: string,
	Goal: number,
	RewardLabel: string,
	Cash: number?,
	Crates: number?,
	Rerolls: number?,
	XP: number?,
}
local DAILY_QUEST_POOL: { QuestDef } = {
	{
		Id = "D_Play3",
		Label = "Play 3 battles",
		Event = "MatchPlayed",
		Goal = 3,
		RewardLabel = "$300",
		Cash = 300,
		XP = 40,
	},
	{
		Id = "D_Win2",
		Label = "Win 2 battles",
		Event = "MatchWon",
		Goal = 2,
		RewardLabel = "Fan Mail",
		Crates = 1,
		XP = 60,
	},
	{
		Id = "D_Roll15",
		Label = "Roll 15 influencers",
		Event = "Rolled",
		Goal = 15,
		RewardLabel = "$250",
		Cash = 250,
		XP = 30,
	},
	{
		Id = "D_Epic",
		Label = "Roll an Epic or better",
		Event = "RolledEpicPlus",
		Goal = 1,
		RewardLabel = "$300",
		Cash = 300,
		XP = 40,
	},
	{
		Id = "D_Trending",
		Label = "Win 6 stat rows in showdowns",
		Event = "StatRowWon",
		Goal = 6,
		RewardLabel = "$400",
		Cash = 400,
		XP = 40,
	},
	{
		Id = "D_Comeback",
		Label = "Finish with a 70+ average score",
		Event = "Avg70",
		Goal = 1,
		RewardLabel = "$350",
		Cash = 350,
		XP = 40,
	},
	{
		Id = "D_Friends",
		Label = "Battle a real player",
		Event = "PlayedVsHuman",
		Goal = 1,
		RewardLabel = "Fan Mail",
		Crates = 1,
		XP = 60,
	},
	{
		Id = "D_Crate",
		Label = "Open Fan Mail",
		Event = "CrateOpened",
		Goal = 1,
		RewardLabel = "$200",
		Cash = 200,
		XP = 20,
	},
	{
		Id = "D_Stat90",
		Label = "Lock a stat of 90+",
		Event = "Locked90",
		Goal = 1,
		RewardLabel = "$300",
		Cash = 300,
		XP = 30,
	},
}
GameConfig.DAILY_QUEST_POOL = DAILY_QUEST_POOL
GameConfig.DAILY_QUEST_COUNT = 3

local LONG_QUESTS: { QuestDef } = {
	{
		Id = "L_Win10",
		Label = "Win 10 battles",
		Event = "MatchWon",
		Goal = 10,
		RewardLabel = "3 Fan Mail",
		Crates = 3,
		XP = 150,
	},
	{
		Id = "L_Win50",
		Label = "Win 50 battles",
		Event = "MatchWon",
		Goal = 50,
		RewardLabel = "$5,000",
		Cash = 5000,
		XP = 400,
	},
	{
		Id = "L_Collect25",
		Label = "Collect 25 influencers",
		Event = "NewCollected",
		Goal = 25,
		RewardLabel = "$2,500",
		Cash = 2500,
		XP = 200,
	},
	{
		Id = "L_Legendary",
		Label = "Roll a Legendary or better",
		Event = "RolledLegendaryPlus",
		Goal = 1,
		RewardLabel = "2 Fan Mail",
		Crates = 2,
		XP = 100,
	},
	{
		Id = "L_Roll200",
		Label = "Roll 200 influencers",
		Event = "Rolled",
		Goal = 200,
		RewardLabel = "$2,500",
		Cash = 2500,
		XP = 250,
	},
	{
		Id = "L_Streak5",
		Label = "Reach a 5-win streak",
		Event = "StreakReached5",
		Goal = 1,
		RewardLabel = "$2,000",
		Cash = 2000,
		XP = 200,
	},
}
GameConfig.LONG_QUESTS = LONG_QUESTS

-- FAN MAIL crates: EARNED ONLY (daily, quests, Win Road, playtime). Opening one rolls a free influencer into your
-- collection using the same published odds as the draft. Cannot be bought.
GameConfig.CRATES = {
	Name = "Fan Mail",
	DuplicateCash = { Common = 40, Rare = 80, Epic = 160, Legendary = 350, Mythic = 800, Secret = 2000 },
}

-- Tutorial steps (client shows them; server records completion).
GameConfig.TUTORIAL_STEPS = {
	{
		Id = "Welcome",
		Text = "Welcome to INFLUENCER BATTLE! Build the strongest parody influencer and out-clout your rivals.",
	},
	{ Id = "Daily", Text = "Grab your free DAILY reward first. Tap the FREE gift on the left." },
	{ Id = "Play", Text = "Tap PLAY (or sit at any table) to start a battle. A bot joins if nobody else is around." },
	{ Id = "Roll", Text = "Each spin reveals an influencer, but their stats stay SECRET until the showdown!" },
	{
		Id = "Slot",
		Text = "Tap ONE empty slot to place them. Know your influencers! REVEAL ALL and SEE BEST help once a match.",
	},
	{ Id = "Showdown", Text = "SHOWDOWN: every stat is revealed one by one. The highest AVERAGE score wins!" },
	{ Id = "Collect", Text = "Every influencer you roll joins your INDEX. Equip a favourite as your Main!" },
}

GameConfig.ANIM = {
	BattleIntroSeconds = 1.2,
	BattleStatRevealSeconds = 0.45,
	BattleEventSeconds = 0.42,
	BattleFinalBlowSlowMo = 0.35,
	BattleMaxPlaybackSeconds = 22,
	HpBarTweenSeconds = 0.25,
	DamagePopRiseSeconds = 0.7,
	DamagePopEasing = Enum.EasingStyle.Quad,
	ReelSeconds = 1.1,
	ReelSecondsRare = 1.5,
	ReelSecondsLegendary = 2.0,
}

-- Autosave cadence for player data (seconds).
GameConfig.AUTOSAVE_SECONDS = 60

return GameConfig
