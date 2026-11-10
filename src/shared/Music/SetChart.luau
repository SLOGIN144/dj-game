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
		else
			add(b, bTrack, beat, "filter", (beat - b.fromBeat) / blend)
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
