--!strict
-- A Studio-only check of the live map against the real movement numbers (Util/MapRules has the
-- rules, Config/MapCheck the numbers). It covers the plaza (with the towers) and every room that's built. To run it,
-- on the Server during Play: workspace:SetAttribute("MapCheck", os.clock())
-- The report goes to the Output, one line per finding, and ends with "[MapCheck] done".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local Config = require(ReplicatedStorage.Shared.Config.MapCheck)
local MapRules = require(ReplicatedStorage.Shared.Util.MapRules)

local MapChecker = {}

local TOP_FACING = 0.7 -- a surface flatter than this is a floor (the normal's Y)
local MAX_EXAMPLES = 8
local YIELD_EVERY = 400 -- searches between waits, so Studio stays responsive

type Region = { name: string, min: Vector3, max: Vector3, step: number, starts: { Vector3 }, parts: { BasePart } }

local calls = 0
local function breathe()
	calls += 1
	if calls % YIELD_EVERY == 0 then
		task.wait()
	end
end

local function solidRay(): RaycastParams
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	params.IgnoreWater = true
	return params
end

-- `skipShells`: a room's shell is a region of its own, so the plaza doesn't count it again.
local function solidParts(root: Instance, skipShells: boolean?): { BasePart }
	local parts = {}
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") and item.CanCollide and not (skipShells and item:FindFirstAncestor("Shell")) then
			table.insert(parts, item)
		end
	end
	return parts
end

-- A part's name and place: rooms are full of parts with the same name.
local function describe(part: BasePart): string
	local at = part.Position
	return ("%s at %.1f, %.1f, %.1f"):format(part:GetFullName(), at.X, at.Y, at.Z)
end

-- The columns' standable spots, from the top down.
local function findCells(region: Region): { MapRules.Cell }
	local cells: { MapRules.Cell } = {}
	local params = solidRay()
	local overlap = OverlapParams.new()
	overlap.RespectCanCollide = true
	local room = Vector3.new(Config.agentWidth, Config.agentHeight, Config.agentWidth)
	local nx = math.floor((region.max.X - region.min.X) / region.step)
	local nz = math.floor((region.max.Z - region.min.Z) / region.step)
	for gx = 0, nx do
		for gz = 0, nz do
			local x = region.min.X + gx * region.step
			local z = region.min.Z + gz * region.step
			local fromY = region.max.Y + 1
			for _ = 1, Config.surfacesPerColumn do
				breathe()
				local hit = workspace:Raycast(
					Vector3.new(x, fromY, z),
					Vector3.new(0, fromY - region.min.Y + 1, 0) * -1,
					params
				)
				if not hit then
					break
				end
				local top = hit.Position.Y
				if hit.Normal.Y > TOP_FACING then
					local centre = Vector3.new(x, top + Config.agentHeight / 2 + 0.1, z)
					if #workspace:GetPartBoundsInBox(CFrame.new(centre), room, overlap) == 0 then
						table.insert(cells, { gx = gx, gz = gz, y = top, name = hit.Instance:GetFullName() })
					end
				end
				fromY = top - 0.05
			end
		end
	end
	return cells
end

local function world(region: Region, cell: MapRules.Cell): Vector3
	return Vector3.new(region.min.X + cell.gx * region.step, cell.y, region.min.Z + cell.gz * region.step)
end

local function nearestCell(region: Region, cells: { MapRules.Cell }, at: Vector3): number?
	local best, bestDistance = nil, math.huge
	for index, cell in cells do
		local distance = (world(region, cell) - at).Magnitude
		if distance < bestDistance then
			best, bestDistance = index, distance
		end
	end
	return best
end

-- Prints what a finding found, grouped by the part it's on.
local function report(region: string, title: string, names: { string }): number
	if #names == 0 then
		return 0
	end
	local counts: { [string]: number } = {}
	for _, name in names do
		counts[name] = (counts[name] or 0) + 1
	end
	local sorted = {}
	for name in counts do
		table.insert(sorted, name)
	end
	table.sort(sorted, function(a, b)
		return counts[a] > counts[b]
	end)
	local examples = {}
	for index = 1, math.min(MAX_EXAMPLES, #sorted) do
		table.insert(examples, sorted[index] .. " x" .. counts[sorted[index]])
	end
	print(("[MapCheck] %s: %s: %d (%s)"):format(region, title, #names, table.concat(examples, "; ")))
	return #names
end

-- Check 1: solid parts with air all around them.
local function floating(region: Region): { string }
	local found = {}
	local params = solidRay()
	local overlap = OverlapParams.new()
	overlap.RespectCanCollide = true
	for _, part in region.parts do
		breathe()
		overlap.FilterType = Enum.RaycastFilterType.Exclude
		overlap.FilterDescendantsInstances = { part }
		local touching = workspace:GetPartBoundsInBox(part.CFrame, part.Size + Vector3.one * 0.2, overlap)
		if #touching == 0 then
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { part }
			local below = part.Position - Vector3.new(0, part.Size.Y / 2, 0)
			local hit = workspace:Raycast(below, Vector3.new(0, -1000, 0), params)
			if not hit or below.Y - hit.Position.Y > Config.floatingGap then
				table.insert(found, describe(part))
			end
		end
	end
	return found
end

-- A room's imported walls share their space with the blockout kept invisible under them (World/Art).
local function isArtWall(part: BasePart): boolean
	return part:IsA("MeshPart") and string.sub(part.Name, 1, 4) == "Wall"
end

-- Check 7: solid parts sunk into each other.
local function stuck(region: Region): { string }
	local found = {}
	local overlap = OverlapParams.new()
	overlap.RespectCanCollide = true
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	local shrink = Vector3.one * Config.overlapDepth * 2
	for _, part in region.parts do
		breathe()
		local size = part.Size - shrink
		if size.X > 0 and size.Y > 0 and size.Z > 0 and not isArtWall(part) then
			overlap.FilterDescendantsInstances = { part }
			for _, other in workspace:GetPartBoundsInBox(part.CFrame, size, overlap) do
				if not isArtWall(other) then
					table.insert(found, describe(part) .. " in " .. other.Name)
					break
				end
			end
		end
	end
	return found
end

-- Check 6: how far you can see from the start, and whether the landmarks show.
local function sight(region: Region, eye: Vector3): number
	local params = solidRay()
	local lengths = {}
	for index = 1, Config.sightRays do
		local angle = index / Config.sightRays * 2 * math.pi
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle)) * Config.sightLength
		local hit = workspace:Raycast(eye, direction, params)
		table.insert(lengths, if hit then hit.Distance else Config.sightLength)
	end
	table.sort(lengths)
	local median = lengths[math.ceil(#lengths / 2)]
	print(
		("[MapCheck] %s: view from the start: median %d studs, longest %d"):format(
			region.name,
			median,
			lengths[#lengths]
		)
	)
	local issues = 0
	if median < Config.sightClosed then
		print(("[MapCheck] %s: view too closed (guess: under %d)"):format(region.name, Config.sightClosed))
		issues += 1
	elseif median > Config.sightOpen then
		print(("[MapCheck] %s: view too open (guess: over %d)"):format(region.name, Config.sightOpen))
		issues += 1
	end

	local visibleParams = RaycastParams.new()
	visibleParams.IgnoreWater = true
	for _, name in (Config.landmarks :: { [string]: { string } })[region.name] or {} do
		local landmark = workspace:FindFirstChild(name, true)
		local seen = false
		if landmark then
			for _, item in landmark:GetDescendants() do
				if item:IsA("BasePart") then
					local hit = workspace:Raycast(eye, item.Position - eye, visibleParams)
					if hit and (hit.Instance == item or hit.Instance:IsDescendantOf(landmark)) then
						seen = true
						break
					end
				end
			end
		end
		print(("[MapCheck] %s: landmark %s %s"):format(region.name, name, if seen then "in sight" else "NOT in sight"))
		if not seen then
			issues += 1
		end
	end
	return issues
end

local function checkRegion(region: Region, move: MapRules.Move): number
	local cells = findCells(region)
	local starts: { number } = {}
	for _, at in region.starts do
		local index = nearestCell(region, cells, at)
		if index then
			table.insert(starts, index)
		end
	end
	print(("[MapCheck] %s: %d spots, %d starts, %d solid parts"):format(region.name, #cells, #starts, #region.parts))
	if #starts == 0 then
		print(("[MapCheck] %s: NO START found, nothing checked"):format(region.name))
		return 1
	end

	local params = solidRay()
	local head = Vector3.new(0, Config.agentHeight * 0.6, 0)
	local reach = MapRules.reach(cells, starts, region.step, move, function(a, b)
		breathe()
		-- Up, across at the higher head, then down: a straight line would cut through the ledge
		-- a player drops off, and hide every pit behind it.
		local from = world(region, a) + head
		local to = world(region, b) + head
		local topY = math.max(from.Y, to.Y)
		local aboveFrom = Vector3.new(from.X, topY, from.Z)
		local aboveTo = Vector3.new(to.X, topY, to.Z)
		return (topY == from.Y or workspace:Raycast(from, aboveFrom - from, params) == nil)
			and workspace:Raycast(aboveFrom, aboveTo - aboveFrom, params) == nil
			and (topY == to.Y or workspace:Raycast(aboveTo, to - aboveTo, params) == nil)
	end)

	local startY = cells[starts[1]].y
	local unreachedHigh, pits, reachedHigh = {}, {}, {}
	local columns: { [string]: boolean } = {}
	for index, cell in cells do
		if reach.reached[index] then
			columns[cell.gx .. "," .. cell.gz] = true
			if not reach.canReturn[index] then
				table.insert(pits, cell.name)
			end
			if cell.y - startY > Config.highGround then
				table.insert(reachedHigh, cell.name)
			end
		elseif cell.y - startY > Config.highGround then
			table.insert(unreachedHigh, cell.name)
		end
	end

	-- Check 2: tops too narrow to stand on, next to somewhere a player can get to.
	local narrow = {}
	local function exposed(part: BasePart): boolean
		-- A leg under a desk has no top to stand on: look down on it from a player's height.
		local top = part.Position + Vector3.new(0, part.Size.Y / 2, 0)
		local hit = workspace:Raycast(
			top + Vector3.new(0, Config.agentHeight, 0),
			Vector3.new(0, -Config.agentHeight - 0.1, 0),
			params
		)
		return hit ~= nil and hit.Instance == part
	end
	for _, part in region.parts do
		if math.min(part.Size.X, part.Size.Z) < Config.narrowTop and exposed(part) then
			local gx = math.floor((part.Position.X - region.min.X) / region.step + 0.5)
			local gz = math.floor((part.Position.Z - region.min.Z) / region.step + 0.5)
			local rise = part.Position.Y + part.Size.Y / 2 - startY
			if columns[gx .. "," .. gz] and rise > 1 and rise < move.jumpHeight then
				table.insert(narrow, describe(part))
			end
		end
	end

	local issues = report(region.name, "1 floating parts", floating(region))
	issues += report(region.name, "2 tops too narrow to stand on", narrow)
	-- 3 and 4 are for a person to look at: a roof is meant to be out of reach, and only someone who
	-- knows the map can say which spots are meant for players. They don't count as findings.
	report(region.name, "3 to look at: high ground out of reach", unreachedHigh)
	report(region.name, "4 to look at: high ground you can reach", reachedHigh)
	issues += report(region.name, "5 pits you can't get out of", pits)
	issues += sight(region, world(region, cells[starts[1]]) + Vector3.new(0, Config.agentHeight, 0))
	issues += report(region.name, "7 solid parts stuck in each other", stuck(region))
	print(
		("[MapCheck] %s: 9 highest drop %.1f studs, %.2f s of falling"):format(
			region.name,
			reach.maxDrop,
			MapRules.fallTime(reach.maxDrop, move.gravity)
		)
	)
	return issues
end

-- The bounds of a set of parts.
local function bounds(parts: { BasePart }): (Vector3, Vector3)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in parts do
		local half = part.ExtentsSize / 2
		low = low:Min(part.Position - half)
		high = high:Max(part.Position + half)
	end
	return low, high
end

local function regions(): { Region }
	local list: { Region } = {}
	local plaza = workspace:FindFirstChild("Plaza")
	if not plaza then
		return list
	end
	local ground = plaza:FindFirstChild("Ground") :: BasePart?
	local plots = plaza:FindFirstChild("Plots")
	local starts: { Vector3 } = {}
	if plots then
		for _, plot in plots:GetChildren() do
			local spawn = plot:FindFirstChild("Spawn", true)
			if spawn and spawn:IsA("BasePart") and ground and math.abs(spawn.Position.X) < ground.Size.X then
				table.insert(starts, spawn.Position)
			end
		end
	end
	if ground then
		-- The plaza out to the backs of the plots; the skyline beyond is only backdrop.
		local half = Config.plazaHalf
		table.insert(list, {
			name = "plaza",
			min = Vector3.new(ground.Position.X - half, -2, ground.Position.Z - half),
			max = Vector3.new(ground.Position.X + half, Config.plazaHeight, ground.Position.Z + half),
			step = Config.stepPlaza,
			starts = starts,
			parts = solidParts(plaza, true),
		})
	end
	if plots then
		for _, plot in plots:GetChildren() do
			local shell = plot:FindFirstChild("Shell")
			if shell then
				local parts = solidParts(shell)
				if #parts > 0 then
					local low, high = bounds(parts)
					table.insert(list, {
						name = plot.Name .. " room",
						min = low,
						max = high,
						step = Config.stepRoom,
						starts = { (low + high) / 2 },
						parts = parts,
					})
				end
			end
		end
	end
	return list
end

function MapChecker.run()
	local move: MapRules.Move = {
		walkSpeed = StarterPlayer.CharacterWalkSpeed,
		jumpHeight = StarterPlayer.CharacterJumpHeight,
		gravity = workspace.Gravity,
		safety = Config.safety,
	}
	print(
		("[MapCheck] movement from the place: speed %d, jump %.1f, gravity %.1f, jump reach %.1f"):format(
			move.walkSpeed,
			move.jumpHeight,
			move.gravity,
			MapRules.jumpReach(move)
		)
	)
	if move.walkSpeed ~= Config.walkSpeed or math.abs(move.jumpHeight - Config.jumpHeight) > 0.01 then
		warn("[MapCheck] the place's movement differs from Config/MapCheck")
	end
	print("[MapCheck] guesses in this report: " .. table.concat(Config.guesses, ", "))
	print("[MapCheck] check 8 (rings of platforms): not checked, this game has none")

	local issues = 0
	for _, region in regions() do
		issues += checkRegion(region, move)
	end
	print(("[MapCheck] done: %d findings"):format(issues))
end

function MapChecker.start()
	if not RunService:IsStudio() then
		return
	end
	workspace:GetAttributeChangedSignal("MapCheck"):Connect(function()
		MapChecker.run()
	end)
end

return MapChecker
