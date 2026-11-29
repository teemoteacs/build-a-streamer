--!strict
-- CharacterArt: 3D card portraits. Each portrait renders the character's real parody rig (the same model as in the
-- world, built by RigAndGagGenerator from CharacterLook) inside a lit ViewportFrame, over a rarity backdrop with rays.
-- The model is framed as a head-and-shoulders bust and turns gently, so cards have real depth and shading.
-- Silhouette mode tints the model black (roll anticipation, locked Index entries). No image uploads, no real photos.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RigAndGagGenerator = require(Shared:WaitForChild("RigAndGagGenerator"))
local StreamerPortraits = require(Shared:WaitForChild("StreamerPortraits"))
local StreamerPublicConfig = require(Shared:WaitForChild("StreamerPublicConfig"))

local CharacterArt = {}

export type Portrait = {
	Root: Frame,
	Set: (self: Portrait, id: string?) -> (),
	SetSilhouette: (self: Portrait, on: boolean) -> (),
	SetSpin: (self: Portrait, on: boolean) -> (),
}

-- One template rig per character, built on demand and cloned into portraits.
local templates: { [string]: Model } = {}
local function templateFor(id: string): Model?
	local t = templates[id]
	if t then
		return t
	end
	local info = StreamerPublicConfig.ROSTER[id]
	if not info then
		return nil
	end
	-- Prefer the dressed R15 avatar the server built into ReplicatedStorage.StreamerRigs.
	local folder = ReplicatedStorage:FindFirstChild("StreamerRigs")
	local dressed = folder and folder:FindFirstChild(id)
	local model: Model
	if dressed and dressed:IsA("Model") then
		model = dressed:Clone()
	else
		-- Not replicated yet: use the procedural rig for now, but don't cache it so the avatar shows next time.
		local ok, fallback = pcall(RigAndGagGenerator.BuildRigModel, info)
		if not ok or not fallback then
			return nil
		end
		for _, d in ipairs(fallback:GetDescendants()) do
			if d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("Highlight") then
				d:Destroy()
			end
		end
		return fallback
	end
	-- Strip things a ViewportFrame can't show (name billboards, particles, highlights).
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("Highlight") then
			d:Destroy()
		end
	end
	templates[id] = model
	return model
end

-- All spinning portraits turn from one loop (dt-based, frame-rate independent).
type Spinner = { Root: BasePart, Angle: number }
local spinners: { [Spinner]: boolean? } = {}
RunService.RenderStepped:Connect(function(dt: number)
	for s in pairs(spinners) do
		if s.Root.Parent then
			s.Angle += dt * 0.6
			s.Root.CFrame = CFrame.Angles(0, math.sin(s.Angle) * 0.45, 0)
		else
			spinners[s] = nil
		end
	end
end)

