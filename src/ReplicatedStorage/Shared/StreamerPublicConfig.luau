--!strict
-- Hot-swappable Client-Safe Registry of all 75 Parody Streamers + 15 Collab / Beef Pairs.
-- IMPORTANT: Contains ZERO numerical stats so exploiters cannot inspect hidden stats during drafting!
-- If moderation ever flags a parody name or portrait, edit ONLY this table without affecting player save IDs (STR_001..STR_075).

local GameConfig = require(script.Parent.GameConfig)

export type StreamerPublicInfo = {
	Id: string,
	DisplayName: string,
	Platform: GameConfig.PlatformKey,
	Rarity: GameConfig.RarityKey,
	Bucket: string,
	Tagline: string,
	PortraitAssetId: string,
	RealPhotoGameAsset: string,
	RobloxUserId: number,
	RigModelName: string,
}

export type SynergyPair = {
	Id: string,
	Type: "Collab" | "Beef",
	StreamerA: string,
	StreamerB: string,
	BannerText: string,
}

local StreamerPublicConfig = {}

local function entry(
	id: string,
	name: string,
	platform: GameConfig.PlatformKey,
	rarity: GameConfig.RarityKey,
	bucket: string,
	tagline: string,
	robloxUserId: number
): StreamerPublicInfo
	return {
		Id = id,
		DisplayName = name,
		Platform = platform,
		Rarity = rarity,
		Bucket = bucket,
		Tagline = tagline,
		PortraitAssetId = "rbxassetid://0",
		RealPhotoGameAsset = "rbxgameasset://Images/" .. id,
		RobloxUserId = robloxUserId,
		RigModelName = id,
	}
end

-- 75 Streamers: 26 Common, 18 Rare, 14 Epic, 9 Legendary, 5 Mythic, 3 Secret
StreamerPublicConfig.ROSTER = {
	-- BUCKET 1: IRL & Subathon Titans (14)
	STR_001 = entry("STR_001", "IShowBark",         "BloxTube", "Mythic",    "IRL",       "Barks at the mic & backflips off desks", 2513516324),
	STR_002 = entry("STR_002", "Kai Cenut",         "Twich",    "Mythic",    "IRL",       "30-day nonstop subathon chaos room", 1109268114),
	STR_003 = entry("STR_003", "RayAsianBoy",       "Twich",    "Epic",      "IRL",       "Wholesome English lessons gone viral", 4227590631),
	STR_004 = entry("STR_004", "FanumTax",          "Twich",    "Epic",      "IRL",       "Takes 30% of every plate at the table", 72046610),
	STR_005 = entry("STR_005", "DukeDenniz",        "Twich",    "Legendary", "IRL",       "Unspoken aura from 1987", 68314876),
	STR_006 = entry("STR_006", "AgentDouble0",      "Twich",    "Rare",      "IRL",       "100-hour gaming marathon forehead", 416468),
	STR_007 = entry("STR_007", "SketchyBoy",        "Shorts",   "Epic",      "IRL",       "What's up brother?! Special teams!", 5327481766),
	STR_008 = entry("STR_008", "Adin Loss",         "Kickoff",  "Legendary", "IRL",       "High-roller giveaway disaster magnet", 56272560),
	STR_009 = entry("STR_009", "NeonGlasses",       "Kickoff",  "Common",    "IRL",       "Chased through every mall on Earth", 7143059),
	STR_010 = entry("STR_010", "Lacyy",             "Twich",    "Rare",      "IRL",       "Professional parasocial clip farmer", 6188358079),
	STR_011 = entry("STR_011", "JasonTheWeenie",    "Twich",    "Rare",      "IRL",       "Rizz song merchant in 480p", 4415204168),
	STR_012 = entry("STR_012", "PlaqueBoyMaxx",     "Twich",    "Rare",      "IRL",       "5-star studio beat cookup", 28147775),
	STR_013 = entry("STR_013", "StableRonaldo",     "Twich",    "Common",    "IRL",       "Loudest mic peak in North America", 1526882921),
	STR_014 = entry("STR_014", "ExtraEmilee",       "Twich",    "Common",    "IRL",       "Zero social anxiety sidewalk quests", 311460709),

	-- BUCKET 2: Loud Reactors & Variety Kings (13)
	STR_015 = entry("STR_015", "QuesoOh",           "Twich",    "Mythic",    "Variety",   "1x1 Lego piece earthquake slam", 4679714166),
	STR_016 = entry("STR_016", "Jynxzy",            "Twich",    "Legendary", "Variety",   "Kicks webcam across room on Good Aim", 54225307),
	STR_017 = entry("STR_017", "xQcow",             "Kickoff",  "Legendary", "Variety",   "22-hour gibberish speedrun & flex", 328604639),
	STR_018 = entry("STR_018", "Tylerr1",           "Twich",    "Epic",      "Variety",   "6'5 powerhouse headset dent", 65617066),
	STR_019 = entry("STR_019", "PenguinZero",       "BloxTube", "Epic",      "Variety",   "White tee deadpan internet judge", 14117774),
	STR_020 = entry("STR_020", "Dr. Disconnected",  "Kickoff",  "Epic",      "Variety",   "2-time sunglasses scandal storm", 7868093),
	STR_021 = entry("STR_021", "Asmonroach",        "Twich",    "Rare",      "Variety",   "2-dollar steak & attic commentary", 85957347),
	STR_022 = entry("STR_022", "HasanAbiParody",    "Twich",    "Rare",      "Variety",   "8-hour pause button political debate", 136718696),
	STR_023 = entry("STR_023", "Ludwiggers",        "BloxTube", "Rare",      "Variety",   "Chessboxing mogul event host", 6512464),
	STR_024 = entry("STR_024", "Valkyraee",         "BloxTube", "Common",    "Variety",   "Screaming impostor lobby queen", 79107686),
	STR_025 = entry("STR_025", "Pokimanee",         "Twich",    "Rare",      "Variety",   "OG variety royalty & cookie drama", 75347517),
	STR_026 = entry("STR_026", "Sykkunoo",          "Twich",    "Common",    "Variety",   "Covers mouth giggle troll", 28182827),
	STR_027 = entry("STR_027", "Fusliee",           "Twich",    "Common",    "Variety",   "Guitar power-chord variety vibes", 300586599),

	-- BUCKET 3: YouTube & Challenge Giants (12)
	STR_028 = entry("STR_028", "Mr. Feast",         "BloxTube", "Mythic",    "Challenge", "Last to leave circle wins $1,000,000", 133943340),
	STR_029 = entry("STR_029", "KSL",               "BloxTube", "Legendary", "Challenge", "Forehead laugh & Thick Of It", 10049472352),
	STR_030 = entry("STR_030", "LoganPawl",         "BloxTube", "Epic",      "Challenge", "Hydration bottle controversy magnet", 29526602),
	STR_031 = entry("STR_031", "AirrackParody",     "BloxTube", "Common",    "Challenge", "Sneaking into 100 islands stunt", 704670189),
	STR_032 = entry("STR_032", "RyanPenny",         "BloxTube", "Rare",      "Challenge", "Crossed the country on 1 penny", 870922588),
	STR_033 = entry("STR_033", "MarkRobber",        "BloxTube", "Epic",      "Challenge", "Glitter-bomb NASA squirrel engineer", 5167180196),
	STR_034 = entry("STR_034", "DudePerfekt",       "BloxTube", "Rare",      "Challenge", "Full-court stadium trickshot scream", 7771621),
	STR_035 = entry("STR_035", "SidemenBehz",       "BloxTube", "Common",    "Challenge", "Sunday charity matchchaos", 55023339),
	STR_036 = entry("STR_036", "LazarBeamm",        "BloxTube", "Rare",      "Challenge", "Code Lazar meme skybase", 1436154219),
	STR_037 = entry("STR_037", "Markiplierr",       "BloxTube", "Legendary", "Challenge", "WAS THAT THE BITE OF 87?!", 29366759),
	STR_038 = entry("STR_038", "Jacksepticeyee",    "BloxTube", "Epic",      "Challenge", "TOP OF THE MORNIN megaphone", 49237414),
	STR_039 = entry("STR_039", "CoryxShinobi",      "BloxTube", "Legendary", "Challenge", "Vanishes 9 months, hits #1 Trending", 68192355),

	-- BUCKET 4: Roblox Creators (14)
	STR_040 = entry("STR_040", "Flamingoo",         "BloxTube", "Legendary", "Roblox",    "Admin-command chaos screamer", 339310190),
	STR_041 = entry("STR_041", "KreekKraft",        "BloxTube", "Epic",      "Roblox",    "Flannel shirt 24/7 live event tracker", 140258990),
	STR_042 = entry("STR_042", "CaylusBlox",        "Shorts",   "Rare",      "Roblox",    "Hyper-cut simulator loud reactions", 49141851),
	STR_043 = entry("STR_043", "LankyBoxers",       "Shorts",   "Epic",      "Roblox",    "Brainrot plushie dual-host overload", 362039058),
	STR_044 = entry("STR_044", "DenisDailyCat",     "BloxTube", "Common",    "Roblox",    "Sir Meows A Lot obby nostalgia", 121823922),
	STR_045 = entry("STR_045", "SketchBlox",        "BloxTube", "Common",    "Roblox",    "Orange twin chaos builder", 334133817),
	STR_046 = entry("STR_046", "Tofuu",             "BloxTube", "Common",    "Roblox",    "Classic simulator hype pioneer", 6184004),
	STR_047 = entry("STR_047", "RussoPlays",        "BloxTube", "Common",    "Roblox",    "Blue hair RB Battles host", 164279327),
	STR_048 = entry("STR_048", "TanqR",             "Shorts",   "Rare",      "Roblox",    "360 flick-shot masked sniper", 84743203),
	STR_049 = entry("STR_049", "Foltyn",            "Shorts",   "Common",    "Roblox",    "Bedwars sweat keyboard smasher", 179362520),
	STR_050 = entry("STR_050", "SteakEgg",          "Shorts",   "Rare",      "Roblox",    "Screaming egg head meme shorts", 8280328079),
	STR_051 = entry("STR_051", "KonekoCat",         "Kickoff",  "Common",    "Roblox",    "Commentary drama archive", 719944),
	STR_052 = entry("STR_052", "PokeBlox",          "BloxTube", "Common",    "Roblox",    "Roleplay mansion throwback", 8280112177),
	STR_053 = entry("STR_053", "ItsFunneh",         "BloxTube", "Rare",      "Roblox",    "Krew squad comedy marathon", 95499539),

	-- BUCKET 5: Competitive & Craft Legends (12)
	STR_054 = entry("STR_054", "NinjuhLowTaper",    "Twich",    "Legendary", "Comp",      "Imagine if Ninjuh got a low taper fade", 93877765),
	STR_055 = entry("STR_055", "DreamMask",         "BloxTube", "Epic",      "Comp",      "1-in-7.5-trillion speedrun drama", 1170230856),
	STR_056 = entry("STR_056", "TommyInnitParody",  "Twich",    "Common",    "Comp",      "Loud British jump-cut laugh", 518725946),
	STR_057 = entry("STR_057", "TechnoCrown",       "BloxTube", "Mythic",    "Comp",      "Undefeated PvP legend never dies", 206845254),
	STR_058 = entry("STR_058", "DanTDMM",           "BloxTube", "Epic",      "Comp",      "Diamond minecart OG lab legend", 42926736),
	STR_059 = entry("STR_059", "Sapnapp",           "Kickoff",  "Common",    "Comp",      "Manhunt hunter flame headband", 79871440),
	STR_060 = entry("STR_060", "GogglesNotFound",   "Twich",    "Common",    "Comp",      "Clout goggles screaming runner", 1323852926),
	STR_061 = entry("STR_061", "Tfuee",             "Kickoff",  "Rare",      "Comp",      "Default skin tournament king", 112308958),
	STR_062 = entry("STR_062", "Bughaa",            "Twich",    "Common",    "Comp",      "$3M World Cup trophy teen", 24498664),
	STR_063 = entry("STR_063", "Clixx",             "Twich",    "Rare",      "Comp",      "Box-fight trash-talk wager machine", 97359),
	STR_064 = entry("STR_064", "Mongraall",         "Twich",    "Common",    "Comp",      "SHING SHING SHING mic blowout", 635038846),
	STR_065 = entry("STR_065", "NickEhFamily",      "Twich",    "Epic",      "Comp",      "Never back down never what?!", 20510110),

	-- BUCKET 6: VTubers, Shorts Viral & 3 Secret Icons (10)
	STR_066 = entry("STR_066", "Ironmousey",        "Twich",    "Rare",      "VTuber",    "Opera demon subathon record breaker", 871457),
	STR_067 = entry("STR_067", "GawrShark",         "BloxTube", "Common",    "VTuber",    "Single letter 'a' broke the internet", 1879095196),
	STR_068 = entry("STR_068", "Filiann",           "Twich",    "Common",    "VTuber",    "Full-body VR backflip wall crash", 118760540),
	STR_069 = entry("STR_069", "ShylilyOrca",       "Twich",    "Common",    "VTuber",    "Womp womp chat instigator", 1907107),
	STR_070 = entry("STR_070", "NeuroBotAI",        "Twich",    "Common",    "VTuber",    "Savage AI roasting her own creator", 733137998),
	STR_071 = entry("STR_071", "KhabyHands",        "Shorts",   "Common",    "Shorts",    "Silent two-hand shrug billionaire", 2523715675),
	STR_072 = entry("STR_072", "ZachKingMagic",     "Shorts",   "Common",    "Shorts",    "Seamless jump-cut broom illusion", 2797607),
	STR_073 = entry("STR_073", "2016 Prime Pewds",  "BloxTube", "Secret",    "Secret",    "Brofist dynasty at peak internet power", 30035783),
	STR_074 = entry("STR_074", "1B Gold Mr. Feast", "BloxTube", "Secret",    "Secret",    "Bought Antarctica for a 60-second video", 133943340),
	STR_075 = entry("STR_075", "Galactic QuesoOh",  "Twich",    "Secret",    "Secret",    "Gravitational pull bends all 6 stat bars", 5451769218),
} :: { [string]: StreamerPublicInfo }

-- 15 Curated Collab (+8 to both on same team) & Beef (head-to-head Drama drain +5) Pairs
StreamerPublicConfig.SYNERGY_PAIRS = {
	-- 9 COLLAB PAIRS (Same Team Bonus)
	{ Id = "SYN_01", Type = "Collab", StreamerA = "STR_001", StreamerB = "STR_002", BannerText = "🤝 MARATHON DUO! +8" },       -- IShowBark + Kai Cenut
	{ Id = "SYN_02", Type = "Collab", StreamerA = "STR_002", StreamerB = "STR_003", BannerText = "🤝 TAIWAN BROTHERHOOD! +8" }, -- Kai Cenut + RayAsianBoy
	{ Id = "SYN_03", Type = "Collab", StreamerA = "STR_004", StreamerB = "STR_005", BannerText = "🤝 AMP HOUSE TAX! +8" },      -- FanumTax + DukeDenniz
	{ Id = "SYN_04", Type = "Collab", StreamerA = "STR_015", StreamerB = "STR_016", BannerText = "🤝 LOUD MIC KINGS! +8" },     -- QuesoOh + Jynxzy
	{ Id = "SYN_05", Type = "Collab", StreamerA = "STR_028", StreamerB = "STR_033", BannerText = "🤝 TEAM TREES MOGULS! +8" },  -- Mr. Feast + MarkRobber
	{ Id = "SYN_06", Type = "Collab", StreamerA = "STR_040", StreamerB = "STR_041", BannerText = "🤝 BLOX TITANS! +8" },        -- Flamingoo + KreekKraft
	{ Id = "SYN_07", Type = "Collab", StreamerA = "STR_037", StreamerB = "STR_038", BannerText = "🤝 INDIE HORROR OGS! +8" },   -- Markiplierr + Jacksepticeyee
	{ Id = "SYN_08", Type = "Collab", StreamerA = "STR_054", StreamerB = "STR_065", BannerText = "🤝 FAMILY FRIENDLY FADE! +8" },-- NinjuhLowTaper + NickEhFamily
	{ Id = "SYN_09", Type = "Collab", StreamerA = "STR_029", StreamerB = "STR_030", BannerText = "🤝 HYDRATION EMPIRE! +8" },   -- KSL + LoganPawl

	-- 6 BEEF PAIRS (Opposing Same-Slot Clash Swing)
	{ Id = "SYN_10", Type = "Beef",   StreamerA = "STR_058", StreamerB = "STR_029", BannerText = "💥 LUNCHABLES BEEF! +5 DRAIN" },-- DanTDMM vs KSL
	{ Id = "SYN_11", Type = "Beef",   StreamerA = "STR_017", StreamerB = "STR_022", BannerText = "💥 TIER-LIST WAR! +5 DRAIN" },  -- xQcow vs HasanAbiParody
	{ Id = "SYN_12", Type = "Beef",   StreamerA = "STR_019", StreamerB = "STR_009", BannerText = "💥 ROAST SESSION! +5 DRAIN" },  -- PenguinZero vs NeonGlasses
	{ Id = "SYN_13", Type = "Beef",   StreamerA = "STR_008", StreamerB = "STR_023", BannerText = "💥 PLATFORM FEUD! +5 DRAIN" },  -- Adin Loss vs Ludwiggers
	{ Id = "SYN_14", Type = "Beef",   StreamerA = "STR_020", StreamerB = "STR_025", BannerText = "💥 BAN WAVE DRAMA! +5 DRAIN" }, -- Dr. Disconnected vs Pokimanee
	{ Id = "SYN_15", Type = "Beef",   StreamerA = "STR_041", StreamerB = "STR_043", BannerText = "💥 BRAINROT DEBATE! +5 DRAIN" },-- KreekKraft vs LankyBoxers
} :: { SynergyPair }

function StreamerPublicConfig.GetIdsByRarity(rarity: GameConfig.RarityKey): { string }
	local list = {}
	for id, info in pairs(StreamerPublicConfig.ROSTER) do
		if info.Rarity == rarity then
			table.insert(list, id)
		end
	end
	table.sort(list)
	return list
end

return StreamerPublicConfig
