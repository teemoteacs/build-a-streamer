--!strict
-- Parody influencer rigs + procedural VFX gags.
-- The server dresses each character as an R15 avatar from CharacterOutfits (Roblox-made catalog items, body colours,
-- a procedural hand prop). The procedural blocky rig is the fallback. No real account avatars are ever loaded.
-- Gags: beam lightning, sparkle bursts, comic callouts.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CharacterOutfits = require(script.Parent.CharacterOutfits)
local GameConfig = require(script.Parent.GameConfig)
local StreamerPortraits = require(script.Parent.StreamerPortraits)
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

local HAIR_COLORS = {
	Color3.fromRGB(38, 28, 22),
	Color3.fromRGB(92, 58, 34),
	Color3.fromRGB(230, 196, 92),
	Color3.fromRGB(214, 74, 52),
	Color3.fromRGB(80, 160, 255),
	Color3.fromRGB(255, 120, 200),
	Color3.fromRGB(150, 255, 120),
	Color3.fromRGB(240, 240, 250),
}
local PANTS_COLORS = {
	Color3.fromRGB(32, 38, 54),
	Color3.fromRGB(60, 72, 110),
	Color3.fromRGB(40, 40, 40),
	Color3.fromRGB(120, 90, 60),
	Color3.fromRGB(230, 230, 236),
}
-- Signature accessory per archetype (rotates by id so neighbours differ).
local ACCESSORIES = {
	IRL = { "Cap", "Headphones", "Chain" },
	Variety = { "Headphones", "Glasses", "Beanie" },
	Challenge = { "Cap", "Crown", "Chain" },
	Roblox = { "Beanie", "Headphones", "Cap" },
	Comp = { "Headphones", "Visor", "Glasses" },
	VTuber = { "CatEars", "Halo", "Headphones" },
	Shorts = { "Glasses", "Cap", "Beanie" },
	Secret = { "Crown", "Halo", "Crown" },
}

local function idNumber(id: string): number
	return tonumber(string.sub(id, 5)) or 1
end

local function weldTo(part: BasePart, target: BasePart, offset: CFrame)
	part.CFrame = target.CFrame * offset
	-- Classic Weld (explicit C0) so it also solves inside ViewportFrame WorldModels (card portraits).
	local w = Instance.new("Weld")
	w.Part0 = target
	w.Part1 = part
	w.C0 = offset
	w.Parent = part
end

