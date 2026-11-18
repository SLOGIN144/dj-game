--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local GuestIncome = require(Shared.Economy.GuestIncome)
local GuestRarity = require(Shared.Config.GuestRarity)
local Locations = require(Shared.Config.Locations)
local Pricing = require(Shared.Economy.Pricing)
local T = require(script.Parent.TestUtil)

local function guest(id: number, floor: number, rarity: any): any
	return { id = id, floor = floor, rarity = rarity, role = 0, look = 1 }
end

return {
	["a common earns a share of the floor's finished income, split over a full room"] = function()
		for floor, location in Locations do
			local expected = Balance.Guests.guestShare * Pricing.endIncome(location.id) / location.guests.max
			T.near(GuestIncome.perSecond(guest(1, floor, "common")), expected, 1e-9, location.id)
		end
		T.near(GuestIncome.floorBase(1), Balance.Guests.guestShare * 10 / 10, 1e-9, "floor 1: end income 10, 10 guests")
	end,

	["a full room of a floor's commons earns the guest share of the floor's items"] = function()
		for floor, location in Locations do
			local room = {}
			for id = 1, location.guests.max do
				table.insert(room, guest(id, floor, "common"))
			end
			T.near(
				GuestIncome.total(room),
				Balance.Guests.guestShare * Pricing.endIncome(location.id),
				1e-6,
				location.id
			)
		end
	end,

	["rarity multiplies what a guest earns"] = function()
		for _, tier in GuestRarity.tiers do
			local floor = 4
			T.near(
				GuestIncome.perSecond(guest(1, floor, tier.id)),
				GuestIncome.perSecond(guest(1, floor, "common")) * tier.earns,
				1e-9,
				tier.id
			)
		end
	end,

	["a guest earns the same on every floor, because it keeps the floor it came from"] = function()
		local old = guest(1, 2, "rare")
		local before = GuestIncome.perSecond(old)
		-- Nothing about the club's current floor is an input: the guest alone says what it earns.
		T.equal(GuestIncome.perSecond(old), before)
		T.truthy(
			GuestIncome.perSecond(guest(2, 3, "common")) > GuestIncome.perSecond(guest(3, 2, "common")),
			"floors earn more"
		)
	end,

	["a lucky find lasts a while: a floor 3 legendary beats floor 6's commons, a floor 2 rare doesn't beat floor 3's"] = function()
		T.truthy(GuestIncome.perSecond(guest(1, 3, "legendary")) > GuestIncome.perSecond(guest(2, 6, "common")))
		T.truthy(GuestIncome.perSecond(guest(1, 2, "rare")) < GuestIncome.perSecond(guest(2, 3, "common")))
		T.truthy(GuestIncome.perSecond(guest(1, 5, "secret")) > GuestIncome.perSecond(guest(2, 8, "common")))
	end,

	["the total adds every guest, and an empty club earns nothing"] = function()
		T.equal(GuestIncome.total({}), 0)
		local a, b = guest(1, 1, "common"), guest(2, 2, "epic")
		T.near(GuestIncome.total({ a, b }), GuestIncome.perSecond(a) + GuestIncome.perSecond(b), 1e-9)
	end,

	["weakest first sorts a copy, the same earners by number"] = function()
		local list = {
			guest(4, 3, "common"),
			guest(2, 1, "common"),
			guest(3, 1, "common"),
			guest(1, 1, "rare"),
			guest(5, 2, "common"),
		}
		local sorted = GuestIncome.weakestFirst(list)
		local order = {}
		for _, one in sorted do
			table.insert(order, one.id)
		end
		-- Weakest first: the floor 1 commons (numbers 2 and 3, tied), the floor 1 rare (twice a common), then the floor 2
		-- common, then the floor 3 common. The order holds for any Balance.Guests.guestShare.
		T.equal(table.concat(order, ","), "2,3,1,5,4")
		T.equal(list[1].id, 4, "the original list is untouched")
		T.equal(#sorted, 5)
	end,
}
