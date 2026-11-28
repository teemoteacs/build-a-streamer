--!strict
-- Global leaderboards (OrderedDataStore): TOP CASH, TOP WINS, TOP STREAKS. Written + read once a minute
-- (well inside the DataStore budget). In an unpublished Studio place OrderedDataStores aren't available, so the
-- boards fall back to the players on this server. Updates feed the lobby towers and the Leaderboards screen.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)

local LeaderboardService = {}

export type Row = { Name: string, Value: number, UserId: number }
export type Boards = { [string]: { Row } }

local BOARD_FIELDS: { { Key: string, Field: string } } = {
	{ Key = "TopCash", Field = "Cash" },
	{ Key = "TopWins", Field = "Wins" },
	{ Key = "TopStreaks", Field = "BestStreak" },
}
LeaderboardService.BOARD_ORDER = { "TopCash", "TopWins", "TopStreaks" }
LeaderboardService.BOARD_TITLES = { TopCash = "TOP CASH", TopWins = "TOP WINS", TopStreaks = "TOP STREAKS" }

local REFRESH_SECONDS = 60
local TOP_N = 10

local stores: { [string]: OrderedDataStore } = {}
local usingGlobal = false
pcall(function()
	if not RunService:IsStudio() or game.PlaceId ~= 0 then
		for _, b in ipairs(BOARD_FIELDS) do
			stores[b.Key] = DataStoreService:GetOrderedDataStore("IB_" .. b.Key)
		end
		usingGlobal = true
	end
end)

local current: Boards = { TopCash = {}, TopWins = {}, TopStreaks = {} }
local listeners: { (boards: Boards) -> () } = {}
local nameCache: { [number]: string } = {}

local function nameFor(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		nameCache[userId] = p.DisplayName
		return p.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local resolved = if ok and type(name) == "string" then name else ("Player" .. tostring(userId % 10000))
	nameCache[userId] = resolved
	return resolved
end

local function localBoards(): Boards
	local boards: Boards = {}
	for _, b in ipairs(BOARD_FIELDS) do
		local rows: { Row } = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local data: any = DataService.GetProfile(p)
			if data then
				table.insert(rows, { Name = p.DisplayName, Value = tonumber(data[b.Field]) or 0, UserId = p.UserId })
			end
		end
		table.sort(rows, function(x, y)
			return x.Value > y.Value
		end)
		while #rows > TOP_N do
			table.remove(rows)
		end
		boards[b.Key] = rows
	end
	return boards
end

local function refresh()
	if usingGlobal then
		-- Write everyone online.
		for _, p in ipairs(Players:GetPlayers()) do
			local data: any = DataService.GetProfile(p)
			if data then
				for _, b in ipairs(BOARD_FIELDS) do
					local value = math.floor(tonumber(data[b.Field]) or 0)
					pcall(function()
						stores[b.Key]:SetAsync(tostring(p.UserId), value)
					end)
				end
			end
		end
		-- Read the tops.
		local boards: Boards = {}
		for _, b in ipairs(BOARD_FIELDS) do
			local rows: { Row } = {}
			local ok, pages = pcall(function()
				return stores[b.Key]:GetSortedAsync(false, TOP_N)
			end)
			if ok and pages then
				for _, item in ipairs(pages:GetCurrentPage()) do
					local uid = tonumber(item.key) or 0
					table.insert(rows, { Name = nameFor(uid), Value = item.value, UserId = uid })
				end
				boards[b.Key] = rows
			else
				boards[b.Key] = current[b.Key] -- keep the last good board on a failed read
			end
		end
		current = boards
	else
		current = localBoards()
	end
	Remotes.GetEvent("LeaderboardUpdate"):FireAllClients({ Boards = current, Global = usingGlobal })
	for _, cb in ipairs(listeners) do
		task.spawn(cb, current)
	end
end

function LeaderboardService.GetBoards(): Boards
	return current
end

function LeaderboardService.OnUpdated(cb: (boards: Boards) -> ())
	table.insert(listeners, cb)
end

function LeaderboardService.IsGlobal(): boolean
	return usingGlobal
end

function LeaderboardService.Init()
	Players.PlayerAdded:Connect(function(p)
		task.delay(6, function()
			if p.Parent then
				Remotes.GetEvent("LeaderboardUpdate"):FireClient(p, { Boards = current, Global = usingGlobal })
			end
		end)
	end)
	task.spawn(function()
		task.wait(5)
		while true do
			refresh()
			task.wait(if usingGlobal then REFRESH_SECONDS else 15)
		end
	end)
end

return LeaderboardService
