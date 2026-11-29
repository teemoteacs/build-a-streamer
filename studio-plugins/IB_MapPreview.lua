-- Influencer Battle: Map Preview (Studio plugin, Edit mode only)
-- Adds a toolbar with two buttons:
--   Build Preview  -> builds the map into Workspace.InfluencerCity_Preview using the game's own WorldBuilderService
--   Clear Preview  -> removes it
-- The game deletes InfluencerCity_Preview itself when it starts, so a forgotten preview never doubles the map.
-- Install: copy this file to %LOCALAPPDATA%\Roblox\Plugins and restart Studio (or Plugins > Manage Plugins > reload).

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local toolbar = plugin:CreateToolbar("Influencer Battle")
local buildBtn = toolbar:CreateButton("Build Preview", "Build the map in Edit mode (preview only)", "")
local clearBtn = toolbar:CreateButton("Clear Preview", "Remove the Edit-mode map preview", "")
buildBtn.ClickableWhenViewportHidden = true
clearBtn.ClickableWhenViewportHidden = true

local function withServices(fn)
	local services = ServerScriptService:FindFirstChild("Services")
	if not services or not services:FindFirstChild("WorldBuilderService") then
		warn("[IB Map Preview] ServerScriptService.Services.WorldBuilderService not found")
		return
	end
	-- Require a fresh clone so script edits are always picked up (require caches by instance).
	local clone = services:Clone()
	local ok, err = pcall(function()
		fn(require(clone.WorldBuilderService))
	end)
	clone:Destroy()
	if not ok then
		warn("[IB Map Preview] " .. tostring(err))
	end
end

buildBtn.Click:Connect(function()
	buildBtn:SetActive(false)
	if RunService:IsRunning() then
		warn("[IB Map Preview] Stop the playtest first; the preview is for Edit mode.")
		return
	end
	local recording = ChangeHistoryService:TryBeginRecording("IB Build Map Preview")
	withServices(function(WB)
		WB.BuildPreview()
	end)
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	print("[IB Map Preview] Built Workspace.InfluencerCity_Preview (removed automatically when the game runs)")
end)

clearBtn.Click:Connect(function()
	clearBtn:SetActive(false)
	if RunService:IsRunning() then
		return
	end
	local recording = ChangeHistoryService:TryBeginRecording("IB Clear Map Preview")
	local old = workspace:FindFirstChild("InfluencerCity_Preview")
	if old then
		old:Destroy()
	end
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
end)
