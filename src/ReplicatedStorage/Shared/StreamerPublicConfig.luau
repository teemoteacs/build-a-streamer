--!strict
-- INFLUENCER BATTLE: the 75 real streamers / creators (CharacterDefinitions) + 15 Collab / Beef pairs.
--
-- Stats are PUBLIC in the Index and vary slightly per roll on the server (StreamerSecretStats.RollStats).
-- Save data keys on Id (STR_001..STR_075). Never change Ids.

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
	PortraitAssetId: string,
	RobloxUserId: number,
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
	robloxUserId: number,
	stats: StatMap
): StreamerPublicInfo
	return {
		Id = id,
		DisplayName = name,
		Platform = platform,
		Rarity = rarity,
		Bucket = bucket,
		Tagline = tagline,
		PortraitAssetId = "rbxasset://streamer_photos/" .. id .. ".jpg",
		RobloxUserId = robloxUserId,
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
	STR_001 = entry("STR_001", "IShowSpeed", "BloxTube", "Mythic", "IRL", "Barks at the mic & backflips off desks", 2513516324, s(98, 86, 95, 94, 91, 84)),
	STR_002 = entry("STR_002", "Kai Cenat", "Twich", "Mythic", "IRL", "30-day nonstop Mafiathon chaos room", 1109268114, s(97, 90, 93, 99, 76, 96)),
	STR_003 = entry("STR_003", "Ray", "Twich", "Epic", "IRL", "Wholesome language lessons gone viral", 4227590631, s(68, 55, 86, 74, 42, 72)),
	STR_004 = entry("STR_004", "Fanum", "Twich", "Epic", "IRL", "Fanum Tax: takes 30% of every plate", 72046610, s(72, 68, 88, 79, 64, 60)),
	STR_005 = entry("STR_005", "Duke Dennis", "Twich", "Legendary", "IRL", "Unspoken AMP aura since 1987", 68314876, s(84, 78, 76, 94, 68, 74)),
	STR_006 = entry("STR_006", "Agent 00", "Twich", "Rare", "IRL", "100-hour gaming marathon, zero naps", 416468, s(58, 56, 62, 60, 48, 80)),
	STR_007 = entry("STR_007", "Sketch", "Shorts", "Epic", "IRL", "What's up brother?! Special teams!", 5327481766, s(74, 60, 89, 82, 52, 64)),
	STR_008 = entry("STR_008", "Adin Ross", "Kickoff", "Legendary", "IRL", "High-roller Kick stream chaos magnet", 56272560, s(85, 92, 68, 82, 95, 62)),
	STR_009 = entry("STR_009", "N3on", "Kickoff", "Common", "IRL", "Chased through every mall on Earth", 7143059, s(42, 38, 36, 44, 71, 45)),
	STR_010 = entry("STR_010", "FaZe Lacy", "Twich", "Rare", "IRL", "Professional clip farmer", 6188358079, s(54, 52, 68, 62, 76, 58)),
	STR_011 = entry("STR_011", "Jasontheween", "Twich", "Rare", "IRL", "Rizz song merchant in 480p", 4415204168, s(56, 48, 77, 65, 54, 64)),
	STR_012 = entry("STR_012", "Plaqueboymax", "Twich", "Rare", "IRL", "5$TAR studio beat cookup", 28147775, s(55, 50, 64, 68, 52, 78)),
	STR_013 = entry("STR_013", "Stable Ronaldo", "Twich", "Common", "IRL", "Loudest mic peak in the hemisphere", 1526882921, s(46, 42, 65, 48, 50, 58)),
	STR_014 = entry("STR_014", "ExtraEmily", "Twich", "Common", "IRL", "Zero social anxiety sidewalk quests", 311460709, s(40, 38, 66, 45, 36, 62)),
	-- Variety
	STR_015 = entry("STR_015", "CaseOh", "Twich", "Mythic", "Variety", "1x1 Lego piece earthquake stomp", 4679714166, s(95, 84, 99, 92, 72, 94)),
	STR_016 = entry("STR_016", "Jynxzi", "Twich", "Legendary", "Variety", "Kicks the webcam across the room on Good Aim", 54225307, s(86, 78, 92, 88, 74, 94)),
	STR_017 = entry("STR_017", "xQc", "Kickoff", "Legendary", "Variety", "22-hour gibberish speedrun & flex", 328604639, s(88, 91, 78, 84, 93, 96)),
	STR_018 = entry("STR_018", "Tyler1", "Twich", "Epic", "Variety", "6'5 powerhouse, headset has dents", 65617066, s(74, 68, 82, 72, 85, 90)),
	STR_019 = entry("STR_019", "MoistCr1TiKaL", "BloxTube", "Epic", "Variety", "White tee deadpan internet judge", 14117774, s(78, 72, 84, 88, 70, 68)),
	STR_020 = entry("STR_020", "Dr Disrespect", "Kickoff", "Epic", "Variety", "Two-time back-to-back sunglasses arena champ", 7868093, s(70, 74, 68, 64, 90, 62)),
	STR_021 = entry("STR_021", "Asmongold", "Twich", "Rare", "Variety", "2-dollar steak & attic commentary", 85957347, s(62, 64, 56, 68, 79, 65)),
	STR_022 = entry("STR_022", "HasanAbi", "Twich", "Rare", "Variety", "Pauses every video for an 8-hour reaction", 136718696, s(58, 66, 48, 64, 81, 70)),
	STR_023 = entry("STR_023", "Ludwig", "BloxTube", "Rare", "Variety", "Chessboxing mogul event host", 6512464, s(64, 75, 68, 66, 46, 60)),
	STR_024 = entry("STR_024", "Valkyrae", "BloxTube", "Common", "Variety", "Screaming impostor lobby queen", 79107686, s(52, 50, 48, 54, 42, 64)),
	STR_025 = entry("STR_025", "Pokimane", "Twich", "Rare", "Variety", "OG variety royalty with a cookie empire", 75347517, s(66, 74, 52, 68, 77, 54)),
	STR_026 = entry("STR_026", "Sykkuno", "Twich", "Common", "Variety", "Covers mouth giggle troll", 28182827, s(48, 46, 63, 50, 30, 52)),
	STR_027 = entry("STR_027", "Fuslie", "Twich", "Common", "Variety", "Guitar power-chord variety vibes", 300586599, s(44, 45, 62, 48, 34, 55)),
	-- Challenge & Stunts
	STR_028 = entry("STR_028", "MrBeast", "BloxTube", "Mythic", "Challenge", "Last to leave the circle wins $1,000,000", 133943340, s(99, 99, 78, 96, 74, 92)),
	STR_029 = entry("STR_029", "KSI", "BloxTube", "Legendary", "Challenge", "Forehead laugh & Thick Of It", 10049472352, s(91, 93, 84, 86, 82, 74)),
	STR_030 = entry("STR_030", "Logan Paul", "BloxTube", "Epic", "Challenge", "PRIME hydration hype magnet", 29526602, s(76, 86, 54, 70, 89, 62)),
	STR_031 = entry("STR_031", "Airrack", "BloxTube", "Common", "Challenge", "Sneaks onto 100 islands for one stunt", 704670189, s(50, 48, 46, 44, 40, 67)),
	STR_032 = entry("STR_032", "Ryan Trahan", "BloxTube", "Rare", "Challenge", "Crossed the country starting from 1 penny", 870922588, s(64, 58, 66, 68, 32, 81)),
	STR_033 = entry("STR_033", "Mark Rober", "BloxTube", "Epic", "Challenge", "Glitter-bomb NASA squirrel engineer", 5167180196, s(82, 85, 72, 88, 30, 76)),
	STR_034 = entry("STR_034", "Dude Perfect", "BloxTube", "Rare", "Challenge", "Full-court stadium trickshot scream", 7771621, s(68, 76, 60, 62, 28, 64)),
	STR_035 = entry("STR_035", "Behzinga", "BloxTube", "Common", "Challenge", "Sidemen Sunday charity match legend", 55023339, s(46, 52, 64, 48, 38, 50)),
	STR_036 = entry("STR_036", "LazarBeam", "BloxTube", "Rare", "Challenge", "Use Code Lazar meme skybase", 1436154219, s(62, 58, 80, 60, 44, 52)),
	STR_037 = entry("STR_037", "Markiplier", "BloxTube", "Legendary", "Challenge", "WAS THAT THE BITE OF 87?!", 29366759, s(92, 84, 88, 91, 38, 82)),
	STR_038 = entry("STR_038", "Jacksepticeye", "BloxTube", "Epic", "Challenge", "TOP OF THE MORNIN megaphone", 49237414, s(80, 74, 86, 78, 36, 74)),
	STR_039 = entry("STR_039", "CoryxKenshin", "BloxTube", "Legendary", "Challenge", "The Shogun vanishes 9 months, returns at #1", 68192355, s(90, 78, 94, 92, 34, 62)),
	-- Roblox Creators
	STR_040 = entry("STR_040", "Flamingo", "BloxTube", "Legendary", "Roblox", "Admin-command chaos screamer", 339310190, s(88, 82, 95, 90, 68, 78)),
	STR_041 = entry("STR_041", "KreekCraft", "BloxTube", "Epic", "Roblox", "Flannel shirt 24/7 live event tracker", 140258990, s(76, 68, 64, 82, 62, 90)),
	STR_042 = entry("STR_042", "Caylus", "Shorts", "Rare", "Roblox", "Hyper-cut simulator loud reactions", 49141851, s(60, 56, 76, 58, 42, 68)),
	STR_043 = entry("STR_043", "LankyBox", "Shorts", "Epic", "Roblox", "Plushie dual-host overload", 362039058, s(78, 86, 66, 74, 72, 84)),
	STR_044 = entry("STR_044", "Denis", "BloxTube", "Common", "Roblox", "Sir Meows A Lot obby nostalgia", 121823922, s(52, 48, 62, 50, 26, 46)),
	STR_045 = entry("STR_045", "SketchYT", "BloxTube", "Common", "Roblox", "Orange twin chaos builder", 334133817, s(48, 44, 68, 46, 34, 48)),
	STR_046 = entry("STR_046", "Tofuu", "BloxTube", "Common", "Roblox", "Classic simulator hype pioneer", 6184004, s(46, 52, 50, 48, 36, 62)),
	STR_047 = entry("STR_047", "RussoPlays", "BloxTube", "Common", "Roblox", "Blue hair RB Battles host", 164279327, s(44, 46, 52, 64, 32, 54)),
	STR_048 = entry("STR_048", "TanqR", "Shorts", "Rare", "Roblox", "360 flick-shot masked sniper", 84743203, s(56, 48, 52, 64, 46, 79)),
	STR_049 = entry("STR_049", "Foltyn", "Shorts", "Common", "Roblox", "BedWars sweat keyboard smasher", 179362520, s(44, 40, 50, 42, 54, 68)),
	STR_050 = entry("STR_050", "Steak", "Shorts", "Rare", "Roblox", "Screaming egg head meme shorts", 8280328079, s(54, 44, 78, 60, 52, 62)),
	STR_051 = entry("STR_051", "KonekoKitten", "Kickoff", "Common", "Roblox", "Roblox commentary lore archive", 719944, s(40, 38, 44, 42, 69, 46)),
	STR_052 = entry("STR_052", "Poke", "BloxTube", "Common", "Roblox", "Roleplay mansion throwback", 8280112177, s(45, 48, 61, 44, 38, 46)),
	STR_053 = entry("STR_053", "ItsFunneh", "BloxTube", "Rare", "Roblox", "Krew squad comedy marathon", 95499539, s(64, 60, 75, 66, 28, 72)),
	-- Competitive
	STR_054 = entry("STR_054", "Ninja", "Twich", "Legendary", "Comp", "Imagine if Ninja got a low taper fade", 93877765, s(91, 88, 78, 86, 74, 84)),
	STR_055 = entry("STR_055", "Dream", "BloxTube", "Epic", "Comp", "Speedruns Minecraft in a smiley mask", 1170230856, s(78, 72, 56, 80, 89, 68)),
	STR_056 = entry("STR_056", "TommyInnit", "Twich", "Common", "Comp", "Loud British jump-cut laugh", 518725946, s(52, 46, 68, 50, 54, 44)),
	STR_057 = entry("STR_057", "Technoblade", "BloxTube", "Mythic", "Comp", "Technoblade never dies — undefeated PvP legend", 206845254, s(94, 80, 92, 98, 40, 97)),
	STR_058 = entry("STR_058", "DanTDM", "BloxTube", "Epic", "Comp", "Diamond Minecart OG lab legend", 42926736, s(85, 78, 74, 88, 42, 76)),
	STR_059 = entry("STR_059", "Sapnap", "Kickoff", "Common", "Comp", "Manhunt hunter flame headband", 79871440, s(44, 42, 48, 46, 52, 65)),
	STR_060 = entry("STR_060", "GeorgeNotFound", "Twich", "Common", "Comp", "Clout goggles screaming runner", 1323852926, s(46, 44, 62, 48, 38, 44)),
	STR_061 = entry("STR_061", "Tfue", "Kickoff", "Rare", "Comp", "Default skin tournament king", 112308958, s(62, 74, 54, 60, 64, 78)),
	STR_062 = entry("STR_062", "Bugha", "Twich", "Common", "Comp", "$3M World Cup trophy champion", 24498664, s(48, 70, 42, 44, 36, 60)),
	STR_063 = entry("STR_063", "Clix", "Twich", "Rare", "Comp", "Box-fight trash-talk wager machine", 97359, s(58, 68, 56, 60, 76, 74)),
	STR_064 = entry("STR_064", "Mongraal", "Twich", "Common", "Comp", "SHING SHING SHING mic blowout", 635038846, s(44, 46, 64, 42, 58, 66)),
	STR_065 = entry("STR_065", "Nick Eh 30", "Twich", "Epic", "Comp", "Never back down, never what?!", 20510110, s(76, 70, 78, 86, 36, 84)),
	-- VTubers & Shorts
	STR_066 = entry("STR_066", "Ironmouse", "Twich", "Rare", "VTuber", "Opera demon subathon record breaker", 871457, s(58, 56, 68, 66, 38, 82)),
	STR_067 = entry("STR_067", "Gawr Gura", "BloxTube", "Common", "VTuber", "A single letter 'a' broke the internet", 1879095196, s(54, 46, 66, 52, 28, 38)),
	STR_068 = entry("STR_068", "Filian", "Twich", "Common", "VTuber", "Full-body VR backflip wall crash", 118760540, s(42, 38, 69, 44, 46, 52)),
	STR_069 = entry("STR_069", "Shylily", "Twich", "Common", "VTuber", "Womp womp chat instigator", 1907107, s(44, 42, 63, 48, 50, 48)),
	STR_070 = entry("STR_070", "Neuro-sama", "Twich", "Common", "VTuber", "AI co-host that roasts her own creator", 733137998, s(40, 36, 70, 46, 58, 60)),
	STR_071 = entry("STR_071", "Khaby Lame", "Shorts", "Common", "Shorts", "Silent two-hand shrug billionaire", 2523715675, s(68, 62, 64, 50, 24, 42)),
	STR_072 = entry("STR_072", "Zach King", "Shorts", "Common", "Shorts", "Seamless jump-cut broom illusion", 2797607, s(64, 54, 60, 52, 22, 48)),
	-- Secret
	STR_073 = entry("STR_073", "PewDiePie", "BloxTube", "Secret", "Secret", "2016 Brofist dynasty at peak internet power", 30035783, s(100, 94, 96, 99, 88, 92)),
	STR_074 = entry("STR_074", "Golden MrBeast", "BloxTube", "Secret", "Secret", "Bought Antarctica for a 60-second video", 133943340, s(100, 100, 88, 98, 84, 96)),
	STR_075 = entry("STR_075", "Galactic CaseOh", "Twich", "Secret", "Secret", "Gravitational pull bends all 6 stat bars", 5451769218, s(96, 90, 100, 95, 92, 98)),
} :: { [string]: StreamerPublicInfo }

