--!strict
-- A token bucket (vault: Rate Limiting and Abuse Prevention): a player can do something `burst`
-- times in a row, then `perSecond` times a second. Pure, so it's tested; Services/Guard keeps one
-- bucket per player per remote.

local RateLimit = {}

export type Rule = { burst: number, perSecond: number }
export type Bucket = { tokens: number, at: number }

function RateLimit.new(rule: Rule, now: number): Bucket
	return { tokens = rule.burst, at = now }
end

-- Takes one token at `now` if there is one. Returns whether the action may go ahead.
function RateLimit.take(bucket: Bucket, rule: Rule, now: number): boolean
	local refill = math.max(0, now - bucket.at) * rule.perSecond
	bucket.tokens = math.min(rule.burst, bucket.tokens + refill)
	bucket.at = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

return RateLimit
