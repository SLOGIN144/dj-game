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
	["normal: a dim warm glow, a dark room, the show pulsing on the kick"] = function()
		local now = moment({ beat = 64.5 })
		local strings = LightCue.cue(now, light("string"))
		T.truthy(strings.amount > 0 and strings.amount < 0.5, "strings a dim glow")
		T.truthy(same(strings.colour, WARM), "strings keep their warm colour")
		T.truthy(LightCue.cue(now, light("fill")).amount <= 0.25, "the room's own light is low")
		local spot = LightCue.cue(now, light("spot"))
		T.equal(spot.width, 1, "beams as built")
		T.equal(spot.cage, false)
		T.truthy(LightCue.cue(now, light("neon")).amount > 0, "neon glowing")
	end,

	["something happens on every beat in every section"] = function()
		for _, section in { "intro", "breakdown", "outro" } do
			local on = moment({ section = section, beat = 64 })
			local off = moment({ section = section, beat = 64.7 })
			for _, role in { "string", "neon" } do
				local a = LightCue.cue(on, light(role :: Types.LightRole)).amount
				local b = LightCue.cue(off, light(role :: Types.LightRole)).amount
				T.truthy(a > b + 0.2, ("%s pulses on the kick in %s"):format(role, section))
			end
			-- Some spot of the chase is lit and pulsing on the kick.
			local pulsing = false
			for index = 1, LightCues.chaseSteps do
				local a = LightCue.cue(on, light("spot", 0.5, index)).amount
				local b = LightCue.cue(off, light("spot", 0.5, index)).amount
				pulsing = pulsing or a > b + 0.3
			end
			T.truthy(pulsing, "a spot pulses in " .. section)
			T.truthy(LightCue.cue(on, light("spot")).sweep >= 0.5, "heads sweep in " .. section)
		end
	end,

	["the colour changes every bar"] = function()
		local a = LightCue.cue(moment({ beat = 64.5 }), light("spot", 0.5, 1)).colour
		local sameBar = LightCue.cue(moment({ beat = 66.5 }), light("spot", 0.5, 1)).colour
		local nextBar = LightCue.cue(moment({ beat = 68.5 }), light("spot", 0.5, 1)).colour
		T.truthy(same(a, sameBar), "one colour within a bar")
		T.truthy(not same(a, nextBar), "a new one in the next")
		T.truthy(
			not same(
				LightCue.cue(moment({ beat = 64.5 }), light("led")).colour,
				LightCue.cue(moment({ beat = 68.5 }), light("led")).colour
			),
			"the LED wash too"
		)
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

	["the drop chases on the half beats with a new colour every beat and fans of beams"] = function()
		local function lit(beat: number): number
			for index = 1, LightCues.chaseSteps do
				local now = moment({ section = "drop", sinceDrop = 8, beat = beat })
				if LightCue.cue(now, light("spot", 0, index)).amount > 0.3 then
					return index
				end
			end
			return 0
		end
		T.truthy(lit(140) ~= lit(140.5), "the chase moves on the half beat")
		local a = LightCue.cue(moment({ section = "drop", sinceDrop = 8, beat = 140.2 }), light("spot", 0, 1)).colour
		local b = LightCue.cue(moment({ section = "drop", sinceDrop = 8, beat = 141.2 }), light("spot", 0, 1)).colour
		T.truthy(not same(a, b), "a new colour on the next beat")
		T.equal(
			LightCue.cue(moment({ section = "drop", sinceDrop = 8, beat = 140.2 }), light("spot")).cage,
			true,
			"fans"
		)
		T.equal(LightCue.cue(moment({ section = "intro" }), light("spot")).cage, false, "no fans outside a drop")
	end,

	["white strobe hits right after the drop's flash and at the end of each phrase"] = function()
		local function hits(from: number, to: number, overrides: { [string]: any }?): (number, number)
			local lit, dark = 0, 0
			for step = 0, math.floor((to - from) * 100) do
				local beat = from + step / 100
				local values: { [string]: any } = { section = "drop", beat = beat, sinceDrop = beat - 132 }
				for key, value in overrides or {} do
					values[key] = value
				end
				local cue = LightCue.cue(moment(values), light("spot", 0, 1))
				local hit = LightCue.strobeHit(moment(values))
				if hit == 1 then
					lit += 1
					T.truthy(cue.amount >= LightCues.strobeHit.level, "lit")
					T.truthy(cue.colour.R > 0.99 and cue.colour.G > 0.99 and cue.colour.B > 0.99, "white")
				elseif hit == 0 then
					dark += 1
					T.truthy(cue.amount < 0.1, "dark between")
				end
			end
			return lit, dark
		end
		local lit, dark = hits(133, 135)
		T.truthy(lit > 0 and dark > 0, "strobing after the flash")
		T.equal(
			LightCue.strobeHit(moment({ section = "drop", beat = 136.3, sinceDrop = 4.3 })),
			nil,
			"quiet in between"
		)
		local endLit = hits(159, 160)
		T.truthy(endLit > 0, "a hit at the phrase end")
		T.equal(LightCue.strobeHit(moment({ section = "intro", beat = 159.5 })), nil, "only in a drop")
		-- The build-up still strobes only its own way, and the strings go dark in it.
		T.equal(LightCue.cue(buildUp(0.9), light("string", 0)).amount, 0)
	end,

	["Light graphics strobe less and never at a phrase end"] = function()
		local function litSteps(from: number, to: number, low: boolean): number
			local count = 0
			for step = 0, math.floor((to - from) * 100) do
				local beat = from + step / 100
				if
					LightCue.strobeHit(moment({ section = "drop", beat = beat, sinceDrop = beat - 132, low = low }))
					== 1
				then
					count += 1
				end
			end
			return count
		end
		T.truthy(litSteps(133, 136, true) < litSteps(133, 136, false), "fewer hits after the flash")
		T.equal(litSteps(159, 160, true), 0, "none at the phrase end")
		local second = LightCue.strobeHit(moment({ section = "drop", beat = 135.2, sinceDrop = 3.2, low = true }))
		T.equal(second, nil, "and for a shorter time")
	end,

	["the bloom pulses on the kick in a drop, not on Light graphics or outside a drop"] = function()
		local onKick = LightCue.bloomPulse(moment({ section = "drop", beat = 140, sinceDrop = 8 }))
		local between = LightCue.bloomPulse(moment({ section = "drop", beat = 140.8, sinceDrop = 8.8 }))
		T.truthy(onKick > between + 0.3, "pulses")
		T.equal(LightCue.bloomPulse(moment({ section = "drop", sinceDrop = 0.2 })), 1, "full on the flash")
		T.equal(LightCue.bloomPulse(moment({ section = "drop", beat = 140, sinceDrop = 8, low = true })), 0)
		T.equal(LightCue.bloomPulse(moment({ section = "intro", beat = 140 })), 0)
		T.equal(LightCue.bloomPulse(buildUp(0.5)), 0)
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
		local first, second = litOn(0), litOn(1) -- (a half beat apart is in the next spec)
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
		T.equal(a.cage and b.cage, true, "the fans are on")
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
