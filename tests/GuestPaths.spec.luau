--!strict
-- The guests' routes through every floor's room (Util/GuestPaths) on the real layouts of Config/Blockouts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Blockouts = require(Shared.Config.Blockouts)
local GuestPaths = require(Shared.Util.GuestPaths)
local Locations = require(Shared.Config.Locations)
local Balance = require(Shared.Config.Balance)
local T = require(script.Parent.TestUtil)

-- Every point a route passes, a stud apart.
local function samples(route: GuestPaths.Route): { Vector3 }
	local points = {}
	local length = GuestPaths.length(route)
	for distance = 0, length, 1 do
		table.insert(points, (GuestPaths.at(route, distance)))
	end
	return points
end

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

return {
	["a route is walked leg by leg and ends at its last point"] = function()
		local route = { Vector3.zero, Vector3.new(4, 0, 0), Vector3.new(4, 0, 3) }
		T.near(GuestPaths.length(route), 7)
		local at, facing = GuestPaths.at(route, 2)
		T.near(at.X, 2)
		T.near(facing.X, 1)
		at, facing = GuestPaths.at(route, 5)
		T.near(at.Z, 1)
		T.near(facing.Z, 1)
		at = GuestPaths.at(route, 100)
		T.near(at.Z, 3, nil, "past the end")
	end,

	["on every floor the routes start and end where the guests are, and never cut through the door stand"] = function()
		for _, location in Locations do
			local blockout = Blockouts[location.id]
			local door = blockout.layout and blockout.layout.door
			T.truthy(door ~= nil, location.id)
			if not door then
				continue
			end
			local entrance = blockout.guests.entrance
			local spot = blockout.guests.spots[1]
			local routes = {
				arrive = GuestPaths.arrive(entrance, door, Balance.Door.maxQueue),
				letIn = GuestPaths.letIn(door, GuestPaths.queueSpot(door, 1), spot),
				home = GuestPaths.home(entrance, door, spot),
				walkOut = GuestPaths.walkOut(entrance, GuestPaths.queueSpot(door, 3)),
			}
			T.near(flat(routes.arrive[#routes.arrive], GuestPaths.queueSpot(door, Balance.Door.maxQueue)), 0)
			T.near(flat(routes.letIn[#routes.letIn], spot), 0)
			T.near(flat(routes.home[#routes.home], entrance), 0)
			for name, route in routes do
				for _, point in samples(route) do
					T.truthy(flat(point, door.stand) > 1.5, location.id .. " " .. name .. " walks through the stand")
					T.near(point.Y, entrance.Y, 1e-3, location.id .. " " .. name .. " leaves the floor")
				end
			end
		end
	end,
}
