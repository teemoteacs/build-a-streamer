# Design Decisions — v4 merge (Arena Auto-Battle)

Last updated: 2026-11-28 · Branch `phase-1-2/arena-autobattle`

This document records how the v4 master prompt (HP auto-battle, Luck multiplier, likeness rules) was merged into the existing v2/v3 codebase without deleting working systems. Every replaced behavior sits behind a flag in `GameConfig.luau`.

## 1. Battle mode

| Flag | Value | Meaning |
| :-- | :-- | :-- |
| `GameConfig.BATTLE_MODE` | `"ArenaAutoBattle"` (default) | Seeded HP auto-battle (`Shared/BattleEngine.luau` + `Services/BattleService.luau`) |
| | `"CategoryClash"` | Legacy v2 6-category point clash (`Services/ShowdownService.luau`), kept as a fast mode |

**The draft did not change.** v2 already places each spun card into one of 6 stat slots, and only that slot's stat counts. That is exactly the v4 rule "lock ONE stat from the card into one open slot". So `DraftAndTableService` keeps its state machine and only the resolve step switches on `BATTLE_MODE`.

### Pipeline (ArenaAutoBattle)
1. `ShowdownService.ResolveMatch` still runs. It computes each slot's **effective stat** with the v2 synergies applied (Platform Trio +5, Collab +8, Beef ±5 head-to-head). Its 6 `Steps` become the HUD's quick **stat reveal**. Points are zeroed in this mode.
2. `BattleService.BuildFighters` converts synergies into **battle modifiers** (table below).
3. `BattleEngine.Simulate(fighters, { Seed, Trending })` runs the fight. The result carries the `Seed` and full `Fighters` input, so any match can be replayed exactly.
4. `Standings` keep the v2 shape (`Placement`, `TotalPoints` = HP left), so payouts, streaks, trophies and the results screen work unchanged.

### Stat → battle effect (tunable in `GameConfig.BATTLE`)

| Stat | Effect | Formula (defaults) |
| :-- | :-- | :-- |
| Popularity | Base attack damage | `20 + 0.46 × Pop` |
| Wealth | Crit multiplier + Sponsor Shield | crit 15% chance, `1.5 + 0.011 × Wealth`×; shield `2.2 × Wealth` HP absorbed first |
| Comedy | Dodge + Roast Stun | dodge `0.28% × Comedy` (cap 35%); stun on hit `0.16% × Comedy` (cap 20%), target skips its next turn |
| Influence | Multi-hit + Chat Swarm | extra hit `0.34% × Infl` (cap 45%); undodgeable swarm `0.55 × Infl` every 3rd turn |
| Drama | "CANCELLED" DoT + DoT cleanse | apply DoT on hit `0.45% × Drama` (cap 50%) for 3 turns at `0.2 × Drama`/tick; cleanse own DoT `0.75% × Drama`/turn (cap 75%) |
| Grind | Max HP | `520 + 4.4 × Grind` |

The prompt says Drama "cancels DoT". A cleanse needs a DoT source, so Drama does both: it applies the CANCELLED DoT and cleanses it. That keeps the GDD's "Cancelled" gag and makes Drama a real stat.

Turn order: higher (dodge + multi-hit), so Comedy/Influence act first. Ties go to a seeded coin, never to seat order. Max 30 rounds, then highest HP% wins.

### Synergies → battle modifiers

| v2 system | v4 battle effect |
| :-- | :-- |
| Platform Trio (3+ same platform) | Kept: +5 effective stat on matching cards |
| Collab pair | Kept +8 stat, **plus** team damage buff +6% per active pair |
| Beef pair | Kept ±5 head-to-head, **plus** the Beef winner drains 10 Drama from the rival |
| 2x Trending | Doubles the **scaling term** of that stat for every fighter (e.g. Grind HP per point ×2) |
| Top-2 stat tells | Draft-only information, no battle effect (unchanged) |
| STEAL + Steal Shield | The victim's Steal Shield carries into the arena as +60 Sponsor Shield |

## 2. Rarity & Luck

