--!strict
-- Detailed 3D Creator Plaza & Pro Penthouse Studio World Builder (v3.0 Studio-Grade Polish)
-- Modeled after the vibrant outdoor arena/plaza aesthetic from the reference video + pro Roblox simulator/table lobbies:
-- - Detailed 1v1 & 4P Streamer Desk Tables (RGB underglow, boom mics, dual monitors, ergonomic gaming chairs, live PLAYING/OPEN tags)
-- - Red Carpet Runway, Plaza Trees, Stage Trusses, Spotlights & Center 3D Showdown Mainstage
-- - Interactive Lobby Pedestals (2x Mythic Luck Stand, Clip-It Bazooka Stand, F2P Setup Shop Kiosk, Live Server Leaderboard)
-- - Golden Staircase + Furnished Pro Rooftop Penthouse Studio (Triple-Monitor Setup, Ring Light, ON AIR Neon Sign, VIP Lounges)
-- - Corner Opt-In Stream-Snipe Boxing Ring

local Lighting = game:GetService("Lighting")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RigAndGagGenerator = require(ReplicatedStorage.Shared.RigAndGagGenerator)

local ComplianceAndAnalytics = require(script.Parent.ComplianceAndAnalytics)
local DataService = require(script.Parent.DataService)
local DraftAndTableService = require(script.Parent.DraftAndTableService)

local WorldBuilderService = {}

local function makeAnchoredPart(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function addSign(part: BasePart, face: Enum.NormalId, text: string, textColor: Color3, bgTransparency: number?)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.Parent = part

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -16, 1, -16)
	lbl.Position = UDim2.new(0, 8, 0, 8)
	lbl.BackgroundColor3 = Color3.fromRGB(12, 16, 28)
	lbl.BackgroundTransparency = bgTransparency or 1
	lbl.TextColor3 = textColor
	lbl.TextStrokeTransparency = 0.15
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.Text = text
	lbl.Parent = sg
end

local function buildStylizedTree(parent: Instance, pos: Vector3, leafColor: Color3)
	local model = Instance.new("Model")
	model.Name = "PlazaTree"
	model.Parent = parent

	makeAnchoredPart(
		"Planter",
		Vector3.new(6.2, 1.4, 6.2),
		CFrame.new(pos + Vector3.new(0, 0.7, 0)),
		Color3.fromRGB(62, 70, 92),
		Enum.Material.Concrete,
		model
	)
	makeAnchoredPart(
		"Soil",
		Vector3.new(5.4, 0.3, 5.4),
		CFrame.new(pos + Vector3.new(0, 1.45, 0)),
		Color3.fromRGB(92, 62, 42),
		Enum.Material.Slate,
		model
	)
	makeAnchoredPart(
		"Trunk",
		Vector3.new(1.6, 8.5, 1.6),
		CFrame.new(pos + Vector3.new(0, 5.6, 0)),
		Color3.fromRGB(124, 82, 52),
		Enum.Material.Wood,
		model
	)

	local canopyMain = makeAnchoredPart(
		"CanopyMain",
		Vector3.new(7.5, 5.5, 7.5),
		CFrame.new(pos + Vector3.new(0, 11.2, 0)),
		leafColor,
		Enum.Material.SmoothPlastic,
		model
	)
	canopyMain.Shape = Enum.PartType.Block
	makeAnchoredPart(
		"CanopyTop",
		Vector3.new(5.0, 3.6, 5.0),
		CFrame.new(pos + Vector3.new(0, 14.5, 0)),
		leafColor,
		Enum.Material.SmoothPlastic,
		model
	)
end

local function buildInteractiveStand(
	parent: Instance,
	name: string,
	pos: Vector3,
	accentColor: Color3,
	titleText: string,
	actionText: string,
	onTrigger: (player: Player) -> ()
)
	local stand = Instance.new("Model")
	stand.Name = name
	stand.Parent = parent

	makeAnchoredPart(
		"Base",
		Vector3.new(7, 1.2, 7),
		CFrame.new(pos + Vector3.new(0, 0.6, 0)),
		Color3.fromRGB(28, 34, 52),
		Enum.Material.SmoothPlastic,
		stand
	)
	local ring = makeAnchoredPart(
		"NeonRing",
		Vector3.new(7.4, 0.35, 7.4),
		CFrame.new(pos + Vector3.new(0, 1.25, 0)),
		accentColor,
		Enum.Material.Neon,
		stand
	)
	local kiosk = makeAnchoredPart(
		"BillboardBlock",
		Vector3.new(6.2, 4.8, 1.0),
		CFrame.new(pos + Vector3.new(0, 4.2, -1.8)),
		Color3.fromRGB(18, 22, 36),
		Enum.Material.SmoothPlastic,
		stand
	)
	addSign(kiosk, Enum.NormalId.Front, titleText, accentColor, 0.2)
	addSign(kiosk, Enum.NormalId.Back, titleText, accentColor, 0.2)

	local gem = makeAnchoredPart(
		"DisplayOrb",
		Vector3.new(2.2, 2.2, 2.2),
		CFrame.new(pos + Vector3.new(0, 3.2, 1.2)) * CFrame.Angles(math.rad(35), math.rad(45), 0),
		accentColor,
		Enum.Material.Neon,
		stand
	)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = name
	prompt.ActionText = actionText
	prompt.MaxActivationDistance = 12
	prompt.HoldDuration = 0
	prompt.Parent = gem
	prompt.Triggered:Connect(onTrigger)
	ring.CanCollide = true
