--!strict
-- Main Server Entrypoint for BUILD A STREAMER (v2.0)
-- Wires Remotes, ComplianceAndAnalytics, DataService, MonetizationService, DraftAndTableService,
-- Workspace Table Seat triggers, Pro Rooftop VIP Gate, and the safe Clip-It Paparazzi Bazooka.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local ComplianceAndAnalytics = require(script.Parent.Services.ComplianceAndAnalytics)
local DataService = require(script.Parent.Services.DataService)
local DraftAndTableService = require(script.Parent.Services.DraftAndTableService)
local MonetizationService = require(script.Parent.Services.MonetizationService)

Remotes.Init()
DataService.Init()
MonetizationService.Init()
DraftAndTableService.Init()

-- Safe Clip-It Paparazzi Bazooka Tool (199 R$ Pass - confetti + 2s "CAUGHT IN 4K / CLIPPED!" frame, zero physics griefing)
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
	tool.ToolTip = "📸 Caught in 4K! Click a player to CLIP IT!"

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

		-- Find nearest lobby bystander within 35 studs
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

-- Auto-bind any Workspace ProximityPrompts or Seats inside Workspace.MatchTables (if placed by Builder)
local tablesFolder = Workspace:FindFirstChild("MatchTables")
if tablesFolder then
	for _, model in ipairs(tablesFolder:GetChildren()) do
		local maxSeats = (model:GetAttribute("MaxSeats") :: number?) or 2
		DraftAndTableService.CreateTable(model.Name, maxSeats)
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("Seat") then
				desc:GetPropertyChangedSignal("Occupant"):Connect(function()
					local hum = desc.Occupant
					local char = hum and hum.Parent
					local plr = char and Players:GetPlayerFromCharacter(char)
					if plr then
						DraftAndTableService.SeatPlayer(plr, model.Name, false)
					end
				end)
			end
		end
	end
end

-- Auto-bind Pro Rooftop Gate (Wins >= 10 OR Trophies >= 250 OR 99 R$ Pass)
local rooftopGate = Workspace:FindFirstChild("ProRooftopGate")
if rooftopGate and rooftopGate:IsA("BasePart") then
	rooftopGate.Touched:Connect(function(hit)
		local plr = Players:GetPlayerFromCharacter(hit.Parent)
		if not plr then
			return
		end
		local profile = DataService.GetProfile(plr)
		if not profile then
			return
		end
		local unlocked = (profile.Wins >= GameConfig.REWARDS.ProRooftopMinWins)
			or (profile.Trophies >= GameConfig.REWARDS.ProRooftopMinTrophies)
			or DataService.HasPass(plr, "ProRooftopVIP")

		if not unlocked then
			Remotes.GetEvent("ToastNotification"):FireClient(plr, {
				Message = "🔒 Pro Studio requires 10 Wins, 250 Trophies, or VIP Pass (99 R$)!",
			})
		end
	end)
end
