--!strict
-- Central RemoteEvent registry for INFLUENCER BATTLE. The server creates the folder; clients wait for it.
-- Every client -> server event is validated + rate-limited on the server. Clients send intents only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

local FOLDER_NAME = "InfluencerBattleRemotes"

local EVENT_NAMES = {
	-- Client -> Server
	"TableAction", -- { Action = "QuickJoin1v1" | "QuickJoin4P" | "PlayAINow" | "LeaveTable" | "SelectSlot" | "SwapSlots"
	--   | "ReadyShowdown" | "PickStat" | "StreakChoice" | "JoinTable", ... }
	"UsePowerup", -- { Powerup = "Reroll" | "Swap" | "Steal", TargetSeatId?, StatKey?, SlotA?, SlotB? }
	"ClaimMilestone", -- { MilestoneCount = 10 | 25 | 50 | 75 }
	"BuyCosmetic", -- { CosmeticId = string }  buy with cash or equip if owned
	"ChatReaction", -- { Reaction = "W" | "L" | "HYPE" }
	"ProgressionAction", -- { Action = "ClaimDaily" | "ClaimPlaytime" | "ClaimQuest" | "ClaimWinRoad" | "TutorialStep"
	--   | "SaveSettings", ... }
	"CollectionAction", -- { Action = "OpenCrate" | "EquipMain", CharacterId? }
	"PromptPurchase", -- { Kind = "Pass" | "Product", Key = string }

	-- Server -> Client
	"DraftStateUpdate", -- sanitized table/draft state for seated players
	"PrivateStatReveal", -- legacy (unused by the new HUD)
	"ShowdownSequence", -- final match result (all modes)
	"ShowdownState", -- Stat Showdown round-by-round state
	"ProfileUpdated", -- full client profile snapshot
	"ClipItEffect", -- cosmetic CLIPPED! frame
	"OpenClientModal", -- { Modal = "Shop" | "Odds" | "Index" | "Daily" | "Leaderboards" | "Crates" | "Quests" }
	"ToastNotification", -- { Message = string, Color = Color3?, Sound = string? }
	"RewardPopup", -- { Title, Lines = { string }, Sound? } big celebratory popup
	"CrateResult", -- { CharacterId, Rarity, Stats, IsNew, DupCash }
	"LeaderboardUpdate", -- { Boards = { [name] = { { Name, Value } } } }
	"OpponentWanted", -- { TableId, DisplayName, UserId, Mode } broadcast "X needs an opponent"
}

function Remotes.Init(): Folder
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME) :: Folder?
	if folder then
		return folder
	end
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
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

function Remotes.GetEvent(name: string): RemoteEvent
	local folder = Remotes.Init()
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
