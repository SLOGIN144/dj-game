--!strict
-- The hype after a DJ set: what a set's stars earn, and how a new hype meets the one already running (a
-- stronger one takes over, an equal one extends it, a weaker one is ignored; it never stacks). The hype also
-- gives luck at the door (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md, "Luck from DJ sets"): the
-- set's stars say how much, and the luck lasts exactly as long as the hype.

local Balance = require(script.Parent.Parent.Config.Balance)

local Boost = {}

-- An income multiplier until `endsAt` (server time). `stars` is the set that gave it; services/PlayerState's own
-- copy of this type has no `stars`, so it is optional: a boost without stars gives no luck.
export type Boost = { multiplier: number, endsAt: number, stars: number? }

function Boost.forStars(stars: number, now: number): Boost?
	local spec = Balance.Set.hype[stars]
	if not spec then
		return nil
	end
	return { multiplier = spec.multiplier, endsAt = now + spec.seconds, stars = stars }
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
		return {
			multiplier = new.multiplier,
			endsAt = math.max(new.endsAt, running.endsAt),
			stars = new.stars or running.stars,
		}
	end
	return running
end

function Boost.multiplier(current: Boost?, now: number): number
	return if current and current.endsAt > now then current.multiplier else 1
end

-- The luck the door has while this hype lasts (Balance.Guests.luckByStars), 1 without one. GuestRoll.odds
-- multiplies every rarity above common by it, taking the chance from common.
function Boost.luck(current: Boost?, now: number): number
	if not current or current.endsAt <= now then
		return 1
	end
	local stars = current.stars
	if not stars then
		return 1
	end
	return Balance.Guests.luckByStars[stars] or 1
end

-- The hype panel's line: "x3 HYPE  x2.5 LUCK  120s", or without the luck when there is none.
function Boost.hudText(multiplier: number, luck: number, secondsLeft: number): string
	if luck > 1 then
		return string.format("x%s HYPE  x%s LUCK  %ds", tostring(multiplier), tostring(luck), secondsLeft)
	end
	return string.format("x%s HYPE  %ds", tostring(multiplier), secondsLeft)
end

return Boost
