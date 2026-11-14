--!strict
-- The notes of a DJ set (docs/superpowers/specs/2026-11-10-dj-set-design.md), made from the transition the set
-- plays over: `a` is the track playing when the owner pressed, `b` the one mixing in. Warm-up pads on `a` until it
-- mixes out; through `b`'s blend one pad held to the drop while a roll of pads gets denser
-- (docs/superpowers/specs/2026-11-13-build-up-hold-design.md); the drop, played by letting go; the peak's pads on `b`.
-- Pure and seeded: the server and the owner's client build the same chart from the plot's plan and a seed.

local Balance = require(script.Parent.Parent.Config.Balance)
local MixTimeline = require(script.Parent.MixTimeline)
local Rng = require(script.Parent.Parent.Util.Rng)
local Types = require(script.Parent.Parent.Types)

local SetChart = {}

-- "hold" is the press that starts the build-up's held pad, "tick" one bar of holding it (a hit when the pad is
-- down), "drop" the release on the drop.
export type Kind = "pad" | "hold" | "tick" | "drop"

export type Note = {
	time: number, -- server time the note is due
	n: number, -- the mix segment it is on
	beat: number, -- its beat on that segment's track
	lane: number, -- 1..4
	kind: Kind,
	weight: number,
}

export type Chart = {
	notes: { Note },
	startTime: number,
	buildTime: number, -- when the build-up starts
	holdTime: number, -- when the held pad is due down; it is let go at dropTime
	holdLane: number, -- picked per set from the seed (Filip, 2026-11-14: not always D)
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

	local function put(segment: Types.MixSegment, track: Types.Track, beat: number, kind: Kind, lane: number)
		lastLane = lane
		table.insert(notes, {
			time = MixTimeline.timeAt(segment, track, beat),
			n = segment.n,
			beat = beat,
			lane = lane,
			kind = kind,
			weight = if kind == "drop" then S.dropWeight else 1,
		})
	end

	-- A pad on a random lane, never the same one twice in a row.
	local function add(segment: Types.MixSegment, track: Types.Track, beat: number)
		local lane = rng:nextInt(LANES)
		if lane == lastLane then
			lane = lane % LANES + 1
		end
		put(segment, track, beat, "pad", lane)
	end

	-- Warm-up: pads on the outgoing track until it mixes out.
	local firstBeat = math.ceil(MixTimeline.beatAt(a, aTrack, time) + S.leadInBeats)
	for beat = firstBeat, a.outBeat - 1 do
		if (beat - firstBeat) % S.warmEvery == 0 then
			add(a, aTrack, beat)
		end
	end

	-- Build-up: one pad goes down and stays down to the drop, scoring a tick on every bar line it is held over.
	-- Which pad is random per set; the roll is on the other hand's two lanes (D F and J K are the hands), so one
	-- hand holds and the other plays. The roll gets denser: every rollSlowEvery beats, then every beat,
	-- then every half beat through the last rollFastBeats. The drop is the held pad let go.
	local blend = b.dropBeat - b.fromBeat
	local holdBeat = math.min(b.fromBeat + S.holdLeadBeats, b.dropBeat - 1)
	local everyBeatFrom = b.fromBeat + math.floor(blend * S.rollSlowShare)
	local halfBeatFrom = b.dropBeat - S.rollFastBeats
	local holdLane = rng:nextInt(LANES)
	local rollLanes = if holdLane <= LANES / 2 then { LANES - 1, LANES } else { 1, 2 }
	put(b, bTrack, holdBeat, "hold", holdLane)
	local rolled = 0
	local rollBeat = holdBeat + 0.5
	while rollBeat < b.dropBeat do
		local whole = rollBeat % 1 == 0
		if whole and (rollBeat - b.fromBeat) % S.holdTickBeats == 0 then
			put(b, bTrack, rollBeat, "tick", holdLane)
		end
		local rolls = rollBeat >= halfBeatFrom
			or (whole and (rollBeat >= everyBeatFrom or (rollBeat - holdBeat) % S.rollSlowEvery == 0))
		if rolls then
			rolled += 1
			put(b, bTrack, rollBeat, "pad", rollLanes[(rolled - 1) % #rollLanes + 1])
		end
		rollBeat += 0.5
	end

	put(b, bTrack, b.dropBeat, "drop", holdLane)

	-- Peak: a pad on every beat after the drop, and now and then one on the half beat.
	local lastBeat = math.min(b.dropBeat + S.peakBeats, b.outBeat)
	for beat = b.dropBeat + 1, lastBeat do
		add(b, bTrack, beat)
		if beat < lastBeat and rng:nextInt(S.offbeatOneIn) == 1 then
			add(b, bTrack, beat + 0.5)
		end
	end

	local dropTime = MixTimeline.dropTime(b, bTrack)
	return {
		notes = notes,
		startTime = time,
		buildTime = b.startTime,
		holdTime = MixTimeline.timeAt(b, bTrack, holdBeat),
		holdLane = holdLane,
		dropTime = dropTime,
		endTime = notes[#notes].time + S.goodWindow,
	}
end

return SetChart
