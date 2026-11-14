--!strict
-- Drives every plot's bought lights on its mix's beat and section (GDD: light show): calm in the
-- intro and breakdown, rising through the build, full blast with a colour flip each bar on the
-- drop, and a white blast on the drop's first beat. It runs for every plot in view from the
-- replicated plan, so visitors see the same show. Parts are found by their "LightRole" attribute
-- (set from PartSpec.lightRole); lights a player hasn't bought don't exist, so they stay dark.
-- Spots with a beam (moving heads, lasers) sweep it across the room on the beat.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Locations = require(ReplicatedStorage.Shared.Config.Locations)
local MixTimeline = require(ReplicatedStorage.Shared.Music.MixTimeline)
local LedWall = require(script.Parent.LedWall)
local PlotMixes = require(script.Parent.PlotMixes)
local Preferences = require(script.Parent.Preferences)
local SetTension = require(script.Parent.SetTension)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local TrackInfo = require(ReplicatedStorage.Shared.Music.TrackInfo)
local Types = require(ReplicatedStorage.Shared.Types)

local LightShow = {}

local VIEW_DISTANCE = 180 -- studs from the camera within which a plot's lights move
local DROP_BLAST_BEATS = 1.5 -- how long the white blast on a drop's first beat lasts
local FLASH_SECONDS = 0.8 -- the extra blast from a Perfect press
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local SWEEP_PAN = math.rad(24) -- how far a moving head swings either side on a drop
local SWEEP_TILT = math.rad(9)
local FOLDERS = { "Items" }

local SECTION_INTENSITY: { [Types.SectionKind]: number } = {
	intro = 0.35,
	build = 0.5,
	drop = 1,
	breakdown = 0.25,
	outro = 0.35,
}

type LightPart = {
	part: BasePart,
	role: Types.LightRole,
	index: number, -- its place among the plot's parts with the same role
	colour: Color3, -- the part's own colour, as built
	light: Light?, -- the PointLight or SpotLight inside it
	brightness: number, -- the light's own brightness, as built
	beam: Beam?, -- a light beam out of it (moving heads, lasers)
	beamBrightness: number,
	wall: LedWall.Wall?, -- the picture on an LED wall
	foundAt: number,
	pivot: CFrame?, -- the disco ball's or moving head's resting CFrame
}

type PlotLights = {
	parts: { LightPart },
	known: { [BasePart]: LightPart }, -- every part seen, so a rescan keeps what it looked like as built
	dirty: boolean,
	resting: boolean,
	flashAt: number,
	flashStrength: number,
	burstAt: number, -- a DJ set's multiplier step: brighter and faster for a moment (LightShow.burst)
	burstSeconds: number,
	burstStrength: number,
}

local plots: { [Model]: PlotLights } = {}
local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local function scan(plot: Model, entry: PlotLights)
	entry.parts = {}
	entry.dirty = false
	local counts: { [string]: number } = {}
	for _, name in FOLDERS do
		local folder = plot:FindFirstChild(name)
		if not folder then
			continue
		end
		for _, descendant in folder:GetDescendants() do
			local role = descendant:GetAttribute("LightRole")
			if descendant:IsA("BasePart") and typeof(role) == "string" then
				counts[role] = (counts[role] or 0) + 1
				local item = entry.known[descendant]
				if not item then
					local light = descendant:FindFirstChildWhichIsA("Light")
					local beam = descendant:FindFirstChildWhichIsA("Beam")
					item = {
						part = descendant,
						role = role :: Types.LightRole,
						index = 0,
						colour = descendant.Color,
						light = light,
						brightness = if light then light.Brightness else 0,
						beam = beam,
						beamBrightness = if beam then beam.Brightness else 1,
						wall = if role == "wall" then LedWall.build(descendant) else nil,
						foundAt = os.clock(),
					}
					entry.known[descendant] = item
				end
				local found = item :: LightPart
				found.index = counts[role]
				table.insert(entry.parts, found)
			end
		end
	end
end

local function watch(plot: Model)
	local entry: PlotLights = {
		parts = {},
		known = setmetatable({}, { __mode = "k" }) :: any,
		dirty = true,
		resting = true,
		flashAt = -math.huge,
		flashStrength = 0,
		burstAt = -math.huge,
		burstSeconds = 0,
		burstStrength = 0,
	}
	plots[plot] = entry
	for _, name in FOLDERS do
		task.spawn(function()
			local folder = plot:WaitForChild(name, 10)
			if folder then
				folder.DescendantAdded:Connect(function()
					entry.dirty = true
				end)
				folder.DescendantRemoving:Connect(function()
					entry.dirty = true
				end)
			end
		end)
	end
