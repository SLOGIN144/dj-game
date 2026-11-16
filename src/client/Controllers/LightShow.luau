--!strict
-- Drives every plot's lights on its mix's beat and section (GDD: light show; light show 2.0 in
-- docs/superpowers/specs/2026-11-14-dj-set-immersion-design.md, part B). Shared/Lights/LightCue decides what each
-- light does at each moment (a DJ set's build-up darkens the room group by group into one cold colour, the last
-- half beat is black, the drop turns everything on); this finds the lights, measures the moment and applies the
-- cues to parts, lights and beams. It runs for every plot in view from the replicated plan and the "Set"
-- attribute, so visitors see the same show.
--
-- Lights are found in a plot's Items and Shell by their "LightRole" attribute (set from PartSpec.lightRole, and on
-- imported art by art/install.luau from "Glow_<role>" names), else by a "Glow_<role>" name, else by
-- Config/LightCues.artRoles. Imported art keeps the blockout's lights and beams as invisible ghosts
-- (PartFactory.ghost), which are found the same way. Lights a player hasn't bought don't exist, so they stay dark.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local BloomPulse = require(script.Parent.BloomPulse)
local HazeBoost = require(script.Parent.HazeBoost)
local LedWall = require(script.Parent.LedWall)
local LightCue = require(ReplicatedStorage.Shared.Lights.LightCue)
local LightCues = require(ReplicatedStorage.Shared.Config.LightCues)
local Locations = require(ReplicatedStorage.Shared.Config.Locations)
local MixTimeline = require(ReplicatedStorage.Shared.Music.MixTimeline)
local PlotMixes = require(script.Parent.PlotMixes)
local PlotMusic = require(script.Parent.PlotMusic)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Preferences = require(script.Parent.Preferences)
local SetTension = require(script.Parent.SetTension)
local TrackInfo = require(ReplicatedStorage.Shared.Music.TrackInfo)
local Types = require(ReplicatedStorage.Shared.Types)

local LightShow = {}

local VIEW_DISTANCE = 180 -- studs from the camera within which a plot's lights move
local FLASH_SECONDS = 0.8 -- the extra blast from a Perfect press
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local SWEEP_PAN = math.rad(24) -- how far a moving head swings either side at full sweep
local SWEEP_TILT = math.rad(9)
local SWEEP_NOD = math.rad(5) -- how far a moving head nods down on a kick
local FOLDERS = { "Items", "Shell" }
-- Parts of one role within this many studs across the room count as one fixture: imported art keeps the blockout's
-- light as an invisible ghost beside its visible mesh, and the two must chase together.
local INDEX_STEP = 2
local ROLES: { [string]: boolean } = {
	led = true,
	speaker = true,
	spot = true,
	disco = true,
	screen = true,
	neon = true,
	wall = true,
	string = true,
	fill = true,
}

