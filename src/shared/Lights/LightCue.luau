--!strict
-- What every light in a club does at one moment of the mix: how bright, what colour, how wide its beam
-- (docs/superpowers/specs/2026-11-14-dj-set-immersion-design.md, part B). Pure: Controllers/LightShow measures the
-- moment and finds the lights, this decides, Config/LightCues holds the numbers.
--
--   normal      warm string lights on, soft spots, the neon glowing; the section sets the level
--   build-up    (a DJ set's, 0..1 tension) the room goes dark group by group from the far end towards the booth,
--               everything turns one cold colour, the spots' beams narrow and a strobe ticks faster with the roll
--   last beat   black for the final half beat
--   drop        everything on at once: a white flash, every colour, beams fanned wide, then chases on the beats
--               (or, on a floor with the cage style, a cage of thin beams in one colour)

local Config = require(script.Parent.Parent.Config.LightCues)
local Types = require(script.Parent.Parent.Types)

local LightCue = {}

local WHITE = Color3.new(1, 1, 1)

-- The roles a drop's white strobe hits flash.
local STROBED: { [string]: boolean } = { spot = true, neon = true, led = true, string = true, disco = true }

export type Style = Config.FloorStyle

export type Moment = {
	section: Types.SectionKind,
	through: number, -- 0..1 through the section
	beat: number, -- the main track's beat
	lift: number, -- extra level from a hype boost or a multiplier burst (0 normally)
	fast: boolean, -- kick on eighth notes (a multiplier burst)
	tension: number, -- 0..1 through a DJ set's build-up, 0 outside one
	beatsToDrop: number?, -- beats left to the set's drop, during its build-up
	sinceDrop: number?, -- beats since the mix's last drop
	palette: { Color3 }, -- the floor's light colours (Config/Locations), at least one
	style: Style, -- the floor's drop look (Config/LightCues.floors)
	low: boolean?, -- "Graphics: light": fewer strobes, no bloom pulse (photosensitive players, weak phones)
}

export type Light = {
	role: Types.LightRole,
	depth: number, -- 0 at the booth's wall .. 1 at the far wall (the elevator door)
	index: number, -- its place among the club's lights of the same role, from 1
	colour: Color3, -- its own colour, as built
}

export type Cue = {
	amount: number, -- share of its brightness as built
	colour: Color3,
	width: number, -- its beam's width, as a share of as built
	sweep: number, -- how far a moving head swings, 0..1 of its full swing
	cage: boolean, -- the cage's extra beams are on
}

-- 1 on a beat, falling to 0 before the next (on eighth notes when `fast`).
local function kickOf(moment: Moment): number
	local kick = (1 - moment.beat % 1) ^ 3
	local eighth = (1 - (moment.beat * 2) % 1) ^ 3
	if moment.fast or (moment.section == "build" and moment.through > 0.75) then
		kick = math.max(kick, eighth)
	end
	return kick
end

-- 1 on a half beat, falling to 0 before the next (the drop's chase runs on this).
local function halfKickOf(moment: Moment): number
	return (1 - (moment.beat * 2) % 1) ^ 3
end

-- The room's level from the section (an ordinary build rises through it).
local function levelOf(moment: Moment): number
	local level = Config.sectionLevel[moment.section]
	if moment.section == "build" then
		level = 0.4 + 0.5 * moment.through
	end
	return math.min(Config.maxLevel, level + moment.lift)
end

local function pick(palette: { Color3 }, n: number): Color3
	return palette[n % #palette + 1]
end

-- The colour wash of the LEDs and speakers: a colour flip each bar in a drop, a slow blend in a breakdown.
local function washOf(moment: Moment): Color3
	local palette = moment.palette
	if moment.section == "drop" then
		return pick(palette, math.floor(moment.beat / 4))
	elseif moment.section == "breakdown" then
		return palette[1]:Lerp(palette[#palette], 0.5 + 0.5 * math.sin(moment.beat * math.pi / 16))
	end
	return pick(palette, math.floor(moment.beat / 4)) -- a new colour every bar
end

-- The group a light belongs to in the build-up, by how far it is from the booth: 0 goes dark first.
function LightCue.band(depth: number): number
	local bands = Config.bands
	local order = if Config.darkFromDoor then depth else 1 - depth
	local band = math.clamp(math.floor(order * bands), 0, bands - 1)
	return bands - 1 - band
end

-- How far into the build-up a light at `depth` goes dark.
local function darkAt(depth: number): number
	local share = if Config.bands > 1 then LightCue.band(depth) / (Config.bands - 1) else 1
	return Config.offFrom + share * (Config.offTo - Config.offFrom)
end

-- 1 while the build-up's strobe is lit at `beat`, else 0. It ticks faster as the build-up goes on.
function LightCue.strobe(beat: number, tension: number): number
	local every = Config.strobe.steps[1].every
	for _, step in Config.strobe.steps do
		if tension >= step.from then
			every = step.every
		end
	end
	return if (beat % every) / every < Config.strobe.duty then 1 else 0
end

-- How much extra haze hangs in the room: it thickens through the build-up and clears after the drop.
function LightCue.haze(moment: Moment): number
	local haze = moment.tension
	local since = moment.sinceDrop
	if since and since < Config.hazeFadeBeats then
		haze = math.max(haze, 1 - since / Config.hazeFadeBeats)
	end
	return math.clamp(haze, 0, 1)
end

-- The drop's white strobe hits: 1 while a hit is lit, 0 in the dark between, nil when there is no hit now. Hits come
-- right after the drop's flash and at the end of each phrase (the last beat of every `phraseBeats`). Light graphics
-- strobe slower, for a shorter time and not at phrase ends.
function LightCue.strobeHit(moment: Moment): number?
	if moment.section ~= "drop" then
		return nil
	end
	local config = Config.strobeHit
	local low = moment.low == true
	local every = if low then config.lowEvery else config.every
	local since = moment.sinceDrop
	local after = if since then since - Config.flashBeats else -1
	local first = after >= 0 and after < (if low then config.lowBeats else config.dropBeats)
	local phrase = not low and moment.beat % config.phraseBeats >= config.phraseBeats - config.phraseLength
	if not (first or phrase) then
		return nil
	end
	return if (moment.beat % every) / every < config.duty then 1 else 0
end

-- The extra bloom that pulses with the kick in a drop (0..1 of Config.bloomPulse.intensity); none on light graphics.
function LightCue.bloomPulse(moment: Moment): number
	if moment.low == true or moment.section ~= "drop" then
		return 0
	end
	local since = moment.sinceDrop
	if since and since >= 0 and since < Config.flashBeats then
		return 1
	end
	return kickOf(moment) * Config.bloomPulse.kickShare
end

-- The section's look, outside a set's build-up.
local function look(moment: Moment, light: Light): Cue
	local kick = kickOf(moment)
	local level = levelOf(moment)
	local drop = moment.section == "drop"
	local role = light.role
	local cue: Cue = { amount = 1, colour = light.colour, width = 1, sweep = Config.sweep.normal, cage = false }
	if role == "led" then
		cue.amount = 0.15 + 0.85 * level * (0.4 + 0.6 * kick) -- dim between kicks, so the floor pulses
		cue.colour = washOf(moment)
	elseif role == "speaker" then
		cue.amount = 0.2 + 0.8 * kick * math.sqrt(level)
		cue.colour = washOf(moment)
	elseif role == "spot" then
		if drop and moment.style.cage then
			cue.amount = 0.8 + 0.2 * kick
			cue.colour = moment.palette[1]
			cue.width = Config.cage.width
			cue.sweep = Config.sweep.cage
			cue.cage = true
		elseif drop then
			-- A chase on the half beats: one spot in every chaseSteps lit, a new colour on every beat, and a fan of
			-- thin beams out of each.
			local mine = (math.floor(moment.beat * 2) + light.index) % Config.chaseSteps == 0
			cue.amount = if mine then 0.45 + 0.55 * halfKickOf(moment) else Config.chaseLow
			cue.colour = pick(moment.palette, math.floor(moment.beat) + light.index)
			cue.width = Config.dropWidth
			cue.sweep = Config.sweep.drop
			cue.cage = true
		elseif moment.section == "build" then
			cue.amount = 0.25 + 0.6 * kick * level
			cue.sweep = Config.sweep.buildFrom + (Config.sweep.buildTo - Config.sweep.buildFrom) * moment.through
		else
			-- Every other section: a chase that pulses on each kick, a new colour every bar.
			local mine = (math.floor(moment.beat) + light.index) % Config.chaseSteps == 0
			cue.amount = if mine then Config.spotSoft + Config.spotKick * kick else Config.spotSoft
			cue.colour = pick(moment.palette, math.floor(moment.beat / 4) + light.index)
		end
	elseif role == "disco" then
		cue.amount = if drop then 0.6 + 0.4 * kick else 0.35
	elseif role == "screen" then
		cue.amount = 0.6 + 0.4 * kick * level
	elseif role == "wall" then
		cue.amount = 0.5 + 0.3 * level
	elseif role == "neon" then
		cue.amount = if drop then 0.6 + 0.4 * kick else Config.neonBase + Config.neonKick * kick
	elseif role == "string" then
		cue.amount = if drop then 0.35 + 0.65 * kick else Config.stringBase + Config.stringKick * kick
	elseif role == "fill" then
		cue.amount = if drop then Config.fillDropLevel else Config.fillLevel
	end
	return cue
end

-- A DJ set's build-up: dark from the far end, one cold colour, narrow beams, the strobe.
local function buildUp(moment: Moment, light: Light): Cue
	local tension = moment.tension
	local cold = math.min(1, tension / Config.coldBy)
	if light.role == "spot" then
		local strobe = LightCue.strobe(moment.beat, tension)
		return {
			amount = Config.spotBuildBase + (1 - Config.spotBuildBase) * strobe,
			colour = light.colour:Lerp(Config.cold, cold):Lerp(WHITE, strobe * Config.strobeWhite),
			width = 1 + (Config.narrowWidth - 1) * tension,
			sweep = Config.sweep.buildUp,
			cage = false,
		}
	end
	local cue = look(moment, light)
	cue.colour = cue.colour:Lerp(Config.cold, cold)
	cue.amount = if tension >= darkAt(light.depth) then 0 else cue.amount * (1 - Config.buildDim * tension)
	return cue
end

function LightCue.cue(moment: Moment, light: Light): Cue
	local tension = moment.tension
	local toDrop = moment.beatsToDrop
	if tension > 0 and toDrop and toDrop <= Config.blackoutBeats then
		return { amount = 0, colour = Config.cold, width = Config.narrowWidth, sweep = 0, cage = false }
	end
	local since = moment.sinceDrop
	if since and since >= 0 and since < Config.flashBeats then
		local white = Config.flashWhite * (1 - since / Config.flashBeats)
		local colour = if light.role == "spot" then pick(moment.palette, light.index) else light.colour
		return {
			amount = 1,
			colour = colour:Lerp(WHITE, white),
			width = Config.fanWidth,
			sweep = Config.sweep.drop,
			cage = false,
		}
	end
	local hit = LightCue.strobeHit(moment)
	if hit and STROBED[light.role] then
		return {
			amount = if hit == 1 then Config.strobeHit.level else Config.strobeHit.gap,
			colour = WHITE,
			width = Config.fanWidth,
			sweep = Config.sweep.drop,
			cage = false,
		}
	end
	if tension > 0 then
		return buildUp(moment, light)
	end
	return look(moment, light)
end

return LightCue
