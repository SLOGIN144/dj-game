--!strict
-- Every floor's blockout, by floor id, built by the room kit (FloorKit) from each floor's theme
-- (Floors) and its items (Config/Items).

local Floors = require(script.Floors)
local FloorKit = require(script.FloorKit)
local Items = require(script.Parent.Items)
local Locations = require(script.Parent.Locations)
local Types = require(script.Parent.Parent.Types)

local Blockouts: { [string]: Types.Blockout } = {}

for _, location in Locations do
	local floor = Floors[location.id]
	assert(floor, "no theme for floor " .. location.id)
	Blockouts[location.id] = FloorKit.build(
		location.id,
		location.name,
		floor.room,
		location.colour,
		location.lights[2] or location.colour,
		Items[location.id]
	)
end

return Blockouts
