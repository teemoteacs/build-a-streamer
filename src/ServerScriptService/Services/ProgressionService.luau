--!strict
-- Progression (server authority): XP + levels, daily rewards with streak, daily + long-term quests, Win Road
-- trophy milestones, playtime gifts, tutorial progress and settings.
--
-- Time is ALWAYS the server clock (os.time, UTC days). The client clock is never consulted, so changing the device
-- time does nothing. Every claim is idempotent (claimed flags are checked and set before granting).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)

local ProgressionService = {}

local SECONDS_PER_DAY = 86400

local function utcDay(t: number?): number
	return math.floor((t or os.time()) / SECONDS_PER_DAY)
end
ProgressionService.UtcDay = utcDay

local function popup(player: Player, title: string, lines: { string }, sound: string?)
	Remotes.GetEvent("RewardPopup"):FireClient(player, { Title = title, Lines = lines, Sound = sound })
end

---------------------------------------------------------------------------------------------------- XP / LEVELS
function ProgressionService.XPForNextLevel(level: number): number
	return GameConfig.LEVELS.BaseXP + (level - 1) * GameConfig.LEVELS.StepXP
end

function ProgressionService.AddXP(player: Player, amount: number)
	local data = DataService.GetProfile(player)
	if not data or amount <= 0 then
		return
	end
	data.XP += math.floor(amount)
	local leveled = false
	while data.Level < GameConfig.LEVELS.MaxLevel and data.XP >= ProgressionService.XPForNextLevel(data.Level) do
		data.XP -= ProgressionService.XPForNextLevel(data.Level)
		data.Level += 1
		data.Cash += GameConfig.LEVELS.CashPerLevelUp
		leveled = true
	end
	if leveled then
		popup(
			player,
			"LEVEL UP!",
			{ "Level " .. tostring(data.Level), string.format("+$%d", GameConfig.LEVELS.CashPerLevelUp) },
			"LevelUp"
		)
	end
	DataService.MarkDirty(player)
end

---------------------------------------------------------------------------------------------------- QUESTS
local questById: { [string]: GameConfig.QuestDef } = {}
for _, q in ipairs(GameConfig.DAILY_QUEST_POOL) do
	questById[q.Id] = q
end
for _, q in ipairs(GameConfig.LONG_QUESTS) do
	questById[q.Id] = q
end

