--!strict
-- STAT SHOWDOWN rules (pure, no Roblox services: unit-tested in ServerStorage/Tests/ShowdownRules.spec).
--
-- Each player has a finished 6-stat build. Rounds:
--   1. The round's PICKER chooses any stat that hasn't been played yet.
--   2. Everyone's value in that stat is compared. Highest wins the round's points (TRENDING stat = 2, else 1).
--      Equal top values = nobody scores.
--   3. The LOSER of the round (lowest value) picks next. On a tie the pick passes to the next seat.
--   4. First to PointsToWin wins. If every stat is used first: most points, then higher six-stat total, then coin.

local ShowdownRules = {}

export type Values = { [string]: number } -- StatKey -> value
export type RoundResult = {
	Round: number,
	Stat: string,
	Picker: string,
	IsTrending: boolean,
	Points: number,
	Values: { [string]: number }, -- SeatId -> value in Stat
	Winners: { string }, -- empty on a tie
	NextPicker: string,
	PointsAfter: { [string]: number },
}
export type State = {
	SeatIds: { string },
	Values: { [string]: Values },
	Points: { [string]: number },
	Used: { [string]: boolean },
	StatOrder: { string },
	Trending: string,
	Picker: string,
	Round: number,
	PointsToWin: number,
	TrendingPoints: number,
	NormalPoints: number,
	Rounds: { RoundResult },
	Winner: string?,
	WinReason: string?,
}

export type Config = { PointsToWin: number, TrendingPoints: number, NormalPoints: number }

function ShowdownRules.New(
	seatIds: { string },
	values: { [string]: Values },
	statOrder: { string },
	trending: string,
	firstPicker: string,
	config: Config
): State
	local points = {}
	for _, id in ipairs(seatIds) do
		points[id] = 0
	end
	return {
		SeatIds = table.clone(seatIds),
		Values = values,
		Points = points,
		Used = {},
		StatOrder = statOrder,
		Trending = trending,
		Picker = firstPicker,
		Round = 0,
		PointsToWin = config.PointsToWin,
		TrendingPoints = config.TrendingPoints,
		NormalPoints = config.NormalPoints,
		Rounds = {},
		Winner = nil,
		WinReason = nil,
	}
end

function ShowdownRules.AvailableStats(state: State): { string }
	local list = {}
	for _, stat in ipairs(state.StatOrder) do
		if not state.Used[stat] then
			table.insert(list, stat)
		end
	end
	return list
end

function ShowdownRules.IsValidPick(state: State, stat: any): boolean
	return type(stat) == "string" and table.find(state.StatOrder, stat) ~= nil and not state.Used[stat]
end

local function valueOf(state: State, seatId: string, stat: string): number
	local v = state.Values[seatId]
	return if v then (v[stat] or 0) else 0
end

-- Margin of seatId over the best rival in a stat (positive = seatId would win it).
function ShowdownRules.Margin(state: State, seatId: string, stat: string): number
	local mine = valueOf(state, seatId, stat)
	local bestOther = -math.huge
	for _, other in ipairs(state.SeatIds) do
		if other ~= seatId then
			bestOther = math.max(bestOther, valueOf(state, other, stat))
		end
	end
	return mine - bestOther
end

-- The smartest pick for a seat: the largest winning margin, trending weighted; if nothing wins, the smallest loss.
function ShowdownRules.BestPickFor(state: State, seatId: string): string
	local best: string? = nil
	local bestScore = -math.huge
	for _, stat in ipairs(ShowdownRules.AvailableStats(state)) do
		local m = ShowdownRules.Margin(state, seatId, stat)
		local score = m
		if stat == state.Trending and m > 0 then
			score += 15 -- a winning trending round is worth double; prefer it
		end
		if score > bestScore then
			bestScore = score
			best = stat
		end
	end
	return best or state.StatOrder[1]
end

