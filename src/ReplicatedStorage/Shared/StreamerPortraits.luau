--!strict
-- StreamerPortraits: 2D real streamer portrait images for cards, slots, Stat Showdown, Arena Auto-Battle, and Index.
--
-- In Roblox Studio, `rbxasset://streamer_photos/STR_XXX.jpg` loads directly from Studio's `content/streamer_photos/`
-- folder (copied from repo `assets/streamer_photos/`).
-- For published live servers, add uploaded `rbxassetid://...` image IDs to `CLOUD_OVERRIDES` below.

local CLOUD_OVERRIDES: { [string]: string } = {
	-- Optional cloud overrides for live published servers, e.g.:
	-- STR_001 = "rbxassetid://1234567890",
}

local StreamerPortraits: { [string]: string } = {}

for i = 1, 75 do
	local id = string.format("STR_%03d", i)
	StreamerPortraits[id] = CLOUD_OVERRIDES[id] or ("rbxasset://streamer_photos/" .. id .. ".jpg")
end

return StreamerPortraits
