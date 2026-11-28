--!strict
-- Main Server Entrypoint for BUILD A STREAMER (v2.0 Complete Edition)
-- Initializes Remotes, Policy/Analytics, Data, Monetization, Draft/Tables, Procedural 3D Creator Plaza + 75 Rigs,
-- and the safe Clip-It Paparazzi Bazooka.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local ComplianceAndAnalytics = require(script.Parent.Services.ComplianceAndAnalytics)
local DataService = require(script.Parent.Services.DataService)
local DraftAndTableService = require(script.Parent.Services.DraftAndTableService)
local MonetizationService = require(script.Parent.Services.MonetizationService)
local WorldBuilderService = require(script.Parent.Services.WorldBuilderService)

Remotes.Init()
DataService.Init()
MonetizationService.Init()
DraftAndTableService.Init()
WorldBuilderService.Init()

-- Safe Clip-It Paparazzi Bazooka Tool (199 R$ Pass - confetti + 2s "CAUGHT IN 4K / CLIPPED!" frame)
local function grantClipItBazookaIfOwned(player: Player)
	if not DataService.HasPass(player, "ClipItBazooka") then
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack or backpack:FindFirstChild("ClipItBazooka") then
		return
	end

	local tool = Instance.new("Tool")
	tool.Name = "ClipItBazooka"
	tool.RequiresHandle = false
	tool.ToolTip = "📸 Caught in 4K! Click near a player to CLIP IT!"

	local lastFired = 0
	tool.Activated:Connect(function()
		if os.clock() - lastFired < 3.0 then
			return
		end
		lastFired = os.clock()
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end

		local closestTarget: Player? = nil
		local bestDist = 35
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player and other.Character then
				local otherRoot = other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if otherRoot then
					local d = (otherRoot.Position - root.Position).Magnitude
					if d < bestDist then
						bestDist = d
						closestTarget = other
					end
				end
			end
		end

		if closestTarget then
			Remotes.GetEvent("ClipItEffect"):FireClient(closestTarget, { ClippedBy = player.DisplayName })
			Remotes.GetEvent("ToastNotification"):FireClient(player, {
				Message = "📸 CLIPPED " .. closestTarget.DisplayName .. " IN 4K!",
			})
		end
	end)

	tool.Parent = backpack
end

local function onPlayerAdded(player: Player)
	ComplianceAndAnalytics.LoadPlayerPolicy(player)
	DataService.LoadPlayer(player)
	MonetizationService.CheckPassesOnJoin(player)

	player.CharacterAdded:Connect(function()
		task.defer(grantClipItBazookaIfOwned, player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, existing in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, existing)
end
