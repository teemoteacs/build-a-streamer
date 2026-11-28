--!strict
-- Dressed R15 Streamer Rig Loader + Procedural R15/R6 Keyframe & Beam/Particle VFX Gag Engine (v3.0).
-- Uses Players:CreateHumanoidModelFromUserId() on the server to pull REAL dressed Roblox character outfits
-- (hair, hats, faces, shirts, pants, accessories) for all 75 streamers, with instant offline fallback,
-- plus multi-segment Beam sky lightning, sparkle bursts, sonic rings, and 3D comic callouts!

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(script.Parent.GameConfig)
local StreamerPublicConfig = require(script.Parent.StreamerPublicConfig)

local RigAndGagGenerator = {}

local PLATFORM_SHIRT_PALETTE = {
	Twich = Color3.fromRGB(145, 70, 255),
	Kickoff = Color3.fromRGB(56, 224, 78),
	BloxTube = Color3.fromRGB(235, 52, 64),
	Shorts = Color3.fromRGB(255, 118, 42),
}

local SKIN_TONES = {
	Color3.fromRGB(255, 214, 176),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(198, 138, 96),
	Color3.fromRGB(141, 90, 58),
	Color3.fromRGB(245, 205, 48),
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

local function buildOfflineFallbackRig(info: StreamerPublicConfig.StreamerPublicInfo): Model
	local model = Instance.new("Model")
	model.Name = info.Id

	local num = tonumber(string.sub(info.Id, 5)) or 1
	local skin = SKIN_TONES[((num - 1) % #SKIN_TONES) + 1]
	local shirtColor = (PLATFORM_SHIRT_PALETTE :: any)[info.Platform] or Color3.fromRGB(80, 130, 240)

	local hrp = makePart("HumanoidRootPart", Vector3.new(2, 2, 1), skin, model)
	hrp.Transparency = 1
	hrp.Anchored = true

	local torso = makePart("Torso", Vector3.new(2, 2, 1), shirtColor, model)
	local head = makePart("Head", Vector3.new(1.2, 1.2, 1.2), skin, model)
	local rightArm = makePart("Right Arm", Vector3.new(1, 2, 1), skin, model)
	local leftArm = makePart("Left Arm", Vector3.new(1, 2, 1), skin, model)
	local rightLeg = makePart("Right Leg", Vector3.new(1, 2, 1), Color3.fromRGB(32, 38, 54), model)
	local leftLeg = makePart("Left Leg", Vector3.new(1, 2, 1), Color3.fromRGB(32, 38, 54), model)

	local face = Instance.new("Decal")
	face.Name = "face"
	face.Texture = "rbxasset://textures/face.png"
	face.Parent = head

	makeMotor("RootJoint", hrp, torso, CFrame.new(), CFrame.new())
	makeMotor("Neck", torso, head, CFrame.new(0, 1.5, 0), CFrame.new(0, -0.1, 0))
	makeMotor("Right Shoulder", torso, rightArm, CFrame.new(1.5, 0.5, 0), CFrame.new(0, 0.5, 0))
	makeMotor("Left Shoulder", torso, leftArm, CFrame.new(-1.5, 0.5, 0), CFrame.new(0, 0.5, 0))
	makeMotor("Right Hip", torso, rightLeg, CFrame.new(0.5, -1.0, 0), CFrame.new(0, 1.0, 0))
	makeMotor("Left Hip", torso, leftLeg, CFrame.new(-0.5, -1.0, 0), CFrame.new(0, 1.0, 0))

	local hum = Instance.new("Humanoid")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.Parent = model
	local animator = Instance.new("Animator")
	animator.Parent = hum
	model.PrimaryPart = hrp
	return model
end

local function decorateStreamerModel(model: Model, info: StreamerPublicConfig.StreamerPublicInfo)
	model.Name = info.Id
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.CanCollide = false
			if desc.Name ~= "HumanoidRootPart" then
				desc.Anchored = false
				desc.Massless = true
			else
				desc.Anchored = true
			end
		elseif desc:IsA("Script") or desc:IsA("LocalScript") then
			desc:Destroy()
		end
	end

	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = model:FindFirstChild("Head") :: BasePart?
	if hrp then
		model.PrimaryPart = hrp
	end

	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end

	-- Signature Parody Scale Mods (e.g., Galactic QuesoOh / QuesoOh wide titan build!)
	if (info.Id == "STR_015" or info.Id == "STR_075") and hum then
		local w = hum:FindFirstChild("BodyWidthScale") :: NumberValue?
		local d = hum:FindFirstChild("BodyDepthScale") :: NumberValue?
		if w then
			w.Value = 1.45
		end
		if d then
			d.Value = 1.35
		end
	end

	-- Rarity Highlight + Orbiting Magic Aura for Epic+ (from animation-vfx.md!)
	local rarityColor = (GameConfig.RARITY_COLORS :: any)[info.Rarity] or Color3.new(1, 1, 1)
	if info.Rarity ~= "Common" and info.Rarity ~= "Rare" then
		local hl = Instance.new("Highlight")
		hl.FillTransparency = 0.8
		hl.OutlineTransparency = 0.05
		hl.FillColor = rarityColor
		hl.OutlineColor = rarityColor
		hl.Parent = model

		if hrp and (info.Rarity == "Legendary" or info.Rarity == "Mythic" or info.Rarity == "Secret") then
			local aura = Instance.new("ParticleEmitter")
			aura.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			aura.Rate = 22
			aura.Lifetime = NumberRange.new(0.8, 1.4)
			aura.Speed = NumberRange.new(1.5, 3.5)
			aura.SpreadAngle = Vector2.new(180, 180)
			aura.Color = ColorSequence.new(rarityColor)
			aura.LightEmission = 1
			aura.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.35, 0.7),
				NumberSequenceKeypoint.new(1, 0),
			})
			aura.Parent = hrp
		end
	end

	if head then
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.new(0, 200, 0, 48)
		bb.StudsOffset = Vector3.new(0, 2.8, 0)
		bb.AlwaysOnTop = true
		bb.Parent = head

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, 0, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextColor3 = rarityColor
		lbl.TextStrokeTransparency = 0.1
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.Text = info.DisplayName .. "\n[" .. string.upper(info.Rarity) .. "]"
		lbl.Parent = bb
	end
