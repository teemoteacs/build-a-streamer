--!strict
-- Pure, deterministic HP auto-battle core for BUILD A STREAMER (BATTLE_MODE = "ArenaAutoBattle").
-- Same fighters + same seed + same config => identical result, so every match can be replayed.
-- No Roblox services, no globals, no os.clock: safe for unit tests and headless balance sims.
--
-- Stat -> battle effect
--   Popularity : base attack damage
--   Wealth     : crit multiplier + Sponsor Shield (absorbs damage before HP)
--   Comedy     : dodge chance + Roast Stun (target skips its next turn)
--   Influence  : multi-hit chance + Chat Swarm (undodgeable burst every N turns)
--   Drama      : applies "CANCELLED" damage-over-time on hit + chance to cleanse DoT on yourself
--   Grind      : max HP

local GameConfig = require(script.Parent.GameConfig)

local BattleEngine = {}

export type StatBlock = {
	Popularity: number,
	Wealth: number,
	Comedy: number,
	Influence: number,
	Drama: number,
	Grind: number,
}

export type FighterInput = {
	Id: string,
	Team: number?, -- fighters on the same team never target each other (2v2); defaults to unique per fighter
	Stats: StatBlock,
	DamageBuffPct: number?, -- e.g. Collab team buff
	BonusShield: number?, -- e.g. Steal Shield carry-over
}

export type BattleOptions = {
	Seed: number,
	Trending: string?, -- stat whose scaling term is multiplied by Config.TrendingScalingMultiplier
	Config: { [string]: number }?, -- overrides for GameConfig.BATTLE (tests / tuning)
	RecordEvents: boolean?, -- default true; the balance sim turns it off for speed
}

export type BattleEvent = {
	Round: number,
	Type: string, -- Hit | Crit | Dodge | Stun | Stunned | MultiHit | Swarm | DotApply | DotTick | Cleanse | ShieldBreak | KO | Timeout
	Src: string?,
	Dst: string?,
	Amount: number?,
	Absorbed: number?,
	DstHp: number?,
	DstShield: number?,
}

export type DerivedFighter = {
	Id: string,
	MaxHp: number,
	Damage: number,
	CritMult: number,
	Shield: number,
	Dodge: number,
	Stun: number,
	MultiHit: number,
	Swarm: number,
	DotApply: number,
	DotTick: number,
	Cleanse: number,
}

export type BattleResult = {
	Seed: number,
	Trending: string?,
	WinnerId: string?,
	WinnerTeam: number?,
	Placements: { string }, -- index 1 = winner
	Rounds: number,
	EndedByTimeout: boolean,
	Derived: { [string]: DerivedFighter },
	FinalHp: { [string]: number },
	Events: { BattleEvent },
}

type Runtime = {
	Id: string,
	Team: number,
	Order: number,
	D: DerivedFighter,
	Hp: number,
	Shield: number,
	Stunned: boolean,
	DotTurns: number,
	DotTick: number,
	TurnsTaken: number,
	Alive: boolean,
	KoRound: number,
}

local function cfgValue(overrides: { [string]: number }?, key: string): number
	if overrides and overrides[key] ~= nil then
		return overrides[key]
	end
	return (GameConfig.BATTLE :: any)[key] :: number
end

-- Turns a stat block into concrete battle numbers. Exposed for the HUD (tooltips) and tests.
function BattleEngine.Derive(
	id: string,
	stats: StatBlock,
	trending: string?,
	overrides: { [string]: number }?,
	damageBuffPct: number?,
	bonusShield: number?
): DerivedFighter
	local function c(key: string): number
		return cfgValue(overrides, key)
	end
	local trendMult = c("TrendingScalingMultiplier")
	local function s(statKey: string): number
		local v = math.max(0, (stats :: any)[statKey] or 0)
		return if trending == statKey then v * trendMult else v
	end

	return {
		Id = id,
		MaxHp = math.floor(c("HpBase") + s("Grind") * c("HpPerGrind")),
		Damage = (c("DamageBase") + s("Popularity") * c("DamagePerPopularity")) * (1 + (damageBuffPct or 0)),
		CritMult = c("CritMultBase") + s("Wealth") * c("CritMultPerWealth"),
		Shield = math.floor(s("Wealth") * c("ShieldPerWealth") + (bonusShield or 0)),
		Dodge = math.min(c("DodgeCap"), s("Comedy") * c("DodgePerComedy")),
		Stun = math.min(c("StunCap"), s("Comedy") * c("StunPerComedy")),
		MultiHit = math.min(c("MultiHitCap"), s("Influence") * c("MultiHitPerInfluence")),
		Swarm = s("Influence") * c("SwarmPerInfluence"),
		DotApply = math.min(c("DotApplyCap"), s("Drama") * c("DotApplyPerDrama")),
		DotTick = s("Drama") * c("DotTickPerDrama"),
		Cleanse = math.min(c("CleanseCap"), s("Drama") * c("CleansePerDrama")),
	}
