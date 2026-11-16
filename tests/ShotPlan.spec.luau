--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Locations = require(Shared.Config.Locations)
local MixPlanner = require(Shared.Music.MixPlanner)
local MixTimeline = require(Shared.Music.MixTimeline)
local Rng = require(Shared.Util.Rng)
local SetChart = require(Shared.Music.SetChart)
local ShotPlan = require(Shared.Camera.ShotPlan)
local ShotSpace = require(Shared.Camera.ShotSpace)
local Shots = require(Shared.Config.Shots)
local TrackInfo = require(Shared.Music.TrackInfo)
local Tracks = require(Shared.Config.Tracks)
local T = require(script.Parent.TestUtil)

local BAR = 2 -- seconds per bar on the synthetic timelines

-- `count` bars of BAR seconds, the build-up starting on bar `build` and the drop on bar `drop`.
local function timeline(count: number, build: number, drop: number): ShotPlan.Timeline
	local bars = {}
	for bar = 1, count do
		table.insert(bars, 100 + (bar - 1) * BAR)
	end
	return { bars = bars, buildBar = build, dropBar = drop }
end

-- One shot of every kind, and a second wide one.
local ALL: { ShotPlan.Pick } = {
	{ id = "shoulder", kind = "shoulder" },
	{ id = "front", kind = "front" },
	{ id = "wide", kind = "wide" },
	{ id = "wide2", kind = "wide" },
	{ id = "hands", kind = "hands" },
	{ id = "crowd", kind = "crowd" },
	{ id = "orbit", kind = "orbit" },
	{ id = "push", kind = "push" },
}

local function kindOf(id: string): string
	for _, pick in ALL do
		if pick.id == id then
			return pick.kind
		end
	end
	return "?"
end