end

local function buildGamingChair(model: Model, idx: number, seatPos: Vector3, lookAtPos: Vector3, accent: Color3): Seat
	local seat = Instance.new("Seat")
	seat.Name = "Seat_" .. tostring(idx)
	seat.Anchored = true
	seat.Size = Vector3.new(2.5, 0.6, 2.5)
	seat.Color = Color3.fromRGB(24, 28, 42)
	seat.Material = Enum.Material.SmoothPlastic
	seat.CFrame = CFrame.lookAt(seatPos, Vector3.new(lookAtPos.X, seatPos.Y, lookAtPos.Z))
	seat.Parent = model

	-- Chair Pedestal, Racing Backrest, Neon Trim, Headrest Pillow & Armrests
	makeAnchoredPart(
		"ChairStem_" .. idx,
		Vector3.new(0.6, 1.4, 0.6),
		seat.CFrame * CFrame.new(0, -0.9, 0),
		Color3.fromRGB(45, 50, 65),
		Enum.Material.Metal,
		model
	)
	makeAnchoredPart(
		"ChairBase_" .. idx,
		Vector3.new(2.2, 0.25, 2.2),
		seat.CFrame * CFrame.new(0, -1.5, 0),
		Color3.fromRGB(32, 36, 48),
		Enum.Material.Metal,
		model
	)
	makeAnchoredPart(
		"ChairBack_" .. idx,
		Vector3.new(2.4, 3.2, 0.45),
		seat.CFrame * CFrame.new(0, 1.7, 1.1),
		Color3.fromRGB(26, 30, 44),
		Enum.Material.SmoothPlastic,
		model
	)
	makeAnchoredPart(
		"ChairStripe_" .. idx,
		Vector3.new(0.7, 2.9, 0.5),
		seat.CFrame * CFrame.new(0, 1.7, 1.1),
		accent,
		Enum.Material.Neon,
		model
	)
	makeAnchoredPart(
		"HeadPillow_" .. idx,
		Vector3.new(1.5, 0.65, 0.55),
		seat.CFrame * CFrame.new(0, 2.75, 0.98),
		accent,
		Enum.Material.SmoothPlastic,
		model
	)
	makeAnchoredPart(
		"ArmL_" .. idx,
		Vector3.new(0.32, 0.9, 1.9),
		seat.CFrame * CFrame.new(-1.25, 0.65, 0.1),
		Color3.fromRGB(36, 42, 58),
		Enum.Material.SmoothPlastic,
		model
	)
	makeAnchoredPart(
		"ArmR_" .. idx,
		Vector3.new(0.32, 0.9, 1.9),
		seat.CFrame * CFrame.new(1.25, 0.65, 0.1),
		Color3.fromRGB(36, 42, 58),
		Enum.Material.SmoothPlastic,
		model
	)

	return seat
end

