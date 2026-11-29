--!strict
-- CharacterOutfits: how each parody influencer is dressed. Every catalog item here is made by Roblox (verified with
-- AvatarEditorService / MarketplaceService, 2026-11-28): no photo-real faces of real people, no brand logos.
-- The parody is carried by the gag: hairstyle, headwear, glasses, pet, colours and a signature prop.
-- The server turns each entry into an R15 avatar (Players:CreateHumanoidModelFromDescription) in
-- ReplicatedStorage.StreamerRigs; cards, Index, Fan Mail and the lobby showcase all use those avatars.

local CharacterOutfits = {}

export type Outfit = {
	Hair: number?,
	Hat: number?,
	FaceAcc: number?,
	Back: number?,
	Shoulder: number?,
	Neck: number?,
	Face: number,
	Skin: Color3,
	Shirt: Color3,
	Pants: Color3,
	Prop: string?, -- "Cash" | "Mic" | "Controller" | "Trophy" (procedural, held in the right hand)
}

-- Roblox-made catalog items -------------------------------------------------------------------------
local H = { -- hair
	BrownShort = 6993758617,
	BlackShort = 9243992729,
	BlondeShort = 9243987340,
	BrownFringe = 9243976603,
	BlondeFringe = 7193397693,
	RedFringe = 9243983205,
	BrownSide = 7193419595,
	BlackSide = 9244021842,
	FadeBlack = 7193405096,
	FadeBrown = 9244010432,
	DreadsBlack = 9174355709,
	DreadsBrown = 9244070571,
	SurferBlonde = 9244029916,
	MiddleBlack = 9244089488,
	MiddleBrown = 7193437847,
	LongBrown = 12819292,
	LongBlack = 12819326,
	LongRed = 2956239660,
	PonyBlack = 376527350,
	PonyBlonde = 398673196,
	PonyPurple = 398673423,
	PinkBob = 23729601,
	PinkLong = 61885694,
	BlueHair = 451221329,
	Messy = 26658141,
	CurlsBrown = 9244137452,
	StraightBlonde = 376526888,
}
local HAT = {
	CapRed = 48474313,
	CapBlack = 3210191970,
	GraffitiCap = 108829464,
	Beanie = 105332476,
	RobberBeanie = 81708856,
	Bandana = 22960008,
	GamerHeadset = 26423439,
	DeluxeHeadset = 100425864,
	RockinHeadset = 62231511,
	BlackHeadphones = 10467314620,
	DJHeadphones = 89625422,
	GildedCrown = 2180258728,
	AduriteCrown = 2163545468,
}
local FA = { -- face accessories
	Nerd = 11884330,
	Sleek = 51245241,
	Epic = 42847660,
	Cyber = 7466064529,
	Oversized = 121390054,
}
local BACK = { Guitar = 15121267846, Cape = 417456455, Backpack = 904510013 }
local SHOULDER = { Dog = 1744216488, BizCat = 121389389, RocketCat = 1340201503, SharkCat = 532181076 }
local FACE = {
	Smile = 144075659,
	Man = 86487700,
	Glee = 7074729,
	SmilingGirl = 209994875,
	Good = 7317793,
	Smug = 13038375,
	NotAmused = 7131886,
	Squiggle = 25166274,
	Heey = 21635565,
	Skeptic = 31117267,
	Shocked = 147144644,
	Fangs = 7074836,
}

local S = { -- skin
	Light = Color3.fromRGB(255, 214, 176),
	Fair = Color3.fromRGB(234, 184, 146),
	Tan = Color3.fromRGB(198, 138, 96),
	Brown = Color3.fromRGB(141, 90, 58),
	Dark = Color3.fromRGB(96, 62, 42),
	Egg = Color3.fromRGB(248, 242, 226),
}
local C = { -- clothing
	Red = Color3.fromRGB(220, 40, 50),
	Black = Color3.fromRGB(30, 30, 36),
	Grey = Color3.fromRGB(120, 124, 136),
	White = Color3.fromRGB(240, 240, 245),
	Blue = Color3.fromRGB(40, 110, 230),
	Navy = Color3.fromRGB(30, 50, 110),
	Green = Color3.fromRGB(40, 170, 70),
	Lime = Color3.fromRGB(130, 220, 40),
	Orange = Color3.fromRGB(245, 130, 30),
	Yellow = Color3.fromRGB(250, 200, 30),
	Purple = Color3.fromRGB(130, 60, 210),
	Pink = Color3.fromRGB(240, 100, 180),
	Khaki = Color3.fromRGB(190, 160, 110),
	Jeans = Color3.fromRGB(60, 90, 150),
	Gold = Color3.fromRGB(240, 185, 40),
}

