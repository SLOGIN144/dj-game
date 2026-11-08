--!strict
-- The tower's floors, bottom to top (docs/superpowers/specs/2026-11-07-grow-a-club-design.md). In the
-- code a floor is a "location". A new floor is one more entry here, its items in Items.luau, its
-- pacing in Balance.Pricing, its room and outside in Blockouts/Floors.luau and its goals in Goals.luau.
-- Each floor has one accent colour that its neighbours don't use (vault: Zone and Biome Art Direction).

local Types = require(script.Parent.Parent.Types)

local rgb = Color3.fromRGB

local Locations: { Types.Location } = {
	{
		id = "frat",
		name = "Frat Club",
		colour = rgb(255, 150, 60),
		lights = { rgb(255, 150, 60), rgb(255, 70, 200), rgb(150, 90, 255) },
		guests = { min = 3, max = 10 },
		events = { "speaker" },
		sky = "fratLoft",
	},
	{
		id = "garage",
		name = "Garage",
		colour = rgb(40, 210, 200),
		lights = { rgb(40, 210, 200), rgb(255, 200, 60), rgb(255, 255, 255) },
		guests = { min = 4, max = 10 },
		events = { "speaker" },
		sky = "clubBasement",
	},
	{
		id = "laundromat",
		name = "Laundromat",
		colour = rgb(255, 110, 210),
		lights = { rgb(255, 110, 210), rgb(120, 220, 255), rgb(200, 140, 255) },
		guests = { min = 6, max = 14 },
		events = { "speaker", "photographer" },
		sky = "dormRoom",
	},
	{
		id = "house",
		name = "House Party",
		colour = rgb(255, 205, 70),
		lights = { rgb(255, 205, 70), rgb(255, 70, 200), rgb(60, 220, 255) },
		guests = { min = 10, max = 20 },
		events = { "speaker", "photographer" },
		sky = "houseParty",
	},
	{
		id = "gym",
		name = "School Gym",
		colour = rgb(70, 110, 255),
		lights = { rgb(70, 110, 255), rgb(255, 220, 90), rgb(255, 255, 255) },
		guests = { min = 14, max = 26 },
		events = { "speaker", "vip", "photographer" },
		sky = "clubBasement",
	},
	{
		id = "warehouse",
		name = "Warehouse",
		colour = rgb(255, 60, 70),
		lights = { rgb(255, 60, 70), rgb(60, 100, 255), rgb(255, 255, 255) },
		guests = { min = 20, max = 34 },
		events = { "speaker", "vip", "photographer" },
		sky = "clubBasement",
	},
	{
		id = "roller",
		name = "Roller Disco",
		colour = rgb(150, 255, 80),
		lights = { rgb(150, 255, 80), rgb(255, 120, 60), rgb(255, 70, 200) },
		guests = { min = 24, max = 40 },
		events = { "speaker", "vip", "photographer" },
		sky = "houseParty",
	},
	{
		id = "arcade",
		name = "Arcade",
		colour = rgb(170, 80, 255),
		lights = { rgb(170, 80, 255), rgb(60, 230, 255), rgb(255, 230, 60) },
		guests = { min = 28, max = 44 },
		events = { "speaker", "vip", "photographer" },
		sky = "clubBasement",
	},
	{
		id = "neon",
		name = "Neon Club",
		colour = rgb(255, 40, 160),
		lights = { rgb(255, 40, 160), rgb(40, 230, 255), rgb(255, 255, 255) },
		guests = { min = 32, max = 50 },
		events = { "speaker", "vip", "photographer" },
		sky = "clubBasement",
	},
	{
		id = "karaoke",
		name = "Karaoke",
		colour = rgb(255, 170, 80),
		lights = { rgb(255, 170, 80), rgb(255, 60, 120), rgb(120, 200, 255) },
		guests = { min = 36, max = 56 },
		events = { "speaker", "vip", "photographer" },
		sky = "houseParty",
	},
}

return Locations
