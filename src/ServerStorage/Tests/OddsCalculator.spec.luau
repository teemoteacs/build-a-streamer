--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local OddsCalculator = require(ReplicatedStorage.Shared.OddsCalculator)

local function total(d: any): number
	local s = 0
	for _, r in ipairs(GameConfig.RARITY_ORDER) do
		s += d[r]
	end
	return s
end

local function ctx(pass: boolean, collector: boolean): OddsCalculator.PlayerLuckContext
	return {
		Has2xLuckPass = pass,
		HasCollectorBonus = collector,
		ComebackPityActive = false,
		FirstMatchPityActive = false,
	}
end

return function(t: any)
	t.it("every luck context and pity mode totals exactly 100.0%", function()
		for _, pass in ipairs({ false, true }) do
			for _, coll in ipairs({ false, true }) do
				for _, pity in ipairs({ false, true }) do
					local d = OddsCalculator.GetExactPercentages(ctx(pass, coll), pity, false)
					t.expectNear(
						total(d),
						100,
						1e-9,
						string.format("pass=%s coll=%s pity=%s", tostring(pass), tostring(coll), tostring(pity))
					)
				end
			end
		end
		t.expectNear(
			total(OddsCalculator.GetExactPercentages(ctx(false, false), false, true)),
			100,
			1e-9,
			"first-match mythic"
		)
	end)

	t.it("includes a Secret rarity above Mythic", function()
		t.expectEq(GameConfig.RARITY_ORDER[#GameConfig.RARITY_ORDER], "Secret")
		t.expectTrue(OddsCalculator.GetExactPercentages(ctx(false, false)).Secret > 0)
	end)

	t.it("paid luck no longer exists: only earned Collector luck changes the multiplier", function()
		t.expectNear(OddsCalculator.GetLuckMultiplier(ctx(false, false)), 1, 1e-9)
		t.expectNear(OddsCalculator.GetLuckMultiplier(ctx(true, false)), 1, 1e-9)
		t.expectNear(OddsCalculator.GetLuckMultiplier(ctx(false, true)), 1.25, 1e-9)
		t.expectNear(OddsCalculator.GetLuckMultiplier(ctx(true, true)), 1.25, 1e-9)
	end)

	t.it("collector luck only changes Mythic and Secret (Common pays for it)", function()
		if GameConfig.LUCK.Model ~= "MythicSecretOnly" then
			return
		end
		local base = OddsCalculator.GetExactPercentages(ctx(false, false))
		local lucky = OddsCalculator.GetExactPercentages(ctx(false, true))
		t.expectEq(lucky.Rare, base.Rare)
		t.expectEq(lucky.Epic, base.Epic)
		t.expectEq(lucky.Legendary, base.Legendary)
		t.expectNear(lucky.Mythic, base.Mythic * 1.25, 0.06)
		t.expectNear(lucky.Secret, base.Secret * 1.25, 0.06)
		t.expectTrue(lucky.Common < base.Common)
	end)

	t.it("comeback pity removes Common and Rare", function()
		local d = OddsCalculator.GetExactPercentages(ctx(false, false), true, false)
		t.expectEq(d.Common, 0)
		t.expectEq(d.Rare, 0)
	end)

	t.it("rolls follow the displayed odds (100k rolls within 0.5%)", function()
		local rng = Random.new(42)
		local c = ctx(true, false)
		local d = OddsCalculator.GetExactPercentages(c)
		local counts: { [string]: number } = {}
		local n = 100000
		for _ = 1, n do
			local r = OddsCalculator.RollRarity(rng, c)
			counts[r] = (counts[r] or 0) + 1
		end
		for _, r in ipairs(GameConfig.RARITY_ORDER) do
			t.expectNear((counts[r] or 0) / n * 100, (d :: any)[r], 0.5, r)
		end
	end)
end
