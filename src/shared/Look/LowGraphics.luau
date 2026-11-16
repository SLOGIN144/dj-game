--!strict
-- What "Graphics: light" (Preferences.low) does to the look's heavy parts. Pure, so a spec covers it.
-- Numbers come from Config/Look `light`.

local Look = require(script.Parent.Parent.Config.Look)

local LowGraphics = {}

-- The bloom to draw: `bloom` as is, or thinner on light graphics.
function LowGraphics.bloom(bloom: Look.Bloom, low: boolean): Look.Bloom
	if not low then
		return bloom
	end
	return {
		intensity = bloom.intensity * Look.light.bloomIntensity,
		size = bloom.size * Look.light.bloomSize,
		threshold = bloom.threshold + Look.light.thresholdPlus,
		source = bloom.source,
	}
end

-- Whether the sun's rays are drawn.
function LowGraphics.sunRays(low: boolean): boolean
	return not low or Look.light.sunRays
end

return LowGraphics
