--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Boost = require(Shared.Economy.Boost)
local T = require(script.Parent.TestUtil)

local HYPE = Balance.Set.hype

return {
	["a set's stars give the hype, and no stars give none"] = function()
		local two = Boost.forStars(2, 10) :: Boost.Boost
		T.equal(two.multiplier, HYPE[2].multiplier)
		T.equal(two.endsAt, 10 + HYPE[2].seconds)
		T.equal(Boost.forStars(0, 10), nil)
	end,

	["a stronger hype replaces a weaker one, never the other way round"] = function()
		local one = Boost.forStars(1, 0)
		local three = Boost.forStars(3, 5)
		T.equal(Boost.combine(one, three, 5), three)
		T.equal(Boost.combine(three, Boost.forStars(1, 6), 6), three)
	end,

	["hype never stacks; an equal one only extends the time"] = function()
		local first = Boost.forStars(2, 0)
		local second = Boost.forStars(2, 10) :: Boost.Boost
		local combined = Boost.combine(first, second, 10) :: Boost.Boost
		T.equal(combined.multiplier, HYPE[2].multiplier)
		T.equal(combined.endsAt, second.endsAt)
	end,

	["an expired hype counts for nothing"] = function()
		local one = Boost.forStars(1, 0)
		T.equal(Boost.multiplier(one, 1), HYPE[1].multiplier)
		T.equal(Boost.multiplier(one, HYPE[1].seconds + 1), 1)
		local later = Boost.forStars(1, 1000)
		T.equal(Boost.combine(Boost.forStars(3, 0), later, 1000), later)
	end,
}