-- Builds a square portrait that fills `parent`. z = base ZIndex.
function CharacterArt.new(parent: Instance, z: number): Portrait
	local root = Instance.new("Frame")
	root.Name = "Portrait"
	root.BackgroundColor3 = Color3.new(1, 1, 1) -- white base so the UIGradient shows the true card colours
	root.BorderSizePixel = 0
	root.Size = UDim2.fromScale(1, 1)
	root.ClipsDescendants = true
	root.ZIndex = z
	root.Parent = parent
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0, 2) -- square, like the kit cards
	rc.Parent = root
	local bgGrad = Instance.new("UIGradient")
	bgGrad.Rotation = 90
	bgGrad.Parent = root

	local rays = Instance.new("Frame")
	rays.Name = "Rays"
	rays.BackgroundTransparency = 1
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.42)
	rays.Size = UDim2.fromScale(2, 2)
	rays.ZIndex = z
	rays.Parent = root
	for i = 0, 5 do
		local r = Instance.new("Frame")
		r.BackgroundColor3 = Color3.new(1, 1, 1)
		r.BackgroundTransparency = 0.86
		r.BorderSizePixel = 0
		r.Position = UDim2.fromScale(0.47, 0)
		r.Size = UDim2.fromScale(0.06, 1)
		r.Rotation = i * 30
		r.ZIndex = z
		r.Parent = rays
	end

	-- Soft floor glow under the bust
	local glow = Instance.new("Frame")
	glow.Name = "Glow"
	glow.BackgroundColor3 = Color3.new(1, 1, 1)
	glow.BackgroundTransparency = 0.8
	glow.BorderSizePixel = 0
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.92)
	glow.Size = UDim2.fromScale(0.9, 0.35)
	glow.ZIndex = z
	glow.Parent = root
	local gc = Instance.new("UICorner")
	gc.CornerRadius = UDim.new(0.5, 0)
	gc.Parent = glow

	local vpf = Instance.new("ViewportFrame")
	vpf.Name = "Model"
	vpf.BackgroundTransparency = 1
	vpf.Size = UDim2.fromScale(1, 1)
	vpf.ZIndex = z + 1
	vpf.Ambient = Color3.fromRGB(150, 150, 165)
	vpf.LightColor = Color3.fromRGB(255, 248, 235)
	vpf.LightDirection = Vector3.new(-0.6, -0.8, 0.9)
	vpf.Parent = root
	-- 2D streamer photo (StreamerPortraits) shown cleanly over the rarity card backdrop
	local photo = Instance.new("ImageLabel")
	photo.Name = "Photo"
	photo.BackgroundTransparency = 1
	photo.Size = UDim2.fromScale(1, 1)
	photo.ScaleType = Enum.ScaleType.Crop
	photo.ZIndex = z + 2
	photo.Visible = false
	photo.Parent = root
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 2)
	pc.Parent = photo
	local world = Instance.new("WorldModel")
	world.Parent = vpf
	local cam = Instance.new("Camera")
	cam.FieldOfView = 32
	-- Rigs face -Z; look at the head + shoulders from the front, slightly above.
	cam.CFrame = CFrame.lookAt(Vector3.new(0.6, 2.4, -7.4), Vector3.new(0, 1.4, 0)) -- R15 bust (head ~1.7 above root)
	cam.Parent = vpf
	vpf.CurrentCamera = cam

	local q = Instance.new("TextLabel")
	q.Name = "Unknown"
	q.BackgroundTransparency = 1
	q.Size = UDim2.fromScale(1, 1)
	q.Font = Enum.Font.FredokaOne
	q.TextScaled = true
	q.Text = "?"
	q.TextColor3 = Color3.fromRGB(170, 175, 190)
	q.TextTransparency = 1
	q.ZIndex = z + 3
	q.Parent = root
	local qs = Instance.new("UIStroke")
	qs.Color = Color3.fromRGB(17, 18, 23)
	qs.Thickness = 3
	qs.Transparency = 1
	qs.Parent = q

	local currentId: string? = nil
	local currentModel: Model? = nil
	local spinner: Spinner? = nil
	local wantSpin = false

	local portrait = {} :: Portrait
	portrait.Root = root

	local function refreshSpin()
		if spinner then
			spinners[spinner] = if wantSpin then true else nil
		end
	end

	function portrait.Set(_self: Portrait, id: string?)
		if id == currentId then
			return
		end
		currentId = id
		if currentModel then
			currentModel:Destroy()
			currentModel = nil
		end
		if spinner then
			spinners[spinner] = nil
			spinner = nil
		end
		local info = if id then StreamerPublicConfig.ROSTER[id] else nil
		rays.Visible = info ~= nil
		photo.Visible = false
		vpf.Visible = false
		if not info or not id then
			bgGrad.Color = ColorSequence.new(Color3.fromRGB(78, 82, 96), Color3.fromRGB(44, 47, 56))
			return
		end
		local rc2 = (GameConfig.RARITY_COLORS :: any)[info.Rarity] or Color3.new(1, 1, 1)
		bgGrad.Color = ColorSequence.new(rc2:Lerp(Color3.new(1, 1, 1), 0.45), rc2) -- UI kit card: light to saturated
		local image = StreamerPortraits[id]
		if image and image ~= "" then
			photo.Image = image
			photo.Visible = true
			return
		end
		vpf.Visible = true
		local template = templateFor(id)
		if template then
			local m = template:Clone()
			m:PivotTo(CFrame.new())
			m.Parent = world
			currentModel = m
			local hrp = m.PrimaryPart
			if hrp then
				spinner = { Root = hrp, Angle = math.random() * 6 }
				refreshSpin()
			end
		end
	end

	function portrait.SetSilhouette(_self: Portrait, on: boolean)
		vpf.ImageColor3 = if on then Color3.fromRGB(12, 12, 18) else Color3.new(1, 1, 1)
		photo.ImageColor3 = vpf.ImageColor3
		q.TextTransparency = if on then 0 else 1
		qs.Transparency = if on then 0 else 1
	end

	function portrait.SetSpin(_self: Portrait, on: boolean)
		wantSpin = on
		refreshSpin()
	end

	portrait:Set(nil)
	return portrait
end

return CharacterArt
