--!strict
-- The light show's numbers (Shared/Lights/LightCue, Controllers/LightShow) and the floors' drop effects
-- (Controllers/Effects), from docs/superpowers/specs/2026-11-14-dj-set-immersion-design.md, part B. Kept apart from
-- Balance so the camera, light and look work could be built side by side. Every number is a first guess to tune by
-- eye in Studio, unless it names a source.
--
-- Beats are the main track's beats. "Amount" is a light's share of its brightness as built (1 = as built; the
-- show may go a little over in a drop).

local rgb = Color3.fromRGB

export type Step = { from: number, every: number }

export type FloorStyle = {
	cage: boolean?, -- a drop throws a cage of thin beams in one colour from every spot (the Neon Club)
	boothConfetti: boolean?, -- a drop shoots confetti from the booth at the crowd (the Frat Club)
	co2Seconds: number?, -- how long the CO2 jets blow on a drop (the Warehouse: longer columns)
}

local LightCues = {
	-- The build-up's one cold colour (the reference photos: "one cold colour, narrow beams, haze").
	cold = rgb(90, 150, 255),
	-- The last stretch before the drop is black (the spec: "the last half beat").
	blackoutBeats = 0.5,
	-- The drop's white flash: how long, and how far to white at its start.
	flashBeats = 1,
	flashWhite = 0.85,

	-- Switching off in the build-up, group by group. The room is cut into `bands` groups by depth; the farthest
	-- group goes dark at `offFrom` of the build-up, the nearest at `offTo`. With `darkFromDoor` the far end is the
	-- elevator door, so the booth stays lit longest; false turns the order round.
	bands = 4,
	offFrom = 0.1,
	offTo = 0.8,
	darkFromDoor = true,
	-- Lights not switched off yet lose this share of their level by the drop.
	buildDim = 0.5,
	-- How far into the build-up every light has turned fully to the cold colour.
	coldBy = 0.6,

	-- Beam widths, as a share of the beam as built.
	narrowWidth = 0.3, -- the end of the build-up
	fanWidth = 1.8, -- the drop's first beat
	dropWidth = 1.2, -- the rest of a drop

	-- The strobe on the spots in the build-up ticks faster towards the drop, like the roll the player taps
	-- (Balance.Set: a roll note every 2 beats for the first 0.4, every beat after, every half beat in the last 4 beats
	-- of the 32-beat build-up, which is from 0.875). `duty` is the share of each tick it is lit.
	strobe = {
		duty = 0.35,
		steps = {
			{ from = 0, every = 2 },
			{ from = 0.4, every = 1 },
			{ from = 0.875, every = 0.5 },
		} :: { Step },
	},
	spotBuildBase = 0.12, -- a spot's level between strobe ticks in the build-up
	strobeWhite = 0.5, -- how far a strobe tick goes to white

	-- After the drop's flash the spots chase: one in every `chaseSteps` is lit, moving on each beat.
	chaseSteps = 3,
	chaseLow = 0.18, -- the level of a spot not in the chase (the drop's chase moves on every half beat)

	-- The drop's white strobe hits (2026-11-16, Filip: "much more dramatic"): after the flash for `dropBeats`, and on
	-- the last `phraseLength` beat of every `phraseBeats`. Lit for `duty` of each `every` beats; `level` is the amount
	-- when lit and `gap` between hits. At 120 bpm every = 0.5 is 4 flashes a second: Light graphics use the slow set
	-- instead (2 a second, one beat after the flash, no phrase-end hits).
	strobeHit = {
		every = 0.5,
		duty = 0.5,
		level = 1.5,
		gap = 0.04,
		dropBeats = 2,
		phraseBeats = 16,
		phraseLength = 1,
		lowEvery = 1,
		lowBeats = 1,
	},

	-- The kick's bloom pulse in a drop, on top of the room's own bloom (Controllers/BloomPulse); none on Light graphics.
	bloomPulse = { intensity = 1.1, size = 34, threshold = 0.75, kickShare = 0.7 },

	-- A smaller confetti and spark burst every `everyBeats` inside a drop (Controllers/Effects), with `share` of the
	-- drop's own confetti.
	dropBurst = { everyBeats = 16, share = 0.45 },

	-- How each section sets the room's level (from the light show before 2.0).
	sectionLevel = {
		intro = 0.35,
		build = 0.5,
		drop = 1,
		breakdown = 0.25,
		outro = 0.35,
	} :: { [string]: number },
	maxLevel = 1.3,

	-- Levels outside a build-up (the spec's "normal": warm string lights on, soft spots, the neon glowing).
	-- While music plays the room is dark (Config/Skies `show`) and the show does the lighting: fill lights sit low,
	-- string lights glow warm and dim and pulse on the kick, the spots chase and pulse, the neon flashes.
	stringBase = 0.25,
	stringKick = 0.35,
	fillLevel = 0.2,
	fillDropLevel = 0.08, -- the room's own light dips more in a drop so the show stands out
	neonBase = 0.45,
	neonKick = 0.55,
	spotSoft = 0.25, -- a spot not in the chase
	spotKick = 0.6, -- what the lit spot adds on a kick

	-- How far a moving head sweeps (share of its full swing).
	sweep = { normal = 0.6, buildFrom = 0.5, buildTo = 0.9, drop = 1, buildUp = 0.1, cage = 0.35 },

	-- The Neon Club's cage: thin beams fanned from every spot on a drop, in the palette's first colour.
	cage = {
		width = 0.25, -- the spots' own beams in the cage, as a share of as built
		beams = 5, -- extra beams per spot
		beamWidth = 0.18, -- studs
		length = 40, -- studs
		spread = 50, -- degrees, the fan's full width across
		tilt = 25, -- degrees down from the spot's own beam
	},

	-- A few key spots cast shadows (GDD: at most about 4 shadow-casting spots per plot); none on low graphics.
	shadowSpots = 2,

	-- The soft gradient on every beam, so beams read in the haze. Generated by tools/textures/beam_soft.py
	-- (art/textures/beam_soft.png); empty until it is uploaded and its id goes here as "rbxassetid://<id>".
	beamTexture = "",
	beamTransparency = 0.55, -- a textured beam's transparency at its start (it fades out to its end)

	-- Extra Atmosphere density at the height of the build-up (Controllers/HazeBoost), and how many beats it takes
	-- to clear after the drop.
	hazeDensity = 0.2,
	hazeFadeBeats = 16,

	-- Glowing parts of imported art whose names carry no role (art/install.luau sets "Glow_<role>" ones), from the
	-- Frat Club's models (tools/models/frat.py).
	artRoles = {
		GlowBulbs = "string", -- frat_lights: the string-light bulbs
		GlowSconces = "fill", -- the frat room's wall lights
		GlowPoolLamp = "fill", -- the lamp over the pool table
	} :: { [string]: string },

	-- Each floor's drop look (spec part B, "drop effects per floor").
	floors = {
		frat = { boothConfetti = true },
		warehouse = { co2Seconds = 2.4 },
		neon = { cage = true },
	} :: { [string]: FloorStyle },

	-- Confetti cannons on the booth (the Frat Club).
	boothConfetti = {
		count = 22, -- per colour and cannon
		speed = NumberRange.new(20, 28),
		tilt = 40, -- degrees from straight up towards the crowd
		spread = 25, -- degrees
		side = 4.5, -- studs either side of the booth's middle
	},

	co2Seconds = 1.1, -- a CO2 jet's blow on floors without their own

	-- The cold-spark machine (item slot "sparks"): a fountain of tiny sparks for a few seconds on a drop.
	sparks = {
		seconds = 2.2,
		rate = 260, -- particles per second per machine
		lowShare = 0.4, -- of the rate with low graphics
		speed = NumberRange.new(22, 30),
		lifetime = NumberRange.new(0.7, 1.2),
		spread = 7, -- degrees
		gravity = 40, -- studs/s², sparks arc back down
		size = 0.14,
		colour = rgb(255, 236, 190),
		tail = rgb(255, 160, 70),
		brightness = 3,
		light = { brightness = 3, range = 18 },
	},
}

return LightCues
