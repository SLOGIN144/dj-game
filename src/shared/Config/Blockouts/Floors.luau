--!strict
-- Each floor's look, inside and out (concept art: docs/concept/grow-a-club/). `room` feeds the room
-- kit (FloorKit), and its size grows floor by floor: the room is an interior of its own, bigger than
-- the tower looks from outside (Filip, 2026-11-07). `outside` is the floor's closed facade on the
-- tower, seen from the plaza (World/Tower); nobody sees in through it. Every floor has its own shape
-- bias and material, not only its own colour (vault: Zone and Biome Art Direction). Blockouts only:
-- real models replace them later.

local FloorKit = require(script.Parent.FloorKit)

local rgb = Color3.fromRGB
local M = Enum.Material

-- How a sealed floor looks from the plaza.
--   body / trim / material: the walls; windows: "warm" lit windows, or the floor's accent colour;
--   feature: one shape that makes the floor read from far away (World/Tower draws it).
export type Outside = {
	body: Color3,
	trim: Color3,
	material: Enum.Material,
	windows: "warm" | "accent",
	feature: "porch"
		| "garageDoor"
		| "roundWindows"
		| "gable"
		| "tallWindows"
		| "vents"
		| "stripes"
		| "pixels"
		| "glass"
		| "lanterns",
}

export type Floor = { room: FloorKit.Theme, outside: Outside }