local function nextSeatAfter(state: State, seatId: string): string
	local idx = table.find(state.SeatIds, seatId) or 0
	return state.SeatIds[(idx % #state.SeatIds) + 1]
end

function ShowdownRules.ResolveRound(state: State, stat: string, coin: ((n: number) -> number)?): RoundResult
	assert(ShowdownRules.IsValidPick(state, stat), "invalid showdown pick " .. tostring(stat))
	assert(state.Winner == nil, "showdown already finished")
	state.Round += 1
	state.Used[stat] = true

	local isTrending = stat == state.Trending
	local pts = if isTrending then state.TrendingPoints else state.NormalPoints

	local values: { [string]: number } = {}
	local top = -math.huge
	local low = math.huge
	for _, id in ipairs(state.SeatIds) do
		local v = valueOf(state, id, stat)
		values[id] = v
		top = math.max(top, v)
		low = math.min(low, v)
	end

	local winners = {}
	for _, id in ipairs(state.SeatIds) do
		if values[id] == top then
			table.insert(winners, id)
		end
	end
	if #winners > 1 then
		winners = {} -- tie at the top: nobody scores
	else
		state.Points[winners[1]] += pts
	end

	-- Next picker: the lowest value (the round's loser). Several lowest / full tie: first such seat after the picker.
	local nextPicker = state.Picker
	if #winners == 0 and low == top then
		nextPicker = nextSeatAfter(state, state.Picker)
	else
		local candidate = state.Picker
		for _ = 1, #state.SeatIds do
			candidate = nextSeatAfter(state, candidate)
			if values[candidate] == low then
				nextPicker = candidate
				break
			end
		end
	end

	local result: RoundResult = {
		Round = state.Round,
		Stat = stat,
		Picker = state.Picker,
		IsTrending = isTrending,
		Points = pts,
		Values = values,
		Winners = winners,
		NextPicker = nextPicker,
		PointsAfter = table.clone(state.Points),
	}
	table.insert(state.Rounds, result)
	state.Picker = nextPicker
	ShowdownRules.CheckWinner(state, coin)
	return result
end

local function totalOf(state: State, seatId: string): number
	local t = 0
	for _, stat in ipairs(state.StatOrder) do
		t += valueOf(state, seatId, stat)
	end
	return t
end

-- Sets state.Winner when someone reached PointsToWin, or when every stat is used (tiebreaks). coin(n) -> 1..n.
function ShowdownRules.CheckWinner(state: State, coin: ((n: number) -> number)?): string?
	if state.Winner then
		return state.Winner
	end
	for _, id in ipairs(state.SeatIds) do
		if state.Points[id] >= state.PointsToWin then
			state.Winner = id
			state.WinReason = "Points"
			return id
		end
	end
	if #ShowdownRules.AvailableStats(state) > 0 then
		return nil
	end
	-- Exhausted: most points, then six-stat total, then coin.
	local bestPts = -1
	for _, id in ipairs(state.SeatIds) do
		bestPts = math.max(bestPts, state.Points[id])
	end
	local leaders = {}
	for _, id in ipairs(state.SeatIds) do
		if state.Points[id] == bestPts then
			table.insert(leaders, id)
		end
	end
	if #leaders == 1 then
		state.Winner = leaders[1]
		state.WinReason = "Points"
		return state.Winner
	end
	local bestTotal = -1
	for _, id in ipairs(leaders) do
		bestTotal = math.max(bestTotal, totalOf(state, id))
	end
	local byTotal = {}
	for _, id in ipairs(leaders) do
		if totalOf(state, id) == bestTotal then
			table.insert(byTotal, id)
		end
	end
	if #byTotal == 1 then
		state.Winner = byTotal[1]
		state.WinReason = "Total"
		return state.Winner
	end
	local pick = if coin then coin(#byTotal) else 1
	state.Winner = byTotal[math.clamp(pick, 1, #byTotal)]
	state.WinReason = "Coin"
	return state.Winner
end

-- Final placements: winner first, then by points, then total.
function ShowdownRules.Placements(state: State): { string }
	local order = table.clone(state.SeatIds)
	table.sort(order, function(a, b)
		if a == state.Winner then
			return true
		end
		if b == state.Winner then
			return false
		end
		if state.Points[a] ~= state.Points[b] then
			return state.Points[a] > state.Points[b]
		end
		return totalOf(state, a) > totalOf(state, b)
	end)
	return order
end

return ShowdownRules
