--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local LightCue = require(Shared.Lights.LightCue)
local LightCues = require(Shared.Config.LightCues)
local Types = require(Shared.Types)
local T = require(script.Parent.TestUtil)

local rgb = Color3.fromRGB
local PALETTE = { rgb(255, 150, 60), rgb(255, 70, 200), rgb(150, 90, 255) }
local WARM = rgb(255, 180, 100)
local ROLES: { Types.LightRole } = { "led", "speaker", "spot", "disco", "screen", "neon", "wall", "string", "fill" }

local function moment(overrides: { [string]: any }?): LightCue.Moment
	local base: { [string]: any } = {
		section = "intro",
		through = 0.5,
		beat = 64.25,
		lift = 0,
		fast = false,
		tension = 0,
		beatsToDrop = nil,
		sinceDrop = nil,
		palette = PALETTE,
		style = {},
	}
	for key, value in overrides or {} do
		base[key] = value
	end
	return base :: any
end

-- A build-up moment `tension` through a 32-beat build-up.
local function buildUp(tension: number, overrides: { [string]: any }?): LightCue.Moment
	local values: { [string]: any } = {
		section = "build",
		tension = tension,
		beatsToDrop = 32 * (1 - tension),
		beat = 100 + 32 * tension,
	}
	for key, value in overrides or {} do
		values[key] = value
	end
	return moment(values)
end

local function light(role: Types.LightRole, depth: number?, index: number?, colour: Color3?): LightCue.Light
	return { role = role, depth = depth or 0.5, index = index or 1, colour = colour or WARM }
end

