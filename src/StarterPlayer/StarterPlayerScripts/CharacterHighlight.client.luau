local Players = game:GetService("Players")
local localPlayer = Players.LocalPlayer

local function onCharacterAdded(character)
	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.8
	highlight.FillColor = Color3.fromRGB(0, 0, 0)
	highlight.OutlineColor = Color3.fromRGB(0, 0, 0)
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = character
	highlight.Parent = character
	highlight.Enabled = true
end

localPlayer.CharacterAdded:Connect(onCharacterAdded)

-- Handle the character already existing when the script runs (e.g. respawns)
if localPlayer.Character then
	onCharacterAdded(localPlayer.Character)
end
