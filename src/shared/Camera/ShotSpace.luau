--!strict
-- Where the camera director's shots (Config/Shots) are in a floor's room: the anchors from the floor's blockout
-- (where the DJ stands, the dance floor) and its size (the corners), each shot's points in room space, and where a
-- shot's camera is and what it looks at a share of the way through it. Pure: Controllers/CameraDirector puts the
-- result in the world with the room's origin (Util/PlotSpace), and tests/ShotPlan.spec checks every shot stays
-- inside every room.

local Blockouts = require(script.Parent.Parent.Config.Blockouts)
local Floors = require(script.Parent.Parent.Config.Blockouts.Floors)
local Shots = require(script.Parent.Parent.Config.Shots)

local ShotSpace = {}

-- A shot with its points in room space.
export type Placed = { shot: Shots.Shot, from: Vector3, to: Vector3, look: Vector3 }

local TOP = 0.2 -- the floor's surface (Config/Blockouts/FloorKit)
local HEAD = 4.6 -- the DJ's head above where they stand (an R15 character is about 5 tall)
local DECKS = Vector3.new(0, 4.3, -2.4) -- the decks' tops from the DJ's stand: the booth is 2.6 in front, 3.9 high
local CHEST = 3 -- a guest's chest above the dance floor

-- Half the room's width, its ceiling's height and half its depth, inside the walls.
function ShotSpace.room(locationId: string): Vector3?
	local floor = Floors[locationId]
	if not floor then
		return nil
	end
	local size = floor.room.size
	return Vector3.new(size.X / 2, TOP + size.Y, size.Z / 2)
end

function ShotSpace.anchors(locationId: string): { [Shots.Anchor]: Vector3 }?
	local blockout = Blockouts[locationId]
	local room = ShotSpace.room(locationId)
	if not blockout or not room then
		return nil
	end
	local stand = blockout.decks.stand
	local sum = Vector3.zero
	for _, spot in blockout.guests.spots do
		sum += spot
	end
	local floor = if #blockout.guests.spots > 0 then sum / #blockout.guests.spots else Vector3.new(0, TOP, 0)
	return {
		dj = stand + Vector3.new(0, HEAD, 0),
		hands = stand + DECKS,
		floor = floor + Vector3.new(0, CHEST, 0),
		frontLeft = Vector3.new(-room.X, TOP, -room.Z),
		frontRight = Vector3.new(room.X, TOP, -room.Z),
	}
end

-- The floor's shots (its own list, else the fallback) in room space.
function ShotSpace.placed(locationId: string): { Placed }
	local anchors = ShotSpace.anchors(locationId)
	if not anchors then
		return {}
	end
	local function point(p: Shots.Point): Vector3
		return anchors[p.at] + p.offset
	end
	local result = {}
	for _, shot in Shots.floors[locationId] or Shots.fallback do
		local from = point(shot.from)
		table.insert(result, {
			shot = shot,
			from = from,
			to = if shot.to then point(shot.to) else from,
			look = point(shot.look),
		})
	end
	return result
end

-- The share of a shot's move done at `alpha` (0..1 of its time): eased in and out, except the push before the
-- drop, which speeds up into it.
local function eased(kind: Shots.Kind, alpha: number): number
	local t = math.clamp(alpha, 0, 1)
	if kind == "push" then
		return t * t
	end
	return t * t * (3 - 2 * t)
end

-- Where the shot's camera is and what it looks at, `alpha` (0..1) of the way through the shot, in room space.
function ShotSpace.pose(placed: Placed, alpha: number): (Vector3, Vector3)
	local shot = placed.shot
	local t = eased(shot.kind, alpha)
	if shot.orbit then
		local turn = CFrame.Angles(0, math.rad(shot.orbit * t), 0) -- a pure turn: times a vector, it turns it
		return placed.look + turn * (placed.from - placed.look), placed.look
	end
	return placed.from:Lerp(placed.to, t), placed.look
end

return ShotSpace