- **Secret** already existed above Mythic (3 cards: `STR_073`–`STR_075`; MrFeast's Secret variant is `STR_074` "1B Gold Mr. Feast").
- `GameConfig.LUCK.Model = "MythicSecretOnly"` (default). Luck = `1 + 1.0 (2x pass) + 0.25 (Index collector)`. It multiplies **only** the Mythic and Secret weights, and Common gives up the difference. Legacy hand-tuned tier tables remain under `"TierTables"`.
- All odds are normalized with largest-remainder rounding to 0.1%, so every distribution, including comeback pity, totals exactly 100.0%. **Bug fixed:** the old comeback-pity math rounded each tier on its own and totalled 100.1%.
- The server rolls from the same distribution the `[?]` panel displays (`OddsCalculator.GetExactPercentages`).

## 3. Bots & timeouts

- `GameConfig.BOT_SKILL`: **Easy** (35% best pick), **Normal** (75%, the previous behavior), **Hard** (100%, judges each slot by value minus the roster mean). Easy bots face a player on their first match (80%+ Match-1 win target). Hard bots are the Redemption boss. Everyone else gets Normal.
- **Timeout auto-pick:** an AFK or slow human now gets the card's **best open slot**. Before, the slot was random.
- Disconnects: unchanged seamless bot takeover.

## 4. Likeness / parody guardrails

`GameConfig.LIKENESS` (both `false`, must stay false for release):
- `UseRealAccountAvatars`: the rig generator used `Players:CreateHumanoidModelFromUserId(<real creator's account>)`, and cards used `rbxthumb` headshots of those accounts. Both are now off. Rigs fall back to the procedural blocky parody rig, and cards show a rarity-colored monogram until original art is uploaded to `PortraitAssetId`.
- `UseRealPhotoGameAssets`: cards no longer load `rbxgameasset://Images/STR_xxx` (the real photos in `assets/streamer_photos/`). Those files are not shipped. They will be replaced by original card art in Phase 4.

## 5. Monetization safety

- **Bug fixed:** a product ID left at `0` was granted for free on live servers. The free test grant now only happens when `RunService:IsStudio()`. Live servers show "not available yet".

## 6. Testing

- Unit tests: `ServerStorage/Tests/*.spec` with a dependency-free runner (`require(game.ServerStorage.Tests.TestRunner).RunAll()`).
- Balance: `ServerStorage/Tools/BalanceSim.luau` simulates N headless matches through the live `BuildFighters` path. It reports P(win | higher stat) per stat (target ≤ 60%), card-owner win rate per rarity, seat bias, timeouts and rounds. Results go in `docs/balance/`.

---

# Influencer Battle v1 (2026-11-28)

The new master brief renamed the game and changed several rules. This section records how it was merged.

| Decision | Why |
| :-- | :-- |
| **Extended the existing codebase** instead of starting over | The table state machine, saving, roster, UI kit and lobby builder already worked. The place file holds only Rojo scripts, so nothing in Studio was lost. |
| **Default battle = Stat Showdown** (pick a stat, compare, loser picks next, trending ×2, first to 3). `ShowdownRules.luau` is pure and unit-tested | The brief's battle flow: "players choose one of the six stats, the selected stat is compared, the winner receives a point". "Loser picks next" removes the first-picker advantage that alternating picks would create. |
| Arena auto-battle kept as a **table mode** that unlocks at 5 wins | `blueprint.txt` asks for an auto-battle, and it is fully built and balance-tested. |
| **All six stats are visible** on every roll. The server adds ±6 variance per roll | The brief bans hidden mechanics ("what they are rolling / why it's strong / how the opponent compares"). Variance keeps rolls exciting and makes "best roll" in the collection meaningful. |
| **Every paid advantage removed** (paid reroll, See Best, Reveal All, Shuffle, Extra Spin, 2x Mythic Luck, Save Streak) | The brief forbids paid random rolls and pay-to-win. This overrides the blueprint's monetization list. Testers' paid credits were migrated to free tokens or cash (data v3 migration). |
| Monetization = Creator Bundle (cosmetic), Rooftop VIP (area access only, same rules), Confetti Clip Cannon (cosmetic) | These are optional and clearly described. |
| **Roster likeness pass**: 75 parodic names, taglines with real controversies rewritten, real creator account IDs and real photos deleted from the repo | "No exact creator photographs", "no real accusations about real people". A character based on a deceased creator was replaced with a fully fictional one (Pixel Paladin). |
| **Original art without uploads**: `CharacterLook` drives both the 3D rig and the 2D `CharacterArt` card | Blender isn't installed. This gives 75 distinct, consistent portraits today, and illustrated art can replace them later via `PortraitAssetId`. |
| Kept 6 rarity tiers (Common · Rare · Epic · Legendary · Mythic · **Secret**) instead of adding Uncommon | The brief says "such as". Keeping them preserves save data, odds tests and the balance sim. |
| Fan Mail crates are **earned only** and use the same odds as the draft | Satisfies "collection rolls" without paid gambling. |
| Physical chairs: joining seats your avatar. On the match end the server destroys the seat weld and steps you off, with a 4 s re-sit guard | Humanoids are client-owned, so `Sit = false` alone bounced back and auto-queued a new match (found in play-testing). |
| Studio-only `ServerStorage.IB_DebugStudioOnly` BindableFunction | Lets play-test tooling grant unlocks. It's created only when `RunService:IsStudio()`, so it never exists live. |
