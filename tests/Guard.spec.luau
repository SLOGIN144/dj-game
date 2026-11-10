--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local RateLimit = require(Shared.Util.RateLimit)
local Validate = require(Shared.Util.Validate)
local T = require(script.Parent.TestUtil)

local RULE = { burst = 2, perSecond = 4 }

return {
	-- RateLimit
	["a burst goes through, then the bucket is empty"] = function()
		local bucket = RateLimit.new(RULE, 0)
		T.equal(RateLimit.take(bucket, RULE, 0), true)
		T.equal(RateLimit.take(bucket, RULE, 0), true)
		T.equal(RateLimit.take(bucket, RULE, 0), false, "a flood is cut off")
	end,

	["the bucket refills at its rate, never past the burst"] = function()
		local bucket = RateLimit.new(RULE, 0)
		RateLimit.take(bucket, RULE, 0)
		RateLimit.take(bucket, RULE, 0)
		T.equal(RateLimit.take(bucket, RULE, 0.2), false, "0.8 of a token")
		T.equal(RateLimit.take(bucket, RULE, 0.25), true, "a whole token after a quarter second")
		local rested = RateLimit.new(RULE, 0)
		T.equal(RateLimit.take(rested, RULE, 100), true)
		T.equal(RateLimit.take(rested, RULE, 100), true)
		T.equal(RateLimit.take(rested, RULE, 100), false, "a long rest still gives only the burst")
	end,

	-- Validate
	["a list of numbers is checked for length and every value"] = function()
		local check = Validate.numbers(3, -1, 1)
		T.equal(check({ 0.5, -1 }), true)
		T.equal(check({}), false, "empty")
		T.equal(check({ 0, 0, 0, 0 }), false, "too long")
		T.equal(check({ 0, 2 }), false, "out of range")
		T.equal(check({ 0, 0 / 0 }), false, "NaN")
		T.equal(check({ a = 1 }), false, "not a list")
		T.equal(check("no"), false)
	end,

	["numbers must be finite and in range"] = function()
		local check = Validate.number(0, 1)
		T.equal(check(0.5), true)
		T.equal(check(0 / 0), false, "NaN")
		T.equal(check(math.huge), false, "infinity")
		T.equal(check(-0.1), false)
		T.equal(check("0.5"), false, "a string is not a number")
	end,

	["strings must be short and valid UTF-8"] = function()
		local check = Validate.string(8)
		T.equal(check("frat"), true)
		T.equal(check(string.rep("a", 9)), false, "too long")
		T.equal(check("\255\254"), false, "not UTF-8")
		T.equal(check(5), false)
	end,

	["arguments must match exactly: no missing, no extra"] = function()
		local checks = { Validate.string(8), Validate.boolean() }
		T.equal(Validate.args(checks, 2, { "a", true }), true)
		T.equal(Validate.args(checks, 1, { "a" }), false, "missing")
		T.equal(Validate.args(checks, 3, { "a", true, "extra" }), false, "extra")
		T.equal(
			Validate.args({ Validate.optional(Validate.boolean()) }, 0, {}),
			true,
			"an optional one may be left out"
		)
	end,
}
