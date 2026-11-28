--!strict
-- SERVER-ONLY Secret Stat Matrix for all 75 Parody Streamers (STR_001 .. STR_075).
-- Stored in ServerStorage.Private so clients can NEVER inspect unrevealed stats during drafting.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

export type StatMap = {
	Popularity: number,
	Wealth: number,
	Comedy: number,
	Influence: number,
	Drama: number,
	Grind: number,
}

local StreamerSecretStats = {}

local function s(pop: number, wealth: number, com: number, inf: number, dra: number, gri: number): StatMap
	return {
		Popularity = pop,
		Wealth = wealth,
		Comedy = com,
		Influence = inf,
		Drama = dra,
		Grind = gri,
	}
end

-- Tuned per GDD v2 rarity bands + recognizable TikTok debate lore:
-- Common (avg 35-52, peak 60-72) | Rare (avg 48-63, peak 73-82) | Epic (avg 60-74, peak 83-90)
-- Legendary (avg 72-84, peak 91-96) | Mythic (avg 82-92, peak 97-99) | Secret (avg 90-98, peak 100)
StreamerSecretStats.STATS = {
	-- BUCKET 1: IRL & Subathon Titans
	STR_001 = s(98, 86, 95, 94, 91, 84), -- IShowBark (Mythic: Popularity 98, Comedy 95)
	STR_002 = s(97, 90, 93, 99, 76, 96), -- Kai Cenut (Mythic: Influence 99, Popularity 97)
	STR_003 = s(68, 55, 86, 74, 42, 72), -- RayAsianBoy (Epic: Comedy 86, Influence 74)
	STR_004 = s(72, 68, 88, 79, 64, 60), -- FanumTax (Epic: Comedy 88, Influence 79)
	STR_005 = s(84, 78, 76, 94, 68, 74), -- DukeDenniz (Legendary: Influence 94, Popularity 84)
	STR_006 = s(58, 56, 62, 60, 48, 80), -- AgentDouble0 (Rare: Grind 80, Comedy 62)
	STR_007 = s(74, 60, 89, 82, 52, 64), -- SketchyBoy (Epic: Comedy 89, Influence 82)
	STR_008 = s(85, 92, 68, 82, 95, 62), -- Adin Loss (Legendary: Drama 95, Wealth 92)
	STR_009 = s(42, 38, 36, 44, 71, 45), -- NeonGlasses (Common: Drama 71, Influence 44)
	STR_010 = s(54, 52, 68, 62, 76, 58), -- Lacyy (Rare: Drama 76, Comedy 68)
	STR_011 = s(56, 48, 77, 65, 54, 64), -- JasonTheWeenie (Rare: Comedy 77, Influence 65)
	STR_012 = s(55, 50, 64, 68, 52, 78), -- PlaqueBoyMaxx (Rare: Grind 78, Influence 68)
	STR_013 = s(46, 42, 65, 48, 50, 58), -- StableRonaldo (Common: Comedy 65, Grind 58)
	STR_014 = s(40, 38, 66, 45, 36, 62), -- ExtraEmilee (Common: Comedy 66, Grind 62)

	-- BUCKET 2: Loud Reactors & Variety Kings
	STR_015 = s(95, 84, 99, 92, 72, 94), -- QuesoOh (Mythic: Comedy 99, Popularity 95)
	STR_016 = s(86, 78, 92, 88, 74, 94), -- Jynxzy (Legendary: Grind 94, Comedy 92)
	STR_017 = s(88, 91, 78, 84, 93, 96), -- xQcow (Legendary: Grind 96, Drama 93)
	STR_018 = s(74, 68, 82, 72, 85, 90), -- Tylerr1 (Epic: Grind 90, Drama 85)
	STR_019 = s(78, 72, 84, 88, 70, 68), -- PenguinZero (Epic: Influence 88, Comedy 84)
	STR_020 = s(70, 74, 68, 64, 90, 62), -- Dr. Disconnected (Epic: Drama 90, Wealth 74)
	STR_021 = s(62, 64, 56, 68, 79, 65), -- Asmonroach (Rare: Drama 79, Influence 68)
	STR_022 = s(58, 66, 48, 64, 81, 70), -- HasanAbiParody (Rare: Drama 81, Grind 70)
	STR_023 = s(64, 75, 68, 66, 46, 60), -- Ludwiggers (Rare: Wealth 75, Comedy 68)
	STR_024 = s(52, 50, 48, 54, 42, 64), -- Valkyraee (Common: Grind 64, Influence 54)
	STR_025 = s(66, 74, 52, 68, 77, 54), -- Pokimanee (Rare: Drama 77, Wealth 74)
	STR_026 = s(48, 46, 63, 50, 30, 52), -- Sykkunoo (Common: Comedy 63, Grind 52)
	STR_027 = s(44, 45, 62, 48, 34, 55), -- Fusliee (Common: Comedy 62, Grind 55)

	-- BUCKET 3: YouTube & Challenge Giants
	STR_028 = s(99, 99, 78, 96, 74, 92), -- Mr. Feast (Mythic: Popularity 99, Wealth 99)
	STR_029 = s(91, 93, 84, 86, 82, 74), -- KSL (Legendary: Wealth 93, Popularity 91)
	STR_030 = s(76, 86, 54, 70, 89, 62), -- LoganPawl (Epic: Drama 89, Wealth 86)
	STR_031 = s(50, 48, 46, 44, 40, 67), -- AirrackParody (Common: Grind 67, Popularity 50)
	STR_032 = s(64, 58, 66, 68, 32, 81), -- RyanPenny (Rare: Grind 81, Influence 68)
	STR_033 = s(82, 85, 72, 88, 30, 76), -- MarkRobber (Epic: Influence 88, Wealth 85)
	STR_034 = s(68, 76, 60, 62, 28, 64), -- DudePerfekt (Rare: Wealth 76, Popularity 68)
	STR_035 = s(46, 52, 64, 48, 38, 50), -- SidemenBehz (Common: Comedy 64, Wealth 52)
	STR_036 = s(62, 58, 80, 60, 44, 52), -- LazarBeamm (Rare: Comedy 80, Popularity 62)
	STR_037 = s(92, 84, 88, 91, 38, 82), -- Markiplierr (Legendary: Popularity 92, Influence 91)
	STR_038 = s(80, 74, 86, 78, 36, 74), -- Jacksepticeyee (Epic: Comedy 86, Popularity 80)
	STR_039 = s(90, 78, 94, 92, 34, 62), -- CoryxShinobi (Legendary: Comedy 94, Influence 92)

	-- BUCKET 4: Roblox Creators
	STR_040 = s(88, 82, 95, 90, 68, 78), -- Flamingoo (Legendary: Comedy 95, Influence 90)
	STR_041 = s(76, 68, 64, 82, 62, 90), -- KreekKraft (Epic: Grind 90, Influence 82)
	STR_042 = s(60, 56, 76, 58, 42, 68), -- CaylusBlox (Rare: Comedy 76, Grind 68)
	STR_043 = s(78, 86, 66, 74, 72, 84), -- LankyBoxers (Epic: Wealth 86, Grind 84)
	STR_044 = s(52, 48, 62, 50, 26, 46), -- DenisDailyCat (Common: Comedy 62, Popularity 52)
	STR_045 = s(48, 44, 68, 46, 34, 48), -- SketchBlox (Common: Comedy 68, Popularity 48)
	STR_046 = s(46, 52, 50, 48, 36, 62), -- Tofuu (Common: Grind 62, Wealth 52)
	STR_047 = s(44, 46, 52, 64, 32, 54), -- RussoPlays (Common: Influence 64, Grind 54)
	STR_048 = s(56, 48, 52, 64, 46, 79), -- TanqR (Rare: Grind 79, Influence 64)
	STR_049 = s(44, 40, 50, 42, 54, 68), -- Foltyn (Common: Grind 68, Drama 54)
	STR_050 = s(54, 44, 78, 60, 52, 62), -- SteakEgg (Rare: Comedy 78, Grind 62)
	STR_051 = s(40, 38, 44, 42, 69, 46), -- KonekoCat (Common: Drama 69, Grind 46)
	STR_052 = s(45, 48, 61, 44, 38, 46), -- PokeBlox (Common: Comedy 61, Wealth 48)
	STR_053 = s(64, 60, 75, 66, 28, 72), -- ItsFunneh (Rare: Comedy 75, Grind 72)

	-- BUCKET 5: Competitive & Craft Legends
	STR_054 = s(91, 88, 78, 86, 74, 84), -- NinjuhLowTaper (Legendary: Popularity 91, Wealth 88)
	STR_055 = s(78, 72, 56, 80, 89, 68), -- DreamMask (Epic: Drama 89, Influence 80)
	STR_056 = s(52, 46, 68, 50, 54, 44), -- TommyInnitParody (Common: Comedy 68, Drama 54)
	STR_057 = s(94, 80, 92, 98, 40, 97), -- TechnoCrown (Mythic: Influence 98, Grind 97)
	STR_058 = s(85, 78, 74, 88, 42, 76), -- DanTDMM (Epic: Influence 88, Popularity 85)
	STR_059 = s(44, 42, 48, 46, 52, 65), -- Sapnapp (Common: Grind 65, Drama 52)
	STR_060 = s(46, 44, 62, 48, 38, 44), -- GogglesNotFound (Common: Comedy 62, Influence 48)
	STR_061 = s(62, 74, 54, 60, 64, 78), -- Tfuee (Rare: Grind 78, Wealth 74)
	STR_062 = s(48, 70, 42, 44, 36, 60), -- Bughaa (Common: Wealth 70, Grind 60)
	STR_063 = s(58, 68, 56, 60, 76, 74), -- Clixx (Rare: Drama 76, Grind 74)
	STR_064 = s(44, 46, 64, 42, 58, 66), -- Mongraall (Common: Grind 66, Comedy 64)
	STR_065 = s(76, 70, 78, 86, 36, 84), -- NickEhFamily (Epic: Influence 86, Grind 84)

	-- BUCKET 6: VTubers, Shorts Viral & 3 Secret Icons
	STR_066 = s(58, 56, 68, 66, 38, 82), -- Ironmousey (Rare: Grind 82, Comedy 68)
	STR_067 = s(54, 46, 66, 52, 28, 38), -- GawrShark (Common: Comedy 66, Popularity 54)
	STR_068 = s(42, 38, 69, 44, 46, 52), -- Filiann (Common: Comedy 69, Grind 52)
	STR_069 = s(44, 42, 63, 48, 50, 48), -- ShylilyOrca (Common: Comedy 63, Drama 50)
	STR_070 = s(40, 36, 70, 46, 58, 60), -- NeuroBotAI (Common: Comedy 70, Grind 60)
	STR_071 = s(68, 62, 64, 50, 24, 42), -- KhabyHands (Common: Popularity 68, Comedy 64)
	STR_072 = s(64, 54, 60, 52, 22, 48), -- ZachKingMagic (Common: Popularity 64, Comedy 60)
	STR_073 = s(100, 94, 96, 99, 88, 92), -- 2016 Prime Pewds (Secret: Popularity 100, Influence 99)
	STR_074 = s(100, 100, 88, 98, 84, 96), -- 1B Gold Mr. Feast (Secret: Popularity 100, Wealth 100)
	STR_075 = s(96, 90, 100, 95, 92, 98), -- Galactic QuesoOh (Secret: Comedy 100, Grind 98)
} :: { [string]: StatMap }

