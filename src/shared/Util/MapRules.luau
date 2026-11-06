--!strict
-- Works out where a player can get to on a map, from the real movement numbers: how far a jump
-- carries, which spots are reachable from a start, and which of those you can't get back from.
-- Pure: it takes plain tables, so it's tested without Roblox. World/MapChecker turns the live
-- world into these tables. The rules are the map section of docs/roblox-ai-workflow.md.

local MapRules = {}

export type Move = {
	walkSpeed: number, -- studs per second
	jumpHeight: number, -- studs
	gravity: number, -- studs per second squared
	safety: number, -- share of the perfect jump a normal player manages, 0 to 1
}

-- One spot a player fits on, in a grid of columns.
export type Cell = { gx: number, gz: number, y: number, name: string }

-- Whether nothing solid stands between two cells. Optional, and allowed to yield.
export type Clear = (a: Cell, b: Cell) -> boolean

export type Reach = {
	reached: { [number]: boolean }, -- cells you can get to from a start
	canReturn: { [number]: boolean }, -- cells a start can be reached from
	maxDrop: number, -- the highest drop between two connected cells
}

-- Seconds in the air on a jump that lands `rise` studs higher (negative for lower), or nil if a
-- jump doesn't get that high.
function MapRules.airTime(move: Move, rise: number): number?
	local launch = 2 * move.gravity * move.jumpHeight
	local left = launch - 2 * move.gravity * rise
	if left < 0 then
		return nil
	end
	return (math.sqrt(launch) + math.sqrt(left)) / move.gravity
end

-- How far a perfect jump carries when it lands at the height it left from.
function MapRules.jumpReach(move: Move): number
	return move.walkSpeed * (MapRules.airTime(move, 0) :: number)
end

-- Whether a normal player gets from one spot to another `distance` studs away, by walking, dropping
-- or jumping. Rises and distances are both held to `safety`, so a pixel-perfect jump doesn't count.
function MapRules.canCross(fromY: number, toY: number, distance: number, move: Move): boolean
	local rise = toY - fromY
	if rise > move.jumpHeight * move.safety then
		return false
	end
	local air = MapRules.airTime(move, rise)
	return air ~= nil and distance <= move.walkSpeed * air * move.safety
end

-- Seconds a fall of `height` studs takes.
function MapRules.fallTime(height: number, gravity: number): number
	return math.sqrt(2 * math.max(height, 0) / gravity)
end

local function key(gx: number, gz: number): string
	return gx .. "," .. gz
end

local function walk(starts: { number }, links: { { number } }): { [number]: boolean }
	local seen: { [number]: boolean } = {}
	local queue = table.clone(starts)
	for _, index in queue do
		seen[index] = true
	end
	local head = 1
	while head <= #queue do
		for _, nextIndex in links[queue[head]] do
			if not seen[nextIndex] then
				seen[nextIndex] = true
				table.insert(queue, nextIndex)
			end
		end
		head += 1
	end
	return seen
end

-- Which cells connect to the starts (indexes into `cells`). `step` is the grid's size in studs.
function MapRules.reach(cells: { Cell }, starts: { number }, step: number, move: Move, clear: Clear?): Reach
	local columns: { [string]: { number } } = {}
	local out: { { number } } = {}
	local into: { { number } } = {}
	for index, cell in cells do
		local id = key(cell.gx, cell.gz)
		columns[id] = columns[id] or {}
		table.insert(columns[id], index)
		out[index] = {}
		into[index] = {}
	end

	local radius = math.max(1, math.floor(MapRules.jumpReach(move) * move.safety / step))
	for index, cell in cells do
		for dx = -radius, radius do
			for dz = -radius, radius do
				local column = columns[key(cell.gx + dx, cell.gz + dz)]
				if column and (dx ~= 0 or dz ~= 0) then
					local distance = math.sqrt(dx * dx + dz * dz) * step
					for _, other in column do
						local target = cells[other]
						if
							MapRules.canCross(cell.y, target.y, distance, move)
							and (clear == nil or clear(cell, target))
						then
							table.insert(out[index], other)
							table.insert(into[other], index)
						end
					end
				end
			end
		end
	end

	-- Only drops a player can actually take count, not the ones off a roof nobody gets to.
	local reached = walk(starts, out)
	local maxDrop = 0
	for index in reached do
		for _, other in out[index] do
			maxDrop = math.max(maxDrop, cells[index].y - cells[other].y)
		end
	end
	return { reached = reached, canReturn = walk(starts, into), maxDrop = maxDrop }
end

return MapRules
