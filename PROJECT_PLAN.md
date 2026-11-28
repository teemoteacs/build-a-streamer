# INFLUENCER BATTLE: Project Plan

Working title: **Influencer Battle** (formerly *Build a Streamer*). Last updated 2026-11-28.

Influencer Battle is a Roblox table battler. You collect fictional parody influencers, roll their six stats, build the strongest combination, and beat other players in short, readable stat showdowns.

---

## 0. What the inspection found

| Item | Status |
| :-- | :-- |
| Project | `D:\Roblox Game\build-a-streamer`. Rojo 7.4.4 + strict Luau, about 12k lines. Git branch `phase-1-2/arena-autobattle`. |
| Workflow | Rojo (`default.project.json`) is the source of truth. The `.rbxlx` holds only Rojo scripts. The lobby is built procedurally at runtime by `WorldBuilderService`, so `rojo build` regenerates the place in full. |
| Existing systems | Table state machine with a 6-spin draft and bots (`DraftAndTableService`), HP Arena auto-battle (`BattleEngine`/`BattleService`), category clash (`ShowdownService`), session-locked saving (`DataService`), receipts (`MonetizationService`), rate limiter, a 75-character roster, procedural city lobby, UIKit/Theme component kit, 12 original icons, procedural UI textures, 5 original SFX, unit tests and a balance sim. |
| Blueprint | Found at `Desktop\blueprint.txt` (Build a Streamer core loop, 6 stat effects, squad split, monetization). Read in full. See §9 for how its ideas were merged. |
| Older brief | `Desktop\BUILD_A_STREAMER_MASTER_PROMPT.md` (v4 prompt that produced the current code). |
| References | `Desktop\Streamer Battle\map and ui.png`, `ui ingame.png`, `ui start.png`: studied. **Not found anywhere on disk:** `image_2026-11-28_193203978.png` (icon pack) and `image(2).png`. They weren't attached to this conversation either. The existing `assets/ui/icon_sheet_v1.png` (original, same chunky style) stands in for the icon pack. |
| Video | The YouTube UI reference can't be watched from this environment, because it has no video playback. The motion spec below comes from the still references and genre conventions. |

### Tool availability (checked, not assumed)

| Tool | Available? | Use |
| :-- | :-- | :-- |
| Roblox Studio + Studio MCP | Yes (Studio installed, MCP connected; a place must be open) | Play-tests, screenshots, console |
| Rojo / selene / stylua (aftman) | Yes | Build, lint, format |
| luau-lsp | **No** | Static checks use selene, plus Studio's script analysis during play-tests |
| Figma MCP | Yes (connector) | Design kit exists from the earlier phase (`docs/screenshots/phase3/1x_figma_*.png`) |
| ElevenLabs (creative connector) | Yes (spends account credits) | Original SFX. 5 already exist in `assets/audio/sfx` |
| Blender | **No** (not installed; no Blender MCP in this session) | Fallback: procedural Roblox geometry built by script (fully functional, no external models) |
| Forge GUI | **No** (not installed, no connector) | Skipped. UI is built in code with UIKit to the same standard |
| Python | No (Store alias only) | n/a |

---

## 1. Concept and core loop

**Pitch:** Build the ultimate internet celebrity. Spin parody influencers, keep their best stat, and out-clout your rivals.

```
Lobby → claim daily / free rewards → sit at a table (or Quick Match / Practice vs AI)
  → DRAFT: 6 spins. Each spin reveals a parody influencer and all SIX stats.
           Put ONE of its stats into one of your 6 empty stat slots.
  → SHOWDOWN: rounds. The round's picker chooses a stat, both builds compare it,
              higher wins the point (TRENDING stat = 2 points). Loser of a round picks next.
              First to 3 points wins.
  → Rewards: cash, trophies, XP, quest progress, collection progress
  → Unlock: Win Road rewards, titles, cosmetics, Pro Rooftop (4-player tables), Arena mode
  → Repeat
```

The player always sees:
- **What they rolled:** name, rarity, and all six stat numbers.
- **What they keep:** the slot preview shows exactly what changes.
- **Why it's strong:** a bar for each stat, with the best stat highlighted.
- **How they compare:** the opponent's filled slots are visible.
- **What they won and what's next:** the results screen with a Win Road progress bar.

**Persistent collection:** every influencer you roll goes into your **Collection** (Index), with your **best roll** for each stat and a roll count. You can **equip** one owned influencer as your *Main*. Your Main shows on your overhead tag, your battle intro card and the lobby showcase. It's cosmetic and gives no stat advantage. **Fan Mail crates** are earned only (daily, quests, Win Road), never bought. Each one rolls a free influencer into your collection.

---

## 2. Six stats

| Stat | Theme | Icon |
| :-- | :-- | :-- |
| Popularity | Fame, audience size | crown ★ |
| Wealth | Money, sponsors | cash $ |
| Comedy | Memes, humor | laugh HA |
| Influence | Trends, opinion | megaphone @ |
| Drama | Playful chaos (fictional only) | lightning ! |
| Grind | Consistency, upload schedule | clock 24 |

