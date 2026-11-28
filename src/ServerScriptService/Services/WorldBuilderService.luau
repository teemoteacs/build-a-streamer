--!strict
-- Procedural 3D Creator Plaza World Builder for BUILD A STREAMER.
-- Constructs a complete, playable, mobile-light (<400 parts) Roblox map out of the box:
-- - Classic Green/Slate Stud Creator Plaza + Festival Pillars + Atmosphere/Bloom
-- - Center LIVE SHOWDOWN STAGE (Workspace.StageRigAnchors + StageCameraAnchor)
-- - 6x 1v1 Match Tables & 3x 4-Player FFA Tables with working Seats & ProximityPrompts
-- - Golden Staircase + Elevated 10-Win / 250-Trophy Pro Rooftop VIP Studio + Gate
-- - Live Top Wins Leaderboard Monument, 2x Luck / Clip-It Pedestals, Cash Shop Kiosk
-- - Opt-In Corner Stream-Snipe Boxing Ring (equips Knockback Foam Mic inside ring only!)

local Lighting = game:GetService("Lighting")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RigAndGagGenerator = require(ReplicatedStorage.Shared.RigAndGagGenerator)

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
	p.TopSurface = Enum.SurfaceType.Studs
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function addSign(part: BasePart, face: Enum.NormalId, text: string, textColor: Color3)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 32
	sg.Parent = part

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -16, 1, -16)
	lbl.Position = UDim2.new(0, 8, 0, 8)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = textColor
	lbl.TextStrokeTransparency = 0.2
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.Text = text
	lbl.Parent = sg
end

