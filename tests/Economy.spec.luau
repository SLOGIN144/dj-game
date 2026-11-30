--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Bounds = require(Shared.Util.Bounds)
local Crowd = require(Shared.Economy.Crowd)
local Items = require(Shared.Config.Items)
local Jar = require(Shared.Economy.Jar)
local Locations = require(Shared.Config.Locations)
local Format = require(Shared.Util.Format)
local Income = require(Shared.Economy.Income)
local Pricing = require(Shared.Economy.Pricing)
local Register = require(Shared.Economy.Register)
local Unlocks = require(Shared.Economy.Unlocks)
local T = require(script.Parent.TestUtil)

-- The first `count` items of a location, as a bought set.
local function boughtFirst(locationId: string, count: number): { [string]: boolean }
	local bought = {}
	for index = 1, count do
		bought[Items[locationId][index].id] = true
	end
	return bought
end

return {
	-- Format
	["money reads short and never rounds up"] = function()
		T.equal(Format.money(0), "$0")
		T.equal(Format.money(950.7), "$950")
		T.equal(Format.money(1000), "$1K")
		T.equal(Format.money(1999), "$1.9K")
		T.equal(Format.money(250000), "$250K")
		T.equal(Format.money(3400000), "$3.4M")
	end,

	["income per second keeps one decimal while small"] = function()
		T.equal(Format.rate(1), "+$1/s")
		T.equal(Format.rate(1.32), "+$1.3/s")
		T.equal(Format.rate(12.8), "+$12/s")
		T.equal(Format.rate(1500), "+$1.5K/s")
	end,

	-- Pricing
	["every location's first item is free"] = function()
		for _, location in Locations do
			T.equal(Pricing.effects(location.id)[Items[location.id][1].id].cost, 0, location.id)
		end
	end,

	["costs round to two significant figures"] = function()
		T.equal(Pricing.roundCost(46.4), 46)
		T.equal(Pricing.roundCost(1234), 1200)
		T.equal(Pricing.roundCost(0.4), 1)
	end,

	["each button costs more than the one before"] = function()
		for _, location in Locations do
			local items = Items[location.id]
			local effects = Pricing.effects(location.id)
			for index = 3, #items do
				local previous = effects[items[index - 1].id].cost
				T.truthy(effects[items[index].id].cost > previous, items[index].id)
			end
		end
	end,

	["gear multiplies the income and everything else adds to it"] = function()
		for _, location in Locations do
			local effects = Pricing.effects(location.id)
			for _, item in Items[location.id] do
				local effect = effects[item.id]
				if item.kind == "gear" then
					T.truthy(effect.multiplier > 1 and effect.flat == 0, item.id)
				else
					T.truthy(effect.flat > 0 and effect.multiplier == 1, item.id)
				end
			end
		end
	end,

	["buying everything in order goes from the start to the end income"] = function()
		for _, location in Locations do
			local id, count = location.id, #Items[location.id]
			T.near(Income.perSecond(id, boughtFirst(id, 1)), Pricing.startIncome(id), 1e-6, id)
			local finish = Pricing.endIncome(id)
			T.near(Income.perSecond(id, boughtFirst(id, count)), finish, finish * 1e-9, id)
		end
	end,

	["saving for each location takes about its target time with active play"] = function()
		for _, location in Locations do
			local id, items = location.id, Items[location.id]
			local effects = Pricing.effects(id)
			local seconds = 0
			for index = 2, #items do
				local income = Income.perSecond(id, boughtFirst(id, index - 1))
				seconds += effects[items[index].id].cost / income
			end
			local target = Balance.Pricing.locations[id].minutes * 60
			T.near(seconds / Balance.Pricing.activeFactor, target, target * 0.05, id)
		end
	end,

	["moving on never feels like a step back"] = function()
		for index = 2, #Locations do
			local before, after = Locations[index - 1].id, Locations[index].id
			T.truthy(Pricing.startIncome(after) >= Pricing.endIncome(before) * 0.99, after)
		end
	end,

	["about seven and a half hours to the top of floor 10"] = function()
		local minutes = 0
		for _, location in Locations do
			minutes += Balance.Pricing.locations[location.id].minutes
		end
		T.truthy(minutes >= 6 * 60 and minutes <= 9 * 60, tostring(minutes))
	end,

	["a new player can afford the first paid button"] = function()
		T.truthy(Pricing.effects("frat")[Items.frat[2].id].cost <= Balance.Start.cash)
	end,

	-- Register
	["the register fills with income up to its cap"] = function()
		T.near(Register.fill(0, 2, 5), 10)
		local cap = Register.capacity(2)
		T.near(cap, 2 * Balance.Register.capMinutes * 60)
		T.near(Register.fill(cap - 1, 2, 5), cap)
	end,

	["the register never loses money when income drops"] = function()
		T.near(Register.fill(5000, 1, 1), 5000)
	end,

	-- The front desk's tip jar
	["the tip jar shows no fill when empty and one of five levels otherwise"] = function()
		local cap = Jar.cap(2)
		T.near(cap, 2 * Balance.FrontDesk.jarSeconds)
		T.equal(Jar.level(0, cap), 0)
		T.equal(Jar.level(0.9, cap), 0, "less than $1 is nothing to collect")
		T.equal(Jar.level(1, cap), 1, "any cash shows")
		T.equal(Jar.level(cap / 5, cap), 1)
		T.equal(Jar.level(cap / 5 + 1, cap), 2)
		T.equal(Jar.level(cap * 0.99, cap), 5)
		T.equal(Jar.level(cap, cap), 5)
		T.equal(Jar.level(cap * 3, cap), 5, "over the cap stays full")
	end,

	["the tip jar has a cap even with no income"] = function()
		T.equal(Jar.cap(0), 1)
		T.equal(Jar.level(5, Jar.cap(0)), 5)
	end,

	["the bigger register holds more"] = function()
		T.near(Register.capacity(2, true), Register.capacity(2) * Balance.Register.biggerCap)
		T.near(Register.fill(Register.capacity(2), 2, 5, true), Register.capacity(2) + 10)
	end,

	-- Unlocks
	["buttons show the next items not bought yet, in order"] = function()
		local shown = Unlocks.visible("frat", boughtFirst("frat", 2))
		T.equal(#shown, Balance.Buttons.visible)
		T.equal(shown[1].id, Items.frat[3].id)
	end,

	["only a shown button can be bought"] = function()
		local bought = boughtFirst("frat", 1)
		T.equal(Unlocks.canBuy("frat", bought, Items.frat[2].id), true)
		T.equal(Unlocks.canBuy("frat", bought, Items.frat[#Items.frat].id), false)
		T.equal(Unlocks.canBuy("frat", bought, Items.frat[1].id), false)
	end,

	["bought tracks, boosts and a blown speaker change the income"] = function()
		local none = { tracksBought = 0, boost = 1, speakerBlown = false }
		T.near(Income.total(10, none), 10)
		T.near(Income.total(10, { tracksBought = 2, boost = 1, speakerBlown = false }), 11)
		T.near(Income.total(10, { tracksBought = 0, boost = 2, speakerBlown = false }), 20)
		T.near(Income.total(10, { tracksBought = 0, boost = 1, speakerBlown = true }), 7.5)
		T.near(Income.total(10, { tracksBought = 1, boost = 1.5, speakerBlown = true }), 10 * 1.05 * 1.5 * 0.75)
	end,

	["the guests inside add to the income, and the track bonus, the boost and a blown speaker apply to them too"] = function()
		T.near(Income.total(10, { tracksBought = 0, boost = 1, speakerBlown = false, guests = 5 }), 15)
		T.near(Income.total(10, { tracksBought = 0, boost = 1, speakerBlown = false }), 10, nil, "guests are optional")
		T.near(Income.total(0, { tracksBought = 0, boost = 2, speakerBlown = false, guests = 5 }), 10)
		T.near(Income.total(10, { tracksBought = 2, boost = 1, speakerBlown = true, guests = 10 }), 20 * 1.1 * 0.75)
	end,

	-- Bounds (where imported art goes)
	["an imported model goes at the bottom centre of its blockout"] = function()
		local specs = {
			{ size = Vector3.new(2, 1, 2), offset = Vector3.new(0, 0.5, 0), colour = Color3.new() },
			{ size = Vector3.new(2, 2, 2), offset = Vector3.new(4, 3, 0), colour = Color3.new() },
		}
		local anchor = Bounds.anchor(specs)
		T.near(anchor.X, 2)
		T.near(anchor.Y, 0)
		T.near(anchor.Z, 0)
	end,

	-- Crowd
	["the frat club's room grows with every piece of equipment, from its minimum to its maximum"] = function()
		local range = Locations[1].guests
		T.equal(Crowd.count("frat", boughtFirst("frat", 1)), range.min, "just the laptop")
		T.equal(Crowd.count("frat", boughtFirst("frat", #Items.frat)), range.max, "everything")
		local previous = 0
		for count = 1, #Items.frat do
			local guests = Crowd.count("frat", boughtFirst("frat", count))
			T.truthy(guests >= previous, "never fewer guests after a purchase")
			previous = guests
		end
	end,

	["every location's room starts at its minimum and ends at its maximum"] = function()
		for _, location in Locations do
			local id = location.id
			T.equal(Crowd.count(id, boughtFirst(id, 1)), location.guests.min, id)
			T.equal(Crowd.count(id, boughtFirst(id, #Items[id])), location.guests.max, id)
		end
	end,

	["the shop's guest gains add up to the floor's whole range"] = function()
		for _, location in Locations do
			local id = location.id
			local total = 0
			for index = 2, #Items[id] do
				local gain = Crowd.gain(id, Items[id][index].id)
				T.truthy(gain >= 0, id)
				total += gain
			end
			T.equal(total, location.guests.max - location.guests.min, id)
		end
	end,

	["seats and the dance floor make more room than a banner"] = function()
		T.truthy(Crowd.gain("frat", "frat_dancefloor") > Crowd.gain("frat", "frat_propA"))
	end,

	["a location is complete once every item is bought"] = function()
		T.equal(Unlocks.isComplete("frat", boughtFirst("frat", #Items.frat - 1)), false)
		T.equal(Unlocks.isComplete("frat", boughtFirst("frat", #Items.frat)), true)
		T.equal(Unlocks.nextLocation("frat"), "garage")
		T.equal(Unlocks.nextLocation("neon"), "karaoke")
		T.equal(Unlocks.nextLocation("karaoke"), nil, "more floors come in updates")
	end,
}
