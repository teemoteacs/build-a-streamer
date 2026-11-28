--!strict
-- Handles Roblox PolicyService Paid-Random-Items compliance (Risk A) & AnalyticsService Funnel tracking (Risk D).

local AnalyticsService = game:GetService("AnalyticsService")
local PolicyService = game:GetService("PolicyService")

local ComplianceAndAnalytics = {}

local restrictedCache: { [number]: boolean } = {}
local sessionFunnelTracked: { [number]: { [string]: boolean } } = {}

export type FunnelStepName =
	"1_JoinedLobby"
	| "2_SeatedAtTable"
	| "3_FirstMatchCompleted"
	| "4_FirstMatchWon"
	| "5_Reached10Wins"

local FUNNEL_STEPS: { [FunnelStepName]: number } = {
	["1_JoinedLobby"] = 1,
	["2_SeatedAtTable"] = 2,
	["3_FirstMatchCompleted"] = 3,
	["4_FirstMatchWon"] = 4,
	["5_Reached10Wins"] = 5,
}

function ComplianceAndAnalytics.LoadPlayerPolicy(player: Player): boolean
	local ok, policyInfo = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)

	if ok and type(policyInfo) == "table" then
		-- Fail-closed if true; false otherwise
		restrictedCache[player.UserId] = policyInfo.ArePaidRandomItemsRestricted == true
	else
		-- Fail-safe: if PolicyService errors transiently, restrict paid random items to stay compliant
		warn("[Compliance] Failed PolicyService lookup for", player.Name, "- defaulting restricted=true")
		restrictedCache[player.UserId] = true
	end

	sessionFunnelTracked[player.UserId] = {}
	ComplianceAndAnalytics.LogOnboardingStep(player, "1_JoinedLobby")
	return restrictedCache[player.UserId]
end

function ComplianceAndAnalytics.ArePaidRandomItemsRestricted(player: Player): boolean
	local cached = restrictedCache[player.UserId]
	if cached == nil then
		return ComplianceAndAnalytics.LoadPlayerPolicy(player)
	end
	return cached
end

function ComplianceAndAnalytics.LogOnboardingStep(player: Player, stepName: FunnelStepName)
	local userTracker = sessionFunnelTracked[player.UserId]
	if not userTracker then
		userTracker = {}
		sessionFunnelTracked[player.UserId] = userTracker
	end
	if userTracker[stepName] then
		return
	end
	userTracker[stepName] = true

	local stepNumber = FUNNEL_STEPS[stepName]
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, stepNumber, stepName)
	end)
end

function ComplianceAndAnalytics.CleanupPlayer(player: Player)
	restrictedCache[player.UserId] = nil
	sessionFunnelTracked[player.UserId] = nil
end

return ComplianceAndAnalytics
