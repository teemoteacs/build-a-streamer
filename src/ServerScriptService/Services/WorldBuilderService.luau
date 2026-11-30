--!strict
-- 2026-11-30: AFTERGLOW DISTRICT map swap. The gameplay layout below is unchanged (spawn, battle tables, leaderboards,
-- stands, Pro Rooftop); the old rooftop slab, parapets, skyline, CityDecor and daytime lighting are replaced by the
-- imported Afterglow District city (ServerStorage.AfterglowDistrictKit + ServerStorage.AfterglowDistrictSetup) and a
-- muted cyberpunk night look. Battle-table desks use the kit's DuelTable / TrioTable / SquadTable meshes; the Seats,
-- chairs (chair cosmetics), prompts and billboards are the same as before.
-- Backup of the previous version: ServerStorage.Backups.WorldBuilderService_Backup_2026_11_30
--
-- INFLUENCER CITY: the procedural rooftop lobby (layout studied from the reference, all geometry original).
--
--   Spawn ring (south)  →  brick walkway north  →  three leaderboard towers + logo billboard (north end)
--   Left + right of the walkway: battle tables on neon floor outlines (1v1 Showdown ×8, Arena ×2)
--   West: SHOP kiosk + Daily gift.   East: INDEX showcase with featured influencers.
--   Behind the towers: stairs to the gated PRO ROOFTOP (4-player tables).
--   Around the edge: brick parapet, then a skyline of glass towers with neon bands and billboards.
--
-- Ambient motion (spinning coins, bobbing icons, billboard scroll) is animated on each client by tag
-- (LobbyController) so the server never streams per-frame CFrames. Geometry is plain parts (no external meshes).

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RigAndGagGenerator = require(ReplicatedStorage.Shared.RigAndGagGenerator)
local StreamerPublicConfig = require(ReplicatedStorage.Shared.StreamerPublicConfig)

local CityDecor = require(script.Parent.CityDecor)
local DataService = require(script.Parent.DataService)
local DraftAndTableService = require(script.Parent.DraftAndTableService)
local LeaderboardService = require(script.Parent.LeaderboardService)

local WorldBuilderService = {}

local FONT = Enum.Font.FredokaOne
local INK = Color3.fromRGB(20, 15, 43)

local ROOF_Y = 0.2 -- gameplay floor reference: the Afterglow plaza paving top is at ROOF_Y + 0.4
local VIP_Y = 22 -- pro rooftop deck height

-- Afterglow District kit + setup (imported into ServerStorage)
local ServerStorage = game:GetService("ServerStorage")
local AFTERGLOW_KIT = "AfterglowDistrictKit"
local AFTERGLOW_SETUP = "AfterglowDistrictSetup"
local function afterglow(): (any, Instance?)
	local kit = ServerStorage:FindFirstChild(AFTERGLOW_KIT)
	local setupModule = ServerStorage:FindFirstChild(AFTERGLOW_SETUP)
	if not (kit and setupModule and setupModule:IsA("ModuleScript")) then
		warn("[WorldBuilderService] Afterglow District kit or setup missing in ServerStorage")
		return nil, nil
	end
	return require(setupModule :: ModuleScript) :: any, kit
end
-- muted palette for the old bright accents (keeps each hue, drops saturation + brightness)
local function mute(c: Color3): Color3
	return c:Lerp(Color3.fromRGB(60, 70, 92), 0.55)
end

---------------------------------------------------------------------------------------------------- primitives
type PartProps = {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Parent: Instance,
	Transparency: number?,
	CanCollide: boolean?,
	Shape: Enum.PartType?,
	Reflectance: number?,
}

local function part(p: PartProps): Part
	local x = Instance.new("Part")
	x.Name = p.Name or "Part"
	x.Anchored = true
	x.Size = p.Size
	x.CFrame = p.CFrame
	x.Color = p.Color
	x.Material = p.Material or Enum.Material.SmoothPlastic
	x.Transparency = p.Transparency or 0
	x.CanCollide = if p.CanCollide == nil then true else p.CanCollide
	x.Reflectance = p.Reflectance or 0
	if p.Shape then
		x.Shape = p.Shape
	end
	x.TopSurface = Enum.SurfaceType.Smooth
	x.BottomSurface = Enum.SurfaceType.Smooth
	x.CastShadow = p.Size.Magnitude > 3
	x.Parent = p.Parent
	return x
end

local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Chunky outlined label on a SurfaceGui.
local function surfaceText(
	target: BasePart,
	face: Enum.NormalId,
	text: string,
	color: Color3,
	bg: Color3?,
	pixelsPerStud: number?
): TextLabel
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = pixelsPerStud or 40
	sg.LightInfluence = 0
	sg.Brightness = 1.4
	sg.Parent = target
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = bg or Color3.new()
	lbl.BackgroundTransparency = if bg then 0 else 1
	lbl.TextColor3 = color
	lbl.Font = FONT
	lbl.TextScaled = true
	lbl.Text = text
	lbl.Parent = sg
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 4
	stroke.Parent = lbl
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.PaddingTop = UDim.new(0.06, 0)
	pad.PaddingBottom = UDim.new(0.06, 0)
	pad.Parent = lbl
	return lbl
end

local function billboard(adornee: BasePart, size: UDim2, offset: Vector3, maxDistance: number?): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Size = size
	bb.StudsOffsetWorldSpace = offset
	bb.MaxDistance = maxDistance or 120
	bb.LightInfluence = 0
	bb.Adornee = adornee
	bb.Parent = adornee
	return bb
end

local function bbLabel(
	parent: Instance,
	text: string,
	color: Color3,
	size: UDim2,
	pos: UDim2,
	stroke: number?
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Font = FONT
	l.TextScaled = true
	l.TextColor3 = color
	l.Text = text
	l.Parent = parent
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = stroke or 3
	s.Parent = l
	return l
end

local function prompt(parent: BasePart, action: string, object: string, onTriggered: (player: Player) -> ())
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = 12
	p.RequiresLineOfSight = false
	p.Parent = parent
	p.Triggered:Connect(onTriggered)
	return p
end

local function openModal(player: Player, modal: string)
	Remotes.GetEvent("OpenClientModal"):FireClient(player, { Modal = modal })
end

---------------------------------------------------------------------------------------------------- lighting
-- Afterglow night: muted cyberpunk (low saturation, dim neon, blue haze). The old daytime values are in the backup.
local LIGHTING_MODE = "Day" -- "Day" = bright sky-island afternoon (matched to the reference game), "Night" = Afterglow night

local function setupDayLighting()
	Lighting.ClockTime = 14.5
	Lighting.GeographicLatitude = 30
	Lighting.Brightness = 3
	Lighting.ExposureCompensation = 0
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.Ambient = Color3.fromRGB(120, 128, 150)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 158, 180)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 248, 235)
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.3
	for _, c in ipairs(Lighting:GetChildren()) do
		if c:IsA("PostEffect") or c:IsA("Atmosphere") or c:IsA("Sky") then
			c:Destroy()
		end
	end
	local atm = Instance.new("Atmosphere")
	atm.Density = 0.25
	atm.Offset = 0.15
	atm.Color = Color3.fromRGB(200, 225, 255)
	atm.Decay = Color3.fromRGB(120, 170, 235)
	atm.Glare = 0.3
	atm.Haze = 1
	atm.Parent = Lighting
	local sky = Instance.new("Sky")
	sky.SunAngularSize = 12
	sky.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.3
	bloom.Size = 20
	bloom.Threshold = 1.5
	bloom.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.04
	rays.Spread = 0.6
	rays.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Saturation = 0.2
	cc.Contrast = 0.08
	cc.Brightness = 0.03
	cc.Parent = Lighting
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
		clouds.Cover = 0.55
		clouds.Density = 0.7
		clouds.Color = Color3.fromRGB(255, 255, 255)
		clouds.Parent = terrain
	end
end

local function setupNightLighting()
	Lighting.ClockTime = 0.5
	Lighting.Brightness = 2
	Lighting.ExposureCompensation = 0.45
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.5
	Lighting.Ambient = Color3.fromRGB(78, 86, 112)
	Lighting.OutdoorAmbient = Color3.fromRGB(120, 128, 158)
	Lighting.GlobalShadows = true
	for _, c in ipairs(Lighting:GetChildren()) do
		if c:IsA("PostEffect") or c:IsA("Atmosphere") or c:IsA("Sky") then
			c:Destroy()
		end
	end
	local atm = Instance.new("Atmosphere")
	atm.Density = 0.3
	atm.Offset = 0.1
	atm.Color = Color3.fromRGB(100, 120, 145)
	atm.Decay = Color3.fromRGB(70, 78, 110)
	atm.Glare = 0
	atm.Haze = 1.2
	atm.Parent = Lighting
	local sky = Instance.new("Sky")
	sky.StarCount = 2500
	sky.MoonAngularSize = 9
	sky.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.25
	bloom.Size = 18
	bloom.Threshold = 1.35
	bloom.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Saturation = -0.25
	cc.Contrast = 0.1
	cc.Brightness = 0.03
	cc.TintColor = Color3.fromRGB(225, 235, 255)
	cc.Parent = Lighting
end

local function setupLighting()
	if LIGHTING_MODE == "Night" then
		setupNightLighting()
	else
		setupDayLighting()
	end
end

---------------------------------------------------------------------------------------------------- map limit
-- Invisible walls: a circle just outside the ring road (r 186 round the plaza centre (0, -5)), a corridor down the
-- boulevard (x +-23) and a circle round the mic-statue hub (r 40 round (0, 285)). Camera passes through (CanQuery off).
local function buildBoundary(world: Folder)
	local bf = folder("MapLimit", world)
	local H, T = 80, 2
	local function wall(a: Vector3, b: Vector3)
		local mid = (a + b) / 2
		local len = (b - a).Magnitude + 1
		local w = part({
			Name = "Limit",
			Size = Vector3.new(T, H, len),
			CFrame = CFrame.lookAt(Vector3.new(mid.X, H / 2 - 2, mid.Z), Vector3.new(b.X, H / 2 - 2, b.Z)),
			Color = Color3.new(1, 1, 1),
			Transparency = 1,
			Parent = bf,
		})
		w.CanQuery = false
		w.CanTouch = false
		w.CastShadow = false
	end
	local HW = 23
	local function arc(cx: number, cz: number, r: number, skipSouth: boolean)
		local gap = math.asin(HW / r)
		local a0, a1
		if skipSouth then -- leave the +Z side open where the corridor joins (angle measured from +Z)
			a0, a1 = gap, 2 * math.pi - gap
		else -- hub: leave the -Z side open
			a0, a1 = math.pi + gap, 3 * math.pi - gap
		end
		local n = math.ceil((a1 - a0) / math.rad(5))
		local prev = nil
		for i = 0, n do
			local a = a0 + (a1 - a0) * i / n
			local p = Vector3.new(cx + math.sin(a) * r, 0, cz + math.cos(a) * r)
			if prev then
				wall(prev, p)
			end
			prev = p
		end
	end
	local R, HUB_R = 186, 40
	arc(0, -5, R, true)
	arc(0, 285, HUB_R, false)
	local z0 = -5 + math.sqrt(R * R - HW * HW)
	local z1 = 285 - math.sqrt(HUB_R * HUB_R - HW * HW)
	for _, sx in ipairs({ -1, 1 }) do
		wall(Vector3.new(sx * HW, 0, z0), Vector3.new(sx * HW, 0, z1))
	end
