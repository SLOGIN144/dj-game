--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Boost = require(Shared.Economy.Boost)
local GuestRoll = require(Shared.Economy.GuestRoll)
local T = require(script.Parent.TestUtil)

local HYPE = Balance.Set.hype
local LUCK = Balance.Guests.luckByStars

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

	["a set's hype remembers its stars"] = function()
		for stars = 1, #HYPE do
			local boost = Boost.forStars(stars, 0) :: Boost.Boost
			T.equal(boost.stars, stars, "stars " .. stars)
		end
	end,

	["the stars of the hype that stays in effect are kept"] = function()
		local one = Boost.forStars(1, 0)
		local three = Boost.forStars(3, 5)
		T.equal((Boost.combine(one, three, 5) :: Boost.Boost).stars, 3, "stronger replaces")
		T.equal((Boost.combine(three, Boost.forStars(1, 6), 6) :: Boost.Boost).stars, 3, "weaker is ignored")
		local extended = Boost.combine(Boost.forStars(2, 0), Boost.forStars(2, 10), 10) :: Boost.Boost
		T.equal(extended.stars, 2, "an equal one extends and keeps the stars")
	end,

	["the luck follows the stars while the hype lasts and is 1 otherwise"] = function()
		for stars = 1, #HYPE do
			T.equal(Boost.luck(Boost.forStars(stars, 0), 1), LUCK[stars], "stars " .. stars)
		end
		T.equal(Boost.luck(nil, 0), 1, "no hype")
		T.equal(Boost.luck(Boost.forStars(3, 0), HYPE[3].seconds + 1), 1, "expired")
		T.equal(Boost.luck({ multiplier = 2, endsAt = 100 }, 1), 1, "a hype without stars gives no luck")
	end,

	["every hype has a luck above 1 and a better set is luckier"] = function()
		T.equal(#LUCK, #HYPE, "one luck per hype")
		for stars = 1, #LUCK do
			T.truthy(LUCK[stars] > 1, "luck above 1 at " .. stars)
			if stars > 1 then
				T.truthy(LUCK[stars] > LUCK[stars - 1], "luck rises with the stars")
			end
		end
	end,

	["a 3-star set's luck moves chance from common to the rarer guests"] = function()
		local luck = Boost.luck(Boost.forStars(3, 0), 1)
		local floor = 3 -- every tier up to legendary can come here
		-- The stranger test switches rarity off for its control group (plan 6); this spec is about the odds, so it
		-- turns rarity on for its own two calls and puts the setting back.
		local wasOn = Balance.Guests.rarityOn
		Balance.Guests.rarityOn = true
		local base = GuestRoll.odds(floor, 1)
		local lucky = GuestRoll.odds(floor, luck)
		Balance.Guests.rarityOn = wasOn
		T.truthy(lucky.common < base.common, "fewer commons")
		T.near(lucky.legendary, base.legendary * luck, 1e-9, "legendary chance is multiplied by the luck")
		T.near(lucky.epic, base.epic * luck, 1e-9, "epic chance is multiplied by the luck")
		local sum = 0
		for _, chance in lucky do
			sum += chance
		end
		T.near(sum, 100, 1e-6, "the odds still add up to 100")
	end,

	["the hype line shows the luck beside the hype only when there is some"] = function()
		T.equal(Boost.hudText(3, 2.5, 120), "x3 HYPE  x2.5 LUCK  120s")
		T.equal(Boost.hudText(2, 1, 90), "x2 HYPE  90s")
		T.equal(Boost.hudText(1.5, 1.25, 7), "x1.5 HYPE  x1.25 LUCK  7s")
	end,
}