local function buildTableModel(
	parent: Folder,
	tableId: string,
	centerPos: Vector3,
	maxSeats: number,
	tableColor: Color3,
	accentColor: Color3
)
	local model = Instance.new("Model")
	model.Name = tableId
	model:SetAttribute("MaxSeats", maxSeats)
	model.Parent = parent

	local topSize = if maxSeats == 2 then Vector3.new(7.8, 0.7, 5.4) else Vector3.new(9.2, 0.7, 9.2)
	local tabletop = makeAnchoredPart(
		"TableTop",
		topSize,
		CFrame.new(centerPos + Vector3.new(0, 2.8, 0)),
		tableColor,
		Enum.Material.WoodPlanks,
		model
	)

	-- RGB Underglow Rim & Metal Legs
	makeAnchoredPart(
		"RGBUnderglow",
		Vector3.new(topSize.X + 0.25, 0.22, topSize.Z + 0.25),
		CFrame.new(centerPos + Vector3.new(0, 2.42, 0)),
		accentColor,
		Enum.Material.Neon,
		model
	)
	makeAnchoredPart(
		"Pedestal",
		Vector3.new(2.4, 2.4, 2.4),
		CFrame.new(centerPos + Vector3.new(0, 1.2, 0)),
		Color3.fromRGB(40, 46, 62),
		Enum.Material.Metal,
		model
	)

	-- Holographic VS Card Arena Mat + Mini Podcast Mic on Table!
	local pad = makeAnchoredPart(
		"HoloPad",
		Vector3.new(topSize.X - 1.8, 0.1, topSize.Z - 1.8),
		CFrame.new(centerPos + Vector3.new(0, 3.18, 0)),
		Color3.fromRGB(20, 26, 44),
		Enum.Material.SmoothPlastic,
		model
	)
	addSign(pad, Enum.NormalId.Top, "⚡ VS DRAFT BOARD ⚡", accentColor, 1)

	-- Center VS Neon Divider
	makeAnchoredPart(
		"VSDivider",
		Vector3.new(0.2, 0.35, topSize.Z - 2.2),
		CFrame.new(centerPos + Vector3.new(0, 3.25, 0)),
		Color3.fromRGB(255, 208, 48),
		Enum.Material.Neon,
		model
	)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = if maxSeats == 2 then "Sit & Draft (1v1)" else "Join 4-Player FFA"
	prompt.ObjectText = if maxSeats == 2 then "1v1 Streamer Table" else "4-Player FFA Table"
	prompt.MaxActivationDistance = 13
	prompt.HoldDuration = 0
	prompt.Parent = tabletop

	prompt.Triggered:Connect(function(player)
		DraftAndTableService.SeatPlayer(player, tableId, false)
	end)

	-- Floating Live Status Pill (matches green "PLAYING" indicator seen in the video background!)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 185, 0, 44)
	bb.StudsOffset = Vector3.new(0, 4.8, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 95
	bb.Parent = tabletop

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Size = UDim2.new(1, 0, 1, 0)
	statusLbl.BackgroundColor3 = Color3.fromRGB(16, 22, 36)
	statusLbl.BackgroundTransparency = 0.15
	statusLbl.TextColor3 = Color3.fromRGB(92, 245, 138)
	statusLbl.Font = Enum.Font.GothamBlack
	statusLbl.TextSize = 14
	statusLbl.Text = if maxSeats == 2 then "🟢 1v1 OPEN" else "👑 4P FFA OPEN"
	statusLbl.Parent = bb
	local crn = Instance.new("UICorner")
	crn.CornerRadius = UDim.new(0, 9)
	crn.Parent = statusLbl

	local offsets = if maxSeats == 2
		then { Vector3.new(-5.5, 1.8, 0), Vector3.new(5.5, 1.8, 0) }
		else {
			Vector3.new(-6.4, 1.8, 0),
			Vector3.new(6.4, 1.8, 0),
			Vector3.new(0, 1.8, -6.4),
			Vector3.new(0, 1.8, 6.4),
		}

	local seats: { Seat } = {}
	for idx, offset in ipairs(offsets) do
		local seat = buildGamingChair(model, idx, centerPos + offset, centerPos, accentColor)
		table.insert(seats, seat)

		local function refreshSeatStatus()
			local occupied = 0
			for _, s in ipairs(seats) do
				if s.Occupant then
					occupied += 1
				end
			end
			if occupied > 0 then
				statusLbl.Text = string.format("🟢 PLAYING (%d/%d)", occupied, maxSeats)
				statusLbl.TextColor3 = Color3.fromRGB(82, 255, 128)
			else
				statusLbl.Text = if maxSeats == 2 then "⚔️ 1v1 TABLE" else "👑 4-PLAYER FFA"
				statusLbl.TextColor3 = Color3.new(1, 1, 1)
			end
		end

		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			refreshSeatStatus()
			local hum = seat.Occupant
			local char = hum and hum.Parent
			local plr = char and Players:GetPlayerFromCharacter(char)
			if plr then
				DraftAndTableService.SeatPlayer(plr, tableId, false)
			end
		end)
	end

	DraftAndTableService.CreateTable(tableId, maxSeats)
end

