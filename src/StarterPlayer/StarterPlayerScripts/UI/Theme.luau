--!strict
-- Design tokens for BUILD A STREAMER UI. Mirrors the Figma file "Build a Streamer UI" (variables: Primitives,
-- Color, Dimension; text styles Display/*, Label/*, Body/*). Change a value here and every UIKit component follows.

local Theme = {}

local function hex(h: string): Color3
	return Color3.fromHex(h)
end

-- Primitives (Figma: Primitives collection)
-- Studs-style neutral slate (was purple ink): dark slate panels, lighter slate rows, near-black outlines.
Theme.Ink900 = hex("#111217")
Theme.Ink800 = hex("#2C2F38")
Theme.Ink700 = hex("#3C404B")
Theme.Ink600 = hex("#4E5361")
Theme.Ink400 = hex("#7D8394")
Theme.Ink200 = hex("#C3C8D4")
Theme.White = hex("#FFFFFF")

-- Semantic colors (Figma: Color collection)
Theme.Color = {
	Canvas = Theme.Ink900,
	Panel = Theme.Ink800,
	PanelRaised = Theme.Ink700,
	Slot = Theme.Ink600,
	Outline = Theme.Ink900,
	OutlineSoft = Theme.Ink400,
	Text = Theme.White,
	TextMuted = Theme.Ink200,
	TextGold = hex("#FFE27A"),
	Trending = hex("#FF8A2A"),
	Tell = hex("#3FE0FF"),
	Badge = hex("#FF3D63"),
	HpFull = hex("#2FD672"),
	HpMid = hex("#FFC21A"),
	HpLow = hex("#FF3D63"),
	HpShield = hex("#8FD8FF"),
}

export type ButtonColor = "Purple" | "Gold" | "Green" | "Red" | "Blue"

-- Glossy button palettes: Top (gloss/hover), Base (fill), Shade (pressed/lower edge)
Theme.Button = {
	Purple = { Top = hex("#C4A6FF"), Base = hex("#8B5CF6"), Shade = hex("#5B21B6") },
	Gold = { Top = hex("#FFE27A"), Base = hex("#FFC21A"), Shade = hex("#D97706") },
	Green = { Top = hex("#8CF5B5"), Base = hex("#2FD672"), Shade = hex("#118A43") },
	Red = { Top = hex("#FF9AAE"), Base = hex("#FF3D63"), Shade = hex("#B3123A") },
	Blue = { Top = hex("#8FD8FF"), Base = hex("#2FA8FF"), Shade = hex("#1E5FD6") },
}

Theme.Rarity = {
	Common = hex("#C3CBD6"),
	Rare = hex("#40D2FF"),
	Epic = hex("#B25CFF"),
	Legendary = hex("#FFAE24"),
	Mythic = hex("#FF3AD4"),
	Secret = hex("#FFF36B"),
}

-- Colorblind-safe rarity shapes (Figma: RarityFrame / RarityShape). Shape + color, never color alone.
-- Glyphs verified to render in Roblox fonts (hexagon / 8-point star glyphs do not, so Mythic = ❖, Secret = ✿).
Theme.RarityGlyph = {
	Common = "●",
	Rare = "◆",
	Epic = "▲",
	Legendary = "★",
	Mythic = "❖",
	Secret = "✿",
}

Theme.Stat = {
	Popularity = { Color = hex("#FFC42D"), Glyph = "★" },
	Wealth = { Color = hex("#44D662"), Glyph = "$" },
	Comedy = { Color = hex("#FF8438"), Glyph = "HA" },
	Influence = { Color = hex("#52B2FF"), Glyph = "@" },
	Drama = { Color = hex("#FF3E55"), Glyph = "!" },
	Grind = { Color = hex("#B266FF"), Glyph = "24" },
}

-- Dimension (Figma: Dimension collection)
Theme.Space = { XS = 4, SM = 8, MD = 12, LG = 16, XL = 24, XXL = 32 }
Theme.Radius = { SM = 8, MD = 14, LG = 20, XL = 28, Full = 999, Button = 6, Tile = 10 }
Theme.Stroke = { Outline = 4, Thick = 6, Text = 3 }
Theme.TouchMin = 44

-- Typography (Figma text styles). Both families ship with Roblox.
Theme.Font = {
	-- v2: Fredoka One everywhere with a heavy ink stroke (closer to the reference look than Luckiest Guy).
	Display = Enum.Font.FredokaOne, -- Display/XL 72, L 48, M 32, S 24
	Label = Enum.Font.FredokaOne, -- Label/L 22, M 18, S 14
	Body = Enum.Font.FredokaOne, -- Body/M 16, S 13
}
Theme.TextSize = {
	DisplayXL = 72,
	DisplayL = 48,
	DisplayM = 32,
	DisplayS = 24,
	LabelL = 22,
	LabelM = 18,
	LabelS = 14,
	BodyM = 16,
	BodyS = 13,
}

-- Procedural UI textures (tools/blender/make_ui_textures.py, original). White-based: tint with ImageColor3/UIGradient.
Theme.Texture = {
	Button = "rbxassetid://83569404701819", -- 128px bevel, 9-slice centre 24..104
	Tile = "rbxassetid://112926385069978", -- bevel + inner light edge
	Panel = "rbxassetid://134134574296380",
	Gloss = "rbxassetid://81595765625577",
	Stripes = "rbxassetid://95222603904806", -- 64px seamless tile
	Glow = "rbxassetid://88962340555807",
	Shadow = "rbxassetid://86319465869805",
}
Theme.SliceCenter = Rect.new(24, 24, 104, 104)

-- Accessibility settings (Settings screen). Read by UIKit at tween time, so changes apply immediately.
Theme.Settings = {
	ReduceMotion = false,
	TextScale = 1.0, -- 1.0 / 1.15 / 1.3
}

-- Motion (durations live in GameConfig.ANIM for gameplay; these are UI micro-interactions).
Theme.Motion = {
	HoverSeconds = 0.12,
	PressSeconds = 0.06,
	ReleaseSeconds = 0.18,
	PopSeconds = 0.26,
	HoverScale = 1.04,
	PressScale = 0.92,
	PressDrop = 3, -- px the face drops onto its shadow when pressed
}

function Theme.Tween(seconds: number, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): TweenInfo
	local s = if Theme.Settings.ReduceMotion then math.min(seconds, 0.05) else seconds
	return TweenInfo.new(s, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out)
end

return Theme
