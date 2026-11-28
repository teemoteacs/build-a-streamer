--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local BattleEngine = require(ReplicatedStorage.Shared.BattleEngine)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local BattleService = require(ServerScriptService.Services.BattleService)

local function board(seatId: string, ids: { string }, shielded: boolean?): any
	local slots = {}
	for i, key in ipairs(GameConfig.STAT_ORDER) do
		slots[key] = ids[i]
	end
	return { SeatId = seatId, DisplayName = seatId, IsBot = true, Slots = slots, StealShielded = shielded }
end

local PLAIN = { "STR_009", "STR_013", "STR_014", "STR_024", "STR_026", "STR_027" }

return function(t: any)
	t.it("Collab pair gives a team damage buff", function()
		-- STR_001 + STR_002 = SYN_01 collab
		local fighters = BattleService.BuildFighters({
			board("A", { "STR_001", "STR_002", "STR_013", "STR_014", "STR_024", "STR_026" }),
			board("B", PLAIN),
		}, "Popularity")
		t.expectNear(fighters[1].DamageBuffPct :: number, GameConfig.BATTLE.CollabDamageBuffPerPair, 1e-9)
		t.expectEq(fighters[2].DamageBuffPct, 0)
	end)

	t.it("Steal Shield carries into the arena as bonus shield", function()
		local fighters = BattleService.BuildFighters({ board("A", PLAIN, true), board("B", PLAIN, false) }, "Grind")
		t.expectEq(fighters[1].BonusShield, GameConfig.BATTLE.StealShieldBattleShield)
		t.expectEq(fighters[2].BonusShield, 0)
	end)

	t.it("Beef winner drains Drama from the rival", function()
		-- SYN_11: xQcow (STR_017) vs HasanAbiParody (STR_022), both in the Drama slot (index 5)
		local a = { "STR_009", "STR_013", "STR_014", "STR_024", "STR_017", "STR_027" }
		-- B avoids a Twich trio so the Drama slot gets no Platform bonus.
		local b = { "STR_009", "STR_031", "STR_035", "STR_024", "STR_022", "STR_051" }
		local fighters = BattleService.BuildFighters({ board("A", a), board("B", b) }, "Popularity")
		-- xQcow Drama 93 vs Hasan 81: +5/-5 from v2 beef, then +/-BeefDramaDrain in battle
		t.expectEq(fighters[1].Stats.Drama, 93 + 5 + GameConfig.BATTLE.BeefDramaDrain)
		t.expectEq(fighters[2].Stats.Drama, 81 - 5 - GameConfig.BATTLE.BeefDramaDrain)
	end)

	t.it("ResolveMatch is replayable from its own seed and inputs", function()
		local res = BattleService.ResolveMatch(
			{ board("A", PLAIN), board("B", { "STR_001", "STR_002", "STR_015", "STR_028", "STR_057", "STR_073" }) },
			"Comedy",
			777
		)
		t.expectEq(res.Mode, "ArenaAutoBattle")
		local replay =
			BattleEngine.Simulate(res.Battle.Fighters, { Seed = res.Battle.Seed, Trending = res.TrendingCategory })
		t.expectEq(replay.WinnerId, res.Battle.Placements[1])
		t.expectEq(#replay.Events, #res.Battle.Events)
		t.expectEq(res.Standings[1].SeatId, res.Battle.Placements[1])
		t.expectEq(res.Standings[1].Placement, 1)
	end)
end
