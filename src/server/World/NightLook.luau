--!strict
-- The plaza's look (GDD: visual style and lighting), from Config/Skies `plaza`: the blue hour after
-- sunset, violet haze, bloom on the neon, a tonemapper and a little extra contrast and colour (the
-- post numbers are in Config/Look). (The module keeps its old name; the plaza used to be at midnight.) Game scripts can't write the lighting mode
-- (LightingStyle, PrioritizeLightingQuality), so it lives in the place. A new place's template
-- brings its own effects, and two Atmospheres or Blooms fight, so those go.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Look = require(ReplicatedStorage.Shared.Config.Look)
local Skies = require(ReplicatedStorage.Shared.Config.Skies)

local NightLook = {}

-- The effects this module owns; Controllers/Ambience waits for the first four by these names.
local OURS = { NightHaze = true, NeonBloom = true, NightGrade = true, DuskRays = true, NightTonemap = true }

local function removeTemplateEffects()
	for _, child in Lighting:GetChildren() do
		if (child:IsA("PostEffect") or child:IsA("Atmosphere")) and not OURS[child.Name] then
			child:Destroy()
		end
	end
end

local function effect<T>(className: string, name: string): T
	local existing = Lighting:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return (existing :: any) :: T
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = Lighting
	return (created :: any) :: T
end

function NightLook.apply()
	removeTemplateEffects()
	local sky = Skies.plaza
	Lighting.ClockTime = sky.clockTime
	Lighting.Brightness = sky.brightness
	Lighting.Ambient = sky.ambient
	Lighting.OutdoorAmbient = sky.outdoorAmbient
	Lighting.ColorShift_Top = sky.shiftTop or Color3.new()
	Lighting.ColorShift_Bottom = sky.shiftBottom or Color3.new()
	Lighting.EnvironmentDiffuseScale = sky.diffuse or 0.35
	Lighting.EnvironmentSpecularScale = sky.specular or 0.6
	Lighting.ExposureCompensation = sky.exposure
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = Look.shadowSoftness

	local atmosphere = effect("Atmosphere", "NightHaze") :: Atmosphere
	atmosphere.Density = sky.haze.density
	atmosphere.Offset = sky.haze.offset
	atmosphere.Color = sky.haze.colour
	atmosphere.Decay = sky.haze.decay
	atmosphere.Glare = sky.haze.glare
	atmosphere.Haze = sky.haze.haze

	-- Full graphics here; each client thins it with Preferences.lowGraphics (Controllers/Ambience).
	local bloom = effect("BloomEffect", "NeonBloom") :: BloomEffect
	local bloomLook = Look.bloomFor("plaza")
	bloom.Intensity = bloomLook.intensity
	bloom.Size = bloomLook.size
	bloom.Threshold = bloomLook.threshold

	-- The tonemapper shapes how the renderer's light turns into screen colour: contrast for the dark rooms.
	local tonemap = effect("ColorGradingEffect", "NightTonemap") :: ColorGradingEffect
	tonemap.TonemapperPreset = Enum.TonemapperPreset[Look.tonemapper]

	-- Faint rays round the sun on the horizon; they only show when it's on screen.
	local rays = effect("SunRaysEffect", "DuskRays") :: SunRaysEffect
	rays.Intensity = Look.sunRays.intensity
	rays.Spread = Look.sunRays.spread

	local grade = effect("ColorCorrectionEffect", "NightGrade") :: ColorCorrectionEffect
	grade.Brightness = 0
	grade.Contrast = sky.grade.contrast
	grade.Saturation = sky.grade.saturation
	grade.TintColor = sky.grade.tint
end

return NightLook
