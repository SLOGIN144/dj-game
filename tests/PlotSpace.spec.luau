--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Blockouts = require(Shared.Config.Blockouts)
local Locations = require(Shared.Config.Locations)
local PlotLayout = require(Shared.Config.PlotLayout)
local PlotSpace = require(Shared.Util.PlotSpace)
local T = require(script.Parent.TestUtil)

local TOWER = PlotLayout.tower

return {
	["floors are numbered from the bottom, in the order of Config/Locations"] = function()
		T.equal(PlotSpace.floorNumber("frat"), 1)
		T.equal(PlotSpace.floorNumber(Locations[#Locations].id), #Locations)
		T.equal(PlotSpace.floorNumber("dorm"), nil, "the old dorm is gone")
	end,

	["each floor stands one floor height above the last, over the tower's footprint"] = function()
		local plot = CFrame.new(10, 0.5, -20) * CFrame.Angles(0, math.rad(60), 0)
		local first = PlotSpace.floorOrigin(plot, 1)
		local third = PlotSpace.floorOrigin(plot, 3)
		T.near((third.Position - first.Position).Magnitude, 2 * TOWER.floorHeight, 1e-6)
		local local1 = plot:PointToObjectSpace(first.Position)
		T.near(local1.Y, 0, 1e-6)
		T.near(local1.Z, TOWER.centreZ, 1e-6)
	end,

	["every floor's room fits inside the tower and leaves room for the floor above"] = function()
		for _, location in Locations do
			for _, spec in Blockouts[location.id].shell do
				local top = spec.offset.Y + spec.size.Y / 2
				T.truthy(top <= TOWER.floorHeight, location.id .. ": the room is lower than a floor")
				T.truthy(
					math.abs(spec.offset.X) + spec.size.X / 2 < TOWER.width / 2 + 0.01,
					location.id .. " fits in width"
				)
				T.truthy(
					math.abs(spec.offset.Z) + spec.size.Z / 2 < TOWER.depth / 2 + 0.01,
					location.id .. " fits in depth"
				)
			end
		end
	end,

	["the elevator stands beside the tower, on the plot"] = function()
		local e = PlotLayout.elevator
		T.truthy(e.centre.X - e.size.X / 2 >= TOWER.width / 2, "outside the tower")
		T.truthy(e.centre.X + e.size.X / 2 <= PlotLayout.size.X / 2, "on the plot")
		local front = TOWER.centreZ - TOWER.depth / 2
		T.truthy(e.centre.Z - e.size.Z / 2 >= front - 0.01, "its door is level with or behind the tower's front")
	end,

	["a floor covers the tower's footprint"] = function()
		local size = PlotSpace.size("frat")
		T.equal(size.X, TOWER.width)
		T.equal(size.Z, TOWER.depth)
	end,
}
