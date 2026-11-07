--!strict
-- Checks for values that arrive from a client (vault: Server Authority and Validation, fwjelaa-secure-
-- remotes). Every remote argument is hostile until one of these says otherwise: the type, then the
-- value (NaN and infinity rejected, numbers in range, strings short and valid UTF-8). Pure, so it's
-- tested; Services/Guard runs them before any handler.

local Validate = {}

export type Check = (value: unknown) -> boolean

-- A finite number from `min` to `max`.
function Validate.number(min: number, max: number): Check
	return function(value)
		return typeof(value) == "number" and value == value and value >= min and value <= max
	end
end

-- A string of at most `maxLength` bytes that is valid UTF-8 (an id or key; the handler still looks
-- it up in server data).
function Validate.string(maxLength: number): Check
	return function(value)
		return typeof(value) == "string" and #value <= maxLength and utf8.len(value) ~= nil
	end
end

function Validate.boolean(): Check
	return function(value)
		return typeof(value) == "boolean"
	end
end

-- `check`, or nothing at all.
function Validate.optional(check: Check): Check
	return function(value)
		return value == nil or check(value)
	end
end

-- Whether `args` (with `count` values, from select("#", ...)) fit `checks` exactly: no missing and
-- no extra arguments.
function Validate.args(checks: { Check }, count: number, args: { any }): boolean
	if count > #checks then
		return false
	end
	for index, check in checks do
		if not check(args[index]) then
			return false
		end
	end
	return true
end

return Validate
