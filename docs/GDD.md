# BUILD A STREAMER — Locked GDD v2.0 & Squad Execution Spec

> [!IMPORTANT]
> **v2.0 Upgrade Summary:** Incorporates all stress-tested gameplay, UX, retention, and Roblox regulatory fixes—including **Top-2 Stat Tells**, **`2x TRENDING` Category-Point Scoring**, **Platform & Collab/Beef Synergies**, **`PolicyService` Paid-Random-Item Compliance**, **Earnable Steal + Victim Consolation Tokens**, **Contextual Mobile HUD**, and a clean **Day-1 MVP vs. Week-1 Live-Ops split**.

---

## 1. Match Flow & Timing Budget (~70 Seconds Total)

```mermaid
stateDiagram-v2
    [*] --> Seated: 1v1 (PvP or 3s AI Bot) / 4P FFA
    Seated --> AnnounceTrending: Reveal 2x TRENDING Category (2s)
    AnnounceTrending --> SpinRound: Round 1 of 6
    SpinRound --> PlaceOrPowerup: Simultaneous Roll + Top-2 Tells (15s Timer)
    PlaceOrPowerup --> SpinRound: Next Round (if < 6)
    PlaceOrPowerup --> LastChanceWindow: Round 6 Locked (6s Bonus Window)
    LastChanceWindow --> HybridClash: Optional Shuffle / +1 Spin
    HybridClash --> PayoutAndStreak: 6 x 1.5s Point Clashes + Synergy Pops (9s)
    PayoutAndStreak --> [*]: Cash + Trophies + Streak / Redemption Check
```

### Pacing & Onboarding Rules
- **1v1 Tables:** Solo players get an AI Bot opponent after **3 seconds** (or instantly via `PLAY AI NOW`) to target an `80%+` Match-1 completion/win rate.
- **4-Player FFA Tables:** Starts with 3–4 players (8s bot backfill). All seated players **spin simultaneously on one shared 15s timer**.
- **Round-1 Hook (`🔥 TRENDING CATEGORY`):** Before Spin 1, a neon banner highlights **1 random category worth `2x Points`** this match (e.g., `🔥 DRAMA IS TRENDING — 2x PTS!`), giving every draft an immediate strategic target.
- **6-Second "Last Chance" Window:** Fires after Round 6 locks, surfacing **`SHUFFLE`** and **`+1 EXTRA SPIN`** without cluttering Rounds 1–5.

---

## 2. Drafting Depth: Top-2 Tells, Synergies & Category-Point Clash

