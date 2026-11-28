--!strict
-- Stat Showdown rules + roster/roll sanity.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local ShowdownRules = require(ReplicatedStorage.Shared.ShowdownRules)
local StreamerPublicConfig = require(ReplicatedStorage.Shared.StreamerPublicConfig)
local StreamerSecretStats = require(ServerStorage.Private.StreamerSecretStats)

local CFG = { PointsToWin = 3, TrendingPoints = 2, NormalPoints = 1 }
local ORDER = GameConfig.STAT_ORDER

local function build(p: number, w: number, c: number, i: number, d: number, g: number)
	return { Popularity = p, Wealth = w, Comedy = c, Influence = i, Drama = d, Grind = g }
end

return function(t: any)
	t.it("higher value wins the round and the loser picks next", function()
		local st = ShowdownRules.New(
			{ "A", "B" },
			{ A = build(90, 10, 10, 10, 10, 10), B = build(50, 60, 60, 60, 60, 60) },
			ORDER,
			"Grind",
			"A",
			CFG
		)
		local r = ShowdownRules.ResolveRound(st, "Popularity")
		t.expectEq(r.Winners[1], "A", "winner")
		t.expectEq(st.Points.A, 1, "A points")
		t.expectEq(st.Picker, "B", "loser picks next")
		t.expectTrue(st.Used.Popularity, "stat marked used")
		t.expectTrue(not ShowdownRules.IsValidPick(st, "Popularity"), "cannot replay a stat")
	end)

	t.it("trending stat is worth 2 points", function()
		local st = ShowdownRules.New({ "A", "B" }, { A = build(10, 10, 10, 10, 10, 99), B = build(1, 1, 1, 1, 1, 1) }, ORDER, "Grind", "A", CFG)
		local r = ShowdownRules.ResolveRound(st, "Grind")
		t.expectEq(r.Points, 2)
		t.expectEq(st.Points.A, 2)
	end)

	t.it("a tie scores nobody and passes the pick", function()
		local st = ShowdownRules.New({ "A", "B" }, { A = build(50, 1, 1, 1, 1, 1), B = build(50, 1, 1, 1, 1, 1) }, ORDER, "Grind", "A", CFG)
		local r = ShowdownRules.ResolveRound(st, "Popularity")
		t.expectEq(#r.Winners, 0)
		t.expectEq(st.Points.A + st.Points.B, 0)
		t.expectEq(st.Picker, "B")
	end)

	t.it("first to 3 wins and the match stops", function()
		local st = ShowdownRules.New({ "A", "B" }, { A = build(90, 90, 90, 1, 1, 1), B = build(1, 1, 1, 90, 90, 90) }, ORDER, "Grind", "A", CFG)
		ShowdownRules.ResolveRound(st, "Popularity")
		ShowdownRules.ResolveRound(st, "Wealth")
		t.expectEq(st.Winner, nil)
		ShowdownRules.ResolveRound(st, "Comedy")
		t.expectEq(st.Winner, "A")
		t.expectEq(st.WinReason, "Points")
	end)

	t.it("exhausted stats fall back to total then coin", function()
		local st = ShowdownRules.New({ "A", "B" }, { A = build(5, 5, 5, 5, 5, 6), B = build(5, 5, 5, 5, 5, 5) }, ORDER, "Popularity", "A", { PointsToWin = 99, TrendingPoints = 2, NormalPoints = 1 })
		for _, s in ipairs(ORDER) do
			ShowdownRules.ResolveRound(st, s)
		end
		t.expectEq(st.Winner, "A", "A wins Grind 6-5 for 1 point")
		local st2 = ShowdownRules.New({ "A", "B" }, { A = build(5, 5, 5, 5, 5, 5), B = build(5, 5, 5, 5, 5, 5) }, ORDER, "Popularity", "A", { PointsToWin = 99, TrendingPoints = 2, NormalPoints = 1 })
		for _, s in ipairs(ORDER) do
			ShowdownRules.ResolveRound(st2, s, function(_n)
				return 2
			end)
		end
		t.expectEq(st2.Winner, "B", "full tie resolved by the coin")
		t.expectEq(st2.WinReason, "Coin")
	end)

	t.it("best pick prefers the biggest winning margin and trending", function()
		local st = ShowdownRules.New({ "A", "B" }, { A = build(80, 70, 10, 10, 10, 10), B = build(50, 60, 90, 90, 90, 90) }, ORDER, "Wealth", "A", CFG)
		t.expectEq(ShowdownRules.BestPickFor(st, "A"), "Popularity", "+30 beats trending +10 (+15 bonus)")
		local st2 = ShowdownRules.New({ "A", "B" }, { A = build(80, 75, 10, 10, 10, 10), B = build(60, 60, 90, 90, 90, 90) }, ORDER, "Wealth", "A", CFG)
		t.expectEq(ShowdownRules.BestPickFor(st2, "A"), "Wealth", "trending +15 tips a close call")
	end)

	t.it("4-player: highest scores, lowest picks", function()
		local st = ShowdownRules.New(
			{ "A", "B", "C", "D" },
			{ A = build(40, 1, 1, 1, 1, 1), B = build(90, 1, 1, 1, 1, 1), C = build(10, 1, 1, 1, 1, 1), D = build(60, 1, 1, 1, 1, 1) },
			ORDER,
			"Grind",
			"A",
			CFG
		)
		local r = ShowdownRules.ResolveRound(st, "Popularity")
		t.expectEq(r.Winners[1], "B")
		t.expectEq(st.Picker, "C")
		local order = ShowdownRules.Placements(st)
		t.expectEq(order[1], "B")
	end)

	t.it("roster: 75 characters, unique names, stats in 1..100", function()
		t.expectEq(StreamerPublicConfig.Count(), 75)
		local names = {}
		for id, info in pairs(StreamerPublicConfig.ROSTER) do
			t.expectTrue(not names[info.DisplayName], "duplicate name " .. info.DisplayName)
			names[info.DisplayName] = true
			for _, s in ipairs(ORDER) do
				local v = (info.Stats :: any)[s]
				t.expectTrue(type(v) == "number" and v >= 1 and v <= 100, id .. " " .. s)
			end
		end
	end)

	t.it("rolled stats stay within base ± variance and 1..100", function()
		local rng = Random.new(7)
		for _ = 1, 300 do
			local id = "STR_0" .. string.format("%02d", rng:NextInteger(1, 75))
			local base = StreamerSecretStats.GetStats(id)
			local rolled = StreamerSecretStats.RollStats(id, rng)
			for _, s in ipairs(ORDER) do
				local b = (base :: any)[s]
				local r = (rolled :: any)[s]
				t.expectTrue(r >= 1 and r <= 100, "clamp")
				t.expectTrue(math.abs(r - b) <= GameConfig.ROLL.Variance, "variance")
			end
		end
	end)
end