local function same(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 1e-3
end

-- The tension at which a light of `depth` goes dark, found by stepping through the build-up.
local function darkAt(depth: number): number
	for step = 0, 1000 do
		local tension = step / 1000
		if LightCue.cue(buildUp(tension), light("fill", depth)).amount == 0 then
			return tension
		end
	end
	return math.huge
end

return {
	["normal: warm string lights on, soft spots, the neon glowing"] = function()
		local now = moment()
		local strings = LightCue.cue(now, light("string"))
		T.truthy(strings.amount >= 0.8, "strings on")
		T.truthy(same(strings.colour, WARM), "strings keep their warm colour")
		local spot = LightCue.cue(now, light("spot"))
		T.truthy(spot.amount > 0 and spot.amount < 0.3, "soft spots")
		T.truthy(LightCue.cue(now, light("neon")).amount >= 0.7, "neon glowing")
		T.equal(spot.width, 1, "beams as built")
		T.equal(spot.cage, false)
	end,

	["the build-up switches the room off from the far end towards the booth"] = function()
		local far, middle, near = darkAt(1), darkAt(0.5), darkAt(0)
		T.truthy(far < middle and middle < near, ("far %s, middle %s, near %s"):format(far, middle, near))
		T.truthy(near <= LightCues.offTo + 1e-6, "the nearest group is dark by offTo")
		T.near(far, LightCues.offFrom, 0.002, "the farthest group goes first, at offFrom")
	end,

	["lights in one band switch off together, and stay off"] = function()
		local a, b = darkAt(0.99), darkAt(0.76)
		T.equal(a, b, "one group")
		for step = 0, 20 do
			local tension = darkAt(0.3) + step * 0.01
			if tension < 1 then
				T.equal(LightCue.cue(buildUp(tension), light("led", 0.3)).amount, 0, "still off at " .. tension)
			end
		end
	end,

	["the spots stay on through the build-up and the strings go dark"] = function()
		local late = buildUp(0.9)
		T.truthy(LightCue.cue(late, light("spot", 0)).amount > 0)
		T.equal(LightCue.cue(late, light("string", 0)).amount, 0)
	end,

	["everything shifts to one cold colour"] = function()
		local late = buildUp(0.95)
		local a = LightCue.cue(late, light("spot", 0, 1, rgb(255, 0, 0))).colour
		local b = LightCue.cue(late, light("spot", 0, 2, rgb(0, 255, 0))).colour
		T.truthy(same(a, b), "two spots of different colours end up the same")
		local early = LightCue.cue(buildUp(0.05), light("spot", 0, 1, rgb(255, 0, 0))).colour
		T.truthy(not same(early, a), "not cold yet at the start")
	end,

	["beams narrow towards the drop"] = function()
		local widths = {}
		for _, tension in { 0.01, 0.3, 0.6, 0.95 } do
			table.insert(widths, LightCue.cue(buildUp(tension), light("spot", 0)).width)
		end
		for index = 2, #widths do
			T.truthy(widths[index] < widths[index - 1], "narrower at step " .. index)
		end
		T.near(widths[#widths], 1 + (LightCues.narrowWidth - 1) * 0.95, 1e-6)
	end,

	["the strobe ticks faster with the roll"] = function()
		local function ticks(tension: number): number
			local count, was = 0, 0
			for step = 0, 399 do
				local lit = LightCue.strobe(step / 100, tension)
				if lit > 0 and was == 0 then
					count += 1
				end
				was = lit
			end
			return count
		end
		local early, middle, late = ticks(0.1), ticks(0.5), ticks(0.95)
		T.equal(early, 2, "every 2 beats over 4 beats")
		T.equal(middle, 4, "every beat")
		T.equal(late, 8, "every half beat")
	end,

	["the last half beat is black for every light"] = function()
		local last = buildUp(0.99, { beatsToDrop = 0.4 })
		for _, role in ROLES do
			for _, depth in { 0, 0.5, 1 } do
				T.equal(LightCue.cue(last, light(role, depth)).amount, 0, role)
			end
		end
		local before = buildUp(0.98, { beatsToDrop = 0.6, beat = 131.4 - 0.6 })
		local lit = false
		for step = 0, 9 do
			local at = buildUp(0.98, { beatsToDrop = 0.6, beat = 131 + step * 0.05 })
			lit = lit or LightCue.cue(at, light("spot", 0)).amount > LightCues.spotBuildBase
		end
		T.truthy(LightCue.cue(before, light("spot", 0)).amount > 0, "half a beat earlier is not black")
		T.truthy(lit, "the strobe still ticks just before the blackout")
	end,

	["the drop: everything on at once, white, wide and in every colour"] = function()
		local drop = moment({ section = "drop", sinceDrop = 0.05, beat = 132.05 })
		for _, role in ROLES do
			local cue = LightCue.cue(drop, light(role, 1))
			T.truthy(cue.amount >= 1, role .. " full on")
		end
		local spot = LightCue.cue(drop, light("spot", 0, 1))
		T.truthy(spot.width >= LightCues.fanWidth - 1e-6, "beams fanned wide")
		T.truthy(spot.colour.R > 0.8 and spot.colour.G > 0.8 and spot.colour.B > 0.8, "a white flash")
		local later = moment({ section = "drop", sinceDrop = 0.9, beat = 132.9 })
		local one = LightCue.cue(later, light("spot", 0, 1)).colour
		local two = LightCue.cue(later, light("spot", 0, 2)).colour
		T.truthy(not same(one, two), "neighbouring spots in different colours")
	end,

	["after the flash the spots chase on the beats"] = function()
		local function litOn(beat: number): { number }
			local lit = {}
			for index = 1, LightCues.chaseSteps do
				local now = moment({ section = "drop", sinceDrop = 8 + beat % 1, beat = 140 + beat })
				if LightCue.cue(now, light("spot", 0, index)).amount > 0.3 then
					table.insert(lit, index)
				end
			end
			return lit
		end
		local first, second = litOn(0), litOn(1)
		T.equal(#first, 1, "one spot of each chase group")
		T.equal(#second, 1)
		T.truthy(first[1] ~= second[1], "the chase moves on the next beat")
		T.equal(LightCue.cue(moment({ section = "drop", sinceDrop = 8 }), light("spot")).width, LightCues.dropWidth)
	end,

	["the strings flash on the kick in a drop"] = function()
		local onBeat = LightCue.cue(moment({ section = "drop", sinceDrop = 8, beat = 140 }), light("string"))
		local offBeat = LightCue.cue(moment({ section = "drop", sinceDrop = 8.7, beat = 140.7 }), light("string"))
		T.truthy(onBeat.amount > offBeat.amount + 0.4, "flashing")
	end,

	["a floor with the cage style throws narrow beams in one colour"] = function()
		local cage = moment({ section = "drop", sinceDrop = 8, beat = 140, style = { cage = true } })
		local a = LightCue.cue(cage, light("spot", 0, 1, rgb(255, 0, 0)))
		local b = LightCue.cue(cage, light("spot", 0, 2, rgb(0, 255, 0)))
		T.equal(a.cage, true)
		T.truthy(same(a.colour, b.colour) and same(a.colour, PALETTE[1]), "one colour")
		T.equal(a.width, LightCues.cage.width)
		T.equal(LightCue.cue(moment({ section = "drop", sinceDrop = 8 }), light("spot")).cage, false, "only there")
		local flash = moment({ section = "drop", sinceDrop = 0.1, style = { cage = true } })
		T.equal(LightCue.cue(flash, light("spot")).cage, false, "not in the white flash")
	end,

	["haze thickens through the build-up and clears after the drop"] = function()
		T.equal(LightCue.haze(moment()), 0)
		T.truthy(LightCue.haze(buildUp(0.8)) > LightCue.haze(buildUp(0.2)))
		local justAfter = LightCue.haze(moment({ section = "drop", sinceDrop = 1 }))
		local later = LightCue.haze(moment({ section = "drop", sinceDrop = LightCues.hazeFadeBeats }))
		T.truthy(justAfter > 0.5, "still hazy just after")
		T.equal(later, 0, "clear later")
	end,

	["an ordinary mix's build section rises without switching off"] = function()
		local early = LightCue.cue(moment({ section = "build", through = 0.1 }), light("led", 1))
		local late = LightCue.cue(moment({ section = "build", through = 0.9 }), light("led", 1))
		T.truthy(early.amount > 0 and late.amount > early.amount)
	end,

	["the numbers make sense"] = function()
		T.truthy(LightCues.offFrom < LightCues.offTo and LightCues.offTo <= 1)
		T.truthy(LightCues.narrowWidth < 1 and LightCues.fanWidth > 1)
		local steps = LightCues.strobe.steps
		T.equal(steps[1].from, 0)
		for index = 2, #steps do
			T.truthy(steps[index].from > steps[index - 1].from, "steps in order")
			T.truthy(steps[index].every < steps[index - 1].every, "steps get faster")
		end
		for name, role in LightCues.artRoles do
			T.truthy(table.find(ROLES, role :: any) ~= nil, name)
		end
	end,
}
