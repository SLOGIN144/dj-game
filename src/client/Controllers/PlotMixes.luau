--!strict
-- Every plot's mix plan on this client, decoded from the plot's "MixPlan" attribute (set by the
-- server's Music service), with its drops. The music, lights, guests and the decks UI all read a
-- plot's mix through here, so they agree on every beat.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MixPlanner = require(ReplicatedStorage.Shared.Music.MixPlanner)
local MixTimeline = require(ReplicatedStorage.Shared.Music.MixTimeline)
local TrackInfo = require(ReplicatedStorage.Shared.Music.TrackInfo)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Tracks = require(ReplicatedStorage.Shared.Config.Tracks)
local Types = require(ReplicatedStorage.Shared.Types)

local PlotMixes = {}

-- Fires (plot) when a plot reaches this client. Plots stream in after the client's scripts start,
-- so a controller that only reads plots() once at start misses them: use onPlot instead.
local plotAdded = Signal.new()

PlotMixes.tracks = TrackInfo.byId(Tracks)

export type Entry = {
	plan: { Types.MixSegment },
	drops: { MixTimeline.Drop },
}

local entries: { [Model]: Entry } = {}
local plotList: { Model } = {}

local function watch(plot: Instance)
	if not plot:IsA("Model") or table.find(plotList, plot) then
		return
	end
	table.insert(plotList, plot)
	plotAdded:fire(plot)
	local function update()
		local text = plot:GetAttribute("MixPlan")
		local plan = if typeof(text) == "string" then MixPlanner.decode(text) else nil
		if plan and #plan > 0 then
			entries[plot] = { plan = plan, drops = MixTimeline.drops(plan, PlotMixes.tracks) }
		else
			entries[plot] = nil
		end
	end
	plot:GetAttributeChangedSignal("MixPlan"):Connect(update)
	update()
end

function PlotMixes.start()
	local plots = workspace:WaitForChild("Plaza"):WaitForChild("Plots")
	plots.ChildAdded:Connect(watch)
	for _, plot in plots:GetChildren() do
		watch(plot)
	end
end

-- Every plot on the plaza that has reached this client so far, with or without a mix.
function PlotMixes.plots(): { Model }
	return plotList
end

-- Calls `callback` (in its own thread) for every plot already here and for each one that streams
-- in later.
function PlotMixes.onPlot(callback: (Model) -> ())
	plotAdded:connect(callback)
	for _, plot in plotList do
		task.spawn(callback, plot)
	end
end

function PlotMixes.get(plot: Model): Entry?
	return entries[plot]
end

-- The plot's audible segments at `time` and the one in charge (see MixTimeline.at).
function PlotMixes.at(plot: Model, time: number): ({ MixTimeline.Layer }, MixTimeline.Layer?)
	local entry = entries[plot]
	if not entry then
		return {}, nil
	end
	return MixTimeline.at(entry.plan, PlotMixes.tracks, time)
end

-- The current server time, which every plan is written against.
function PlotMixes.now(): number
	return workspace:GetServerTimeNow()
end

return PlotMixes
