--!strict
-- INFLUENCER BATTLE: the 75 parody influencers (CharacterDefinitions) + 15 Collab / Beef pairs.
--
-- Every character is a FICTIONAL parody: changed name, original blocky look, original card art. No real photos,
-- no real account avatars, no real accusations. Drama is playful and invented.
-- Stats are PUBLIC: the draft reveals all six on every roll (no hidden mechanics). The server adds a small
-- random variance per roll (see Server: StreamerSecretStats.RollStats), so the same character can roll differently.
--
-- Save data keys on Id (STR_001..STR_075). Rename freely; never change Ids.

local GameConfig = require(script.Parent.GameConfig)

export type StatMap = {
	Popularity: number,
	Wealth: number,
	Comedy: number,
	Influence: number,
	Drama: number,
	Grind: number,
}

export type StreamerPublicInfo = {
	Id: string,
	DisplayName: string,
	Platform: GameConfig.PlatformKey,
	Rarity: GameConfig.RarityKey,
	Bucket: string,
	Tagline: string,
	PortraitAssetId: string, -- original illustrated card art once uploaded ("rbxassetid://0" = monogram card)
	RigModelName: string,
	Stats: StatMap, -- base stats, 1..100
}

export type SynergyPair = {
	Id: string,
	Type: "Collab" | "Beef",
	StreamerA: string,
	StreamerB: string,
	BannerText: string,
}

local StreamerPublicConfig = {}

local function s(pop: number, wealth: number, com: number, inf: number, dra: number, gri: number): StatMap
	return { Popularity = pop, Wealth = wealth, Comedy = com, Influence = inf, Drama = dra, Grind = gri }
end

local function entry(
	id: string,
	name: string,
	platform: GameConfig.PlatformKey,
	rarity: GameConfig.RarityKey,
	bucket: string,
	tagline: string,
	stats: StatMap
): StreamerPublicInfo
	return {
		Id = id,
		DisplayName = name,
		Platform = platform,
		Rarity = rarity,
		Bucket = bucket,
		Tagline = tagline,
		PortraitAssetId = "rbxassetid://0",
		RigModelName = id,
		Stats = stats,
	}
end

