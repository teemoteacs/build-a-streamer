--!strict
-- Optional purchases: cosmetic bundle + power-up token packs (developer products) and two passes.
-- No paid random items and no paid luck. Power-up packs (Reroll / Reveal All / See Best / Swap / Steal) are sold
-- for Robux at low prices; their tokens can also be earned in play.
-- - Idempotent ProcessReceipt: PurchaseId ring buffer + synchronous save BEFORE returning PurchaseGranted.
-- - A product/pass ID left at 0 is never sold on a live server (Studio gets a free test grant instead).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)

local MonetizationService = {}

local MAX_RECEIPT_HISTORY = 100

local function grantProduct(player: Player, productKey: string): boolean
	local profile = DataService.GetProfile(player)
	local prod = GameConfig.DEV_PRODUCTS[productKey]
	if not profile or not prod then
		return false
	end
	for _, cosmeticId in ipairs(prod.Grants) do
		profile.OwnedCosmetics[cosmeticId] = true
	end
	if prod.Tokens then
		local tokens = profile.FreeTokens :: any
		for key, n in pairs(prod.Tokens) do
			tokens[key] = (tonumber(tokens[key]) or 0) + n
		end
	end
	if prod.Cash then
		profile.Cash += prod.Cash
	end
	if prod.LuckMinutes then
		local now = os.time()
		profile.LuckBoostUntil = math.max(now, profile.LuckBoostUntil or 0) + prod.LuckMinutes * 60
	end
	Remotes.GetEvent("RewardPopup"):FireClient(player, {
		Title = "THANK YOU!",
		Lines = {
			prod.Name,
			if prod.Cash
				then string.format("+$%d added!", prod.Cash)
				elseif prod.LuckMinutes then string.format("2x Luck for %d more minutes!", prod.LuckMinutes)
				elseif prod.Tokens then "Ready to use in your next spin!"
				else "Equip it in SKINS / TITLES",
		},
		Sound = "Daily",
	})
	DataService.SyncToClient(player)
	return true
end

function MonetizationService.PromptProduct(player: Player, productKey: string)
	local prod = GameConfig.DEV_PRODUCTS[productKey]
	if not prod then
		return
	end
	if prod.Id == 0 then
		if RunService:IsStudio() then
			print("[Monetization] Studio test grant (placeholder ID 0):", productKey)
			grantProduct(player, productKey)
		else
			DataService.Toast(player, "This item isn't on sale yet.", "Deny")
		end
		return
	end
	MarketplaceService:PromptProductPurchase(player, prod.Id)
end

function MonetizationService.PromptPass(player: Player, passKey: string)
	local pass = GameConfig.GAMEPASSES[passKey]
	if not pass then
		return
	end
	if DataService.HasPass(player, passKey) then
		DataService.Toast(player, "You already own " .. pass.Name .. "!", "Lock")
		return
	end
	if pass.Id == 0 then
		if RunService:IsStudio() then
			print("[Monetization] Studio test grant (placeholder pass ID 0):", passKey)
			DataService.SetPassOwned(player, passKey, true)
			DataService.Toast(player, "🎉 (Studio test) Unlocked " .. pass.Name, "Daily")
		else
			DataService.Toast(player, "This pass isn't on sale yet.", "Deny")
		end
		return
	end
	MarketplaceService:PromptGamePassPurchase(player, pass.Id)
end

function MonetizationService.CheckPassesOnJoin(player: Player)
	for passKey, passInfo in pairs(GameConfig.GAMEPASSES) do
		if passInfo.Id ~= 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passInfo.Id)
			end)
			if ok and owns then
				DataService.SetPassOwned(player, passKey, true)
			end
		end
	end
end

function MonetizationService.Init()
	MarketplaceService.ProcessReceipt = function(receiptInfo)
		local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
		local profile = if player then DataService.GetProfile(player) else nil
		if not player or not profile then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if table.find(profile.ProcessedReceipts, receiptInfo.PurchaseId) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		local matchedKey: string? = nil
		for key, prod in pairs(GameConfig.DEV_PRODUCTS) do
			if prod.Id ~= 0 and prod.Id == receiptInfo.ProductId then
				matchedKey = key
			end
		end
		if not matchedKey or not grantProduct(player, matchedKey) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		table.insert(profile.ProcessedReceipts, receiptInfo.PurchaseId)
		while #profile.ProcessedReceipts > MAX_RECEIPT_HISTORY do
			table.remove(profile.ProcessedReceipts, 1)
		end
		if not DataService.SavePlayer(player.UserId, false) then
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
				DataService.Toast(player, "🎉 Unlocked " .. passInfo.Name .. "!", "Daily")
			end
		end
	end)

	local limiter = RateLimiter.New(3, 2)
	Remotes.GetEvent("PromptPurchase").OnServerEvent:Connect(function(player, payload)
		if not limiter:Allow(player) or type(payload) ~= "table" or type(payload.Key) ~= "string" then
			return
		end
		if payload.Kind == "Pass" then
			MonetizationService.PromptPass(player, payload.Key)
		elseif payload.Kind == "Product" then
			MonetizationService.PromptProduct(player, payload.Key)
		end
	end)
end

return MonetizationService
