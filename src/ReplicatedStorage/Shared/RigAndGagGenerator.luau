--!strict
-- Procedural 3D Blocky Streamer Rig Builder (75 Streamers) + Motor6D / Particle VFX Showdown Gag Animator.
-- Guarantees all 75 streamers and all 12 category win/lose gags render & animate out of the box in Studio
-- with ZERO external Animation Asset permission errors (while still supporting custom models/anims if added!).

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(script.Parent.GameConfig)
local StreamerPublicConfig = require(script.Parent.StreamerPublicConfig)

local RigAndGagGenerator = {}

local SKIN_TONES = {
	Color3.fromRGB(255, 214, 176),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(198, 138, 96),
	Color3.fromRGB(141, 90, 58),
	Color3.fromRGB(102, 63, 41),
	Color3.fromRGB(245, 205, 48), -- Classic Roblox yellow
}

local PLATFORM_SHIRT_PALETTE = {
	Twich = Color3.fromRGB(145, 70, 255),
	Kickoff = Color3.fromRGB(56, 224, 78),
	BloxTube = Color3.fromRGB(235, 52, 64),
	Shorts = Color3.fromRGB(255, 118, 42),
}

local function makePart(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.Anchored = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function makeMotor(name: string, part0: BasePart, part1: BasePart, c0: CFrame, c1: CFrame): Motor6D
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = part0
	m.Part1 = part1
	m.C0 = c0
	m.C1 = c1
	m.Parent = part0
	return m
end

local function addSignatureProp(model: Model, head: Part, torso: Part, streamerId: string, rarity: GameConfig.RarityKey)
	local num = tonumber(string.sub(streamerId, 5)) or 1

	-- Special recognizable visual parodies for flagship streamers!
	if streamerId == "STR_015" or streamerId == "STR_075" then
		-- QuesoOh / Galactic QuesoOh: Giant Nacho Cheese Hoodie Block!
		torso.Size = Vector3.new(3.2, 2.4, 2.2)
		torso.Color = if streamerId == "STR_075" then Color3.fromRGB(120, 52, 255) else Color3.fromRGB(255, 176, 28)
		head.Color = Color3.fromRGB(255, 204, 52)
	elseif streamerId == "STR_001" then
		-- IShowBark: Dog ears + red jersey
		torso.Color = Color3.fromRGB(220, 36, 48)
		for _, side in ipairs({ -0.45, 0.45 }) do
			local ear = makePart("DogEar", Vector3.new(0.35, 0.55, 0.35), Color3.fromRGB(115, 72, 42), model)
			makeMotor("EarWeld", head, ear, CFrame.new(side, 0.72, 0), CFrame.new())
		end
	elseif streamerId == "STR_028" or streamerId == "STR_074" then
		-- Mr. Feast / 1B Gold Mr. Feast: Cyan/Gold Mogul Crown
		torso.Color = if streamerId == "STR_074" then Color3.fromRGB(255, 212, 52) else Color3.fromRGB(36, 182, 255)
		local crown = makePart("FeastCrown", Vector3.new(1.3, 0.55, 1.3), Color3.fromRGB(255, 214, 44), model)
		crown.Material = Enum.Material.Neon
		makeMotor("CrownWeld", head, crown, CFrame.new(0, 0.8, 0), CFrame.new())
	elseif streamerId == "STR_040" then
		-- Flamingoo: Bright Pink Flamingo Hat
		local hat = makePart("FlamingoHat", Vector3.new(1.35, 0.65, 1.35), Color3.fromRGB(255, 96, 178), model)
		makeMotor("HatWeld", head, hat, CFrame.new(0, 0.78, 0), CFrame.new())
	elseif streamerId == "STR_057" then
		-- TechnoCrown: Royal Gold Crown + Red Cape
		local crown = makePart("RoyalCrown", Vector3.new(1.3, 0.5, 1.3), Color3.fromRGB(255, 215, 40), model)
		makeMotor("CrownWeld", head, crown, CFrame.new(0, 0.78, 0), CFrame.new())
		local cape = makePart("RoyalCape", Vector3.new(2.1, 2.3, 0.2), Color3.fromRGB(198, 28, 42), model)
		makeMotor("CapeWeld", torso, cape, CFrame.new(0, -0.1, 0.62), CFrame.new())
	else
		-- Procedural Streamer Headset / Shades / Cap across all 75 rigs
		if num % 3 == 0 then
			-- RGB Streamer Headset
			local band = makePart("HeadsetBand", Vector3.new(1.35, 0.2, 0.35), Color3.fromRGB(32, 36, 48), model)
			makeMotor("BandWeld", head, band, CFrame.new(0, 0.68, 0), CFrame.new())
			for _, side in ipairs({ -0.68, 0.68 }) do
				local cup = makePart("EarCup", Vector3.new(0.25, 0.55, 0.55), (GameConfig.RARITY_COLORS :: any)[rarity], model)
				cup.Material = Enum.Material.Neon
				makeMotor("CupWeld", head, cup, CFrame.new(side, 0.1, 0), CFrame.new())
			end
		elseif num % 3 == 1 then
			-- Clout Shades
			local shades = makePart("CloutShades", Vector3.new(1.22, 0.32, 0.2), Color3.fromRGB(18, 20, 28), model)
			makeMotor("ShadesWeld", head, shades, CFrame.new(0, 0.12, -0.55), CFrame.new())
		else
			-- Backwards Streamer Cap
			local cap = makePart("StreamerCap", Vector3.new(1.28, 0.42, 1.45), (GameConfig.RARITY_COLORS :: any)[rarity], model)
			makeMotor("CapWeld", head, cap, CFrame.new(0, 0.62, 0.12), CFrame.new())
		end
	end
end

function RigAndGagGenerator.BuildRigModel(info: StreamerPublicConfig.StreamerPublicInfo): Model
	local model = Instance.new("Model")
	model.Name = info.Id

	local num = tonumber(string.sub(info.Id, 5)) or 1
	local skin = SKIN_TONES[((num - 1) % #SKIN_TONES) + 1]
	local shirtColor = (PLATFORM_SHIRT_PALETTE :: any)[info.Platform] or Color3.fromRGB(80, 130, 240)
	local pantsColor = Color3.fromRGB(34, 40, 56)

	local hrp = makePart("HumanoidRootPart", Vector3.new(2, 2, 1), skin, model)
	hrp.Transparency = 1
	hrp.Anchored = true

	local torso = makePart("Torso", Vector3.new(2, 2, 1), shirtColor, model)
	local head = makePart("Head", Vector3.new(1.2, 1.2, 1.2), skin, model)
	local rightArm = makePart("Right Arm", Vector3.new(1, 2, 1), skin, model)
	local leftArm = makePart("Left Arm", Vector3.new(1, 2, 1), skin, model)
	local rightLeg = makePart("Right Leg", Vector3.new(1, 2, 1), pantsColor, model)
	local leftLeg = makePart("Left Leg", Vector3.new(1, 2, 1), pantsColor, model)

	local face = Instance.new("Decal")
	face.Name = "face"
	face.Face = Enum.NormalId.Front
	face.Texture = "rbxasset://textures/face.png"
	face.Parent = head

	-- Standard blocky R6 Motor6D rig hierarchy so procedural C0 tweens & Humanoid animations both work
	makeMotor("RootJoint", hrp, torso, CFrame.new(0, 0, 0), CFrame.new(0, 0, 0))
	makeMotor("Neck", torso, head, CFrame.new(0, 1.5, 0), CFrame.new(0, -0.1, 0))
	makeMotor("Right Shoulder", torso, rightArm, CFrame.new(1.5, 0.5, 0), CFrame.new(0, 0.5, 0))
	makeMotor("Left Shoulder", torso, leftArm, CFrame.new(-1.5, 0.5, 0), CFrame.new(0, 0.5, 0))
	makeMotor("Right Hip", torso, rightLeg, CFrame.new(0.5, -1.0, 0), CFrame.new(0, 1.0, 0))
	makeMotor("Left Hip", torso, leftLeg, CFrame.new(-0.5, -1.0, 0), CFrame.new(0, 1.0, 0))

	addSignatureProp(model, head, torso, info.Id, info.Rarity)

	local hum = Instance.new("Humanoid")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.Parent = model
	Instance.new("Animator", hum)

	-- Rarity Aura Highlight for Epic+
	if info.Rarity ~= "Common" and info.Rarity ~= "Rare" then
		local hl = Instance.new("Highlight")
		hl.FillTransparency = 0.78
		hl.OutlineTransparency = 0.1
		hl.FillColor = (GameConfig.RARITY_COLORS :: any)[info.Rarity]
		hl.OutlineColor = (GameConfig.RARITY_COLORS :: any)[info.Rarity]
		hl.Parent = model
	end

	-- Overhead Streamer Nameplate
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 180, 0, 44)
	bb.StudsOffset = Vector3.new(0, 3.1, 0)
	bb.AlwaysOnTop = true
	bb.Parent = head

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = (GameConfig.RARITY_COLORS :: any)[info.Rarity] or Color3.new(1, 1, 1)
	lbl.TextStrokeTransparency = 0.15
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.Text = info.DisplayName .. "\n[" .. string.upper(info.Rarity) .. "]"
	lbl.Parent = bb

	model.PrimaryPart = hrp
	return model
end

function RigAndGagGenerator.EnsureAllRigsGenerated()
	local folder = ReplicatedStorage:FindFirstChild("StreamerRigs")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "StreamerRigs"
		folder.Parent = ReplicatedStorage
	end

	for id, info in pairs(StreamerPublicConfig.ROSTER) do
		if not folder:FindFirstChild(id) then
			local rig = RigAndGagGenerator.BuildRigModel(info)
			rig.Parent = folder
		end
	end
end

local function emitBurst(parentPart: BasePart, color: Color3, count: number, speedMax: number, rise: number)
	local att = Instance.new("Attachment")
	att.Parent = parentPart

	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(1, 0.0),
	})
	pe.Lifetime = NumberRange.new(0.55, 1.05)
	pe.Speed = NumberRange.new(speedMax * 0.45, speedMax)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Acceleration = Vector3.new(0, rise, 0)
	pe.Rate = 0
	pe.Parent = att
	pe:Emit(count)
