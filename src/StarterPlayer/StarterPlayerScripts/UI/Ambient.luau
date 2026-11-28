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
				part.CFrame = e.Base * CFrame.new(0, math.sin(t * 2 + e.Phase) * 0.6, 0) * CFrame.Angles(0, t * 2.2 + e.Phase, 0)
			elseif e.Kind == "IB_Bob" then
				part.CFrame = e.Base * CFrame.new(0, math.sin(t * 1.6 + e.Phase) * 0.5, 0)
			elseif e.Kind == "IB_Turntable" then
				part.CFrame = e.Base * CFrame.Angles(0, t * 0.8, 0)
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