### A. Free "Top-2 Stat Tells" (Skill Without Mandatory Spending)
When a streamer card is rolled, **exact `0–100` numbers remain hidden**, but the player's board displays **soft white/cyan pulses on that streamer's Top 2 categories** (unranked—you don't know which of the two is `#1` vs `#2`, or whether they are `68` vs `97`, nor the values of the other 4 dim categories):
- **F2P Skill Loop:** Players make real tactical choices between the 2 glowing categories based on open slots, Platform sets, and the `2x TRENDING` category.
- **Paid Precision:** `SEE BEST` (`15 R$`) locks a gold `#1 BEST` crown onto the single highest stat; `REVEAL ALL` (`39 R$`) reveals exact `0–100` numbers across all 6 stats for the rest of the match.

### B. Platform Set Bonus & Collab / Beef Pairs
Every card carries 1 of 4 Platform badges (`Twich`, `Kickoff`, `BloxTube`, `Shorts`):
- **Platform Trio Bonus (`3+` of same platform):** Grants **`+5` Effective Stat** to all matching platform cards on your board during Showdown (`"TWICH TAKEOVER +5!"`).
- **Curated Collab & Beef Pairs (15 Iconic Pairs):**
  - **Collab Pair (`+8` Bonus):** Having *Kai Cenut* + *IShowBark* (or *Mr. Feast* + *MarkRobber*) on the same 6-card team fires a clip-ready **`🤝 COLLAB! +8`** popup when their categories resolve.
  - **Beef Pair (`+10` Head-to-Head Swing):** Keep edgy meme humor (*Drama / Cancelled* intact): if Player A's slot streamer has an active **Beef** with Player B's opposing streamer in that *same* category clash, a **`💥 BEEF!`** siren triggers and the higher-Drama card drains `+5` stat from the rival.

### C. The 6 Categories & Tag-In Cameo Gags

| Slot # | Stat Category | Icon | Streamer Archetype | 1.5s Winner Tag-In Gag (12 Shared R15 Anims Total) |
| :---: | :--- | :--- | :--- | :--- |
| **1** | **Popularity** | Crown | Mainstream icons (*Mr. Feast*, *IShowBark*) | Paparazzi flashbulbs + golden crowd-surf pose |
| **2** | **Wealth** | Cash Stack | Giveaway moguls & flexers (*Mr. Feast*, *Adin Loss*) | Fires cash cannon raining bills across table |
| **3** | **Comedy** | Mic | Loud reactors & roast gods (*QuesoOh*, *Kai Cenut*) | Giant megaphone shockwave + mic drop |
| **4** | **Influence** | Chat Bubble | Cult chat armies (*Kai Cenut*, *Jynxzy*) | Wall of flying `"W"` chat emotes swarms loser |
| **5** | **Drama** | Siren | Rage-quitters, beef & hot takes (*xQcow*, *Dr. Disconnected*) | Red `"CANCELLED"` lightning bolt strikes loser |
| **6** | **Grind** | Headset | 24/7 subathon grinders (*KreekKraft*, *Jynxzy*) | Chugs energy drink + glowing neon keyboard aura |

### D. Updated Showdown Scoring (Real Comebacks, Zero Predetermined Replay)
Instead of summing `AVG SCORE` upfront, each 1.5s tag-in clash awards **live Match Points**, while `AVG SCORE` (`sum(EffectiveStat_1..6) / 6`) acts strictly as the **tiebreaker**:
- **1v1 Scoring (`7 Total Points`):**
  - Normal Category Win = **`1 pt`** · `🔥 TRENDING` Category Win = **`2 pts`** (exact stat tie in a category = `0.5 pt` each; `1 pt` each if Trending).
  - Because `7` is odd, a player trailing `2–3` entering Slot 6 (`🔥 TRENDING`) literally **flips the match `4–3` on the final 1.5s animation**! If tied `3.5–3.5`, higher `AVG SCORE` wins.
- **4-Player FFA Scoring (`Rank Points`):**
  - Each normal category awards **`3 / 2 / 1 / 0` pts** (`1st / 2nd / 3rd / 4th` highest stat in that slot); `🔥 TRENDING` awards **`6 / 4 / 2 / 0` pts**.
  - **Payouts:** `1st` = `2x` Cash Pot + `+25 Trophies` + `+1 Streak`; `2nd` = `1x` Cash + `+10 Trophies` + **Streak Preserved**; `3rd/4th` = `0.25x` Cash + Streak Reset/Redemption check. Ties broken by `AVG SCORE`.

---

## 3. Fair Catch-Up, F2P `STEAL` Loop & Meta Progression

1. **Pity Rules (Fully Disclosed in Odds Panel):**
   - **Match-1 Onboarding Pity:** Brand-new players are guaranteed `1 Mythic` roll on Round 4 or 5 of their very first AI match.
   - **2-Loss Catch-Up Pity (`COMEBACK BOOST`):** Losing 2 matches in a row guarantees **`1 Epic+` streamer** on Round 3 of your next match (resets on win).
2. **De-Toxicified `STEAL` Economy (Viral Clips for F2P Too):**
   - **Earnable Free `STEAL`:** Hitting every `3-Win Streak` milestone (`3, 6, 9...`) grants **`+1 Free Steal Token`** (max `1` free token held at a time so players spend them actively; purchased/fallback Robux credits stack infinitely).
   - **Swap + Steal Shield + Victim Consolation:** Stealing swaps your matching category card (or current rolled card) with the target, wraps the victim's board in a golden **Steal Shield** (max 1 steal suffered per match), **AND** grants the victim **`+1 Free Reroll Token` for their next match** (`"ROBBED! +1 Free Reroll Next Match"` toast) so getting clipped drives *next-match retention* instead of rage-quits!
3. **Trophy Ladder & 75-Streamer Index Milestones (Day-1 Meta):**
   - **Trophy Ranks:** `Garage Streamer (0)` → `Affiliate (100, 1.1x Cash)` → `Partner (250 + Unlocks Pro Rooftop VIP Studio, 1.25x Cash)` → `Mainstage Icon (600, Neon Table Aura)` → `Hall of Clout (1,500, 1.5x Cash + Crown Tag)`. *(Note: `Wins >= 10` OR `250 Trophies` OR `99 R$` Pass unlocks the Rooftop elevator.)*
   - **Index Rewards (`75` Parody Streamers):**
     - `10 / 75`: `+1,000 Cash` + `+1 Free Reroll Token`
     - `25 / 75`: Exclusive **RGB Ring-Light Chair** + `+1 Free Steal Token`
     - `50 / 75`: Permanent **`+0.25x` Collector Luck Boost**
     - `75 / 75`: **Golden `"100% INDEXED"` Overhead Sign** + ** Diamond Mr. Feast Desk**

---

## 4. Roblox Compliance, Moderation Resilience & Safety Specs

> [!CAUTION]
> **Launch-Blocker Guardrails (Mandatory Before Publishing):**
> 1. **Paid Random Items (`PolicyService`):** `REROLL`, `+1 EXTRA SPIN`, and `2x Mythic Luck` are regulated under Roblox's Paid Random Items & Probability Modifier rules.
> 2. **Hot-Swappable Parody Registry:** Keeping direct parody names and `Drama / Cancelled` gags carries higher moderation/DMCA sensitivity—isolate all names/assets in one config file for 30-second hotfixes.

### A. `PolicyService` & Pre-Purchase Dynamic Odds Panel (`Lead Coder` + `UI`)
- On `PlayerAdded`, server queries `PolicyService:GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted` and caches `IsRandomRestricted` on the player session:
  - **Dynamic Odds `[?]` Button:** Placed right beside `LUCK: 1x [+]` on the drafting HUD and on the `2x Luck` lobby stand. Clicking opens a clean table showing **exact live percentages** for `Common / Rare / Epic / Legendary / Mythic / Secret`—dynamically updating for `1x Base`, `+0.25x Index Bonus`, `2x Luck Pass`, and active `Comeback Pity`!
  - **Restricted User Handling (`IsRandomRestricted == true`):** Automatically hides `2x Mythic Luck` (`149 R$`), paid `REROLL` (`29 R$`), and paid `+1 EXTRA SPIN` (`49 R$`) Robux prompts (earned **Free** Reroll/Steal tokens still work normally, and non-random tools like `SEE BEST`, `REVEAL ALL`, `SHUFFLE`, and deterministic `STEAL` remain 100% compliant and available!).

### B. Safe Lobby Pass Replacement (`Risk C` Fix)
- Replace global lobby ragdoll harassment with the **`Clip-It Paparazzi Bazooka` (`199 R$`)**:
  - Firing at any player in the main plaza blasts harmless confetti + frames their screen for 2s in a hilarious viral **`📸 CAUGHT IN 4K / CLIPPED!`** Twitch-clip overlay with camera-shutter SFX (zero physics griefing near tables!).
  - **Opt-In Boxing / Stream-Snipe Ring:** Place a small roped ring in the corner of the plaza where stepping inside enables knockback gloves/ban-hammers exclusively against other consenting fighters inside the ring.

### C. Hot-Swap Parody Isolation (`Risk B` Mitigation)
- Store all 75 `DisplayName`, `PortraitAssetId`, `Platform`, and `Rig Outfit IDs` inside a single `StreamerPublicConfig.luau` dictionary keyed by neutral internal IDs (`STR_001` .. `STR_075`). Never hardcode parody names in UI or server logic—if a creator or moderator ever flags a specific character, you swap one table row without wiping player `DiscoveredStreamers` save data!

---

## 5. Mobile-Clean Contextual HUD & Softer Monetization

### Contextual Bottom Action Bar (Max 3 Buttons Visible on Mobile)
Instead of cramming 6 paid buttons across a phone screen:
- **Header Pill:** `LUCK: 1x [+] [?]` (shows active multiplier + opens Mandatory Odds Modal).
- **Rounds 1–6 (Active Spin):**
  1. **`HINTS ▾`** (expands tiny popover: `See Best — 15 R$` | `Reveal All — 39 R$`)
  2. **`REROLL`** (`FREE (1)` if token owned, else `29 R$` — large center green button)
  3. **`STEAL`** (`FREE (1)` or `49 R$` — **only appears/lights up** when at least 1 opponent has an unshielded locked card!)
- **6-Second "Last Chance" Window (After Round 6):**
  1. **`SHUFFLE`** (`29 R$` — rearrange your 6 locked slots freely)
  2. **`+1 EXTRA SPIN`** (`49 R$` — roll 1 bonus card to overwrite your weakest slot)
  3. **`READY ▶`** (Free — skip immediately into Showdown)

### Softer Loss-Screen Streak Recovery (`Streak ≥ 5`)
When a streak of `5+` breaks, show a split 8-second choice:
- **Free Skill Path (1x per streak run):** **`⚔️ WIN REDEMPTION BOT MATCH (FREE)`** — immediately seats you against a scaled Boss Bot; win to keep your streak alive (`RedemptionUsed = true` until next milestone).
- **Instant Paid Path (Lowered Cap):** **`⚡ INSTANT RESTORE`** — `29 R$` (5–9 streak) · `59 R$` (10–24 streak) · `99 R$` (25+ streak, down from `149 R$`).

### Weighted Roll Odds Table (Exact Values Shown in `[?]` Modal)

| Rarity Tier | Card Aura | Base (`1x`) | Collector (`1.25x`) | `2x Luck` Pass (`149 R$`) | `2x Pass + Collector` (`2.25x`) |
| :--- | :--- | ---: | ---: | ---: | ---: |
| **Common** | Silver | `48.0%` | `43.5%` | `33.0%` | `29.5%` |
| **Rare** | Cyan Glow | `28.0%` | `28.5%` | `28.0%` | `27.5%` |
| **Epic** | Purple Neon | `15.0%` | `17.0%` | `21.0%` | `22.5%` |
| **Legendary** | Gold Fire | `6.5%` | `7.8%` | `12.5%` | `14.0%` |
| **Mythic** | Magenta Bolt | `2.2%` | `2.8%` | `4.8%` | `5.6%` |
| **Secret** | Rainbow Glitch | `0.3%` | `0.4%` | `0.7%` | `0.9%` |

---

## 6. Day-1 Sprint Split vs. Week-1 Live-Ops Roadmap

### Day-1 Launch Scope (3-Person Squad)
- **Lead Coder (Claude + Studio MCP):**
  - `PolicyService` wrapper (`ArePaidRandomItemsRestricted`) + `AnalyticsService` onboarding funnel (`Join → Seated → FirstMatchComplete → FirstMatchWin → Match10 → D1Return`) to validate hypotheses empirically.
  - `TableService` (`1v1` 3s AI backfill + `4P FFA` simultaneous 15s clock + AFK auto-slot + mid-match bot takeover).
  - `DraftService` (`2x Trending` roll, weighted RNG + Match-1 & 2-Loss pity, server-computed Top-2 Tell indices, `Swap + Steal Shield + Victim Free Reroll`, credit-banked `ProcessReceipt`).
  - `ShowdownService` (Category-Point `1 / 2 pt` & `3-2-1-0` FFA calculator, Platform `+5` & Collab/Beef triggers, `AVG SCORE` tiebreaker).
  - `ProfileStore` (Cash, Trophies, Streaks, `RedemptionUsed`, `Index = {STR_001...}`, Milestone claims, Cosmetics, Token bank).
- **Builder / Character Stylist:**
  - Creator Plaza (`6x 1v1` + `3x 4P` tables), `10-Win / 250-Trophy` Pro Rooftop Studio, optional corner **Stream-Snipe Boxing Ring**, `75` catalog-dressed R15 rigs (`STR_001`..`STR_075`), `12` shared 1.5s Showdown animations, and the `Clip-It Bazooka` prop.
- **UI / Card Art / TikTok (`@teemobox2`):**
  - Contextual 3-button mobile HUD, **Dynamic Odds `[?]` Modal**, Top-2 glowing slot borders, `🔥 TRENDING 2x` & `🤝 COLLAB! / 💥 BEEF!` Showdown banners, Index milestone tracker (`10/25/50/75`), `75` portrait cards, and daily `@teemobox2` Shorts.

### Week-1 Update Backlog (Deferred to Keep Launch Fast)
1. **Spectator "Live Chat" Hype Meter:** Bystanders near active tables tap floating `"W"`, `"L"`, and `"CLIP IT"` reactions that stream above the table and add a `+15% Hype Cash` pot bonus.
2. **Daily Quests & Weekly Featured Streamer:** 3 daily Cash/Token missions (*"Win 2 matches with 3+ Kickoff cards"*) + rotating `1.5x Stat` Spotlight Streamer of the Week.