end

-- Plays a punchy 1.4-second 3D gag + VFX sequence on a spawned cameo rig!
function RigAndGagGenerator.PlayCameoGag(rig: Model, category: GameConfig.StatKey, isWinner: boolean)
	local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	local torso = rig:FindFirstChild("Torso") :: BasePart?
	if not hrp or not torso then
		return
	end

	local rShoulder = torso:FindFirstChild("Right Shoulder") :: Motor6D?
	local lShoulder = torso:FindFirstChild("Left Shoulder") :: Motor6D?
	local rootJoint = hrp:FindFirstChild("RootJoint") :: Motor6D?
	local fastTween = TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

	if isWinner then
		-- Raise arms in victory + category-specific 3D VFX!
		if rShoulder then
			TweenService:Create(rShoulder, fastTween, { C0 = CFrame.new(1.5, 0.9, 0) * CFrame.Angles(math.rad(-145), 0, math.rad(18)) }):Play()
		end
		if lShoulder then
			TweenService:Create(lShoulder, fastTween, { C0 = CFrame.new(-1.5, 0.9, 0) * CFrame.Angles(math.rad(-145), 0, math.rad(-18)) }):Play()
		end
		if rootJoint then
			TweenService:Create(rootJoint, TweenInfo.new(0.32, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), {
				C0 = CFrame.new(0, 1.15, 0) * CFrame.Angles(0, math.rad(15), 0),
			}):Play()
		end

		if category == "Wealth" then
			-- Cash Cannon green bill rain!
			emitBurst(torso, Color3.fromRGB(68, 235, 98), 45, 22, -18)
		elseif category == "Drama" then
			-- Red "CANCELLED" Sky Lightning Bolt!
			local bolt = Instance.new("Part")
			bolt.Anchored = true
			bolt.CanCollide = false
			bolt.Material = Enum.Material.Neon
			bolt.Color = Color3.fromRGB(255, 42, 72)
			bolt.Size = Vector3.new(0.8, 24, 0.8)
			bolt.CFrame = hrp.CFrame * CFrame.new(0, 12, -5)
			bolt.Parent = Workspace
			Debris:AddItem(bolt, 0.45)
			emitBurst(torso, Color3.fromRGB(255, 58, 82), 40, 26, 8)
		elseif category == "Comedy" then
			-- Expanding Sonic Roast Shockwave Ring!
			local ring = Instance.new("Part")
			ring.Shape = Enum.PartType.Cylinder
			ring.Anchored = true
			ring.CanCollide = false
			ring.Material = Enum.Material.Neon
			ring.Color = Color3.fromRGB(255, 148, 42)
			ring.Size = Vector3.new(0.4, 2, 2)
			ring.CFrame = hrp.CFrame * CFrame.Angles(0, 0, math.rad(90))
			ring.Parent = Workspace
			TweenService:Create(ring, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.2, 22, 22),
				Transparency = 1,
			}):Play()
			Debris:AddItem(ring, 0.7)
		elseif category == "Popularity" then
			-- Golden Paparazzi Flashbulbs!
			emitBurst(torso, Color3.fromRGB(255, 232, 92), 50, 28, 4)
		elseif category == "Influence" then
			-- Cyan Chat Swarm!
			emitBurst(torso, Color3.fromRGB(72, 198, 255), 45, 24, 12)
		elseif category == "Grind" then
			-- Purple Subathon Overdrive Spin!
			emitBurst(torso, Color3.fromRGB(186, 98, 255), 45, 20, 16)
			if rootJoint then
				TweenService:Create(rootJoint, TweenInfo.new(0.7, Enum.EasingStyle.Linear), {
					C0 = CFrame.new(0, 1.2, 0) * CFrame.Angles(0, math.rad(360), 0),
				}):Play()
			end
		end
	else
		-- Funny Loser Knockback / Slump!
		if rootJoint then
			TweenService:Create(rootJoint, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				C0 = CFrame.new(0, -0.8, 1.8) * CFrame.Angles(math.rad(-68), math.rad(22), 0),
			}):Play()
		end
		emitBurst(torso, Color3.fromRGB(150, 155, 170), 16, 12, -10)
	end
end

return RigAndGagGenerator
