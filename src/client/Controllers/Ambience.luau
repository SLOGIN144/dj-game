--!strict
-- The sky and light where the player is (GDD: visual style and lighting). The server sets the
-- plaza's look for everyone (World/NightLook, Config/Skies `plaza`). While this client's camera is inside a tower's
-- top floor, Lighting blends to that floor's look (Config/Skies: light, haze and grade; Config/Look: bloom), and
-- back to the night on leaving. With light graphics (Preferences) the bloom is thinner and the sun's rays are off.
-- Lighting changes made on a client only affect that client.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Blockouts = require(ReplicatedStorage.Shared.Config.Blockouts)
local Bounds = require(ReplicatedStorage.Shared.Util.Bounds)
local Look = require(ReplicatedStorage.Shared.Config.Look)
local LowGraphics = require(ReplicatedStorage.Shared.Look.LowGraphics)
local PlotMixes = require(script.Parent.PlotMixes)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Preferences = require(script.Parent.Preferences)
local Skies = require(ReplicatedStorage.Shared.Config.Skies)

local Ambience = {}

local BLEND = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local CHECK_EVERY = 0.25
local ROOM_MARGIN = 1 -- studs around a room's walls that still count as inside
local ROOM_ABOVE = 12 -- the rooms have no ceiling: a camera this far above the walls still counts as inside

type Effects = { haze: Atmosphere?, grade: ColorCorrectionEffect?, bloom: BloomEffect?, rays: SunRaysEffect? }

type Blend = { lighting: { [string]: any }, haze: { [string]: any }, grade: { [string]: any } }

local current: string? = nil -- the sky shown now; nil for the night
local appliedLow: boolean? = nil -- the light-graphics setting the current look was blended for
local appliedPlaying = false -- whether music was playing in the room the current look was blended for
local night: Blend

-- A bloom's properties for a sky (nil = the plaza's night), thinned for light graphics.
local function bloomFor(skyName: string?, low: boolean): { [string]: any }
	local bloom = LowGraphics.bloom(Look.bloomFor(skyName), low)
	return { Intensity = bloom.intensity, Size = bloom.size, Threshold = bloom.threshold }
end

local function snapshot(haze: Atmosphere?, grade: ColorCorrectionEffect?): Blend
	return {
		lighting = {
			ClockTime = Lighting.ClockTime,
			Brightness = Lighting.Brightness,
			Ambient = Lighting.Ambient,
			OutdoorAmbient = Lighting.OutdoorAmbient,
			ExposureCompensation = Lighting.ExposureCompensation,
			ColorShift_Top = Lighting.ColorShift_Top,
			ColorShift_Bottom = Lighting.ColorShift_Bottom,
			EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
			EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
		},
		haze = if haze
			then {
				Color = haze.Color,
				Decay = haze.Decay,
				Density = haze.Density,
				Haze = haze.Haze,
				Glare = haze.Glare,
				Offset = haze.Offset,
			}
			else {},
		grade = if grade
			then { TintColor = grade.TintColor, Saturation = grade.Saturation, Contrast = grade.Contrast }
			else {},
	}
end

local function lookFor(sky: Skies.Sky, show: boolean): Blend
	local dark = if show then sky.show else nil
	return {
		lighting = {
			ClockTime = sky.clockTime,
			Brightness = sky.brightness,
			Ambient = if dark then dark.ambient else sky.ambient,
			OutdoorAmbient = if dark then dark.outdoorAmbient else sky.outdoorAmbient,
			ExposureCompensation = if dark then dark.exposure else sky.exposure,
			ColorShift_Top = sky.shiftTop or Color3.new(),
			ColorShift_Bottom = sky.shiftBottom or Color3.new(),
			EnvironmentDiffuseScale = if dark then dark.diffuse else sky.diffuse or 0.35,
			EnvironmentSpecularScale = if dark then dark.specular else sky.specular or 0.6,
		},
		haze = {
			Color = sky.haze.colour,
			Decay = sky.haze.decay,
			Density = if dark and dark.hazeDensity then dark.hazeDensity else sky.haze.density,
			Haze = sky.haze.haze,
			Glare = sky.haze.glare,
			Offset = sky.haze.offset,
		},
		grade = { TintColor = sky.grade.tint, Saturation = sky.grade.saturation, Contrast = sky.grade.contrast },
	}
