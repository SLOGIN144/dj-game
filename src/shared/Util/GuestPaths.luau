--!strict
-- Where the guests walk in a floor's room (docs/superpowers/specs/2026-11-08-living-guests-design.md), in plot
-- space. No PathfindingService (vault: movement without pathfinding): the rooms are open and every floor has the
-- same few points from Config/Blockouts/FloorKit, so a route is a short list of straight legs between them.
--
--   arrive   the elevator door  -> along the front wall -> their place in the queue
--   letIn    the queue's head   -> past the door stand  -> their spot on the dance floor
--   home     the dance floor    -> in front of the stand -> the elevator door
--   walkOut  their queue place  -> along the front wall -> the elevator door (a guest who gave up)

local GuestPaths = {}

export type Door = { stand: Vector3, queue: Vector3, step: Vector3 }
export type Route = { Vector3 }

local AROUND_STAND = 3.5 -- studs to the side of the door stand a guest passes it

-- Where the guest in queue place `index` (1 = first) stands.
function GuestPaths.queueSpot(door: Door, index: number): Vector3
	return door.queue + door.step * (index - 1)
end

-- A point beside the door stand, on the room side of the queue, at floor height `y`.
local function pastStand(door: Door, y: number): Vector3
	return Vector3.new(door.stand.X + AROUND_STAND, y, door.stand.Z)
end

function GuestPaths.arrive(entrance: Vector3, door: Door, index: number): Route
	local spot = GuestPaths.queueSpot(door, index)
	return { entrance, Vector3.new(entrance.X, spot.Y, spot.Z), spot }
end

function GuestPaths.letIn(door: Door, from: Vector3, spot: Vector3): Route
	return { from, pastStand(door, from.Y), spot }
end

function GuestPaths.home(entrance: Vector3, door: Door, from: Vector3): Route
	return { from, Vector3.new(entrance.X, from.Y, door.stand.Z), entrance }
end

function GuestPaths.walkOut(entrance: Vector3, from: Vector3): Route
	return { from, Vector3.new(entrance.X, from.Y, from.Z), entrance }
end

-- The length of a route in studs.
function GuestPaths.length(route: Route): number
	local total = 0
	for index = 2, #route do
		total += (route[index] - route[index - 1]).Magnitude
	end
	return total
end

-- Where a guest is after walking `distance` studs along the route, and the way they face (flat, never zero
-- unless the route is a single point). Past the end they stand at its last point.
function GuestPaths.at(route: Route, distance: number): (Vector3, Vector3)
	local left = math.max(0, distance)
	local facing = Vector3.zAxis
	for index = 2, #route do
		local from, to = route[index - 1], route[index]
		local leg = to - from
		local flat = Vector3.new(leg.X, 0, leg.Z)
		if flat.Magnitude > 1e-3 then
			facing = flat.Unit
		end
		local length = leg.Magnitude
		if left <= length and length > 0 then
			return from + leg * (left / length), facing
		end
		left -= length
	end
	return route[#route], facing
end

return GuestPaths
