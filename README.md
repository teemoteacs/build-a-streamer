# INFLUENCER BATTLE

A Roblox table battler. You collect **parody influencers**, roll their six stats, build the strongest combination, and beat rivals in quick **pick-a-stat showdowns**. Built with **Rojo + strict Luau**. (Formerly *Build a Streamer*.)

- Plan, architecture, decisions: [`PROJECT_PLAN.md`](PROJECT_PLAN.md)
- Progress checklist: [`TODO.md`](TODO.md)
- Older design notes: [`docs/DESIGN_DECISIONS.md`](docs/DESIGN_DECISIONS.md), [`docs/GDD.md`](docs/GDD.md)

---

## How a match plays (about 90 s)

1. **Sit at a table** (walk up and press E, or tap **PLAY** / **VS AI**). If no real rival sits within a few seconds, a bot fills the seat. Everyone else in the lobby gets a "*X needs an opponent… JOIN*" card.
2. **TRENDING:** one stat is announced. Winning it in the showdown is worth **2 points**.
3. **DRAFT (6 spins):** each spin reveals a parody influencer with **all six stats**. Tap **one empty slot** to keep that stat. Empty slots preview exactly what you'd keep, and the best one glows. You get one free **REROLL** and one free **SWAP** per match. **STEAL** tokens are earned from win streaks and the Win Road.
4. **SHOWDOWN:** the picker chooses a stat and both values are compared. Higher wins the point, and the **loser picks next**. First to **3** wins. A tie scores nobody. If every stat is used, the higher six-stat total wins.
5. **Rewards:** cash, trophies, XP, quest progress. Every influencer you roll joins your **Index** (collection).

Other modes: **Arena** (seeded HP auto-battle using your six stats, unlocks at 5 wins) and **4-player FFA** on the **Pro Rooftop** (10 wins or 250 trophies).

## Progression

| System | Where | Notes |
| :-- | :-- | :-- |
| Daily rewards | FREE tile / gift by spawn | 7-day streak on the server's UTC clock. Missing a day restarts it |
| Playtime gifts | FREE → PLAYTIME | Server-timed per session |
| Quests | QUESTS chip / quest board | 3 daily (reset at UTC midnight) + long-term milestones |
| Win Road | WIN ROAD tile | Trophy milestones: cash, Fan Mail, titles, chairs, Pro Rooftop |
| Fan Mail | CRATES tile | **Earned only.** Rolls a free influencer with the published odds |
| Index | INDEX tile / showcase | Collection, best roll per stat, set your cosmetic **Main**, exact odds |
| Levels | HUD bottom-left | XP from battles and quests, cash on level up |
| Leaderboards | Towers at the end of the walkway | TOP CASH / WINS / STREAKS (global in a published game) |

**Monetization:** optional and cosmetic only (Creator Bundle, Rooftop VIP pass, Confetti Clip Cannon). There are no paid rolls, no paid luck and no paid stat advantages. IDs are `0` until you paste real ones into `GameConfig.GAMEPASSES` / `DEV_PRODUCTS`, and a `0` ID can never be bought on a live server.

---

## Setup

```bash
aftman install                       # rojo, selene, stylua, wally (see aftman.toml)
rojo build default.project.json -o InfluencerBattle.rbxlx
```

Open `InfluencerBattle.rbxlx` in Roblox Studio and press **Play**. The whole lobby is built at runtime by `WorldBuilderService`, so the place file only holds scripts.

**Live sync while developing:** run `rojo serve default.project.json`, then click **Connect** in Studio's Rojo panel.

**Saving:** an unpublished place runs in memory-only mode (progress resets each play-test). To test real saving, publish the place and turn on **Game Settings → Security → Enable Studio Access to API Services**.

## Testing

| What | How |
| :-- | :-- |
| Lint | `selene src` (expect 0 errors / 0 warnings) |
| Unit tests | In Studio (Edit mode) command bar: `require(game.ServerStorage.Tests.TestRunner).RunAll()`, which returns passed, failed, failures. Covers showdown rules, roster/roll limits, odds, Arena engine, battle adapter |
| Balance | `require(game.ServerStorage.Tools.BalanceSim)` (Arena mode stat-dominance report → `docs/balance/`) |
| Play-test | Play → claim daily → PLAY → draft 6 slots → showdown → results → check Quests / Win Road / Index updated |
| Multiplayer | Studio **Test → Clients and Servers → 2 players**: one sits, the other gets the JOIN invite |
| Mobile | Studio Device emulator (e.g. iPhone XR, landscape) |

## Project layout

```text
src/
  ReplicatedStorage/Shared/
    GameConfig.luau            all tuning: stats, rarities, timings, rewards, quests, Win Road, audio, flags
    StreamerPublicConfig.luau  75 parody influencers (names, rarity, platform, tagline, base stats) + synergies
    CharacterLook.luau         deterministic original look per character (shared by 3D rig + 2D card)
    ShowdownRules.luau         pure pick-a-stat rules (unit-tested)
    OddsCalculator.luau        exact odds shown in the [?] panel = the server's roll odds
    BattleEngine.luau          Arena HP engine
    RigAndGagGenerator.luau    procedural parody rigs + VFX gags
    Remotes.luau               remote registry
  ServerStorage/
    Private/StreamerSecretStats.luau   server roll variance (base ±6)
    Tests/*.spec.luau, Tools/BalanceSim.luau
  ServerScriptService/
    Main.server.luau           bootstrap
    Services/
      DataService              session-locked, versioned saves, autosave, safe load
      ProgressionService       XP, daily, quests, Win Road, playtime, tutorial, settings
      RosterService            collection, best rolls, Main, Fan Mail
      DraftAndTableService     tables, chairs, draft, bots, Stat Showdown, payouts
      ShowdownService          synergy → effective stats
      BattleService            Arena adapter
      LeaderboardService       OrderedDataStore boards
      MonetizationService      cosmetic purchases only
      WorldBuilderService      Influencer City rooftop lobby
      RateLimiter, ComplianceAndAnalytics
  StarterPlayer/StarterPlayerScripts/
    ClientMain.client.luau     routes server events to the UI
    UI/ Theme, UIKit, LobbyHud, MatchScreen, MetaScreens, CharacterArt, Popups, Tutorial, Ambient, BattlePlayback
```

## Content rules (parody and safety)

Every character is a fictional parody: a changed name, an original blocky look, original card art. The game uses no real photos, no real creator avatars, no real logos and no voice clones. "Drama" is playful and invented. If a name or tagline ever needs changing, edit `StreamerPublicConfig.luau`. Save data keys on `STR_xxx` ids, so renames are safe.
