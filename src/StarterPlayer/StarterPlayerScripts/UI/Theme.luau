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

export type ButtonColor = "Purple" | "Gold" | "Green" | "Red" | "Blue" | "Grey"

-- Button ramps from the 3D-block UI kit: Top = light end of the face gradient, Base = saturated end,
-- Shade = depth block colour (darker copy 5px lower).
Theme.Button = {
	Green = { Top = Color3.fromRGB(196, 255, 70), Base = Color3.fromRGB(52, 200, 40), Shade = Color3.fromRGB(29, 110, 22) },
	Gold = { Top = Color3.fromRGB(255, 240, 110), Base = Color3.fromRGB(250, 170, 10), Shade = Color3.fromRGB(137, 94, 6) },
	Red = { Top = Color3.fromRGB(255, 130, 110), Base = Color3.fromRGB(214, 30, 40), Shade = Color3.fromRGB(118, 17, 22) },
	Blue = { Top = Color3.fromRGB(120, 214, 255), Base = Color3.fromRGB(30, 120, 240), Shade = Color3.fromRGB(17, 66, 132) },
	Purple = { Top = Color3.fromRGB(240, 130, 255), Base = Color3.fromRGB(160, 40, 220), Shade = Color3.fromRGB(88, 22, 121) },
	Grey = { Top = Color3.fromRGB(150, 154, 170), Base = Color3.fromRGB(84, 88, 104), Shade = Color3.fromRGB(46, 48, 57) },
}

-- Rarity colours from the UI kit's cards (Secret uses the kit's Prismatic ramp).
Theme.Rarity = {
	Common = Color3.fromRGB(110, 205, 0),
	Rare = Color3.fromRGB(0, 120, 235),
	Epic = Color3.fromRGB(128, 20, 215),
	Legendary = Color3.fromRGB(245, 160, 0),
	Mythic = Color3.fromRGB(225, 30, 80),
	Secret = Color3.fromRGB(110, 90, 255),
}
-- Card face gradients (light to saturated) per rarity.
Theme.RarityGradient = {
	Common = { Color3.fromRGB(200, 255, 70), Color3.fromRGB(110, 205, 0) },
	Rare = { Color3.fromRGB(90, 205, 255), Color3.fromRGB(0, 120, 235) },
	Epic = { Color3.fromRGB(214, 110, 255), Color3.fromRGB(128, 20, 215) },
	Legendary = { Color3.fromRGB(255, 236, 80), Color3.fromRGB(245, 160, 0) },
	Mythic = { Color3.fromRGB(255, 130, 160), Color3.fromRGB(225, 30, 80) },
	Secret = { Color3.fromRGB(255, 140, 225), Color3.fromRGB(110, 90, 255) },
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
Theme.Stroke = { Outline = 3, Thick = 5, Text = 2.5 } -- UI kit: black outline of 3
Theme.TouchMin = 44

-- Typography (Figma text styles). Both families ship with Roblox.
Theme.Font = {
	-- v2: Fredoka One everywhere with a heavy ink stroke (closer to the reference look than Luckiest Guy).
	Display = Enum.Font.FredokaOne, -- Display/XL 72, L 48, M 32, S 24
	Label = Enum.Font.FredokaOne, -- Label/L 22, M 18, S 14
	Body = Enum.Font.FredokaOne, -- Body/M 16, S 13
}
-- Typography: Fredoka One (the front-page simulator standard; white fill, heavy black stroke, drop-shadow copy).
-- UIKit.Text applies this FontFace to every label.
Theme.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
Theme.FontFaceBold = Font.new("rbxasset://fonts/families/FredokaOne.json")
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
