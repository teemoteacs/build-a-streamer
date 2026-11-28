--!strict
-- Hardened Player Profile & Persistence Service:
-- - SE-1: Session-locked UpdateAsync (prevents server-hop overwrite race conditions)
-- - SE-3: ProcessedReceipts ring buffer + synchronous SavePlayer() for idempotent ProcessReceipt
-- - SE-5: Rate-limited RemoteEvents
-- - SE-6: Parallel game:BindToClose flush with deadline guard

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ComplianceAndAnalytics = require(script.Parent.ComplianceAndAnalytics)
local RateLimiter = require(script.Parent.RateLimiter)

local SESSION_LOCK_EXPIRY_SECONDS = 180 -- Auto-expire stale lock if a server crashed
local SERVER_SESSION_ID = HttpService:GenerateGUID(false)

export type PlayerProfileData = {
	Cash: number,
	Trophies: number,
	Wins: number,
	MatchesPlayed: number,
	WinStreak: number,
	BestStreak: number,
	LossStreak: number,
	RedemptionUsedThisRun: boolean,
	PendingBrokenStreak: number,
	DiscoveredStreamers: { [string]: boolean },
	ClaimedMilestones: { [string]: boolean },
	OwnedCosmetics: { [string]: boolean },
	EquippedChair: string,
	EquippedTitle: string,
	HasCollectorLuck: boolean,
	FreeTokens: {
		Steal: number,
		Reroll: number,
	},
	PaidCredits: {
		SeeBest: number,
		Reroll: number,
		Shuffle: number,
		RevealAll: number,
		Steal: number,
		ExtraSpin: number,
	},
	ProcessedReceipts: { string },
}

local DEFAULT_PROFILE: PlayerProfileData = {
	Cash = 100,
	Trophies = 0,
	Wins = 0,
	MatchesPlayed = 0,
	WinStreak = 0,
	BestStreak = 0,
	LossStreak = 0,
	RedemptionUsedThisRun = false,
	PendingBrokenStreak = 0,
	DiscoveredStreamers = {},
	ClaimedMilestones = {},
	OwnedCosmetics = { Chair_PlasticLawn = true },
	EquippedChair = "Chair_PlasticLawn",
	EquippedTitle = "",
	HasCollectorLuck = false,
	FreeTokens = {
		Steal = 0,
		Reroll = 1,
	},
	PaidCredits = {
		SeeBest = 0,
		Reroll = 0,
		Shuffle = 0,
		RevealAll = 0,
		Steal = 0,
		ExtraSpin = 0,
	},
	ProcessedReceipts = {},
}

local DataService = {}
local profiles: { [number]: PlayerProfileData } = {}
local passOwnershipCache: { [number]: { [string]: boolean } } = {}
local isShuttingDown = false

local store = nil
pcall(function()
	if not RunService:IsStudio() or game.PlaceId ~= 0 then
		store = DataStoreService:GetDataStore("BuildAStreamer_Profiles_v2")
	end
end)

local function deepCopy<T>(tbl: T): T
	if type(tbl) ~= "table" then
		return tbl
	end
	local copy: any = {}
	for k, v in pairs(tbl :: any) do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function reconcile(target: any, template: any)
	for k, v in pairs(template) do
		if target[k] == nil then
			target[k] = deepCopy(v)
		elseif type(v) == "table" and type(target[k]) == "table" then
			reconcile(target[k], v)
		end
	end
end

function DataService.CountDiscovered(data: PlayerProfileData): number
	local n = 0
	for _, seen in pairs(data.DiscoveredStreamers) do
		if seen then
			n += 1
		end
	end
	return n
end

function DataService.GetCashMultiplier(player: Player, data: PlayerProfileData): number
	local mult = 1.0
	for _, rank in ipairs(GameConfig.TROPHY_RANKS) do
		if data.Trophies >= rank.MinTrophies then
			mult = rank.CashMultiplier
		end
	end
	if DataService.HasPass(player, "ProRooftopVIP") then
		mult = math.max(mult, 1.25)
	end
	return mult