end

local function blend(look: Blend, skyName: string?, effects: Effects)
	-- The time of day jumps (a tween from midnight to dusk would pass through noon); the travel
	-- fade covers it. Everything else blends.
	local lighting = table.clone(look.lighting)
	Lighting.ClockTime = lighting.ClockTime
	lighting.ClockTime = nil
	TweenService:Create(Lighting, BLEND, lighting):Play()
	local haze, grade, bloom = effects.haze, effects.grade, effects.bloom
	if haze and next(look.haze) then
		TweenService:Create(haze, BLEND, look.haze):Play()
	end
	if grade and next(look.grade) then
		TweenService:Create(grade, BLEND, look.grade):Play()
	end
	local low = Preferences.lowGraphics()
	if bloom then
		TweenService:Create(bloom, BLEND, bloomFor(skyName, low)):Play()
	end
	if effects.rays then
		effects.rays.Enabled = LowGraphics.sunRays(low)
	end
end

-- Each location's room as a box in plot space (its shell's bounds), worked out once.
local rooms: { [string]: { low: Vector3, high: Vector3 } } = {}
local function insideRoom(locationId: string, origin: CFrame, position: Vector3): boolean
	local room = rooms[locationId]
	if not room then
		local blockout = Blockouts[locationId]
		if not blockout then
			return false
		end
		local low, high = Bounds.ofSpecs(blockout.shell)
		room = { low = low, high = high }
		rooms[locationId] = room
	end
	local at = origin:PointToObjectSpace(position)
	return at.X >= room.low.X - ROOM_MARGIN
		and at.X <= room.high.X + ROOM_MARGIN
		and at.Z >= room.low.Z - ROOM_MARGIN
		and at.Z <= room.high.Z + ROOM_MARGIN
		and at.Y >= room.low.Y - ROOM_MARGIN
		and at.Y <= room.high.Y + ROOM_ABOVE
end

local function skyOf(locationId: string?): string?
	local location = PlotSpace.location(locationId)
	return if location then location.sky else nil
end

-- The look for where the camera is: a floor's, or nil for the plaza's night.
-- Also whether music plays in that room: then it goes dark and the light show lights it (Config/Skies `show`).
local function skyHere(position: Vector3): (string?, boolean)
	for _, plot in PlotMixes.plots() do
		local locationId = PlotSpace.locationId(plot)
		if not locationId then
			continue
		end
		if insideRoom(locationId, PlotSpace.origin(plot), position) then
			local _, main = PlotMixes.at(plot, PlotMixes.now())
			return skyOf(locationId), main ~= nil
		end
	end
	return nil, false
end

function Ambience.start()
	task.spawn(function()
		local haze = Lighting:WaitForChild("NightHaze", 10) :: Atmosphere?
		local grade = Lighting:WaitForChild("NightGrade", 10) :: ColorCorrectionEffect?
		local bloom = Lighting:WaitForChild("NeonBloom", 10) :: BloomEffect?
		local rays = Lighting:WaitForChild("DuskRays", 10) :: SunRaysEffect?
		local effects: Effects = { haze = haze, grade = grade, bloom = bloom, rays = rays }
		night = snapshot(haze, grade)
		local elapsed = 0
		RunService.Heartbeat:Connect(function(dt)
			elapsed += dt
			if elapsed < CHECK_EVERY then
				return
			end
			elapsed = 0
			local camera = workspace.CurrentCamera
			if not camera then
				return
			end
			local wanted, playing = skyHere(camera.CFrame.Position)
			local low = Preferences.lowGraphics()
			if wanted == current and low == appliedLow and playing == appliedPlaying then
				return
			end
			current = wanted
			appliedLow = low
			appliedPlaying = playing
			local sky = if wanted then Skies[wanted] else nil
			blend(if sky then lookFor(sky, playing) else night, wanted, effects)
		end)
	end)
end

return Ambience