-- 15 Collab (+8 to both on the same build) & Beef (head-to-head Drama swing) pairs.
StreamerPublicConfig.SYNERGY_PAIRS = {
	{ Id = "SYN_01", Type = "Collab", StreamerA = "STR_001", StreamerB = "STR_002", BannerText = "🤝 SPEED x KAI DUO! +8" },
	{ Id = "SYN_02", Type = "Collab", StreamerA = "STR_002", StreamerB = "STR_003", BannerText = "🤝 KAI x RAY BROTHERHOOD! +8" },
	{ Id = "SYN_03", Type = "Collab", StreamerA = "STR_004", StreamerB = "STR_005", BannerText = "🤝 AMP HOUSE DUO! +8" },
	{ Id = "SYN_04", Type = "Collab", StreamerA = "STR_015", StreamerB = "STR_016", BannerText = "🤝 CASEOH x JYNXZI! +8" },
	{ Id = "SYN_05", Type = "Collab", StreamerA = "STR_028", StreamerB = "STR_033", BannerText = "🤝 TEAM TREES MOGULS! +8" },
	{ Id = "SYN_06", Type = "Collab", StreamerA = "STR_040", StreamerB = "STR_041", BannerText = "🤝 ROBLOX TITANS! +8" },
	{ Id = "SYN_07", Type = "Collab", StreamerA = "STR_037", StreamerB = "STR_038", BannerText = "🤝 HORROR OGs! +8" },
	{ Id = "SYN_08", Type = "Collab", StreamerA = "STR_054", StreamerB = "STR_065", BannerText = "🤝 FORTNITE ICONS! +8" },
	{ Id = "SYN_09", Type = "Collab", StreamerA = "STR_029", StreamerB = "STR_030", BannerText = "🤝 PRIME EMPIRE! +8" },
	{ Id = "SYN_10", Type = "Beef", StreamerA = "STR_058", StreamerB = "STR_029", BannerText = "💥 LUNCHLY BEEF! +5 DRAIN" },
	{ Id = "SYN_11", Type = "Beef", StreamerA = "STR_017", StreamerB = "STR_022", BannerText = "💥 TIER-LIST WAR! +5 DRAIN" },
	{ Id = "SYN_12", Type = "Beef", StreamerA = "STR_019", StreamerB = "STR_009", BannerText = "💥 MOIST vs N3ON ROAST! +5 DRAIN" },
	{ Id = "SYN_13", Type = "Beef", StreamerA = "STR_008", StreamerB = "STR_023", BannerText = "💥 PLATFORM FEUD! +5 DRAIN" },
	{ Id = "SYN_14", Type = "Beef", StreamerA = "STR_020", StreamerB = "STR_025", BannerText = "💥 STREAMER DRAMA! +5 DRAIN" },
	{ Id = "SYN_15", Type = "Beef", StreamerA = "STR_041", StreamerB = "STR_043", BannerText = "💥 BRAINROT DEBATE! +5 DRAIN" },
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