end

function DataService.SetPassOwned(player: Player, passKey: string, owned: boolean)
	if not passOwnershipCache[player.UserId] then
		passOwnershipCache[player.UserId] = {}
	end
	passOwnershipCache[player.UserId][passKey] = owned
	DataService.SyncToClient(player)
end

function DataService.HasPass(player: Player, passKey: string): boolean
	local map = passOwnershipCache[player.UserId]
	return (map and map[passKey] == true) or false
end

function DataService.GetProfile(player: Player): PlayerProfileData?
	return profiles[player.UserId]
end

function DataService.GetRankName(trophies: number): string
	local name = GameConfig.TROPHY_RANKS[1].Name
	for _, rank in ipairs(GameConfig.TROPHY_RANKS) do
		if trophies >= rank.MinTrophies then
			name = rank.Name
		end
	end
	return name
end

function DataService.RefreshOverheadTag(player: Player)
	local data = profiles[player.UserId]
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not data or not head then
		return
	end

	local existingBb = head:FindFirstChild("StreamerRankBillboard") :: BillboardGui?
	local bb: BillboardGui
	if existingBb then
		bb = existingBb
	else
		local created = Instance.new("BillboardGui")
		created.Name = "StreamerRankBillboard"
		created.Size = UDim2.new(0, 220, 0, 52)
		created.StudsOffset = Vector3.new(0, 2.7, 0)
		created.MaxDistance = 90
		created.Parent = head

		local topLine = Instance.new("TextLabel")
		topLine.Name = "TopLine"
		topLine.Size = UDim2.new(1, 0, 0, 24)
		topLine.BackgroundTransparency = 1
		topLine.TextColor3 = Color3.fromRGB(255, 214, 64)
		topLine.TextStrokeTransparency = 0.15
		topLine.Font = Enum.Font.GothamBlack
		topLine.TextSize = 14
		topLine.Parent = created

		local subLine = Instance.new("TextLabel")
		subLine.Name = "SubLine"
		subLine.Size = UDim2.new(1, 0, 0, 20)
		subLine.Position = UDim2.new(0, 0, 0, 24)
		subLine.BackgroundTransparency = 1
		subLine.TextColor3 = Color3.fromRGB(220, 232, 255)
		subLine.TextStrokeTransparency = 0.2
		subLine.Font = Enum.Font.GothamBold
		subLine.TextSize = 12
		subLine.Parent = created
		bb = created
	end

	local topLbl = bb:FindFirstChild("TopLine") :: TextLabel?
	local subLbl = bb:FindFirstChild("SubLine") :: TextLabel?
	local rankStr = DataService.GetRankName(data.Trophies)
	local titleSuffix = if data.EquippedTitle ~= "" then (" • [" .. data.EquippedTitle .. "]") else ""
	if topLbl then
		topLbl.Text = "🎬 " .. rankStr .. titleSuffix
	end
	if subLbl then
		subLbl.Text = string.format("🏆 %d  |  🔥 Streak: %d  |  %dW", data.Trophies, data.WinStreak, data.Wins)
	end
end

