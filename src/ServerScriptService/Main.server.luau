--!strict
-- INFLUENCER BATTLE server bootstrap.
-- Order: Remotes → Data → Progression → Roster (collection) → Leaderboards → Monetization → Tables → World.
-- Also hosts the cosmetic Confetti Clip Cannon pass tool and the W / L / HYPE chat reaction bubbles.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local ComplianceAndAnalytics = require(script.Parent.Services.ComplianceAndAnalytics)
local DataService = require(script.Parent.Services.DataService)
local DraftAndTableService = require(script.Parent.Services.DraftAndTableService)
local LeaderboardService = require(script.Parent.Services.LeaderboardService)
local MonetizationService = require(script.Parent.Services.MonetizationService)
local ProgressionService = require(script.Parent.Services.ProgressionService)
local RateLimiter = require(script.Parent.Services.RateLimiter)
local RosterService = require(script.Parent.Services.RosterService)
local WorldBuilderService = require(script.Parent.Services.WorldBuilderService)

Remotes.Init()
DataService.Init()
ProgressionService.Init()
RosterService.Init()
LeaderboardService.Init()
MonetizationService.Init()
DraftAndTableService.Init()
WorldBuilderService.Init()

-- Confetti Clip Cannon (cosmetic pass): a 2s CLIPPED! frame on a nearby friend. No gameplay effect.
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
	tool.ToolTip = "📸 Click near a friend to CLIP IT!"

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
				Message = "📸 CLIPPED " .. closestTarget.DisplayName .. "!",
			})
		end
	end)

	tool.Parent = backpack
end

local function applyWalkSpeed(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if humanoid then
		humanoid.WalkSpeed = GameConfig.PLAYER_WALK_SPEED
	end
end

local function onPlayerAdded(player: Player)
	-- Hooked before the save loads (that can take seconds), so the first spawn is fast too.
	player.CharacterAdded:Connect(applyWalkSpeed)
	if player.Character then
		task.spawn(applyWalkSpeed, player.Character)
	end
	ComplianceAndAnalytics.LoadPlayerPolicy(player)
	DataService.LoadPlayer(player)
	MonetizationService.CheckPassesOnJoin(player)

	player.CharacterAdded:Connect(function()
		task.defer(grantClipItBazookaIfOwned, player)
		task.delay(0.4, function()
			DataService.RefreshOverheadTag(player)
		end)
	end)
end

-- Live Stream Chat Reaction Bubbles ("W", "L", "HYPE") in the Lobby & Showdown Arena
local REACTION_STYLES: { [string]: { Text: string, Color: Color3 } } = {
	W = { Text = "W IN THE CHAT!", Color = Color3.fromRGB(72, 242, 128) },
	L = { Text = "L + RATIO!", Color = Color3.fromRGB(255, 78, 92) },
	HYPE = { Text = "CLIP THAT!!", Color = Color3.fromRGB(255, 208, 52) },
}
local reactionLimiter = RateLimiter.New(4, 2.0)

Remotes.GetEvent("ChatReaction").OnServerEvent:Connect(function(player, payload)
	if not reactionLimiter:Allow(player) or type(payload) ~= "table" then
		return
	end
	local style = REACTION_STYLES[tostring(payload.Reaction)]
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not style or not head then
		return
	end

	local floater = Instance.new("Part")
	floater.Anchored = true
	floater.CanCollide = false
	floater.Transparency = 1
	floater.Size = Vector3.new(1, 1, 1)
	floater.CFrame = head.CFrame * CFrame.new(math.random(-15, 15) / 10, 3.6, 0)
	floater.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 190, 0, 42)
	bb.MaxDistance = 110
	bb.Parent = floater

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = style.Color
	lbl.TextStrokeTransparency = 0.1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextScaled = true
	lbl.Text = style.Text
	lbl.Parent = bb

	TweenService:Create(floater, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = floater.CFrame * CFrame.new(0, 4.2, 0),
	}):Play()
	Debris:AddItem(floater, 1.25)
end)

Players.PlayerAdded:Connect(onPlayerAdded)
for _, existing in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, existing)
end

-- STUDIO-ONLY test hook (never exists on a live server): lets play-test tooling grant unlocks and seat players.
-- Usage from the Studio command bar (Server): game.ServerStorage.IB_DebugStudioOnly:Invoke("Arena", player)
if game:GetService("RunService"):IsStudio() then
	local debugFn = Instance.new("BindableFunction")
	debugFn.Name = "IB_DebugStudioOnly"
	debugFn.OnInvoke = function(command: string, player: Player, arg: any)
		local data = DataService.GetProfile(player)
		if not data then
			return "no profile"
		end
		if command == "Arena" then
			data.Unlocks.Arena = true
		elseif command == "Rooftop" then
			data.Unlocks.Rooftop = true
		elseif command == "Trophies" then
			data.Trophies += tonumber(arg) or 100
		elseif command == "Crates" then
			data.Crates += tonumber(arg) or 3
		elseif command == "Chair" then
			data.OwnedCosmetics[arg] = true
			data.EquippedChair = arg
		elseif command == "SkipTutorial" then
			data.Tutorial.Done = true
		elseif command == "Seat" then
			return DraftAndTableService.SeatPlayer(player, arg, false)
		end
		DataService.SyncToClient(player)
		return "ok"
	end
	debugFn.Parent = game:GetService("ServerStorage")
end
