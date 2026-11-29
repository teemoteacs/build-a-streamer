--!strict
-- Client-side ambient motion for the lobby (spinning coins, bobbing gifts/orbs, turntable showcases, scrolling
-- billboards). Driven by CollectionService tags set by the server's WorldBuilder, animated locally with one
-- RenderStepped loop and dt-based maths, so it costs no network traffic and runs the same at any frame rate.
-- Parts are anchored; we only move them on this client. Anything farther than CULL_DISTANCE is skipped.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Ambient = {}

local CULL_DISTANCE = 220

type Entry = { Part: BasePart, Base: CFrame, Phase: number, Kind: string }

function Ambient.Start()
	local entries: { [BasePart]: Entry } = {}
	local function add(kind: string, inst: Instance)
		if inst:IsA("BasePart") and not entries[inst] then
			entries[inst] = { Part = inst, Base = inst.CFrame, Phase = math.random() * math.pi * 2, Kind = kind }
		end
	end
	for _, kind in ipairs({ "IB_Spin", "IB_Bob", "IB_Turntable" }) do
		for _, inst in ipairs(CollectionService:GetTagged(kind)) do
			add(kind, inst)
		end
		CollectionService:GetInstanceAddedSignal(kind):Connect(function(inst)
			add(kind, inst)
		end)
		CollectionService:GetInstanceRemovedSignal(kind):Connect(function(inst)
			if inst:IsA("BasePart") then
				entries[inst] = nil
			end
		end)
	end

	local t = 0
	RunService.RenderStepped:Connect(function(dt)
		t += dt
		local cam = Workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.zero
		for part, e in pairs(entries) do
			if not part.Parent then
				entries[part] = nil
				continue
			end
			if (e.Base.Position - camPos).Magnitude > CULL_DISTANCE then
				continue
			end
			if e.Kind == "IB_Spin" then
				part.CFrame = e.Base
					* CFrame.new(0, math.sin(t * 2 + e.Phase) * 0.6, 0)
					* CFrame.Angles(0, t * 2.2 + e.Phase, 0)
			elseif e.Kind == "IB_Bob" then
				part.CFrame = e.Base * CFrame.new(0, math.sin(t * 1.6 + e.Phase) * 0.5, 0)
			elseif e.Kind == "IB_Turntable" then
				part.CFrame = e.Base * CFrame.Angles(0, t * 0.8, 0)
			end
		end
	end)

	-- City decor (CityDecor.luau): orbiting blimps/balloons/clouds, bobbing heart balloons, driving cars and
	-- swaying searchlights. Few objects, all far away, so no distance culling here.
	type ModelEntry = { Model: Model, Base: CFrame, Phase: number, Kind: string }
	local models: { [Instance]: ModelEntry } = {}
	local function addModel(kind: string, inst: Instance)
		if models[inst] then
			return
		end
		if inst:IsA("Model") then
			models[inst] = { Model = inst, Base = inst:GetPivot(), Phase = math.random() * math.pi * 2, Kind = kind }
		elseif inst:IsA("BasePart") then
			local holder = Instance.new("Model") -- searchlight beams are single parts; track them through a CFrame
			holder.Name = "_beam"
			models[inst] = { Model = holder, Base = inst.CFrame, Phase = math.random() * math.pi * 2, Kind = kind }
		end
	end
	for _, kind in ipairs({ "IB_Orbit", "IB_ModelBob", "IB_Drive", "IB_Searchlight", "IB_GiftFloat" }) do
		for _, inst in ipairs(CollectionService:GetTagged(kind)) do
			addModel(kind, inst)
		end
		CollectionService:GetInstanceAddedSignal(kind):Connect(function(inst)
			addModel(kind, inst)
		end)
		CollectionService:GetInstanceRemovedSignal(kind):Connect(function(inst)
			models[inst] = nil
		end)
	end
	local tm = 0
	RunService.Heartbeat:Connect(function(dt)
		tm += dt
		for inst, e in pairs(models) do
			if not inst.Parent then
				models[inst] = nil
				continue
			end
			if e.Kind == "IB_Orbit" then
				local r = inst:GetAttribute("Radius") or 200
				local h = inst:GetAttribute("Height") or 80
				local a = (inst:GetAttribute("Angle") or 0) + tm * (inst:GetAttribute("Speed") or 0.02)
				local bob = (inst:GetAttribute("Bob") or 0) * math.sin(tm * 0.6 + e.Phase)
				local pos = Vector3.new(math.cos(a) * r, h + bob, math.sin(a) * r)
				local dir = if (inst:GetAttribute("Speed") or 0) >= 0 then 1 else -1
				local tangent = Vector3.new(-math.sin(a), 0, math.cos(a)) * dir
				local heading = math.rad(inst:GetAttribute("HeadingYaw") or 90)
				e.Model:PivotTo(CFrame.lookAt(pos, pos + tangent) * CFrame.Angles(0, heading, 0) * e.Base.Rotation)
			elseif e.Kind == "IB_ModelBob" then
				e.Model:PivotTo(
					e.Base
						* CFrame.new(0, math.sin(tm * 1.4 + e.Phase) * 0.8, 0)
						* CFrame.Angles(0, math.sin(tm * 0.7 + e.Phase) * 0.25, 0)
				)
			elseif e.Kind == "IB_GiftFloat" then
				-- daily gift: floats, bobs up and down and turns slowly
				e.Model:PivotTo(
					e.Base
						* CFrame.new(0, math.sin(tm * 1.8) * 1.0, 0)
						* CFrame.Angles(0, tm * 0.6, math.sin(tm * 1.1) * 0.05)
				)
			elseif e.Kind == "IB_Drive" then
				local span = inst:GetAttribute("Span") or 200
				local along = inst:GetAttribute("Along") or 0
				local speed = inst:GetAttribute("Speed") or 20
				local x = (along + tm * speed + span) % (2 * span) - span
				e.Model:PivotTo(e.Base * CFrame.new(0, 0, -(x - along)))
			elseif e.Kind == "IB_Searchlight" and inst:IsA("BasePart") then
				local pivot = inst:GetAttribute("Pivot")
				if typeof(pivot) == "Vector3" then
					local tilt = math.rad(22 + math.sin(tm * 0.5 + e.Phase) * 10)
					inst.CFrame = CFrame.new(pivot)
						* CFrame.Angles(0, tm * 0.35 + e.Phase, 0)
						* CFrame.Angles(tilt, 0, 0)
						* CFrame.Angles(0, 0, math.rad(90))
						* CFrame.new(inst.Size.X / 2, 0, 0)
				end
			end
		end
	end)

	-- Billboards: gently pulse their text colour (cheap: one tween-free update every 0.1s).
	task.spawn(function()
		while true do
			for _, board in ipairs(CollectionService:GetTagged("IB_Billboard")) do
				local sg = board:FindFirstChildOfClass("SurfaceGui")
				local lbl = sg and sg:FindFirstChildOfClass("TextLabel")
				if lbl then
					local k = (math.sin(os.clock() * 3 + board.Position.X) + 1) / 2
					lbl.TextTransparency = k * 0.25
				end
			end
			task.wait(0.1)
		end
	end)
end

return Ambient