type LightPart = {
	part: BasePart,
	role: Types.LightRole,
	index: number, -- its place among the plot's parts with the same role, left to right across the room
	across: number, -- where it hangs across the room, in INDEX_STEP slots (parts in one slot share an index)
	depth: number, -- 0 at the booth's wall .. 1 at the far wall
	colour: Color3, -- the part's own colour, as built
	light: Light?, -- the PointLight or SpotLight inside it
	brightness: number, -- the light's own brightness, as built
	shadowRank: number, -- 1 for the first spot with a light, 2 for the next... (0 for the rest)
	beam: Beam?, -- a light beam out of it (moving heads, lasers)
	beamBrightness: number,
	beamWidths: Vector2, -- Width0 and Width1 as built
	cage: { Beam }, -- the Neon Club's thin cage beams out of a spot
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
local NO_STYLE: LightCues.FloorStyle = {}

-- The light role of a part: its attribute, or what its imported art name says.
local function roleOf(descendant: Instance): Types.LightRole?
	local role = descendant:GetAttribute("LightRole")
	if typeof(role) == "string" and ROLES[role] then
		return role :: Types.LightRole
	end
	local named = string.match(descendant.Name, "^Glow_(%a+)")
	if named and ROLES[named] then
		return named :: Types.LightRole
	end
	local mapped = LightCues.artRoles[descendant.Name]
	if mapped and ROLES[mapped] then
		return mapped :: Types.LightRole
	end
	return nil
end

-- Where a part is in the plot's room: how far from the booth's wall, 0..1, and its slot across the room.
local function placeOf(plot: Model, part: BasePart): (number, number)
	local half = PlotSpace.size(PlotSpace.locationId(plot)).Z / 2
	local at = PlotSpace.origin(plot):PointToObjectSpace(part.Position)
	return math.clamp((half - at.Z) / math.max(1, 2 * half), 0, 1), math.floor(at.X / INDEX_STEP + 0.5)
end

-- Numbers each role's fixtures from left to right across the room; parts in one slot share a number.
local function numberAcross(parts: { LightPart })
	local slots: { [string]: { number } } = {}
	for _, item in parts do
		local list = slots[item.role] or {}
		slots[item.role] = list
		if not table.find(list, item.across) then
			table.insert(list, item.across)
		end
	end
	for _, list in slots do
		table.sort(list)
	end
	for _, item in parts do
		item.index = table.find(slots[item.role], item.across) or 1
	end
end

local function texture(beam: Beam)
	if LightCues.beamTexture == "" then
		return
	end
	beam.Texture = LightCues.beamTexture
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.Transparency = NumberSequence.new(LightCues.beamTransparency, 1)
end

-- The Neon Club's cage: thin beams fanned out of a spot's beam start, below its own beam, hidden until a drop.
local function makeCage(part: BasePart, beam: Beam): { Beam }
	local start = beam.Attachment0
	if not start then
		return {}
	end
	local cage = LightCues.cage
	local beams: { Beam } = {}
	for k = 1, cage.beams do
		local share = if cage.beams > 1 then (k - 1) / (cage.beams - 1) - 0.5 else 0
		local finish = Instance.new("Attachment")
		finish.Name = "CageEnd" .. k
		finish.Position = start.Position
			+ (CFrame.Angles(math.rad(-cage.tilt), math.rad(share * cage.spread), 0) * Vector3.new(0, 0, -cage.length))
		finish.Parent = part
		local ray = Instance.new("Beam")
		ray.Name = "Cage" .. k
		ray.Attachment0 = start
		ray.Attachment1 = finish
		ray.Width0 = cage.beamWidth
		ray.Width1 = cage.beamWidth
		ray.Transparency = NumberSequence.new(0.35, 1)
		ray.FaceCamera = true
		ray.LightEmission = 1
		ray.LightInfluence = 0
		ray.Segments = 1
		ray.Enabled = false
		texture(ray)
		ray.Parent = part
		table.insert(beams, ray)
	end
	return beams
end

local function scan(plot: Model, entry: PlotLights)
	entry.parts = {}
	entry.dirty = false
	local spotLights = 0
	for _, name in FOLDERS do
		local folder = plot:FindFirstChild(name)
		if not folder then
			continue
		end
		for _, descendant in folder:GetDescendants() do
			if not descendant:IsA("BasePart") then
				continue
			end
			local role = roleOf(descendant)
			if not role then
				continue
			end
			local item = entry.known[descendant]
			if not item then
				local light = descendant:FindFirstChildWhichIsA("Light")
				local beam = descendant:FindFirstChildWhichIsA("Beam")
				if beam then
					texture(beam)
				end
				local depth, across = placeOf(plot, descendant)
				item = {
					part = descendant,
					role = role,
					index = 0,
					across = across,
					depth = depth,
					colour = descendant.Color,
					light = light,
					brightness = if light then light.Brightness else 0,
					shadowRank = 0,
					beam = beam,
					beamBrightness = if beam then beam.Brightness else 1,
					beamWidths = if beam then Vector2.new(beam.Width0, beam.Width1) else Vector2.one,
					cage = if beam and role == "spot" then makeCage(descendant, beam) else {},
					wall = if role == "wall" then LedWall.build(descendant) else nil,
					foundAt = os.clock(),
				}
				entry.known[descendant] = item
			end
			local found = item :: LightPart
			if role == "spot" and found.light then
				spotLights += 1
				found.shadowRank = spotLights
			end
			table.insert(entry.parts, found)
		end
	end
	numberAcross(entry.parts)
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
				-- Only parts and lights change what the show drives (the cage's own beams don't).
				folder.DescendantAdded:Connect(function(added)
					if added:IsA("BasePart") or added:IsA("Light") then
						entry.dirty = true
					end
				end)
				folder.DescendantRemoving:Connect(function(removed)
					if removed:IsA("BasePart") then
						entry.dirty = true
					end
				end)
			end
		end)
	end
	plot:GetAttributeChangedSignal("LocationId"):Connect(function()
		entry.dirty = true
	end)
