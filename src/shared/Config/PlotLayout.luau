--!strict
-- Where things sit on every tower plot, in studs, relative to the plot's origin (the centre of its
-- base's top face). Local -Z points at the plaza's fountain; the tower stands in the back half
-- (docs/superpowers/specs/2026-11-07-grow-a-club-design.md).

return {
	size = Vector3.new(72, 0.5, 72), -- the plot's base
	-- The tower: every floor has the same footprint and height, so floors stack cleanly. Floor 1's
	-- floor is the plot's top; floor n's is (n - 1) × floorHeight above it. The room inside a floor
	-- is `width - 2 × wall` by `depth - 2 × wall`, with walls `wallHeight` high and no ceiling.
	tower = {
		width = 48, -- along X
		depth = 40, -- along Z
		centreZ = 10, -- the footprint's centre, behind the plot's middle
		floorHeight = 16,
		wallHeight = 14, -- the floor above's slab fills the rest
		wall = 1,
	},
	-- The glass elevator on the outside of the tower, at its front right as seen from the plaza
	-- (+X): a shaft `size` wide, its centre at `centre` on the plot (y = 0).
	elevator = {
		centre = Vector3.new(29, 0, -4),
		size = Vector3.new(9, 0, 9),
	},
	-- Each plot's interior: the current floor's room is built here, far from the plaza and out of its
	-- sight, so it can be bigger than the tower looks from outside. The first plot's at `start`, each
	-- next one `spacing` further on. World positions. (The biggest room is 100 x 80.)
	interiors = { start = Vector3.new(3000, 0, 0), spacing = Vector3.new(400, 0, 0) },
	spawn = Vector3.new(0, 0, -24), -- in front of the tower, facing it
	sign = Vector3.new(-22, 3.4, -30), -- the owner's sign, at the plot's front left
	register = Vector3.new(-18, 0, -14), -- relative to the current floor's origin; each floor sets its own
	buttonSlots = { Vector3.new(-8, 0, -12), Vector3.new(0, 0, -12), Vector3.new(8, 0, -12) },
	padSize = 5, -- width and depth of a button pad
	moveOnSlot = 2, -- the button slot the Move On pad takes once a floor is finished
	-- The plaza: the plots stand on a ring around the fountain, facing it.
	plaza = {
		ringRadius = 110, -- from the fountain to a plot's centre
		slots = 6,
		lampRadius = 78, -- the lamp at the front of each gap between plots
		-- The dressing after Filip's references (docs/concept/grow-a-club/08-, 09-plaza-ref-*), kept sparse
		-- on his word ("not too crowded"): one small group per gap, nothing on the walk from the fountain to
		-- a plot. tools/models/plaza_life.py builds the festoon and the road from these same numbers.
		corners = {
			radius = 50, -- from the fountain: the empty ring between the fountain's benches (22) and the plots (74)
			groups = { [2] = "popcorn", [3] = "taco", [4] = "cafe", [5] = "icecream", [6] = "bikes" },
		},
		-- String lights from a pole in front of each plot to the lamps of the gaps beside it.
		-- The pole stands `poleShift` studs to the side, off the straight walk (and view) from a plot to the
		-- fountain: on the axis it hid the fountain from every spawn (MapCheck, 2026-11-07).
		festoon = { poleRadius = 46, poleShift = 8, skipGap = 1 }, -- not over gap 1: the leaderboard stands there
		-- Low hedges round each plot's sides and back, on the plot (its local numbers); the front stays open.
		hedge = { length = 24, side = 35, back = 35, sideCentres = { -2, 22 }, backCentres = { -24, 0, 24 } },
		-- The ring road round the plots: sidewalk from the paving's edge (130) to `inner`, two lanes to
		-- `outer`, a far sidewalk to `walk`. The skyline starts at ringRadius + 120 = 230.
		road = { inner = 160, outer = 184, walk = 194, crossings = { 2, 4, 6 } },
		-- Cars waiting at the red lights, by crossing gap and lane (the inner lane drives towards a larger
		-- angle round the plaza, the outer one back).
		cars = {
			{ gap = 2, lane = "inner", id = "plaza_taxi" },
			{ gap = 2, lane = "outer", id = "plaza_car_pink" },
			{ gap = 4, lane = "inner", id = "plaza_car_cyan" },
			{ gap = 6, lane = "outer", id = "plaza_taxi" },
		},
		-- The skyline's dressing, by angle in degrees round the plaza (0 = plot 1): LED boards on the
		-- nearest wide tower's face, searchlight beams from roofs, and a wire disco globe on one roof.
		city = {
			boards = {
				{ angle = 20, id = "plaza_led_dj" },
				{ angle = 140, id = "plaza_led_crowd" },
				{ angle = 215, id = "plaza_led_dj" },
				{ angle = 300, id = "plaza_led_crowd" },
			},
			searchlights = { 60, 175, 255, 340 },
			globe = 100,
		},
	},
}
