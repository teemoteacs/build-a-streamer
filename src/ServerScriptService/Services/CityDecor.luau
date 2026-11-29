--!strict
-- Background dressing for INFLUENCER CITY, built after the skyline:
--   Street level:  ring roads with lane dashes and parked/driving cars, sidewalks, trees, small parks, and a second,
--                  lower ring of distant buildings so the horizon never looks empty.
--   Tower roofs:   water towers (Blender mesh), satellite dishes, helipads and swinging searchlights.
--   Sky:           circling blimps, drifting hot-air balloons and clouds (Blender meshes).
--   Rooftop:       a giant gold trophy in the empty back corner and heart balloons by the walkway.
--
-- Meshes come from the Blender sources in blender (GLB files in assets/models), uploaded to Roblox as Model
-- assets. Their ids live in GameConfig.DECOR_ASSETS; an id of 0 (not uploaded yet) simply skips that prop.
-- Motion (orbits, bobbing, searchlight sway) is animated on each client by tag (Ambient.luau), never streamed.

local CollectionService = game:GetService("CollectionService")
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local CityDecor = {}

local STREET_Y = -30 -- top of the city ground far below the rooftop
local rng = Random.new(77)

type PartProps = {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Parent: Instance,
	Transparency: number?,
	Shape: Enum.PartType?,
}

local function part(p: PartProps): Part
	local x = Instance.new("Part")
	x.Name = p.Name or "Part"
	x.Anchored = true
	x.CanCollide = false
	x.CanQuery = false
	x.CanTouch = false
	x.CastShadow = false
	x.Size = p.Size
	x.CFrame = p.CFrame
	x.Color = p.Color
	x.Material = p.Material or Enum.Material.SmoothPlastic
	x.Transparency = p.Transparency or 0
	if p.Shape then
		x.Shape = p.Shape
	end
	x.TopSurface = Enum.SurfaceType.Smooth
	x.BottomSurface = Enum.SurfaceType.Smooth
	x.Parent = p.Parent
	return x
end

local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

---------------------------------------------------------------------------------------------------- mesh templates
local templates: { [string]: Model | false } = {}