local Floors: { [string]: Floor } = {
	frat = {
		room = {
			size = Vector3.new(60, 18, 48),
			wall = rgb(150, 88, 70),
			wallMaterial = M.Brick,
			floor = rgb(120, 86, 62),
			floorMaterial = M.WoodPlanks,
			trim = rgb(70, 50, 40),
			wood = rgb(140, 100, 70),
			fabric = rgb(120, 70, 60),
			slogan = "PARTY TIME", -- not the floor's name: that's on the back wall already
			propA = "banner",
			propB = "balloons",
			stringLights = true, -- warm string lights (Filip's reference, 2026-11-07; spec 2026-11-14 part B)
		},
		outside = {
			body = rgb(150, 80, 64),
			trim = rgb(90, 64, 50),
			material = M.Brick,
			windows = "warm",
			feature = "porch",
		},
	},
	garage = {
		room = {
			size = Vector3.new(64, 18, 52),
			wall = rgb(110, 112, 120),
			wallMaterial = M.Concrete,
			floor = rgb(84, 86, 92),
			floorMaterial = M.Concrete,
			trim = rgb(230, 190, 40),
			wood = rgb(120, 90, 60),
			fabric = rgb(40, 40, 46),
			slogan = "LOUD GARAGE",
			propA = "shelves",
			propB = "carhood",
		},
		outside = {
			body = rgb(120, 122, 130),
			trim = rgb(230, 190, 40),
			material = M.Concrete,
			windows = "warm",
			feature = "garageDoor",
		},
	},
	laundromat = {
		room = {
			size = Vector3.new(68, 18, 54),
			wall = rgb(210, 230, 240),
			floor = rgb(200, 200, 214),
			floorMaterial = M.Marble,
			trim = rgb(120, 200, 230),
			wood = rgb(230, 230, 240),
			fabric = rgb(255, 150, 200),
			slogan = "SPIN CYCLE",
			propA = "washers",
			propB = "bubbles",
		},
		outside = {
			body = rgb(190, 220, 236),
			trim = rgb(255, 130, 210),
			material = M.SmoothPlastic,
			windows = "accent",
			feature = "roundWindows",
		},
	},
	house = {
		room = {
			size = Vector3.new(72, 18, 58),
			wall = rgb(236, 224, 206),
			floor = rgb(160, 116, 80),
			floorMaterial = M.WoodPlanks,
			trim = rgb(110, 80, 150),
			wood = rgb(150, 110, 80),
			fabric = rgb(90, 120, 200),
			slogan = "TURN IT UP",
			propA = "balloons",
			propB = "banner",
		},
		outside = {
			body = rgb(226, 222, 214),
			trim = rgb(110, 80, 150),
			material = M.WoodPlanks,
			windows = "warm",
			feature = "gable",
		},
	},
	gym = {
		room = {
			size = Vector3.new(80, 22, 64),
			wall = rgb(200, 170, 120),
			wallMaterial = M.WoodPlanks,
			floor = rgb(214, 160, 96),
			floorMaterial = M.WoodPlanks,
			trim = rgb(60, 80, 160),
			wood = rgb(180, 130, 80),
			fabric = rgb(60, 80, 160),
			slogan = "GO TEAM",
			propA = "hoops",
			propB = "schoolbanner",
		},
		outside = {
			body = rgb(196, 160, 110),
			trim = rgb(60, 80, 160),
			material = M.WoodPlanks,
			windows = "warm",
			feature = "tallWindows",
		},
	},
	warehouse = {
		room = {
			size = Vector3.new(84, 22, 68),
			wall = rgb(70, 70, 78),
			wallMaterial = M.Concrete,
			floor = rgb(56, 56, 62),
			floorMaterial = M.Concrete,
			trim = rgb(40, 40, 46),
			wood = rgb(90, 70, 56),
			fabric = rgb(40, 40, 46),
			slogan = "UNDERGROUND",
			propA = "graffiti",
			propB = "shelves",
		},
		outside = {
			body = rgb(84, 84, 92),
			trim = rgb(50, 50, 56),
			material = M.CorrodedMetal,
			windows = "accent",
			feature = "vents",
		},
	},
	roller = {
		room = {
			size = Vector3.new(88, 22, 70),
			wall = rgb(250, 230, 200),
			floor = rgb(60, 40, 90),
			floorMaterial = M.SmoothPlastic,
			trim = rgb(255, 120, 60),
			wood = rgb(240, 200, 150),
			fabric = rgb(255, 120, 60),
			slogan = "ROLL WITH IT",
			propA = "rails",
			propB = "balloons",
		},
		outside = {
			body = rgb(250, 236, 214),
			trim = rgb(255, 120, 60),
			material = M.SmoothPlastic,
			windows = "accent",
			feature = "stripes",
		},
	},
	arcade = {
		room = {
			size = Vector3.new(90, 22, 72),
			wall = rgb(30, 26, 50),
			floor = rgb(24, 20, 40),
			floorMaterial = M.SmoothPlastic,
			trim = rgb(60, 230, 255),
			wood = rgb(40, 34, 70),
			fabric = rgb(60, 230, 255),
			slogan = "PLAYER ONE",
			propA = "cabinets",
			propB = "claw",
		},
		outside = {
			body = rgb(36, 30, 60),
			trim = rgb(60, 230, 255),
			material = M.SmoothPlastic,
			windows = "accent",
			feature = "pixels",
		},
	},
	neon = {
		room = {
			size = Vector3.new(96, 24, 76),
			wall = rgb(18, 18, 26),
			floor = rgb(14, 14, 20),
			floorMaterial = M.Glass,
			trim = rgb(40, 230, 255),
			wood = rgb(30, 30, 40),
			fabric = rgb(120, 30, 70),
			slogan = "THE CLUB",
			propA = "rope",
			propB = "screen",
		},
		outside = {
			body = rgb(20, 20, 30),
			trim = rgb(40, 230, 255),
			material = M.Glass,
			windows = "accent",
			feature = "glass",
		},
	},
	karaoke = {
		room = {
			size = Vector3.new(100, 24, 80),
			wall = rgb(140, 40, 40),
			wallMaterial = M.WoodPlanks,
			floor = rgb(90, 60, 40),
			floorMaterial = M.WoodPlanks,
			trim = rgb(40, 30, 30),
			wood = rgb(110, 70, 50),
			fabric = rgb(255, 170, 80),
			slogan = "SING IT",
			propA = "lanterns",
			propB = "screen",
		},
		outside = {
			body = rgb(130, 40, 40),
			trim = rgb(40, 30, 30),
			material = M.WoodPlanks,
			windows = "warm",
			feature = "lanterns",
		},
	},
}

return Floors
