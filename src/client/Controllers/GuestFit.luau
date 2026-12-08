--!strict
-- A Studio-only check that the biggest guest fits the room it walks in (docs/superpowers/specs/2026-11-17-guests-who-
-- stay-design.md, "The looks": a 2.2x guest must fit the room's paths and seats). In the Client during Play:
--   game.Players.LocalPlayer:SetAttribute("GuestFit", os.clock())
-- It prints, for the player's current floor:
--   1. the real size of the guest rigs at scale 1 (to replace the GUESS in Config/GuestView.bodyWidth and standHeight),
--   2. for every rarity, whether it fits a seat (Balance.Guests.seatWidth) and the ceiling (Util/PlotSpace.size),
--   3. every sample point of every route (Util/GuestPaths) where a box of the guest's size touches a solid part, with
--      the part's name.
-- A hit is a finding for a person (docs/traps.md), not an error: the guests do not collide with anything, so a
-- big guest clipping a wall or the desk is ugly, not stuck. The fix is a map change (roblox-map skill), not in code.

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

-- The solid parts of the plot a box (plot space) of this size touches at `position` (on the floor).
local function touching(plot: Model, position: Vector3, width: number, height: number): { string }
	local origin = PlotSpace.origin(plot)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { plot }
	local box = origin * CFrame.new(position + Vector3.new(0, FLOOR_CLEAR + (height - FLOOR_CLEAR) / 2, 0))
	local names: { string } = {}
	for _, part in workspace:GetPartBoundsInBox(box, Vector3.new(width, height - FLOOR_CLEAR, width), params) do
		if part.CanCollide then
			table.insert(names, part:GetFullName())
		end
	end
	return names
end

-- Walks a route and prints each place where the box is blocked. Returns how many.
local function walk(plot: Model, label: string, route: GuestPaths.Route, width: number, height: number): number
	local hits = 0
	local length = GuestPaths.length(route)
	local at = 0
	while at <= length do
		local point = GuestPaths.at(route, at)
		local names = touching(plot, point, width, height)
		if #names > 0 then
			hits += 1
			if hits <= 3 then
				print(string.format("[GuestFit]   %s at (%.1f, %.1f): %s", label, point.X, point.Z, names[1]))
			end
		end
		at += STEP
	end
	if hits > 3 then
		print(string.format("[GuestFit]   %s: %d more", label, hits - 3))
	end
	return hits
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
		local widest, tallest = 0, 0
		for _, rig in rigs:GetChildren() do
			if rig:IsA("Model") then
				local size = rig:GetExtentsSize()
				widest = math.max(widest, size.X, size.Z)
				tallest = math.max(tallest, size.Y)
			end
		end
		print(
			string.format(
				"[GuestFit] rigs at scale 1: widest %.2f studs (arms as built), tallest %.2f; Config says body %.1f, tall %.1f, arms out %d",
				widest,
				tallest,
				View.bodyWidth,
				View.standHeight,
				Balance.Guests.seatWidth
			)
		)
	end
	local ceiling = PlotSpace.size(locationId).Y
	local total = 0
	for _, tier in GuestRarity.tiers do
		local scale = tier.scale
		local width = View.bodyWidth * scale
		local height = View.standHeight * scale
		local seat = View.armSpan * scale <= Balance.Guests.seatWidth + 1e-6
		print(
			string.format(
				"[GuestFit] %s x%.1f: %.1f studs wide, %.1f tall; sits: %s; ceiling %.1f: %s",
				tier.id,
				scale,
				width,
				height,
				if seat then "yes" else "no (dances)",
				ceiling,
				if height <= ceiling then "clear" else "HEAD IN THE CEILING"
			)
		)
		if height > ceiling then
			total += 1
		end
	end
	-- The routes, for the biggest guest (the others are smaller, so a clear route for it is clear for them).
	local biggest = GuestRarity.tiers[#GuestRarity.tiers].scale
	local width = View.bodyWidth * biggest
	local height = View.standHeight * biggest
	local entrance: Vector3 = blockout.guests.entrance
	local spots: { Vector3 } = blockout.guests.spots
	for index = 1, Balance.Door.maxQueue do
		total += walk(plot, "arrive " .. index, GuestPaths.arrive(entrance, door, index), width, height)
	end
	total += walk(plot, "walk out", GuestPaths.walkOut(entrance, GuestPaths.queueSpot(door, 1)), width, height)
	for index = 1, math.min(#spots, 12) do
		total += walk(
			plot,
			"in to spot " .. index,
			GuestPaths.letIn(door, GuestPaths.queueSpot(door, 1), spots[index]),
			width,
			height
		)
		total += walk(plot, "home from spot " .. index, GuestPaths.home(entrance, door, spots[index]), width, height)
	end
	print(
		string.format(
			"[GuestFit] %s: %d findings for a x%.1f guest (box %.1f x %.1f)",
			locationId,
			total,
			biggest,
			width,
			height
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
