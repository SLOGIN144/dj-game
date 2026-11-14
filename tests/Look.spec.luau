--!strict
-- The look's numbers (Config/Look), the light-graphics rules (Look/LowGraphics) and which art parts get
-- which MaterialVariant (Config/Materials).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Look = require(Shared.Config.Look)
local LowGraphics = require(Shared.Look.LowGraphics)
local Materials = require(Shared.Config.Materials)
local Skies = require(Shared.Config.Skies)
local T = require(script.Parent.TestUtil)

local function inRange(bloom: Look.Bloom, label: string)
	T.truthy(bloom.intensity >= 0 and bloom.intensity <= 3, label .. " intensity")
	T.truthy(bloom.size >= 0 and bloom.size <= 56, label .. " size")
	T.truthy(bloom.threshold >= 0 and bloom.threshold <= 3, label .. " threshold")
	T.truthy(#bloom.source > 0, label .. " names its source")
end

return {
	["every bloom is in range and names its source"] = function()
		inRange(Look.bloom.plaza, "plaza")
		inRange(Look.bloom.indoor, "indoor")
		for name, bloom in Look.bloom.rooms do
			inRange(bloom, name)
			T.truthy(Skies[name] ~= nil, "a bloom for a real sky: " .. name)
		end
	end,

	["every sky resolves to a bloom"] = function()
		for name in Skies do
			inRange(Look.bloomFor(name), name)
		end
		T.equal(Look.bloomFor(nil), Look.bloom.plaza)
	end,

	["the tonemapper is a real preset name"] = function()
		T.truthy(Look.tonemapper == "Default" or Look.tonemapper == "Retro", "Default or Retro")
	end,

	["light graphics never draw more bloom than full"] = function()
		for _, bloom in { Look.bloom.plaza, Look.bloom.indoor, Look.bloomFor("fratLoft") } do
			local light = LowGraphics.bloom(bloom, true)
			T.truthy(light.intensity <= bloom.intensity, "intensity")
			T.truthy(light.size <= bloom.size, "size")
			T.truthy(light.threshold >= bloom.threshold, "threshold")
			T.equal(LowGraphics.bloom(bloom, false), bloom, "full graphics change nothing")
		end
	end,

	["the sun's rays only go off on light graphics"] = function()
		T.truthy(LowGraphics.sunRays(false), "rays on at full")
		T.equal(LowGraphics.sunRays(true), Look.light.sunRays)
	end,

	["brick, wood and floor of the frat club get their variants"] = function()
		T.equal(Materials.variantFor("frat", "Bricks__Brick"), "FratBrick")
		T.equal(Materials.variantFor("frat", "SolidFireplace__Brick"), "FratBrick")
		T.equal(Materials.variantFor("frat", "Floor__WoodPlanks"), "FratFloor")
		T.equal(Materials.variantFor("frat", "Ceiling__WoodPlanks"), "FratWood")
		T.equal(Materials.variantFor("frat", "Top__WoodPlanks"), "FratWood")
		T.equal(Materials.variantFor("frat", "Rug__Fabric"), nil)
		T.equal(Materials.variantFor("dorm", "Bricks__Brick"), nil)
	end,

	["every variant the rules hand out is defined once, with its three maps"] = function()
		local defined = {}
		for _, variant in Materials.variants do
			T.truthy(not defined[variant.name], "unique " .. variant.name)
			defined[variant.name] = true
			T.truthy(variant.studsPerTile > 0, "tile size of " .. variant.name)
			T.truthy(variant.files.color ~= "" and variant.files.normal ~= "" and variant.files.roughness ~= "", "maps")
		end
		for _, part in { "Bricks__Brick", "Floor__WoodPlanks", "Top__WoodPlanks" } do
			local name = Materials.variantFor("frat", part)
			T.truthy(name ~= nil and defined[name], "a defined variant for " .. part)
		end
	end,
}
