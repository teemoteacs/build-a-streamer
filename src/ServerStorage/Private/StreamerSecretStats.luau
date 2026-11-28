--!strict
-- Server-side stat authority. Base stats are public now (StreamerPublicConfig.ROSTER[id].Stats) so the draft can show
-- all six numbers; what stays server-only is the RNG: every roll gets a small per-stat variance chosen here, and the
-- server keeps the rolled numbers. Clients only ever display what the server sent.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local StreamerPublicConfig = require(ReplicatedStorage.Shared.StreamerPublicConfig)

export type StatMap = StreamerPublicConfig.StatMap

local StreamerSecretStats = {}

-- Base stat table keyed by id (kept for the balance sim / tests that index STATS directly).
local STATS: { [string]: StatMap } = {}
for id, info in pairs(StreamerPublicConfig.ROSTER) do
	STATS[id] = table.clone(info.Stats)
end
StreamerSecretStats.STATS = STATS

function StreamerSecretStats.GetStats(streamerId: string): StatMap
	local found = STATS[streamerId]
	assert(found, "Missing stats for " .. tostring(streamerId))
	return table.clone(found)
end

-- One roll of a character: base ± GameConfig.ROLL.Variance per stat, clamped to 1..100. Secret cards keep their
-- 100s (variance only ever lowers a maxed stat by up to Variance, and is re-clamped).
function StreamerSecretStats.RollStats(streamerId: string, rng: Random): StatMap
	local base = StreamerSecretStats.GetStats(streamerId)
	local v = GameConfig.ROLL.Variance
	local out: any = {}
	for _, key in ipairs(GameConfig.STAT_ORDER) do
		local b = (base :: any)[key] :: number
		out[key] = math.clamp(b + rng:NextInteger(-v, v), GameConfig.ROLL.Min, GameConfig.ROLL.Max)
	end
	return out :: StatMap
end

function StreamerSecretStats.GetBestCategory(streamerId: string, stats: StatMap?): (GameConfig.StatKey, number)
	local source = stats or StreamerSecretStats.GetStats(streamerId)
	local bestKey: GameConfig.StatKey = "Popularity"
	local bestVal = -1
	for _, statKey in ipairs(GameConfig.STAT_ORDER) do
		local val = (source :: any)[statKey] :: number
		if val > bestVal then
			bestVal = val
			bestKey = statKey
		end
	end
	return bestKey, bestVal
end

-- Top two categories, best first. (Legacy name: these used to be "tells" for hidden stats.)
function StreamerSecretStats.GetTopTwoTells(streamerId: string, _rng: Random?, stats: StatMap?): { GameConfig.StatKey }
	local source = stats or StreamerSecretStats.GetStats(streamerId)
	local ranked = {}
	for idx, statKey in ipairs(GameConfig.STAT_ORDER) do
		table.insert(ranked, { Key = statKey, Val = (source :: any)[statKey] :: number, Order = idx })
	end
	table.sort(ranked, function(a, b)
		if a.Val == b.Val then
			return a.Order < b.Order
		end
		return a.Val > b.Val
	end)
	return { ranked[1].Key, ranked[2].Key }
end

return StreamerSecretStats
