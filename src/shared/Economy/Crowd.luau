--!strict
-- How many guests a floor has room for: its location's guest range (Config/Locations), filled as
-- equipment is bought. Each piece makes room by its slot's weight in Balance.Door.room, so a dance
-- floor or couches bring more guests than a banner. Only what the floor has built counts, never a
-- boost, so the room doesn't flicker.

local Balance = require(script.Parent.Parent.Config.Balance)
local Items = require(script.Parent.Parent.Config.Items)
local Locations = require(script.Parent.Parent.Config.Locations)
local Types = require(script.Parent.Parent.Types)

local Crowd = {}

local function range(locationId: string): { min: number, max: number }
	for _, location in Locations do
		if location.id == locationId then
			return location.guests
		end
	end
	error("unknown location " .. locationId)
end

local function weight(item: Types.Item): number
	return if item.slot then Balance.Door.room[item.slot] or 0 else 0
end

-- Room for `bought` (a set of item ids) on the location. The first item (the free booth) is the
-- start, so it gives exactly guests.min.
local function room(locationId: string, isBought: (Types.Item) -> boolean): number
	local items = assert(Items[locationId], "unknown location " .. locationId)
	local guests = range(locationId)
	local have, total = 0, 0
	for index = 2, #items do
		local item = items[index]
		total += weight(item)
		if isBought(item) then
			have += weight(item)
		end
	end
	local share = if total > 0 then have / total else 1
	return guests.min + math.floor(share * (guests.max - guests.min) + 0.5)
end

function Crowd.count(locationId: string, bought: { [string]: boolean }): number
	return room(locationId, function(item)
		return bought[item.id] == true
	end)
end

-- How many more guests an item makes room for, bought in the floor's unlock order (as the shop
-- sells them). The gains of a floor's items add up to its whole range.
function Crowd.gain(locationId: string, itemId: string): number
	local items = Items[locationId]
	local position = 0
	for index, item in items do
		if item.id == itemId then
			position = index
		end
	end
	if position <= 1 then
		return 0
	end
	local function upTo(last: number): number
		return room(locationId, function(item)
			return (table.find(items, item) or math.huge) <= last
		end)
	end
	return upTo(position) - upTo(position - 1)
end

return Crowd