local function buildTableModel(
	parent: Folder,
	tableId: string,
	centerPos: Vector3,
	maxSeats: number,
	tableColor: Color3
)
	local model = Instance.new("Model")
	model.Name = tableId
	model:SetAttribute("MaxSeats", maxSeats)
	model.Parent = parent

	local topSize = if maxSeats == 2 then Vector3.new(7, 0.8, 5) else Vector3.new(8.5, 0.8, 8.5)
	local tabletop = makeAnchoredPart(
		"TableTop",
		topSize,
		CFrame.new(centerPos + Vector3.new(0, 2.8, 0)),
		tableColor,
		Enum.Material.WoodPlanks,
		model
	)
	makeAnchoredPart(
		"Pedestal",
		Vector3.new(2.2, 2.6, 2.2),
		CFrame.new(centerPos + Vector3.new(0, 1.3, 0)),
		Color3.fromRGB(48, 54, 72),
		Enum.Material.Metal,
		model
	)

	-- Neon Card Pad on top of table
	local pad = makeAnchoredPart(
		"HoloPad",
		Vector3.new(topSize.X - 1.6, 0.12, topSize.Z - 1.6),
		CFrame.new(centerPos + Vector3.new(0, 3.26, 0)),
		if maxSeats == 2 then Color3.fromRGB(52, 186, 255) else Color3.fromRGB(168, 84, 255),
		Enum.Material.Neon,
		model
	)
	pad.Transparency = 0.35

	-- ProximityPrompt for easy mobile/PC tap-to-join!
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = if maxSeats == 2 then "Sit & Draft (1v1)" else "Join 4-Player FFA"
	prompt.ObjectText = tableId
	prompt.MaxActivationDistance = 12
	prompt.HoldDuration = 0
	prompt.Parent = tabletop

	prompt.Triggered:Connect(function(player)
		DraftAndTableService.SeatPlayer(player, tableId, false)
	end)

	-- Floating Table Mode Label
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 170, 0, 42)
	bb.StudsOffset = Vector3.new(0, 4.6, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 85
	bb.Parent = tabletop

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Size = UDim2.new(1, 0, 1, 0)
	statusLbl.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
	statusLbl.BackgroundTransparency = 0.2
	statusLbl.TextColor3 = Color3.new(1, 1, 1)
	statusLbl.Font = Enum.Font.GothamBlack
	statusLbl.TextSize = 14
	statusLbl.Text = if maxSeats == 2 then "⚔️ 1v1 TABLE" else "👑 4-PLAYER FFA"
	statusLbl.Parent = bb
	local crn = Instance.new("UICorner")
	crn.CornerRadius = UDim.new(0, 8)
	crn.Parent = statusLbl

	-- Gaming Chair Seats facing center of table
	local offsets = if maxSeats == 2
		then { Vector3.new(-5.2, 1.8, 0), Vector3.new(5.2, 1.8, 0) }
		else {
			Vector3.new(-6.0, 1.8, 0),
			Vector3.new(6.0, 1.8, 0),
			Vector3.new(0, 1.8, -6.0),
			Vector3.new(0, 1.8, 6.0),
		}

	for idx, offset in ipairs(offsets) do
		local seatPos = centerPos + offset
		local seat = Instance.new("Seat")
		seat.Name = "Seat_" .. tostring(idx)
		seat.Anchored = true
		seat.Size = Vector3.new(2.4, 0.7, 2.4)
		seat.Color = Color3.fromRGB(30, 35, 52)
		seat.Material = Enum.Material.SmoothPlastic
		seat.CFrame = CFrame.lookAt(seatPos, Vector3.new(centerPos.X, seatPos.Y, centerPos.Z))
		seat.Parent = model

		makeAnchoredPart(
			"ChairBack_" .. tostring(idx),
			Vector3.new(2.4, 2.8, 0.5),
			seat.CFrame * CFrame.new(0, 1.5, 1.05),
			if maxSeats == 2 then Color3.fromRGB(42, 188, 96) else Color3.fromRGB(82, 135, 255),
			Enum.Material.SmoothPlastic,
			model
		)

		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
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

local function setupOptInBoxingRing(worldFolder: Folder)
	local ringCenter = Vector3.new(-68, 0.5, -52)
	local mat = makeAnchoredPart(
		"StreamSnipeRing",
		Vector3.new(28, 1, 28),
		CFrame.new(ringCenter),
		Color3.fromRGB(195, 42, 68),
		Enum.Material.SmoothPlastic,
		worldFolder
	)
	addSign(mat, Enum.NormalId.Top, "🥊 STREAM-SNIPE RING\n(OPT-IN KNOCKBACK ZONE)", Color3.new(1, 1, 1))

	for _, cornerOffset in ipairs({
		Vector3.new(-13.5, 3, -13.5),
		Vector3.new(13.5, 3, -13.5),
		Vector3.new(-13.5, 3, 13.5),
		Vector3.new(13.5, 3, 13.5),
	}) do
		makeAnchoredPart("RingPost", Vector3.new(1.2, 6, 1.2), CFrame.new(ringCenter + cornerOffset), Color3.fromRGB(255, 212, 48), Enum.Material.Neon, worldFolder)
	end

	-- Periodic zone check: grants safe Foam Mic Bopper ONLY while inside the 28x28 ring!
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
	-- 1. Generate all 75 procedural 3D streamer rigs in ReplicatedStorage.StreamerRigs
	RigAndGagGenerator.EnsureAllRigsGenerated()

	-- 2. Lighting polish
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atm = Instance.new("Atmosphere")
		atm.Density = 0.26
		atm.Color = Color3.fromRGB(198, 224, 255)
		atm.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.45
		bloom.Size = 22
		bloom.Threshold = 1.15
		bloom.Parent = Lighting
	end

	-- Remove default grey Studio Baseplate if present so our Creator Plaza shines cleanly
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

	-- Classic Vibrant Green Stud Ground + Center Slate Plaza
	makeAnchoredPart("MainGrassStuds", Vector3.new(260, 4, 260), CFrame.new(0, -2, 0), Color3.fromRGB(68, 178, 82), Enum.Material.Plastic, world)
	makeAnchoredPart("CenterTilePlaza", Vector3.new(136, 0.4, 136), CFrame.new(0, 0.2, 0), Color3.fromRGB(36, 44, 66), Enum.Material.SmoothPlastic, world)

	-- Spawn Pad
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "PlazaSpawn"
	spawnLoc.Anchored = true
	spawnLoc.Size = Vector3.new(14, 0.8, 14)
	spawnLoc.CFrame = CFrame.new(0, 0.6, 48)
	spawnLoc.Color = Color3.fromRGB(58, 204, 255)
	spawnLoc.Material = Enum.Material.Neon
	spawnLoc.Neutral = true
	spawnLoc.TopSurface = Enum.SurfaceType.Smooth
	spawnLoc.Parent = world

	-- Colorful Festival Pillars (matching the vibrant background vibe of top table-RNG hits)
	local pillarColors = {
		Color3.fromRGB(255, 132, 42),
		Color3.fromRGB(255, 214, 48),
		Color3.fromRGB(56, 214, 98),
		Color3.fromRGB(72, 162, 255),
		Color3.fromRGB(168, 82, 255),
		Color3.fromRGB(255, 62, 108),
	}
	for i = 1, 6 do
		local angle = (i / 6) * math.pi * 2
		local px = math.cos(angle) * 78
		local pz = math.sin(angle) * 78
		makeAnchoredPart(
			"FestivalPillar_" .. tostring(i),
			Vector3.new(6, 32, 6),
			CFrame.new(px, 16, pz),
			pillarColors[i],
			Enum.Material.SmoothPlastic,
			world
		)
	end

	-- Center LIVE SHOWDOWN STAGE + StageRigAnchors
	makeAnchoredPart("ShowdownStage", Vector3.new(26, 2.2, 18), CFrame.new(0, 1.1, -36), Color3.fromRGB(24, 28, 44), Enum.Material.SmoothPlastic, world)
	makeAnchoredPart("StageNeonTrim", Vector3.new(26.6, 0.4, 18.6), CFrame.new(0, 2.15, -36), Color3.fromRGB(255, 64, 196), Enum.Material.Neon, world)
	local jumbo = makeAnchoredPart("StageJumbotron", Vector3.new(24, 8, 1.2), CFrame.new(0, 10, -44.5), Color3.fromRGB(16, 20, 32), Enum.Material.SmoothPlastic, world)
	addSign(jumbo, Enum.NormalId.Front, "🎬 BUILD A STREAMER\nLIVE 3D SHOWDOWN STAGE", Color3.fromRGB(255, 218, 68))

	local anchors = Workspace:FindFirstChild("StageRigAnchors") or Instance.new("Folder")
	anchors.Name = "StageRigAnchors"
	anchors.Parent = Workspace

	local winAnchor = makeAnchoredPart("WinnerAnchor", Vector3.new(1, 1, 1), CFrame.lookAt(Vector3.new(-4.8, 5.2, -36), Vector3.new(4.8, 5.2, -36)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, anchors)
	winAnchor.Transparency = 1
	winAnchor.CanCollide = false

	local loseAnchor = makeAnchoredPart("LoserAnchor", Vector3.new(1, 1, 1), CFrame.lookAt(Vector3.new(4.8, 5.2, -36), Vector3.new(-4.8, 5.2, -36)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, anchors)
	loseAnchor.Transparency = 1
	loseAnchor.CanCollide = false

	local camAnchor = makeAnchoredPart("StageCameraAnchor", Vector3.new(1, 1, 1), CFrame.lookAt(Vector3.new(0, 8.8, -19.5), Vector3.new(0, 5.4, -36)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, anchors)
	camAnchor.Transparency = 1
	camAnchor.CanCollide = false

	-- MatchTables Folder: 6x 1v1 Tables + 3x 4-Player FFA Tables
	local tablesFolder = Workspace:FindFirstChild("MatchTables") or Instance.new("Folder")
	tablesFolder.Name = "MatchTables"
	tablesFolder.Parent = Workspace

	local pos1v1 = {
		Vector3.new(-28, 0.4, 18),
		Vector3.new(-28, 0.4, 0),
		Vector3.new(-28, 0.4, -18),
		Vector3.new(28, 0.4, 18),
		Vector3.new(28, 0.4, 0),
		Vector3.new(28, 0.4, -18),
	}
	for idx, p in ipairs(pos1v1) do
		buildTableModel(tablesFolder, "Table_1v1_" .. tostring(idx), p, 2, Color3.fromRGB(162, 102, 56))
	end

	local pos4P = {
		Vector3.new(-24, 0.4, 42),
		Vector3.new(24, 0.4, 42),
		Vector3.new(0, 0.4, 14),
	}
	for idx, p in ipairs(pos4P) do
		buildTableModel(tablesFolder, "Table_4P_" .. tostring(idx), p, 4, Color3.fromRGB(88, 62, 138))
	end

	-- Golden Staircase + Elevated 10-Win / 250-Trophy Pro Rooftop VIP Studio (East Side)
	for step = 1, 14 do
		makeAnchoredPart(
			"GoldStep_" .. tostring(step),
			Vector3.new(8, 1.2, 2.6),
			CFrame.new(54 + step * 2.0, step * 1.8, 0),
			Color3.fromRGB(255, 204, 52),
			Enum.Material.Neon,
			world
		)
	end

	makeAnchoredPart("ProRooftopDeck", Vector3.new(46, 2, 52), CFrame.new(104, 25.2, 0), Color3.fromRGB(28, 24, 46), Enum.Material.Glass, world)
	makeAnchoredPart("ProRooftopTrim", Vector3.new(47, 0.6, 53), CFrame.new(104, 26.1, 0), Color3.fromRGB(255, 210, 56), Enum.Material.Neon, world)

	local gate = makeAnchoredPart("ProRooftopGate", Vector3.new(1.2, 12, 10), CFrame.new(82, 31, 0), Color3.fromRGB(255, 198, 42), Enum.Material.ForceField, Workspace)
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

	-- VIP Pro Table on the Rooftop!
	buildTableModel(tablesFolder, "Table_VIP_Pro_1", Vector3.new(104, 26.2, -8), 2, Color3.fromRGB(235, 182, 38))
	buildTableModel(tablesFolder, "Table_VIP_Pro_4P", Vector3.new(104, 26.2, 12), 4, Color3.fromRGB(235, 182, 38))

	-- Live Server Top Wins & Streaks Leaderboard Monument
	local lbBoard = makeAnchoredPart("LiveLeaderboard", Vector3.new(16, 12, 1.2), CFrame.new(38, 6.5, -44), Color3.fromRGB(20, 26, 42), Enum.Material.SmoothPlastic, world)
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
					table.insert(list, { Name = plr.DisplayName, Wins = prof.Wins, Streak = prof.WinStreak, Trophies = prof.Trophies })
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

	-- Corner Opt-In Stream-Snipe Boxing Ring
	setupOptInBoxingRing(world)
end

return WorldBuilderService