-- Deterministic daily draw per player per UTC day (so rejoining shows the same 3 quests).
local function drawDailyQuests(userId: number, day: number): { DataService.QuestProgress }
	local rng = Random.new(userId * 7919 + day * 104729)
	local pool = table.clone(GameConfig.DAILY_QUEST_POOL)
	local out = {}
	for _ = 1, math.min(GameConfig.DAILY_QUEST_COUNT, #pool) do
		local idx = rng:NextInteger(1, #pool)
		local q = table.remove(pool, idx) :: GameConfig.QuestDef
		table.insert(out, { Id = q.Id, Progress = 0, Claimed = false })
	end
	return out
end

local function ensureQuests(player: Player, data: DataService.PlayerProfileData)
	local today = utcDay()
	if data.Quests.Day ~= today then
		data.Quests.Day = today
		data.Quests.Daily = drawDailyQuests(player.UserId, today)
	end
	for _, q in ipairs(GameConfig.LONG_QUESTS) do
		if not data.Quests.Long[q.Id] then
			data.Quests.Long[q.Id] = { Id = q.Id, Progress = 0, Claimed = false }
		end
	end
end

-- Server-emitted gameplay events advance matching quests.
function ProgressionService.Track(player: Player, event: string, amount: number?)
	local data = DataService.GetProfile(player)
	if not data then
		return
	end
	ensureQuests(player, data)
	local inc = amount or 1
	local completedNow = {}
	local function bump(entry: DataService.QuestProgress)
		local def = questById[entry.Id]
		if def and def.Event == event and not entry.Claimed and entry.Progress < def.Goal then
			entry.Progress = math.min(def.Goal, entry.Progress + inc)
			if entry.Progress >= def.Goal then
				table.insert(completedNow, def.Label)
			end
		end
	end
	for _, entry in ipairs(data.Quests.Daily) do
		bump(entry)
	end
	for _, entry in pairs(data.Quests.Long) do
		bump(entry)
	end
	for _, label in ipairs(completedNow) do
		Remotes.GetEvent("ToastNotification"):FireClient(player, {
			Message = "✅ Quest complete: " .. label .. " (claim in QUESTS)",
			Sound = "Quest",
		})
	end
	DataService.MarkDirty(player)
end

local function claimQuest(player: Player, questId: string)
	local data = DataService.GetProfile(player)
	local def = questById[questId]
	if not data or not def then
		return
	end
	ensureQuests(player, data)
	local entry: DataService.QuestProgress? = data.Quests.Long[questId]
	if not entry then
		for _, e in ipairs(data.Quests.Daily) do
			if e.Id == questId then
				entry = e
			end
		end
	end
	if not entry or entry.Claimed or entry.Progress < def.Goal then
		return
	end
	entry.Claimed = true
	local lines = DataService.GrantRewardBag(player, def :: any)
	if def.XP then
		ProgressionService.AddXP(player, def.XP)
		table.insert(lines, string.format("+%d XP", def.XP))
	end
	popup(player, "QUEST CLAIMED!", lines, "Quest")
	DataService.SyncToClient(player)
end

---------------------------------------------------------------------------------------------------- DAILY
-- Day index into the 7-day strip for the NEXT claim, and whether it's claimable now.
function ProgressionService.DailyStatus(data: DataService.PlayerProfileData): (number, boolean, number)
	local today = utcDay()
	local canClaim = data.Daily.LastClaimDay < today
	local streak = data.Daily.Streak
	if data.Daily.LastClaimDay < today - 1 then
		streak = 0 -- missed a day: the streak restarts at Day 1
	end
	local nextDay = (streak % #GameConfig.DAILY_REWARDS) + 1
	local nextClaimAt = if canClaim then os.time() else (today + 1) * SECONDS_PER_DAY
	return nextDay, canClaim, nextClaimAt
end

local function claimDaily(player: Player)
	local data = DataService.GetProfile(player)
	if not data then
		return
	end
	local nextDay, canClaim = ProgressionService.DailyStatus(data)
	if not canClaim then
		DataService.Toast(player, "Already claimed today. Come back tomorrow!", "Deny")
		return
	end
	local today = utcDay()
	data.Daily.Streak = if data.Daily.LastClaimDay == today - 1 then data.Daily.Streak + 1 else 1
	data.Daily.LastClaimDay = today
	data.Daily.TotalClaims += 1
	local reward = GameConfig.DAILY_REWARDS[nextDay]
	local lines = DataService.GrantRewardBag(player, reward :: any)
	popup(player, "DAY " .. tostring(nextDay) .. " REWARD!", lines, "Daily")
	DataService.SyncToClient(player)
end

---------------------------------------------------------------------------------------------------- PLAYTIME
local function claimPlaytime(player: Player, minutes: number)
	local data = DataService.GetProfile(player)
	if not data then
		return
	end
	local key = tostring(minutes)
	for _, r in ipairs(GameConfig.PLAYTIME_REWARDS) do
		if r.Minutes == minutes then
			if data.Session.PlaytimeClaimed[key] then
				return
			end
			if os.time() - data.Session.JoinedAt < minutes * 60 then
				DataService.Toast(player, "Not ready yet. Keep playing!", "Deny")
				return
			end
			data.Session.PlaytimeClaimed[key] = true
			local lines = DataService.GrantRewardBag(player, r :: any)
			popup(player, "PLAYTIME GIFT!", lines, "Daily")
			DataService.SyncToClient(player)
			return
		end
	end
end

---------------------------------------------------------------------------------------------------- WIN ROAD
local function claimWinRoad(player: Player, trophies: number)
	local data = DataService.GetProfile(player)
	if not data then
		return
	end
	local key = tostring(trophies)
	for _, r in ipairs(GameConfig.WIN_ROAD) do
		if r.Trophies == trophies then
			if data.WinRoadClaimed[key] or data.Trophies < r.Trophies then
				return
			end
			data.WinRoadClaimed[key] = true
			local lines = DataService.GrantRewardBag(player, r :: any)
			popup(player, "WIN ROAD REWARD!", lines, "Trophy")
			DataService.SyncToClient(player)
			return
		end
	end
end

---------------------------------------------------------------------------------------------------- MATCH HOOK
-- Called by the table service after every match for each human seat.
function ProgressionService.OnMatchFinished(player: Player, placement: number, vsHuman: boolean)
	ProgressionService.Track(player, "MatchPlayed", 1)
	if vsHuman then
		ProgressionService.Track(player, "PlayedVsHuman", 1)
	end
	if placement == 1 then
		ProgressionService.Track(player, "MatchWon", 1)
		ProgressionService.AddXP(player, GameConfig.REWARDS.WinXP)
		local data = DataService.GetProfile(player)
		if data and data.WinStreak >= 5 then
			ProgressionService.Track(player, "StreakReached5", 1)
		end
		if data and not data.Unlocks.Arena and data.Wins >= GameConfig.ARENA_UNLOCK_WINS then
			data.Unlocks.Arena = true
			popup(player, "NEW MODE!", { "ARENA tables unlocked", "Auto-battle with your 6 stats" }, "LevelUp")
		end
	else
		ProgressionService.AddXP(player, GameConfig.REWARDS.LossXP)
	end
end

---------------------------------------------------------------------------------------------------- SNAPSHOT
local function decorateSnapshot(_player: Player, data: DataService.PlayerProfileData, snap: { [string]: any })
	local nextDay, canClaim, nextAt = ProgressionService.DailyStatus(data)
	snap.Daily = {
		NextDay = nextDay,
		CanClaim = canClaim,
		NextClaimAt = nextAt,
		Streak = data.Daily.Streak,
	}
	snap.XPNeeded = ProgressionService.XPForNextLevel(data.Level)
	local quests = { Daily = {}, Long = {} }
	for _, e in ipairs(data.Quests.Daily) do
		table.insert(quests.Daily, { Id = e.Id, Progress = e.Progress, Claimed = e.Claimed })
	end
	for _, q in ipairs(GameConfig.LONG_QUESTS) do
		local e = data.Quests.Long[q.Id]
		table.insert(
			quests.Long,
			{ Id = q.Id, Progress = if e then e.Progress else 0, Claimed = if e then e.Claimed else false }
		)
	end
	snap.Quests = quests
	snap.QuestsResetAt = (utcDay() + 1) * SECONDS_PER_DAY
	snap.SessionJoinedAt = data.Session.JoinedAt
	snap.PlaytimeClaimed = data.Session.PlaytimeClaimed
	-- Badge counts for the HUD
	local claimable = 0
	for _, e in ipairs(quests.Daily) do
		local def = questById[e.Id]
		if def and not e.Claimed and e.Progress >= def.Goal then
			claimable += 1
		end
	end
	for _, e in ipairs(quests.Long) do
		local def = questById[e.Id]
		if def and not e.Claimed and e.Progress >= def.Goal then
			claimable += 1
		end
	end
	local roadReady = 0
	for _, r in ipairs(GameConfig.WIN_ROAD) do
		if data.Trophies >= r.Trophies and not data.WinRoadClaimed[tostring(r.Trophies)] then
			roadReady += 1
		end
	end
	snap.Badges = {
		Quests = claimable,
		WinRoad = roadReady,
		Free = if canClaim then 1 else 0,
		Crates = data.Crates,
	}
end

function ProgressionService.Init()
	DataService.RegisterSnapshotHook(decorateSnapshot)
	DataService.OnProfileLoaded(function(player, data)
		ensureQuests(player, data)
	end)

	local limiter = RateLimiter.New(8, 2.0)
	Remotes.GetEvent("ProgressionAction").OnServerEvent:Connect(function(player, payload)
		if not limiter:Allow(player) or type(payload) ~= "table" then
			return
		end
		local action = payload.Action
		if action == "ClaimDaily" then
			claimDaily(player)
		elseif action == "ClaimPlaytime" and type(payload.Minutes) == "number" then
			claimPlaytime(player, payload.Minutes)
		elseif action == "ClaimQuest" and type(payload.QuestId) == "string" then
			claimQuest(player, payload.QuestId)
		elseif action == "ClaimWinRoad" and type(payload.Trophies) == "number" then
			claimWinRoad(player, payload.Trophies)
		elseif action == "TutorialStep" and type(payload.Step) == "number" then
			local data = DataService.GetProfile(player)
			if data then
				local step = math.clamp(math.floor(payload.Step), 1, #GameConfig.TUTORIAL_STEPS + 1)
				data.Tutorial.Step = math.max(data.Tutorial.Step, step)
				if payload.Done == true or step > #GameConfig.TUTORIAL_STEPS then
					data.Tutorial.Done = true
				end
				DataService.MarkDirty(player)
			end
		elseif action == "SaveSettings" and type(payload.Settings) == "table" then
			local data = DataService.GetProfile(player)
			local s = payload.Settings
			if data then
				if type(s.Music) == "number" then
					data.Settings.Music = math.clamp(s.Music, 0, 1)
				end
				if type(s.SFX) == "number" then
					data.Settings.SFX = math.clamp(s.SFX, 0, 1)
				end
				if type(s.ReduceMotion) == "boolean" then
					data.Settings.ReduceMotion = s.ReduceMotion
				end
				if type(s.TextScale) == "number" then
					data.Settings.TextScale = math.clamp(s.TextScale, 1, 1.3)
				end
				DataService.MarkDirty(player)
			end
		end
	end)

	-- Daily quests roll over at UTC midnight for players who stay online.
	task.spawn(function()
		local lastDay = utcDay()
		while true do
			task.wait(30)
			local today = utcDay()
			if today ~= lastDay then
				lastDay = today
				for _, p in ipairs(Players:GetPlayers()) do
					local data = DataService.GetProfile(p)
					if data then
						ensureQuests(p, data)
						DataService.SyncToClient(p)
					end
				end
			end
		end
	end)
end

return ProgressionService
