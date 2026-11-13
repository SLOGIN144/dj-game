--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local MixPlanner = require(Shared.Music.MixPlanner)
local MixTimeline = require(Shared.Music.MixTimeline)
local Rng = require(Shared.Util.Rng)
local SetChart = require(Shared.Music.SetChart)
local SetScore = require(Shared.Music.SetScore)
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

	["the build-up is filter ticks with a rising target and one crossfader note, then the drop"] = function()
		local chart, _, b = set(Tracks[1], Tracks[2], 5)
		local lastTarget = 0
		local faders, drops = 0, 0
		for _, note in chart.notes do
			if note.kind == "filter" then
				T.truthy((note.target :: number) > lastTarget, "rising")
				lastTarget = note.target :: number
			elseif note.kind == "fader" then
				faders += 1
			elseif note.kind == "drop" then
				drops += 1
				T.near(note.time, MixTimeline.dropTime(b, Tracks[2]), 0.001)
				T.equal(note.weight, S.dropWeight)
				T.near(chart.dropTime, note.time, 0.001)
			end
		end
		T.equal(faders, 1)
		T.equal(drops, 1)
		T.truthy(lastTarget <= 1)
	end,

	["every filter target is above the Good window, at most 1, and still rises"] = function()
		local chart = set(Tracks[1], Tracks[2], 5)
		local last = 0
		local ticks = 0
		for _, note in chart.notes do
			if note.kind == "filter" then
				ticks += 1
				local target = note.target :: number
				T.truthy(target > S.filterGood, "above the Good window: " .. target)
				T.truthy(target <= 1, "at most 1")
				T.truthy(target > last, "rising")
				last = target
			end
		end
		T.truthy(ticks > 0, "has filter ticks")
	end,

	["a filter left at rest misses every filter tick"] = function()
		for _, pair in { { 1, 2 }, { 2, 3 }, { 3, 1 } } do
			local chart = set(Tracks[pair[1]], Tracks[pair[2]], 7)
			for _, note in chart.notes do
				if note.kind == "filter" then
					T.equal(SetScore.grade("filter", 0 - (note.target :: number)), "miss")
				end
			end
		end
	end,

	["no filter tick is due in the first filterLeadBeats beats of the build-up"] = function()
		local chart, _, b = set(Tracks[1], Tracks[2], 5)
		local beatSeconds = 60 / (Tracks[2].bpm * b.speed)
		for _, note in chart.notes do
			if note.kind == "filter" then
				T.truthy(
					note.time >= chart.buildTime + S.filterLeadBeats * beatSeconds - 0.01,
					"a tick at " .. (note.time - chart.buildTime) .. " s"
				)
			end
		end
	end,

	["the build-up shows one control at a time: filter, crossfader, filter, then the lanes for the drop"] = function()
		local chart = set(Tracks[1], Tracks[2], 5)
		local order: { SetChart.Phase } = {}
		local time = chart.startTime
		while time <= chart.endTime do
			local phase = SetChart.phase(chart, time)
			if order[#order] ~= phase then
				table.insert(order, phase)
			end
			time += 0.05
		end
		T.equal(table.concat(order, ","), "lanes,filter,fader,filter,lanes")
	end,

	["every note is due while its own control shows"] = function()
		for _, pair in { { 1, 2 }, { 2, 3 }, { 3, 1 } } do
			local chart = set(Tracks[pair[1]], Tracks[pair[2]], 7)
			for _, note in chart.notes do
				local want = if note.kind == "filter" then "filter" elseif note.kind == "fader" then "fader" else "lanes"
				local phase = SetChart.phase(chart, note.time)
				T.equal(phase, want, note.kind .. " at " .. (note.time - chart.buildTime) .. " s into the build-up")
			end
		end
	end,

	["after the crossfader the filter shows filterRegrabBeats beats before its next tick"] = function()
		local chart, _, b = set(Tracks[1], Tracks[2], 5)
		local beatSeconds = 60 / (Tracks[2].bpm * b.speed)
		local seenFader = false
		for _, note in chart.notes do
			if note.kind == "fader" then
				seenFader = true
			elseif note.kind == "filter" and seenFader then
				local since = note.time - S.filterRegrabBeats * beatSeconds + 0.01
				T.equal(SetChart.phase(chart, since), "filter", "the filter was up in time for this tick")
			end
		end
		T.truthy(seenFader, "has a crossfader note")
	end,

	["the lanes are back lanesBackBeats beats before the drop, with no filter tick then"] = function()
		local chart, _, b = set(Tracks[1], Tracks[2], 5)
		local beatSeconds = 60 / (Tracks[2].bpm * b.speed)
		T.near(chart.lanesTime, chart.dropTime - S.lanesBackBeats * beatSeconds, 0.001)
		T.equal(SetChart.phase(chart, chart.lanesTime + 0.01), "lanes")
		for _, note in chart.notes do
			if note.kind == "filter" then
				T.truthy(note.time < chart.lanesTime, "a tick after the lanes came back")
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
