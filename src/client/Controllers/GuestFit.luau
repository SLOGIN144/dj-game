--!strict
-- A Studio-only check that the biggest guest fits the room it walks in (docs/superpowers/specs/2026-11-17-guests-who-
-- stay-design.md, "The looks": a 2.2x guest must fit the room's paths and seats). In the Client during Play:
--   game.Players.LocalPlayer:SetAttribute("GuestFit", os.clock())
-- It prints, for the player's current floor:
--   1. the real size of the guest rigs at scale 1 (the numbers in Config/GuestView.bodyWidth, bodyDepth and standHeight),
--   2. for every rarity, whether it fits a seat (Balance.Guests.seatWidth) and the ceiling (Util/PlotSpace.size),
--   3. every sample point of every route (Util/GuestPaths) where the biggest guest's box, turned the way the guest
--      walks, touches a solid part that a normal-sized guest at the same point does not touch, with the part's name.
-- A hit is a finding for a person (docs/traps.md), not an error: the guests do not collide with anything, so a
-- big guest clipping a wall or the desk is ugly, not stuck. The fix is a map change (roblox-map skill), not in code.
-- Parts a normal guest touches too (the door the guests walk out of) are the map's business, not the size's, so
-- they are left out.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Blockouts = require(ReplicatedStorage.Shared.Config.Blockouts)
local GuestPaths = require(ReplicatedStorage.Shared.Util.GuestPaths)
local GuestRarity = require(ReplicatedStorage.Shared.Config.GuestRarity)
local OwnPlot = require(script.Parent.OwnPlot)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local View = require(ReplicatedStorage.Shared.Config.GuestView)

local GuestFit = {}

local STEP = 1 -- studs between two samples along a route
local FLOOR_CLEAR = 0.6 -- studs above the floor where the box starts, so the floor itself is not a hit

-- A guest's footprint and height in studs: width across the shoulders (X of the guest), depth front to back (Z).
type Box = { width: number, depth: number, height: number }

local function boxFor(scale: number): Box
	return { width = View.bodyWidth * scale, depth = View.bodyDepth * scale, height = View.standHeight * scale }
end

-- The solid parts of the plot a guest standing at `position` (plot space, on the floor) facing `facing` touches.
local function touching(plot: Model, position: Vector3, facing: Vector3, box: Box): { [string]: boolean }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { plot }
	local centre = position + Vector3.new(0, FLOOR_CLEAR + (box.height - FLOOR_CLEAR) / 2, 0)
	local frame = PlotSpace.origin(plot) * CFrame.lookAt(centre, centre + facing)
	local names: { [string]: boolean } = {}
	for _, part in
		workspace:GetPartBoundsInBox(frame, Vector3.new(box.width, box.height - FLOOR_CLEAR, box.depth), params)
	do
		if part.CanCollide then
			names[part:GetFullName()] = true
		end
	end
	return names
end

-- Walks a route and prints each place where the big guest touches something the normal one does not. Returns how many.
local function walk(plot: Model, label: string, route: GuestPaths.Route, big: Box, normal: Box): number
	local hits = 0
	local length = GuestPaths.length(route)
	local at = 0
	while at <= length do
		local point, facing = GuestPaths.at(route, at)
		local normalNames = touching(plot, point, facing, normal)
		for name in touching(plot, point, facing, big) do
			if not normalNames[name] then
				hits += 1
				if hits <= 3 then
					print(string.format("[GuestFit]   %s at (%.1f, %.1f): %s", label, point.X, point.Z, name))
				end
				break
			end
		end
		at += STEP
	end
	if hits > 3 then
		print(string.format("[GuestFit]   %s: %d more", label, hits - 3))
	end
	return hits
end

-- The size of the guest rigs at scale 1, from their R15 body parts (a template's accessories are not attached, so
-- they would measure wherever they were left).
local function measureRigs(rigs: Instance): (number, number, number)
	local widest, deepest, tallest = 0, 0, 0
	for _, rig in rigs:GetChildren() do
		if rig:IsA("Model") then
			local inverse = rig:GetPivot():Inverse()
			local low = Vector3.new(math.huge, math.huge, math.huge)
			local high = -low
			for _, part in rig:GetChildren() do
				if part:IsA("BasePart") then
					local half = part.Size / 2
					for _, x in { -1, 1 } do
						for _, y in { -1, 1 } do
							for _, z in { -1, 1 } do
								local corner = inverse * (part.CFrame * Vector3.new(half.X * x, half.Y * y, half.Z * z))
								low = low:Min(corner)
								high = high:Max(corner)
							end
						end
					end
				end
			end
			local size = high - low
			widest = math.max(widest, size.X)
			deepest = math.max(deepest, size.Z)
			tallest = math.max(tallest, size.Y)
		end
	end
	return widest, deepest, tallest
end

local function report()
	local plot = OwnPlot.get()
	local locationId = if plot then PlotSpace.locationId(plot) else nil
	local blockout = if locationId then Blockouts[locationId] else nil
	local door = PlotSpace.layout(locationId).door
	if not plot or not blockout or not door then
		print("[GuestFit] no floor with a front desk yet")
		return
	end
	local rigs = ReplicatedStorage:FindFirstChild("GuestRigs")
	if rigs then
		local widest, deepest, tallest = measureRigs(rigs)
		print(
			string.format(
				"[GuestFit] rigs at scale 1 (body parts): widest %.2f, deepest %.2f, tallest %.2f studs; Config says %.1f x %.1f x %.1f (hair adds a little to the height), arms out %d",
				widest,
				deepest,
				tallest,
				View.bodyWidth,
				View.bodyDepth,
				View.standHeight,
				Balance.Guests.seatWidth
			)
		)
	end
	local ceiling = PlotSpace.size(locationId).Y
	local total = 0
	for _, tier in GuestRarity.tiers do
		local box = boxFor(tier.scale)
		local seat = View.armSpan * tier.scale <= Balance.Guests.seatWidth + 1e-6
		print(
			string.format(
				"[GuestFit] %s x%.1f: %.1f studs wide, %.1f tall; sits: %s; ceiling %.1f: %s",
				tier.id,
				tier.scale,
				box.width,
				box.height,
				if seat then "yes" else "no (dances)",
				ceiling,
				if box.height <= ceiling then "clear" else "HEAD IN THE CEILING"
			)
		)
		if box.height > ceiling then
			total += 1
		end
	end
	-- The routes, for the biggest guest (the others are smaller, so a clear route for it is clear for them).
	local biggest = GuestRarity.tiers[#GuestRarity.tiers].scale
	local big, normal = boxFor(biggest), boxFor(1)
	local entrance: Vector3 = blockout.guests.entrance
	local spots: { Vector3 } = blockout.guests.spots
	for index = 1, Balance.Door.maxQueue do
		total += walk(plot, "arrive " .. index, GuestPaths.arrive(entrance, door, index), big, normal)
	end
	total += walk(plot, "walk out", GuestPaths.walkOut(entrance, GuestPaths.queueSpot(door, 1)), big, normal)
	for index = 1, math.min(#spots, 12) do
		local letIn = GuestPaths.letIn(door, GuestPaths.queueSpot(door, 1), spots[index])
		total += walk(plot, "in to spot " .. index, letIn, big, normal)
		total += walk(plot, "home from spot " .. index, GuestPaths.home(entrance, door, spots[index]), big, normal)
	end
	print(
		string.format(
			"[GuestFit] %s: %d findings for a x%.1f guest (box %.1f wide, %.1f deep, %.1f tall)",
			locationId,
			total,
			biggest,
			big.width,
			big.depth,
			big.height
		)
	)
end

function GuestFit.start()
	if not RunService:IsStudio() then
		return
	end
	Players.LocalPlayer:GetAttributeChangedSignal("GuestFit"):Connect(report)
end

return GuestFit