local function buildProPenthouseProps(world: Folder)
	-- Furnished Pro Streamer Penthouse Desk on the Rooftop (X = 116, Y = 26.2, Z = 0)
	local deskBase = Vector3.new(118, 26.2, 0)
	makeAnchoredPart(
		"StreamerDesk",
		Vector3.new(4.2, 3.0, 14),
		CFrame.new(deskBase + Vector3.new(0, 1.5, 0)),
		Color3.fromRGB(22, 24, 36),
		Enum.Material.SmoothPlastic,
		world
	)
	makeAnchoredPart(
		"DeskNeonEdge",
		Vector3.new(4.5, 0.25, 14.3),
		CFrame.new(deskBase + Vector3.new(0, 3.05, 0)),
		Color3.fromRGB(255, 58, 212),
		Enum.Material.Neon,
		world
	)

	-- Triple Curved RGB Monitors
	for idx, zOff in ipairs({ -4.0, 0, 4.0 }) do
		local yaw = if idx == 1 then 18 elseif idx == 3 then -18 else 0
		local mon = makeAnchoredPart(
			"CurvedMonitor_" .. idx,
			Vector3.new(0.35, 2.6, 3.6),
			CFrame.new(deskBase + Vector3.new(1.0, 4.6, zOff)) * CFrame.Angles(0, math.rad(yaw), 0),
			Color3.fromRGB(36, 198, 255),
			Enum.Material.Neon,
			world
		)
		addSign(
			mon,
			Enum.NormalId.Left,
			if idx == 2 then "🔴 LIVE CHAT\nWWWWWW" else "📊 SUBATHON\n1,000,000",
			Color3.new(1, 1, 1),
			0.15
		)
	end

	-- Studio Ring Light on Tripod + ON AIR Backdrop Wall
	makeAnchoredPart(
		"TripodStem",
		Vector3.new(0.35, 6.5, 0.35),
		CFrame.new(deskBase + Vector3.new(2.2, 3.25, -6.2)),
		Color3.fromRGB(45, 48, 60),
		Enum.Material.Metal,
		world
	)
	local ringLight = makeAnchoredPart(
		"RingLight",
		Vector3.new(0.35, 2.4, 2.4),
		CFrame.new(deskBase + Vector3.new(2.2, 6.8, -6.2)),
		Color3.fromRGB(255, 250, 235),
		Enum.Material.Neon,
		world
	)
	ringLight.Shape = Enum.PartType.Cylinder

	local wall = makeAnchoredPart(
		"StudioBackdropWall",
		Vector3.new(1.2, 12, 26),
		CFrame.new(125.5, 32, 0),
		Color3.fromRGB(20, 18, 34),
		Enum.Material.SmoothPlastic,
		world
	)
	local onAir = makeAnchoredPart(
		"OnAirNeon",
		Vector3.new(0.6, 3.4, 12),
		CFrame.new(124.7, 35, 0),
		Color3.fromRGB(255, 48, 76),
		Enum.Material.Neon,
		world
	)
	addSign(onAir, Enum.NormalId.Left, "🔴 ON AIR • PRO STUDIO", Color3.new(1, 1, 1), 0.1)
	wall.CanCollide = true
end