-- Hair + one signature accessory, all welded primitives (original look, no catalog items).
function RigAndGagGenerator.AddSignatureLook(
	model: Model,
	info: StreamerPublicConfig.StreamerPublicInfo,
	head: BasePart,
	torso: BasePart
)
	local n = idNumber(info.Id)
	local hairColor = HAIR_COLORS[((n * 3) % #HAIR_COLORS) + 1]
	local accent = (GameConfig.RARITY_COLORS :: any)[info.Rarity] or Color3.new(1, 1, 1)

	-- Hair: a slab on top + a fringe, size varies by id
	local hair = makePart("Hair", Vector3.new(1.3, 0.35 + (n % 3) * 0.12, 1.3), hairColor, model)
	weldTo(hair, head, CFrame.new(0, 0.62, 0.02))
	local fringe = makePart("Fringe", Vector3.new(1.3, 0.3, 0.2), hairColor, model)
	weldTo(fringe, head, CFrame.new(0, 0.42, -0.58))

	-- Shirt stripe in the rarity colour
	local stripe = makePart("ShirtStripe", Vector3.new(2.02, 0.35, 1.02), accent, model)
	stripe.Material = Enum.Material.Neon
	weldTo(stripe, torso, CFrame.new(0, 0.2, 0))

	local list = (ACCESSORIES :: any)[info.Bucket] or ACCESSORIES.IRL
	local kind = list[(n % #list) + 1]
	if kind == "Cap" then
		local cap = makePart("Cap", Vector3.new(1.32, 0.3, 1.32), accent, model)
		weldTo(cap, head, CFrame.new(0, 0.78, 0))
		local brim = makePart("Brim", Vector3.new(1.1, 0.1, 0.6), accent, model)
		weldTo(brim, head, CFrame.new(0, 0.66, -0.85))
	elseif kind == "Headphones" then
		local band = makePart("Band", Vector3.new(1.5, 0.18, 0.25), Color3.fromRGB(30, 30, 36), model)
		weldTo(band, head, CFrame.new(0, 0.85, 0))
		for _, side in ipairs({ -1, 1 }) do
			local cup = makePart("EarCup", Vector3.new(0.3, 0.6, 0.6), accent, model)
			weldTo(cup, head, CFrame.new(0.72 * side, 0.05, 0))
		end
	elseif kind == "Glasses" then
		local g = makePart("Glasses", Vector3.new(1.25, 0.25, 0.1), Color3.fromRGB(20, 20, 26), model)
		weldTo(g, head, CFrame.new(0, 0.12, -0.62))
	elseif kind == "Beanie" then
		local b = makePart("Beanie", Vector3.new(1.36, 0.55, 1.36), accent, model)
		weldTo(b, head, CFrame.new(0, 0.72, 0))
	elseif kind == "Crown" then
		local c = makePart("Crown", Vector3.new(1.1, 0.4, 1.1), Color3.fromRGB(255, 205, 50), model)
		c.Material = Enum.Material.Neon
		weldTo(c, head, CFrame.new(0, 1.0, 0))
	elseif kind == "Chain" then
		local c = makePart("Chain", Vector3.new(1.2, 0.18, 0.12), Color3.fromRGB(255, 205, 50), model)
		c.Material = Enum.Material.Metal
		weldTo(c, torso, CFrame.new(0, 0.6, -0.56))
	elseif kind == "Visor" then
		local v = makePart("Visor", Vector3.new(1.3, 0.12, 0.7), accent, model)
		weldTo(v, head, CFrame.new(0, 0.55, -0.6))
	elseif kind == "CatEars" then
		for _, side in ipairs({ -1, 1 }) do
			local ear = makePart("CatEar", Vector3.new(0.35, 0.45, 0.2), hairColor, model)
			weldTo(ear, head, CFrame.new(0.4 * side, 0.95, 0) * CFrame.Angles(0, 0, math.rad(-15 * side)))
		end
	elseif kind == "Halo" then
		local h = makePart("Halo", Vector3.new(1.2, 0.08, 1.2), Color3.fromRGB(255, 245, 160), model)
		h.Material = Enum.Material.Neon
		weldTo(h, head, CFrame.new(0, 1.3, 0))
	end

	-- Pants vary too
	local pants = PANTS_COLORS[(n % #PANTS_COLORS) + 1]
	for _, legName in ipairs({ "Right Leg", "Left Leg" }) do
		local leg = model:FindFirstChild(legName) :: BasePart?
		if leg then
			leg.Color = pants
		end
	end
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

	RigAndGagGenerator.AddSignatureLook(model, info, head, torso)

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
		bb.Size = UDim2.new(0, 210, 0, 108)
		bb.StudsOffset = Vector3.new(0, 3.8, 0)
		bb.AlwaysOnTop = true
		bb.Parent = head

		local portraitUrl = StreamerPortraits[info.Id]
		if portraitUrl and portraitUrl ~= "" then
			local badge = Instance.new("ImageLabel")
			badge.Name = "PhotoBadge"
			badge.AnchorPoint = Vector2.new(0.5, 0)
			badge.Position = UDim2.new(0.5, 0, 0, 0)
			badge.Size = UDim2.fromOffset(56, 56)
			badge.BackgroundColor3 = Color3.fromRGB(20, 22, 32)
			badge.Image = portraitUrl
			badge.ScaleType = Enum.ScaleType.Crop
			badge.Parent = bb
			local bc = Instance.new("UICorner")
			bc.CornerRadius = UDim.new(0, 10)
			bc.Parent = badge
			local bs = Instance.new("UIStroke")
			bs.Color = rarityColor
			bs.Thickness = 2.5
			bs.Parent = badge
		end

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, 0, 0, 46)
		lbl.Position = UDim2.new(0, 0, 0, 60)
		lbl.BackgroundTransparency = 1
		lbl.TextColor3 = rarityColor
		lbl.TextStrokeTransparency = 0.1
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextScaled = true
		lbl.Text = info.DisplayName .. "\n[" .. string.upper(info.Rarity) .. "]"
		lbl.Parent = bb
	end
end

function RigAndGagGenerator.BuildRigModel(info: StreamerPublicConfig.StreamerPublicInfo): Model
	local fallback = buildOfflineFallbackRig(info)
	decorateStreamerModel(fallback, info)
	return fallback
end

-- Signature hand prop for dressed avatars (procedural, welded to the right hand).
local function addProp(model: Model, kind: string)
	local hand = model:FindFirstChild("RightHand") :: BasePart?
	if not hand then
		return
	end
	if kind == "Cash" then
		local stack = makePart("PropCash", Vector3.new(0.75, 0.32, 0.42), Color3.fromRGB(70, 175, 80), model)
		weldTo(stack, hand, CFrame.new(0, -0.35, -0.15))
		local band = makePart("PropBand", Vector3.new(0.2, 0.34, 0.44), Color3.fromRGB(240, 220, 120), model)
		weldTo(band, stack, CFrame.new())
	elseif kind == "Mic" then
		local handle = makePart("PropMicHandle", Vector3.new(0.18, 0.7, 0.18), Color3.fromRGB(30, 30, 36), model)
		weldTo(handle, hand, CFrame.new(0, -0.2, -0.2) * CFrame.Angles(math.rad(-70), 0, 0))
		local ball = makePart("PropMicHead", Vector3.new(0.34, 0.34, 0.34), Color3.fromRGB(150, 155, 165), model)
		ball.Shape = Enum.PartType.Ball
		ball.Material = Enum.Material.Metal
		weldTo(ball, handle, CFrame.new(0, 0.45, 0))
	elseif kind == "Controller" then
		local pad = makePart("PropController", Vector3.new(0.8, 0.2, 0.45), Color3.fromRGB(28, 28, 34), model)
		weldTo(pad, hand, CFrame.new(0, -0.3, -0.2))
		local glow = makePart("PropControllerGlow", Vector3.new(0.5, 0.05, 0.12), Color3.fromRGB(60, 200, 255), model)
		glow.Material = Enum.Material.Neon
		weldTo(glow, pad, CFrame.new(0, 0.12, -0.1))
	elseif kind == "Trophy" then
		local cup = makePart("PropTrophy", Vector3.new(0.45, 0.55, 0.45), Color3.fromRGB(255, 200, 50), model)
		cup.Material = Enum.Material.Metal
		weldTo(cup, hand, CFrame.new(0, -0.45, -0.1))
	end
end

-- Classic face asset id -> its decal texture (loaded once per face via InsertService; Roblox-made faces only).
local faceTextures: { [number]: string | false } = {}
local function faceTexture(faceId: number): string?
	local cached = faceTextures[faceId]
	if cached ~= nil then
		return if cached then cached else nil
	end
	local ok, asset = pcall(function()
		return game:GetService("InsertService"):LoadAsset(faceId)
	end)
	local decal = ok and asset and asset:FindFirstChildWhichIsA("Decal", true)
	local tex = if decal and decal:IsA("Decal") then decal.Texture else nil
	if ok and asset then
		asset:Destroy()
	end
	faceTextures[faceId] = tex or false
	return tex
end

-- Server only: loads the creator's real Roblox R15 avatar when RobloxUserId > 0, falling back to CharacterOutfits
-- (Roblox-made catalog items + body colours) and finally the procedural rig if offline.
function RigAndGagGenerator.BuildDressedRig(info: StreamerPublicConfig.StreamerPublicInfo): Model
	if RunService:IsServer() and info.RobloxUserId and info.RobloxUserId > 0 then
		local okReal, realRig = pcall(function()
			local realDesc = Players:GetHumanoidDescriptionFromUserId(info.RobloxUserId)
			if info.Id == "STR_015" or info.Id == "STR_075" then -- CaseOh's wide build
				realDesc.WidthScale = math.max(realDesc.WidthScale, 1.35)
				realDesc.DepthScale = math.max(realDesc.DepthScale, 1.25)
			end
			return Players:CreateHumanoidModelFromDescription(realDesc, Enum.HumanoidRigType.R15)
		end)
		if okReal and realRig then
			local m = realRig :: Model
			local animate = m:FindFirstChild("Animate")
			if animate then
				animate:Destroy()
			end
			local outfit = CharacterOutfits.Get(info.Id)
			if outfit and outfit.Prop then
				addProp(m, outfit.Prop)
			end
			decorateStreamerModel(m, info)
			return m
		end
	end
	local outfit = CharacterOutfits.Get(info.Id)
	if outfit and RunService:IsServer() then
		local desc = Instance.new("HumanoidDescription")
		local function asset(n: number?): string
			return if n then tostring(n) else ""
		end
		desc.HairAccessory = asset(outfit.Hair)
		desc.HatAccessory = asset(outfit.Hat)
		desc.FaceAccessory = asset(outfit.FaceAcc)
		desc.BackAccessory = asset(outfit.Back)
		desc.ShouldersAccessory = asset(outfit.Shoulder)
		desc.NeckAccessory = asset(outfit.Neck)
		desc.Face = outfit.Face
		desc.HeadColor = outfit.Skin
		desc.LeftArmColor = outfit.Skin
		desc.RightArmColor = outfit.Skin
		desc.TorsoColor = outfit.Shirt
		desc.LeftLegColor = outfit.Pants
		desc.RightLegColor = outfit.Pants
		if info.Id == "STR_015" or info.Id == "STR_075" then -- QuesoOh's wide build
			desc.WidthScale = 1.35
			desc.DepthScale = 1.25
		end
		local ok, result = pcall(function()
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
		if ok and result then
			local model = result :: Model
			-- The blocky body's upper-arm mesh covers the whole arm, so arms read as sleeves.
			for _, n in ipairs({ "LeftUpperArm", "RightUpperArm" }) do
				local p = model:FindFirstChild(n) :: BasePart?
				if p then
					p.Color = outfit.Shirt
				end
			end
			-- The default head is a dynamic head (face baked into the mesh), and classic face decals look wrong on it.
			-- Hide it (it still carries the neck joint and hat attachments) and weld a classic Roblox head shape on top
			-- that wears the outfit's classic face decal: full eyes + expression.
			local head = model:FindFirstChild("Head")
			local faceTex = faceTexture(outfit.Face)
			if head and head:IsA("MeshPart") and faceTex then
				head.Transparency = 1
				local fc = head:FindFirstChildOfClass("FaceControls")
				if fc then
					fc:Destroy()
				end
				local classic = Instance.new("Part")
				classic.Name = "ClassicHead"
				classic.Size = Vector3.new(1.2, 1.2, 1.2)
				classic.Color = outfit.Skin
				classic.CanCollide = false
				classic.Massless = true
				classic.TopSurface = Enum.SurfaceType.Smooth
				classic.BottomSurface = Enum.SurfaceType.Smooth
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Head
				mesh.Scale = Vector3.new(0.98, 0.98, 0.98) -- matches the dynamic head size so hats and hair still fit
				mesh.Parent = classic
				local decal = Instance.new("Decal")
				decal.Name = "face"
				decal.Texture = faceTex
				decal.Face = Enum.NormalId.Front
				decal.Parent = classic
				classic.Parent = model
				weldTo(classic, head, CFrame.new())
			end
			local bc = model:FindFirstChildOfClass("BodyColors")
			if bc then
				bc:Destroy()
			end
			local animate = model:FindFirstChild("Animate")
			if animate then
				animate:Destroy()
			end
			if outfit.Prop then
				addProp(model, outfit.Prop)
			end
			decorateStreamerModel(model, info)
			return model
		end
		warn("[RigAndGagGenerator] dressed rig failed for " .. info.Id .. ": " .. tostring(result))
	end
	return RigAndGagGenerator.BuildRigModel(info)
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
					local rig = RigAndGagGenerator.BuildDressedRig(info)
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
	lbl.Font = Enum.Font.FredokaOne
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