-- Rarity bands (base stats): Common avg 35-52 / peak 60-72 · Rare avg 48-63 / peak 73-82 · Epic avg 60-74 / peak 83-90
-- Legendary avg 72-84 / peak 91-96 · Mythic avg 82-92 / peak 97-99 · Secret avg 90-98 / peak 100.
-- 75 characters: 26 Common, 18 Rare, 14 Epic, 9 Legendary, 5 Mythic, 3 Secret.
-- stylua: ignore start
StreamerPublicConfig.ROSTER = {
	-- IRL & Subathon
	STR_001 = entry("STR_001", "IShowBark", "BloxTube", "Mythic", "IRL", "Barks at the mic & backflips off desks", s(98, 86, 95, 94, 91, 84)),
	STR_002 = entry("STR_002", "Kai Senap", "Twich", "Mythic", "IRL", "30-day nonstop subathon chaos room", s(97, 90, 93, 99, 76, 96)),
	STR_003 = entry("STR_003", "Rayzor Ray", "Twich", "Epic", "IRL", "Wholesome language lessons gone viral", s(68, 55, 86, 74, 42, 72)),
	STR_004 = entry("STR_004", "Snackum Tax", "Twich", "Epic", "IRL", "Takes 30% of every plate at the table", s(72, 68, 88, 79, 64, 60)),
	STR_005 = entry("STR_005", "Duke Dunkin", "Twich", "Legendary", "IRL", "Unspoken aura since 1987", s(84, 78, 76, 94, 68, 74)),
	STR_006 = entry("STR_006", "Agent Snooze", "Twich", "Rare", "IRL", "100-hour gaming marathon, zero naps", s(58, 56, 62, 60, 48, 80)),
	STR_007 = entry("STR_007", "Sketchy Brother", "Shorts", "Epic", "IRL", "Says 'what's up brother' to every NPC", s(74, 60, 89, 82, 52, 64)),
	STR_008 = entry("STR_008", "Adin Loss", "Kickoff", "Legendary", "IRL", "High-roller giveaway disaster magnet", s(85, 92, 68, 82, 95, 62)),
	STR_009 = entry("STR_009", "NeonGlasses", "Kickoff", "Common", "IRL", "Chased through every mall on Earth", s(42, 38, 36, 44, 71, 45)),
	STR_010 = entry("STR_010", "Lazyy", "Twich", "Rare", "IRL", "Professional clip farmer", s(54, 52, 68, 62, 76, 58)),
	STR_011 = entry("STR_011", "JasonTheWeenie", "Twich", "Rare", "IRL", "Rizz song merchant in 480p", s(56, 48, 77, 65, 54, 64)),
	STR_012 = entry("STR_012", "Plaque Attack Max", "Twich", "Rare", "IRL", "5-star studio beat cookup", s(55, 50, 64, 68, 52, 78)),
	STR_013 = entry("STR_013", "StableRonaldo", "Twich", "Common", "IRL", "Loudest mic peak in the hemisphere", s(46, 42, 65, 48, 50, 58)),
	STR_014 = entry("STR_014", "Extra Emmy", "Twich", "Common", "IRL", "Zero social anxiety sidewalk quests", s(40, 38, 66, 45, 36, 62)),
	-- Variety
	STR_015 = entry("STR_015", "QuesoOh", "Twich", "Mythic", "Variety", "1x1 plastic brick earthquake stomp", s(95, 84, 99, 92, 72, 94)),
	STR_016 = entry("STR_016", "Jinxy Jinx", "Twich", "Legendary", "Variety", "Kicks the webcam across the room on a good aim", s(86, 78, 92, 88, 74, 94)),
	STR_017 = entry("STR_017", "xQcow", "Kickoff", "Legendary", "Variety", "22-hour gibberish speedrun & flex", s(88, 91, 78, 84, 93, 96)),
	STR_018 = entry("STR_018", "Tantrum Tyler", "Twich", "Epic", "Variety", "6'5 powerhouse, headset has dents", s(74, 68, 82, 72, 85, 90)),
	STR_019 = entry("STR_019", "PenguinZero", "BloxTube", "Epic", "Variety", "White tee deadpan internet judge", s(78, 72, 84, 88, 70, 68)),
	STR_020 = entry("STR_020", "Dr. Lagspect", "Kickoff", "Epic", "Variety", "Back-to-back lag champion in sunglasses", s(70, 74, 68, 64, 90, 62)),
	STR_021 = entry("STR_021", "Asmonroach", "Twich", "Rare", "Variety", "2-dollar steak & attic commentary", s(62, 64, 56, 68, 79, 65)),
	STR_022 = entry("STR_022", "Pausin' Abi", "Twich", "Rare", "Variety", "Pauses every video for an 8-hour reaction", s(58, 66, 48, 64, 81, 70)),
	STR_023 = entry("STR_023", "Ludwiggles", "BloxTube", "Rare", "Variety", "Chessboxing mogul event host", s(64, 75, 68, 66, 46, 60)),
	STR_024 = entry("STR_024", "Valkyray", "BloxTube", "Common", "Variety", "Screaming impostor lobby queen", s(52, 50, 48, 54, 42, 64)),
	STR_025 = entry("STR_025", "Pokimoney", "Twich", "Rare", "Variety", "OG variety royalty with a cookie empire", s(66, 74, 52, 68, 77, 54)),
	STR_026 = entry("STR_026", "Sykunoodle", "Twich", "Common", "Variety", "Covers mouth giggle troll", s(48, 46, 63, 50, 30, 52)),
	STR_027 = entry("STR_027", "Fuzzlie", "Twich", "Common", "Variety", "Guitar power-chord variety vibes", s(44, 45, 62, 48, 34, 55)),
	-- Challenge & Stunts
	STR_028 = entry("STR_028", "MrFeast", "BloxTube", "Mythic", "Challenge", "Last to leave the circle wins $1,000,000", s(99, 99, 78, 96, 74, 92)),
	STR_029 = entry("STR_029", "KSighs", "BloxTube", "Legendary", "Challenge", "Forehead laugh & a one-hit wonder song", s(91, 93, 84, 86, 82, 74)),
	STR_030 = entry("STR_030", "LoganPawl", "BloxTube", "Epic", "Challenge", "Hydration bottle hype magnet", s(76, 86, 54, 70, 89, 62)),
	STR_031 = entry("STR_031", "Airwreck", "BloxTube", "Common", "Challenge", "Sneaks onto 100 islands for one stunt", s(50, 48, 46, 44, 40, 67)),
	STR_032 = entry("STR_032", "RyanPenny", "BloxTube", "Rare", "Challenge", "Crossed the country on 1 penny", s(64, 58, 66, 68, 32, 81)),
	STR_033 = entry("STR_033", "MarkRobber", "BloxTube", "Epic", "Challenge", "Glitter-bomb squirrel engineer", s(82, 85, 72, 88, 30, 76)),
	STR_034 = entry("STR_034", "DudePerfekt", "BloxTube", "Rare", "Challenge", "Full-court stadium trickshot scream", s(68, 76, 60, 62, 28, 64)),
	STR_035 = entry("STR_035", "Sideguys", "BloxTube", "Common", "Challenge", "Sunday charity match chaos", s(46, 52, 64, 48, 38, 50)),
	STR_036 = entry("STR_036", "LazerBeamz", "BloxTube", "Rare", "Challenge", "Meme skybase with a secret code", s(62, 58, 80, 60, 44, 52)),
	STR_037 = entry("STR_037", "Markiplyer", "BloxTube", "Legendary", "Challenge", "Screams at every jumpscare, even the menu", s(92, 84, 88, 91, 38, 82)),
	STR_038 = entry("STR_038", "Jackseptic Guy", "BloxTube", "Epic", "Challenge", "Top-of-the-morning megaphone", s(80, 74, 86, 78, 36, 74)),
	STR_039 = entry("STR_039", "Cory Kenshine", "BloxTube", "Legendary", "Challenge", "Vanishes 9 months, returns at #1", s(90, 78, 94, 92, 34, 62)),
	-- Blocky-game creators
	STR_040 = entry("STR_040", "Flamingle", "BloxTube", "Legendary", "Roblox", "Admin-command chaos screamer", s(88, 82, 95, 90, 68, 78)),
	STR_041 = entry("STR_041", "KreekKraft", "BloxTube", "Epic", "Roblox", "Flannel shirt 24/7 live event tracker", s(76, 68, 64, 82, 62, 90)),
	STR_042 = entry("STR_042", "Kaylus Blox", "Shorts", "Rare", "Roblox", "Hyper-cut simulator loud reactions", s(60, 56, 76, 58, 42, 68)),
	STR_043 = entry("STR_043", "LankyBoxers", "Shorts", "Epic", "Roblox", "Plushie dual-host overload", s(78, 86, 66, 74, 72, 84)),
	STR_044 = entry("STR_044", "Denny Daily", "BloxTube", "Common", "Roblox", "Obby nostalgia with a cat sidekick", s(52, 48, 62, 50, 26, 46)),
	STR_045 = entry("STR_045", "Scribble Blox", "BloxTube", "Common", "Roblox", "Orange twin chaos builder", s(48, 44, 68, 46, 34, 48)),
	STR_046 = entry("STR_046", "Tofoo", "BloxTube", "Common", "Roblox", "Classic simulator hype pioneer", s(46, 52, 50, 48, 36, 62)),
	STR_047 = entry("STR_047", "Rustoplays", "BloxTube", "Common", "Roblox", "Blue hair battle-show host", s(44, 46, 52, 64, 32, 54)),
	STR_048 = entry("STR_048", "TankR", "Shorts", "Rare", "Roblox", "360 flick-shot masked sniper", s(56, 48, 52, 64, 46, 79)),
	STR_049 = entry("STR_049", "Foltron", "Shorts", "Common", "Roblox", "Bed-defense sweat keyboard smasher", s(44, 40, 50, 42, 54, 68)),
	STR_050 = entry("STR_050", "SteakEgg", "Shorts", "Rare", "Roblox", "Screaming egg head meme shorts", s(54, 44, 78, 60, 52, 62)),
	STR_051 = entry("STR_051", "KonekoCat", "Kickoff", "Common", "Roblox", "Keeps a giant archive of meme lore", s(40, 38, 44, 42, 69, 46)),
	STR_052 = entry("STR_052", "PokeBlox", "BloxTube", "Common", "Roblox", "Roleplay mansion throwback", s(45, 48, 61, 44, 38, 46)),
	STR_053 = entry("STR_053", "ItsFunbun", "BloxTube", "Rare", "Roblox", "Squad comedy marathon", s(64, 60, 75, 66, 28, 72)),
	-- Competitive
	STR_054 = entry("STR_054", "NinjuhLowTaper", "Twich", "Legendary", "Comp", "Imagine if Ninjuh got a low taper fade", s(91, 88, 78, 86, 74, 84)),
	STR_055 = entry("STR_055", "DreamMask", "BloxTube", "Epic", "Comp", "Speedruns blocky games in a smiley mask", s(78, 72, 56, 80, 89, 68)),
	STR_056 = entry("STR_056", "TommyInbox", "Twich", "Common", "Comp", "Loud jump-cut laugh in every video", s(52, 46, 68, 50, 54, 44)),
	STR_057 = entry("STR_057", "Pixel Paladin", "BloxTube", "Mythic", "Comp", "Undefeated block-game PvP legend", s(94, 80, 92, 98, 40, 97)),
	STR_058 = entry("STR_058", "DanTMD", "BloxTube", "Epic", "Comp", "Diamond minecart OG lab legend", s(85, 78, 74, 88, 42, 76)),
	STR_059 = entry("STR_059", "Sapnope", "Kickoff", "Common", "Comp", "Manhunt hunter flame headband", s(44, 42, 48, 46, 52, 65)),
	STR_060 = entry("STR_060", "GogglesNotFound", "Twich", "Common", "Comp", "Clout goggles screaming runner", s(46, 44, 62, 48, 38, 44)),
	STR_061 = entry("STR_061", "Tfoo", "Kickoff", "Rare", "Comp", "Default skin tournament king", s(62, 74, 54, 60, 64, 78)),
	STR_062 = entry("STR_062", "Buggah", "Twich", "Common", "Comp", "Won a giant trophy in a default skin", s(48, 70, 42, 44, 36, 60)),
	STR_063 = entry("STR_063", "Clixxer", "Twich", "Rare", "Comp", "Box-fight trash-talk machine", s(58, 68, 56, 60, 76, 74)),
	STR_064 = entry("STR_064", "Mongrill", "Twich", "Common", "Comp", "SHING SHING SHING mic blowout", s(44, 46, 64, 42, 58, 66)),
	STR_065 = entry("STR_065", "NickEhFamily", "Twich", "Epic", "Comp", "Never back down, never what?!", s(76, 70, 78, 86, 36, 84)),
	-- VTubers & Shorts
	STR_066 = entry("STR_066", "Steelmouse", "Twich", "Rare", "VTuber", "Opera demon subathon record breaker", s(58, 56, 68, 66, 38, 82)),
	STR_067 = entry("STR_067", "Gurgle Shark", "BloxTube", "Common", "VTuber", "A single letter 'a' broke the internet", s(54, 46, 66, 52, 28, 38)),
	STR_068 = entry("STR_068", "Filiyawn", "Twich", "Common", "VTuber", "Full-body VR backflip wall crash", s(42, 38, 69, 44, 46, 52)),
	STR_069 = entry("STR_069", "Shyorca", "Twich", "Common", "VTuber", "Womp womp chat instigator", s(44, 42, 63, 48, 50, 48)),
	STR_070 = entry("STR_070", "NeuraBot", "Twich", "Common", "VTuber", "AI co-host that roasts her own creator", s(40, 36, 70, 46, 58, 60)),
	STR_071 = entry("STR_071", "KhabyHands", "Shorts", "Common", "Shorts", "Silent two-hand shrug billionaire", s(68, 62, 64, 50, 24, 42)),
	STR_072 = entry("STR_072", "Zack Kingdom", "Shorts", "Common", "Shorts", "Seamless jump-cut broom illusion", s(64, 54, 60, 52, 22, 48)),
	-- Secret
	STR_073 = entry("STR_073", "BroFist Prime", "BloxTube", "Secret", "Secret", "Brofist dynasty at peak internet power", s(100, 94, 96, 99, 88, 92)),
	STR_074 = entry("STR_074", "Golden MrFeast", "BloxTube", "Secret", "Secret", "Bought a glacier for a 60-second video", s(100, 100, 88, 98, 84, 96)),
	STR_075 = entry("STR_075", "Galactic QuesoOh", "Twich", "Secret", "Secret", "Gravitational pull bends all 6 stat bars", s(96, 90, 100, 95, 92, 98)),
} :: { [string]: StreamerPublicInfo }

