--!strict
-- The sky and light looks (GDD: visual style and lighting: one dominant colour per location). The
-- server sets `plaza` for everyone (World/NightLook); each floor names its own here, and the client
-- (Controllers/Ambience) blends to it while the camera is inside the floor's room.
--
-- Semi-realistic, never dark (Filip, 2026-11-07). From the vault's Stylized Lighting Recipes and
-- Lighting Mood and Time of Day: night is shown by hue, not by darkness; ambient stays around a third
-- of full so silhouettes read on a phone; a warm top and a cool bottom colour shift give every shape
-- a lit and a shadow side even where phones draw no shadows; bloom only on Neon. Starting points,
-- tuned by eye in Studio.

local rgb = Color3.fromRGB

export type Sky = {
	clockTime: number,
	brightness: number,
	ambient: Color3,
	outdoorAmbient: Color3,
	exposure: number,
	shiftTop: Color3?, -- ColorShift_Top: the lit side's tint (black = none)
	shiftBottom: Color3?, -- ColorShift_Bottom: the shadow side's tint
	diffuse: number?, -- EnvironmentDiffuseScale: light from the sky on every surface
	specular: number?, -- EnvironmentSpecularScale: the sky's reflections in shiny materials
	haze: { colour: Color3, decay: Color3, density: number, haze: number, glare: number, offset: number },
	grade: { tint: Color3, saturation: number, contrast: number },
	-- While music plays in the room (2026-11-16, Filip: "too light, not like a real club"): the room goes near black
	-- and the light show does the lighting. Controllers/Ambience blends to this instead of the plain look; without
	-- music the plain look stays. Sky names without one keep their plain look.
	show: {
		ambient: Color3,
		outdoorAmbient: Color3,
		exposure: number,
		diffuse: number,
		specular: number,
		hazeDensity: number?,
	}?,
}

local Skies: { [string]: Sky } = {
	-- The plaza: the blue hour just after sunset, as on the concept (00-plaza-far-view): a pink and
	-- violet sky, warm light on the tops of things, violet in the shadows, lamps and neon glowing.
	-- Between the vault's "Golden hour" and "Readable night" recipes.
	plaza = {
		-- 17.8: the sun just above the horizon (direction y about +0.07). At 18.1 it had set, and the
		-- Realistic style then gave the plaza no key light at all: it read as black (Studio, 2026-11-07).
		clockTime = 17.8,
		brightness = 1.8,
		ambient = rgb(72, 64, 98),
		outdoorAmbient = rgb(120, 106, 152),
		exposure = 0.1,
		shiftTop = rgb(255, 172, 120),
		shiftBottom = rgb(72, 50, 124),
		diffuse = 0.5,
		specular = 0.7,
		haze = { -- thick and pink enough to turn the sky violet
			colour = rgb(226, 140, 186),
			decay = rgb(120, 70, 176),
			density = 0.4,
			haze = 2.4,
			glare = 0.5,
			offset = 0.05,
		},
		grade = { tint = rgb(255, 244, 250), saturation = 0.12, contrast = 0.08 },
	},
	-- The frat club's room: a warm brick loft under string lights (reference picture, 2026-11-07).
	-- Indoors the ceiling shuts the sky out, so the ambient does the work and the exposure lifts it.
	fratLoft = {
		clockTime = 0,
		brightness = 1,
		-- Near neutral on purpose: red brick under a warm ambient turned the whole room red (Studio,
		-- 2026-11-07); the warmth comes from the bulbs, the spots and the wood.
		ambient = rgb(106, 96, 100),
		outdoorAmbient = rgb(116, 106, 110),
		exposure = 0.3,
		shiftTop = rgb(255, 200, 150),
		shiftBottom = rgb(64, 34, 48),
		diffuse = 0.3,
		specular = 0.5,
		haze = {
			colour = rgb(150, 92, 72),
			decay = rgb(72, 40, 44),
			density = 0.18,
			haze = 0.8,
			glare = 0,
			offset = 0,
		},
		grade = { tint = rgb(255, 248, 242), saturation = 0.05, contrast = 0.1 },
		show = {
			ambient = rgb(14, 12, 18),
			outdoorAmbient = rgb(18, 16, 24),
			exposure = -0.1,
			diffuse = 0.08,
			specular = 0.3,
			hazeDensity = 0.26,
		},
	},
	-- The dorm: a dark student room, purple LED glow (docs/concept/dorm.webp).
	dormRoom = {
		clockTime = 0,
		brightness = 1.1,
		ambient = rgb(50, 40, 84),
		outdoorAmbient = rgb(66, 54, 104),
		exposure = 0.12,
		haze = {
			colour = rgb(96, 72, 156),
			decay = rgb(42, 28, 84),
			density = 0.32,
			haze = 1.5,
			glare = 0.1,
			offset = 0.1,
		},
		grade = { tint = rgb(246, 236, 255), saturation = 0.18, contrast = 0.12 },
	},
	-- The house party: warm lamps and party pinks (docs/concept/house-party.webp).
	houseParty = {
		clockTime = 0,
		brightness = 1,
		ambient = rgb(56, 34, 48),
		outdoorAmbient = rgb(84, 56, 72),
		exposure = 0.12,
		haze = {
			colour = rgb(156, 92, 116),
			decay = rgb(84, 40, 72),
			density = 0.3,
			haze = 1.4,
			glare = 0.1,
			offset = 0.1,
		},
		grade = { tint = rgb(255, 240, 230), saturation = 0.22, contrast = 0.12 },
		show = {
			ambient = rgb(14, 10, 16),
			outdoorAmbient = rgb(20, 14, 22),
			exposure = -0.05,
			diffuse = 0.08,
			specular = 0.3,
		},
	},
	-- The club: a dark basement in deep blue, haze thick enough for the beams (docs/concept/club.webp).
	clubBasement = {
		clockTime = 0,
		brightness = 1,
		ambient = rgb(16, 20, 46),
		outdoorAmbient = rgb(26, 32, 72),
		exposure = 0,
		haze = {
			colour = rgb(60, 82, 172),
			decay = rgb(20, 26, 82),
			density = 0.42,
			haze = 2.2,
			glare = 0.05,
			offset = 0.15,
		},
		grade = { tint = rgb(230, 238, 255), saturation = 0.2, contrast = 0.16 },
	},
	-- Ibiza: the sun going down over the sea, orange and magenta (docs/concept/ibiza.webp).
	sunset = {
		clockTime = 17.9,
		brightness = 2.4,
		ambient = rgb(78, 52, 70),
		outdoorAmbient = rgb(156, 104, 118),
		exposure = 0.05,
		haze = {
			colour = rgb(255, 168, 128),
			decay = rgb(196, 84, 132),
			density = 0.3,
			haze = 1.7,
			glare = 0.7,
			offset = 0.08,
		},
		grade = { tint = rgb(255, 238, 226), saturation = 0.22, contrast = 0.1 },
	},
}

return Skies