function DataService.SyncToClient(player: Player)
	local data = profiles[player.UserId]
	if not data then
		return
	end
	DataService.RefreshOverheadTag(player)
	Remotes.GetEvent("ProfileUpdated"):FireClient(player, {
		Cash = data.Cash,
		Trophies = data.Trophies,
		Wins = data.Wins,
		MatchesPlayed = data.MatchesPlayed,
		WinStreak = data.WinStreak,
		BestStreak = data.BestStreak,
		LossStreak = data.LossStreak,
		PendingBrokenStreak = data.PendingBrokenStreak,
		RedemptionUsedThisRun = data.RedemptionUsedThisRun,
		DiscoveredCount = DataService.CountDiscovered(data),
		DiscoveredStreamers = data.DiscoveredStreamers,
		ClaimedMilestones = data.ClaimedMilestones,
		OwnedCosmetics = data.OwnedCosmetics,
		EquippedChair = data.EquippedChair,
		EquippedTitle = data.EquippedTitle,
		HasCollectorLuck = data.HasCollectorLuck,
		Has2xLuckPass = DataService.HasPass(player, "MythicLuck2x"),
		HasProRooftopPass = DataService.HasPass(player, "ProRooftopVIP"),
		ArePaidRandomItemsRestricted = ComplianceAndAnalytics.ArePaidRandomItemsRestricted(player),
		FreeTokens = data.FreeTokens,
		PaidCredits = data.PaidCredits,
	})
end

function DataService.MarkStreamerDiscovered(player: Player, streamerId: string): (boolean, number)
	local data = profiles[player.UserId]
	if not data then
		return false, 0
	end
	local isNew = not data.DiscoveredStreamers[streamerId]
	if isNew then
		data.DiscoveredStreamers[streamerId] = true
	end
	return isNew, DataService.CountDiscovered(data)
end

function DataService.ClaimIndexMilestone(player: Player, milestoneCount: number)
	local data = profiles[player.UserId]
	if not data then
		return
	end
	local key = tostring(milestoneCount)
	if data.ClaimedMilestones[key] then
		return
	end
	local discovered = DataService.CountDiscovered(data)
	if discovered < milestoneCount then
		return
	end

	for _, m in ipairs(GameConfig.INDEX_MILESTONES) do
		if m.Count == milestoneCount then
			data.ClaimedMilestones[key] = true
			if m.Cash then
				data.Cash += m.Cash
			end
			if m.FreeRerolls then
				data.FreeTokens.Reroll += m.FreeRerolls
			end
			if m.FreeSteals then
				data.FreeTokens.Steal =
					math.min(GameConfig.PITY.MaxHeldFreeStealTokens, data.FreeTokens.Steal + m.FreeSteals)
			end
			if m.CosmeticId then
				data.OwnedCosmetics[m.CosmeticId] = true
			end
			if m.BonusLuck then
				data.HasCollectorLuck = true
			end
			if m.Title then
				data.EquippedTitle = m.Title
			end
			Remotes.GetEvent("ToastNotification"):FireClient(player, {
				Message = "🏆 Milestone Claimed: " .. m.Label,
			})
			DataService.SyncToClient(player)
			break
		end
	end
end

function DataService.BuyOrEquipCosmetic(player: Player, cosmeticId: string)
	local data = profiles[player.UserId]
	local item = (GameConfig.COSMETIC_SHOP :: any)[cosmeticId]
	if not data or not item then
		return
	end

	if not data.OwnedCosmetics[cosmeticId] then
		if data.Cash < item.CostCash then
			Remotes.GetEvent("ToastNotification"):FireClient(player, { Message = "Not enough Cash!" })
			return
		end
		data.Cash -= item.CostCash
		data.OwnedCosmetics[cosmeticId] = true
	end

	if item.Category == "Chair" then
		data.EquippedChair = cosmeticId
	elseif item.Category == "Title" then
		data.EquippedTitle = item.Name
	end
	DataService.SyncToClient(player)
end

-- Saves profile via UpdateAsync while verifying/maintaining session ownership (SE-1 & SE-3)
function DataService.SavePlayer(playerId: number, releaseLock: boolean): boolean
	local data = profiles[playerId]
	if not data then
		return false
	end
	if not store then
		return true -- Studio local offline mode
	end

	local snapshot = deepCopy(data)
	local ok = pcall(function()
		store:UpdateAsync("u_" .. tostring(playerId), function(existing: any): any
			if type(existing) == "table" and existing._LockOwner and existing._LockOwner ~= SERVER_SESSION_ID then
				local age = os.time() - (tonumber(existing._LockTime) or 0)
				if age < SESSION_LOCK_EXPIRY_SECONDS then
					-- Another active server stole the lock; abort write to prevent data clobbering
					return nil
				end
			end
			return {
				Data = snapshot,
				_LockOwner = if releaseLock then nil else SERVER_SESSION_ID,
				_LockTime = if releaseLock then nil else os.time(),
			}
		end)
	end)
	return ok
