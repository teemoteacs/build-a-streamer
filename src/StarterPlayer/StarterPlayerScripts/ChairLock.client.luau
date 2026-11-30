--!strict
-- Blocks jumping out of the chair while a match is running. The server sets the player's "InMatch" attribute
-- (DraftAndTableService) and re-seats anyone who gets out anyway; in the lobby or queue jumping works as normal.
local Players = game:GetService("Players")

local player = Players.LocalPlayer

local function apply(hum: Humanoid)
	local locked = player:GetAttribute("InMatch") == true
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, not locked)
end

local function onCharacter(char: Model)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum or not hum:IsA("Humanoid") then
		return
	end
	apply(hum)
	hum:GetPropertyChangedSignal("Jump"):Connect(function()
		if hum.Jump and hum.Sit and player:GetAttribute("InMatch") == true then
			hum.Jump = false
		end
	end)
end

player:GetAttributeChangedSignal("InMatch"):Connect(function()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		apply(hum)
	end
end)
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end