-- The cuts' bars, and each shot's length in bars (the last one runs to the timeline's last bar).
local function lengths(cuts: { ShotPlan.Cut }, count: number): { [number]: number }
	local result = {}
	for index, cut in cuts do
		local nextBar = if cuts[index + 1] then cuts[index + 1].bar else count
		result[cut.bar] = nextBar - cut.bar
	end
	return result
end

local function cutAt(cuts: { ShotPlan.Cut }, bar: number): ShotPlan.Cut?
	for _, cut in cuts do
		if cut.bar == bar then
			return cut
		end
	end
	return nil
end

-- Every cut in the build-up (from the shot running into it up to the push), in order.
local function buildShots(cuts: { ShotPlan.Cut }, line: ShotPlan.Timeline): { number }
	local result = {}
	local all = lengths(cuts, #line.bars)
	for index, cut in cuts do
		local nextCut = cuts[index + 1]
		local reaches = nextCut and nextCut.bar > line.buildBar
		if reaches and cut.bar < line.dropBar - 1 then
			table.insert(result, all[cut.bar])
		end
	end
	return result
end

local function sameShotTwice(cuts: { ShotPlan.Cut }): boolean
	for index = 2, #cuts do
		if cuts[index].shot == cuts[index - 1].shot then
			return true
		end
	end
	return false
end

local function describe(cuts: { ShotPlan.Cut }): string
	local parts = {}
	for _, cut in cuts do
		table.insert(parts, string.format("%d:%s", cut.bar, cut.shot))
	end
	return table.concat(parts, " ")
end

return {
	["the same seed gives the same plan, another seed another one"] = function()
		local line = timeline(40, 11, 19)
		local one, two = ShotPlan.plan(line, ALL, 7), ShotPlan.plan(line, ALL, 7)
		T.equal(describe(one), describe(two))
		local differs = false
		for seed = 8, 20 do
			if describe(ShotPlan.plan(line, ALL, seed)) ~= describe(one) then
				differs = true
			end
		end
		T.truthy(differs, "another seed picks other shots")
	end,

	["every cut is on a bar line, and before the build-up 8 bars apart from the first bar"] = function()
		local line = timeline(60, 27, 35)
		local cuts = ShotPlan.plan(line, ALL, 3)
		for _, cut in cuts do
			T.equal(cut.time, line.bars[cut.bar], "cut " .. cut.bar .. " on its bar line")
		end
		T.equal(cuts[1].bar, 1, "the first shot starts on the first bar")
		T.equal(cuts[2].bar, 1 + Shots.Cuts.normalBars)
		T.equal(cuts[3].bar, 1 + 2 * Shots.Cuts.normalBars)
		T.equal(cuts[1].moment, "cut")
	end,

	["in the build-up the shots get shorter towards the drop, down to one bar"] = function()
		local line = timeline(40, 11, 19)
		for seed = 1, 10 do
			local cuts = ShotPlan.plan(line, ALL, seed)
			local shots = buildShots(cuts, line)
			T.truthy(#shots >= 3, "several shots in an 8-bar build-up: " .. describe(cuts))
			for index = 2, #shots do
				T.truthy(shots[index] <= shots[index - 1], "never longer than the one before: " .. describe(cuts))
			end
			T.equal(shots[#shots], 1, "the last shot before the push is one bar")
		end
	end,

	["a 16-bar build-up starts with a long shot and still ends in one-bar shots"] = function()
		local line = timeline(60, 19, 35)
		local cuts = ShotPlan.plan(line, ALL, 5)
		local shots = buildShots(cuts, line)
		T.truthy(shots[1] >= 4, "a long first shot: " .. describe(cuts))
		T.equal(shots[#shots], 1)
		for index = 2, #shots do
			T.truthy(shots[index] <= shots[index - 1], describe(cuts))
		end
	end,

	["the bar before the drop is one push-in, with no cut inside it"] = function()
		local line = timeline(40, 11, 19)
		local cuts = ShotPlan.plan(line, ALL, 11)
		local push = cutAt(cuts, 18)
		assert(push, "a cut on the bar before the drop")
		T.equal(push.moment, "push")
		T.equal(kindOf(push.shot), "push")
		for _, cut in cuts do
			T.truthy(cut.bar <= 18 or cut.bar >= 19, "nothing between the push and the drop")
		end
	end,

	["without a push shot the last bar before the drop doesn't cut"] = function()
		local line = timeline(40, 11, 19)
		local noPush = {}
		for _, pick in ALL do
			if pick.kind ~= "push" then
				table.insert(noPush, pick)
			end
		end
		local cuts = ShotPlan.plan(line, noPush, 2)
		T.equal(cutAt(cuts, 18), nil)
		T.truthy(cutAt(cuts, 19) ~= nil, "the drop still cuts")
	end,

	["the drop cuts hard to the wide crowd shot or the DJ from the front"] = function()
		local line = timeline(40, 11, 19)
		for seed = 1, 20 do
			local cuts = ShotPlan.plan(line, ALL, seed)
			local drop = cutAt(cuts, 19)
			assert(drop, "a cut on the drop's bar")
			T.equal(drop.moment, "drop")
			T.equal(drop.time, line.bars[19])
			local kind = kindOf(drop.shot)
			T.truthy(kind == "wide" or kind == "front", "kind " .. kind)
		end
	end,

	["after the drop the cuts come every 8 bars, not on the last bars"] = function()
		local line = timeline(40, 11, 19)
		local cuts = ShotPlan.plan(line, ALL, 4)
		T.truthy(cutAt(cuts, 27) ~= nil, "8 bars after the drop")
		T.truthy(cutAt(cuts, 35) ~= nil, "16 bars after the drop")
		for _, cut in cuts do
			T.truthy(cut.bar <= #line.bars - Shots.Cuts.minBars, "no cut in the last bars: " .. describe(cuts))
		end
	end,

	["never the same shot twice in a row, also with only two shots"] = function()
		local line = timeline(40, 11, 19)
		for seed = 1, 30 do
			T.truthy(not sameShotTwice(ShotPlan.plan(line, ALL, seed)), "seed " .. seed)
		end
		local two = { { id = "wide", kind = "wide" }, { id = "front", kind = "front" } }
		local cuts = ShotPlan.plan(line, two, 9)
		T.truthy(not sameShotTwice(cuts), describe(cuts))
		T.truthy(cutAt(cuts, 19) ~= nil, "the drop cuts")
		local one = ShotPlan.plan(line, { { id = "wide", kind = "wide" } }, 9)
		T.equal(#one, 1, "a single shot is cut to once and runs on")
	end,

	["the bar grid of a real set has its drop on a bar and the build-up after the incoming track starts"] = function()
		local tracks = TrackInfo.byId(Tracks)
		local first, second = Tracks[1], Tracks[2]
		local plan = { MixPlanner.start(first, 1000) }
		local time = MixTimeline.timeAt(plan[1], first, plan[1].dropBeat + 10)
		local a, b = MixPlanner.mixNow(plan, tracks, { second }, Rng.new(3), time, Balance.Set.warmBeats, 8)
		assert(a and b, "the set should start")
		local chart = SetChart.build(a, first, b, second, time, 1)
		local line = ShotPlan.timeline(a, first, b, second, chart.startTime, chart.endTime)
		assert(line, "a timeline")
		local beat = 60 / second.bpm
		for index = 2, #line.bars do
			T.truthy(line.bars[index] - line.bars[index - 1] > beat, "bars more than a beat apart")
		end
		T.truthy(line.bars[1] >= chart.startTime - 0.002, "from the set's start")
		T.truthy(line.bars[#line.bars] <= chart.endTime + 0.002, "to its end")
		T.near(line.bars[line.dropBar], chart.dropTime, 0.002, "the drop is a bar line")
		T.truthy(line.bars[line.buildBar] >= b.startTime - 0.002, "the build-up's bar is after the mix-in")
		T.truthy(line.buildBar == 1 or line.bars[line.buildBar - 1] < b.startTime, "and the first such bar")
		T.truthy(line.dropBar - line.buildBar >= 4, "an 8-bar blend gives several build-up bars")
		local cuts = ShotPlan.plan(line, ALL, 1)
		T.truthy(#cuts >= 5, describe(cuts))
	end,

	["every floor's shots stay inside its room"] = function()
		for _, location in Locations do
			local room = ShotSpace.room(location.id)
			assert(room, "room size for " .. location.id)
			local placed = ShotSpace.placed(location.id)
			local kinds = {}
			for _, entry in placed do
				kinds[entry.shot.kind] = true
				for _, alpha in { 0, 0.25, 0.5, 0.75, 1 } do
					local camera, look = ShotSpace.pose(entry, alpha)
					for _, point in { camera, look } do
						local label =
							string.format("%s %s at %.2f: %s", location.id, entry.shot.id, alpha, tostring(point))
						T.truthy(math.abs(point.X) < room.X - 0.5, label .. " (width)")
						T.truthy(math.abs(point.Z) < room.Z - 0.5, label .. " (depth)")
						T.truthy(point.Y > 0.7 and point.Y < room.Y - 0.5, label .. " (height)")
					end
				end
			end
			T.truthy(kinds.push, location.id .. " has a push shot")
			T.truthy(kinds.wide or kinds.front, location.id .. " has a shot for the drop")
		end
	end,
}
