--!strict
-- Deterministic ORIGINAL look for every parody influencer, derived from the character id. Shared by the 3D rigs
-- (RigAndGagGenerator) and the 2D card portraits (UI/CharacterArt) so a character looks the same everywhere.

local GameConfig = require(script.Parent.GameConfig)
local StreamerPublicConfig = require(script.Parent.StreamerPublicConfig)

local CharacterLook = {}

export type Look = {
	Skin: Color3,
	Hair: Color3,
	HairHeight: number, -- 0..2
	Shirt: Color3,
	Pants: Color3,
	Accent: Color3,
	Accessory: string,
	Initials: string,
}

CharacterLook.SKIN_TONES = {
	Color3.fromRGB(255, 214, 176),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(198, 138, 96),
	Color3.fromRGB(141, 90, 58),
	Color3.fromRGB(245, 205, 48),
}
CharacterLook.HAIR_COLORS = {
	Color3.fromRGB(38, 28, 22),
	Color3.fromRGB(92, 58, 34),
	Color3.fromRGB(230, 196, 92),
	Color3.fromRGB(214, 74, 52),
	Color3.fromRGB(80, 160, 255),
	Color3.fromRGB(255, 120, 200),
	Color3.fromRGB(150, 255, 120),
	Color3.fromRGB(240, 240, 250),
}
CharacterLook.PANTS_COLORS = {
	Color3.fromRGB(32, 38, 54),
	Color3.fromRGB(60, 72, 110),
	Color3.fromRGB(40, 40, 40),
	Color3.fromRGB(120, 90, 60),
	Color3.fromRGB(230, 230, 236),
}
CharacterLook.PLATFORM_COLORS = {
	Twich = Color3.fromRGB(145, 70, 255),
	Kickoff = Color3.fromRGB(56, 224, 78),
	BloxTube = Color3.fromRGB(235, 52, 64),
	Shorts = Color3.fromRGB(255, 118, 42),
}
CharacterLook.ACCESSORIES = {
	IRL = { "Cap", "Headphones", "Chain" },
	Variety = { "Headphones", "Glasses", "Beanie" },
	Challenge = { "Cap", "Crown", "Chain" },
	Roblox = { "Beanie", "Headphones", "Cap" },
	Comp = { "Headphones", "Visor", "Glasses" },
	VTuber = { "CatEars", "Halo", "Headphones" },
	Shorts = { "Glasses", "Cap", "Beanie" },
	Secret = { "Crown", "Halo", "Crown" },
}

local function initialsOf(name: string): string
	local letters = {}
	for word in string.gmatch(name, "[%w]+") do
		table.insert(letters, string.upper(string.sub(word, 1, 1)))
		if #letters == 2 then
			break
		end
	end
	if #letters == 1 then
		local second = string.sub(name, 2, 2)
		table.insert(letters, string.upper(second))
	end
	return table.concat(letters)
end

local cache: { [string]: Look } = {}

function CharacterLook.Get(id: string): Look
	local hit = cache[id]
	if hit then
		return hit
	end
	local info = StreamerPublicConfig.ROSTER[id]
	local n = tonumber(string.sub(id, 5)) or 1
	local bucket = if info then info.Bucket else "IRL"
	local list = (CharacterLook.ACCESSORIES :: any)[bucket] or CharacterLook.ACCESSORIES.IRL
	local look: Look = {
		Skin = CharacterLook.SKIN_TONES[((n - 1) % #CharacterLook.SKIN_TONES) + 1],
		Hair = CharacterLook.HAIR_COLORS[((n * 3) % #CharacterLook.HAIR_COLORS) + 1],
		HairHeight = n % 3,
		Shirt = if info
			then ((CharacterLook.PLATFORM_COLORS :: any)[info.Platform] or Color3.fromRGB(80, 130, 240))
			else Color3.fromRGB(80, 130, 240),
		Pants = CharacterLook.PANTS_COLORS[(n % #CharacterLook.PANTS_COLORS) + 1],
		Accent = if info
			then ((GameConfig.RARITY_COLORS :: any)[info.Rarity] or Color3.new(1, 1, 1))
			else Color3.new(1, 1, 1),
		Accessory = list[(n % #list) + 1],
		Initials = initialsOf(if info then info.DisplayName else id),
	}
	cache[id] = look
	return look
end

return CharacterLook
