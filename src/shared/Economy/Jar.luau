--!strict
-- The tip jar on the front desk (docs/superpowers/specs/2026-11-16-front-desk-design.md): how full it looks.
-- It shows one of five fill levels ("Fill1".."Fill5"), none when empty, by the register's amount against a cap
-- of `Balance.FrontDesk.jarSeconds` of the floor's income.

local Balance = require(script.Parent.Parent.Config.Balance)

local Jar = {}

Jar.LEVELS = 5

-- The amount at which the jar looks full, for a floor earning `incomePerSecond`. Never below 1.
function Jar.cap(incomePerSecond: number): number
	return math.max(1, incomePerSecond * Balance.FrontDesk.jarSeconds)
end

-- Which fill shows: 0 (empty, below $1) to LEVELS. N = ceil(LEVELS * amount / cap), so any cash shows at
-- least level 1, and at or over the cap the jar is full.
function Jar.level(amount: number, cap: number): number
	if amount < 1 or cap <= 0 then
		return 0
	end
	return math.clamp(math.ceil(Jar.LEVELS * amount / cap), 1, Jar.LEVELS)
end

return Jar
