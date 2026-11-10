--!strict
-- The hype after a DJ set: what a set's stars earn, and how a new hype meets the one already running (a
-- stronger one takes over, an equal one extends it, a weaker one is ignored; it never stacks).

local Balance = require(script.Parent.Parent.Config.Balance)

local Boost = {}

-- An income multiplier until `endsAt` (server time).
export type Boost = { multiplier: number, endsAt: number }

function Boost.forStars(stars: number, now: number): Boost?
	local spec = Balance.Set.hype[stars]
	if not spec then
		return nil
	end
	return { multiplier = spec.multiplier, endsAt = now + spec.seconds }
end

-- The boost in effect after earning `new` at `now`.
function Boost.combine(current: Boost?, new: Boost?, now: number): Boost?
	local running = if current and current.endsAt > now then current else nil
	if not new then
		return running
	end
	if not running or new.multiplier > running.multiplier then
		return new
	end
	if new.multiplier == running.multiplier then
		return { multiplier = new.multiplier, endsAt = math.max(new.endsAt, running.endsAt) }
	end
	return running
end

function Boost.multiplier(current: Boost?, now: number): number
	return if current and current.endsAt > now then current.multiplier else 1
end

return Boost