end

local function palette(locationId: string?): { Color3 }
	local location = PlotSpace.location(locationId)
	return if location then location.lights else Locations[1].lights
end

local function setWidth(beam: Beam, widths: Vector2, share: number)
	beam.Width0 = widths.X * share
	beam.Width1 = widths.Y * share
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
		local beam = item.beam
		if beam then
			beam.Color = ColorSequence.new(item.colour)
			beam.Brightness = item.beamBrightness
			setWidth(beam, item.beamWidths, 1)
		end
		for _, ray in item.cage do
			ray.Enabled = false
		end
		local wall = item.wall
		if wall then
			wall.gui.Enabled = true
		end
		if item.pivot then
			item.part.CFrame = item.pivot
		end
	end
end

local function glow(colour: Color3, amount: number): Color3
	return BLACK:Lerp(colour, math.clamp(amount, 0, 1))
end

-- A light's brightness for a cue's amount: as built at 1, dark at 0.
local function lightLevel(amount: number): number
	return if amount <= 0 then 0 else 0.25 + 0.75 * amount
end

-- The moment of the plot's mix for the cues, or nil without music.
local function momentOf(plot: Model, entry: PlotLights, now: number): (LightCue.Moment?, number)
	local _, main = PlotMixes.at(plot, now)
	local mix = PlotMixes.get(plot)
	if not main or not mix then
		return nil, 0
	end
	local beat = main.beat
	local section = TrackInfo.sectionAt(main.track, beat)
	local sectionIndex = table.find(main.track.sections, section) or 1
	local sectionEnd = TrackInfo.sectionEnd(main.track, sectionIndex, section.startBeat + 64)
	local through = math.clamp((beat - section.startBeat) / math.max(1, sectionEnd - section.startBeat), 0, 1)
	local beatSeconds = 60 / (main.track.bpm * main.speed)

	local lift = 0
	local boost = plot:GetAttribute("Boost")
	if typeof(boost) == "number" and boost > 1 then
		lift = 0.15
	end
	-- A multiplier step's burst: the show runs hotter and on eighth notes, fading back over the burst.
	local sinceBurst = os.clock() - entry.burstAt
	local burst = if sinceBurst < entry.burstSeconds
		then entry.burstStrength * (1 - sinceBurst / entry.burstSeconds)
		else 0
	lift += Balance.Set.cheer.lightIntensity * burst

	local last: MixTimeline.Drop? = nil
	for _, drop in mix.drops do
		if drop.time <= now then
			last = drop
		else
			break
		end
	end
	local toDrop = SetTension.toDrop(plot, now)
	local locationId = PlotSpace.locationId(plot)
	local moment: LightCue.Moment = {
		section = section.kind,
		through = through,
		beat = beat,
		lift = lift,
		fast = burst > 0,
		tension = SetTension.of(plot, now),
		beatsToDrop = if toDrop then toDrop / beatSeconds else nil,
		sinceDrop = if last then (now - last.time) / beatSeconds else nil,
		palette = palette(locationId),
		style = LightCues.floors[locationId or ""] or NO_STYLE,
		low = Preferences.lowGraphics(),
	}
	return moment, burst
end