local function setupOptInBoxingRing(worldFolder: Folder)
	local ringCenter = Vector3.new(-68, 0.5, -52)
	local mat = makeAnchoredPart(
		"StreamSnipeRing",
		Vector3.new(28, 1.2, 28),
		CFrame.new(ringCenter),
		Color3.fromRGB(195, 42, 68),
		Enum.Material.SmoothPlastic,
		worldFolder
	)
	makeAnchoredPart(
		"RingCanvas",
		Vector3.new(24, 0.15, 24),
		CFrame.new(ringCenter + Vector3.new(0, 0.65, 0)),
		Color3.fromRGB(32, 38, 58),
		Enum.Material.Fabric,
		worldFolder
	)
	addSign(mat, Enum.NormalId.Top, "🥊 STREAM-SNIPE RING\n(STEP IN FOR FOAM MIC KNOCKBACK!)", Color3.new(1, 1, 1))

	local corners = {
		Vector3.new(-13.5, 3.2, -13.5),
		Vector3.new(13.5, 3.2, -13.5),
		Vector3.new(13.5, 3.2, 13.5),
		Vector3.new(-13.5, 3.2, 13.5),
	}
	for i, cPos in ipairs(corners) do
		makeAnchoredPart(
			"RingPost_" .. i,
			Vector3.new(1.2, 6.2, 1.2),
			CFrame.new(ringCenter + cPos),
			Color3.fromRGB(255, 212, 48),
			Enum.Material.Neon,
			worldFolder
		)
	end
	-- Neon Ropes along 3 sides (leaving front entrance gap)
	for _, h in ipairs({ 2.4, 4.2 }) do
		makeAnchoredPart(
			"RopeBack",
			Vector3.new(27, 0.22, 0.22),
			CFrame.new(ringCenter + Vector3.new(0, h, -13.5)),
			Color3.fromRGB(255, 72, 92),
			Enum.Material.Neon,
			worldFolder
		)
		makeAnchoredPart(
			"RopeLeft",
			Vector3.new(0.22, 0.22, 27),
			CFrame.new(ringCenter + Vector3.new(-13.5, h, 0)),
			Color3.fromRGB(255, 72, 92),
			Enum.Material.Neon,
			worldFolder
		)
		makeAnchoredPart(
			"RopeRight",
			Vector3.new(0.22, 0.22, 27),
			CFrame.new(ringCenter + Vector3.new(13.5, h, 0)),
			Color3.fromRGB(255, 72, 92),
			Enum.Material.Neon,
			worldFolder
		)
	end

	task.spawn(function()
		while true do
			task.wait(0.6)
			for _, plr in ipairs(Players:GetPlayers()) do
				local char = plr.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local backpack = plr:FindFirstChildOfClass("Backpack")
				if char and hrp and backpack then
					local delta = hrp.Position - ringCenter
					local inside = math.abs(delta.X) <= 14 and math.abs(delta.Z) <= 14 and math.abs(delta.Y) <= 12
					local existing = char:FindFirstChild("RingBopper") or backpack:FindFirstChild("RingBopper")

					if inside and not existing then
						local tool = Instance.new("Tool")
						tool.Name = "RingBopper"
						tool.ToolTip = "🥊 Stream-Snipe Mic! Knock rivals out of the ring!"
						local handle = Instance.new("Part")
						handle.Name = "Handle"
						handle.Size = Vector3.new(0.9, 3.2, 0.9)
						handle.Color = Color3.fromRGB(255, 62, 92)
						handle.Material = Enum.Material.Neon
						handle.Parent = tool

						local lastSwing = 0
						tool.Activated:Connect(function()
							if os.clock() - lastSwing < 1.0 then
								return
							end
							lastSwing = os.clock()
							for _, other in ipairs(Players:GetPlayers()) do
								if other ~= plr and other.Character then
									local oRoot = other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
									if oRoot then
										local oDelta = oRoot.Position - ringCenter
										local otherInside = math.abs(oDelta.X) <= 14 and math.abs(oDelta.Z) <= 14
										if otherInside and (oRoot.Position - hrp.Position).Magnitude <= 9 then
											local dir = (oRoot.Position - hrp.Position).Unit
											oRoot.AssemblyLinearVelocity = dir * 68 + Vector3.new(0, 38, 0)
										end
									end
								end
							end
						end)
						tool.Parent = backpack
					elseif (not inside) and existing then
						existing:Destroy()
					end
				end
			end
		end
	end)
end