end

function RigAndGagGenerator.BuildRigModel(info: StreamerPublicConfig.StreamerPublicInfo): Model
	-- Likeness guardrail: never clone a real creator's Roblox avatar unless explicitly re-enabled (it must stay off).
	if
		GameConfig.LIKENESS.UseRealAccountAvatars
		and RunService:IsServer()
		and info.RobloxUserId
		and info.RobloxUserId > 0
	then
		local ok, dressedModel = pcall(function()
			return Players:CreateHumanoidModelFromUserId(info.RobloxUserId)
		end)
		if ok and dressedModel and dressedModel:IsA("Model") then
			decorateStreamerModel(dressedModel, info)
			return dressedModel
		end
	end

	local fallback = buildOfflineFallbackRig(info)
	decorateStreamerModel(fallback, info)
	return fallback
end

function RigAndGagGenerator.EnsureAllRigsGenerated()
	local folder = ReplicatedStorage:FindFirstChild("StreamerRigs")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "StreamerRigs"
		folder.Parent = ReplicatedStorage
	end

	-- Load dressed Roblox outfits in parallel batches of 8 so all 75 finish in ~2-3 seconds!
	local ids = {}
	for id in pairs(StreamerPublicConfig.ROSTER) do
		table.insert(ids, id)
	end
	table.sort(ids)

	for idx, id in ipairs(ids) do
		if not folder:FindFirstChild(id) then
			local info = StreamerPublicConfig.ROSTER[id]
			task.spawn(function()
				if not folder:FindFirstChild(id) then
					local rig = RigAndGagGenerator.BuildRigModel(info)
					if not folder:FindFirstChild(id) then
						rig.Parent = folder
					else
						rig:Destroy()
					end
				end
			end)
			if idx % 8 == 0 then
				task.wait(0.25)
			end
		end
	end
end

local function emitSparkleBurst(parentPart: BasePart, color: Color3, count: number, speedMax: number, accelY: number)
	local att = Instance.new("Attachment")
	att.Parent = parentPart

	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.05),
		NumberSequenceKeypoint.new(1, 0.0),
	})
	pe.Lifetime = NumberRange.new(0.55, 1.1)
	pe.Speed = NumberRange.new(speedMax * 0.45, speedMax)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Acceleration = Vector3.new(0, accelY, 0)
	pe.Rate = 0
	pe.Parent = att
	pe:Emit(count)
end

local function spawnComicCallout(hrp: BasePart, text: string, color: Color3)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = hrp.CFrame * CFrame.new(0, 4.8, 0)
	p.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 240, 0, 64)
	bb.AlwaysOnTop = true
	bb.Parent = p

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = color
	lbl.TextStrokeTransparency = 0
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.Text = text
	lbl.Parent = bb

	TweenService:Create(p, TweenInfo.new(0.9, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		CFrame = p.CFrame * CFrame.new(0, 2.8, 0),
	}):Play()
	Debris:AddItem(p, 1.15)
end