Range is 1–100. Each roll is the character's base stats ±6 (server RNG), clamped to 1..100. Rarity raises the **peak** stats, but every card has weak stats, and you only keep ONE stat from each card. That keeps Commons useful as specialists (several Commons have a 65–72 peak) and stops rare cards from being automatically unbeatable.

## 3. Rarity

Common · Rare · Epic · Legendary · Mythic · Secret (the existing six tiers are kept so save data, odds tests and the balance sim stay valid). Each tier has its own color, shape glyph (colorblind-safe), reveal timing, flash and sound. Odds are shown exactly (to 0.1%) in the `[?]` panel. Luck only comes from **earned** sources (Index milestones). There are no paid luck boosts and no paid rolls.

## 4. Battle rules (Stat Showdown, default mode)

1. After the draft, both builds are visible.
2. Round 1 picker: a seeded coin flip. After that, **the loser of the previous round picks** (catch-up rule).
3. The picker has 8 s to choose any unused stat. On timeout, the server picks the picker's strongest unused stat.
4. Compare values. Higher wins 1 point. The **TRENDING** stat (announced at match start) is worth 2. A tie gives no points.
5. First to **3 points** wins. If all six stats are used without a winner, the higher total of all six stats wins, then a seeded coin.
6. 4-player FFA: the highest value scores, the lowest picks next. The same first-to-3 rule applies.

Alternate modes: **Arena** (the existing seeded HP auto-battle, unlocked at 5 wins) and **Category Clash** (legacy, behind a flag).

---

## 5. Technical architecture (adapted to the existing project)

```
src/
  ReplicatedStorage/Shared/
    GameConfig.luau            constants, economy, progression tables, feature flags
    CharacterDefinitions.luau  NEW: 75 parody influencers: name, rarity, platform, tagline, look, BASE STATS (public)
    StreamerPublicConfig.luau  compatibility shim → CharacterDefinitions (old requires keep working)
    StatDefinitions.luau       NEW: stat display meta (name, color, glyph, description)
    OddsCalculator.luau        exact odds (unchanged API)
    BattleEngine.luau          HP Arena engine (Arena mode)
    ShowdownRules.luau         NEW: pure Stat Showdown rules (round resolve, picker, win check), unit tested
    Remotes.luau               remote registry (+ new events/functions)
  ServerStorage/Private/StreamerSecretStats.luau  shim → CharacterDefinitions base stats + server roll variance
  ServerScriptService/
    Main.server.luau           bootstrap
    Services/
      DataService.luau         session lock + versioning + AUTOSAVE + safe-load (never overwrites on failure)
      DraftAndTableService.luau tables, seats, draft, bots, Stat Showdown loop (Matchmaking + Battle)
      ShowdownService.luau     synergy + category scoring (shared by modes)
      BattleService.luau       Arena adapter
      ProgressionService.luau  NEW: XP/levels, Daily rewards (server time + streak), Quests, Win Road, Playtime
      CollectionService.luau   NEW (IBCollection): owned characters, best stats, equip Main, Fan Mail crates
      LeaderboardService.luau  NEW: OrderedDataStore boards → lobby towers + UI
      MonetizationService.luau cosmetics/passes only (no paid random items, no paid advantages)
      WorldBuilderService.luau procedural Influencer City lobby
      RateLimiter / ComplianceAndAnalytics
  StarterPlayer/StarterPlayerScripts/
    DraftHudController.client.luau  draft + showdown HUD (existing, extended)
    UI/ Theme, UIKit, LobbyHud, MetaScreens (now live), DraftActionBar, BattlePlayback,
        ShowdownPicker (NEW), CratesScreen (NEW), Leaderboards (NEW), Tutorial (NEW), AudioSettings
```

**Server authority:** rolls, stat values, slot locks, showdown resolution, rewards, quests, daily claims, crates, purchases and inventory. The client only sends intents (`SelectSlot`, `PickStat`, `Claim*`). Every remote is type-checked, rate-limited (`RateLimiter`), state-checked (phase, ownership) and idempotent (claim keys, receipt ring buffer).

**Saving:** `UpdateAsync` session lock, `Version` field and migrations, 60 s autosave, save on PlayerRemoving, parallel BindToClose. A failed load **never** falls back to defaults on a live server: the player is kicked with a retry message. Studio (unpublished) runs in memory-only mode.

## 6. UI screens

