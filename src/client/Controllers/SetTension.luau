--!strict
-- How far a plot's DJ set is through its build-up, 0..1 (0 outside one), for the club's rising tension
-- (docs/superpowers/specs/2026-11-13-build-up-hold-design.md): Controllers/LightShow dims the room towards the drop
-- and Controllers/Guests dances harder. Worked out from the plot's "Set" fingerprint and its mix plan, which every
-- client has, so the owner and the visitors see the same build.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MixTimeline = require(ReplicatedStorage.Shared.Music.MixTimeline)
local PlotMixes = require(script.Parent.PlotMixes)
local SetChart = require(ReplicatedStorage.Shared.Music.SetChart)

local SetTension = {}

type Window = { text: string, buildTime: number, dropTime: number }

-- The build-up of the set each plot last showed. Plain keys, cleaned when the plot goes (weak keys lose Instances).
local windows: { [Model]: Window } = {}

local function window(plot: Model, text: string): Window?
	local known = windows[plot]
	if known and known.text == text then
		return known
	end
	local info = SetChart.decode(text)
	local entry = PlotMixes.get(plot)
	if not info or not entry then
		return nil
	end
	for _, segment in entry.plan do
		local track = PlotMixes.tracks[segment.trackId]
		if segment.n == info.b and track and segment.trackId == info.trackId then
			local found = {
				text = text,
				buildTime = segment.startTime,
				dropTime = MixTimeline.dropTime(segment, track),
			}
			if known == nil then
				plot.Destroying:Once(function()
					windows[plot] = nil
				end)
			end
			windows[plot] = found
			return found
		end
	end
	return nil -- the plan with the set's incoming track hasn't arrived yet
end

function SetTension.of(plot: Model, now: number): number
	local text = plot:GetAttribute("Set")
	if typeof(text) ~= "string" then
		return 0
	end
	local found = window(plot, text)
	if not found or now < found.buildTime or now >= found.dropTime then
		return 0
	end
	return (now - found.buildTime) / math.max(0.001, found.dropTime - found.buildTime)
end

-- Seconds left to the drop while the plot's DJ set is in its build-up; nil outside one (the light show's blackout on
-- the last half beat, Shared/Lights/LightCue).
function SetTension.toDrop(plot: Model, now: number): number?
	local text = plot:GetAttribute("Set")
	if typeof(text) ~= "string" then
		return nil
	end
	local found = window(plot, text)
	if not found or now < found.buildTime or now >= found.dropTime then
		return nil
	end
	return found.dropTime - now
end

return SetTension
