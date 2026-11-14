--!strict
-- The post-processing look (design: docs/superpowers/specs/2026-11-14-dj-set-immersion-design.md, part C).
-- World/NightLook sets it for the plaza; Controllers/Ambience blends the bloom per room. Every number
-- names its source, or says GUESS: a starting point to tune by eye in Studio.
--
-- Sources: DOCS = create.roblox.com class reference, checked 2026-11-14. VAULT = the fwjelaa vault's
-- stylized lighting notes (as quoted in Config/Skies). GUESS = no source; judge the screenshots.

export type Bloom = { intensity: number, size: number, threshold: number, source: string }

local Look = {}

-- ColorGradingEffect.TonemapperPreset (DOCS): "Default" is the post-2019 look, vivid colour and high
-- contrast, which is what neon against a dark room wants. "Retro" is flat and low-contrast.
Look.tonemapper = "Default"

-- BloomEffect (DOCS: Threshold 1 = only pure white blooms, 0 = everything blooms; Size is a radius in
-- pixels). Only Neon and the brightest lights should glow, so the threshold sits above 1 (VAULT) and
-- rooms, being darker, get a smaller radius so a lit window doesn't wash the booth out.
Look.bloom = {
	plaza = { intensity = 0.55, size = 26, threshold = 1.2, source = "VAULT threshold; size and intensity GUESS" },
	indoor = { intensity = 0.5, size = 20, threshold = 1.25, source = "GUESS" },
	-- Per floor, by sky name (Config/Skies). The frat's string lights are warm and many: a bit
	-- higher threshold so only the neon crown and the strobes glow, not every bulb.
	rooms = {
		fratLoft = { intensity = 0.55, size = 22, threshold = 1.3, source = "GUESS" },
		clubBasement = { intensity = 0.7, size = 24, threshold = 1.15, source = "GUESS: a dark room shows glow best" },
	} :: { [string]: Bloom },
}

-- SunRaysEffect, only seen on the plaza's horizon (GUESS).
Look.sunRays = { intensity = 0.04, spread = 0.5 }

-- Lighting.ShadowSoftness (DOCS: 0..1; softness needs shadow maps, which Realistic lighting uses). GUESS.
Look.shadowSoftness = 0.25

-- "Graphics: light" (Preferences.low, saved as lowGraphics): what the heavier parts do (GUESS).
Look.light = {
	bloomIntensity = 0.6, -- of the full bloom
	bloomSize = 0.5, -- of the full radius: bloom's cost grows with it
	thresholdPlus = 0.1, -- a higher bar, so fewer things glow
	sunRays = false,
}

-- The bloom for a sky ("plaza" for the night outside, else a floor's sky name).
function Look.bloomFor(skyName: string?): Bloom
	if skyName == nil or skyName == "plaza" then
		return Look.bloom.plaza
	end
	return Look.bloom.rooms[skyName] or Look.bloom.indoor
end

return Look
