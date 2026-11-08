--!strict
-- The 20 guests who come to the club (docs/superpowers/specs/2026-11-08-living-guests-design.md): each a whole
-- look, so no two guests in a room are dressed alike until there are more than 20. The server builds each one
-- once as an R15 rig from a HumanoidDescription; clients clone them.
--
-- Hair, glasses, the necklace, and the catalog shirts and pants are free items made by Roblox (creator "Roblox",
-- price 0), read from catalog.roblox.com on 2026-11-08. A `shirt` that is a string is one of the club's own
-- shirts, drawn by tools/clothing/shirts.ps1 and uploaded as an image: its image id is in `clubShirts`. Never invent an id here.

local Guests = {}

export type Outfit = {
	name: string, -- for the Explorer and the specs only; never shown
	hair: number, -- a hair accessory
	shirt: number | string, -- a catalog shirt, or the key of one of clubShirts
	pants: number,
	skin: number, -- index into skins
	face: number?, -- glasses
	neck: number?, -- a necklace
	height: number, -- HumanoidDescription.HeightScale
	width: number, -- WidthScale and DepthScale
	bodyType: number, -- BodyTypeScale, 0 = classic blocky, 1 = tall and slender
	proportion: number, -- ProportionScale (only with a bodyType above 0)
}

-- The club's own shirts: image asset ids of art/clothing/<key>.png, uploaded to Filip's account on 2026-11-08 as
-- decals (the decal id is in the comment; ShirtTemplate needs the image id inside it).
Guests.clubShirts = {
	club_coral_tee = 77239720698404, -- decal 71741769962801
	club_mustard_hoodie = 84115001697101, -- decal 99102631207889
	club_lilac_vibes = 121892443079353, -- decal 80886246626158
	club_black_neon = 111311822689444, -- decal 111497936795967
	club_raglan = 137956388987442, -- decal 129516028565886
	club_red_flannel = 79953264836736, -- decal 126570353478315
	club_breton = 97275842957469, -- decal 77641593291393
	club_yellow_tank = 123796166924176, -- decal 138510602054863
	club_purple_bomber = 83000745704766, -- decal 116912873353886
} :: { [string]: number }

-- Roblox's own clips, read on 2026-11-08 from the default Animate script every R15 character carries (walk, idle,
-- and its "dance", "dance2" and "dance3" emotes). Each guest dances one of the three.
Guests.clips = {
	walk = "rbxassetid://10921255446",
	idle = "rbxassetid://10921248039",
	sit = "rbxassetid://2506281703", -- the Animate script's "sit"
	dances = { "rbxassetid://507771019", "rbxassetid://507776043", "rbxassetid://507777268" },
}

Guests.skins = {
	Color3.fromRGB(255, 224, 196),
	Color3.fromRGB(245, 200, 165),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(214, 160, 120),
	Color3.fromRGB(196, 140, 104),
	Color3.fromRGB(160, 110, 80),
	Color3.fromRGB(124, 84, 62),
	Color3.fromRGB(90, 60, 44),
}

local SHADES, AVIATORS, NECKLACE = 376527500, 376526673, 376527115

local function outfit(
	name: string,
	hair: number,
	shirt: number | string,
	pants: number,
	skin: number,
	height: number,
	width: number,
	bodyType: number,
	proportion: number,
	extra: { face: number?, neck: number? }?
): Outfit
	return {
		name = name,
		hair = hair,
		shirt = shirt,
		pants = pants,
		skin = skin,
		face = extra and extra.face,
		neck = extra and extra.neck,
		height = height,
		width = width,
		bodyType = bodyType,
		proportion = proportion,
	}
end

-- Hair, shirt, pants, skin, height, width, body type, proportion, extras. Every hair and every shirt appears once.
Guests.outfits = {
	outfit("Denim", 9243992729, 398633584, 382537569, 2, 1.0, 0.95, 0.1, 0.5), -- Short and Sleek Black, Denim Jacket with White Hoodie
	outfit("Biker", 7193450455, 144076358, 398633812, 7, 1.04, 1.0, 0.2, 0.2, { face = AVIATORS }), -- Curly Afro Black, Motorcycle Shirt
	outfit("Jersey", 9244038785, 382538059, 382537950, 3, 0.96, 0.9, 0, 0), -- Surfer Red, Green Jersey
	outfit("Starburst", 451220849, 398634295, 398634487, 5, 0.98, 0.85, 0.3, 0.8), -- Lavender Updo, Pastel Starburst Top
	outfit("Plaid", 7193405096, 398635081, 382538503, 8, 1.02, 1.0, 0.1, 0.4), -- Curly Fade Black, Blue Plaid Shirt
	outfit("Teal Top", 7193445686, 4047886060, 382537806, 1, 0.94, 0.85, 0.2, 0.9, { neck = NECKLACE }), -- Wavy Middle Part Blonde, Purple and Teal Top
	outfit("Pizza Fan", 376524487, 4047884939, 144076760, 4, 0.92, 1.0, 0, 0), -- Blonde Spiked Hair, My Favorite Pizza Shirt
	outfit("Guitar", 9174355709, 4047884046, 398635338, 6, 1.05, 0.95, 0.2, 0.3), -- Sideswept Dreads Black, Guitar Tee with Black Jacket
	outfit("Teal", 7193444640, 382537702, 382537569, 3, 0.97, 0.88, 0.25, 0.7), -- Pony Tail Red, Teal Shirt
	outfit("Stripes", 3814474927, 144076436, 382538503, 7, 1.0, 0.92, 0.1, 0.5, { face = SHADES }), -- Cool Side Shave, Grey Striped Shirt
	outfit("Heart Pizza", 9244148336, 382537085, 382537950, 2, 0.95, 0.9, 0.15, 0.6), -- Braided Hair Blonde, I <3 Pizza Shirt
	outfit("Coral", 7193448258, "club_coral_tee", 382537806, 5, 0.99, 0.87, 0.3, 0.8), -- Wavy Middle Part Brown
	outfit("Hoodie", 9244010432, "club_mustard_hoodie", 382537569, 6, 1.03, 1.0, 0, 0), -- Curly Fade Brown
	outfit("Vibes", 3814476174, "club_lilac_vibes", 398633812, 8, 0.96, 0.86, 0.2, 0.9), -- Colorful Braids
	outfit("Neon", 451221329, "club_black_neon", 382538503, 1, 1.01, 0.93, 0.1, 0.4, { face = SHADES }), -- True Blue Hair
	outfit("Bass", 9174354743, "club_raglan", 144076760, 4, 1.04, 0.97, 0.25, 0.3), -- Top Knot Black
	outfit("Flannel", 9244033194, "club_red_flannel", 398635338, 2, 1.02, 1.0, 0.1, 0.2), -- Surfer Brown
	outfit("Breton", 7193449810, "club_breton", 398634487, 3, 0.93, 0.86, 0.3, 1.0, { neck = NECKLACE }), -- Straight Bangs Brown
	outfit("Tank", 7193451306, "club_yellow_tank", 382537950, 7, 0.97, 0.92, 0.15, 0.5), -- Curly Afro Cool Brown
	outfit("Bomber", 7193386173, "club_purple_bomber", 382537569, 4, 1.0, 0.95, 0.2, 0.4, { face = AVIATORS }), -- Side Part Blonde
}

return Guests
