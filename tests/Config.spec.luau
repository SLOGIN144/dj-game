--!strict
-- Checks that the content config fits together: every location has its items, room, host,
-- pacing and outside look, and every id points at something real.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Blockouts = require(Shared.Config.Blockouts)
local Floors = require(Shared.Config.Blockouts.Floors)
local Goals = require(Shared.Config.Goals)
local Guests = require(Shared.Config.Guests)
local Items = require(Shared.Config.Items)
local Locations = require(Shared.Config.Locations)
local PlotSpace = require(Shared.Util.PlotSpace)
local Seats = require(Shared.Util.Seats)
local Skies = require(Shared.Config.Skies)
local StarDjs = require(Shared.Config.StarDjs)
local T = require(script.Parent.TestUtil)

local function itemIndex(locationId: string, itemId: string): number?
	for index, item in Items[locationId] do
		if item.id == itemId then
			return index
		end
	end
	return nil
end

return {
	["every floor has items, a room, a host, pacing and an outside"] = function()
		local seen = {}
		for _, location in Locations do
			local id = location.id
			T.truthy(not seen[id], "unique location " .. id)
			seen[id] = true
			T.truthy(Items[id] and #Items[id] > 0, "items for " .. id)
			T.truthy(Blockouts[id], "a blockout for " .. id)
			T.truthy(Goals[id], "a host for " .. id)
			T.truthy(Balance.Pricing.locations[id], "pacing for " .. id)
			T.truthy(Floors[id], "an inside and outside look for " .. id)
			T.truthy(#location.lights > 0 and location.lights[1] == location.colour, "lights start with the colour")
			T.truthy(location.guests.min <= location.guests.max, "guest range")
			T.truthy(#location.events > 0, "at least one event")
			T.truthy(location.sky == nil or Skies[location.sky] ~= nil, "a real look for " .. id)
		end
	end,

	["item ids are unique and carry their location's prefix"] = function()
		local seen = {}
		for _, location in Locations do
			for _, item in Items[location.id] do
				T.truthy(not seen[item.id], "unique item " .. item.id)
				seen[item.id] = true
				T.equal(string.sub(item.id, 1, #location.id + 1), location.id .. "_", item.id)
				T.equal(item.feature ~= nil, item.kind == "feature", "features say what they switch on: " .. item.id)
			end
		end
	end,

	["an item only replaces an earlier one of its own location"] = function()
		for _, location in Locations do
			for index, item in Items[location.id] do
				if item.replaces then
					local replaced = itemIndex(location.id, item.replaces)
					T.truthy(replaced and replaced < index, item.id .. " replaces " .. item.replaces)
				end
			end
		end
	end,

	["every item has parts in its location's room"] = function()
		for _, location in Locations do
			local blockout = Blockouts[location.id]
			for _, item in Items[location.id] do
				local specs = blockout.items[item.id]
				T.truthy(specs and #specs > 0, "parts for " .. item.id)
			end
			for itemId in blockout.items do
				T.truthy(itemIndex(location.id, itemId), "a blockout entry for a real item: " .. itemId)
			end
		end
	end,

	["the decks are each location's free first item, and the speaker is a real item"] = function()
		for _, location in Locations do
			local blockout = Blockouts[location.id]
			T.equal(blockout.decks.itemId, Items[location.id][1].id, location.id)
			if blockout.speakerItem then
				T.truthy(itemIndex(location.id, blockout.speakerItem), "speaker item of " .. location.id)
			end
			T.truthy(#blockout.guests.spots >= math.min(location.guests.max, Balance.Guests.renderBudget), location.id)
		end
	end,

	["people stand in the open: guests, the VIP, the DJ, the photographer, the buttons and the front desk"] = function()
		-- Whether a person standing with their feet at `spot` would be inside a solid part.
		local function blocked(blockout: any, spot: Vector3): string?
			local function check(specs: { any }, where: string): string?
				for _, spec in specs do
					if spec.collide == false or spec.terrain then
						continue
					end
					local half = spec.size / 2
					for _, height in { 1, 3 } do -- knees and chest
						local offset = spot + Vector3.new(0, height, 0) - spec.offset
						if
							math.abs(offset.X) < half.X
							and math.abs(offset.Y) < half.Y
							and math.abs(offset.Z) < half.Z
						then
							return where
						end
					end
				end
				return nil
			end
			local found = check(blockout.shell, "the room")
			for itemId, specs in blockout.items do
				found = found or check(specs, itemId)
			end
			return found
		end
		for _, location in Locations do
			local blockout = Blockouts[location.id]
			local decks = blockout.decks
			local floor = blockout.guests.spots[1].Y
			local spots: { [string]: Vector3 } = {
				entrance = blockout.guests.entrance,
				["DJ stand"] = decks.stand,
			}
			for index, spot in blockout.guests.spots do
				spots["guest " .. index] = spot
			end
			-- The fixtures: a player stands on each button and the spawn, and works the front desk from its room side.
			local layout = PlotSpace.layout(location.id)
			for index, slot in layout.buttonSlots do
				spots["button " .. index] = slot
			end
			spots.spawn = layout.spawn
			local desk = layout.door
			if desk then
				spots["front desk"] = Vector3.new(desk.prompt.X, 0.2, desk.prompt.Z)
			end
			local door = layout.door
			if door then
				for index = 1, Balance.Door.maxQueue do
					spots["queue " .. index] = door.queue + door.step * (index - 1)
				end
			end
			if table.find(location.events, "photographer") then
				local towards = decks.cameraLookAt - decks.stand
				local ahead = decks.stand + Vector3.new(towards.X, 0, towards.Z).Unit * 6
				spots.photographer = decks.photographer or Vector3.new(ahead.X, floor, ahead.Z)
			end
			for name, spot in spots do
				local inside = blocked(blockout, spot)
				T.truthy(inside == nil, string.format("%s: %s stands inside %s", location.id, name, tostring(inside)))
			end
		end
	end,

	["two prompts on the same key never share a spot: the front desk stays away from the elevator"] = function()
		-- Roblox shows one prompt per key at a time (OnePerButton), so a player in range of both only gets one.
		local ELEVATOR_RANGE = 9 -- World/PlotView doorway()
		local PANEL_HEIGHT = 4.2 -- the elevator prompt's panel centre above the door's foot (World/PlotView doorway())
		for _, location in Locations do
			local layout = PlotSpace.layout(location.id)
			local door, exit = layout.door, layout.exit
			T.truthy(door ~= nil and exit ~= nil, location.id)
			local panel = (exit :: CFrame) * CFrame.new(0, PANEL_HEIGHT, 0)
			local apart = ((door :: any).prompt - panel.Position).Magnitude
			T.truthy(
				apart > Balance.FrontDesk.promptRange + ELEVATOR_RANGE,
				string.format("%s: desk prompt %.1f studs from the elevator's", location.id, apart)
			)
			-- Arriving from the elevator, the desk's prompts are out of reach, so E rides down.
			local arrive = Vector3.new(layout.spawn.X, (door :: any).prompt.Y, layout.spawn.Z)
			T.truthy(((door :: any).prompt - arrive).Magnitude > Balance.FrontDesk.promptRange, location.id)
		end
	end,

	["the front desk stands clear of the walls and every item"] = function()
		for _, location in Locations do
			local blockout = Blockouts[location.id]
			local door = PlotSpace.layout(location.id).door
			T.truthy(door ~= nil, location.id)
			if not door then
				continue
			end
			local centre = door.stand + Vector3.new(0, door.desk.Y / 2 + 0.2, 0)
			local half = door.desk / 2
			local function overlaps(specs: { any }): boolean
				for _, spec in specs do
					if spec.collide == false or spec.terrain then
						continue
					end
					local reach = spec.size / 2 + half
					local offset = spec.offset - centre
					if
						math.abs(offset.X) < reach.X
						and math.abs(offset.Y) < reach.Y
						and math.abs(offset.Z) < reach.Z
					then
						return true
					end
				end
				return false
			end
			-- The floor slab is under the desk, not in it: skip parts whose top is at or below the floor.
			local shell = {}
			for _, spec in blockout.shell do
				if spec.offset.Y + spec.size.Y / 2 > 0.25 then
					table.insert(shell, spec)
				end
			end
			T.truthy(not overlaps(shell), location.id .. ": the desk is in the room's walls")
			for itemId, specs in blockout.items do
				T.truthy(not overlaps(specs), location.id .. ": the desk is in " .. itemId)
			end
		end
	end,

	["a location's own layout has a slot for every visible button"] = function()
		for _, location in Locations do
			local layout = Blockouts[location.id].layout
			if layout then
				T.truthy(#layout.buttonSlots >= Balance.Buttons.visible, location.id)
			end
			T.truthy(layout ~= nil and layout.exit ~= nil, "every floor has an elevator door: " .. location.id)
		end
	end,

	["each star DJ is unlocked by a real location and costs more than the last"] = function()
		local seen, lastPrice, lastOrder = {}, 0, 0
		for _, dj in StarDjs do
			T.truthy(not seen[dj.id], "unique DJ " .. dj.id)
			seen[dj.id] = true
			local order = nil
			for index, location in Locations do
				if location.id == dj.location then
					order = index
				end
			end
			T.truthy(order, dj.id .. " unlocks at a real location")
			T.truthy((order :: number) >= lastOrder, "listed in unlock order")
			T.truthy(dj.price > lastPrice and dj.multiplier > 1, dj.id)
			lastPrice, lastOrder = dj.price, order :: number
		end
	end,

	["every location with a booking board unlocks a DJ by then"] = function()
		for index, location in Locations do
			local hasBoard = false
			for _, item in Items[location.id] do
				hasBoard = hasBoard or item.feature == "booking"
			end
			if hasBoard then
				local any = false
				for _, dj in StarDjs do
					for earlier = 1, index do
						any = any or Locations[earlier].id == dj.location
					end
				end
				T.truthy(any, location.id)
			end
		end
	end,

	["there are 20 guests, each with a hair and a shirt no other guest wears"] = function()
		T.equal(#Guests.outfits, 20)
		local hairs, shirts = {}, {}
		for _, outfit in Guests.outfits do
			T.truthy(not hairs[outfit.hair], "hair worn twice: " .. outfit.name)
			T.truthy(not shirts[outfit.shirt], "shirt worn twice: " .. outfit.name)
			hairs[outfit.hair] = true
			shirts[outfit.shirt] = true
		end
	end,

	["every guest's look is in range and every club shirt exists"] = function()
		for _, outfit in Guests.outfits do
			T.truthy(Guests.skins[outfit.skin] ~= nil, "skin " .. outfit.name)
			T.truthy(outfit.height >= 0.9 and outfit.height <= 1.05, "height " .. outfit.name)
			T.truthy(outfit.width >= 0.8 and outfit.width <= 1, "width " .. outfit.name)
			T.truthy(outfit.bodyType >= 0 and outfit.bodyType <= 0.3, "body type " .. outfit.name)
			T.truthy(outfit.proportion >= 0 and outfit.proportion <= 1, "proportion " .. outfit.name)
			if typeof(outfit.shirt) == "string" then
				T.truthy((Guests.clubShirts[outfit.shirt] or 0) > 0, "club shirt uploaded: " .. outfit.shirt)
			end
		end
	end,

	["every floor has seats inside the room, clear of the dance floor, and a counter with a place for the bartender"] = function()
		for _, location in Locations do
			local blockout = Blockouts[location.id]
			local size = PlotSpace.size(location.id)
			T.truthy(blockout.loungeItem ~= nil, location.id .. " has a lounge")
			local seats = Seats.fromSpecs(blockout.items[blockout.loungeItem or ""] or {}, Balance.Guests.seatWidth)
			T.truthy(#seats >= 3, location.id .. " has seats")
			T.truthy(blockout.bar ~= nil, location.id .. " has a counter")
			for index, cframe in seats do
				local seat = cframe.Position
				for other = index + 1, #seats do
					local b = seats[other].Position
					local gap = Vector3.new(seat.X - b.X, 0, seat.Z - b.Z).Magnitude
					T.truthy(gap >= Balance.Guests.seatWidth - 1e-3, location.id .. " two seated guests clip")
				end
				T.truthy(math.abs(seat.X) < size.X / 2 and math.abs(seat.Z) < size.Z / 2, location.id .. " seat inside")
				for _, spot in blockout.guests.spots do
					local gap = Vector3.new(seat.X - spot.X, 0, seat.Z - spot.Z).Magnitude
					T.truthy(gap > 2, location.id .. " seat on the dance floor")
				end
			end
			local bar = blockout.bar
			if bar then
				T.truthy(math.abs(bar.bartender.Z) < size.Z / 2, location.id .. " bartender inside")
			end
		end
	end,
}