function WorldBuilderService.Init()
	-- Spawn 75 dressed R15 Streamer Rigs asynchronously so server startup stays instant
	task.spawn(RigAndGagGenerator.EnsureAllRigsGenerated)

	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atm = Instance.new("Atmosphere")
		atm.Density = 0.24
		atm.Color = Color3.fromRGB(198, 226, 255)
		atm.Decay = Color3.fromRGB(145, 178, 235)
		atm.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.48
		bloom.Size = 24
		bloom.Threshold = 1.1
		bloom.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("ColorCorrectionEffect") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Saturation = 0.16
		cc.Contrast = 0.08
		cc.Parent = Lighting
	end

	local oldBase = Workspace:FindFirstChild("Baseplate")
	if oldBase and oldBase:IsA("BasePart") then
		oldBase:Destroy()
	end

	if Workspace:FindFirstChild("CreatorPlazaWorld") then
		return
	end

	local world = Instance.new("Folder")
	world.Name = "CreatorPlazaWorld"
	world.Parent = Workspace

	-- Classic Vibrant Green Stud Outer Park + Checkered Slate Creator Plaza + Red Carpet
	local grass = makeAnchoredPart(
		"MainGrassStuds",
		Vector3.new(280, 4, 280),
		CFrame.new(0, -2, 0),
		Color3.fromRGB(68, 182, 84),
		Enum.Material.Plastic,
		world
	)
	grass.TopSurface = Enum.SurfaceType.Studs
	makeAnchoredPart(
		"PlazaBorder",
		Vector3.new(146, 0.3, 146),
		CFrame.new(0, 0.15, 4),
		Color3.fromRGB(58, 198, 255),
		Enum.Material.Neon,
		world
	)
	makeAnchoredPart(
		"CenterTilePlaza",
		Vector3.new(142, 0.45, 142),
		CFrame.new(0, 0.25, 4),
		Color3.fromRGB(32, 38, 58),
		Enum.Material.SmoothPlastic,
		world
	)
	makeAnchoredPart(
		"VIPRedCarpet",
		Vector3.new(10, 0.52, 86),
		CFrame.new(0, 0.28, 8),
		Color3.fromRGB(198, 34, 54),
		Enum.Material.Fabric,
		world
	)

	-- Spawn Pad
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "PlazaSpawn"
	spawnLoc.Anchored = true
	spawnLoc.Size = Vector3.new(16, 0.7, 16)
	spawnLoc.CFrame = CFrame.new(0, 0.58, 56)
	spawnLoc.Color = Color3.fromRGB(48, 198, 255)
	spawnLoc.Material = Enum.Material.Neon
	spawnLoc.Neutral = true
	spawnLoc.Parent = world

	-- Stylized Trees & Colorful Festival Banners (matching video backdrop aesthetic!)
	local treeSpots = {
		{ Pos = Vector3.new(-54, 0.4, 54), Col = Color3.fromRGB(72, 208, 102) },
		{ Pos = Vector3.new(54, 0.4, 54), Col = Color3.fromRGB(255, 134, 182) },
		{ Pos = Vector3.new(-54, 0.4, -28), Col = Color3.fromRGB(255, 186, 58) },
		{ Pos = Vector3.new(54, 0.4, -28), Col = Color3.fromRGB(72, 208, 102) },
	}
	for _, t in ipairs(treeSpots) do
		buildStylizedTree(world, t.Pos, t.Col)
	end

	local pillarColors = {
		Color3.fromRGB(255, 128, 38),
		Color3.fromRGB(255, 214, 48),
		Color3.fromRGB(56, 214, 98),
		Color3.fromRGB(64, 168, 255),
		Color3.fromRGB(172, 82, 255),
		Color3.fromRGB(255, 58, 112),
	}
	for i = 1, 6 do
		local angle = (i / 6) * math.pi * 2
		local px = math.cos(angle) * 84
		local pz = math.sin(angle) * 84
		makeAnchoredPart(
			"FestivalBanner_" .. i,
			Vector3.new(6.5, 34, 6.5),
			CFrame.new(px, 17, pz),
			pillarColors[i],
			Enum.Material.SmoothPlastic,
			world
		)
		makeAnchoredPart(
			"BannerCap_" .. i,
			Vector3.new(8, 1.5, 8),
			CFrame.new(px, 34.5, pz),
			Color3.new(1, 1, 1),
			Enum.Material.Neon,
			world
		)
	end

	-- Center 3D LIVE SHOWDOWN STAGE + Truss Arch + Spotlights
	makeAnchoredPart(
		"ShowdownStage",
		Vector3.new(30, 2.4, 20),
		CFrame.new(0, 1.2, -38),
		Color3.fromRGB(22, 26, 42),
		Enum.Material.SmoothPlastic,
		world
	)
	makeAnchoredPart(
		"StageNeonTrim",
		Vector3.new(30.8, 0.45, 20.8),
		CFrame.new(0, 2.3, -38),
		Color3.fromRGB(255, 58, 204),
		Enum.Material.Neon,
		world
	)
	makeAnchoredPart(
		"TrussLeft",
		Vector3.new(1.8, 16, 1.8),
		CFrame.new(-13.5, 10, -46.5),
		Color3.fromRGB(58, 66, 88),
		Enum.Material.Metal,
		world
	)
	makeAnchoredPart(
		"TrussRight",
		Vector3.new(1.8, 16, 1.8),
		CFrame.new(13.5, 10, -46.5),
		Color3.fromRGB(58, 66, 88),
		Enum.Material.Metal,
		world
	)

	local jumbo = makeAnchoredPart(
		"StageJumbotron",
		Vector3.new(25, 7.5, 1.2),
		CFrame.new(0, 12.5, -46.5),
		Color3.fromRGB(14, 18, 30),
		Enum.Material.SmoothPlastic,
		world
	)
	addSign(
		jumbo,
		Enum.NormalId.Front,
		"🎬 BUILD A STREAMER\n⚡ LIVE 3D SHOWDOWN ARENA ⚡",
		Color3.fromRGB(255, 218, 68),
		0.1
	)

	local anchors = Workspace:FindFirstChild("StageRigAnchors") or Instance.new("Folder")
	anchors.Name = "StageRigAnchors"
	anchors.Parent = Workspace

	local winAnchor = makeAnchoredPart(
		"WinnerAnchor",
		Vector3.new(1, 1, 1),
		CFrame.lookAt(Vector3.new(-4.8, 5.4, -38), Vector3.new(4.8, 5.4, -38)),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		anchors
	)
	winAnchor.Transparency = 1
	winAnchor.CanCollide = false

	local loseAnchor = makeAnchoredPart(
		"LoserAnchor",
		Vector3.new(1, 1, 1),
		CFrame.lookAt(Vector3.new(4.8, 5.4, -38), Vector3.new(-4.8, 5.4, -38)),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		anchors
	)
	loseAnchor.Transparency = 1
	loseAnchor.CanCollide = false

	local camAnchor = makeAnchoredPart(
		"StageCameraAnchor",
		Vector3.new(1, 1, 1),
		CFrame.lookAt(Vector3.new(0, 9.2, -20.5), Vector3.new(0, 5.6, -38)),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		anchors
	)
	camAnchor.Transparency = 1
	camAnchor.CanCollide = false

	-- Physical Interactive Lobby Stands (Left & Right of Spawn!)
	buildInteractiveStand(
		world,
		"MythicLuckStand",
		Vector3.new(-22, 0.45, 58),
		Color3.fromRGB(178, 72, 255),
		"🍀 2x MYTHIC LUCK\n(149 R$ • VIEW ODDS)",
		"Inspect Odds / 2x Luck",
		function(plr)
			Remotes.GetEvent("OpenClientModal"):FireClient(plr, { Modal = "Odds" })
			if
				not ComplianceAndAnalytics.ArePaidRandomItemsRestricted(plr)
				and GameConfig.GAMEPASSES.MythicLuck2x.Id ~= 0
			then
				MarketplaceService:PromptGamePassPurchase(plr, GameConfig.GAMEPASSES.MythicLuck2x.Id)
			end
		end
	)

	buildInteractiveStand(
		world,
		"SetupShopStand",
		Vector3.new(22, 0.45, 58),
		Color3.fromRGB(255, 82, 148),
		"🪑 STREAMER SETUP SHOP\n(CHAIRS & FLEX TITLES)",
		"Open Cash Shop",
		function(plr)
			Remotes.GetEvent("OpenClientModal"):FireClient(plr, { Modal = "Shop" })
		end
	)

	buildInteractiveStand(
		world,
		"ClipItStand",
		Vector3.new(-38, 0.45, 58),
		Color3.fromRGB(52, 212, 255),
		"📸 CLIP-IT BAZOOKA\n(CAUGHT IN 4K • 199 R$)",
		"Test / Unlock Clip-It",
		function(plr)
			if GameConfig.GAMEPASSES.ClipItBazooka.Id ~= 0 then
				MarketplaceService:PromptGamePassPurchase(plr, GameConfig.GAMEPASSES.ClipItBazooka.Id)
			else
				DataService.SetPassOwned(plr, "ClipItBazooka", true)
				Remotes.GetEvent("ToastNotification"):FireClient(plr, {
					Message = "📸 Studio Test: Unlocked Clip-It Bazooka! Respawn or check Backpack!",
				})
			end
		end
	)

	-- MatchTables: 6x 1v1 + 3x 4-Player FFA
	local tablesFolder = Workspace:FindFirstChild("MatchTables") or Instance.new("Folder")
	tablesFolder.Name = "MatchTables"
	tablesFolder.Parent = Workspace

	local pos1v1 = {
		Vector3.new(-30, 0.45, 20),
		Vector3.new(-30, 0.45, 2),
		Vector3.new(-30, 0.45, -16),
		Vector3.new(30, 0.45, 20),
		Vector3.new(30, 0.45, 2),
		Vector3.new(30, 0.45, -16),
	}
	for idx, p in ipairs(pos1v1) do
		buildTableModel(
			tablesFolder,
			"Table_1v1_" .. tostring(idx),
			p,
			2,
			Color3.fromRGB(158, 98, 54),
			Color3.fromRGB(48, 214, 112)
		)
	end

	local pos4P = {
		Vector3.new(-24, 0.45, 40),
		Vector3.new(24, 0.45, 40),
		Vector3.new(0, 0.45, 14),
	}
	for idx, p in ipairs(pos4P) do
		buildTableModel(
			tablesFolder,
			"Table_4P_" .. tostring(idx),
			p,
			4,
			Color3.fromRGB(78, 54, 128),
			Color3.fromRGB(92, 152, 255)
		)
	end

	-- Golden Staircase + Furnished Pro Rooftop Penthouse Studio
	for step = 1, 14 do
		makeAnchoredPart(
			"GoldStep_" .. tostring(step),
			Vector3.new(8.5, 1.2, 2.6),
			CFrame.new(54 + step * 2.0, step * 1.8, 0),
			Color3.fromRGB(255, 204, 52),
			Enum.Material.Neon,
			world
		)
	end

	makeAnchoredPart(
		"ProRooftopDeck",
		Vector3.new(48, 2, 56),
		CFrame.new(105, 25.2, 0),
		Color3.fromRGB(24, 22, 42),
		Enum.Material.Glass,
		world
	)
	makeAnchoredPart(
		"ProRooftopTrim",
		Vector3.new(49, 0.6, 57),
		CFrame.new(105, 26.1, 0),
		Color3.fromRGB(255, 210, 56),
		Enum.Material.Neon,
		world
	)
	buildProPenthouseProps(world)

	local gate = makeAnchoredPart(
		"ProRooftopGate",
		Vector3.new(1.2, 12, 10.5),
		CFrame.new(82, 31, 0),
		Color3.fromRGB(255, 198, 42),
		Enum.Material.ForceField,
		Workspace
	)
	addSign(gate, Enum.NormalId.Left, "👑 PRO ROOFTOP VIP\n10 WINS or 250 TROPHIES", Color3.fromRGB(255, 232, 96))

	gate.Touched:Connect(function(hit)
		local plr = Players:GetPlayerFromCharacter(hit.Parent)
		if not plr or not plr.Character then
			return
		end
		local profile = DataService.GetProfile(plr)
		if not profile then
			return
		end
		local unlocked = (profile.Wins >= GameConfig.REWARDS.ProRooftopMinWins)
			or (profile.Trophies >= GameConfig.REWARDS.ProRooftopMinTrophies)
			or DataService.HasPass(plr, "ProRooftopVIP")

		local hrp = plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if unlocked then
			if hrp and hrp.Position.X < 84 then
				hrp.CFrame = CFrame.new(90, 29, 0)
			end
		else
			if hrp then
				hrp.CFrame = CFrame.new(75, 24, 0)
			end
			Remotes.GetEvent("ToastNotification"):FireClient(plr, {
				Message = "🔒 Unlock Pro Studio at 10 Wins / 250 Trophies (or 99 R$ VIP Pass)!",
			})
			if GameConfig.GAMEPASSES.ProRooftopVIP.Id ~= 0 then
				MarketplaceService:PromptGamePassPurchase(plr, GameConfig.GAMEPASSES.ProRooftopVIP.Id)
			end
		end
	end)

	buildTableModel(
		tablesFolder,
		"Table_VIP_Pro_1",
		Vector3.new(100, 26.2, -12),
		2,
		Color3.fromRGB(235, 182, 38),
		Color3.fromRGB(255, 218, 68)
	)
	buildTableModel(
		tablesFolder,
		"Table_VIP_Pro_4P",
		Vector3.new(100, 26.2, 12),
		4,
		Color3.fromRGB(235, 182, 38),
		Color3.fromRGB(255, 218, 68)
	)

	-- Live Server Top Streamers Leaderboard
	local lbBoard = makeAnchoredPart(
		"LiveLeaderboard",
		Vector3.new(16, 12, 1.2),
		CFrame.new(40, 6.5, -45),
		Color3.fromRGB(18, 24, 40),
		Enum.Material.SmoothPlastic,
		world
	)
	local lbSg = Instance.new("SurfaceGui")
	lbSg.Face = Enum.NormalId.Front
	lbSg.Parent = lbBoard
	local lbText = Instance.new("TextLabel")
	lbText.Size = UDim2.new(1, -24, 1, -24)
	lbText.Position = UDim2.new(0, 12, 0, 12)
	lbText.BackgroundTransparency = 1
	lbText.TextColor3 = Color3.fromRGB(255, 232, 98)
	lbText.Font = Enum.Font.GothamBlack
	lbText.TextScaled = true
	lbText.TextYAlignment = Enum.TextYAlignment.Top
	lbText.Text = "🏆 SERVER TOP STREAMERS\nLoading..."
	lbText.Parent = lbSg

	task.spawn(function()
		while true do
			local rows = { "🏆 SERVER TOP STREAMERS", "------------------------" }
			local list = {}
			for _, plr in ipairs(Players:GetPlayers()) do
				local prof = DataService.GetProfile(plr)
				if prof then
					table.insert(
						list,
						{ Name = plr.DisplayName, Wins = prof.Wins, Streak = prof.WinStreak, Trophies = prof.Trophies }
					)
				end
			end
			table.sort(list, function(a, b)
				if a.Wins ~= b.Wins then
					return a.Wins > b.Wins
				end
				return a.Trophies > b.Trophies
			end)
			for idx = 1, math.min(5, #list) do
				local r = list[idx]
				table.insert(rows, string.format("#%d %s — %dW (🔥%d)", idx, r.Name, r.Wins, r.Streak))
			end
			if #list == 0 then
				table.insert(rows, "Sit at any table to claim #1!")
			end
			lbText.Text = table.concat(rows, "\n")
			task.wait(4)
		end
	end)

	setupOptInBoxingRing(world)
end

return WorldBuilderService
