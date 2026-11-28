# INFLUENCER BATTLE: TODO

Legend: ✅ done · 🟡 done, but untested in a live published game · ⬜ open

## Phase 1: Foundation
- ✅ Inspect project, tools, blueprint (`Desktop/blueprint.txt`) and references → `PROJECT_PLAN.md`
- ✅ Rebrand to INFLUENCER BATTLE (config title, HUD, lobby signs, overhead tags)
- ✅ Roster likeness pass: 75 clearly parodic names, taglines cleaned of real controversies, real creator account IDs removed, real photos removed from the repo (`assets/streamer_photos`, `roblox_uids.json`, the photo import doc)
- ✅ Data v3: versioned schema + migration from v2, sanitize on load, 60 s autosave of dirty profiles, never default-overwrite on a failed load, one-time import of a Build a Streamer save
- ✅ Procedural Influencer City rooftop lobby (walkway, tables with neon outlines, leaderboard towers, shop/daily/quest/index stands, Pro Rooftop deck, skyline + billboards, spawn ring)

## Phase 2: Character system
- ✅ Public base stats + server roll variance (±6, clamped 1..100)
- ✅ Draft reveals all six stats. Empty slots preview the value they'd keep, and the best slot glows
- ✅ Roll sequence: silhouette → reel → rarity-specific reveal (flash / burst / shake / sound per tier) → stat count-up
- ✅ Collection: roll count + best roll per stat, equip Main (cosmetic)
- ✅ Fan Mail crates (earned only, same published odds, duplicate cash)
- ✅ Original card art (CharacterArt) + original 3D rigs sharing one look table (CharacterLook)

## Phase 3: Battle
- ✅ Stat Showdown rules (`ShowdownRules`, unit-tested): loser picks next, trending ×2, first to 3, tiebreaks
- ✅ Interactive picker UI with timer, bots pick with skill levels, timeout auto-pick
- ✅ 1v1 + 4-player FFA (Pro Rooftop) + Arena mode tables (unlock at 5 wins)
- ✅ Physical chairs: joining seats your avatar; jumping out of the chair leaves the queue
- ✅ Table billboards (mode · seats · OPEN / STARTING / PLAYING)
- ✅ "X needs an opponent… JOIN / DISMISS" invites
- ✅ Leave table (queue = leave, mid-match = forfeit, a bot finishes)
- ✅ Powerups earned only: 1 free Reroll + 1 free Swap per match, Steal tokens from streaks / Win Road
- ⬜ Private friend tables (reserve a table for a friend via invite code)

## Phase 4: Progression
- ✅ XP + levels (cash per level)
- ✅ Daily rewards, server UTC day, streak resets on a missed day
- ✅ Daily quests (3 per day, deterministic per player) + long-term quests, saved, claimable
- ✅ Win Road (trophy milestones) with claim states
- ✅ Playtime gifts (server-timed per session)
- ✅ Leaderboards (OrderedDataStore, server-local fallback in Studio) → towers + modal
- ✅ Pro Rooftop unlock (10 wins / 250 trophies / Win Road / optional pass)
- 🟡 Friends boost: displayed on the HUD, not yet applied to payouts

## Phase 5: Polish
- ✅ Studs-style UI restyle (from the "Studs UI Pack" video): per-screen coloured header bars with diagonal shine and icon, neutral slate panels/rows, near-black outlines, smooth glossy buttons/tiles (no stripe texture). Original code-built art, no pack assets used
- ⬜ Studs-style SOUNDS: couldn't hear the reference video (no audio access). Next: generate bubbly pop/click/whoosh/reward SFX with ElevenLabs, then upload them
- ✅ Shop chairs restyle the table chair you sit in (gold, RGB, neon, ...)
- ✅ Fixed: end-of-match bounce-back sit auto-queued a new match; arena trending label; long card names now shrink to fit
- ✅ Tutorial (7 steps, arrows, action-driven, saved, replayable)
- ✅ Settings: separate Music / SFX volume (SoundGroups), reduce motion, text size, saved
- ✅ Reward popups, toasts, results screen with Win Road progress
- ⬜ Upload the original SFX in `assets/audio/sfx` and paste the ids into `GameConfig.AUDIO` (built-in fallbacks play until then)
- ⬜ Generate the rest of the SFX library (ElevenLabs): roll start, reel tick, legendary reveal, countdown, stat win/lose, victory/defeat, cash, trophy, level up, quest
- ⬜ Lobby music track (licensed / Roblox-provided audio). `GameConfig.AUDIO.Music.Id` is empty
- ⬜ Illustrated stat icon set (currently glyph badges in stat colours)
- ⬜ Blender props (trophies, crates, stat orbs) to replace primitives. Blender isn't installed on this machine
- ⬜ Victory/defeat character poses on 3D rigs during the showdown

## Phase 6: Testing
- ✅ selene: 0 errors / 0 warnings
- ✅ Unit tests: ShowdownRules, odds, BattleEngine, BattleService (see README for how to run)
- ⬜ Studio play-tests: desktop, phone emulation, 2-player local server
- ⬜ DataStore failure + session-lock test on a published place
- ⬜ Real Robux IDs for the pass / bundle (`GameConfig.GAMEPASSES`, `DEV_PRODUCTS`)

## Docs
- ⬜ Regenerate `docs/roster_75.csv` + `docs/ROSTER_AND_SYNERGIES_75.md` with the new parody names
