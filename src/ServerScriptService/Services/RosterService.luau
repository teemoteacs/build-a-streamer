--!strict
-- Collection (server authority): every influencer a player rolls is recorded with a roll count and the best value
-- they've ever rolled in each stat. Players equip one owned influencer as their cosmetic "Main".
-- Fan Mail crates are EARNED ONLY and roll a free influencer with the same published odds as the draft.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local OddsCalculator = require(ReplicatedStorage.Shared.OddsCalculator)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StreamerPublicConfig = require(ReplicatedStorage.Shared.StreamerPublicConfig)
local StreamerSecretStats = require(ServerStorage.Private.StreamerSecretStats)

local DataService = require(script.Parent.DataService)
local ProgressionService = require(script.Parent.ProgressionService)
local RateLimiter = require(script.Parent.RateLimiter)

local RosterService = {}
local rng = Random.new()

local RARITY_RANK: { [string]: number } = {}
for i, r in ipairs(GameConfig.RARITY_ORDER) do
	RARITY_RANK[r] = i
end

function RosterService.LuckContext(player: Player?): OddsCalculator.PlayerLuckContext
	local profile = if player then DataService.GetProfile(player) else nil
	return {
		Has2xLuckPass = if profile then (profile.LuckBoostUntil or 0) > os.time() else false, -- bought 2x Luck boost
		HasCollectorBonus = if profile then profile.HasCollectorLuck else false,
		ComebackPityActive = if profile
			then profile.LossStreak >= GameConfig.PITY.ConsecutiveLossesForComeback
			else false,
		FirstMatchPityActive = if profile then profile.MatchesPlayed == 0 else false,
	}
end

-- `exclude` is one id or a set of ids (e.g. everyone already on this player's board) that must not come up again.
function RosterService.RollCharacterId(
	r: Random,
	rarity: GameConfig.RarityKey,
	exclude: (string | { [string]: boolean })?
): string
	local pool = StreamerPublicConfig.GetIdsByRarity(rarity)
	if #pool == 0 then
		pool = StreamerPublicConfig.GetIdsByRarity("Common")
	end
	local banned: { [string]: boolean } = if type(exclude) == "table"
		then exclude
		elseif type(exclude) == "string" then { [exclude] = true }
		else {}
	local allowed = {}
	for _, id in ipairs(pool) do
		if not banned[id] then
			table.insert(allowed, id)
		end
	end
	if #allowed == 0 then
		-- every streamer of this rarity is already on the board: take any unused one from the whole roster
		for id in pairs(StreamerPublicConfig.ROSTER) do
			if not banned[id] then
				table.insert(allowed, id)
			end
		end
		table.sort(allowed)
	end
	if #allowed == 0 then
		allowed = pool
	end
	return allowed[r:NextInteger(1, #allowed)]
end

-- Records a roll in the player's collection. Returns true when the character is new.
function RosterService.RecordRoll(player: Player, characterId: string, stats: { [string]: number }): boolean
	local data = DataService.GetProfile(player)
	local info = StreamerPublicConfig.ROSTER[characterId]
	if not data or not info then
		return false
	end
	local entry = data.Collection[characterId]
	local isNew = entry == nil
	if not entry then
		entry = { Count = 0, Best = {}, FirstAt = os.time() }
		data.Collection[characterId] = entry
	end
	assert(entry, "collection entry")
	entry.Count += 1
	for _, key in ipairs(GameConfig.STAT_ORDER) do
		local v = stats[key]
		if type(v) == "number" and v > (entry.Best[key] or 0) then
			entry.Best[key] = v
		end
	end
	data.DiscoveredStreamers[characterId] = true
	data.Lifetime.Rolls += 1
	if data.EquippedMain == "" then
		data.EquippedMain = characterId
	end

	ProgressionService.Track(player, "Rolled", 1)
	local rank = RARITY_RANK[info.Rarity] or 1
	if rank >= RARITY_RANK.Epic then
		ProgressionService.Track(player, "RolledEpicPlus", 1)
	end
	if rank >= RARITY_RANK.Legendary then
		ProgressionService.Track(player, "RolledLegendaryPlus", 1)
	end
	if isNew then
		ProgressionService.Track(player, "NewCollected", 1)
	end
	DataService.MarkDirty(player)
	return isNew
end

function RosterService.OpenCrate(player: Player)
	local data = DataService.GetProfile(player)
	if not data then
		return
	end
	if data.Crates <= 0 then
		DataService.Toast(player, "No Fan Mail yet. Earn it from Daily, Quests and the Win Road!", "Deny")
		return
	end
	data.Crates -= 1
	data.Lifetime.CratesOpened += 1

	local ctx = RosterService.LuckContext(player)
	ctx.FirstMatchPityActive = false
	ctx.ComebackPityActive = false
	local rarity = OddsCalculator.RollRarity(rng, ctx, false, false)
	local id = RosterService.RollCharacterId(rng, rarity, nil)
	local stats = StreamerSecretStats.RollStats(id, rng)
	local isNew = RosterService.RecordRoll(player, id, stats :: any)
	local dupCash = 0
	if not isNew then
		dupCash = (GameConfig.CRATES.DuplicateCash :: any)[rarity] or 0
		data.Cash += dupCash
	end
	ProgressionService.Track(player, "CrateOpened", 1)

	Remotes.GetEvent("CrateResult"):FireClient(player, {
		CharacterId = id,
		Rarity = rarity,
		Stats = stats,
		IsNew = isNew,
		DupCash = dupCash,
		CratesLeft = data.Crates,
	})
	DataService.SyncToClient(player)
end

function RosterService.EquipMain(player: Player, characterId: string)
	local data = DataService.GetProfile(player)
	if not data or not data.Collection[characterId] then
		return
	end
	data.EquippedMain = characterId
	local info = StreamerPublicConfig.ROSTER[characterId]
	DataService.Toast(player, "Main set to " .. (if info then info.DisplayName else characterId) .. "!", "Lock")
	DataService.SyncToClient(player)
end

function RosterService.Init()
	local limiter = RateLimiter.New(4, 1.5)
	Remotes.GetEvent("CollectionAction").OnServerEvent:Connect(function(player, payload)
		if not limiter:Allow(player) or type(payload) ~= "table" then
			return
		end
		if payload.Action == "OpenCrate" then
			RosterService.OpenCrate(player)
		elseif payload.Action == "EquipMain" and type(payload.CharacterId) == "string" then
			RosterService.EquipMain(player, payload.CharacterId)
		end
	end)
end

return RosterService