end

function DataService.LoadPlayer(player: Player)
	if isShuttingDown then
		return
	end

	local loadedData: any = nil
	if store then
		local claimed = false
		for _ = 1, 3 do
			local ok, result = pcall(function()
				return store:UpdateAsync("u_" .. tostring(player.UserId), function(existing: any): any
					-- Migrate legacy unwrapped table if encountered
					local inner = if type(existing) == "table" and existing.Data then existing.Data else existing
					if
						type(existing) == "table"
						and existing._LockOwner
						and existing._LockOwner ~= SERVER_SESSION_ID
					then
						local age = os.time() - (tonumber(existing._LockTime) or 0)
						if age < SESSION_LOCK_EXPIRY_SECONDS then
							return nil
						end
					end
					return {
						Data = inner or deepCopy(DEFAULT_PROFILE),
						_LockOwner = SERVER_SESSION_ID,
						_LockTime = os.time(),
					}
				end)
			end)
			if ok and type(result) == "table" and result._LockOwner == SERVER_SESSION_ID then
				loadedData = result.Data
				claimed = true
				break
			end
			task.wait(1.5)
		end

		if not claimed then
			player:Kick("Your profile is still saving from a previous server. Please rejoin in a few seconds.")
			return
		end
	end

	if not player:IsDescendantOf(Players) then
		if store then
			pcall(function()
				store:UpdateAsync("u_" .. tostring(player.UserId), function(existing)
					if type(existing) == "table" and existing._LockOwner == SERVER_SESSION_ID then
						existing._LockOwner = nil
						existing._LockTime = nil
					end
					return existing
				end)
			end)
		end
		return
	end

	local profile: PlayerProfileData = loadedData or deepCopy(DEFAULT_PROFILE)
	reconcile(profile, DEFAULT_PROFILE)
	profiles[player.UserId] = profile
	DataService.SyncToClient(player)
end

function DataService.SaveAndRelease(player: Player)
	local uid = player.UserId
	if profiles[uid] then
		DataService.SavePlayer(uid, true)
		profiles[uid] = nil
	end
	passOwnershipCache[uid] = nil
end

function DataService.Init()
	local shopLimiter = RateLimiter.New(6, 2.0)

	Remotes.GetEvent("ClaimMilestone").OnServerEvent:Connect(function(player, payload)
		if not shopLimiter:Allow(player) then
			return
		end
		if type(payload) == "table" and type(payload.MilestoneCount) == "number" then
			DataService.ClaimIndexMilestone(player, payload.MilestoneCount)
		end
	end)

	Remotes.GetEvent("BuyCosmetic").OnServerEvent:Connect(function(player, payload)
		if not shopLimiter:Allow(player) then
			return
		end
		if type(payload) == "table" and type(payload.CosmeticId) == "string" then
			DataService.BuyOrEquipCosmetic(player, payload.CosmeticId)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		DataService.SaveAndRelease(player)
		ComplianceAndAnalytics.CleanupPlayer(player)
	end)

	-- SE-6: Parallel BindToClose save barrier with 25s timeout safety
	game:BindToClose(function()
		isShuttingDown = true
		local activeIds = {}
		for uid in pairs(profiles) do
			table.insert(activeIds, uid)
		end
		if #activeIds == 0 then
			return
		end

		local remaining = #activeIds
		for _, uid in ipairs(activeIds) do
			task.spawn(function()
				DataService.SavePlayer(uid, true)
				profiles[uid] = nil
				remaining -= 1
			end)
		end

		local deadline = os.clock() + 25
		while remaining > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataService
