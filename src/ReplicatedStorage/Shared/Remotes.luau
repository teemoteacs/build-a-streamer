--!strict
-- Centralized RemoteEvent / RemoteFunction registry for BUILD A STREAMER

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

local FOLDER_NAME = "BuildAStreamerRemotes"

local EVENT_NAMES = {
	"TableAction",       -- Client -> Server: { Action = "PlayAINow" | "SelectSlot" | "SwapSlots" | "ReadyShowdown" | "LeaveTable" | "StreakChoice" }
	"UsePowerup",        -- Client -> Server: { Powerup = "SeeBest" | "Reroll" | "Shuffle" | "RevealAll" | "Steal" | "ExtraSpin", TargetUserId?, StatKey? }
	"DraftStateUpdate",  -- Server -> Client: sanitized match state (NEVER includes unrevealed opponent or secret stats)
	"PrivateStatReveal", -- Server -> Single Client: { Type = "SeeBest" | "RevealAll", Payload = ... }
	"ShowdownSequence",  -- Server -> Seated Clients: full 6-category step breakdown + synergy banners + final winner
	"ProfileUpdated",    -- Server -> Client: synced Cash, Trophies, Streaks, Tokens, Restrictions, Discovered count
	"ClaimMilestone",    -- Client -> Server: { MilestoneCount = 10 | 25 | 50 | 75 }
	"BuyCosmetic",       -- Client -> Server: { CosmeticId = string }
	"ClipItEffect",      -- Server -> Target Client: triggers 2s "CAUGHT IN 4K / CLIPPED!" camera frame
	"OpenClientModal",   -- Server -> Client: { Modal = "Shop" | "Odds" | "Index" } from physical 3D stands
	"ChatReaction",      -- Client -> Server: { Reaction = "W" | "L" | "HYPE" } pops 3D stream chat bubble overhead
	"ToastNotification", -- Server -> Client: { Message = string, Color = Color3? }
}

function Remotes.Init(): Folder
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME) :: Folder?
	if not folder then
		if RunService:IsServer() then
			local created = Instance.new("Folder")
			created.Name = FOLDER_NAME
			for _, eventName in ipairs(EVENT_NAMES) do
				local ev = Instance.new("RemoteEvent")
				ev.Name = eventName
				ev.Parent = created
			end
			created.Parent = ReplicatedStorage
			return created
		else
			return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
		end
	end
	return folder
end

function Remotes.GetEvent(name: string): RemoteEvent
	local folder = Remotes.Init()
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
