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

	["rooms grow floor by floor, and two plots' rooms never overlap"] = function()
		local last = 0
		local biggest = 0
		for _, location in Locations do
			local size = PlotSpace.size(location.id)
			T.truthy(size.X * size.Z >= last, location.id .. " is at least as big as the floor below")
			last = size.X * size.Z
			biggest = math.max(biggest, size.X, size.Z)
		end
		local first = PlotSpace.interiorOrigin(1).Position
		local second = PlotSpace.interiorOrigin(2).Position
		T.truthy((second - first).Magnitude > biggest + 20, "interiors are far enough apart")
		T.truthy(first.Magnitude > PlotLayout.plaza.ringRadius + 1000, "interiors are out of the plaza's sight")
	end,

	["every floor's room fits its own size"] = function()
		for _, location in Locations do
			local size = PlotSpace.size(location.id)
			for _, spec in Blockouts[location.id].shell do
				T.truthy(
					math.abs(spec.offset.X) + spec.size.X / 2 <= size.X / 2 + 1.01,
					location.id .. " fits in width"
				)
				T.truthy(
					math.abs(spec.offset.Z) + spec.size.Z / 2 <= size.Z / 2 + 1.01,
					location.id .. " fits in depth"
				)
				T.truthy(spec.offset.Y + spec.size.Y / 2 <= size.Y + 1.01, location.id .. " fits under its roof")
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

	["a free plot covers the tower's footprint"] = function()
		local size = PlotSpace.size(nil)
		T.equal(size.X, TOWER.width)
		T.equal(size.Z, TOWER.depth)
	end,
}
