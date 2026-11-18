--!strict
-- The pacing targets of docs/superpowers/specs/2026-11-17-guests-who-stay-design.md, checked by the simulated player
-- of tests/PacingSim: every floor within 15% of the minutes in Balance.Pricing, no gap longer than 2 minutes with nothing
-- to do, and how long the unluckiest 10% wait for their first epic and legendary. The last test prints the table.
-- The gap needed Balance.Wishes every 40-80 s (Filip's call on 2026-11-18; at 70-130 s the longest gap was 128 s).
-- Run just these (they print the table): lune run tools/cloud/runspecs.luau "$PWD" <sourcemap> GuestPacing

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Locations = require(Shared.Config.Locations)
local PacingSim = require(script.Parent.PacingSim)
local T = require(script.Parent.TestUtil)

local PLAYERS = 8 -- full play-throughs for the minutes and the gaps (about 0.1 s each)
local RARE_PLAYERS = 200 -- play-throughs that stop when both rare guests have come (about 0.007 s each)
local TOLERANCE = 0.15 -- the spec: every floor within 15% of its minutes
local MAX_GAP = 120 -- the spec: no gap with nothing to do over 2 minutes (seconds)
-- What the unluckiest 10% may wait (minutes since the start of play). A ceiling that catches a mistake, not a target:
-- the fans meter (spec, "Later") is the fix if real players wait too long. Measured 14 and 59 minutes (2026-11-18),
-- plus 25%, rounded up to the next 5.
local EPIC_P90_MAX = 20
local LEGENDARY_P90_MAX = 75

local study: PacingSim.Study? = nil
local rares: PacingSim.RareStudy? = nil

local function getStudy(): PacingSim.Study
	if not study then
		study = PacingSim.study(PLAYERS)
	end
	return study :: PacingSim.Study
end

local function getRares(): PacingSim.RareStudy
	if not rares then
		rares = PacingSim.rareStudy(RARE_PLAYERS)
	end
	return rares :: PacingSim.RareStudy
end

return {
	["every floor takes the minutes it should, within 15%"] = function()
		for floor, location in Locations do
			local target = Balance.Pricing.locations[location.id].minutes
			local median = getStudy().floors[floor].minutes
			T.truthy(
				math.abs(median / target - 1) <= TOLERANCE,
				string.format("%s: %.1f minutes, target %d (+-%d%%)", location.id, median, target, TOLERANCE * 100)
			)
		end
	end,

	["no floor leaves the player with nothing to do for more than 2 minutes"] = function()
		for floor, location in Locations do
			local gap = getStudy().floors[floor].longestGap
			T.truthy(gap <= MAX_GAP, string.format("%s: a gap of %d s, allowed %d s", location.id, gap, MAX_GAP))
		end
	end,

	["the unluckiest 10% don't wait too long for their first epic and legendary"] = function()
		local found = getRares()
		T.equal(found.never, 0, "players who never saw both in the run")
		T.truthy(found.epic <= EPIC_P90_MAX, string.format("first epic after %.0f minutes", found.epic))
		T.truthy(
			found.legendary <= LEGENDARY_P90_MAX,
			string.format("first legendary after %.0f minutes", found.legendary)
		)
	end,

	["a better player climbs faster: 3 stars beat 2 beat 1"] = function()
		local one = PacingSim.study(3, 1).totalMinutes
		local two = PacingSim.study(3, 2).totalMinutes
		local three = PacingSim.study(3, 3).totalMinutes
		T.truthy(one > two and two > three, string.format("%.0f, %.0f and %.0f minutes", one, two, three))
	end,

	["the same seed plays the same climb"] = function()
		local a = PacingSim.run({ seed = 77 })
		local b = PacingSim.run({ seed = 77 })
		T.equal(a.seconds, b.seconds)
		T.equal(a.finished, true)
		T.equal(a.firstEpic, b.firstEpic)
		T.equal(#a.floors, #Locations)
	end,

	["the table, for the tuning log"] = function()
		warn("\n" .. PacingSim.report(getStudy(), getRares()))
	end,
}