local function o(
	hair: number?,
	hat: number?,
	fa: number?,
	extra: { [string]: number }?,
	face: number,
	skin: Color3,
	shirt: Color3,
	pants: Color3,
	prop: string?
): Outfit
	local e = extra or {}
	return {
		Hair = hair,
		Hat = hat,
		FaceAcc = fa,
		Back = e.Back,
		Shoulder = e.Shoulder,
		Neck = e.Neck,
		Face = face,
		Skin = skin,
		Shirt = shirt,
		Pants = pants,
		Prop = prop,
	}
end

-- stylua: ignore start
CharacterOutfits.OUTFITS = {
	STR_001 = o(H.FadeBlack, nil, nil, { Shoulder = SHOULDER.Dog }, FACE.Shocked, S.Dark, C.Red, C.Black, "Mic"), -- IShowBark
	STR_002 = o(H.DreadsBlack, HAT.GamerHeadset, nil, nil, FACE.Glee, S.Dark, C.Grey, C.Black), -- Kai Senap
	STR_003 = o(H.BlackSide, nil, FA.Nerd, nil, FACE.Smile, S.Fair, C.Orange, C.Jeans), -- Rayzor Ray
	STR_004 = o(H.FadeBlack, HAT.Bandana, nil, nil, FACE.Smug, S.Brown, C.Black, C.Grey), -- Snackum Tax
	STR_005 = o(H.FadeBlack, HAT.CapBlack, FA.Sleek, nil, FACE.Good, S.Dark, C.White, C.Black), -- Duke Dunkin
	STR_006 = o(H.BlackShort, HAT.GraffitiCap, nil, nil, FACE.Man, S.Brown, C.Blue, C.Black, "Controller"), -- Agent Snooze
	STR_007 = o(H.CurlsBrown, nil, FA.Nerd, nil, FACE.Glee, S.Light, C.Green, C.Khaki), -- Sketchy Brother
	STR_008 = o(H.BrownFringe, nil, FA.Sleek, nil, FACE.Smug, S.Fair, C.White, C.Black, "Cash"), -- Adin Loss
	STR_009 = o(H.BlackShort, nil, FA.Cyber, nil, FACE.Heey, S.Tan, C.Black, C.Black), -- NeonGlasses
	STR_010 = o(H.BlondeFringe, nil, nil, nil, FACE.Skeptic, S.Light, C.Pink, C.Black), -- Lazyy
	STR_011 = o(H.MiddleBlack, nil, nil, nil, FACE.Heey, S.Tan, C.Purple, C.Black, "Mic"), -- JasonTheWeenie
	STR_012 = o(H.DreadsBrown, HAT.BlackHeadphones, nil, nil, FACE.Smile, S.Brown, C.White, C.Black), -- Plaque Attack Max
	STR_013 = o(H.FadeBlack, nil, nil, nil, FACE.Shocked, S.Tan, C.Red, C.Black, "Mic"), -- StableRonaldo
	STR_014 = o(H.PonyBlonde, nil, nil, nil, FACE.SmilingGirl, S.Light, C.Yellow, C.Jeans), -- Extra Emmy
	STR_015 = o(H.BrownShort, HAT.DeluxeHeadset, nil, nil, FACE.Smile, S.Fair, C.Grey, C.Black), -- QuesoOh
	STR_016 = o(H.BlackShort, HAT.GamerHeadset, nil, nil, FACE.Shocked, S.Tan, C.Red, C.Black, "Controller"), -- Jinxy Jinx
	STR_017 = o(H.SurferBlonde, HAT.RockinHeadset, nil, nil, FACE.Heey, S.Light, C.Black, C.Black), -- xQcow
	STR_018 = o(H.LongBlack, nil, nil, nil, FACE.NotAmused, S.Light, C.Black, C.Black), -- Tantrum Tyler
	STR_019 = o(H.BlackSide, nil, nil, nil, FACE.Skeptic, S.Light, C.White, C.Jeans, "Mic"), -- PenguinZero
	STR_020 = o(H.BlackShort, nil, FA.Epic, nil, FACE.Smug, S.Light, C.Red, C.Black), -- Dr. Lagspect
	STR_021 = o(H.StraightBlonde, nil, nil, nil, FACE.Skeptic, S.Light, C.Grey, C.Black), -- Asmonroach
	STR_022 = o(H.BlackSide, nil, nil, nil, FACE.Smug, S.Tan, C.White, C.Khaki), -- Pausin' Abi
	STR_023 = o(H.BrownFringe, nil, nil, nil, FACE.Glee, S.Light, C.Blue, C.Black), -- Ludwiggles
	STR_024 = o(H.LongBlack, nil, nil, nil, FACE.SmilingGirl, S.Fair, C.Black, C.Black), -- Valkyray
	STR_025 = o(H.LongBlack, nil, nil, nil, FACE.SmilingGirl, S.Fair, C.Pink, C.Black), -- Pokimoney
	STR_026 = o(H.BlackSide, nil, nil, nil, FACE.Squiggle, S.Fair, C.White, C.Black), -- Sykunoodle
	STR_027 = o(H.LongBrown, nil, nil, { Back = BACK.Guitar }, FACE.SmilingGirl, S.Fair, C.Purple, C.Black), -- Fuzzlie
	STR_028 = o(H.BrownShort, nil, nil, nil, FACE.Glee, S.Light, C.Black, C.Navy, "Cash"), -- MrFeast
	STR_029 = o(H.FadeBlack, nil, nil, nil, FACE.Smug, S.Brown, C.Black, C.Black, "Mic"), -- KSighs
	STR_030 = o(H.BlondeShort, nil, FA.Sleek, nil, FACE.Smug, S.Light, C.Blue, C.Black), -- LoganPawl
	STR_031 = o(H.BlondeFringe, HAT.CapRed, nil, nil, FACE.Glee, S.Light, C.Orange, C.Black), -- Airwreck
	STR_032 = o(H.BrownFringe, nil, nil, { Back = BACK.Backpack }, FACE.Smile, S.Light, C.Green, C.Khaki), -- RyanPenny
	STR_033 = o(H.BrownSide, nil, nil, nil, FACE.Good, S.Light, C.Navy, C.Khaki), -- MarkRobber
	STR_034 = o(H.BrownShort, HAT.CapBlack, nil, nil, FACE.Smile, S.Light, C.Green, C.Black), -- DudePerfekt
	STR_035 = o(H.BlackShort, nil, nil, nil, FACE.Glee, S.Tan, C.White, C.Black), -- Sideguys
	STR_036 = o(H.BlondeShort, nil, nil, { Back = BACK.Cape }, FACE.Glee, S.Light, C.Yellow, C.Black), -- LazerBeamz
	STR_037 = o(H.BlackSide, nil, nil, nil, FACE.Shocked, S.Fair, C.Black, C.Black), -- Markiplyer
	STR_038 = o(H.BrownFringe, nil, nil, nil, FACE.Glee, S.Light, C.Green, C.Black, "Mic"), -- Jackseptic Guy
	STR_039 = o(H.BlackShort, nil, FA.Oversized, nil, FACE.Heey, S.Brown, C.Purple, C.Black), -- Cory Kenshine
	STR_040 = o(H.Messy, nil, nil, { Shoulder = SHOULDER.RocketCat }, FACE.Shocked, S.Light, C.Pink, C.Black), -- Flamingle
	STR_041 = o(H.BrownShort, nil, nil, nil, FACE.Smile, S.Light, C.Red, C.Jeans), -- KreekKraft
	STR_042 = o(H.BlackShort, nil, nil, nil, FACE.Shocked, S.Tan, C.Blue, C.Black), -- Kaylus Blox
	STR_043 = o(H.BlueHair, HAT.DJHeadphones, nil, nil, FACE.Glee, S.Light, C.Blue, C.Yellow), -- LankyBoxers
	STR_044 = o(H.BlackSide, nil, nil, { Shoulder = SHOULDER.BizCat }, FACE.Smile, S.Light, C.Blue, C.Black), -- Denny Daily
	STR_045 = o(H.RedFringe, nil, nil, nil, FACE.Glee, S.Light, C.Orange, C.Black), -- Scribble Blox
	STR_046 = o(H.BlondeShort, nil, nil, nil, FACE.Smile, S.Light, C.Blue, C.Black), -- Tofoo
	STR_047 = o(H.BlueHair, nil, nil, nil, FACE.Glee, S.Light, C.Black, C.Black), -- Rustoplays
	STR_048 = o(nil, HAT.RobberBeanie, FA.Cyber, nil, FACE.Man, S.Fair, C.Black, C.Black), -- TankR
	STR_049 = o(H.BrownFringe, HAT.GamerHeadset, nil, nil, FACE.NotAmused, S.Light, C.Red, C.Black, "Controller"), -- Foltron
	STR_050 = o(nil, nil, nil, nil, FACE.Shocked, S.Egg, C.Orange, C.Black), -- SteakEgg
	STR_051 = o(H.PonyBlack, nil, nil, { Shoulder = SHOULDER.RocketCat }, FACE.Skeptic, S.Fair, C.Black, C.Black), -- KonekoCat
	STR_052 = o(H.BrownSide, nil, nil, nil, FACE.Smile, S.Light, C.Purple, C.Black), -- PokeBlox
	STR_053 = o(H.PonyPurple, nil, nil, nil, FACE.SmilingGirl, S.Fair, C.Purple, C.Black), -- ItsFunbun
	STR_054 = o(H.BlueHair, nil, nil, nil, FACE.Smug, S.Light, C.Black, C.Black, "Controller"), -- NinjuhLowTaper
	STR_055 = o(H.BrownShort, nil, nil, nil, FACE.Smile, S.Light, C.Lime, C.Black), -- DreamMask
	STR_056 = o(H.BlondeFringe, nil, nil, nil, FACE.Glee, S.Light, C.Red, C.Black), -- TommyInbox
	STR_057 = o(nil, HAT.GildedCrown, nil, { Back = BACK.Cape }, FACE.Good, S.Light, C.Pink, C.Black), -- Pixel Paladin
	STR_058 = o(H.BlueHair, nil, nil, nil, FACE.Glee, S.Light, C.White, C.Black), -- DanTMD
	STR_059 = o(H.BlackShort, HAT.Bandana, nil, nil, FACE.Smug, S.Fair, C.Purple, C.Black), -- Sapnope
	STR_060 = o(H.BrownFringe, nil, FA.Epic, nil, FACE.Shocked, S.Light, C.Blue, C.Black), -- GogglesNotFound
	STR_061 = o(H.BrownFringe, HAT.CapBlack, nil, nil, FACE.Man, S.Light, C.Black, C.Black, "Controller"), -- Tfoo
	STR_062 = o(H.BrownShort, nil, nil, nil, FACE.Glee, S.Light, C.White, C.Black, "Trophy"), -- Buggah
	STR_063 = o(H.BlackShort, HAT.DeluxeHeadset, nil, nil, FACE.Smug, S.Tan, C.Blue, C.Black), -- Clixxer
	STR_064 = o(H.CurlsBrown, HAT.GamerHeadset, nil, nil, FACE.Shocked, S.Light, C.Red, C.Black), -- Mongrill
	STR_065 = o(H.BrownShort, HAT.Beanie, nil, nil, FACE.Glee, S.Light, C.Red, C.Black, "Controller"), -- NickEhFamily
	STR_066 = o(H.PinkLong, nil, nil, nil, FACE.Fangs, S.Light, C.Purple, C.Black), -- Steelmouse
	STR_067 = o(H.StraightBlonde, nil, nil, { Shoulder = SHOULDER.SharkCat }, FACE.SmilingGirl, S.Light, C.Blue, C.White), -- Gurgle Shark
	STR_068 = o(H.LongBrown, nil, nil, nil, FACE.Glee, S.Light, C.Purple, C.Black), -- Filiyawn
	STR_069 = o(H.PinkBob, nil, nil, nil, FACE.Smug, S.Light, C.Black, C.White), -- Shyorca
	STR_070 = o(H.LongRed, nil, FA.Cyber, nil, FACE.Skeptic, S.Light, C.White, C.Black), -- NeuraBot
	STR_071 = o(H.FadeBlack, nil, nil, nil, FACE.NotAmused, S.Dark, C.White, C.Black), -- KhabyHands
	STR_072 = o(H.BlackShort, nil, nil, { Back = BACK.Cape }, FACE.Smug, S.Fair, C.Black, C.Black), -- Zack Kingdom
	STR_073 = o(H.BlondeShort, HAT.GildedCrown, nil, nil, FACE.Glee, S.Light, C.Black, C.Jeans), -- BroFist Prime
	STR_074 = o(H.BrownShort, HAT.AduriteCrown, nil, nil, FACE.Glee, S.Light, C.Gold, C.Gold, "Cash"), -- Golden MrFeast
	STR_075 = o(H.BrownShort, HAT.DeluxeHeadset, FA.Cyber, { Back = BACK.Cape }, FACE.Smile, S.Fair, C.Purple, C.Navy), -- Galactic QuesoOh
} :: { [string]: Outfit }
-- stylua: ignore end

function CharacterOutfits.Get(id: string): Outfit?
	return CharacterOutfits.OUTFITS[id]
end

return CharacterOutfits
