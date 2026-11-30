--!strict
-- Player data (server authority).
-- - Session-locked UpdateAsync: a second server can't overwrite a profile another server is still using.
-- - Versioned schema + migrations (GameConfig.DATA_VERSION). reconcile() fills new fields without touching old ones.
-- - Autosave every GameConfig.AUTOSAVE_SECONDS, save + release on PlayerRemoving, parallel BindToClose flush.
-- - A failed load NEVER falls back to defaults on a live server (that would wipe progress on the next save):
--   the player is kicked with a retry message instead. Unpublished Studio places run in memory-only mode.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ComplianceAndAnalytics = require(script.Parent.ComplianceAndAnalytics)
local RateLimiter = require(script.Parent.RateLimiter)

local SESSION_LOCK_EXPIRY_SECONDS = 180
local SERVER_SESSION_ID = HttpService:GenerateGUID(false)
local STORE_NAME = "InfluencerBattle_Profiles_v3"
local LEGACY_STORE_NAME = "BuildAStreamer_Profiles_v2"

export type CollectionEntry = { Count: number, Best: { [string]: number }, FirstAt: number }
export type QuestProgress = { Id: string, Progress: number, Claimed: boolean }

export type PlayerProfileData = {
	Version: number,
	Cash: number,
	Trophies: number,
	XP: number,
	Level: number,
	Wins: number,
	MatchesPlayed: number,
	WinStreak: number,
	BestStreak: number,
	LossStreak: number,
	RedemptionUsedThisRun: boolean,
	PendingBrokenStreak: number,
	DiscoveredStreamers: { [string]: boolean },
	Collection: { [string]: CollectionEntry },
	EquippedMain: string,
	Crates: number,
	ClaimedMilestones: { [string]: boolean },
	OwnedCosmetics: { [string]: boolean },
	EquippedChair: string,
	EquippedTitle: string,
	EquippedFinisher: string,
	HasCollectorLuck: boolean,
	LuckBoostUntil: number, -- os.time() when the bought 2x Luck boost ends (0 = none)
	FreeTokens: { Steal: number, Reroll: number, Reveal: number, SeeBest: number, Swap: number, Shuffle: number },
	Daily: { Streak: number, LastClaimDay: number, TotalClaims: number },
	Quests: { Day: number, Daily: { QuestProgress }, Long: { [string]: QuestProgress } },
	WinRoadClaimed: { [string]: boolean },
	Unlocks: { Rooftop: boolean, Arena: boolean },
	Settings: { Music: number, SFX: number, ReduceMotion: boolean, TextScale: number },
	Tutorial: { Done: boolean, Step: number },
	Lifetime: { Rolls: number, CratesOpened: number, RoundsWon: number, TrendingRoundsWon: number },
	ProcessedReceipts: { string },
	-- Session-only (reset on every load, never trusted from storage)
	Session: { JoinedAt: number, PlaytimeClaimed: { [string]: boolean } },
}

local DEFAULT_PROFILE: PlayerProfileData = {
	Version = GameConfig.DATA_VERSION,
	Cash = 250,
	Trophies = 0,
	XP = 0,
	Level = 1,
	Wins = 0,
	MatchesPlayed = 0,
	WinStreak = 0,
	BestStreak = 0,
	LossStreak = 0,
	RedemptionUsedThisRun = false,
	PendingBrokenStreak = 0,
	DiscoveredStreamers = {},
	Collection = {},
	EquippedMain = "",
	Crates = 1,
	ClaimedMilestones = {},
	OwnedCosmetics = { Chair_PlasticLawn = true },
	EquippedChair = "Chair_PlasticLawn",
	EquippedTitle = "",
	EquippedFinisher = "",
	HasCollectorLuck = false,
	LuckBoostUntil = 0,
	FreeTokens = { Steal = 0, Reroll = 0, Reveal = 0, SeeBest = 0, Swap = 0, Shuffle = 0 }, -- power-ups are bought with Robux only
	Daily = { Streak = 0, LastClaimDay = -1, TotalClaims = 0 },
	Quests = { Day = -1, Daily = {}, Long = {} },
	WinRoadClaimed = {},
	Unlocks = { Rooftop = false, Arena = false },
	Settings = { Music = 0.5, SFX = 0.8, ReduceMotion = false, TextScale = 1 },
	Tutorial = { Done = false, Step = 1 },
	Lifetime = { Rolls = 0, CratesOpened = 0, RoundsWon = 0, TrendingRoundsWon = 0 },
	ProcessedReceipts = {},
	Session = { JoinedAt = 0, PlaytimeClaimed = {} },
}

