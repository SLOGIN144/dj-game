--!strict
-- The scoring of a DJ set (docs/superpowers/specs/2026-11-10-dj-set-design.md): how one note is graded, how hits
-- build the combo that steps the multiplier up, what a miss costs (one step, never everything), and the stars at
-- the end. Pure: the owner's client runs it for the screen and the server runs it again for the reward.

local Balance = require(script.Parent.Parent.Config.Balance)

local SetScore = {}

export type Grade = "perfect" | "good" | "miss"

export type State = {
	combo: number,
	multiplier: number,
	top: number, -- the highest multiplier reached
	score: number,
	hits: number,
	misses: number,
	maxMultiplier: number, -- the highest step the equipped deck allows
}

local S = Balance.Set

-- The error reported for a note that was missed: far outside every window.
SetScore.MISS = 9

-- Grades a note. `err` is press time minus note time in seconds for a pad, the crossfader and the drop, and
-- filter position minus target (0..1) for a filter tick.
function SetScore.grade(kind: string, err: number): Grade
	local off = math.abs(err)
	local perfect = if kind == "filter" then S.filterPerfect else S.perfectWindow
	local good = if kind == "filter" then S.filterGood else S.goodWindow
	if off <= perfect then
		return "perfect"
	elseif off <= good then
		return "good"
	end
	return "miss"
end

-- The last moment a report of a note at `noteTime` can reach the server: the client's reporting delay and the
-- network's are used up.
local function latestReport(noteTime: number): number
	return noteTime + 2 * S.goodWindow + S.reportSeconds + Balance.Boost.lagAllowance
end

-- Whether a hit on a note at `noteTime` can have reached the server at `receivedAt`: not before the note could
-- be played, and not after the client's reporting delay and the network's are used up.
function SetScore.onTime(noteTime: number, receivedAt: number): boolean
	local earliest = noteTime - S.goodWindow - Balance.Boost.clockSlack
	return receivedAt >= earliest and receivedAt <= latestReport(noteTime)
end

-- Whether it is too late for a report of the note at `noteTime`: the server judges it a miss itself.
function SetScore.overdue(noteTime: number, now: number): boolean
	return now > latestReport(noteTime)
end

-- The combo that holds `multiplier`: 0 for x1.
function SetScore.threshold(multiplier: number): number
	return if multiplier <= 1 then 0 else S.steps[multiplier - 1]
end

function SetScore.new(maxMultiplier: number): State
	return {
		combo = 0,
		multiplier = 1,
		top = 1,
		score = 0,
		hits = 0,
		misses = 0,
		maxMultiplier = math.clamp(maxMultiplier, 1, #S.steps + 1),
	}
end

-- Applies one judged note. Returns whether the multiplier stepped up.
function SetScore.apply(state: State, grade: Grade, weight: number): boolean
	if grade == "miss" then
		state.misses += 1
		state.multiplier = math.max(1, state.multiplier - 1)
		state.combo = SetScore.threshold(state.multiplier)
		return false
	end
	state.hits += 1
	state.combo += 1
	local stepped = false
	if state.multiplier < state.maxMultiplier and state.combo >= SetScore.threshold(state.multiplier + 1) then
		state.multiplier += 1
		state.top = math.max(state.top, state.multiplier)
		stepped = true
	end
	state.score += weight * (if grade == "perfect" then 1 else S.goodValue) * state.multiplier
	return stepped
end

-- Where in a report's `errors` the server starts reading. The report covers notes from..from+count-1; `pointer`
-- is the next note the server has not judged (its Heartbeat may have judged the first ones overdue). Notes
-- already judged are skipped; a report ahead of the pointer starts at 1 (the caller misses the gap). nil: the
-- report is invalid (a non-integer or below-1 `from`) or has nothing new.
function SetScore.reportStart(pointer: number, from: number, count: number): number?
	if from ~= math.floor(from) or from < 1 then
		return nil
	end
	if from >= pointer then
		return 1
	end
	local start = pointer - from + 1
	return if start <= count then start else nil
end

-- The score of hitting every note of these weights perfectly.
function SetScore.best(weights: { number }, maxMultiplier: number): number
	local state = SetScore.new(maxMultiplier)
	for _, weight in weights do
		SetScore.apply(state, "perfect", weight)
	end
	return state.score
end

-- 0 to 3 stars for a score out of the best possible one.
function SetScore.stars(score: number, best: number): number
	if best <= 0 then
		return 0
	end
	local share = score / best
	local stars = 0
	for index, needed in S.starShares do
		if share >= needed then
			stars = index
		end
	end
	return stars
end

return SetScore