end

---------------------------------------------------------------------------------------------------- afterglow city
-- The imported Afterglow District city around the gameplay plaza, plus signage on its blank screens and street lights.
local function buildAfterglow(world: Folder)
	local Setup, kit = afterglow()
	if not (Setup and kit) then
		return
	end
	local city = Setup.Build(kit, world)
	-- warm spot lights under the street lamps, cyan glow on the spawn pad (all shadowless, cheap)
	for _, p in ipairs(city:GetDescendants()) do
		if p:IsA("BasePart") then
			if string.find(p.Name, "_Glow_lamp", 1, true) and not p:FindFirstChild("AfterglowLight") then
				local l = Instance.new("SpotLight")
				l.Name = "AfterglowLight"
				l.Face = Enum.NormalId.Bottom
				l.Color = Color3.fromRGB(255, 190, 120)
				l.Brightness = 2
				l.Range = 26
				l.Angle = 110
				l.Shadows = false
				l.Parent = p
			elseif string.find(p.Name, "SpawnPad_Glow_cyan", 1, true) and not p:FindFirstChild("AfterglowLight") then
				local l = Instance.new("PointLight")
				l.Name = "AfterglowLight"
				l.Color = Color3.fromRGB(90, 200, 200)
				l.Brightness = 1
				l.Range = 30
				l.Shadows = false
				l.Parent = p
			end
		end
	end
	-- game title on the Broadcast Spire's giant screen (spire at (0, -235), screen faces the spawn, +Z)
	local spireBoard = part({
		Name = "SpireTitleBoard",
		Size = Vector3.new(40, 54, 0.2),
		CFrame = CFrame.lookAt(Vector3.new(0, 58, -209.4), Vector3.new(0, 58, 0)),
		Color = Color3.new(),
		Transparency = 1,
		CanCollide = false,
		Parent = world,
	})
	spireBoard.CastShadow = false
	surfaceText(spireBoard, Enum.NormalId.Front, GameConfig.GAME_TITLE, Color3.fromRGB(235, 200, 120), nil, 6)
end

---------------------------------------------------------------------------------------------------- skyline
local BUILDING_COLORS = {
	Color3.fromRGB(120, 190, 255),
	Color3.fromRGB(235, 240, 248),
	Color3.fromRGB(80, 130, 220),
	Color3.fromRGB(180, 220, 255),
	Color3.fromRGB(210, 120, 90),
	Color3.fromRGB(160, 170, 190),
}
local NEON_COLORS = {
	Color3.fromRGB(255, 70, 200),
	Color3.fromRGB(60, 230, 255),
	Color3.fromRGB(255, 210, 50),
	Color3.fromRGB(120, 255, 120),
	Color3.fromRGB(170, 90, 255),
}
local BILLBOARD_TEXTS = {
	"LIKE & SUBSCRIBE",
	"CLIP THAT!",
	"GO LIVE TODAY",
	"TRENDING NOW",
	"NEW VIDEO 🔔",
	"1M SUBS CLUB",
	"SUBATHON DAY 30",
	"HYDRATE.",
}

