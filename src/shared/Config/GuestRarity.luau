--!strict
-- The rarities of the club's guests (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md). A rarity is one
-- entry in `tiers`, in order from the most common; an update adds one more (and its looks) without touching the
-- code. First numbers, tuned with the pacing simulator (tests/PacingSim) and Filip's playtest.
-- A tier's `chance` is what the roll starts from: GuestRoll moves a locked tier's share to the tier below it, and
-- luck (a DJ set's hype) takes chance away from common. `UI/DjBoard` keeps its own colour table: that is star DJs.

local Types = require(script.Parent.Parent.Types)

local GuestRarity = {}

export type Tier = {
	id: Types.Rarity,
	chance: number, -- percent; the tiers add up to 100
	earns: number, -- multiplier on a common guest's earnings
	firstFloor: number, -- the first floor (Locations index) where it can come; below it, it rolls down
	scale: number, -- the guest's size
	patience: number, -- seconds a guest of this rarity waits in line
	colour: Color3,
	roles: { string }, -- role ids, also the art names (art/models/guests/<role>.glb); empty for common
}

local rgb = Color3.fromRGB

-- New tiers are only ever appended at the end: the save stores a rarity as its index here (GuestRarity.index), so putting
-- one between two others would change every saved guest.
GuestRarity.tiers = {
	{
		id = "common",
		chance = 80,
		earns = 1,
		firstFloor = 1,
		scale = 1.0,
		patience = 40,
		colour = rgb(190, 190, 206),
		roles = {},
	},
	{
		id = "rare",
		chance = 15,
		earns = 2,
		firstFloor = 1,
		scale = 1.0,
		patience = 90,
		colour = rgb(80, 160, 255),
		roles = { "promoter", "dancer", "skater", "influencer" },
	},
	{
		id = "epic",
		chance = 4,
		earns = 5,
		firstFloor = 2,
		scale = 1.2,
		patience = 90,
		colour = rgb(190, 100, 255),
		roles = { "streamer", "rapper", "football_star" },
	},
	{
		id = "legendary",
		chance = 0.9,
		earns = 15,
		firstFloor = 3,
		scale = 1.6,
		patience = 90,
		colour = rgb(255, 190, 60),
		roles = { "movie_star", "champion", "famous_dj" },
	},
	{
		id = "secret",
		chance = 0.1,
		earns = 50,
		firstFloor = 5,
		scale = 2.2,
		patience = 90,
		colour = rgb(255, 80, 200),
		roles = { "alien", "robot_dj", "time_traveller" },
	},
} :: { Tier }

-- The name each role is shown with (the role ids are the art's file names).
GuestRarity.roleNames = {
	promoter = "Promoter",
	dancer = "Dancer",
	skater = "Skater",
	influencer = "Local Influencer",
	streamer = "Streamer",
	rapper = "Rapper",
	football_star = "Football Star",
	movie_star = "Movie Star",
	champion = "World Champion",
	famous_dj = "Famous DJ",
	alien = "Alien",
	robot_dj = "Robot DJ",
	time_traveller = "Time Traveller",
} :: { [string]: string }

GuestRarity.byId = {} :: { [Types.Rarity]: Tier }
-- 1..5, the number the save stores for a rarity.
GuestRarity.index = {} :: { [Types.Rarity]: number }
for position, tier in GuestRarity.tiers do
	GuestRarity.byId[tier.id] = tier
	GuestRarity.index[tier.id] = position
end

return GuestRarity
