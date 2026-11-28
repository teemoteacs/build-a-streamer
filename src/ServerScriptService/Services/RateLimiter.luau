--!strict
-- Per-player sliding-window RemoteEvent rate limiter (mitigates Sharp Edge SE-5: RemoteEvent Flooding).

local Players = game:GetService("Players")

local RateLimiter = {}

export type Limiter = {
	Allow: (self: Limiter, player: Player) -> boolean,
}

local allBuckets: { { [number]: { Count: number, WindowStart: number } } } = {}

function RateLimiter.New(maxRequests: number, windowSeconds: number): Limiter
	local state: { [number]: { Count: number, WindowStart: number } } = {}
	table.insert(allBuckets, state)

	local limiter = {} :: Limiter
	function limiter.Allow(_self: Limiter, player: Player): boolean
		local now = os.clock()
		local entry = state[player.UserId]
		if not entry or (now - entry.WindowStart) >= windowSeconds then
			state[player.UserId] = { Count = 1, WindowStart = now }
			return true
		end
		if entry.Count >= maxRequests then
			return false
		end
		entry.Count += 1
		return true
	end

	return limiter
end

Players.PlayerRemoving:Connect(function(player)
	for _, bucket in ipairs(allBuckets) do
		bucket[player.UserId] = nil
	end
end)

return RateLimiter
