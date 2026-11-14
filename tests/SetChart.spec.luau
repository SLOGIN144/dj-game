--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local MixPlanner = require(Shared.Music.MixPlanner)
local MixTimeline = require(Shared.Music.MixTimeline)
local Rng = require(Shared.Util.Rng)
local SetChart = require(Shared.Music.SetChart)
local TrackInfo = require(Shared.Music.TrackInfo)
local Tracks = require(Shared.Config.Tracks)
local Types = require(Shared.Types)
local T = require(script.Parent.TestUtil)

local S = Balance.Set
local TRACKS = TrackInfo.byId(Tracks)
local NOW = 1000

-- A set started 10 beats after `first`'s drop, mixing into `second`.
local function set(
	first: Types.Track,
	second: Types.Track,
	seed: number
): (SetChart.Chart, Types.MixSegment, Types.MixSegment)
	local rng = Rng.new(3)
	local plan = { MixPlanner.start(first, NOW) }
	local time = MixTimeline.timeAt(plan[1], first, plan[1].dropBeat + 10)
	local a, b = MixPlanner.mixNow(plan, TRACKS, { second }, rng, time, S.warmBeats, S.minLeadBeats)
	assert(a and b, "the set should start")
	return SetChart.build(a, first, b, second, time, seed), a, b
end