function StreamerSecretStats.GetStats(streamerId: string): StatMap
	local found = StreamerSecretStats.STATS[streamerId]
	assert(found, "Missing secret stats for " .. tostring(streamerId))
	return table.clone(found)
end

function StreamerSecretStats.GetBestCategory(streamerId: string): (GameConfig.StatKey, number)
	local stats = StreamerSecretStats.GetStats(streamerId)
	local bestKey: GameConfig.StatKey = "Popularity"
	local bestVal = -1
	for _, statKey in ipairs(GameConfig.STAT_ORDER) do
		local val = (stats :: any)[statKey] :: number
		if val > bestVal then
			bestVal = val
			bestKey = statKey
		end
	end
	return bestKey, bestVal
end

-- Returns the card's Top 2 categories in randomized order (so the client knows WHICH two glow,
-- without knowing which of the two is #1 vs #2 unless they buy SEE BEST!).
function StreamerSecretStats.GetTopTwoTells(streamerId: string, rng: Random?): { GameConfig.StatKey }
	local stats = StreamerSecretStats.GetStats(streamerId)
	local ranked = {}
	for idx, statKey in ipairs(GameConfig.STAT_ORDER) do
		table.insert(ranked, { Key = statKey, Val = (stats :: any)[statKey] :: number, Order = idx })
	end
	table.sort(ranked, function(a, b)
		if a.Val == b.Val then
			return a.Order < b.Order
		end
		return a.Val > b.Val
	end)

	local topA = ranked[1].Key
	local topB = ranked[2].Key
	local r = rng or Random.new()
	if r:NextInteger(0, 1) == 1 then
		return { topB, topA }
	end
	return { topA, topB }
end

return StreamerSecretStats