local function drive(plot: Model, entry: PlotLights, now: number): LightCue.Moment?
	local moment, burst = momentOf(plot, entry, now)
	if not moment then
		rest(entry)
		return nil
	end
	entry.resting = false

	-- The white blast after a Perfect press, or a multiplier step's burst (the drop's own flash is in the cues).
	local blast = 0
	local sinceFlash = os.clock() - entry.flashAt
	if sinceFlash < FLASH_SECONDS then
		blast = entry.flashStrength * (1 - sinceFlash / FLASH_SECONDS)
	end
	blast = math.max(blast, burst * Balance.Set.cheer.lightBlast)

	local beat = moment.beat
	local kick = (1 - beat % 1) ^ 3
	local blown = plot:GetAttribute("SpeakerBlown") == true
	local low = Preferences.lowGraphics() -- no beams, no shadows on low graphics

	for _, item in entry.parts do
		if item.part.Parent == nil then
			entry.dirty = true -- gone (moved on, or streamed out): rescan next frame
			continue
		end
		local cue = LightCue.cue(moment, {
			role = item.role,
			depth = item.depth,
			index = item.index,
			colour = item.colour,
		})
		local amount, tint = cue.amount, cue.colour
		local role = item.role
		if role == "speaker" and blown and amount > 0 then
			amount = if math.random() < 0.12 then 0.7 else 0.04 -- a blown speaker only sputters
		elseif role == "spot" and item.beam and not low and os.clock() - item.foundAt > 1 then
			-- A beam sweeps, as far as the cue says. Neighbours mirror each other.
			item.pivot = item.pivot or item.part.CFrame
			local side = if item.index % 2 == 0 then 1 else -1
			local pan = math.sin(beat * math.pi / 4) * SWEEP_PAN * cue.sweep * side
			-- A nod on every kick, so the heads move on the beat as well as sweeping.
			local tilt = (math.sin(beat * math.pi / 8 + item.index) * SWEEP_TILT + kick * SWEEP_NOD) * cue.sweep
			item.part.CFrame = (item.pivot :: CFrame) * CFrame.Angles(tilt, pan, 0)
		elseif role == "disco" and os.clock() - item.foundAt > 1 then
			-- Spin it once it has finished popping in.
			item.pivot = item.pivot or item.part.CFrame
			local pivot = item.pivot :: CFrame
			item.part.CFrame = pivot * CFrame.Angles(0, os.clock() * (0.5 + 1.5 * math.min(amount, 1)), 0)
		elseif role == "wall" and item.wall ~= nil then
			local wall = item.wall :: LedWall.Wall
			wall.gui.Enabled = amount > 0
			LedWall.draw(wall, {
				beat = beat,
				kick = kick,
				intensity = math.clamp((amount - 0.5) / 0.3, 0, 1),
				drop = moment.section == "drop",
				colours = moment.palette,
				blast = blast,
			})
		end

		item.part.Color = glow(tint, amount):Lerp(WHITE, blast * 0.8)
		local light = item.light
		if light then
			light.Color = tint:Lerp(WHITE, blast * 0.8)
			light.Brightness = item.brightness * lightLevel(amount) * (1 + 2 * blast)
			local shadows = not low and item.shadowRank > 0 and item.shadowRank <= LightCues.shadowSpots
			if light.Shadows ~= shadows then
				light.Shadows = shadows
			end
		end
		local beam = item.beam
		if beam then
			beam.Enabled = not low and amount > 0
			beam.Color = ColorSequence.new(tint:Lerp(WHITE, blast * 0.6))
			beam.Brightness = item.beamBrightness * (0.2 + amount) * (1 + blast)
			setWidth(beam, item.beamWidths, cue.width)
		end
		for _, ray in item.cage do
			ray.Enabled = cue.cage and not low
			if ray.Enabled then
				ray.Color = ColorSequence.new(tint)
				ray.Brightness = item.beamBrightness * (0.4 + amount)
			end
		end
	end
	return moment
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
	RunService.RenderStepped:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local now = PlotMixes.now()
		local eye = camera.CFrame.Position
		local heard = PlotMusic.listening()
		local haze = 0
		local pulse = 0
		for plot, entry in plots do
			if PlotSpace.hearingDistance(plot, eye) > VIEW_DISTANCE then
				continue
			end
			if entry.dirty then
				scan(plot, entry)
			end
			local moment = drive(plot, entry, now)
			if moment and plot == heard then
				haze = LightCue.haze(moment)
				pulse = LightCue.bloomPulse(moment)
			end
		end
		HazeBoost.step(haze, dt)
		BloomPulse.set(pulse)
	end)
end

return LightShow