local function buildSkyline(world: Folder)
	local sky = folder("Skyline", world)
	local rng = Random.new(2026)
	local idx = 0
	local function tower(pos: Vector3, w: number, d: number, h: number)
		idx += 1
		local col = BUILDING_COLORS[rng:NextInteger(1, #BUILDING_COLORS)]
		local base = part({
			Name = "Tower",
			Size = Vector3.new(w, h, d),
			CFrame = CFrame.new(pos + Vector3.new(0, h / 2 - 30, 0)),
			Color = col,
			Material = if rng:NextNumber() < 0.6 then Enum.Material.Glass else Enum.Material.Concrete,
			Reflectance = 0.08,
			Parent = sky,
		})
		base.CastShadow = false
		-- Window bands
		local bands = math.floor(h / 14)
		local neon = NEON_COLORS[rng:NextInteger(1, #NEON_COLORS)]
		for b = 1, bands do
			local y = -30 + b * 14
			local band = part({
				Name = "Band",
				Size = Vector3.new(w + 0.4, 1.2, d + 0.4),
				CFrame = CFrame.new(pos.X, y, pos.Z),
				Color = if b % 3 == 0 then neon else col:Lerp(Color3.new(1, 1, 1), 0.45),
				Material = if b % 3 == 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic,
				Parent = sky,
				CanCollide = false,
			})
			band.CastShadow = false
		end
		-- Roof cap + antenna
		part({
			Name = "Cap",
			Size = Vector3.new(w * 0.7, 3, d * 0.7),
			CFrame = CFrame.new(pos.X, h - 30 + 1.5, pos.Z),
			Color = col:Lerp(Color3.new(0, 0, 0), 0.25),
			Parent = sky,
		}).CastShadow =
			false
		if rng:NextNumber() < 0.5 then
			part({
				Name = "Antenna",
				Size = Vector3.new(0.6, 14, 0.6),
				CFrame = CFrame.new(pos.X, h - 30 + 10, pos.Z),
				Color = Color3.fromRGB(220, 60, 60),
				Material = Enum.Material.Neon,
				Parent = sky,
				CanCollide = false,
			}).CastShadow =
				false
		end
		-- Every third tower gets a facing billboard
		if idx % 3 == 0 then
			-- Mount flat on the tower face that points most toward the plaza (towers are axis-aligned boxes), sized
			-- to that face, so a board never sticks out of its tower into a neighbour.
			local toCentre = Vector3.new(-pos.X, 0, -pos.Z)
			local facing, faceHalf, faceLen
			if math.abs(toCentre.X) > math.abs(toCentre.Z) then
				facing, faceHalf, faceLen = Vector3.new(math.sign(toCentre.X), 0, 0), w / 2, d
			else
				facing, faceHalf, faceLen = Vector3.new(0, 0, math.sign(toCentre.Z)), d / 2, w
			end
			local bbW = math.min(26, faceLen - 3)
			local bbPos = Vector3.new(pos.X, math.min(h - 30, 40) - 4, pos.Z) + facing * (faceHalf + 0.55) -- clear of the window bands (+0.2)
			local board = part({
				Name = "Billboard",
				Size = Vector3.new(bbW, bbW * 12 / 26, 0.6),
				CFrame = CFrame.lookAt(bbPos, bbPos + facing),
				Color = Color3.fromRGB(20, 20, 30),
				Parent = sky,
				CanCollide = false,
			})
			local lbl = surfaceText(
				board,
				Enum.NormalId.Front,
				BILLBOARD_TEXTS[(idx // 3 - 1) % #BILLBOARD_TEXTS + 1],
				neon,
				Color3.fromRGB(24, 20, 50),
				20
			)
			lbl:SetAttribute("Scroll", true)
			CollectionService:AddTag(board, "IB_Billboard")
		end
	end

	local placed: { { X: number, Z: number, R: number } } = {}
	-- Ring of towers around the rooftop (outside the parapet), taller towards the back.
	for i = 0, 31 do
		local a = (i / 32) * math.pi * 2
		local r = rng:NextNumber(215, 270)
		local x = math.sin(a) * r
		local z = math.cos(a) * r - 10
		local back = math.clamp((-z + 190) / 380, 0, 1)
		local h = rng:NextNumber(45, 95) + back * 70
		local w, d = rng:NextNumber(24, 40), rng:NextNumber(24, 40)
		local radius = math.max(w, d) * 0.72
		local clear = true
		for _, q in ipairs(placed) do
			if (Vector2.new(q.X, q.Z) - Vector2.new(x, z)).Magnitude < q.R + radius + 2 then
				clear = false
				break
			end
		end
		if clear then -- intersecting towers made their window bands z-fight
			table.insert(placed, { X = x, Z = z, R = radius })
			tower(Vector3.new(x, 0, z), w, d, h)
		end
	end
	-- Street level far below
	part({
		Name = "City Ground",
		Size = Vector3.new(800, 2, 800),
		CFrame = CFrame.new(0, -31, 0),
		Color = Color3.fromRGB(70, 80, 95),
		Material = Enum.Material.Asphalt,
		Parent = sky,
	}).CastShadow =
		false
end

---------------------------------------------------------------------------------------------------- rooftop base
local function buildRooftop(world: Folder)
	local roof = folder("Rooftop", world)
	-- Main slab (the building we stand on)
	part({
		Name = "Building",
		Size = Vector3.new(170, 30, 210),
		CFrame = CFrame.new(0, ROOF_Y - 15, -5),
		Color = Color3.fromRGB(150, 85, 70),
		Material = Enum.Material.Brick,
		Parent = roof,
	})
	part({
		Name = "Floor",
		Size = Vector3.new(166, 0.4, 206),
		CFrame = CFrame.new(0, ROOF_Y + 0.2, -5),
		Color = Color3.fromRGB(122, 132, 150),
		Material = Enum.Material.Concrete,
		Parent = roof,
	})
	-- Tile grid lines for that rooftop look
	for i = -7, 7 do
		part({
			Name = "Seam",
			Size = Vector3.new(0.25, 0.05, 206),
			CFrame = CFrame.new(i * 11, ROOF_Y + 0.42, -5),
			Color = Color3.fromRGB(105, 113, 130),
			Parent = roof,
			CanCollide = false,
		}).CastShadow =
			false
	end
	for j = -9, 9 do
		part({
			Name = "Seam",
			Size = Vector3.new(166, 0.05, 0.25),
			CFrame = CFrame.new(0, ROOF_Y + 0.42, -5 + j * 11),
			Color = Color3.fromRGB(105, 113, 130),
			Parent = roof,
			CanCollide = false,
		}).CastShadow =
			false
	end
	-- Brick parapet + white rail
	local function wall(cf: CFrame, len: number)
		part({
			Name = "Parapet",
			Size = Vector3.new(len, 3.4, 2),
			CFrame = cf * CFrame.new(0, 1.7, 0),
			Color = Color3.fromRGB(176, 92, 72),
			Material = Enum.Material.Brick,
			Parent = roof,
		})
		part({
			Name = "Cap",
			Size = Vector3.new(len, 0.5, 2.4),
			CFrame = cf * CFrame.new(0, 3.65, 0),
			Color = Color3.fromRGB(235, 230, 225),
			Parent = roof,
		})
		-- invisible tall barrier so nobody walks off the roof
		part({
			Name = "Barrier",
			Size = Vector3.new(len, 40, 2),
			CFrame = cf * CFrame.new(0, 20, 0),
			Color = Color3.new(1, 1, 1),
			Transparency = 1,
			Parent = roof,
		})
	end
	wall(CFrame.new(0, ROOF_Y, 98), 170)
	wall(CFrame.new(0, ROOF_Y, -108), 170)
	wall(CFrame.new(84, ROOF_Y, -5) * CFrame.Angles(0, math.rad(90), 0), 210)
	wall(CFrame.new(-84, ROOF_Y, -5) * CFrame.Angles(0, math.rad(90), 0), 210)

	-- Brick walkway (spawn → towers)
	part({
		Name = "Walkway",
		Size = Vector3.new(18, 0.3, 150),
		CFrame = CFrame.new(0, ROOF_Y + 0.55, 10),
		Color = Color3.fromRGB(176, 104, 72),
		Material = Enum.Material.Brick,
		Parent = roof,
	})
	for _, side in ipairs({ -1, 1 }) do
		part({
			Name = "WalkwayEdge",
			Size = Vector3.new(0.8, 0.35, 150),
			CFrame = CFrame.new(9.4 * side, ROOF_Y + 0.58, 10),
			Color = Color3.fromRGB(240, 235, 225),
			Parent = roof,
		})
		-- Floor lights along the walkway
		for z = -55, 80, 15 do
			local light = part({
				Name = "FloorLight",
				Size = Vector3.new(1.2, 0.3, 1.2),
				CFrame = CFrame.new(10.6 * side, ROOF_Y + 0.6, z),
				Color = Color3.fromRGB(200, 240, 255),
				Material = Enum.Material.Neon,
				Parent = roof,
				CanCollide = false,
			})
			local pl = Instance.new("PointLight")
			pl.Range = 10
			pl.Brightness = 1.2
			pl.Color = Color3.fromRGB(190, 230, 255)
			pl.Parent = light
		end
	end
end

---------------------------------------------------------------------------------------------------- spawn
local function buildSpawn(world: Folder)
	local sp = folder("Spawn", world)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 0.4, 12)
	spawn.CFrame = CFrame.new(0, 2.9, 80) -- on top of the Afterglow hex spawn pad (top 2.7); faces -Z down the walkway
	spawn.Transparency = 1
	spawn.CanCollide = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = sp
	if true then
		return -- the Afterglow SpawnPad (hex deck with glow bands) replaces the old yellow ring + lights below
	end
	-- Yellow spawn ring (reference: the big ring around spawn)
	local ring = part({
		Name = "SpawnRing",
		Size = Vector3.new(0.4, 34, 34),
		CFrame = CFrame.new(0, ROOF_Y + 0.54, 80) * CFrame.Angles(0, 0, math.rad(90)), -- top 0.74, above the walkway (0.70)
		Color = Color3.fromRGB(255, 225, 40),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		Parent = sp,
		CanCollide = false,
	})
	ring.CastShadow = false
	part({
		Name = "SpawnPad",
		Size = Vector3.new(0.45, 31, 31),
		CFrame = CFrame.new(0, ROOF_Y + 0.56, 80) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(90, 110, 130),
		Material = Enum.Material.Concrete,
		Shape = Enum.PartType.Cylinder,
		Parent = sp,
		CanCollide = false,
	}).CastShadow =
		false
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local light = part({
			Name = "RingLight",
			Size = Vector3.new(1, 1, 1),
			CFrame = CFrame.new(math.sin(a) * 15.5, ROOF_Y + 1, 80 + math.cos(a) * 15.5),
			Color = Color3.fromRGB(220, 245, 255),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			Parent = sp,
			CanCollide = false,
		})
		local pl = Instance.new("PointLight")
		pl.Range = 8
		pl.Color = Color3.fromRGB(200, 235, 255)
		pl.Parent = light
	end
end

---------------------------------------------------------------------------------------------------- tables
local OUTLINE_COLORS = {
	Color3.fromRGB(255, 225, 40),
	Color3.fromRGB(60, 220, 255),
	Color3.fromRGB(255, 80, 200),
	Color3.fromRGB(255, 70, 70),
}

local MODE_LABEL = { StatShowdown = "SHOWDOWN", ArenaAutoBattle = "ARENA MODE", CategoryClash = "CLASH MODE" }

-- Gaming chair: 5-star wheel base, gas lift, bolstered seat, tilted backrest with wings, headrest pillow,
-- armrests and accent piping. The Seat is the sit target; every other piece is parented to it so chair
-- cosmetics can restyle the whole chair. Attributes: IB_Accent = takes the accent colour, IB_NoStyle = never restyled.
local CHAIR_MAIN = Color3.fromRGB(38, 40, 50)
local CHAIR_METAL = Color3.fromRGB(70, 74, 86)
local function buildChair(model: Model, pos: Vector3, lookAt: Vector3, accent: Color3): Seat
	local cf = CFrame.lookAt(pos, Vector3.new(lookAt.X, pos.Y, lookAt.Z)) -- -Z faces the desk
	local seat = Instance.new("Seat")
	seat.Name = "Chair"
	seat.Anchored = true
	seat.Size = Vector3.new(2.7, 0.55, 2.6)
	seat.CFrame = cf * CFrame.new(0, 2.15, 0)
	seat.Color = CHAIR_MAIN
	seat.Material = Enum.Material.SmoothPlastic
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.BottomSurface = Enum.SurfaceType.Smooth
	seat.Parent = model

	local function piece(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		mat: Enum.Material?,
		shape: Enum.PartType?,
		attr: string?
	): Part
		local p = part({
			Name = name,
			Size = size,
			CFrame = cf * offset,
			Color = color,
			Material = mat or Enum.Material.SmoothPlastic,
			Shape = shape,
			Parent = seat,
			CanCollide = false,
		})
		p.CastShadow = size.Magnitude > 1.5
		if attr then
			p:SetAttribute(attr, true)
		end
		return p
	end

	-- Base: five spokes + casters, gas lift
	for i = 0, 4 do
		local a = math.rad(i * 72)
		local spoke = CFrame.Angles(0, a, 0) * CFrame.new(0, 0.62, -0.75)
		piece("BaseSpoke", Vector3.new(0.32, 0.22, 1.5), spoke, CHAIR_METAL, Enum.Material.Metal, nil, "IB_NoStyle")
		piece(
			"Caster",
			Vector3.new(0.38, 0.38, 0.38),
			CFrame.Angles(0, a, 0) * CFrame.new(0, 0.6, -1.45),
			Color3.fromRGB(20, 20, 24),
			nil,
			Enum.PartType.Ball,
			"IB_NoStyle"
		)
	end
	piece(
		"Hub",
		Vector3.new(0.35, 0.7, 0.7),
		CFrame.new(0, 0.72, 0) * CFrame.Angles(0, 0, math.rad(90)),
		CHAIR_METAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder,
		"IB_NoStyle"
	)
	piece(
		"GasLift",
		Vector3.new(1.2, 0.32, 0.32),
		CFrame.new(0, 1.35, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(150, 155, 165),
		Enum.Material.Metal,
		Enum.PartType.Cylinder,
		"IB_NoStyle"
	)
	piece(
		"SeatPan",
		Vector3.new(2.3, 0.25, 2.2),
		CFrame.new(0, 1.85, 0),
		Color3.fromRGB(28, 28, 34),
		nil,
		nil,
		"IB_NoStyle"
	)

	-- Seat bolsters (accent)
	for _, sx in ipairs({ -1, 1 }) do
		piece(
			"SeatBolster",
			Vector3.new(0.42, 0.42, 2.5),
			CFrame.new(1.2 * sx, 2.42, 0.02),
			accent,
			Enum.Material.SmoothPlastic,
			nil,
			"IB_Accent"
		)
	end
	piece("SeatFront", Vector3.new(2.7, 0.4, 0.4), CFrame.new(0, 2.38, -1.2), CHAIR_MAIN, Enum.Material.SmoothPlastic)

	-- Backrest, tilted back, with wings + accent piping + headrest pillow
	local back = CFrame.new(0, 4.25, 1.38) * CFrame.Angles(math.rad(-9), 0, 0)
	piece("Back", Vector3.new(2.5, 3.8, 0.5), back, CHAIR_MAIN, Enum.Material.SmoothPlastic)
	for _, sx in ipairs({ -1, 1 }) do
		piece(
			"BackWing",
			Vector3.new(0.42, 3.3, 0.7),
			back * CFrame.new(1.28 * sx, -0.1, -0.08),
			accent,
			Enum.Material.SmoothPlastic,
			nil,
			"IB_Accent"
		)
	end
	local stripe =
		piece("BackStripe", Vector3.new(0.4, 2.6, 0.1), back * CFrame.new(0, -0.2, -0.27), accent, Enum.Material.Neon)
	stripe.CastShadow = false
	piece(
		"Headrest",
		Vector3.new(1.3, 0.55, 0.4),
		back * CFrame.new(0, 1.45, -0.42),
		Color3.fromRGB(240, 240, 245),
		Enum.Material.SmoothPlastic,
		nil,
		"IB_Accent"
	)
	piece(
		"Lumbar",
		Vector3.new(1.4, 0.5, 0.35),
		back * CFrame.new(0, -1.15, -0.4),
		Color3.fromRGB(240, 240, 245),
		Enum.Material.SmoothPlastic,
		nil,
		"IB_Accent"
	)

	-- Armrests
	for _, sx in ipairs({ -1, 1 }) do
		piece(
			"ArmPost",
			Vector3.new(0.22, 0.95, 0.22),
			CFrame.new(1.55 * sx, 2.75, 0.25),
			CHAIR_METAL,
			Enum.Material.Metal,
			nil,
			"IB_NoStyle"
		)
		piece(
			"ArmPad",
			Vector3.new(0.38, 0.18, 1.5),
			CFrame.new(1.55 * sx, 3.28, 0.05),
			Color3.fromRGB(26, 26, 32),
			nil,
			nil,
			"IB_NoStyle"
		)
	end
	return seat
end

-- Streamer desk: dark top with RGB edge lighting, panel legs, and an RGB keyboard + mouse + mic for each seat.
local function buildDesk(
	model: Model,
	center: Vector3,
	topSize: Vector3,
	seatOffsets: { Vector3 },
	accent: Color3
): BasePart
	local top = part({
		Name = "TableTop",
		Size = topSize,
		CFrame = CFrame.new(center + Vector3.new(0, 3.1, 0)),
		Color = Color3.fromRGB(34, 36, 46),
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})
	-- RGB edge strip, slightly larger and lower than the top so no faces are coplanar
	part({
		Name = "EdgeGlow",
		Size = Vector3.new(topSize.X + 0.3, 0.18, topSize.Z + 0.3),
		CFrame = CFrame.new(center + Vector3.new(0, 2.78, 0)),
		Color = accent,
		Material = Enum.Material.Neon,
		Parent = model,
		CanCollide = false,
	}).CastShadow =
		false
	-- Legs: slab panels on 1v1 desks, corner posts on square desks
	if topSize.X > topSize.Z + 2 then
		for _, sx in ipairs({ -1, 1 }) do
			part({
				Name = "LegPanel",
				Size = Vector3.new(0.5, 2.75, topSize.Z - 1.2),
				CFrame = CFrame.new(center + Vector3.new(sx * (topSize.X / 2 - 1), 1.38, 0)),
				Color = Color3.fromRGB(24, 26, 34),
				Material = Enum.Material.Metal,
				Parent = model,
			})
		end
	else
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				part({
					Name = "LegPost",
					Size = Vector3.new(0.6, 2.75, 0.6),
					CFrame = CFrame.new(
						center + Vector3.new(sx * (topSize.X / 2 - 0.9), 1.38, sz * (topSize.Z / 2 - 0.9))
					),
					Color = Color3.fromRGB(24, 26, 34),
					Material = Enum.Material.Metal,
					Parent = model,
				})
			end
		end
	end
	-- Centre divider + glowing puck
	local topY = 3.1 + topSize.Y / 2
	part({
		Name = "Divider",
		Size = if topSize.X > topSize.Z + 2
			then Vector3.new(topSize.X - 1.5, 0.08, 0.25)
			else Vector3.new(0.25, 0.08, topSize.Z - 1.5),
		CFrame = CFrame.new(center + Vector3.new(0, topY + 0.04, 0)),
		Color = Color3.fromRGB(255, 215, 50),
		Material = Enum.Material.Neon,
		Parent = model,
		CanCollide = false,
	}).CastShadow =
		false
	local puck = part({
		Name = "Puck",
		Size = Vector3.new(0.3, 1.0, 1.0),
		CFrame = CFrame.new(center + Vector3.new(0, topY + 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = accent,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
		CanCollide = false,
	})
	puck.CastShadow = false
	-- Per-seat gear: keyboard (RGB strip), mouse, mic on a stand
	for _, o in ipairs(seatOffsets) do
		local dir = Vector3.new(o.X, 0, o.Z).Unit
		local square = topSize.X <= topSize.Z + 2
		local gearDist = if square then 2.8 else 1.6
		local base =
			CFrame.lookAt(center + Vector3.new(0, topY, 0) + dir * gearDist, center + Vector3.new(0, topY, 0) + dir * 9)
		local kb = part({
			Name = "Keyboard",
			Size = Vector3.new(2.4, 0.16, 0.8),
			CFrame = base * CFrame.new(0, 0.08, 0),
			Color = Color3.fromRGB(20, 20, 26),
			Parent = model,
			CanCollide = false,
		})
		kb.CastShadow = false
		part({
			Name = "KeyGlow",
			Size = Vector3.new(2.2, 0.06, 0.6),
			CFrame = base * CFrame.new(0, 0.19, 0),
			Color = accent,
			Material = Enum.Material.Neon,
			Parent = model,
			CanCollide = false,
		}).CastShadow =
			false
		part({
			Name = "Mouse",
			Size = Vector3.new(0.35, 0.18, 0.55),
			CFrame = base * CFrame.new(1.65, 0.09, 0.05),
			Color = Color3.fromRGB(20, 20, 26),
			Parent = model,
			CanCollide = false,
		}).CastShadow =
			false
		part({
			Name = "MicStand",
			Size = Vector3.new(0.12, 1.2, 0.12),
			CFrame = base * CFrame.new(-1.75, 0.6, -0.1),
			Color = Color3.fromRGB(60, 64, 76),
			Material = Enum.Material.Metal,
			Parent = model,
			CanCollide = false,
		}).CastShadow =
			false
		part({
			Name = "Mic",
			Size = Vector3.new(0.42, 0.42, 0.42),
			CFrame = base * CFrame.new(-1.75, 1.3, -0.1),
			Color = Color3.fromRGB(30, 30, 36),
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Ball,
			Parent = model,
			CanCollide = false,
		}).CastShadow =
			false

		-- Streaming monitor facing the seat: stand, bezel, glowing screen with a LIVE overlay, webcam on top
		local monZ = if square then 1.0 else 0.85
		local dark = Color3.fromRGB(22, 22, 28)
		part({
			Name = "MonitorFoot",
			Size = Vector3.new(0.9, 0.06, 0.5),
			CFrame = base * CFrame.new(0, 0.03, monZ),
			Color = dark,
			Material = Enum.Material.Metal,
			Parent = model,
			CanCollide = false,
		}).CastShadow =
			false
		part({
			Name = "MonitorNeck",
			Size = Vector3.new(0.16, 0.85, 0.12),
			CFrame = base * CFrame.new(0, 0.45, monZ + 0.08),
			Color = dark,
			Material = Enum.Material.Metal,
			Parent = model,
			CanCollide = false,
		}).CastShadow =
			false
		local bezel = part({
			Name = "Monitor",
			Size = Vector3.new(2.5, 1.5, 0.14),
			CFrame = base * CFrame.new(0, 1.55, monZ) * CFrame.Angles(math.rad(-6), 0, 0),
			Color = dark,
			Parent = model,
			CanCollide = false,
		})
		local screen = part({
			Name = "Screen",
			Size = Vector3.new(2.32, 1.32, 0.04),
			CFrame = bezel.CFrame * CFrame.new(0, 0, -0.08),
			Color = Color3.fromRGB(30, 30, 50),
			Material = Enum.Material.Neon,
			Parent = model,
			CanCollide = false,
		})
		screen.CastShadow = false
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.CanvasSize = Vector2.new(320, 180)
		sg.LightInfluence = 0
		sg.Brightness = 1.4
		sg.Parent = screen
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.new(1, 1, 1)
		bg.Parent = sg
		local bgg = Instance.new("UIGradient")
		bgg.Rotation = 35
		bgg.Color = ColorSequence.new(accent:Lerp(Color3.new(0, 0, 0), 0.35), Color3.fromRGB(20, 18, 40))
		bgg.Parent = bg
		local live = Instance.new("TextLabel")
		live.BackgroundColor3 = Color3.fromRGB(230, 30, 50)
		live.Position = UDim2.fromOffset(10, 10)
		live.Size = UDim2.fromOffset(70, 26)
		live.Font = Enum.Font.FredokaOne
		live.Text = "● LIVE"
		live.TextColor3 = Color3.new(1, 1, 1)
		live.TextScaled = true
		live.Parent = sg
		Instance.new("UICorner").Parent = live
		local viewers = Instance.new("TextLabel")
		viewers.BackgroundTransparency = 1
		viewers.Position = UDim2.fromOffset(88, 10)
		viewers.Size = UDim2.fromOffset(120, 26)
		viewers.Font = Enum.Font.FredokaOne
		viewers.Text = "👁 " .. tostring(math.random(2, 98)) .. "." .. tostring(math.random(0, 9)) .. "K"
		viewers.TextColor3 = Color3.new(1, 1, 1)
		viewers.TextScaled = true
		viewers.TextXAlignment = Enum.TextXAlignment.Left
		viewers.Parent = sg
		for i = 1, 3 do
			local chat = Instance.new("Frame")
			chat.BackgroundColor3 = Color3.new(1, 1, 1)
			chat.BackgroundTransparency = 0.82
			chat.Position = UDim2.fromOffset(210, 50 + (i - 1) * 40)
			chat.Size = UDim2.fromOffset(100, 30)
			chat.Parent = sg
			Instance.new("UICorner").Parent = chat
		end
		local cam = part({
			Name = "Webcam",
			Size = Vector3.new(0.4, 0.2, 0.2),
			CFrame = bezel.CFrame * CFrame.new(0, 0.85, 0),
			Color = dark,
			Parent = model,
			CanCollide = false,
		})
		cam.CastShadow = false
		part({
			Name = "WebcamLed",
			Size = Vector3.new(0.06, 0.06, 0.02),
			CFrame = cam.CFrame * CFrame.new(0.12, 0, -0.11),
			Color = Color3.fromRGB(255, 40, 40),
			Material = Enum.Material.Neon,
			Parent = model,
			CanCollide = false,
		}).CastShadow =
			false

		-- Ring light on a pole beside the seat (neon ring = a bright disc with a dark centre)
		local ringBase = base * CFrame.new(2.3, 0, -0.2)
		part({
			Name = "RingPole",
			Size = Vector3.new(0.1, 2.2, 0.1),
			CFrame = ringBase * CFrame.new(0, 1.1, 0),
			Color = dark,
			Material = Enum.Material.Metal,
			Parent = model,
			CanCollide = false,
		}).CastShadow =
			false
		local ringCf = ringBase * CFrame.new(0, 2.6, 0) * CFrame.Angles(0, math.rad(90), 0)
		part({
			Name = "RingLight",
			Size = Vector3.new(0.1, 1.3, 1.3),
			CFrame = ringCf,
			Color = Color3.fromRGB(255, 250, 235),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
			CanCollide = false,
		}).CastShadow =
			false
		part({
			Name = "RingCentre",
			Size = Vector3.new(0.14, 0.85, 0.85),
			CFrame = ringCf,
			Color = dark,
			Shape = Enum.PartType.Cylinder,
			Parent = model,
			CanCollide = false,
		}).CastShadow =
			false
	end
	return top
end

-- Afterglow desk: the kit's DuelTable (1v1, long axis turned to Z) / TrioTable (1v1v1) / SquadTable (4P) mesh, plus an
-- invisible TableTop part that carries the join prompt + status billboard exactly like the old desk did.
-- Falls back to the old part-built desk when the kit is missing.
local function afterglowDesk(model: Model, center: Vector3, topSize: Vector3, maxSeats: number, index: number): BasePart
	local Setup, kit = afterglow()
	if not (Setup and kit) then
		local offs = { Vector3.new(0, 0, -5.2), Vector3.new(0, 0, 5.2) }
		return buildDesk(model, center, topSize, offs, Color3.fromRGB(63, 184, 184))
	end
	local variant = index % 3
	local prop, yaw
	if maxSeats >= 4 then
		prop, yaw = if variant == 1 then "SquadTable0" else "SquadTable" .. tostring(variant), 0
	elseif maxSeats == 3 then
		prop, yaw = "TrioTable" .. tostring(variant), 180
	else
		prop, yaw = "DuelTable" .. tostring(variant), 90
	end
	local floorY = center.Y + 0.45 -- desk feet on the mat
	Setup.Place(kit, prop, CFrame.new(center.X, floorY, center.Z) * CFrame.Angles(0, math.rad(yaw), 0), model)
	local top = part({
		Name = "TableTop",
		Size = topSize,
		CFrame = CFrame.new(center + Vector3.new(0, 3.1, 0)),
		Color = Color3.fromRGB(34, 36, 46),
		Transparency = 1,
		CanCollide = false,
		Parent = model,
	})
	top.CastShadow = false
	return top
end

local tableBillboards: { [string]: { Mode: TextLabel, Count: TextLabel, Status: TextLabel, Frame: Frame } } = {}

local function buildTable(
	parent: Folder,
	tableId: string,
	center: Vector3,
	maxSeats: number,
	mode: string,
	area: string,
	outline: Color3
)
	local model = Instance.new("Model")
	model.Name = tableId
	model.Parent = parent
	model:SetAttribute("TableId", tableId)

	local is4 = maxSeats >= 4
	local isSquare = maxSeats >= 3 -- 1v1v1 and 4-player tables use the round (6 / 8-sided) Afterglow desks
	local topSize = if isSquare then Vector3.new(11, 0.7, 11) else Vector3.new(6, 0.7, 11)
	outline = mute(outline)
	-- Neon floor outline (reference look) + dark mat
	local matSize = Vector3.new(topSize.X + 10, 0.1, topSize.Z + 10)
	part({
		Name = "Mat",
		Size = Vector3.new(matSize.X, 0.06, matSize.Z),
		CFrame = CFrame.new(center + Vector3.new(0, 0.45, 0)),
		Color = Color3.fromRGB(40, 44, 70),
		Parent = model,
		CanCollide = false,
	}).CastShadow =
		false
	local t = 0.5
	for _, e in ipairs({
		{ Vector3.new(matSize.X + t, 0.12, t), Vector3.new(0, 0, matSize.Z / 2) },
		{ Vector3.new(matSize.X + t, 0.12, t), Vector3.new(0, 0, -matSize.Z / 2) },
		{ Vector3.new(t, 0.12, matSize.Z), Vector3.new(matSize.X / 2, 0, 0) },
		{ Vector3.new(t, 0.12, matSize.Z), Vector3.new(-matSize.X / 2, 0, 0) },
		}) do
		part({
			Name = "Outline",
			Size = e[1],
			CFrame = CFrame.new(center + Vector3.new(0, 0.5, 0) + e[2]),
			Color = outline,
			Material = Enum.Material.Neon,
			Parent = model,
			CanCollide = false,
		}).CastShadow =
			false
	end

	local chairs = {}
	-- seat spots match the Afterglow desks: 1v1 = both ends of the long desk (along Z), 1v1v1 = 120° apart, 4P = cross
	local offsets = if is4
		then { Vector3.new(-7.4, 0, 0), Vector3.new(7.4, 0, 0), Vector3.new(0, 0, -7.4), Vector3.new(0, 0, 7.4) }
		elseif maxSeats == 3 then { Vector3.new(0, 0, 6.8), Vector3.new(-5.9, 0, -3.4), Vector3.new(5.9, 0, -3.4) }
		else { Vector3.new(0, 0, -7.4), Vector3.new(0, 0, 7.4) }
	local top = afterglowDesk(model, center, topSize, maxSeats, #parent:GetChildren())
	for _, o in ipairs(offsets) do
		local seat = buildChair(model, center + o, center, outline)
		table.insert(chairs, seat)
		local lastOccupant: Player? = nil
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			local hum = seat.Occupant
			local plr = if hum then Players:GetPlayerFromCharacter(hum.Parent) else nil
			if plr then
				lastOccupant = plr
				if not DraftAndTableService.IsSeated(plr) then
					if
						DraftAndTableService.RecentlyStood(plr)
						or not DraftAndTableService.SeatPlayer(plr, tableId, false)
					then
						task.defer(function()
							if hum and hum.SeatPart == seat then
								local weld = seat:FindFirstChild("SeatWeld")
								if weld then
									weld:Destroy()
								end
								hum.Sit = false
							end
						end)
					end
				end
			elseif lastOccupant then
				local left = lastOccupant
				lastOccupant = nil
				DraftAndTableService.ChairVacated(left)
			end
		end)
	end

	prompt(
		top,
		if is4 then "Join 4-Player" elseif maxSeats == 3 then "Join 1v1v1" else "Sit & Battle",
		MODE_LABEL[mode] or "Battle",
		function(player)
			DraftAndTableService.SeatPlayer(player, tableId, false)
		end
	)

	-- Status billboard: mode / seats / status (reference: "Default Mode · 1/2 · PLAYING")
	local bb = billboard(top, UDim2.fromScale(6, 3.2), Vector3.new(0, 6.6, 0), 90) -- stud-sized: shrinks with distance
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(24, 20, 50)
	frame.BackgroundTransparency = 0.15
	frame.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame
	local fs = Instance.new("UIStroke")
	fs.Color = outline
	fs.Thickness = 3
	fs.Parent = frame
	local modeLbl = bbLabel(
		frame,
		MODE_LABEL[mode] or "BATTLE",
		Color3.fromRGB(255, 230, 120),
		UDim2.new(1, -10, 0.28, 0),
		UDim2.new(0, 5, 0.04, 0),
		2
	)
	local countLbl =
		bbLabel(frame, "0/" .. maxSeats, Color3.new(1, 1, 1), UDim2.new(1, -10, 0.38, 0), UDim2.new(0, 5, 0.31, 0), 3)
	local statusLbl =
		bbLabel(frame, "OPEN", Color3.fromRGB(120, 255, 140), UDim2.new(1, -10, 0.26, 0), UDim2.new(0, 5, 0.7, 0), 2)
	tableBillboards[tableId] = { Mode = modeLbl, Count = countLbl, Status = statusLbl, Frame = frame }
	if area == "Rooftop" then
		modeLbl.Text = "PRO · 4 PLAYERS"
	elseif maxSeats == 3 then
		modeLbl.Text = "1v1v1 SHOWDOWN"
	end

	DraftAndTableService.CreateTable(tableId, maxSeats, mode, area)
	DraftAndTableService.RegisterChairs(tableId, chairs)
end

local function refreshTableBillboard(tableId: string)
	local ui = tableBillboards[tableId]
	local st = DraftAndTableService.GetTableStatus(tableId)
	if not ui or not st then
		return
	end
	ui.Count.Text = string.format("%d/%d", st.Seated, st.MaxSeats)
	if st.Phase == "Idle" then
		ui.Status.Text = "OPEN · FREE"
		ui.Status.TextColor3 = Color3.fromRGB(120, 255, 140)
	elseif st.Phase == "Queueing" then
		ui.Status.Text = string.format("STARTING %ds", math.max(0, st.TimeRemaining))
		ui.Status.TextColor3 = Color3.fromRGB(255, 220, 80)
	else
		ui.Status.Text = "PLAYING"
		ui.Status.TextColor3 = Color3.fromRGB(255, 120, 120)
	end
end

local function buildTables(world: Folder)
	local tf = folder("BattleTables", world)
	local n1, n3 = 0, 0
	local function oneVsOne(x: number, z: number, color: Color3)
		n1 += 1
		buildTable(tf, "Table_1v1_" .. tostring(n1), Vector3.new(x, ROOF_Y, z), 2, "StatShowdown", "Plaza", color)
	end
	local function threeWay(x: number, z: number, color: Color3)
		n3 += 1
		buildTable(tf, "Table_3P_" .. tostring(n3), Vector3.new(x, ROOF_Y, z), 3, "StatShowdown", "Plaza", color)
	end
	-- Rows run from the spawn (+Z) toward the leaderboards (-Z); two tables per side of the walkway.
	-- 1v1 Showdown x8
	for row, z in ipairs({ 48, 22 }) do
		for _, side in ipairs({ -1, 1 }) do
			for col, x in ipairs({ 26, 52 }) do
				oneVsOne(x * side, z, OUTLINE_COLORS[((n1 + row + col) % #OUTLINE_COLORS) + 1])
			end
		end
	end
	-- 1v1v1 Showdown x4 (square desks, three chairs)
	for _, side in ipairs({ -1, 1 }) do
		for _, x in ipairs({ 26, 52 }) do
			threeWay(x * side, -6, Color3.fromRGB(255, 200, 40))
		end
	end
	-- Arena tables (unlock at 5 wins) + 1v1 x2
	for i, side in ipairs({ -1, 1 }) do
		buildTable(
			tf,
			"Table_Arena_" .. tostring(i),
			Vector3.new(26 * side, ROOF_Y, -36),
			2,
			"ArenaAutoBattle",
			"Plaza",
			Color3.fromRGB(255, 90, 60)
		)
		oneVsOne(52 * side, -36, Color3.fromRGB(60, 220, 255))
	end
	-- Back row: 1v1v1 x2 + 1v1 x2
	for _, side in ipairs({ -1, 1 }) do
		threeWay(26 * side, -62, Color3.fromRGB(255, 200, 40))
		oneVsOne(52 * side, -62, OUTLINE_COLORS[(n1 % #OUTLINE_COLORS) + 1])
	end
end

---------------------------------------------------------------------------------------------------- leaderboards
local boardLabels: { [string]: { { Name: TextLabel, Value: TextLabel } } } = {}

local function buildLeaderboards(world: Folder)
	local lf = folder("Leaderboards", world)
	local specs = {
		-- Back corners, either side of the raised Pro Rooftop deck (x ±40, z -105..-75): never under or through it.
		-- Side by side in the back-left corner beside the raised Pro Rooftop deck; 13.2-stud pitch.
		{ Key = "TopCash", Title = "TOP CASH", Color = Color3.fromRGB(70, 210, 90), X = -73.8 },
		{ Key = "TopWins", Title = "TOP WINS", Color = Color3.fromRGB(255, 200, 40), X = -60.6 },
		{ Key = "TopStreaks", Title = "TOP STREAKS", Color = Color3.fromRGB(255, 130, 40), X = -47.4 },
	}
	for _, s in ipairs(specs) do
		local z = -90 -- behind the back row of tables (their mats end at z -73), clear of the wall at -108
		local base = part({
			Name = s.Key .. "_Base",
			Size = Vector3.new(12.4, 3, 6),
			CFrame = CFrame.new(s.X, ROOF_Y + 1.5, z),
			Color = Color3.fromRGB(40, 44, 70),
			Parent = lf,
		})
		local _ = base
		local frameColor = mute(s.Color)
		local pillarH = 30
		for _, side in ipairs({ -1, 1 }) do
			part({
				Name = "Pillar",
				Size = Vector3.new(1.4, pillarH, 1.4),
				CFrame = CFrame.new(s.X + side * 5.6, ROOF_Y + 3 + pillarH / 2, z),
				Color = frameColor,
				Material = Enum.Material.Neon,
				Parent = lf,
			})
		end
		local screen = part({
			Name = s.Key .. "_Screen",
			Size = Vector3.new(9.8, 24, 0.8),
			CFrame = CFrame.new(s.X, ROOF_Y + 3 + 13, z),
			Color = Color3.fromRGB(24, 20, 50),
			Parent = lf,
		})
		local header = part({
			Name = s.Key .. "_Header",
			Size = Vector3.new(12.8, 3.4, 1.2),
			CFrame = CFrame.new(s.X, ROOF_Y + 3 + pillarH - 1, z),
			Color = frameColor,
			Parent = lf,
		})
		local headerLbl = surfaceText(header, Enum.NormalId.Back, s.Title, Color3.new(1, 1, 1), frameColor, 30)
		-- keep the whole title inside the narrower header (the thick outline needs extra side room)
		local hp = headerLbl:FindFirstChildOfClass("UIPadding")
		if hp then
			hp.PaddingLeft = UDim.new(0.1, 0)
			hp.PaddingRight = UDim.new(0.1, 0)
			hp.PaddingTop = UDim.new(0.14, 0)
			hp.PaddingBottom = UDim.new(0.14, 0)
		end

		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Back
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 30
		sg.LightInfluence = 0
		sg.Parent = screen
		local list = Instance.new("Frame")
		list.BackgroundTransparency = 1
		list.Size = UDim2.new(1, -20, 1, -20)
		list.Position = UDim2.fromOffset(10, 10)
		list.Parent = sg
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 6)
		layout.Parent = list
		local labels = {}
		-- Each row: rank | name (cut with "…" if long) | value, at fixed sizes, so text never wraps or spills.
		local function cell(row: Frame, x: UDim, w: UDim, align: Enum.TextXAlignment, size: number): TextLabel
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Position = UDim2.new(x, UDim.new(0, 0))
			t.Size = UDim2.new(w, UDim.new(1, 0))
			t.Font = FONT
			t.TextSize = size
			t.TextColor3 = Color3.new(1, 1, 1)
			t.TextXAlignment = align
			t.TextTruncate = Enum.TextTruncate.AtEnd
			t.Text = ""
			local s2 = Instance.new("UIStroke")
			s2.Color = INK
			s2.Thickness = 2
			s2.Parent = t
			t.Parent = row
			return t
		end
		for i = 1, 10 do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0.094, 0)
			row.BackgroundColor3 = if i <= 3 then frameColor else Color3.fromRGB(54, 48, 96)
			row.BackgroundTransparency = if i <= 3 then 0.1 else 0.2
			row.Parent = list
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0, 10)
			c.Parent = row
			local st = Instance.new("UIStroke")
			st.Color = INK
			st.Thickness = 2
			st.Parent = row
			local rank = cell(row, UDim.new(0, 8), UDim.new(0, 46), Enum.TextXAlignment.Left, 30)
			rank.Text = "#" .. i
			local nameLbl = cell(row, UDim.new(0, 54), UDim.new(1, -150), Enum.TextXAlignment.Left, 22)
			nameLbl.Text = "—"
			local valueLbl = cell(row, UDim.new(1, -94), UDim.new(0, 88), Enum.TextXAlignment.Right, 24)
			table.insert(labels, { Name = nameLbl, Value = valueLbl })
		end
		boardLabels[s.Key] = labels
		prompt(base, "View", "Leaderboards", function(player)
			openModal(player, "Leaderboards")
		end)
	end

	-- (Afterglow: the game title now sits on the Broadcast Spire's giant screen; the old logo billboard is skipped.)
	if true then
		return
	end
	local logo = part({
		Name = "LogoBillboard",
		Size = Vector3.new(70, 16, 1),
		CFrame = CFrame.new(0, ROOF_Y + 50, -106.4),
		Color = Color3.fromRGB(24, 20, 50),
		Parent = lf,
	})
	surfaceText(
		logo,
		Enum.NormalId.Back,
		GameConfig.GAME_TITLE,
		Color3.fromRGB(255, 225, 60),
		Color3.fromRGB(110, 40, 220),
		16
	)
	for _, side in ipairs({ -1, 1 }) do
		part({
			Name = "LogoPost",
			Size = Vector3.new(2, 50, 2),
			CFrame = CFrame.new(side * 36, ROOF_Y + 25, -106.4),
			Color = Color3.fromRGB(60, 64, 90),
			Material = Enum.Material.Metal,
			Parent = lf,
		})
	end
end

local function fmtValue(key: string, v: number): string
	if key == "TopCash" then
		if v >= 1e6 then
			return string.format("$%.1fM", v / 1e6)
		elseif v >= 1e4 then
			return string.format("$%.1fK", v / 1e3)
		end
		return "$" .. tostring(v)
	end
	return tostring(v)
end

local function refreshLeaderboards(boards: LeaderboardService.Boards)
	for key, labels in pairs(boardLabels) do
		local rows = boards[key] or {}
		for i, lbl in ipairs(labels) do
			local r = rows[i]
			lbl.Name.Text = if r then r.Name else "—"
			lbl.Value.Text = if r then fmtValue(key, r.Value) else ""
		end
	end
end

---------------------------------------------------------------------------------------------------- stands
local function buildStands(world: Folder)
	local sf = folder("Stands", world)

	-- GROUP REWARDS stand (west, where the old shop shed was): a neon billboard listing the join-group rewards,
	-- on a round glowing podium with a spinning gift above it. Claiming comes later (GameConfig.GROUP_REWARD.Live).
	do
		local GR = GameConfig.GROUP_REWARD
		local PURPLE = Color3.fromRGB(150, 70, 255)
		local CYAN = Color3.fromRGB(70, 220, 255)
		local GOLD = Color3.fromRGB(255, 210, 60)
		local root = CFrame.new(-66, ROOF_Y, 66) * CFrame.Angles(0, math.rad(-45), 0)
		local gm = Instance.new("Model")
		gm.Name = "GroupRewards"
		gm.Parent = sf
		-- podium: dark disc + neon rim + glowing top ring
		local podium = part({
			Name = "Podium",
			Size = Vector3.new(1.6, 15, 15),
			CFrame = root * CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(28, 22, 58),
			Shape = Enum.PartType.Cylinder,
			Parent = gm,
		})
		part({
			Name = "Rim",
			Size = Vector3.new(0.5, 15.6, 15.6),
			CFrame = root * CFrame.new(0, 0.35, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = PURPLE,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = gm,
		})
		part({
			Name = "TopRing",
			Size = Vector3.new(0.2, 11, 11),
			CFrame = root * CFrame.new(0, 1.65, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = CYAN,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = gm,
		})
		-- billboard: two posts + a framed screen at the back of the podium
		local BOARD_W, BOARD_H = 15, 9.5
		local boardCf = root * CFrame.new(0, 1.6 + 2.4 + BOARD_H / 2, 4.6)
		for _, sx in ipairs({ -1, 1 }) do
			part({
				Name = "Post",
				Size = Vector3.new(0.8, 2.4 + BOARD_H, 0.8),
				CFrame = root * CFrame.new(sx * (BOARD_W / 2 - 1.2), 1.6 + (2.4 + BOARD_H) / 2, 5.2),
				Color = Color3.fromRGB(40, 34, 80),
				Parent = gm,
			})
		end
		local board = part({
			Name = "Board",
			Size = Vector3.new(BOARD_W, BOARD_H, 0.6),
			CFrame = boardCf,
			Color = Color3.fromRGB(18, 14, 40),
			Parent = gm,
		})
		-- neon frame
		for _, e in ipairs({
			{ Vector3.new(BOARD_W + 0.6, 0.35, 0.7), Vector3.new(0, BOARD_H / 2 + 0.15, 0), PURPLE },
			{ Vector3.new(BOARD_W + 0.6, 0.35, 0.7), Vector3.new(0, -BOARD_H / 2 - 0.15, 0), PURPLE },
			{ Vector3.new(0.35, BOARD_H + 0.6, 0.7), Vector3.new(BOARD_W / 2 + 0.15, 0, 0), CYAN },
			{ Vector3.new(0.35, BOARD_H + 0.6, 0.7), Vector3.new(-BOARD_W / 2 - 0.15, 0, 0), CYAN },
		}) do
			part({
				Name = "Frame",
				Size = e[1],
				CFrame = boardCf * CFrame.new(e[2]),
				Color = e[3],
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = gm,
			})
		end
		local sg = Instance.new("SurfaceGui")
		sg.Name = "GroupBoard"
		sg.Face = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 40
		sg.LightInfluence = 0
		sg.Brightness = 1.4
		sg.Parent = board
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BorderSizePixel = 0
		bg.BackgroundColor3 = Color3.new(1, 1, 1)
		bg.Parent = sg
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Color = ColorSequence.new(Color3.fromRGB(70, 30, 140), Color3.fromRGB(20, 14, 50))
		grad.Parent = bg
		local function label(text: string, color: Color3, x: number, y: number, w: number, h: number, st: number?)
			local l = bbLabel(bg, text, color, UDim2.fromScale(w, h), UDim2.fromScale(x, y), st or 4)
			l.TextXAlignment = Enum.TextXAlignment.Center
			return l
		end
		label("JOIN THE GROUP", GOLD, 0.04, 0.04, 0.92, 0.2, 6)
		label("& like the game for FREE rewards!", Color3.fromRGB(230, 230, 255), 0.08, 0.24, 0.84, 0.09, 3)
		local items = {
			{ Image = "rbxassetid://110219273582293", Big = "$" .. tostring(GR.Cash), Small = "CASH" },
			{
				Image = GameConfig.UI_ICONS.Luck,
				Big = string.format("%dH", GR.LuckMinutes // 60),
				Small = "2X LUCK",
			},
			{
				Image = GameConfig.UI_ICONS.Skins,
				Big = "FREE",
				Small = string.upper(((GameConfig.COSMETIC_SHOP :: any)[GR.CosmeticId] or { Name = "CHAIR" }).Name),
			},
		}
		local tileColors = { Color3.fromRGB(60, 170, 90), Color3.fromRGB(60, 140, 220), Color3.fromRGB(230, 140, 40) }
		for i, it in ipairs(items) do
			local tile = Instance.new("Frame")
			tile.Size = UDim2.fromScale(0.28, 0.46)
			tile.Position = UDim2.fromScale(0.04 + (i - 1) * 0.32, 0.36)
			tile.BackgroundColor3 = tileColors[i]
			tile.BorderSizePixel = 0
			tile.Parent = bg
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.12, 0)
			c.Parent = tile
			local s = Instance.new("UIStroke")
			s.Color = INK
			s.Thickness = 5
			s.Parent = tile
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Image = it.Image
			img.ScaleType = Enum.ScaleType.Fit
			img.Size = UDim2.fromScale(0.9, 0.5)
			img.Position = UDim2.fromScale(0.05, 0.04)
			img.Parent = tile
			bbLabel(tile, it.Big, Color3.new(1, 1, 1), UDim2.fromScale(0.9, 0.26), UDim2.fromScale(0.05, 0.52), 4)
			bbLabel(tile, it.Small, GOLD, UDim2.fromScale(0.9, 0.16), UDim2.fromScale(0.05, 0.79), 3)
		end
		label(if GR.Live then "PRESS E TO CLAIM" else "COMING SOON", CYAN, 0.2, 0.85, 0.6, 0.12, 4)
		-- spinning gift on top of the sign (the Blender gift if it's imported, else a neon block)
		local giftPos = (boardCf * CFrame.new(0, BOARD_H / 2 + 2.6, 0)).Position
		local spin = CityDecor.PlaceMesh("DailyGift", gm, giftPos, 3.6, 0)
		if spin then
			CollectionService:AddTag(spin, "IB_GiftFloat")
		else
			local cube = part({
				Name = "GiftCube",
				Size = Vector3.new(3, 3, 3),
				CFrame = CFrame.new(giftPos) * CFrame.Angles(math.rad(45), 0, math.rad(35)),
				Color = GOLD,
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = gm,
			})
			CollectionService:AddTag(cube, "IB_Turntable")
		end
		local glow = Instance.new("PointLight")
		glow.Color = PURPLE
		glow.Range = 22
		glow.Brightness = 2
		glow.Parent = podium
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkle.Color = ColorSequence.new(GOLD, CYAN)
		sparkle.Size = NumberSequence.new(0.5, 0)
		sparkle.Lifetime = NumberRange.new(1, 1.6)
		sparkle.Rate = 8
		sparkle.Speed = NumberRange.new(1.5, 3)
		sparkle.SpreadAngle = Vector2.new(40, 40)
		sparkle.LightEmission = 1
		sparkle.EmissionDirection = Enum.NormalId.Right -- the cylinder's axis points up
		sparkle.Parent = podium
		prompt(podium, "Group Rewards", "Join the group · like the game", function(player)
			if GR.Live then
				openModal(player, "Group")
			else
				DataService.Toast(player, "Group rewards are coming soon! Join our group & like the game 💜", "Lock")
			end
		end)
	end

	-- DAILY gift (near spawn, west): the detailed Blender gift (or a part-built fallback) floats, bobs and spins
	-- above a glowing pad, with sparkles and a soft light. An invisible box holds the prompt and the label.
	local GIFT_POS = Vector3.new(-26, ROOF_Y, 74)
	local gift = part({
		Name = "DailyGift",
		Size = Vector3.new(7, 8, 7),
		CFrame = CFrame.new(GIFT_POS + Vector3.new(0, 6, 0)),
		Color = Color3.fromRGB(150, 70, 255),
		Transparency = 1,
		CanCollide = false,
		Parent = sf,
	})
	local giftModel = CityDecor.PlaceMesh("DailyGift", sf, GIFT_POS + Vector3.new(0, 2.5, 0), 8, math.rad(30))
	if not giftModel then
		local fallback = Instance.new("Model")
		fallback.Name = "DailyGift"
		local body = part({
			Name = "Body",
			Size = Vector3.new(6, 6, 6),
			CFrame = CFrame.new(GIFT_POS + Vector3.new(0, 5.5, 0)),
			Color = Color3.fromRGB(150, 70, 255),
			Parent = fallback,
		})
		for _, sz in ipairs({ Vector3.new(6.2, 6.2, 1.2), Vector3.new(1.2, 6.2, 6.2) }) do
			part({
				Name = "Ribbon",
				Size = sz,
				CFrame = body.CFrame,
				Color = Color3.fromRGB(255, 210, 50),
				Parent = fallback,
			})
		end
		fallback.Parent = sf
		giftModel = fallback
	end
	assert(giftModel, "gift")
	giftModel.WorldPivot = CFrame.new(giftModel:GetBoundingBox().Position) -- spin about its centre
	for _, d in ipairs(giftModel:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
		end
	end
	CollectionService:AddTag(giftModel, "IB_GiftFloat")
	-- glowing pad on the floor
	part({
		Name = "GiftPad",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, 9, 9),
		CFrame = CFrame.new(GIFT_POS + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(190, 110, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.35,
		CanCollide = false,
		Parent = sf,
	})
	-- sparkles + rising stars + light, emitted from the invisible box so they follow the gift area
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "Sparkles"
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120), Color3.fromRGB(220, 150, 255))
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Transparency = NumberSequence.new(0.1, 1)
	sparkle.Lifetime = NumberRange.new(1.2, 2)
	sparkle.Rate = 14
	sparkle.Speed = NumberRange.new(1, 3)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.RotSpeed = NumberRange.new(-90, 90)
	sparkle.Parent = gift
	local stars = Instance.new("ParticleEmitter")
	stars.Name = "RisingStars"
	stars.Texture = "rbxasset://textures/particles/star_main.dds"
	stars.Color = ColorSequence.new(Color3.fromRGB(255, 215, 80))
	stars.LightEmission = 0.8
	stars.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0.2) })
	stars.Transparency = NumberSequence.new(0, 1)
	stars.Lifetime = NumberRange.new(1.5, 2.5)
	stars.Rate = 5
	stars.Speed = NumberRange.new(2, 4)
	stars.EmissionDirection = Enum.NormalId.Top
	stars.SpreadAngle = Vector2.new(25, 25)
	stars.Parent = gift
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(210, 140, 255)
	glow.Brightness = 2
	glow.Range = 14
	glow.Parent = gift
	local giftBB = billboard(gift, UDim2.fromOffset(220, 60), Vector3.new(0, 6.5, 0), 90)
	bbLabel(giftBB, "🎁 FREE DAILY", Color3.fromRGB(255, 230, 90), UDim2.fromScale(1, 1), UDim2.new(), 3)
	prompt(gift, "Claim", "Daily Rewards", function(player)
		openModal(player, "Daily")
	end)

	-- QUEST board (near spawn, east)
	local questBoard = part({
		Name = "QuestBoard",
		Size = Vector3.new(10, 7, 0.8),
		CFrame = CFrame.new(26, ROOF_Y + 5, 74) * CFrame.Angles(0, math.rad(-150), 0),
		Color = Color3.fromRGB(24, 20, 50),
		Parent = sf,
	})
	surfaceText(
		questBoard,
		Enum.NormalId.Front,
		"📜 QUESTS",
		Color3.fromRGB(255, 230, 90),
		Color3.fromRGB(240, 140, 30),
		24
	)
	-- two legs behind the board (its text faces Front = -Z, so the back is +Z), never through the sign
	for _, sx in ipairs({ -4.2, 4.2 }) do
		local legCF = questBoard.CFrame * CFrame.new(sx, -1, 0.75)
		part({
			Name = "QuestPost",
			Size = Vector3.new(0.7, 7, 0.7),
			CFrame = CFrame.new(legCF.Position.X, ROOF_Y + 3.5, legCF.Position.Z) * questBoard.CFrame.Rotation,
			Color = Color3.fromRGB(120, 80, 50),
			Parent = sf,
		})
	end
	prompt(questBoard, "Open", "Quests", function(player)
		openModal(player, "Quests")
	end)

	-- INDEX showcase (east): three featured influencers on spinning pedestals
	local showcase = part({
		Name = "IndexShowcase",
		Size = Vector3.new(30, 1.2, 12),
		CFrame = CFrame.new(64, ROOF_Y + 0.6, 66),
		Color = Color3.fromRGB(40, 44, 70),
		Parent = sf,
	})
	local sign = part({
		Name = "ExclusivesSign",
		Size = Vector3.new(26, 5, 0.6),
		CFrame = CFrame.new(64, ROOF_Y + 13, 61) * CFrame.Angles(0, math.rad(180 + 30), 0),
		Color = Color3.fromRGB(24, 20, 50),
		Parent = sf,
	})
	surfaceText(
		sign,
		Enum.NormalId.Front,
		"INFLUENCER INDEX",
		Color3.fromRGB(255, 120, 230),
		Color3.fromRGB(70, 30, 140),
		20
	)
	prompt(showcase, "Open", "Collection Index", function(player)
		openModal(player, "Index")
	end)
	local featured = { "STR_028", "STR_015", "STR_001" }
	for i, id in ipairs(featured) do
		local x = 64 + (i - 2) * 9
		local ped = part({
			Name = "Pedestal",
			Size = Vector3.new(5, 2.4, 5),
			CFrame = CFrame.new(x, ROOF_Y + 2.4, 66),
			Color = (GameConfig.RARITY_COLORS :: any)[(StreamerPublicConfig.ROSTER[id] :: any).Rarity],
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Cylinder,
			Parent = sf,
		})
		ped.CFrame = CFrame.new(x, ROOF_Y + 1.8, 66) * CFrame.Angles(0, 0, math.rad(90))
		ped.Size = Vector3.new(2.4, 6, 6)
		local info = StreamerPublicConfig.ROSTER[id]
		if info then
			task.spawn(function() -- dressed avatars load catalog items, so don't hold up the world build
				local ok, rig = pcall(RigAndGagGenerator.BuildDressedRig, info)
				if ok and rig then
					rig.Name = "Showcase_" .. id
					rig:PivotTo(CFrame.new(x, ROOF_Y + 6.2, 66) * CFrame.Angles(0, math.rad(180 + 30), 0))
					rig.Parent = sf
					local root = rig.PrimaryPart
					if root then
						CollectionService:AddTag(root, "IB_Turntable")
					end
				end
			end)
		end
	end
end

---------------------------------------------------------------------------------------------------- pro rooftop
local function buildProRooftop(world: Folder)
	local vf = folder("ProRooftop", world)
	local deckZ = -90
	part({
		Name = "Deck",
		Size = Vector3.new(80, 2, 30),
		CFrame = CFrame.new(0, VIP_Y - 1, deckZ),
		Color = Color3.fromRGB(45, 40, 80),
		Material = Enum.Material.SmoothPlastic,
		Parent = vf,
	})
	part({
		Name = "DeckTrim",
		Size = Vector3.new(80.4, 0.4, 30.4),
		CFrame = CFrame.new(0, VIP_Y + 0.05, deckZ),
		Color = Color3.fromRGB(255, 90, 220),
		Material = Enum.Material.Neon,
		Parent = vf,
		CanCollide = false,
	})
	for _, side in ipairs({ -1, 1 }) do
		part({
			Name = "Support",
			Size = Vector3.new(3, VIP_Y, 3),
			CFrame = CFrame.new(side * 36, VIP_Y / 2, deckZ),
			Color = Color3.fromRGB(70, 70, 100),
			Material = Enum.Material.Metal,
			Parent = vf,
		})
	end
	-- Rails
	part({
		Name = "Rail",
		Size = Vector3.new(80, 3, 0.6),
		CFrame = CFrame.new(0, VIP_Y + 1.5, deckZ + 15),
		Color = Color3.fromRGB(200, 210, 230),
		Transparency = 0.5,
		Material = Enum.Material.Glass,
		Parent = vf,
	})
	part({
		Name = "Rail",
		Size = Vector3.new(80, 3, 0.6),
		CFrame = CFrame.new(0, VIP_Y + 1.5, deckZ - 15),
		Color = Color3.fromRGB(200, 210, 230),
		Transparency = 0.5,
		Material = Enum.Material.Glass,
		Parent = vf,
	})

	local sign = part({
		Name = "ProSign",
		Size = Vector3.new(28, 6, 0.6),
		CFrame = CFrame.new(0, VIP_Y + 8, deckZ - 14),
		Color = Color3.fromRGB(24, 20, 50),
		Parent = vf,
	})
	surfaceText(
		sign,
		Enum.NormalId.Back,
		"👑 PRO ROOFTOP",
		Color3.fromRGB(255, 225, 60),
		Color3.fromRGB(200, 40, 120),
		20
	)

	for i, side in ipairs({ -1, 1 }) do
		buildTable(
			vf,
			"Table_4P_" .. tostring(i),
			Vector3.new(side * 18, VIP_Y, deckZ),
			4,
			"StatShowdown",
			"Rooftop",
			Color3.fromRGB(255, 90, 220)
		)
	end

	-- Elevator pad on the main roof (server-checked access, then teleport up)
	local pad = part({
		Name = "RooftopElevator",
		Size = Vector3.new(10, 0.6, 10),
		CFrame = CFrame.new(0, ROOF_Y + 0.7, -50),
		Color = Color3.fromRGB(255, 90, 220),
		Material = Enum.Material.Neon,
		Parent = vf,
		CanCollide = false,
	})
	local padBB = billboard(pad, UDim2.fromOffset(260, 80), Vector3.new(0, 5, 0), 90)
	bbLabel(padBB, "👑 PRO ROOFTOP", Color3.fromRGB(255, 225, 60), UDim2.new(1, 0, 0.55, 0), UDim2.new(), 3)
	bbLabel(padBB, "10 wins or 250 trophies", Color3.new(1, 1, 1), UDim2.new(1, 0, 0.4, 0), UDim2.new(0, 0, 0.58, 0), 2)
	prompt(pad, "Go Up", "Pro Rooftop", function(player)
		local data = DataService.GetProfile(player)
		if not data then
			return
		end
		if not DataService.HasRooftopAccess(player, data) then
			DataService.Toast(player, "🔒 Pro Rooftop: win 10 battles or reach 250 trophies (Win Road).", "Deny")
			return
		end
		local char = player.Character
		if char then
			char:PivotTo(CFrame.new(0, VIP_Y + 4, deckZ + 8))
		end
	end)
	-- Down pad on the deck
	local down = part({
		Name = "DownPad",
		Size = Vector3.new(6, 0.4, 6),
		CFrame = CFrame.new(0, VIP_Y + 0.25, deckZ + 10),
		Color = Color3.fromRGB(60, 220, 255),
		Material = Enum.Material.Neon,
		Parent = vf,
		CanCollide = false,
	})
	prompt(down, "Go Down", "Main Plaza", function(player)
		local char = player.Character
		if char then
			char:PivotTo(CFrame.new(0, ROOF_Y + 4, -42))
		end
	end)
end

---------------------------------------------------------------------------------------------------- props
local function buildProps(world: Folder)
	local pf = folder("Props", world)
	-- (Collectible cash coins removed 2026-11-30: too easy a source of cash.)
	-- Stat orbs above the walkway entrance (the six stat colours)
	for i, stat in ipairs(GameConfig.STAT_ORDER) do
		local meta = (GameConfig.STAT_META :: any)[stat]
		local x = (i - 3.5) * 5
		local orb = part({
			Name = "StatOrb_" .. stat,
			Size = Vector3.new(2.6, 2.6, 2.6),
			CFrame = CFrame.new(x, ROOF_Y + 25, 58),
			Color = meta.Color,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			Parent = pf,
			CanCollide = false,
		})
		local bb = billboard(orb, UDim2.fromOffset(64, 64), Vector3.new(), 90)
		bbLabel(bb, meta.Glyph, Color3.new(1, 1, 1), UDim2.fromScale(1, 1), UDim2.new(), 3)
		CollectionService:AddTag(orb, "IB_Bob")
	end
	-- Entrance arch: the Afterglow welcome gate (z 58) carries the text on its blank screen (beam centre y 12.4)
	local arch = part({
		Name = "ArchSign",
		Size = Vector3.new(19.4, 5, 2.7),
		CFrame = CFrame.new(0, 12.4, 58),
		Color = Color3.fromRGB(24, 20, 50),
		Transparency = 1,
		CanCollide = false,
		Parent = pf,
	})
	arch.CastShadow = false
	surfaceText(arch, Enum.NormalId.Front, GameConfig.GAME_TITLE, Color3.fromRGB(235, 200, 120), nil, 20)
	surfaceText(arch, Enum.NormalId.Back, "⚔️ BATTLE TABLES ⚔️", Color3.fromRGB(235, 200, 120), nil, 20)
	if true then
		return -- planters + AC units belonged to the old rooftop; the Afterglow plaza has its own planters
	end
	-- Planters along the parapet
	for _, pos in ipairs({
		Vector3.new(-78, 0, 40),
		Vector3.new(78, 0, 40),
		Vector3.new(-78, 0, -30),
		Vector3.new(78, 0, -30),
		Vector3.new(-78, 0, 90),
		Vector3.new(78, 0, 90),
		}) do
		part({
			Name = "Planter",
			Size = Vector3.new(6, 2.4, 6),
			CFrame = CFrame.new(pos + Vector3.new(0, ROOF_Y + 1.2, 0)),
			Color = Color3.fromRGB(235, 230, 225),
			Parent = pf,
		})
		part({
			Name = "Bush",
			Size = Vector3.new(6, 6, 6),
			CFrame = CFrame.new(pos + Vector3.new(0, ROOF_Y + 4.6, 0)),
			Color = Color3.fromRGB(70, 180, 80),
			Material = Enum.Material.Grass,
			Shape = Enum.PartType.Ball,
			Parent = pf,
		})
	end
	-- AC units / vents for rooftop flavour
	for _, pos in ipairs({
		Vector3.new(-70, 0, -60),
		Vector3.new(70, 0, -60),
		Vector3.new(-70, 0, 0),
		Vector3.new(70, 0, 10),
		}) do
		part({
			Name = "ACUnit",
			Size = Vector3.new(7, 4, 5),
			CFrame = CFrame.new(pos + Vector3.new(0, ROOF_Y + 2, 0)),
			Color = Color3.fromRGB(200, 205, 215),
			Material = Enum.Material.Metal,
			Parent = pf,
		})
		local fan = part({
			Name = "Fan",
			Size = Vector3.new(0.3, 3.4, 3.4),
			CFrame = CFrame.new(pos + Vector3.new(0, ROOF_Y + 4.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(80, 85, 95),
			Shape = Enum.PartType.Cylinder,
			Parent = pf,
		})
		local _ = fan
	end
end

---------------------------------------------------------------------------------------------------- init
function WorldBuilderService.Init()
	task.spawn(RigAndGagGenerator.EnsureAllRigsGenerated)
	setupLighting()

	local oldBase = Workspace:FindFirstChild("Baseplate")
	if oldBase then
		oldBase:Destroy()
	end
	for _, legacy in ipairs({ "CreatorPlazaWorld", "InfluencerCity", "InfluencerCity_Preview", "AfterglowDistrict" }) do
		local old = Workspace:FindFirstChild(legacy)
		if old then
			old:Destroy()
		end
	end

	local world = Instance.new("Folder")
	world.Name = "InfluencerCity"
	buildAfterglow(world) -- the city (replaces buildRooftop + buildSkyline + CityDecor.Build)
	buildBoundary(world)
	buildSpawn(world)
	buildTables(world)
	buildLeaderboards(world)
	buildProRooftop(world)
	buildProps(world)
	world.Parent = Workspace -- parent once (one replication burst)
	buildStands(world)

	DraftAndTableService.OnTableChanged(refreshTableBillboard)
	for _, id in ipairs(DraftAndTableService.GetTableIds()) do
		refreshTableBillboard(id)
	end
	LeaderboardService.OnUpdated(refreshLeaderboards)
	refreshLeaderboards(LeaderboardService.GetBoards())
end

-- Studio Edit-mode preview (driven by the "IB Map Preview" plugin): builds the same geometry into
-- Workspace.InfluencerCity_Preview without starting any game systems. Init() deletes that folder when the game runs,
-- so a forgotten preview never doubles the map in Play or on live servers.
function WorldBuilderService.BuildPreview(): Folder
	WorldBuilderService.ClearPreview()
	setupLighting()
	local world = Instance.new("Folder")
	world.Name = "InfluencerCity_Preview"
	buildAfterglow(world)
	buildBoundary(world)
	buildSpawn(world)
	buildTables(world)
	buildLeaderboards(world)
	buildProRooftop(world)
	buildProps(world)
	world.Parent = Workspace
	buildStands(world)
	return world
end

function WorldBuilderService.ClearPreview()
	local old = Workspace:FindFirstChild("InfluencerCity_Preview")
	if old then
		old:Destroy()
	end
end

return WorldBuilderService
