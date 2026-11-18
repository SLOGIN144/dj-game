--!strict
-- What the guests inside earn (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md). A guest keeps the floor
-- they came from, so a Frat guest earns Frat money on every floor: that is what makes old guests the weakest on a
-- new floor. Pure.

local Balance = require(script.Parent.Parent.Config.Balance)
local GuestRarity = require(script.Parent.Parent.Config.GuestRarity)
local Locations = require(script.Parent.Parent.Config.Locations)
local Pricing = require(script.Parent.Pricing)
local Types = require(script.Parent.Parent.Types)

local GuestIncome = {}

-- What a common guest of `floor` earns per second: a full room of the floor's commons earns Guests.guestShare of what
-- the finished floor earns from its items.
function GuestIncome.floorBase(floor: number): number
	local location = assert(Locations[floor], "unknown floor " .. tostring(floor))
	return Balance.Guests.guestShare * Pricing.endIncome(location.id) / location.guests.max
end

function GuestIncome.perSecond(guest: Types.Guest): number
	return GuestIncome.floorBase(guest.floor) * GuestRarity.byId[guest.rarity].earns
end

function GuestIncome.total(guests: { Types.Guest }): number
	local sum = 0
	for _, guest in guests do
		sum += GuestIncome.perSecond(guest)
	end
	return sum
end

-- A sorted copy, the one who earns least first; guests who earn the same go in the order of their numbers.
function GuestIncome.weakestFirst(guests: { Types.Guest }): { Types.Guest }
	local earns = {}
	for _, guest in guests do
		earns[guest] = GuestIncome.perSecond(guest)
	end
	local sorted = table.clone(guests)
	table.sort(sorted, function(a, b)
		if earns[a] ~= earns[b] then
			return earns[a] < earns[b]
		end
		return a.id < b.id
	end)
	return sorted
end

return GuestIncome
