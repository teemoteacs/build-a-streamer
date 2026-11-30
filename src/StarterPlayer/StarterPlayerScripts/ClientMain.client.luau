--!strict
-- INFLUENCER BATTLE client bootstrap. Builds the UI modules and routes server events to them.
-- The client only displays state and sends intents; every reward, roll and result is decided on the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local UI = script.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local UIKit = require(UI:WaitForChild("UIKit"))
local Ambient = require(UI:WaitForChild("Ambient"))
local LobbyHud = require(UI:WaitForChild("LobbyHud"))
local MatchScreen = require(UI:WaitForChild("MatchScreen"))
local MetaScreens = require(UI:WaitForChild("MetaScreens"))
local Popups = require(UI:WaitForChild("Popups"))
local Tutorial = require(UI:WaitForChild("Tutorial"))

local profile: any = {}

local popups = Popups.new(playerGui)
local tutorial = Tutorial.new(playerGui)

local function tableAction(action: string)
	Remotes.GetEvent("TableAction"):FireServer({ Action = action })
	UIKit.Play("Click")
end

local meta: MetaScreens.Screens
local hud: LobbyHud.Hud

local function applySettings(s: any)
	UIKit.SetVolume("Music", s.Music or 0.5)
	UIKit.SetVolume("SFX", s.SFX or 0.8)
	Theme.Settings.ReduceMotion = s.ReduceMotion == true
	local newScale = s.TextScale or 1
	if newScale ~= Theme.Settings.TextScale then
		Theme.Settings.TextScale = newScale
		for _, g in ipairs(playerGui:GetChildren()) do
			if g:IsA("ScreenGui") and string.sub(g.Name, 1, 3) == "IB_" then
				UIKit.ApplyTextScale(g)
			end
		end
	end
end

meta = MetaScreens.new(playerGui, {
	Toast = function(message: string)
		popups:Toast(message)
	end,
	OnSettingsChanged = applySettings,
	OnReplayTutorial = function()
		tutorial:Start(1)
	end,
})

hud = LobbyHud.new(playerGui, {
	OnOpen = function(name: string)
		meta:Open(name) -- the menu plays its page flip; no extra click here
	end,
	OnPlay1v1 = function()
		tableAction("QuickJoin1v1")
	end,
	OnPlay4P = function()
		tableAction("QuickJoin4P")
	end,
	OnPractice = function()
		tableAction("Practice")
	end,
})
tutorial:SetArrowTarget("Daily", hud.FreeTile)
tutorial:SetArrowTarget("Play", hud.PlayButton)

local match = MatchScreen.new(playerGui, {
	OnShow = function()
		hud:SetVisible(false)
		meta:Close()
		popups:SetInvitesAllowed(false)
	end,
	OnExit = function()
		hud:SetVisible(true)
		popups:SetInvitesAllowed(true)
		if tutorial:IsRunning() then
			tutorial:Signal("Showdown")
		end
	end,
	GetProfile = function()
		return profile
	end,
})

UIKit.AutoFeedback(hud.Gui)
UIKit.AutoFeedback(meta.Gui)
UIKit.AutoFeedback(match.Gui)
Ambient.Start()

---------------------------------------------------------------------------------------------------- events
local tutorialChecked = false
Remotes.GetEvent("ProfileUpdated").OnClientEvent:Connect(function(p)
	profile = p
	hud:UpdateProfile(p)
	meta:Refresh(p)
	if p.Settings then
		applySettings(p.Settings)
	end
	if not tutorialChecked then
		tutorialChecked = true
		if p.Tutorial and not p.Tutorial.Done then
			task.delay(1.5, function()
				tutorial:Start(p.Tutorial.Step or 1)
			end)
		end
	end
end)

local sawSelected = false
Remotes.GetEvent("DraftStateUpdate").OnClientEvent:Connect(function(state)
	match:OnDraftState(state)
	if state.Phase == "Queueing" or state.Phase == "Trending" then
		tutorial:Signal("Play")
		sawSelected = false
	elseif state.Phase == "Drafting" then
		tutorial:Signal("Roll")
		if state.SelectedSlot and not sawSelected then
			sawSelected = true
			tutorial:Signal("Slot")
		end
	end
end)

Remotes.GetEvent("ShowdownState").OnClientEvent:Connect(function(s)
	match:OnShowdownState(s)
end)

Remotes.GetEvent("ShowdownSequence").OnClientEvent:Connect(function(result)
	match:OnShowdownSequence(result)
end)

Remotes.GetEvent("RewardPopup").OnClientEvent:Connect(function(payload)
	if payload.Kind == "MatchRewards" then
		match:OnMatchRewards(payload)
		return
	end
	popups:Reward(payload.Title or "REWARD!", payload.Lines or {}, payload.Sound)
	if type(payload.Title) == "string" and string.sub(payload.Title, 1, 4) == "DAY " then
		tutorial:Signal("Daily")
	end
end)

Remotes.GetEvent("ToastNotification").OnClientEvent:Connect(function(payload)
	popups:Toast(tostring(payload.Message or ""), payload.Sound)
end)

Remotes.GetEvent("CrateResult").OnClientEvent:Connect(function(result)
	meta:OnCrateResult(result)
end)

Remotes.GetEvent("LeaderboardUpdate").OnClientEvent:Connect(function(boards)
	meta:SetLeaderboards(boards)
end)

Remotes.GetEvent("OpponentWanted").OnClientEvent:Connect(function(payload)
	if not match:IsActive() then
		popups:Invite(payload)
	end
end)

Remotes.GetEvent("OpenClientModal").OnClientEvent:Connect(function(payload)
	if not match:IsActive() and type(payload.Modal) == "string" then
		meta:Open(payload.Modal)
	end
end)

Remotes.GetEvent("ClipItEffect").OnClientEvent:Connect(function(payload)
	popups:Clipped(tostring(payload.ClippedBy or "a friend"))
end)
