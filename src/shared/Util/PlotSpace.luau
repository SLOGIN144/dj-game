--!strict
-- Where a plot's current floor is: floors stack up the plot's tower (Config/PlotLayout.tower), the
-- newest one on top, and the floor you play on is always the newest. The server mirrors the current
-- floor's origin on the plot as its "SpaceOrigin" attribute. Everything that places or looks for a
-- floor's things (the room, the register, guests, decks, lights) goes through here.

local Blockouts = require(script.Parent.Parent.Config.Blockouts)
local Locations = require(script.Parent.Parent.Config.Locations)
local PlotArea = require(script.Parent.PlotArea)
local PlotLayout = require(script.Parent.Parent.Config.PlotLayout)
local Types = require(script.Parent.Parent.Types)

local PlotSpace = {}

local TOWER = PlotLayout.tower
-- How far above a floor's surface still counts as "on the floor": its walls and a jump.
local FLOOR_REACH = TOWER.wallHeight + 4

-- Where the buttons, the register, the arrival spot and the elevator door go, relative to a floor's origin.
export type Layout = {
	buttonSlots: { Vector3 },
	register: Vector3,
	spawn: Vector3,
	exit: CFrame?,
}

function PlotSpace.location(locationId: string?): Types.Location?
	for _, location in Locations do
		if location.id == locationId then
			return location
		end
	end
	return nil
end

-- The floor's number, from 1 at the bottom, or nil for an unknown id.
function PlotSpace.floorNumber(locationId: string?): number?
	for index, location in Locations do
		if location.id == locationId then
			return index
		end
	end
	return nil
end

-- The plot's current floor, or nil while the plot is free.
function PlotSpace.locationId(plot: Model): string?
	local id = plot:GetAttribute("LocationId")
	return if typeof(id) == "string" then id else nil
end

-- The origin of floor `number` on a plot whose own origin is `plotOrigin`: the centre of the
-- tower's footprint at that floor's level.
function PlotSpace.floorOrigin(plotOrigin: CFrame, number: number): CFrame
	return plotOrigin * CFrame.new(0, (number - 1) * TOWER.floorHeight, TOWER.centreZ)
end

-- The origin of the plot's current floor (or of the first floor while the plot is free).
function PlotSpace.origin(plot: Model): CFrame
	local origin = plot:GetAttribute("SpaceOrigin")
	return if typeof(origin) == "CFrame" then origin else PlotSpace.floorOrigin(plot:GetPivot(), 1)
end

function PlotSpace.layout(locationId: string?): Layout
	local blockout = if locationId then Blockouts[locationId] else nil
	if blockout and blockout.layout then
		return blockout.layout
	end
	return {
		buttonSlots = PlotLayout.buttonSlots,
		register = PlotLayout.register,
		spawn = Vector3.zero,
	}
end

-- The footprint (X by Z) a floor covers around its origin: the tower's.
function PlotSpace.size(_locationId: string?): Vector3
	return Vector3.new(TOWER.width, TOWER.floorHeight, TOWER.depth)
end

-- Studs from `position` to the plot's current floor: 0 inside it. Below the floor or far above it
-- counts as outside, so the plaza under a tall tower isn't "on" its top floor.
function PlotSpace.distance(plot: Model, position: Vector3): number
	local origin = PlotSpace.origin(plot)
	local flat = PlotArea.distance(origin, position, PlotSpace.size(nil))
	local height = origin:PointToObjectSpace(position).Y
	local vertical = if height < -1 then -1 - height elseif height > FLOOR_REACH then height - FLOOR_REACH else 0
	return math.sqrt(flat * flat + vertical * vertical)
end

function PlotSpace.contains(plot: Model, position: Vector3): boolean
	return PlotSpace.distance(plot, position) <= 0
end

-- Studs to the nearest place the plot's mix is heard: its current floor, or the plot on the plaza
-- (the tower's base), so people walking past hear the party upstairs.
function PlotSpace.hearingDistance(plot: Model, position: Vector3): number
	return math.min(PlotSpace.distance(plot, position), PlotArea.distance(plot:GetPivot(), position))
end

return PlotSpace