-- Supports BOTH dressed R15 (UpperTorso/RightUpperArm/LeftUpperArm/LowerTorso) AND R6 rigs!
function RigAndGagGenerator.PlayCameoGag(rig: Model, category: GameConfig.StatKey, isWinner: boolean)
	local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	local body = (rig:FindFirstChild("UpperTorso") or rig:FindFirstChild("Torso")) :: BasePart?
	if not hrp or not body then
		return
	end

	-- Find shoulder/root motors across R15 or R6
	local rArmPart = rig:FindFirstChild("RightUpperArm") :: BasePart?
	local lArmPart = rig:FindFirstChild("LeftUpperArm") :: BasePart?
	local lowerTorso = rig:FindFirstChild("LowerTorso") :: BasePart?

	local rShoulder = (
		if rArmPart then rArmPart:FindFirstChild("RightShoulder") else body:FindFirstChild("Right Shoulder")
	) :: Motor6D?
	local lShoulder = (
		if lArmPart then lArmPart:FindFirstChild("LeftShoulder") else body:FindFirstChild("Left Shoulder")
	) :: Motor6D?
	local rootMotor = (
		if lowerTorso then lowerTorso:FindFirstChild("Root") else hrp:FindFirstChild("RootJoint")
	) :: Motor6D?

	local fastBack = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

	if isWinner then
		if rShoulder then
			TweenService
				:Create(rShoulder, fastBack, { C0 = rShoulder.C0 * CFrame.Angles(math.rad(135), 0, math.rad(18)) })
				:Play()
		end
		if lShoulder then
			TweenService
				:Create(lShoulder, fastBack, { C0 = lShoulder.C0 * CFrame.Angles(math.rad(135), 0, math.rad(-18)) })
				:Play()
		end
		if rootMotor then
			TweenService:Create(rootMotor, TweenInfo.new(0.32, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), {
				C0 = rootMotor.C0 * CFrame.new(0, 0.9, 0),
			}):Play()
		end

		if category == "Wealth" then
			emitSparkleBurst(body, Color3.fromRGB(68, 245, 108), 55, 24, -18)
			spawnComicCallout(hrp, "💵 SPONSOR RAIN!", Color3.fromRGB(82, 255, 118))
		elseif category == "Drama" then
			-- Multi-segment curved Beam Sky Lightning Strike (from animation-vfx.md)!
			local skyPart = Instance.new("Part")
			skyPart.Anchored = true
			skyPart.CanCollide = false
			skyPart.Transparency = 1
			skyPart.CFrame = hrp.CFrame * CFrame.new(9.6, 22, 0) -- Above opponent anchor
			skyPart.Parent = Workspace

			local targetPart = Instance.new("Part")
			targetPart.Anchored = true
			targetPart.CanCollide = false
			targetPart.Transparency = 1
			targetPart.CFrame = hrp.CFrame * CFrame.new(9.6, 0, 0)
			targetPart.Parent = Workspace

			local att0 = Instance.new("Attachment")
			att0.Parent = skyPart
			local att1 = Instance.new("Attachment")
			att1.Parent = targetPart
			local beam = Instance.new("Beam")
			beam.Attachment0 = att0
			beam.Attachment1 = att1
			beam.Width0 = 2.2
			beam.Width1 = 0.8
			beam.Color = ColorSequence.new(Color3.fromRGB(255, 48, 78))
			beam.LightEmission = 1
			beam.FaceCamera = true
			beam.Segments = 18
			beam.CurveSize0 = 3.5
			beam.CurveSize1 = -3.5
			beam.Parent = skyPart

			Debris:AddItem(skyPart, 0.55)
			Debris:AddItem(targetPart, 0.55)
			emitSparkleBurst(body, Color3.fromRGB(255, 58, 86), 45, 26, 8)
			spawnComicCallout(hrp, "🚨 CANCELLED! ⚡", Color3.fromRGB(255, 68, 92))
		elseif category == "Comedy" then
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
				Size = Vector3.new(0.2, 24, 24),
				Transparency = 1,
			}):Play()
			Debris:AddItem(ring, 0.7)
			spawnComicCallout(hrp, "🎤 MIC DROP ROAST!", Color3.fromRGB(255, 168, 52))
		elseif category == "Popularity" then
			emitSparkleBurst(body, Color3.fromRGB(255, 232, 92), 60, 28, 6)
			spawnComicCallout(hrp, "👑 VIRAL CLOUT!", Color3.fromRGB(255, 224, 68))
		elseif category == "Influence" then
			emitSparkleBurst(body, Color3.fromRGB(72, 198, 255), 55, 25, 14)
			spawnComicCallout(hrp, "💬 W IN THE CHAT!", Color3.fromRGB(82, 212, 255))
		elseif category == "Grind" then
			emitSparkleBurst(body, Color3.fromRGB(186, 98, 255), 55, 22, 16)
			spawnComicCallout(hrp, "🎧 24/7 SUBATHON!", Color3.fromRGB(198, 118, 255))
			TweenService:Create(hrp, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = hrp.CFrame * CFrame.Angles(0, math.rad(360), 0),
			}):Play()
		end
	else
		-- Funny Loser Knockback Tumble!
		TweenService:Create(hrp, TweenInfo.new(0.48, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			CFrame = hrp.CFrame * CFrame.new(0, -0.6, 3.2) * CFrame.Angles(math.rad(-58), math.rad(24), 0),
		}):Play()
		emitSparkleBurst(body, Color3.fromRGB(150, 155, 175), 18, 12, -12)
	end
end

return RigAndGagGenerator
