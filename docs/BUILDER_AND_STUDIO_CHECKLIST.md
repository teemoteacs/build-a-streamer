# Builder & Roblox Studio Integration Checklist (`BUILD A STREAMER` v2.0)

## 1. Syncing Into Roblox Studio (Lead Coder)
1. Enable **API Services** in Studio (`Game Settings → Security → Enable Studio Access to API Services`) so `PolicyService` and `DataStoreService` work during local playtests.
2. Sync this folder with **Rojo** (`rojo serve default.project.json`) or drag the 4 folders into `ReplicatedStorage.Shared`, `ServerStorage.Private`, `ServerScriptService`, and `StarterPlayerScripts`.
3. **Instant Zero-Map Playtest:** Press **Play** right away! Even on an empty Baseplate, the top HUD gives you **`⚔️ PLAY 1v1`**, **`👑 PLAY 4P FFA`**, and **`🍀 LUCK 1x [?]`** buttons so you can test the entire 6-spin draft, Top-2 Tells, Steal/Shuffle, and Showdown immediately.
4. Before publishing:
   - Replace placeholder `0` IDs in `src/ReplicatedStorage/Shared/GameConfig.luau` (`GAMEPASSES` and `DEV_PRODUCTS`) with your real Roblox Creator Dashboard IDs.
   - Declare **Paid Random Items = Yes** in the Roblox Experience Questionnaire (`Reroll`, `+1 Extra Spin`, and `2x Luck` already enforce `ArePaidRandomItemsRestricted` and display exact odds in `[?]`).

---

## 2. Workspace Naming Convention (Builder / Character Stylist)

### A. Physical Tables (`Workspace.MatchTables`)
Create a `Folder` in `Workspace` named **`MatchTables`**:
- Add `6` 1v1 table `Model`s (`Table_1v1_1` .. `Table_1v1_6`) with Attribute `MaxSeats = 2` (number) and two `Seat` parts inside.
- Add `3` 4-player FFA table `Model`s (`Table_4P_1` .. `Table_4P_3`) with Attribute `MaxSeats = 4` (number) and four `Seat` parts inside.
- `Main.server.luau` automatically detects every `Seat` inside `Workspace.MatchTables` and seats players on touch!

### B. 3D Tag-In Cameo Stage (`Workspace.StageRigAnchors`)
Create a `Folder` in `Workspace` named **`StageRigAnchors`** containing two invisible `Anchored`, `CanCollide = false` `Part`s facing each other above the showcase stage:
- `WinnerAnchor`
- `LoserAnchor`

### C. 75 Parody Streamer Rigs (`ReplicatedStorage.StreamerRigs`)
Place standard R15 `Model` rigs named **`STR_001`** through **`STR_075`** inside `ReplicatedStorage.StreamerRigs`:
- Every rig uses standard R15 joints (`Humanoid` + `Animator` + `HumanoidRootPart` anchored during cameos).
- Dress all 75 rigs fast using Roblox catalog `Shirt`, `Pants`, `Accessory`, and `Head` presets—no custom Blender rigging needed!

### D. 12 Shared Gag Animations (`GameConfig.SHARED_GAGS`)
Upload **only 12 short (`1.5s`) R15 animations** and paste their `rbxassetid://...` strings into `GameConfig.SHARED_GAGS`:
1. `Popularity_Win` / `Popularity_Lose` *(Paparazzi flash crowd-surf vs. blinded stumble)*
2. `Wealth_Win` / `Wealth_Lose` *(Cash-cannon rain vs. empty pockets)*
3. `Comedy_Win` / `Comedy_Lose` *(Giant megaphone mic-drop vs. ears blown back)*
4. `Influence_Win` / `Influence_Lose` *(Pointing `"W"` chat swarm vs. buried in `"L"`s)*
5. `Drama_Win` / `Drama_Lose` *(Red `"CANCELLED"` lightning calldown vs. zapped slump)*
6. `Grind_Win` / `Grind_Lose` *(Energy-drink chug + neon keyboard vs. asleep on desk)*

### E. Pro Rooftop Gate & Safe Boxing Ring
- **`Workspace.ProRooftopGate`:** Part blocking the stairs/elevator to the 10-Win / 250-Trophy VIP Rooftop Studio (`Wins >= 10`, `Trophies >= 250`, or `99 R$` VIP Pass).
- **`Workspace.StreamSnipeRing` (Optional):** Roped corner boxing ring for opt-in knockback minigames—keeping the main Creator Plaza 100% grief-free while `Clip-It Bazooka` (`199 R$`) fires harmless `"📸 CAUGHT IN 4K"` overlays!