| # | Screen | Where |
| :-- | :-- | :-- |
| 1 | Lobby HUD (left FREE/SHOP/SKINS/TITLES, right PROFILE/WIN ROAD/INDEX/CRATES, top timer/quests/settings, bottom cash/boost/play) | `LobbyHud` |
| 2 | Draft rolling screen (reel, rarity reveal, six stat bars) | `DraftHudController` |
| 3 | Stat selection (slots with preview) | `DraftHudController` |
| 4 | Collection / Index (owned, best stats, equip Main) | `MetaScreens` Index |
| 5 | Battle table interaction (3D billboard: mode, seats, status, countdown + prompt) | `WorldBuilderService` |
| 6 | Showdown screen (stat picker, compare animation, score pips) | `ShowdownPicker` |
| 7 | Victory / defeat (count-up rewards, next unlock) | `DraftHudController` |
| 8 | Daily rewards (7-day strip, streak, server timer, claim) | `MetaScreens` |
| 9 | Shop (cosmetics for cash, optional passes) | existing shop |
| 10 | Profile | `MetaScreens` |
| 11 | Leaderboards (towers + modal) | `Leaderboards` |
| 12 | Quests (daily + long-term, claim) | `MetaScreens` |
| 13 | Settings (music / SFX volume, reduce motion, text size) | `MetaScreens` |
| 14 | Tutorial (arrows, highlights, short steps) | `Tutorial` |
| 15 | Fan Mail crates (earned rolls, rarity reveal) | `CratesScreen` |

Style: bold cartoon, thick ink outlines, saturated gradients, bevel textures, drop-shadow text (Fredoka One), 44 px+ touch targets, scaled layouts for phones.

## 7. Asset plan

| Asset | Source |
| :-- | :-- |
| UI icons (12) | Existing original icon sheet (`assets/ui/icons`) |
| Stat icons | Glyph badges in stat colors (no upload needed). Illustrated set is a TODO |
| Character avatars | Procedural blocky rigs with per-character colors and accessories (`RigAndGagGenerator`), plus rarity-framed monogram cards. **No real photos, no real account avatars** |
| Lobby | Procedural city: plaza, walkway, neon signs, billboards, towers, rooftop (`WorldBuilderService`) |
| SFX | 5 original ElevenLabs SFX exist. More are listed in TODO. Built-in fallbacks keep everything audible until uploaded |
| Music | Toggle + volume slider. A licensed/original track is a TODO (none bundled) |
| 3D props | Blender unavailable → procedural primitives (trophies, crates, cash, stat orbs) |

## 8. Phases

1. **Foundation:** rebrand, plan docs, roster likeness pass, data versioning + autosave.
2. **Character system:** public stats with server roll variance, six-stat reveal, collection + best stats, equip Main, Fan Mail crates.
3. **Battle:** Stat Showdown rules + picker UI, bots, table billboards, leave table, earned-only powerups.
4. **Progression:** XP/levels, daily streak, quests, Win Road claims, playtime, leaderboards, rooftop + Arena unlocks.
5. **Polish:** tutorial, audio settings, rarity-specific reveals, motion pass, lobby dressing.
6. **Testing:** unit tests, selene, Studio play-tests (desktop + phone), disconnect/spam/DataStore-failure checks.

## 9. Blueprint merge decisions

| Blueprint idea | Decision |
| :-- | :-- |
| Sit at 2–4 player tables + solo AI | Kept (1v1 + 4P FFA tables, bot backfill, Practice vs AI) |
| 6-spin draft, lock one stat per spin | Kept as the build phase, with **all six stats now visible** (the new brief bans hidden mechanics) |
| Auto-battle with stat effects | Kept as **Arena** mode (unlocked at 5 wins). Default is Stat Showdown (the new brief's pick-a-stat rounds) |
| Pro Rooftop at 10 wins | Kept |
| Mid-match Reroll 29 R$, 2x Mythic Luck 149 R$, +1 Extra Spin 249 R$ | **Removed.** The new brief forbids paid random rolls and pay-to-win. Rerolls and Steals are earned tokens. Luck comes only from Index milestones |
| Instant Pro Rooftop 99 R$ | Kept as an optional pass. The rooftop gives no stat advantage |

## 10. Testing plan

- **Unit:** `ShowdownRules` (round resolve, picker rotation, trending double, tie, exhaust tiebreak), roll variance clamp, daily streak/time math, quest reset, odds totals (existing), BattleEngine (existing).
- **Static:** `selene src`, `stylua --check src`.
- **Studio play-tests:** join → daily claim → Quick Match vs bot → draft → showdown → results → rewards saved. Also: leave table mid-queue, spam-click slots/claims, two-player local server test, phone emulation (iPhone XR) for HUD + draft + showdown.
- **Failure cases:** DataStore unavailable (Studio unpublished = memory mode), disconnect mid-showdown (bot takeover), repeated claim remotes (idempotent).

## 11. Blockers / needs from you

- **Robux IDs:** passes/products stay at `0` and can't be bought on live servers until real IDs are pasted into `GameConfig`.
- **Audio upload:** new SFX need uploading to Roblox (Open Cloud key with asset write, or manual upload). Until then, built-in fallback sounds play.
- **Missing references:** the icon pack and `image(2).png` couldn't be found.
- **Blender** isn't installed, so 3D assets are procedural.
