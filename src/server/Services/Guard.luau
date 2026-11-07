--!strict
-- The one way the server listens to a client remote (vault: fwjelaa-secure-remotes). Every request
-- goes through the same steps in the same order, cheapest first: the rate limit (a token bucket per
-- player per remote), then the argument count, then each argument's type and value; only then the
-- handler runs. A rejected request is dropped quietly and counted, never warned about one by one and
-- never kicked for (a bad connection looks like a cheater). Handlers still check the context (owner,
-- distance, cash) and never yield between a check and the write it guards.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RateLimit = require(ReplicatedStorage.Shared.Util.RateLimit)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)

local Guard = {}

export type Spec = {
	rate: RateLimit.Rule,
	args: { Validate.Check },
}

type Entry = { spec: Spec, handler: (Player, ...any) -> () }

local entries: { [string]: Entry } = {}
local buckets: { [Player]: { [string]: RateLimit.Bucket } } = {}
local violations: { [Player]: number } = {}

-- Runs one request through the checks and, if it passes, the handler. Returns whether it ran.
local function run(name: string, player: Player, ...: any): boolean
	local entry = entries[name]
	if not entry then
		return false
	end
	local now = os.clock()
	local own = buckets[player]
	if not own then
		own = {}
		buckets[player] = own
	end
	local mine = own :: { [string]: RateLimit.Bucket }
	local bucket = mine[name]
	if not bucket then
		bucket = RateLimit.new(entry.spec.rate, now)
		mine[name] = bucket
	end
	if
		not RateLimit.take(bucket :: RateLimit.Bucket, entry.spec.rate, now)
		or not Validate.args(entry.spec.args, select("#", ...), { ... })
	then
		violations[player] = (violations[player] or 0) + 1
		return false
	end
	entry.handler(player, ...)
	return true
end

-- Listens to the client remote `name` (from Shared/Remotes) through the checks in `spec`.
function Guard.handle(name: string, spec: Spec, handler: (Player, ...any) -> ())
	assert(not entries[name], "remote handled twice: " .. name)
	entries[name] = { spec = spec, handler = handler }
	Remotes.event(name).OnServerEvent:Connect(function(player, ...)
		run(name, player, ...)
	end)
end

-- How many requests from the player were dropped (for the debug overlay and the fuzz test).
function Guard.violations(player: Player): number
	return violations[player] or 0
end

-- The rate limit a remote has, if the server listens to it.
function Guard.rule(name: string): RateLimit.Rule?
	local entry = entries[name]
	return if entry then entry.spec.rate else nil
end

-- The remotes the server listens to.
function Guard.names(): { string }
	local names = {}
	for name in entries do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

-- Sends a request as if the player's client had (the Studio-only fuzz test, Services/DevTools).
function Guard.simulate(name: string, player: Player, ...: any): boolean
	return run(name, player, ...)
end

function Guard.start()
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
		violations[player] = nil
	end)
end

return Guard
