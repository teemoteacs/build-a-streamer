# BUILD A STREAMER 🎬🔥

Social tabletop RNG + streamer-lore card drafting battler for **Roblox** (`1v1` & `4-Player FFA`), built with **strict Luau** and **Rojo**.

---

## Core Loop (~70s Matches)
1. **Sit & Spin:** Join a `1v1` table (3s AI bot backfill) or `4-Player FFA` table (shared 15s simultaneous clock).
2. **`🔥 2x TRENDING` & Top-2 Stat Tells:** Every match announces one `2x Points` category at Round 1. Cards hide exact `0–100` stats until Showdown, while softly glowing on each streamer's **Top 2 categories** so F2P placement rewards real decision-making.
3. **Synergies & `STEAL`:** Trigger `+5` Platform Trio bonuses (`Twich`, `Kickoff`, `BloxTube`, `Shorts`), `15` iconic **Collab (`+8`)** and **Beef (`+5` Drama drain)** pairs, or swap an opponent's card via **`STEAL`** (grants the victim a **Steal Shield** + `+1 Free Reroll` next match).
4. **9s Hybrid Category Clash:** All 6 categories (`Popularity`, `Wealth`, `Comedy`, `Influence`, `Drama`, `Grind`) clash sequentially with `1.5s` 3D tag-in gag cameos, awarding live category points (`AVG SCORE` tiebreaker).

---

## Repository Structure

```text
build-a-streamer/
├── default.project.json          # Rojo DataModel mapping
├── aftman.toml / selene.toml     # Toolchain & Luau linter config
├── stylua.toml                   # Code formatter config
├── src/
│   ├── ReplicatedStorage/Shared/
│   │   ├── GameConfig.luau           # Constants, economy, milestones, Product/Pass IDs
│   │   ├── OddsCalculator.luau       # Deterministic 100.0% odds math (Server + [?] Modal)
│   │   ├── StreamerPublicConfig.luau # Client-safe 75 parody roster + 15 Collab/Beef pairs
│   │   └── Remotes.luau              # RemoteEvent bootstrapper
│   ├── ServerStorage/Private/
│   │   └── StreamerSecretStats.luau  # Server-only 75x6 hidden stat matrix & Top-2 Tell helper
│   ├── ServerScriptService/
│   │   ├── Main.server.luau          # Server bootstrapper, table seat bindings & Clip-It Bazooka
│   │   └── Services/
│   │       ├── ComplianceAndAnalytics.luau # PolicyService (ArePaidRandomItemsRestricted) + Funnel
│   │       ├── DataService.luau            # Session-locked UpdateAsync persistence + BindToClose
│   │       ├── DraftAndTableService.luau   # 1v1 & 4P state machine, AI bots, Pity & Steal mutex
│   │       ├── MonetizationService.luau    # Idempotent ProcessReceipt + atomic Credit-Bank
│   │       ├── RateLimiter.luau            # Per-player RemoteEvent flood protection (SE-5)
│   │       └── ShowdownService.luau        # v2 Category-Point + Synergy + Tiebreaker engine
│   └── StarterPlayer/StarterPlayerScripts/
│       └── DraftHudController.client.luau  # Self-building mobile contextual 3-button HUD
└── docs/
    ├── GDD.md                        # Locked Master Game Design Document (v2.0)
    ├── BUILDER_AND_STUDIO_CHECKLIST.md # Workspace & R15 rig/animation integration spec
    ├── ROSTER_AND_SYNERGIES_75.md    # Full 75-streamer stat & synergy reference table
    ├── roster_75.csv                 # Spreadsheet export for card art & balance tuning
    └── hud_prototype.html            # Standalone playable HTML/JS HUD prototype
```

---

## Quick Start (3-Person Squad)

### 1. Lead Coder (Rojo / Studio MCP)
```bash
aftman install
rojo serve default.project.json
```
1. Connect the **Rojo** plugin inside Roblox Studio and enable **Studio Access to API Services** (`Game Settings → Security`).
2. Press **Play**—even on an empty Baseplate, the top bar (`⚔️ PLAY 1v1`, `👑 PLAY 4P FFA`, `🍀 LUCK 1x [?]`) lets you play full matches immediately.
3. Before release, paste your real Creator Dashboard IDs into `GameConfig.GAMEPASSES` and `GameConfig.DEV_PRODUCTS`.

### 2. Builder / Character Stylist
Follow [`docs/BUILDER_AND_STUDIO_CHECKLIST.md`](./docs/BUILDER_AND_STUDIO_CHECKLIST.md) to drop tables into `Workspace.MatchTables`, stage anchors into `Workspace.StageRigAnchors`, and the `75` catalog-dressed R15 rigs (`STR_001`..`STR_075`) into `ReplicatedStorage.StreamerRigs`.

### 3. UI / Card Art / TikTok (`@teemobox2`)
- Open [`docs/hud_prototype.html`](./docs/hud_prototype.html) in any browser to test the mobile contextual bar, Top-2 glowing tells, and `[?]` Odds compliance flow.
- Use [`docs/ROSTER_AND_SYNERGIES_75.md`](./docs/ROSTER_AND_SYNERGIES_75.md) or [`docs/roster_75.csv`](./docs/roster_75.csv) when batch-rendering the 75 streamer portraits and scripting TikTok teasers.
