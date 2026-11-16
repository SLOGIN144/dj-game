--!strict
-- The camera director's cut plan (docs/superpowers/specs/2026-11-14-dj-set-immersion-design.md, part A): which shot
-- the DJ's camera shows from when during a set, cut on the music like a concert broadcast. Pure and seeded: the same
-- set always gets the same film, and tests/ShotPlan.spec checks the rules. Every cut falls on a bar line.
--   Outside the build-up: a cut every Shots.Cuts.normalBars (8) bars.
--   In the build-up: the shots get shorter towards the drop, down to one bar.
--   The last bar before the drop: one push-in on the DJ (a "push" shot), no cut inside it.
--   On the drop's bar: a hard cut to a wide crowd shot or the DJ from the front (Shots.Cuts.dropKinds).
--   The same shot never twice in a row.

local MixTimeline = require(script.Parent.Parent.Music.MixTimeline)
local Rng = require(script.Parent.Parent.Util.Rng)
local Shots = require(script.Parent.Parent.Config.Shots)
local Types = require(script.Parent.Parent.Types)

local ShotPlan = {}

-- A set's bar lines (server times, ascending), and which of them starts the build-up and which is the drop.
export type Timeline = { bars: { number }, buildBar: number, dropBar: number }
export type Moment = "cut" | "push" | "drop"
export type Cut = { time: number, bar: number, shot: string, moment: Moment }
-- A shot the plan may use: only its id and kind matter here.
export type Pick = { id: string, kind: string }

local EPSILON = 0.002 -- seconds: times this close are the same moment

-- Appends the bar lines (beats that are multiples of 4, from the track's first downbeat) of `segment` that fall in
-- [from, to).
local function barLines(segment: Types.MixSegment, track: Types.Track, from: number, to: number, into: { number })
	local beat = math.ceil(MixTimeline.beatAt(segment, track, from) / 4 - 1e-6) * 4
	while true do
		local time = MixTimeline.timeAt(segment, track, beat)
		if time >= to then
			return
		end
		if time >= from - EPSILON then
			table.insert(into, time)
		end
		beat += 4
	end
end

-- The bar grid of a set from `startTime` to `endTime` (SetChart's chart): the outgoing segment `a`'s bars until the
-- incoming `b` starts (that is the build-up, SetTension's window), then `b`'s, which put its drop on a bar line.
-- Nil when the drop isn't on the grid (a track tagged off its bars).
function ShotPlan.timeline(
	a: Types.MixSegment,
	aTrack: Types.Track,
	b: Types.MixSegment,
	bTrack: Types.Track,
	startTime: number,
	endTime: number
): Timeline?
	local bars: { number } = {}
	barLines(a, aTrack, startTime, b.startTime, bars)
	local incoming: { number } = {}
	barLines(b, bTrack, b.startTime, endTime + EPSILON, incoming)
	-- Where the two grids meet, a bar of `a` closer than two beats to one of `b` goes: `b`'s grid holds the drop.
	local gap = 2 * 60 / (bTrack.bpm * b.speed)
	for _, time in incoming do
		while #bars > 0 and time - bars[#bars] < gap do
			table.remove(bars)
		end
		table.insert(bars, time)
	end
	local dropTime = MixTimeline.dropTime(b, bTrack)
	local buildBar: number? = nil
	local dropBar: number? = nil
	for index, time in bars do
		if not buildBar and time >= b.startTime - EPSILON then
			buildBar = index
		end
		if math.abs(time - dropTime) < EPSILON then
			dropBar = index
		end
	end
	if not buildBar or not dropBar or buildBar > dropBar then
		return nil
	end
	return { bars = bars, buildBar = buildBar, dropBar = dropBar }
end

-- The build-up's cut bars, ascending, before the push. `last` is the last cut before the build-up, if any.
local function buildCuts(buildBar: number, dropBar: number, last: number?): { number }
	local C = Shots.Cuts
	local pushBar = dropBar - C.pushBars
	-- Counted back from the drop, so the shortest shots are always the last ones.
	local cuts: { number } = {}
	local offset, tier = C.pushBars, 1
	while true do
		offset += C.buildBars[tier] or C.normalBars
		tier += 1
		local bar = dropBar - offset
		if bar <= buildBar then
			break
		end
		table.insert(cuts, 1, bar)
	end
	if buildBar < pushBar and (last == nil or buildBar - last >= C.minBars) then
		table.insert(cuts, 1, buildBar)
	end
	-- Shots never get longer towards the drop: a build-up cut that ends a shot shorter than the next one goes, so the
	-- shot before runs on (also the shot that started before the build-up).
	local merged = true
	while merged do
		merged = false
		local all: { number } = {}
		if last then
			table.insert(all, last)
		end
		table.move(cuts, 1, #cuts, #all + 1, all)
		table.insert(all, pushBar)
		for k = 1, #all - 2 do
			local found = table.find(cuts, all[k + 1])
			if found and all[k + 1] - all[k] < all[k + 2] - all[k + 1] then
				table.remove(cuts, found)
				merged = true
				break
			end
		end
	end
	return cuts
end

function ShotPlan.plan(timeline: Timeline, shots: { Pick }, seed: number): { Cut }
	local C = Shots.Cuts
	local bars, dropBar = timeline.bars, timeline.dropBar
	local buildBar = math.min(timeline.buildBar, dropBar)
	local moments: { [number]: Moment } = {}

	local last: number? = nil
	for bar = 1, buildBar - 1, C.normalBars do
		moments[bar] = "cut"
		last = bar
	end
	for _, bar in buildCuts(buildBar, dropBar, last) do
		moments[bar] = "cut"
	end
	local pushBar = dropBar - C.pushBars
	if pushBar >= 1 then
		moments[pushBar] = "push"
	end
	moments[dropBar] = "drop"
	for bar = dropBar + C.normalBars, #bars - C.minBars, C.normalBars do
		moments[bar] = "cut"
	end

	local rng = Rng.new(seed)
	local cuts: { Cut } = {}
	local previous: string? = nil
	local function choose(fits: (Pick) -> boolean): Pick?
		local choices = {}
		for _, shot in shots do
			if shot.id ~= previous and fits(shot) then
				table.insert(choices, shot)
			end
		end
		return if #choices > 0 then choices[rng:nextInt(#choices)] else nil
	end
	local function notPush(shot: Pick): boolean
		return shot.kind ~= "push"
	end
	for bar = 1, #bars do
		local moment = moments[bar]
		if not moment then
			continue
		end
		local shot: Pick?
		if moment == "push" then
			shot = choose(function(pick)
				return pick.kind == "push"
			end)
		elseif moment == "drop" then
			shot = choose(function(pick)
				return table.find(C.dropKinds, pick.kind :: any) ~= nil
			end) or choose(notPush)
		else
			shot = choose(notPush)
		end
		if shot then
			table.insert(cuts, { time = bars[bar], bar = bar, shot = shot.id, moment = moment })
			previous = shot.id
		end
	end
	return cuts
end

return ShotPlan