end

function BattleEngine.Simulate(fighters: { FighterInput }, opts: BattleOptions): BattleResult
	assert(#fighters >= 2, "BattleEngine.Simulate needs at least 2 fighters")
	local rng = Random.new(opts.Seed)
	local overrides = opts.Config
	local record = opts.RecordEvents ~= false
	local events: { BattleEvent } = {}
	local critChance = cfgValue(overrides, "CritChance")
	local maxRounds = cfgValue(overrides, "MaxRounds")
	local swarmEvery = math.max(1, math.floor(cfgValue(overrides, "SwarmEveryNTurns")))
	local dotTurns = math.floor(cfgValue(overrides, "DotTurns"))

	local function emit(ev: BattleEvent)
		if record then
			table.insert(events, ev)
		end
	end

	local runtimes: { Runtime } = {}
	local derivedById: { [string]: DerivedFighter } = {}
	for idx, f in ipairs(fighters) do
		local d = BattleEngine.Derive(f.Id, f.Stats, opts.Trending, overrides, f.DamageBuffPct, f.BonusShield)
		derivedById[f.Id] = d
		table.insert(runtimes, {
			Id = f.Id,
			Team = f.Team or idx,
			Order = idx,
			D = d,
			Hp = d.MaxHp,
			Shield = d.Shield,
			Stunned = false,
			DotTurns = 0,
			DotTick = 0,
			TurnsTaken = 0,
			Alive = true,
			KoRound = 0,
		})
	end

	-- Initiative: Comedy + Influence (quick wit, chat speed); ties broken by a seeded coin, never by seat order.
	local tiebreak: { [string]: number } = {}
	for _, r in ipairs(runtimes) do
		tiebreak[r.Id] = rng:NextNumber()
	end
	local turnOrder = table.clone(runtimes)
	table.sort(turnOrder, function(a, b)
		local ia = a.D.Dodge + a.D.MultiHit
		local ib = b.D.Dodge + b.D.MultiHit
		if ia ~= ib then
			return ia > ib
		end
		return tiebreak[a.Id] > tiebreak[b.Id]
	end)

	local function aliveTeams(): number
		local seen: { [number]: boolean } = {}
		local n = 0
		for _, r in ipairs(runtimes) do
			if r.Alive and not seen[r.Team] then
				seen[r.Team] = true
				n += 1
			end
		end
		return n
	end

	local function applyDamage(target: Runtime, amount: number, round: number, src: string, kind: string)
		local dmg = math.max(0, math.floor(amount + 0.5))
		local absorbed = 0
		if target.Shield > 0 and dmg > 0 then
			absorbed = math.min(target.Shield, dmg)
			target.Shield -= absorbed
			dmg -= absorbed
		end
		target.Hp = math.max(0, target.Hp - dmg)
		emit({
			Round = round,
			Type = kind,
			Src = src,
			Dst = target.Id,
			Amount = dmg,
			Absorbed = absorbed,
			DstHp = target.Hp,
			DstShield = target.Shield,
		})
		if absorbed > 0 and target.Shield == 0 then
			emit({ Round = round, Type = "ShieldBreak", Dst = target.Id })
		end
		if target.Hp <= 0 and target.Alive then
			target.Alive = false
			target.KoRound = round
			emit({ Round = round, Type = "KO", Src = src, Dst = target.Id })
		end
	end

	local function pickTarget(attacker: Runtime): Runtime?
		local candidates = {}
		for _, r in ipairs(runtimes) do
			if r.Alive and r.Team ~= attacker.Team then
				table.insert(candidates, r)
			end
		end
		if #candidates == 0 then
			return nil
		end
		if #candidates == 1 then
			return candidates[1]
		end
		return candidates[rng:NextInteger(1, #candidates)]
	end

	local function strike(attacker: Runtime, target: Runtime, round: number, isExtra: boolean)
		if not target.Alive then
			return
		end
		if rng:NextNumber() < target.D.Dodge then
			emit({ Round = round, Type = "Dodge", Src = attacker.Id, Dst = target.Id })
			return
		end
		local dmg = attacker.D.Damage
		local kind = if isExtra then "MultiHit" else "Hit"
		if rng:NextNumber() < critChance then
			dmg *= attacker.D.CritMult
			kind = "Crit"
		end
		applyDamage(target, dmg, round, attacker.Id, kind)
		if not target.Alive then
			return
		end
		if rng:NextNumber() < attacker.D.Stun and not target.Stunned then
			target.Stunned = true
			emit({ Round = round, Type = "Stun", Src = attacker.Id, Dst = target.Id })
		end
		if rng:NextNumber() < attacker.D.DotApply then
			target.DotTurns = dotTurns
			target.DotTick = math.max(target.DotTick, attacker.D.DotTick)
			emit({ Round = round, Type = "DotApply", Src = attacker.Id, Dst = target.Id, Amount = target.DotTick })
		end
	end

	local roundsPlayed = 0
	local endedByTimeout = false
	for round = 1, maxRounds do
		roundsPlayed = round
		for _, actor in ipairs(turnOrder) do
			if actor.Alive and aliveTeams() > 1 then
				-- 1) Damage-over-time ticks at the start of the actor's turn; Drama may cleanse it first.
				if actor.DotTurns > 0 then
					if rng:NextNumber() < actor.D.Cleanse then
						actor.DotTurns = 0
						actor.DotTick = 0
						emit({ Round = round, Type = "Cleanse", Dst = actor.Id })
					else
						actor.DotTurns -= 1
						applyDamage(actor, actor.DotTick, round, "DoT", "DotTick")
						if actor.DotTurns == 0 then
							actor.DotTick = 0
						end
					end
				end

				if actor.Alive then
					if actor.Stunned then
						-- 2) Roast Stun: lose this turn.
						actor.Stunned = false
						emit({ Round = round, Type = "Stunned", Dst = actor.Id })
					else
						-- 3) Attack (+ Influence multi-hit), then Chat Swarm every N turns.
						actor.TurnsTaken += 1
						local target = pickTarget(actor)
						if target then
							strike(actor, target, round, false)
							if rng:NextNumber() < actor.D.MultiHit then
								local follow = if target.Alive then target else pickTarget(actor)
								if follow then
									strike(actor, follow, round, true)
								end
							end
							if actor.TurnsTaken % swarmEvery == 0 and actor.D.Swarm > 0 then
								local swarmTarget = pickTarget(actor)
								if swarmTarget then
									applyDamage(swarmTarget, actor.D.Swarm, round, actor.Id, "Swarm")
								end
							end
						end
					end
				end
			end
		end
		if aliveTeams() <= 1 then
			break
		end
		if round == maxRounds then
			endedByTimeout = true
			emit({ Round = round, Type = "Timeout" })
		end
	end

	-- Placements: alive fighters by HP% (desc), then KO'd fighters by how long they survived.
	local ranked = table.clone(runtimes)
	table.sort(ranked, function(a, b)
		if a.Alive ~= b.Alive then
			return a.Alive
		end
		if a.Alive then
			local pa = a.Hp / a.D.MaxHp
			local pb = b.Hp / b.D.MaxHp
			if pa ~= pb then
				return pa > pb
			end
		elseif a.KoRound ~= b.KoRound then
			return a.KoRound > b.KoRound
		end
		return tiebreak[a.Id] > tiebreak[b.Id]
	end)

	local placements: { string } = {}
	local finalHp: { [string]: number } = {}
	for _, r in ipairs(ranked) do
		table.insert(placements, r.Id)
		finalHp[r.Id] = r.Hp
	end

	return {
		Seed = opts.Seed,
		Trending = opts.Trending,
		WinnerId = placements[1],
		WinnerTeam = ranked[1].Team,
		Placements = placements,
		Rounds = roundsPlayed,
		EndedByTimeout = endedByTimeout,
		Derived = derivedById,
		FinalHp = finalHp,
		Events = events,
	}
end

return BattleEngine
