--!strict
-- Where a plot's floors are. From outside, floors stack up the plot's tower on the plaza
-- (Config/PlotLayout.tower), the newest on top (`floorOrigin`). The floor you play on is always the
-- newest, and its room is an interior of its own, far from the plaza (`interiorOrigin`), so it can be
-- bigger than the tower looks. The server mirrors the room's origin on the plot as its "SpaceOrigin"
-- attribute. Everything that places or looks for a floor's things (the room, the register, guests,
-- decks, lights) goes through here.

local Blockouts = require(script.Parent.Parent.Config.Blockouts)
local Floors = require(script.Parent.Parent.Config.Blockouts.Floors)
local Locations = require(script.Parent.Parent.Config.Locations)
local PlotArea = require(script.Parent.PlotArea)
local PlotLayout = require(script.Parent.Parent.Config.PlotLayout)
local Types = require(script.Parent.Parent.Types)

local PlotSpace = {}

local TOWER = PlotLayout.tower

-- Where the buttons, the register, the arrival spot and the elevator door go, relative to a floor's origin.
export type Layout = {
	buttonSlots: { Vector3 },
	register: Vector3,
	spawn: Vector3,
	exit: CFrame?,
	door: { stand: Vector3, desk: Vector3, prompt: Vector3, queue: Vector3, step: Vector3 }?,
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

-- Where floor `number` shows on the outside of a plot's tower, for a plot whose own origin is
-- `plotOrigin`: the centre of the tower's footprint at that floor's level.
function PlotSpace.floorOrigin(plotOrigin: CFrame, number: number): CFrame
	return plotOrigin * CFrame.new(0, (number - 1) * TOWER.floorHeight, TOWER.centreZ)
end

-- Where the room of the plot with this index is built: far from the plaza, one beside the other.
function PlotSpace.interiorOrigin(plotIndex: number): CFrame
	local interiors = PlotLayout.interiors
	return CFrame.new(interiors.start + interiors.spacing * (plotIndex - 1))
end

local function plotIndex(plot: Model): number
	local index = plot:GetAttribute("PlotIndex")
	return if typeof(index) == "number" then index else 1
end

-- The origin of the plot's current room.
function PlotSpace.origin(plot: Model): CFrame
	local origin = plot:GetAttribute("SpaceOrigin")
	return if typeof(origin) == "CFrame" then origin else PlotSpace.interiorOrigin(plotIndex(plot))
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

-- The room a floor has inside: width (X), wall height (Y) and depth (Z).
function PlotSpace.size(locationId: string?): Vector3
	local floor = if locationId then Floors[locationId] else nil
	return if floor then floor.room.size else Vector3.new(TOWER.width, TOWER.floorHeight, TOWER.depth)
end

-- Studs from `position` to the plot's current room: 0 inside it.
function PlotSpace.distance(plot: Model, position: Vector3): number
	local origin = PlotSpace.origin(plot)
	local size = PlotSpace.size(PlotSpace.locationId(plot))
	local flat = PlotArea.distance(origin, position, size)
	local height = origin:PointToObjectSpace(position).Y
	local reach = size.Y + 4
	local vertical = if height < -1 then -1 - height elseif height > reach then height - reach else 0
	return math.sqrt(flat * flat + vertical * vertical)
end

function PlotSpace.contains(plot: Model, position: Vector3): boolean
	return PlotSpace.distance(plot, position) <= 0
end

-- Studs to the nearest place the plot's mix is heard: its room, or the plot on the plaza (the
-- tower's base), so people walking past hear the party upstairs.
function PlotSpace.hearingDistance(plot: Model, position: Vector3): number
	return math.min(PlotSpace.distance(plot, position), PlotArea.distance(plot:GetPivot(), position))
end

return PlotSpace
