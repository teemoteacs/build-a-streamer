--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BattleEngine = require(ReplicatedStorage.Shared.BattleEngine)

local function stats(p: number, w: number, c: number, i: number, d: number, g: number): BattleEngine.StatBlock
	return { Popularity = p, Wealth = w, Comedy = c, Influence = i, Drama = d, Grind = g }
end

local function count(events: { BattleEngine.BattleEvent }, kind: string): number
	local n = 0
	for _, e in ipairs(events) do
		if e.Type == kind then
			n += 1
		end
	end
	return n
end

local A = stats(80, 60, 55, 70, 50, 65)
local B = stats(60, 75, 70, 55, 72, 70)

return function(t: any)
	t.it("is deterministic for the same seed", function()
		local f = { { Id = "A", Stats = A }, { Id = "B", Stats = B } }
		local r1 = BattleEngine.Simulate(f, { Seed = 12345, Trending = "Drama" })
		local r2 = BattleEngine.Simulate(f, { Seed = 12345, Trending = "Drama" })
		t.expectEq(r1.WinnerId, r2.WinnerId, "winner")
		t.expectEq(#r1.Events, #r2.Events, "event count")
		for i, e in ipairs(r1.Events) do
			t.expectEq(e.Type, r2.Events[i].Type, "event " .. i .. " type")
			t.expectEq(e.Amount, r2.Events[i].Amount, "event " .. i .. " amount")
		end
	end)

	t.it("different seeds can produce different fights", function()
		local f = { { Id = "A", Stats = A }, { Id = "B", Stats = B } }
		local seen: { [number]: boolean } = {}
		local distinct = 0
		for seed = 1, 20 do
			local n = #BattleEngine.Simulate(f, { Seed = seed }).Events
			if not seen[n] then
				seen[n] = true
				distinct += 1
			end
		end
		t.expectTrue(distinct > 1, "20 seeds should not all give identical event counts")
	end)

	t.it("Grind sets max HP and Popularity sets damage", function()
		local d = BattleEngine.Derive(
			"X",
			stats(50, 0, 0, 0, 0, 50),
			nil,
			{ HpBase = 100, HpPerGrind = 2, DamageBase = 10, DamagePerPopularity = 1 }
		)
		t.expectEq(d.MaxHp, 200)
		t.expectEq(d.Damage, 60)
	end)

	t.it("Trending doubles the scaling term of its stat only", function()
		local o = { HpBase = 100, HpPerGrind = 2, TrendingScalingMultiplier = 2 }
		local normal = BattleEngine.Derive("X", stats(0, 0, 0, 0, 0, 50), nil, o)
		local trend = BattleEngine.Derive("X", stats(0, 0, 0, 0, 0, 50), "Grind", o)
		t.expectEq(normal.MaxHp, 200)
		t.expectEq(trend.MaxHp, 300)
	end)

	t.it("crit applies the Wealth crit multiplier", function()
		local o = {
			CritChance = 1,
			CritMultBase = 2,
			CritMultPerWealth = 0,
			DodgePerComedy = 0,
			StunPerComedy = 0,
			MultiHitPerInfluence = 0,
			DotApplyPerDrama = 0,
			ShieldPerWealth = 0,
			SwarmPerInfluence = 0,
			DamageBase = 10,
			DamagePerPopularity = 0,
			MaxRounds = 1,
		}
		local r = BattleEngine.Simulate({ { Id = "A", Stats = A }, { Id = "B", Stats = B } }, { Seed = 1, Config = o })
		local crits = count(r.Events, "Crit")
		t.expectEq(crits, 2, "both fighters crit once in 1 round")
		for _, e in ipairs(r.Events) do
			if e.Type == "Crit" then
				t.expectEq(e.Amount, 20, "10 dmg x2")
			end
		end
	end)

	t.it("dodge prevents all damage at 100% dodge", function()
		local o = { DodgePerComedy = 1, DodgeCap = 1, MaxRounds = 3, SwarmPerInfluence = 0, DotApplyPerDrama = 0 }
		local r = BattleEngine.Simulate({ { Id = "A", Stats = A }, { Id = "B", Stats = B } }, { Seed = 3, Config = o })
		t.expectEq(count(r.Events, "Hit") + count(r.Events, "Crit") + count(r.Events, "MultiHit"), 0)
		t.expectTrue(count(r.Events, "Dodge") >= 6)
		t.expectTrue(r.EndedByTimeout)
	end)

	t.it("Sponsor Shield absorbs damage before HP", function()
		local o = {
			ShieldPerWealth = 10,
			DamageBase = 50,
			DamagePerPopularity = 0,
			CritChance = 0,
			DodgePerComedy = 0,
			StunPerComedy = 0,
			MultiHitPerInfluence = 0,
			DotApplyPerDrama = 0,
			SwarmPerInfluence = 0,
			MaxRounds = 1,
		}
		local r = BattleEngine.Simulate(
			{ { Id = "A", Stats = stats(0, 0, 0, 0, 0, 50) }, { Id = "B", Stats = stats(0, 10, 0, 0, 0, 50) } },
			{ Seed = 7, Config = o }
		)
		local sawAbsorb = false
		for _, e in ipairs(r.Events) do
			if e.Dst == "B" and e.Type == "Hit" then
				t.expectEq(e.Absorbed, 50, "B shield 100 absorbs the full 50")
				t.expectEq(e.Amount, 0)
				sawAbsorb = true
			end
		end
		t.expectTrue(sawAbsorb)
	end)

	t.it("Roast Stun makes the target skip its next turn", function()
		local o = {
			StunPerComedy = 1,
			StunCap = 1,
			DodgePerComedy = 0,
			DotApplyPerDrama = 0,
			MultiHitPerInfluence = 0,
			MaxRounds = 2,
		}
		local r = BattleEngine.Simulate({ { Id = "A", Stats = A }, { Id = "B", Stats = B } }, { Seed = 9, Config = o })
		t.expectTrue(count(r.Events, "Stun") >= 1)
		t.expectTrue(count(r.Events, "Stunned") >= 1)
	end)

	t.it("Influence multi-hit and Chat Swarm fire", function()
		local o = {
			MultiHitPerInfluence = 1,
			MultiHitCap = 1,
			SwarmEveryNTurns = 1,
			DodgePerComedy = 0,
			-- isolate from crit (relabels the extra hit as "Crit") and stun (skips turns)
			CritChance = 0,
			StunPerComedy = 0,
			MaxRounds = 2,
			HpBase = 5000,
		}
		local r = BattleEngine.Simulate({ { Id = "A", Stats = A }, { Id = "B", Stats = B } }, { Seed = 11, Config = o })
		t.expectTrue(count(r.Events, "MultiHit") >= 2)
		t.expectTrue(count(r.Events, "Swarm") >= 2)
	end)

	t.it("Drama applies DoT; Drama cleanse removes it", function()
		local apply = {
			DotApplyPerDrama = 1,
			DotApplyCap = 1,
			CleansePerDrama = 0,
			DodgePerComedy = 0,
			MaxRounds = 4,
			HpBase = 5000,
		}
		local r = BattleEngine.Simulate(
			{ { Id = "A", Stats = A }, { Id = "B", Stats = B } },
			{ Seed = 13, Config = apply }
		)
		t.expectTrue(count(r.Events, "DotApply") >= 1)
		t.expectTrue(count(r.Events, "DotTick") >= 1)

		local cleanse = {
			DotApplyPerDrama = 1,
			DotApplyCap = 1,
			CleansePerDrama = 1,
			CleanseCap = 1,
			DodgePerComedy = 0,
			MaxRounds = 4,
			HpBase = 5000,
		}
		local r2 = BattleEngine.Simulate(
			{ { Id = "A", Stats = A }, { Id = "B", Stats = B } },
			{ Seed = 13, Config = cleanse }
		)
		t.expectEq(count(r2.Events, "DotTick"), 0, "100% cleanse means no ticks")
		t.expectTrue(count(r2.Events, "Cleanse") >= 1)
	end)

	t.it("ends with exactly one survivor or a timeout, and placements cover all fighters", function()
		local f = { { Id = "A", Stats = A }, { Id = "B", Stats = B }, { Id = "C", Stats = A }, { Id = "D", Stats = B } }
		for seed = 1, 25 do
			local r = BattleEngine.Simulate(f, { Seed = seed })
			t.expectEq(#r.Placements, 4)
			if not r.EndedByTimeout then
				local alive = 0
				for _, id in ipairs(r.Placements) do
					if r.FinalHp[id] > 0 then
						alive += 1
					end
				end
				t.expectEq(alive, 1, "seed " .. seed)
			end
		end
	end)

	t.it("teammates never hit each other (2v2)", function()
		local f = {
			{ Id = "A1", Team = 1, Stats = A },
			{ Id = "A2", Team = 1, Stats = B },
			{ Id = "B1", Team = 2, Stats = A },
			{ Id = "B2", Team = 2, Stats = B },
		}
		local teamOf = { A1 = 1, A2 = 1, B1 = 2, B2 = 2 }
		for seed = 1, 10 do
			local r = BattleEngine.Simulate(f, { Seed = seed })
			for _, e in ipairs(r.Events) do
				if e.Src and e.Dst and (teamOf :: any)[e.Src] then
					t.expectTrue(
						(teamOf :: any)[e.Src] ~= (teamOf :: any)[e.Dst],
						"friendly fire " .. e.Src .. "->" .. e.Dst
					)
				end
			end
		end
	end)
end