-- Loads (once) the uploaded Blender model, anchored and non-colliding. Returns nil when not uploaded or not loadable.
local function template(name: string): Model?
	local cached = templates[name]
	if cached ~= nil then
		return if cached then cached else nil
	end
	local id = tonumber((GameConfig.DECOR_ASSETS :: any)[name]) or 0
	local model: Model? = nil
	-- Models imported straight into the place (Studio's Import 3D → ServerStorage.IB_Decor.<Name>) win over asset ids.
	local local_ = ServerStorage:FindFirstChild("IB_Decor")
	local imported = local_ and local_:FindFirstChild(name)
	if imported and imported:IsA("Model") then
		local m = imported:Clone()
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CastShadow = false
			end
		end
		templates[name] = m
		return m
	end
	if id > 0 then
		local ok, container = pcall(function()
			return InsertService:LoadAsset(id)
		end)
		if ok and container then
			local m = container:FindFirstChildWhichIsA("Model") or container
			if m:IsA("Model") then
				model = m
				m.Parent = nil
				for _, d in ipairs(m:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide = false
						d.CanTouch = false
						d.CastShadow = false
					end
				end
			end
		else
			warn("[CityDecor] could not load decor asset", name, id, container)
		end
	end
	templates[name] = model or false
	return model
end

-- World-space height of a model's parts.
local function heightOf(m: Model): number
	local minY, maxY = math.huge, -math.huge
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			local h = p.Size / 2
			for _, sx in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					for _, sz in ipairs({ -1, 1 }) do
						local y = p.CFrame:PointToWorldSpace(Vector3.new(h.X * sx, h.Y * sy, h.Z * sz)).Y
						minY, maxY = math.min(minY, y), math.max(maxY, y)
					end
				end
			end
		end
	end
	return if maxY > minY then maxY - minY else 1
end

-- Clones a template, scales it to `height` studs and sits its bounding-box bottom at `base`, turned by `yaw`.
local function placeMesh(name: string, parent: Instance, base: Vector3, height: number, yaw: number): Model?
	local t = template(name)
	if not t then
		return nil
	end
	local m = t:Clone()
	local upright = (GameConfig.DECOR_FIX :: any)[name] or {}
	m:PivotTo(CFrame.Angles(math.rad(upright.Pitch or 0), 0, 0))
	m:ScaleTo(m:GetScale() * height / heightOf(m))
	local cf, size = m:GetBoundingBox()
	local target = CFrame.new(base + Vector3.new(0, size.Y / 2, 0))
		* CFrame.Angles(0, yaw + math.rad(upright.Yaw or 0), 0)
	m:PivotTo(target * cf:ToObjectSpace(m:GetPivot()))
	m.Name = name
	m.Parent = parent
	return m
end

---------------------------------------------------------------------------------------------------- street level
local ROAD = Color3.fromRGB(52, 56, 66)
local SIDEWALK = Color3.fromRGB(150, 156, 170)
local CAR_COLORS = {
	Color3.fromRGB(255, 70, 90),
	Color3.fromRGB(70, 170, 255),
	Color3.fromRGB(255, 205, 50),
	Color3.fromRGB(240, 240, 250),
	Color3.fromRGB(120, 90, 255),
	Color3.fromRGB(60, 210, 120),
}

local function car(parent: Instance, cf: CFrame, color: Color3)
	local body = part({
		Name = "Car",
		Size = Vector3.new(4.4, 1.4, 9),
		CFrame = cf * CFrame.new(0, 1.2, 0),
		Color = color,
		Parent = parent,
	})
	part({
		Name = "Cabin",
		Size = Vector3.new(3.8, 1.3, 4.6),
		CFrame = cf * CFrame.new(0, 2.5, -0.4),
		Color = Color3.fromRGB(150, 220, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.2,
		Parent = parent,
	})
	for _, s in ipairs({ -1, 1 }) do
		part({
			Name = "Headlight",
			Size = Vector3.new(0.8, 0.5, 0.2),
			CFrame = cf * CFrame.new(s * 1.4, 1.4, -4.55),
			Color = Color3.fromRGB(255, 250, 210),
			Material = Enum.Material.Neon,
			Parent = parent,
		})
	end
	local _ = body
end

-- A square ring road of half-size `r` with dashes, sidewalks and cars; `drive` tags some cars to circle.
local function ringRoad(parent: Instance, r: number, width: number)
	for side = 0, 3 do
		local yaw = side * math.pi / 2
		local rot = CFrame.Angles(0, yaw, 0)
		local centre = rot * CFrame.new(0, STREET_Y + 0.05, r)
		part({
			Name = "Road",
			Size = Vector3.new(2 * r + width, 0.2, width),
			CFrame = centre,
			Color = ROAD,
			Parent = parent,
		})
		for _, off in ipairs({ -1, 1 }) do
			part({
				Name = "Sidewalk",
				Size = Vector3.new(2 * r + width + 8, 0.6, 4),
				CFrame = centre * CFrame.new(0, 0.2, off * (width / 2 + 2)),
				Color = SIDEWALK,
				Parent = parent,
			})
		end
		local dashes = math.floor((2 * r) / 14)
		for i = 0, dashes - 1 do
			part({
				Name = "Dash",
				Size = Vector3.new(6, 0.22, 0.6),
				CFrame = centre * CFrame.new(-r + 7 + i * 14, 0.02, 0),
				Color = Color3.fromRGB(255, 220, 80),
				Parent = parent,
			})
		end
		-- cars in both lanes; every other one drives (client-side) along this side
		for i = 1, 5 do
			local x = rng:NextNumber(-r + 20, r - 20)
			local lane = if i % 2 == 0 then width / 4 else -width / 4
			local m = Instance.new("Model")
			m.Name = "Car"
			car(
				m,
				centre * CFrame.new(x, 0, lane) * CFrame.Angles(0, math.rad(if lane > 0 then 90 else -90), 0),
				CAR_COLORS[rng:NextInteger(1, #CAR_COLORS)]
			)
			m.Parent = parent
			if i % 2 == 1 then
				m:SetAttribute("Span", r - 20)
				m:SetAttribute("Along", x * (if lane > 0 then 1 else -1))
				m:SetAttribute("Dir", if lane > 0 then 1 else -1)
				m:SetAttribute("Speed", rng:NextNumber(14, 26))
				CollectionService:AddTag(m, "IB_Drive")
			end
		end
	end
end

local function tree(parent: Instance, pos: Vector3, s: number)
	part({
		Name = "Trunk",
		Size = Vector3.new(1.2 * s, 5 * s, 1.2 * s),
		CFrame = CFrame.new(pos + Vector3.new(0, 2.5 * s, 0)),
		Color = Color3.fromRGB(110, 75, 50),
		Parent = parent,
	})
	part({
		Name = "Leaves",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(6 * s, 6 * s, 6 * s),
		CFrame = CFrame.new(pos + Vector3.new(0, 6.5 * s, 0)),
		Color = Color3.fromRGB(70, 190, 90):Lerp(Color3.fromRGB(40, 140, 80), rng:NextNumber()),
		Material = Enum.Material.Grass,
		Parent = parent,
	})
end

local function park(parent: Instance, centre: Vector3, size: number)
	part({
		Name = "Park",
		Size = Vector3.new(size, 0.4, size),
		CFrame = CFrame.new(centre + Vector3.new(0, 0.1, 0)),
		Color = Color3.fromRGB(90, 200, 100),
		Material = Enum.Material.Grass,
		Parent = parent,
	})
	part({
		Name = "Fountain",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.2, 14, 14),
		CFrame = CFrame.new(centre + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(200, 205, 220),
		Parent = parent,
	})
	part({
		Name = "Water",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, 12, 12),
		CFrame = CFrame.new(centre + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(80, 200, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		Parent = parent,
	})
	for _ = 1, 10 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(12, size / 2 - 4)
		tree(parent, centre + Vector3.new(math.cos(a) * d, 0.3, math.sin(a) * d), rng:NextNumber(0.9, 1.4))
	end
end

local NEON = {
	Color3.fromRGB(255, 80, 200),
	Color3.fromRGB(60, 220, 255),
	Color3.fromRGB(255, 210, 60),
	Color3.fromRGB(140, 90, 255),
}

-- Lower, simpler buildings on the far ring so the horizon reads as a full city.
local function farBuildings(parent: Instance)
	for i = 0, 35 do
		local a = (i / 36) * math.pi * 2 + rng:NextNumber(-0.04, 0.04)
		local r = rng:NextNumber(345, 385)
		local w, d = rng:NextNumber(22, 34), rng:NextNumber(22, 34)
		local h = rng:NextNumber(30, 70)
		local pos = Vector3.new(math.sin(a) * r, STREET_Y + h / 2, math.cos(a) * r)
		local col = Color3.fromHSV(rng:NextNumber(0.55, 0.75), rng:NextNumber(0.15, 0.35), rng:NextNumber(0.75, 0.95))
		part({
			Name = "FarBuilding",
			Size = Vector3.new(w, h, d),
			CFrame = CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0)),
			Color = col,
			Material = Enum.Material.Concrete,
			Parent = parent,
		})
		local neon = NEON[rng:NextInteger(1, #NEON)]
		for b = 1, math.floor(h / 12) do
			part({
				Name = "Band",
				Size = Vector3.new(w + 0.3, 0.8, d + 0.3),
				CFrame = CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0)) * CFrame.new(0, -h / 2 + b * 12, 0),
				Color = if b % 2 == 0 then neon else col:Lerp(Color3.new(1, 1, 1), 0.5),
				Material = if b % 2 == 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic,
				Parent = parent,
			})
		end
	end
end

---------------------------------------------------------------------------------------------------- tower roofs
local function dish(parent: Instance, top: Vector3, yaw: number)
	part({
		Name = "DishMount",
		Size = Vector3.new(1, 3, 1),
		CFrame = CFrame.new(top + Vector3.new(0, 1.5, 0)),
		Color = Color3.fromRGB(120, 125, 140),
		Material = Enum.Material.Metal,
		Parent = parent,
	})
	part({
		Name = "Dish",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, 7, 7),
		CFrame = CFrame.new(top + Vector3.new(0, 4.5, 0)) * CFrame.Angles(0, yaw, math.rad(60)),
		Color = Color3.fromRGB(235, 238, 245),
		Parent = parent,
	})
end

local function helipad(parent: Instance, top: Vector3, size: number)
	part({
		Name = "Helipad",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, size, size),
		CFrame = CFrame.new(top + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(60, 64, 80),
		Parent = parent,
	})
	local s = size * 0.32
	for _, x in ipairs({ -1, 1 }) do
		part({
			Name = "H",
			Size = Vector3.new(s * 0.18, 0.2, s),
			CFrame = CFrame.new(top + Vector3.new(x * s * 0.35, 0.45, 0)),
			Color = Color3.fromRGB(255, 220, 60),
			Material = Enum.Material.Neon,
			Parent = parent,
		})
	end
	part({
		Name = "H",
		Size = Vector3.new(s * 0.7, 0.2, s * 0.18),
		CFrame = CFrame.new(top + Vector3.new(0, 0.45, 0)),
		Color = Color3.fromRGB(255, 220, 60),
		Material = Enum.Material.Neon,
		Parent = parent,
	})
end

local function searchlight(parent: Instance, top: Vector3, color: Color3)
	part({
		Name = "LampBase",
		Size = Vector3.new(2.4, 1.6, 2.4),
		CFrame = CFrame.new(top + Vector3.new(0, 0.8, 0)),
		Color = Color3.fromRGB(50, 52, 64),
		Parent = parent,
	})
	local beam = part({
		Name = "Beam",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(160, 4, 4),
		-- cylinder axis is X: stand it up, then tilt it; the client sways it around its base
		CFrame = CFrame.new(top + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.new(80, 0, 0),
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.82,
		Parent = parent,
	})
	beam:SetAttribute("Pivot", top + Vector3.new(0, 1.6, 0))
	CollectionService:AddTag(beam, "IB_Searchlight")
end

local function dressTowerRoofs(parent: Instance, skyline: Instance)
	local caps = {}
	for _, p in ipairs(skyline:GetChildren()) do
		if p:IsA("BasePart") and p.Name == "Cap" then
			table.insert(caps, p)
		end
	end
	table.sort(caps, function(a, b)
		return math.atan2(a.Position.X, a.Position.Z) < math.atan2(b.Position.X, b.Position.Z)
	end)
	for i, cap in ipairs(caps) do
		local top = cap.Position + Vector3.new(0, cap.Size.Y / 2, 0)
		local k = i % 4
		if k == 0 then
			local placed =
				placeMesh("WaterTower", parent, top + Vector3.new(cap.Size.X * 0.18, 0, 0), 22, rng:NextNumber(0, 6.28))
			if not placed then
				dish(parent, top, rng:NextNumber(0, 6.28))
			end
		elseif k == 1 then
			dish(parent, top + Vector3.new(-cap.Size.X * 0.2, 0, 0), rng:NextNumber(0, 6.28))
		elseif k == 2 then
			helipad(parent, top, math.min(cap.Size.X, cap.Size.Z) * 0.85)
		else
			searchlight(parent, top, NEON[rng:NextInteger(1, #NEON)])
		end
	end
end

---------------------------------------------------------------------------------------------------- sky
local function orbit(m: Model, radius: number, height: number, speed: number, angle: number, bob: number)
	m:SetAttribute("Radius", radius)
	m:SetAttribute("Height", height)
	m:SetAttribute("Speed", speed)
	m:SetAttribute("Angle", angle)
	m:SetAttribute("Bob", bob)
	-- start at its spot on the orbit (clients animate from here; Edit-mode previews show it in place)
	m:PivotTo(CFrame.new(math.cos(angle) * radius, height, math.sin(angle) * radius) * m:GetPivot().Rotation)
	CollectionService:AddTag(m, "IB_Orbit")
end

local function buildSky(parent: Instance)
	for i = 1, 2 do
		local m = placeMesh("Blimp", parent, Vector3.new(0, 0, 0), 26, 0)
		if m then
			orbit(m, 175 + i * 35, 85 + i * 18, (if i == 1 then 0.045 else -0.035), i * math.pi, 3)
			m:SetAttribute("HeadingYaw", -90) -- the imported blimp's nose points along its -X
		end
	end
	for i = 1, 7 do
		local m =
			placeMesh("HotAirBalloon", parent, Vector3.new(0, 0, 0), rng:NextNumber(28, 40), rng:NextNumber(0, 6.28))
		if m then
			orbit(
				m,
				rng:NextNumber(150, 300),
				rng:NextNumber(40, 95),
				rng:NextNumber(0.01, 0.025),
				i * (math.pi * 2 / 7),
				6
			)
		end
	end
	for i = 1, 16 do
		local m = placeMesh("Cloud", parent, Vector3.new(0, 0, 0), rng:NextNumber(18, 30), rng:NextNumber(0, 6.28))
		if m then
			orbit(
				m,
				rng:NextNumber(180, 420),
				rng:NextNumber(120, 170),
				rng:NextNumber(0.004, 0.01),
				i * (math.pi * 2 / 16),
				0
			)
		end
	end
end

---------------------------------------------------------------------------------------------------- rooftop props
local function buildRooftopProps(parent: Instance)
	-- Gold trophy fills the empty back-right corner (the leaderboards stand in the other corner slots).
	placeMesh("Trophy", parent, Vector3.new(68, 0, -90), 20, math.rad(-20))
	-- Heart balloon clusters either side of the walkway near spawn
	for _, spot in ipairs({
		Vector3.new(-12, 0, 40),
		Vector3.new(12, 0, 40),
		Vector3.new(-12, 0, -2),
		Vector3.new(12, 0, -2),
	}) do
		for k = 1, 3 do
			local m = placeMesh(
				"HeartBalloon",
				parent,
				spot + Vector3.new(rng:NextNumber(-1.5, 1.5), 4 + k * 0.8, rng:NextNumber(-1.5, 1.5)),
				7,
				rng:NextNumber(0, 6.28)
			)
			if m then
				CollectionService:AddTag(m, "IB_ModelBob")
			end
		end
	end
end

---------------------------------------------------------------------------------------------------- entry point
function CityDecor.Build(world: Instance)
	local root = folder("CityDecor", world)
	local streets = folder("Streets", root)
	ringRoad(streets, 300, 26)
	farBuildings(streets)
	for _, c in ipairs({
		Vector3.new(362, STREET_Y, 362),
		Vector3.new(-362, STREET_Y, 362),
		Vector3.new(362, STREET_Y, -362),
		Vector3.new(-362, STREET_Y, -362),
	}) do
		park(streets, c, 50)
	end
	-- tree line along the inside of the ring road
	for i = 0, 47 do
		local a = (i / 48) * math.pi * 2
		local p = Vector3.new(math.sin(a), 0, math.cos(a))
		local scale = 1 / math.max(math.abs(p.X), math.abs(p.Z)) -- push onto the square ring
		tree(streets, Vector3.new(p.X * scale * 282, STREET_Y, p.Z * scale * 282), rng:NextNumber(1.0, 1.5))
	end
	local skyline = world:FindFirstChild("Skyline")
	if skyline then
		dressTowerRoofs(folder("TowerRoofs", root), skyline)
	end
	buildSky(folder("Sky", root))
	buildRooftopProps(folder("RooftopProps", root))
end

return CityDecor