return {
	["a set's fingerprint round-trips and matches its own segments only"] = function()
		local _, a, b = set(Tracks[1], Tracks[2], 42)
		local info = SetChart.decode(SetChart.encode(42, 1234.5678, a, b))
		assert(info, "decodes")
		T.equal(info.seed, 42)
		T.near(info.time, 1234.568, 0.0005)
		T.equal(info.a, a.n)
		T.equal(info.b, b.n)
		T.truthy(SetChart.matches(info, a, b), "the same segments")
		local otherTrack = table.clone(b)
		otherTrack.trackId = b.trackId .. "x"
		T.equal(SetChart.matches(info, a, otherTrack), false, "another track")
		local later = table.clone(b)
		later.startTime = b.startTime + 1
		T.equal(SetChart.matches(info, a, later), false, "another start time")
		local otherOut = table.clone(a)
		otherOut.outBeat = a.outBeat + 1
		T.equal(SetChart.matches(info, otherOut, b), false, "another out beat")
	end,

	["a malformed fingerprint does not decode"] = function()
		T.equal(SetChart.decode(""), nil)
		T.equal(SetChart.decode("1,2,3"), nil)
		T.equal(SetChart.decode("1,2.000,3,4,5x,6.000,track"), nil, "a letter in a number")
		T.equal(SetChart.decode("1,2.000,3,4,5,6.000,"), nil, "an empty track id")
	end,

	["the same segments and seed give the same chart"] = function()
		local one = set(Tracks[1], Tracks[2], 42)
		local two = set(Tracks[1], Tracks[2], 42)
		T.equal(#one.notes, #two.notes)
		for index, note in one.notes do
			T.equal(note.time, two.notes[index].time)
			T.equal(note.lane, two.notes[index].lane)
		end
	end,

	["notes are in time order, on a lane, and none comes before the lead-in"] = function()
		local chart = set(Tracks[1], Tracks[2], 5)
		local previous = chart.startTime
		for _, note in chart.notes do
			T.truthy(note.time >= previous, "in order")
			T.truthy(note.lane >= 1 and note.lane <= 4, "a lane")
			previous = note.time
		end
		local beatSeconds = 60 / Tracks[1].bpm
		T.truthy(chart.notes[1].time >= chart.startTime + (S.leadInBeats - 1) * beatSeconds, "after the lead-in")
	end,

	["the build-up is one hold on the hold lane, then one drop there at the drop's time"] = function()
		for _, pair in { { 1, 2 }, { 2, 3 }, { 3, 1 } } do
			local chart, _, b = set(Tracks[pair[1]], Tracks[pair[2]], 5)
			local holds, drops = 0, 0
			for _, note in chart.notes do
				if note.kind == "hold" then
					holds += 1
					T.equal(note.lane, chart.holdLane)
					T.near(note.time, chart.holdTime, 0.001)
					T.truthy(note.time >= chart.buildTime, "inside the build-up")
				elseif note.kind == "drop" then
					drops += 1
					T.equal(note.lane, chart.holdLane)
					T.near(note.time, MixTimeline.dropTime(b, Tracks[pair[2]]), 0.001)
					T.equal(note.weight, S.dropWeight)
					T.near(chart.dropTime, note.time, 0.001)
				end
			end
			T.equal(holds, 1)
			T.equal(drops, 1)
			T.truthy(chart.holdLane >= 1 and chart.holdLane <= 4, "the hold is on a lane")
			T.truthy(chart.holdTime < chart.dropTime, "the hold starts before the drop")
		end
	end,

	["the hold is due holdLeadBeats beats into the build-up"] = function()
		local chart, _, b = set(Tracks[1], Tracks[2], 5)
		local beatSeconds = 60 / (Tracks[2].bpm * b.speed)
		T.near(chart.holdTime, chart.buildTime + S.holdLeadBeats * beatSeconds, 0.01)
	end,

	["the held pad's ticks fall only between the hold and the drop, holdTickBeats apart, on the hold lane"] = function()
		local chart, _, b = set(Tracks[1], Tracks[2], 5)
		local beatSeconds = 60 / (Tracks[2].bpm * b.speed)
		local last: number? = nil
		local ticks = 0
		for _, note in chart.notes do
			if note.kind == "tick" then
				ticks += 1
				T.equal(note.lane, chart.holdLane)
				T.truthy(note.time > chart.holdTime and note.time < chart.dropTime, "inside the hold")
				if last then
					T.near(note.time - last, S.holdTickBeats * beatSeconds, 0.01)
				end
				last = note.time
			end
		end
		T.truthy(ticks >= 4, "has ticks: " .. ticks)
	end,

	["the roll never lands on the hold lane and gets denser towards the drop"] = function()
		for _, pair in { { 1, 2 }, { 2, 3 }, { 3, 1 } } do
			local chart = set(Tracks[pair[1]], Tracks[pair[2]], 7)
			local last: number? = nil
			local lastGap = math.huge
			local firstGap: number? = nil
			local rolls = 0
			for _, note in chart.notes do
				if note.kind == "pad" and note.time > chart.holdTime and note.time < chart.dropTime then
					rolls += 1
					-- D F are one hand and J K the other: the roll is on the hand that isn't holding.
					T.truthy((note.lane <= 2) ~= (chart.holdLane <= 2), "a roll note on the holding hand")
					if last then
						local gap = note.time - last
						T.truthy(gap <= lastGap + 0.001, "the roll slowed down")
						firstGap = firstGap or gap
						lastGap = gap
					end
					last = note.time
				end
			end
			T.truthy(rolls >= 8, "has a roll: " .. rolls)
			T.truthy(lastGap < (firstGap :: number) / 2, "ends at least twice as dense as it starts")
		end
	end,

	["the held pad changes from set to set: every lane comes up over a run of seeds"] = function()
		local seen = {}
		for seed = 1, 40 do
			seen[set(Tracks[1], Tracks[2], seed).holdLane] = true
		end
		for lane = 1, 4 do
			T.truthy(seen[lane], "lane " .. lane .. " never held in 40 sets")
		end
	end,

	["only the hold lane's own notes are on the hold lane while the pad is held"] = function()
		local chart = set(Tracks[1], Tracks[2], 5)
		for _, note in chart.notes do
			if note.lane == chart.holdLane and note.time >= chart.holdTime and note.time <= chart.dropTime then
				T.truthy(note.kind ~= "pad", "a pad to press on the held lane")
			end
		end
	end,

	["every pair of real tracks gives a chart with enough notes for the highest step"] = function()
		for _, first in Tracks do
			for _, second in Tracks do
				if first.id ~= second.id then
					local chart = set(first, second, 9)
					local label = first.id .. " -> " .. second.id
					T.truthy(#chart.notes >= S.minNotes, label .. ": " .. #chart.notes .. " notes")
					T.truthy(chart.endTime - chart.startTime <= 100, label .. ": under 100 s")
				end
			end
		end
	end,
}
