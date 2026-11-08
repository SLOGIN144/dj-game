--!strict
-- Where guests sit on a floor's lounge (docs/superpowers/specs/2026-11-08-living-guests-design.md): read from the
-- model that's really there, so a guest sits on a cushion and never inside the next guest. An imported lounge names
-- its cushions "Seat<key>__<material>" and each one's backrest "Back<key>__<material>" (art pipeline): the backrest
-- says which way the seat faces. Cushions side by side in one row (the frat club's three-part couch) make one bench;
-- each bench seats as many guests as fit `width` apart, centred, and a lone seat (a garage tyre) seats one.
--
-- Seats come out as CFrames on the seat's top, looking the way a sitter faces, in the space of the parts given,
-- ordered by position so every client numbers them alike.

local Seats = {}

export type Part = { name: string, cframe: CFrame, size: Vector3 }

local SAME_ROW = 0.6 -- studs off one line, in the facing direction, two cushions may be and still make one bench
local TOUCHING = 1 -- studs of gap between two cushions that still make one bench

local function key(name: string, prefix: string): string?
	local found = string.match(name, "^" .. prefix .. "(.-)__") or string.match(name, "^" .. prefix .. "(.+)$")
	return found
end

-- Half the part's extent along a world direction (an oriented box, measured along `axis`).
local function halfExtent(part: Part, axis: Vector3): number
	local cf = part.cframe
	return (
		math.abs(cf.RightVector:Dot(axis)) * part.size.X
		+ math.abs(cf.UpVector:Dot(axis)) * part.size.Y
		+ math.abs(cf.LookVector:Dot(axis)) * part.size.Z
	) / 2
end

type Bench = { facing: Vector3, along: Vector3, line: Vector3, from: number, to: number, top: number }

function Seats.fromParts(parts: { Part }, width: number): { CFrame }
	local backs: { [string]: Vector3 } = {}
	for _, part in parts do
		local k = key(part.name, "Back")
		if k then
			backs[k] = part.cframe.Position
		end
	end

	local benches: { Bench } = {}
	for _, part in parts do
		local k = key(part.name, "Seat")
		local back = if k then backs[k] else nil
		if not back then
			continue
		end
		local centre = part.cframe.Position
		local away = Vector3.new(centre.X - back.X, 0, centre.Z - back.Z)
		if away.Magnitude < 1e-3 then
			continue
		end
		local facing = away.Unit
		local along = Vector3.new(facing.Z, 0, -facing.X) -- up x facing: the seat's sideways axis
		local half = halfExtent(part, along)
		local top = centre.Y + halfExtent(part, Vector3.yAxis)
		local middle = centre:Dot(along)
		local joined = false
		for _, bench in benches do
			local sameWay = bench.facing:Dot(facing) > 0.99
			local sameRow = math.abs((centre - bench.line):Dot(facing)) < SAME_ROW
			local touches = middle - half <= bench.to + TOUCHING and middle + half >= bench.from - TOUCHING
			if sameWay and sameRow and touches then
				bench.from = math.min(bench.from, middle - half)
				bench.to = math.max(bench.to, middle + half)
				bench.top = math.max(bench.top, top)
				joined = true
				break
			end
		end
		if not joined then
			table.insert(benches, {
				facing = facing,
				along = along,
				line = Vector3.new(centre.X, 0, centre.Z),
				from = middle - half,
				to = middle + half,
				top = top,
			})
		end
	end

	local seats: { CFrame } = {}
	for _, bench in benches do
		local length = bench.to - bench.from
		local count = math.max(1, math.floor(length / width))
		local spacing = length / count
		-- The bench's line, without its position along `along`, so a seat is line + along * its distance.
		local base = bench.line - bench.along * bench.line:Dot(bench.along)
		for index = 1, count do
			local distance = bench.from + spacing * (index - 0.5)
			local point = base + bench.along * distance
			local at = Vector3.new(point.X, bench.top, point.Z)
			table.insert(seats, CFrame.lookAt(at, at + bench.facing))
		end
	end
	table.sort(seats, function(a, b)
		local p, q = a.Position, b.Position
		if math.abs(p.X - q.X) > 1e-3 then
			return p.X < q.X
		end
		return p.Z < q.Z
	end)
	return seats
end

-- The seats of a blockout item (Config/Blockouts): its parts named Seat/Back, placed by their specs.
function Seats.fromSpecs(
	specs: { { name: string?, offset: Vector3, size: Vector3, rotation: Vector3? } },
	width: number
): { CFrame }
	local parts: { Part } = {}
	for _, spec in specs do
		local name = spec.name
		if name then
			local r = spec.rotation or Vector3.zero
			local cframe = CFrame.new(spec.offset) * CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
			table.insert(parts, { name = name, cframe = cframe, size = spec.size })
		end
	end
	return Seats.fromParts(parts, width)
end

return Seats
