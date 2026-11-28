# Activating All 75 Real Streamer Photos in Roblox Studio (15-Second Bulk Import)

All **75 real streamer portraits** are already downloaded and named **`STR_001.jpg` .. `STR_075.jpg`** inside:
`C:\Users\TJ\.gemini\antigravity\scratch\build-a-streamer\assets\streamer_photos`

Because Roblox's security sandbox requires external `.jpg/.png` photos to be imported into your game's **Asset Manager** before `ImageLabel` can render them:
- **Before Import (Immediate Zero-Upload Mode):** Every card and slot automatically displays each streamer's **high-resolution Roblox Creator Bust** (`rbxthumb://`) so there are zero blank squares when testing locally.
- **After 15-Second Bulk Import:** Every card, mini-slot, and Index portrait **automatically switches to the real streamer photograph (`rbxgameasset://Images/STR_001` .. `STR_075`) with ZERO script edits!**

### 3 Steps in Roblox Studio:
1. Open `BuildAStreamer.rbxlx` and save it once to Roblox (**File → Save to Roblox As...**) so Studio unlocks the **Asset Manager**.
2. Open **View → Asset Manager**, click the **Bulk Import** button at the top, and select all 75 files (`Ctrl + A`) inside:
   ```text
   C:\Users\TJ\.gemini\antigravity\scratch\build-a-streamer\assets\streamer_photos
   ```
3. Press **Play (`F5`)** — because the files are already named `STR_001` through `STR_075`, Roblox registers them at `rbxgameasset://Images/STR_001`..`STR_075`, which `DraftHudController.client.luau` and `StreamerPublicConfig.luau` load automatically on top of every card!