local DataService = {}
local profiles: { [number]: PlayerProfileData } = {}
local dirty: { [number]: boolean } = {}
local passOwnershipCache: { [number]: { [string]: boolean } } = {}
local loadedCallbacks: { (player: Player, data: PlayerProfileData) -> () } = {}
local snapshotHooks: { (player: Player, data: PlayerProfileData, snapshot: { [string]: any }) -> () } = {}
local isShuttingDown = false

local store: DataStore? = nil
local legacyStore: DataStore? = nil
pcall(function()
	if not RunService:IsStudio() or game.PlaceId ~= 0 then
		store = DataStoreService:GetDataStore(STORE_NAME)
		legacyStore = DataStoreService:GetDataStore(LEGACY_STORE_NAME)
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
		elseif type(v) == "table" and type(target[k]) == "table" and next(v) ~= nil then
			-- Only recurse into template tables that define keys (record shapes). Empty templates are maps/lists.
			reconcile(target[k], v)
		end
	end
end

-- Schema migrations. Each step upgrades from version N-1 to N.
local function migrate(data: any)
	local v = tonumber(data.Version) or 2
	if v < 3 then
		-- v2 (Build a Streamer) -> v3 (Influencer Battle)
		-- Paid credits no longer exist; convert anything a tester owned into free tokens so nothing is lost.
		local paid = data.PaidCredits
		if type(paid) == "table" then
			data.FreeTokens = data.FreeTokens or { Steal = 0, Reroll = 0 }
			data.FreeTokens.Reroll = (data.FreeTokens.Reroll or 0) + (tonumber(paid.Reroll) or 0)
			data.FreeTokens.Steal = (data.FreeTokens.Steal or 0) + (tonumber(paid.Steal) or 0)
			data.Cash = (tonumber(data.Cash) or 0)
				+ 50
					* ((tonumber(paid.SeeBest) or 0) + (tonumber(paid.RevealAll) or 0) + (tonumber(paid.Shuffle) or 0))
		end
		data.PaidCredits = nil
		-- Discovered characters become collection entries (best stats unknown -> 0 until rolled again).
		data.Collection = data.Collection or {}
		if type(data.DiscoveredStreamers) == "table" then
			for id, seen in pairs(data.DiscoveredStreamers) do
				if seen and data.Collection[id] == nil then
					data.Collection[id] = { Count = 1, Best = {}, FirstAt = os.time() }
				end
			end
		end
		data.Version = 3
	end
end

local function sanitize(data: PlayerProfileData)
	-- Clamp numbers so a corrupted entry can't break the economy.
	data.Cash = math.max(0, math.floor(tonumber(data.Cash) or 0))
	data.Trophies = math.max(0, math.floor(tonumber(data.Trophies) or 0))
	data.Crates = math.clamp(math.floor(tonumber(data.Crates) or 0), 0, 999)
	data.FreeTokens.Reroll = math.clamp(math.floor(tonumber(data.FreeTokens.Reroll) or 0), 0, 999)
	data.FreeTokens.Steal = math.clamp(math.floor(tonumber(data.FreeTokens.Steal) or 0), 0, 999)
	for _, k in ipairs({ "Reveal", "SeeBest", "Swap", "Shuffle" }) do
		local t = data.FreeTokens :: any
		t[k] = math.clamp(math.floor(tonumber(t[k]) or 0), 0, 999)
	end
	data.Settings.Music = math.clamp(tonumber(data.Settings.Music) or 0.5, 0, 1)
	data.Settings.SFX = math.clamp(tonumber(data.Settings.SFX) or 0.8, 0, 1)
	-- Session data is never trusted from storage.
	data.Session = { JoinedAt = os.time(), PlaytimeClaimed = {} }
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
	local _ = player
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

function DataService.MarkDirty(player: Player)
	dirty[player.UserId] = true
end

function DataService.OnProfileLoaded(callback: (player: Player, data: PlayerProfileData) -> ())
	table.insert(loadedCallbacks, callback)
end

function DataService.RegisterSnapshotHook(
	hook: (
		player: Player,
		data: PlayerProfileData,
		snapshot: { [string]: any }
	) -> ()
)
	table.insert(snapshotHooks, hook)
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

function DataService.HasRooftopAccess(player: Player, data: PlayerProfileData): boolean
	return data.Unlocks.Rooftop
		or data.Wins >= GameConfig.REWARDS.ProRooftopMinWins
		or data.Trophies >= GameConfig.REWARDS.ProRooftopMinTrophies
		or DataService.HasPass(player, "ProRooftopVIP")
end

function DataService.Toast(player: Player, message: string, sound: string?)
	Remotes.GetEvent("ToastNotification"):FireClient(player, { Message = message, Sound = sound })
end

function DataService.RefreshOverheadTag(player: Player)
	local data = profiles[player.UserId]
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not data or not head then
		return
	end

	local bb = head:FindFirstChild("InfluencerTag") :: BillboardGui?
	if not bb then
		local created = Instance.new("BillboardGui")
		created.Name = "InfluencerTag"
		created.Size = UDim2.new(0, 240, 0, 56)
		created.StudsOffset = Vector3.new(0, 2.8, 0)
		created.MaxDistance = 90
		created.LightInfluence = 0
		created.Parent = head

		local topLine = Instance.new("TextLabel")
		topLine.Name = "TopLine"
		topLine.Size = UDim2.new(1, 0, 0, 26)
		topLine.BackgroundTransparency = 1
		topLine.TextColor3 = Color3.fromRGB(255, 220, 80)
		topLine.TextStrokeTransparency = 0
		topLine.Font = Enum.Font.FredokaOne
		topLine.TextSize = 18
		topLine.Parent = created

		local subLine = Instance.new("TextLabel")
		subLine.Name = "SubLine"
		subLine.Size = UDim2.new(1, 0, 0, 22)
		subLine.Position = UDim2.new(0, 0, 0, 26)
		subLine.BackgroundTransparency = 1
		subLine.TextColor3 = Color3.fromRGB(235, 240, 255)
		subLine.TextStrokeTransparency = 0
		subLine.Font = Enum.Font.FredokaOne
		subLine.TextSize = 14
		subLine.Parent = created
		bb = created
	end
	assert(bb, "overhead tag")

	local topLbl = bb:FindFirstChild("TopLine") :: TextLabel?
	local subLbl = bb:FindFirstChild("SubLine") :: TextLabel?
	local title = if data.EquippedTitle ~= "" then data.EquippedTitle else DataService.GetRankName(data.Trophies)
	if topLbl then
		topLbl.Text = string.format("Lv %d · %s", data.Level, title)
	end
	if subLbl then
		local streak = if data.WinStreak >= 2 then string.format("  🔥%d", data.WinStreak) else ""
		subLbl.Text = string.format("🏆 %d%s", data.Trophies, streak)
	end
end

function DataService.BuildSnapshot(player: Player): { [string]: any }?
	local data = profiles[player.UserId]
	if not data then
		return nil
	end
	local snapshot: { [string]: any } = {
		Cash = data.Cash,
		Trophies = data.Trophies,
		XP = data.XP,
		Level = data.Level,
		Wins = data.Wins,
		MatchesPlayed = data.MatchesPlayed,
		WinStreak = data.WinStreak,
		BestStreak = data.BestStreak,
		LossStreak = data.LossStreak,
		PendingBrokenStreak = data.PendingBrokenStreak,
		RedemptionUsedThisRun = data.RedemptionUsedThisRun,
		DiscoveredCount = DataService.CountDiscovered(data),
		DiscoveredStreamers = data.DiscoveredStreamers,
		Collection = data.Collection,
		EquippedMain = data.EquippedMain,
		Crates = data.Crates,
		ClaimedMilestones = data.ClaimedMilestones,
		OwnedCosmetics = data.OwnedCosmetics,
		EquippedChair = data.EquippedChair,
		EquippedTitle = data.EquippedTitle,
		EquippedFinisher = data.EquippedFinisher,
		HasCollectorLuck = data.HasCollectorLuck,
		LuckBoostUntil = data.LuckBoostUntil or 0,
		HasProRooftopPass = DataService.HasPass(player, "ProRooftopVIP"),
		HasRooftopAccess = DataService.HasRooftopAccess(player, data),
		ArenaUnlocked = data.Unlocks.Arena or data.Wins >= GameConfig.ARENA_UNLOCK_WINS,
		ArePaidRandomItemsRestricted = ComplianceAndAnalytics.ArePaidRandomItemsRestricted(player),
		FreeTokens = data.FreeTokens,
		WinRoadClaimed = data.WinRoadClaimed,
		Settings = data.Settings,
		Tutorial = data.Tutorial,
		Lifetime = data.Lifetime,
		RankName = DataService.GetRankName(data.Trophies),
		ServerTime = os.time(),
	}
	for _, hook in ipairs(snapshotHooks) do
		local ok, err = pcall(hook, player, data, snapshot)
		if not ok then
			warn("[DataService] snapshot hook failed:", err)
		end
	end
	return snapshot
end

function DataService.SyncToClient(player: Player)
	local snapshot = DataService.BuildSnapshot(player)
	if not snapshot then
		return
	end
	dirty[player.UserId] = true
	DataService.RefreshOverheadTag(player)
	Remotes.GetEvent("ProfileUpdated"):FireClient(player, snapshot)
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
	if data.ClaimedMilestones[key] or DataService.CountDiscovered(data) < milestoneCount then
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
				data.FreeTokens.Steal += m.FreeSteals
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
			Remotes.GetEvent("RewardPopup"):FireClient(player, {
				Title = "INDEX MILESTONE!",
				Lines = { m.Label },
				Sound = "LevelUp",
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
		if item.CostCash < 0 then
			DataService.Toast(player, "Unlock this from rewards!", "Deny")
			return
		end
		if data.Cash < item.CostCash then
			DataService.Toast(player, "Not enough cash yet!", "Deny")
			return
		end
		data.Cash -= item.CostCash
		data.OwnedCosmetics[cosmeticId] = true
		DataService.Toast(player, "Unlocked " .. item.Name .. "!", "Cash")
	end
	if item.Category == "Chair" then
		data.EquippedChair = cosmeticId
	elseif item.Category == "Title" then
		data.EquippedTitle = if data.EquippedTitle == item.Name then "" else item.Name
	elseif item.Category == "Finisher" then
		data.EquippedFinisher = if data.EquippedFinisher == cosmeticId then "" else cosmeticId
	end
	DataService.SyncToClient(player)
end

-- Grants a bag of rewards (shared by daily, quests, Win Road, playtime). Returns display lines.
function DataService.GrantRewardBag(player: Player, bag: { [string]: any }): { string }
	local data = profiles[player.UserId]
	local lines = {}
	if not data then
		return lines
	end
	if type(bag.Cash) == "number" and bag.Cash > 0 then
		data.Cash += bag.Cash
		table.insert(lines, string.format("+$%d", bag.Cash))
	end
	if type(bag.Crates) == "number" and bag.Crates > 0 then
		data.Crates += bag.Crates
		table.insert(lines, string.format("+%d Fan Mail", bag.Crates))
	end
	if type(bag.Rerolls) == "number" and bag.Rerolls > 0 then
		data.FreeTokens.Reroll += bag.Rerolls
		table.insert(lines, string.format("+%d Reroll", bag.Rerolls))
	end
	if type(bag.Steals) == "number" and bag.Steals > 0 then
		data.FreeTokens.Steal += bag.Steals
		table.insert(lines, string.format("+%d Steal", bag.Steals))
	end
	if type(bag.CosmeticId) == "string" then
		local item = (GameConfig.COSMETIC_SHOP :: any)[bag.CosmeticId]
		data.OwnedCosmetics[bag.CosmeticId] = true
		table.insert(lines, (if item then item.Name else bag.CosmeticId) .. " unlocked")
	end
	if bag.Unlock == "Rooftop" then
		data.Unlocks.Rooftop = true
		table.insert(lines, "PRO ROOFTOP unlocked")
	end
	dirty[player.UserId] = true
	return lines
end

function DataService.SavePlayer(playerId: number, releaseLock: boolean): boolean
	local data = profiles[playerId]
	if not data then
		return false
	end
	if not store then
		dirty[playerId] = false
		return true -- memory-only (unpublished Studio place)
	end
	local snapshot: any = deepCopy(data)
	snapshot.Session = nil
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync("u_" .. tostring(playerId), function(existing: any): any
			if type(existing) == "table" and existing._LockOwner and existing._LockOwner ~= SERVER_SESSION_ID then
				local age = os.time() - (tonumber(existing._LockTime) or 0)
				if age < SESSION_LOCK_EXPIRY_SECONDS then
					return nil -- another live server owns this profile: abort the write
				end
			end
			return {
				Data = snapshot,
				_LockOwner = if releaseLock then nil else SERVER_SESSION_ID,
				_LockTime = if releaseLock then nil else os.time(),
			}
		end)
	end)
	if ok then
		dirty[playerId] = false
	else
		warn("[DataService] save failed for", playerId, err)
	end
	return ok
end

local function tryLoadLegacy(userId: number): any
	if not legacyStore then
		return nil
	end
	local ok, result = pcall(function()
		return (legacyStore :: DataStore):GetAsync("u_" .. tostring(userId))
	end)
	if ok and type(result) == "table" then
		return if result.Data then result.Data else result
	end
	return nil
end

function DataService.LoadPlayer(player: Player)
	if isShuttingDown then
		return
	end

	local loadedData: any = nil
	if store then
		local claimed = false
		local lockedElsewhere = false
		for _ = 1, 4 do
			local ok, result = pcall(function()
				return (store :: DataStore):UpdateAsync("u_" .. tostring(player.UserId), function(existing: any): any
					local inner = if type(existing) == "table" and existing.Data then existing.Data else nil
					if
						type(existing) == "table"
						and existing._LockOwner
						and existing._LockOwner ~= SERVER_SESSION_ID
					then
						local age = os.time() - (tonumber(existing._LockTime) or 0)
						if age < SESSION_LOCK_EXPIRY_SECONDS then
							lockedElsewhere = true
							return nil
						end
					end
					return {
						Data = inner or false, -- false = brand-new player (filled below, after legacy import)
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
		if not claimed and RunService:IsStudio() and not lockedElsewhere then
			-- Studio play-test without "Enable Studio Access to API Services": play on a throwaway profile that never
			-- saves, instead of kicking. Live servers still kick so a real save is never overwritten.
			warn("[DataService] DataStore unavailable in Studio; using a temporary profile (nothing will be saved).")
			store = nil
			legacyStore = nil
			claimed = true
			loadedData = nil
		end
		if not claimed then
			player:Kick(
				if lockedElsewhere
					then "Your profile is still saving from another server. Please rejoin in a few seconds."
					else "We couldn't load your save right now (Roblox data servers are busy). Your progress is safe. Please rejoin."
			)
			return
		end
		if loadedData == false then
			loadedData = tryLoadLegacy(player.UserId) -- import a Build a Streamer save once, if one exists
		end
	end

	if not player:IsDescendantOf(Players) then
		if store then
			pcall(function()
				(store :: DataStore):UpdateAsync("u_" .. tostring(player.UserId), function(existing)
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

	local profile: any = if type(loadedData) == "table" then loadedData else deepCopy(DEFAULT_PROFILE)
	migrate(profile)
	reconcile(profile, DEFAULT_PROFILE)
	sanitize(profile)
	profiles[player.UserId] = profile
	dirty[player.UserId] = true
	for _, cb in ipairs(loadedCallbacks) do
		task.spawn(cb, player, profile)
	end
	DataService.SyncToClient(player)
end

function DataService.SaveAndRelease(player: Player)
	local uid = player.UserId
	if profiles[uid] then
		DataService.SavePlayer(uid, true)
		profiles[uid] = nil
		dirty[uid] = nil
	end
	passOwnershipCache[uid] = nil
end

function DataService.IsPersistent(): boolean
	return store ~= nil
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

	-- Autosave: only profiles that changed, staggered so a full server doesn't burst the DataStore budget.
	task.spawn(function()
		while not isShuttingDown do
			task.wait(GameConfig.AUTOSAVE_SECONDS)
			for uid, isDirty in pairs(dirty) do
				if isDirty and profiles[uid] and not isShuttingDown then
					DataService.SavePlayer(uid, false)
					task.wait(0.5)
				end
			end
		end
	end)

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