-- 15 Collab (+8 to both on the same build) & Beef (head-to-head Drama swing) pairs. All invented, all playful.
StreamerPublicConfig.SYNERGY_PAIRS = {
	{ Id = "SYN_01", Type = "Collab", StreamerA = "STR_001", StreamerB = "STR_002", BannerText = "🤝 MARATHON DUO! +8" },
	{ Id = "SYN_02", Type = "Collab", StreamerA = "STR_002", StreamerB = "STR_003", BannerText = "🤝 LANGUAGE LESSON DUO! +8" },
	{ Id = "SYN_03", Type = "Collab", StreamerA = "STR_004", StreamerB = "STR_005", BannerText = "🤝 SNACK SQUAD! +8" },
	{ Id = "SYN_04", Type = "Collab", StreamerA = "STR_015", StreamerB = "STR_016", BannerText = "🤝 LOUD MIC KINGS! +8" },
	{ Id = "SYN_05", Type = "Collab", StreamerA = "STR_028", StreamerB = "STR_033", BannerText = "🤝 TREE PLANTING MOGULS! +8" },
	{ Id = "SYN_06", Type = "Collab", StreamerA = "STR_040", StreamerB = "STR_041", BannerText = "🤝 BLOX TITANS! +8" },
	{ Id = "SYN_07", Type = "Collab", StreamerA = "STR_037", StreamerB = "STR_038", BannerText = "🤝 JUMPSCARE OGS! +8" },
	{ Id = "SYN_08", Type = "Collab", StreamerA = "STR_054", StreamerB = "STR_065", BannerText = "🤝 FAMILY FRIENDLY FADE! +8" },
	{ Id = "SYN_09", Type = "Collab", StreamerA = "STR_029", StreamerB = "STR_030", BannerText = "🤝 HYDRATION EMPIRE! +8" },
	{ Id = "SYN_10", Type = "Beef", StreamerA = "STR_058", StreamerB = "STR_029", BannerText = "💥 LUNCHBOX BEEF! +5 DRAIN" },
	{ Id = "SYN_11", Type = "Beef", StreamerA = "STR_017", StreamerB = "STR_022", BannerText = "💥 TIER-LIST WAR! +5 DRAIN" },
	{ Id = "SYN_12", Type = "Beef", StreamerA = "STR_019", StreamerB = "STR_009", BannerText = "💥 ROAST SESSION! +5 DRAIN" },
	{ Id = "SYN_13", Type = "Beef", StreamerA = "STR_008", StreamerB = "STR_023", BannerText = "💥 PLATFORM FEUD! +5 DRAIN" },
	{ Id = "SYN_14", Type = "Beef", StreamerA = "STR_020", StreamerB = "STR_025", BannerText = "💥 LAG vs LOOT! +5 DRAIN" },
	{ Id = "SYN_15", Type = "Beef", StreamerA = "STR_041", StreamerB = "STR_043", BannerText = "💥 PLUSHIE DEBATE! +5 DRAIN" },
} :: { SynergyPair }
-- stylua: ignore end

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

function StreamerPublicConfig.Get(id: string): StreamerPublicInfo?
	return StreamerPublicConfig.ROSTER[id]
end

function StreamerPublicConfig.Count(): number
	local n = 0
	for _ in pairs(StreamerPublicConfig.ROSTER) do
		n += 1
	end
	return n
end

-- Best base stat of a character (ties resolved in STAT_ORDER).
function StreamerPublicConfig.BestStat(id: string): (GameConfig.StatKey, number)
	local info = StreamerPublicConfig.ROSTER[id]
	local bestKey: GameConfig.StatKey = GameConfig.STAT_ORDER[1]
	local bestVal = -1
	if info then
		for _, key in ipairs(GameConfig.STAT_ORDER) do
			local v = (info.Stats :: any)[key] :: number
			if v > bestVal then
				bestVal = v
				bestKey = key
			end
		end
	end
	return bestKey, bestVal
end

return StreamerPublicConfig
