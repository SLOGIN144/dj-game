--!strict
-- The notes of a DJ set (docs/superpowers/specs/2026-11-10-dj-set-design.md), made from the transition the set
-- plays over: `a` is the track playing when the owner pressed, `b` the one mixing in. Warm-up pads on `a` until it
-- mixes out, filter ticks and one crossfader note through `b`'s blend, the drop, then the peak's pads on `b`.
-- Pure and seeded: the server and the owner's client build the same chart from the plot's plan and a seed.

local Balance = require(script.Parent.Parent.Config.Balance)
local MixTimeline = require(script.Parent.MixTimeline)
local Rng = require(script.Parent.Parent.Util.Rng)
local Types = require(script.Parent.Parent.Types)

local SetChart = {}

export type Kind = "pad" | "filter" | "fader" | "drop"

export type Note = {
	time: number, -- server time the note is due
	n: number, -- the mix segment it is on
	beat: number, -- its beat on that segment's track
	lane: number, -- 1..4
	kind: Kind,
	target: number?, -- filter ticks: where the filter should be, 0..1
	weight: number,
}

export type Chart = {
	notes: { Note },
	startTime: number,
	buildTime: number, -- when the build-up starts
	dropTime: number,
	endTime: number,
}

local LANES = 4

export type Info = {
	seed: number,
	time: number,
	a: number, -- the outgoing segment's number
	b: number, -- the incoming segment's number
	outBeat: number, -- where the outgoing segment mixes out
	startTime: number, -- when the incoming track starts playing
	trackId: string, -- the incoming track
}

-- The fingerprint of a set on the plot's "Set" attribute. A mix replan can give the incoming segment the same
-- number with another track or start time, so the numbers alone don't say a client's plan is the server's.
function SetChart.encode(seed: number, time: number, a: Types.MixSegment, b: Types.MixSegment): string
	return string.format("%d,%.3f,%d,%d,%d,%.3f,%s", seed, time, a.n, b.n, a.outBeat, b.startTime, b.trackId)
end

-- Nil for anything that isn't a fingerprint.
function SetChart.decode(text: string): Info?
	local parts = string.split(text, ",")
	if #parts ~= 7 or parts[7] == "" then
		return nil
	end
	local seed, time, a, b = tonumber(parts[1]), tonumber(parts[2]), tonumber(parts[3]), tonumber(parts[4])
	local outBeat, startTime = tonumber(parts[5]), tonumber(parts[6])
	if not seed or not time or not a or not b or not outBeat or not startTime then
		return nil
	end
	return { seed = seed, time = time, a = a, b = b, outBeat = outBeat, startTime = startTime, trackId = parts[7] }
end

-- Whether a client's segments are the ones the server built the set from.
function SetChart.matches(info: Info, a: Types.MixSegment, b: Types.MixSegment): boolean
	return a.n == info.a
		and b.n == info.b
		and a.outBeat == info.outBeat
		and b.trackId == info.trackId
		and math.abs(b.startTime - info.startTime) < 0.002
end

function SetChart.build(
	a: Types.MixSegment,
	aTrack: Types.Track,
	b: Types.MixSegment,
	bTrack: Types.Track,
	time: number,
	seed: number
): Chart
	local S = Balance.Set
	local rng = Rng.new(seed)
	local notes: { Note } = {}
	local lastLane = 0

	local function add(segment: Types.MixSegment, track: Types.Track, beat: number, kind: Kind, target: number?)
		local lane = rng:nextInt(LANES)
		if lane == lastLane then
			lane = lane % LANES + 1 -- never the same pad twice in a row
		end
		lastLane = lane
		table.insert(notes, {
			time = MixTimeline.timeAt(segment, track, beat),
			n = segment.n,
			beat = beat,
			lane = lane,
			kind = kind,
			target = target,
			weight = if kind == "drop" then S.dropWeight else 1,
		})
	end

	-- Warm-up: pads on the outgoing track until it mixes out.
	local firstBeat = math.ceil(MixTimeline.beatAt(a, aTrack, time) + S.leadInBeats)
	for beat = firstBeat, a.outBeat - 1 do
		if (beat - firstBeat) % S.warmEvery == 0 then
			add(a, aTrack, beat, "pad")
		end
	end

	-- Build-up: a filter tick on every beat of the blend, its target rising to 1 at the drop, and the crossfader
	-- on the beat the bass swaps decks.
	local blend = b.dropBeat - b.fromBeat
	local faderBeat = b.fromBeat + math.floor(blend * Balance.Transition.bassSwapAt)
	for beat = b.fromBeat + 1, b.dropBeat - 1 do
		if beat == faderBeat then
			add(b, bTrack, beat, "fader")
		elseif beat >= b.fromBeat + 1 + S.filterLeadBeats then
			-- The target starts above the Good window, so a filter at rest never scores.
			add(b, bTrack, beat, "filter", S.filterFloor + (1 - S.filterFloor) * (beat - b.fromBeat) / blend)
		end
	end

	add(b, bTrack, b.dropBeat, "drop")

	-- Peak: a pad on every beat after the drop, and now and then one on the half beat.
	local lastBeat = math.min(b.dropBeat + S.peakBeats, b.outBeat)
	for beat = b.dropBeat + 1, lastBeat do
		add(b, bTrack, beat, "pad")
		if beat < lastBeat and rng:nextInt(S.offbeatOneIn) == 1 then
			add(b, bTrack, beat + 0.5, "pad")
		end
	end

	local dropTime = MixTimeline.dropTime(b, bTrack)
	return {
		notes = notes,
		startTime = time,
		buildTime = b.startTime,
		dropTime = dropTime,
		endTime = notes[#notes].time + S.goodWindow,
	}
end

return SetChart
