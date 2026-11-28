--!strict
-- Hardened MarketplaceService router:
-- 1. PolicyService ArePaidRandomItemsRestricted server-side enforcement (Risk A)
-- 2. SE-3 Idempotent PurchaseId tracking + synchronous DataStore flush BEFORE returning PurchaseGranted
-- 3. Atomic Credit-Bank receipt fallback (buyers NEVER lose Robux if a match ends or a Steal target shields mid-purchase)

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ComplianceAndAnalytics = require(script.Parent.ComplianceAndAnalytics)
local DataService = require(script.Parent.DataService)

local MonetizationService = {}

local MAX_RECEIPT_HISTORY = 100
local liveMatchActionHandler: ((player: Player, productKey: string) -> boolean)? = nil

function MonetizationService.RegisterMatchHandler(fn: (player: Player, productKey: string) -> boolean)
	liveMatchActionHandler = fn
end

function MonetizationService.PromptPowerupPurchase(player: Player, productKey: string)
	local prod = (GameConfig.DEV_PRODUCTS :: any)[productKey]
	if not prod then
		return
	end

	if prod.IsRandom and ComplianceAndAnalytics.ArePaidRandomItemsRestricted(player) then
		Remotes.GetEvent("ToastNotification"):FireClient(player, {
			Message = "Paid random spins are restricted in your region.",
		})
		return
	end

	if prod.Id == 0 then
		-- Placeholder ID. Free test grant ONLY inside Studio; a live server must never hand out paid items.
		if RunService:IsStudio() then
			print("[Monetization] Studio test grant (placeholder ID 0):", productKey, "->", player.Name)
			MonetizationService.GrantProductEffectOrCredit(player, productKey)
		else
			warn(
				"[Monetization] DevProduct",
				productKey,
				"has placeholder ID 0; purchase disabled until set in GameConfig"
			)
			Remotes.GetEvent("ToastNotification"):FireClient(player, { Message = "This item is not available yet." })
		end
		return
	end

	MarketplaceService:PromptProductPurchase(player, prod.Id)
end

function MonetizationService.GrantProductEffectOrCredit(player: Player, productKey: string): boolean
	local profile = DataService.GetProfile(player)
	if not profile then
		return false
	end

	if productKey == "SaveStreakTier1" or productKey == "SaveStreakTier2" or productKey == "SaveStreakTier3" then
		if profile.PendingBrokenStreak > 0 then
			profile.WinStreak = profile.PendingBrokenStreak
			profile.PendingBrokenStreak = 0
			profile.LossStreak = 0
			DataService.SyncToClient(player)
			Remotes.GetEvent("ToastNotification"):FireClient(player, {
				Message = "🔥 Win Streak Restored (" .. tostring(profile.WinStreak) .. ")!",
			})
		end
		return true
	end

	local consumedLive = false
	if liveMatchActionHandler then
		consumedLive = liveMatchActionHandler(player, productKey)
	end

	if not consumedLive then
		local credits: any = profile.PaidCredits
		if credits[productKey] ~= nil then
			credits[productKey] += 1
			DataService.SyncToClient(player)
			Remotes.GetEvent("ToastNotification"):FireClient(player, {
				Message = "⚡ Saved 1 " .. productKey .. " Credit for your next turn!",
			})
		end
	end

	return true
end

function MonetizationService.CheckPassesOnJoin(player: Player)
	for passKey, passInfo in pairs(GameConfig.GAMEPASSES) do
		if passInfo.Id ~= 0 then
			if passKey == "MythicLuck2x" and ComplianceAndAnalytics.ArePaidRandomItemsRestricted(player) then
				DataService.SetPassOwned(player, passKey, false)
			else
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passInfo.Id)
				end)
				if ok and owns then
					DataService.SetPassOwned(player, passKey, true)
				end
			end
		end
	end
end

function MonetizationService.Init()
	MarketplaceService.ProcessReceipt = function(receiptInfo)
		local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
		if not player then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local profile = DataService.GetProfile(player)
		if not profile then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		-- SE-3 Step 1: Idempotency check
		if table.find(profile.ProcessedReceipts, receiptInfo.PurchaseId) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end

		local matchedKey: string? = nil
		for productKey, prod in pairs(GameConfig.DEV_PRODUCTS) do
			if prod.Id ~= 0 and prod.Id == receiptInfo.ProductId then
				matchedKey = productKey
				break
			end
		end

		if not matchedKey then
			warn("[Monetization] Unrecognized ProductId:", receiptInfo.ProductId)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		-- SE-3 Step 2: Grant item/credit first
		local granted = MonetizationService.GrantProductEffectOrCredit(player, matchedKey)
		if not granted then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		-- SE-3 Step 3: Record PurchaseId & flush to DataStore BEFORE confirming to Roblox
		table.insert(profile.ProcessedReceipts, receiptInfo.PurchaseId)
		if #profile.ProcessedReceipts > MAX_RECEIPT_HISTORY then
			table.remove(profile.ProcessedReceipts, 1)
		end

		local saved = DataService.SavePlayer(player.UserId, false)
		if not saved then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamePassId, wasPurchased)
		if not wasPurchased then
			return
		end
		for passKey, passInfo in pairs(GameConfig.GAMEPASSES) do
			if passInfo.Id == gamePassId then
				DataService.SetPassOwned(player, passKey, true)
				Remotes.GetEvent("ToastNotification"):FireClient(player, {
					Message = "🎉 Unlocked " .. passInfo.Name .. "!",
				})
			end
		end
	end)
end

return MonetizationService