end

local function palette(locationId: string?): { Color3 }
	local location = PlotSpace.location(locationId)
	return if location then location.lights else Locations[1].lights
end

-- Puts every light back to how it was built (no music on the plot).
local function rest(entry: PlotLights)
	if entry.resting then
		return
	end
	entry.resting = true
	for _, item in entry.parts do
		item.part.Color = item.colour
		if item.light then
			item.light.Brightness = item.brightness
		end
		if item.beam then
			item.beam.Color = ColorSequence.new(item.colour)
			item.beam.Brightness = item.beamBrightness
		end
		if item.pivot then
			item.part.CFrame = item.pivot
		end
	end
end

local function glow(colour: Color3, amount: number): Color3
	return BLACK:Lerp(colour, math.clamp(amount, 0, 1))
end

local function drive(plot: Model, entry: PlotLights, now: number)
	local _, main = PlotMixes.at(plot, now)
	local mix = PlotMixes.get(plot)
	if not main or not mix then
		rest(entry)
		return
	end
	entry.resting = false

	local beat = main.beat
	local sections = main.track.sections
	local section = TrackInfo.sectionAt(main.track, beat)
	local kind: Types.SectionKind = section.kind
	local phase = beat % 1
	local kick = (1 - phase) ^ 3
	local bar = math.floor(beat / 4)
	local beatSeconds = 60 / (main.track.bpm * main.speed)

	-- How far through its section the mix is, for the build's rise.
	local sectionIndex = table.find(sections, section) or 1
	local sectionEnd = TrackInfo.sectionEnd(main.track, sectionIndex, section.startBeat + 64)
	local through = math.clamp((beat - section.startBeat) / math.max(1, sectionEnd - section.startBeat), 0, 1)

	local intensity = SECTION_INTENSITY[kind]
	if kind == "build" then
		intensity = 0.4 + 0.5 * through
		if through > 0.75 then
			kick = (1 - (beat * 2) % 1) ^ 3 -- eighth notes in the last stretch before the drop
		end
	end
	local boost = plot:GetAttribute("Boost")
	if typeof(boost) == "number" and boost > 1 then
		intensity = math.min(1.15, intensity + 0.15)
	end
	-- A multiplier step's burst: the show runs hotter and on eighth notes, fading back over the burst.
	local sinceBurst = os.clock() - entry.burstAt
	local burst = if sinceBurst < entry.burstSeconds
		then entry.burstStrength * (1 - sinceBurst / entry.burstSeconds)
		else 0
	if burst > 0 then
		intensity = math.min(1.3, intensity + Balance.Set.cheer.lightIntensity * burst)
		kick = math.max(kick, (1 - (beat * 2) % 1) ^ 3)
	end

	-- A DJ set's build-up: the room dims towards the drop while the spots pulse on eighth notes.
	local tension = SetTension.of(plot, now)
	local eighth = (1 - (beat * 2) % 1) ^ 3

	-- White blast on a drop's first beat, and a bigger one after a Perfect press.
	local blast = 0
	local last: MixTimeline.Drop? = nil
	for _, drop in mix.drops do
		if drop.time <= now then
			last = drop
		else
			break
		end
	end
	if last and now - last.time < DROP_BLAST_BEATS * beatSeconds then
		blast = 1 - (now - last.time) / (DROP_BLAST_BEATS * beatSeconds)
	end
	local sinceFlash = os.clock() - entry.flashAt
	if sinceFlash < FLASH_SECONDS then
		blast = math.max(blast, entry.flashStrength * (1 - sinceFlash / FLASH_SECONDS))
	end
	blast = math.max(blast, burst * Balance.Set.cheer.lightBlast)

	local blown = plot:GetAttribute("SpeakerBlown") == true
	local low = Preferences.lowGraphics() -- no beams on low graphics
	local locationId = PlotSpace.locationId(plot)
	local function wash(colours: { Color3 }): Color3
		if kind == "drop" then
			return colours[bar % #colours + 1]
		elseif kind == "breakdown" then
			return colours[1]:Lerp(colours[#colours], 0.5 + 0.5 * math.sin(beat * math.pi / 16))
		end
		return colours[1]
	end
	local colours = palette(locationId)
	local colour = wash(colours)

	for _, item in entry.parts do
		if item.part.Parent == nil then
			entry.dirty = true -- gone (moved on, or streamed out): rescan next frame
			continue
		end
		local amount, tint = 1, colour
		local role = item.role
		if role == "led" then
			amount = 0.35 + 0.65 * intensity * (0.6 + 0.4 * kick)
		elseif role == "speaker" then
			amount = 0.2 + 0.8 * kick * math.sqrt(intensity)
			if blown then
				amount = if math.random() < 0.12 then 0.7 else 0.04 -- a blown speaker only sputters
			end
		elseif role == "spot" then
			tint = item.colour
			if kind == "drop" then
				local mine = (math.floor(beat) + item.index) % 2 == 0
				amount = if mine then 0.3 + 0.7 * kick else 0.12
				tint = item.colour:Lerp(WHITE, 0.4 * kick)
			elseif kind == "build" then
				amount = 0.25 + 0.6 * kick * intensity
			else
				amount = 0.15
			end
			-- A beam sweeps: wide on the drop, a slow sway otherwise. Neighbours mirror each other.
			if item.beam and not low and os.clock() - item.foundAt > 1 then
				item.pivot = item.pivot or item.part.CFrame
				local side = if item.index % 2 == 0 then 1 else -1
				local reach = if kind == "drop" then 1 elseif kind == "build" then 0.5 + 0.4 * through else 0.25
				local pan = math.sin(beat * math.pi / 4) * SWEEP_PAN * reach * side
				local tilt = math.sin(beat * math.pi / 8 + item.index) * SWEEP_TILT * reach
				item.part.CFrame = (item.pivot :: CFrame) * CFrame.Angles(tilt, pan, 0)
			end
		elseif role == "disco" then
			tint = item.colour
			amount = if kind == "drop" then 0.6 + 0.4 * kick else 0.35
			-- Spin it once it has finished popping in.
			if os.clock() - item.foundAt > 1 then
				item.pivot = item.pivot or item.part.CFrame
				local pivot = item.pivot :: CFrame
				item.part.CFrame = pivot * CFrame.Angles(0, os.clock() * (0.5 + 1.5 * intensity), 0)
			end
		elseif role == "screen" then
			tint = item.colour
			amount = 0.6 + 0.4 * kick * intensity
		elseif role == "wall" then
			tint = item.colour
			amount = 0.5 + 0.3 * intensity
			local wall = item.wall
			if wall then
				LedWall.draw(wall, {
					beat = beat,
					kick = kick,
					intensity = intensity,
					drop = kind == "drop",
					colours = colours,
					blast = blast,
				})
			end
		elseif role == "neon" then
			tint = item.colour
			amount = if kind == "drop" then 0.6 + 0.4 * kick else 0.75
		end

		if tension > 0 then
			if role == "spot" then
				amount = math.max(amount, tension * (0.3 + 0.7 * eighth))
			else
				amount *= 1 - Balance.Set.cheer.tensionDim * tension
			end
		end

		local final = glow(tint, amount):Lerp(WHITE, blast * 0.8)
		item.part.Color = final
		local light = item.light
		if light then
			light.Color = tint:Lerp(WHITE, blast * 0.8)
			light.Brightness = item.brightness * (0.25 + amount) * (1 + 2 * blast)
		end
		local beam = item.beam
		if beam then
			beam.Enabled = not low
			beam.Color = ColorSequence.new(tint:Lerp(WHITE, blast * 0.6))
			beam.Brightness = item.beamBrightness * (0.2 + amount) * (1 + blast)
		end
	end
end

-- An extra white blast on a plot, e.g. for a Perfect drop press.
function LightShow.flash(plot: Model, strength: number)
	local entry = plots[plot]
	if entry then
		entry.flashAt = os.clock()
		entry.flashStrength = math.clamp(strength, 0, 1.5)
	end
end

-- A DJ set's multiplier step on a plot: brighter and faster for a moment, longer and stronger for a higher step
-- (Balance.Set.cheer), and softer with low graphics or on a phone.
function LightShow.burst(plot: Model, step: number)
	local entry = plots[plot]
	if not entry then
		return
	end
	local cheer = Balance.Set.cheer
	step = math.min(step, cheer.maxStep)
	local strength = math.clamp(cheer.lightStrength * step, 0, 1)
	if phone or Preferences.lowGraphics() then
		strength *= cheer.lowShare
	end
	entry.burstAt = os.clock()
	entry.burstSeconds = cheer.lightSeconds + cheer.lightPerStep * step
	entry.burstStrength = strength
end

function LightShow.start()
	-- Plots stream in after this starts; each is watched when it arrives.
	PlotMixes.onPlot(watch)
	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local now = PlotMixes.now()
		local eye = camera.CFrame.Position
		for plot, entry in plots do
			if PlotSpace.hearingDistance(plot, eye) > VIEW_DISTANCE then
				continue
			end
			if entry.dirty then
				scan(plot, entry)
			end
			drive(plot, entry, now)
		end
	end)
end

return LightShow
