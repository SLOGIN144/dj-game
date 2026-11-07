--!strict
-- Builds a floor's blockout (Types.Blockout) from a short theme (Config/Blockouts/Floors): the room
-- inside the tower and every item slot (Config/Items: "<floor>_<slot>"). Every floor shares one
-- footprint (Config/PlotLayout.tower), so the room, the booth, the dance floor and the elevator door
-- are always in the same places, and only colours, materials and the two themed props change. These
-- are blockouts: real models replace them later (docs/art-pipeline.md).
--
-- Room space: the floor's origin is the centre of the tower's footprint at floor level. The room is
-- x -23..23, z -19..19; -Z faces the plaza (a glass front), the booth is at the back (+Z), the
-- elevator door is in the +X wall near the front. The floor's top is at y = 0.2.

local PlotLayout = require(script.Parent.Parent.PlotLayout)
local Types = require(script.Parent.Parent.Parent.Types)

local FloorKit = {}

export type Theme = {
	wall: Color3,
	floor: Color3,
	floorMaterial: Enum.Material?,
	wallMaterial: Enum.Material?,
	trim: Color3, -- skirting, frames, the truss
	wood: Color3, -- tables, counters, the booth
	fabric: Color3, -- seats
	slogan: string, -- the neon sign's text
	propA: string, -- the themed prop in the back-left corner (see PROPS below)
	propB: string?, -- the themed prop in the back-right corner
}

local v = Vector3.new
local rgb = Color3.fromRGB

local DARK = rgb(26, 26, 32)
local METAL = rgb(120, 124, 136)
local WHITE = rgb(236, 236, 244)
local GLASS = rgb(150, 190, 230)
local NEON = Enum.Material.Neon

local TOWER = PlotLayout.tower
local HX = TOWER.width / 2 - TOWER.wall -- 23: the room's inner half width
local HZ = TOWER.depth / 2 - TOWER.wall -- 19: the room's inner half depth
local TOP = 0.2 -- the floor's surface
local WALL_TOP = TOP + TOWER.wallHeight
local DOOR_Z = PlotLayout.elevator.centre.Z - TOWER.centreZ -- the elevator door, along the +X wall
local DOOR_HALF = 3.5 -- half the doorway's width (the door frame is 7 wide)
local DOOR_HEIGHT = 9

local function part(size: Vector3, offset: Vector3, colour: Color3, extra: { [string]: any }?): Types.PartSpec
	local spec: any = { size = size, offset = offset, colour = colour }
	if extra then
		for key, value in extra do
			spec[key] = value
		end
	end
	return spec :: Types.PartSpec
end

local function append(into: { Types.PartSpec }, from: { Types.PartSpec })
	for _, spec in from do
		table.insert(into, spec)
	end
end

type Ctx = { theme: Theme, accent: Color3, second: Color3 }

-- The room that's always there: floor, walls, a glass front, the doorway to the elevator, the
-- floor's name on the back wall and an accent strip along the top of the walls.
local function shell(ctx: Ctx, name: string): { Types.PartSpec }
	local t = ctx.theme
	local wallMat = t.wallMaterial or Enum.Material.SmoothPlastic
	local specs: { Types.PartSpec } = {
		part(v(TOWER.width, 0.2, TOWER.depth), v(0, TOP - 0.1, 0), t.floor, { material = t.floorMaterial }),
	}
	local h = TOWER.wallHeight
	local wallY = TOP + h / 2
	-- Back wall, with the floor's name in its accent colour.
	table.insert(specs, part(v(TOWER.width, h, 1), v(0, wallY, HZ + 0.5), t.wall, { material = wallMat }))
	table.insert(
		specs,
		part(v(18, 2.6, 0.2), v(0, WALL_TOP - 2.4, HZ - 0.15), DARK, { -- its front (-Z) faces the room
			text = { text = string.upper(name), colour = ctx.accent },
			collide = false,
		})
	)
	-- The left wall (-X), solid.
	table.insert(specs, part(v(1, h, TOWER.depth), v(-HX - 0.5, wallY, 0), t.wall, { material = wallMat }))
	-- The right wall (+X), with the doorway to the elevator.
	local frontEnd, backStart = DOOR_Z - DOOR_HALF, DOOR_Z + DOOR_HALF
	local frontLen = frontEnd - -(HZ + 1)
	local backLen = (HZ + 1) - backStart
	table.insert(
		specs,
		part(v(1, h, frontLen), v(HX + 0.5, wallY, -(HZ + 1) + frontLen / 2), t.wall, { material = wallMat })
	)
	table.insert(
		specs,
		part(v(1, h, backLen), v(HX + 0.5, wallY, backStart + backLen / 2), t.wall, { material = wallMat })
	)
	table.insert(
		specs,
		part(
			v(1, h - DOOR_HEIGHT, DOOR_HALF * 2),
			v(HX + 0.5, TOP + DOOR_HEIGHT + (h - DOOR_HEIGHT) / 2, DOOR_Z),
			t.wall,
			{ material = wallMat }
		)
	)
	-- The front (-Z): a low wall and glass above it, so the plaza sees the party.
	table.insert(specs, part(v(TOWER.width, 3, 1), v(0, TOP + 1.5, -HZ - 0.5), t.wall, { material = wallMat }))
	table.insert(
		specs,
		part(v(TOWER.width - 2, h - 3, 0.4), v(0, TOP + 3 + (h - 3) / 2, -HZ - 0.5), GLASS, {
			material = Enum.Material.Glass,
			transparency = 0.6,
		})
	)
	for _, x in { -HX - 0.5, HX + 0.5 } do
		table.insert(specs, part(v(1, h - 3, 1), v(x, TOP + 3 + (h - 3) / 2, -HZ - 0.5), t.trim))
	end
	-- Two soft fill lights high up, so an empty room isn't black (the bought lights do the show).
	for _, x in { -11, 11 } do
		table.insert(
			specs,
			part(v(1, 1, 1), v(x, WALL_TOP - 1, 0), ctx.accent, {
				transparency = 1,
				collide = false,
				light = { colour = ctx.accent:Lerp(WHITE, 0.6), brightness = 0.8, range = 30 },
			})
		)
	end
	-- Skirting and the accent strip round the top of the walls.
	table.insert(specs, part(v(TOWER.width - 2, 0.6, 0.2), v(0, TOP + 0.3, HZ - 0.1), t.trim, { collide = false }))
	for _, z in { HZ + 0.6, -HZ - 0.6 } do
		table.insert(
			specs,
			part(v(TOWER.width, 0.4, 0.3), v(0, WALL_TOP - 0.2, z), ctx.accent, { material = NEON, collide = false })
		)
	end
	for _, x in { HX + 0.6, -HX - 0.6 } do
		table.insert(
			specs,
			part(v(0.3, 0.4, TOWER.depth), v(x, WALL_TOP - 0.2, 0), ctx.accent, { material = NEON, collide = false })
		)
	end
	return specs
end

-- Themed props, each a few parts in a 9 x 9 corner `at` (bottom centre), facing the room's middle.
local PROPS: { [string]: (ctx: Ctx, at: Vector3) -> { Types.PartSpec } } = {
	banner = function(ctx, at)
		return {
			part(v(0.3, 9, 0.3), v(at.X - 4, TOP + 4.5, at.Z + 3.5), ctx.theme.wood),
			part(v(0.3, 9, 0.3), v(at.X + 4, TOP + 4.5, at.Z + 3.5), ctx.theme.wood),
			part(v(8, 3.4, 0.15), v(at.X, TOP + 7, at.Z + 3.5), WHITE, {
				text = { text = "PARTY HERE", colour = ctx.accent },
				collide = false,
			}),
		}
	end,
	shelves = function(ctx, at)
		local specs = {}
		for i = 0, 2 do
			table.insert(specs, part(v(8, 0.3, 2.4), v(at.X, TOP + 1.5 + i * 2.6, at.Z + 3), METAL))
			table.insert(specs, part(v(1.4, 1, 1.2), v(at.X - 2 + i * 2, TOP + 2.2 + i * 2.6, at.Z + 3), ctx.accent))
		end
		table.insert(specs, part(v(0.3, 8, 2.4), v(at.X - 4, TOP + 4, at.Z + 3), METAL))
		table.insert(specs, part(v(0.3, 8, 2.4), v(at.X + 4, TOP + 4, at.Z + 3), METAL))
		return specs
	end,
	washers = function(ctx, at)
		local specs = {}
		for i = 0, 2 do
			local x = at.X - 3 + i * 3
			table.insert(specs, part(v(2.8, 3.2, 2.8), v(x, TOP + 1.6, at.Z + 2.6), WHITE))
			table.insert(
				specs,
				part(v(0.2, 1.8, 1.8), v(x, TOP + 1.8, at.Z + 1.15), ctx.accent, {
					shape = Enum.PartType.Cylinder,
					rotation = v(0, 90, 0),
					material = NEON,
					collide = false,
					lightRole = "screen",
				})
			)
		end
		return specs
	end,
	balloons = function(ctx, at)
		local specs = {}
		local colours = { ctx.accent, ctx.second, WHITE, ctx.accent, ctx.second }
		for i, colour in colours do
			local angle = i * 1.3
			local x, z = at.X + math.cos(angle) * 1.6, at.Z + math.sin(angle) * 1.6
			local y = TOP + 6 + (i % 3) * 0.9
			table.insert(
				specs,
				part(v(1.8, 2.1, 1.8), v(x, y, z), colour, { shape = Enum.PartType.Ball, collide = false })
			)
			table.insert(
				specs,
				part(v(0.05, y - TOP - 1, 0.05), v(x, TOP + (y - TOP - 1) / 2, z), WHITE, { collide = false })
			)
		end
		return specs
	end,
	hoops = function(ctx, at)
		return {
			part(v(0.6, 10, 0.6), v(at.X, TOP + 5, at.Z + 3.5), METAL),
			part(v(5, 3.4, 0.3), v(at.X, TOP + 10, at.Z + 3.1), WHITE),
			part(v(0.2, 2.2, 2.2), v(at.X, TOP + 8.6, at.Z + 1.6), ctx.accent, {
				shape = Enum.PartType.Cylinder,
				rotation = v(0, 0, 90),
				collide = false,
			}),
		}
	end,
	graffiti = function(ctx, at)
		return {
			part(v(9, 8, 0.3), v(at.X, TOP + 5, at.Z + 4), rgb(60, 60, 70)),
			part(v(8, 3, 0.1), v(at.X, TOP + 5.5, at.Z + 3.8), ctx.second, {
				text = { text = "DROP", colour = ctx.accent },
				collide = false,
			}),
		}
	end,
	rails = function(ctx, at)
		local specs = {}
		for i = 0, 3 do
			table.insert(specs, part(v(0.3, 3, 0.3), v(at.X - 4.5 + i * 3, TOP + 1.5, at.Z), METAL))
		end
		table.insert(specs, part(v(9.4, 0.4, 0.4), v(at.X, TOP + 3, at.Z), ctx.accent, { material = NEON }))
		return specs
	end,
	cabinets = function(ctx, at)
		local specs = {}
		for i = 0, 2 do
			local x = at.X - 3 + i * 3
			table.insert(specs, part(v(2.6, 6, 2.4), v(x, TOP + 3, at.Z + 3), DARK))
			table.insert(
				specs,
				part(v(2.2, 1.8, 0.1), v(x, TOP + 4.4, at.Z + 1.75), ctx.accent, {
					material = NEON,
					collide = false,
					lightRole = "screen",
				})
			)
			table.insert(specs, part(v(2.4, 0.3, 1), v(x, TOP + 3.2, at.Z + 1.6), ctx.second, { collide = false }))
		end
		return specs
	end,
	rope = function(_ctx, at)
		local specs = {}
		for i = 0, 2 do
			table.insert(specs, part(v(0.5, 3, 0.5), v(at.X - 4 + i * 4, TOP + 1.5, at.Z), rgb(214, 170, 70)))
		end
		table.insert(specs, part(v(8, 0.35, 0.35), v(at.X, TOP + 2.5, at.Z), rgb(190, 30, 50), { collide = false }))
		return specs
	end,
	lanterns = function(ctx, at)
		local specs = {}
		for i = 0, 3 do
			local x = at.X - 4.5 + i * 3
			local z = at.Z + (i % 2) * 2
			table.insert(specs, part(v(0.05, 2, 0.05), v(x, WALL_TOP - 1, z), DARK, { collide = false }))
			table.insert(
				specs,
				part(v(1.8, 2.2, 1.8), v(x, WALL_TOP - 3, z), ctx.accent, {
					shape = Enum.PartType.Ball,
					material = NEON,
					collide = false,
					light = { colour = ctx.accent, brightness = 0.6, range = 10 },
				})
			)
		end
		return specs
	end,
	carhood = function(ctx, at)
		return {
			part(v(7, 1.2, 4), v(at.X, TOP + 0.6, at.Z + 2), ctx.second),
			part(v(7, 0.4, 3), v(at.X, TOP + 1.6, at.Z + 1.8), ctx.second, { rotation = v(-12, 0, 0) }),
			part(v(1.2, 0.6, 0.2), v(at.X - 2.6, TOP + 0.9, at.Z - 0.05), WHITE, { material = NEON, collide = false }),
			part(v(1.2, 0.6, 0.2), v(at.X + 2.6, TOP + 0.9, at.Z - 0.05), WHITE, { material = NEON, collide = false }),
		}
	end,
	bubbles = function(ctx, at)
		return {
			part(v(2.4, 2, 2.4), v(at.X, TOP + 1, at.Z + 2), METAL),
			part(v(1.2, 0.6, 1.2), v(at.X, TOP + 2.3, at.Z + 2), ctx.accent, {
				material = NEON,
				collide = false,
				smoke = { colour = WHITE, opacity = 0.25, size = 2, rise = 3 },
			}),
		}
	end,
	schoolbanner = function(_ctx, at)
		return {
			part(v(10, 3, 0.15), v(at.X, WALL_TOP - 3, at.Z + 4), rgb(70, 40, 120), {
				text = { text = "SCHOOL DANCE", colour = rgb(255, 220, 90) },
				collide = false,
			}),
		}
	end,
	claw = function(ctx, at)
		return {
			part(v(3.4, 2.4, 3.4), v(at.X, TOP + 1.2, at.Z + 2), ctx.second),
			part(
				v(3.2, 3.6, 3.2),
				v(at.X, TOP + 4.2, at.Z + 2),
				GLASS,
				{ material = Enum.Material.Glass, transparency = 0.5 }
			),
			part(v(3.4, 0.6, 3.4), v(at.X, TOP + 6.3, at.Z + 2), ctx.accent, { material = NEON }),
		}
	end,
	screen = function(ctx, at)
		return {
			part(v(9, 5, 0.4), v(at.X, TOP + 7, at.Z + 4), DARK),
			part(v(8.4, 4.4, 0.1), v(at.X, TOP + 7, at.Z + 3.75), ctx.accent, {
				material = NEON,
				collide = false,
				lightRole = "wall",
			}),
		}
	end,
}

-- The item slots: what each one adds to the room.
local SLOTS: { [string]: (ctx: Ctx) -> { Types.PartSpec } } = {
	-- The DJ booth at the back, facing the room; the decks are the player's (ProximityPrompt "Play").
	booth = function(ctx)
		local t = ctx.theme
		return {
			part(v(12, 3.4, 3), v(0, TOP + 1.7, 12), t.wood),
			part(v(12.4, 0.3, 3.4), v(0, TOP + 3.55, 12), t.trim),
			part(
				v(11, 0.4, 0.2),
				v(0, TOP + 2.4, 10.45),
				ctx.accent,
				{ material = NEON, collide = false, lightRole = "led" }
			),
			part(v(3, 0.25, 2), v(-2.2, TOP + 3.8, 12), DARK, { collide = false }),
			part(v(3, 0.25, 2), v(2.2, TOP + 3.8, 12), DARK, { collide = false }),
			part(v(2.4, 1.6, 0.15), v(0, TOP + 4.6, 12.8), ctx.second, {
				rotation = v(-15, 0, 0),
				material = NEON,
				collide = false,
				lightRole = "screen",
			}),
		}
	end,
	speakers = function(ctx)
		local specs = {}
		for _, x in { -9.5, 9.5 } do
			table.insert(specs, part(v(3.2, 6.4, 3), v(x, TOP + 3.2, 13), DARK))
			table.insert(
				specs,
				part(v(0.3, 2.2, 2.2), v(x, TOP + 2.2, 11.4), ctx.accent, {
					shape = Enum.PartType.Cylinder,
					rotation = v(0, 90, 0),
					material = NEON,
					collide = false,
					lightRole = "speaker",
				})
			)
			table.insert(
				specs,
				part(v(0.3, 1.2, 1.2), v(x, TOP + 4.8, 11.4), WHITE, {
					shape = Enum.PartType.Cylinder,
					rotation = v(0, 90, 0),
					collide = false,
					lightRole = "speaker",
				})
			)
		end
		return specs
	end,
	dancefloor = function(ctx)
		local specs = {}
		for row = 0, 2 do
			for column = 0, 3 do
				local colour = if (row + column) % 2 == 0 then ctx.accent else ctx.second
				table.insert(
					specs,
					part(v(5.2, 0.1, 5.2), v(-8.1 + column * 5.4, TOP + 0.05, -6.4 + row * 5.4), colour, {
						material = NEON,
						transparency = 0.35,
						collide = false,
						lightRole = "led",
					})
				)
			end
		end
		return specs
	end,
	lights = function(ctx)
		local specs = {
			part(v(TOWER.width - 4, 0.6, 0.6), v(0, WALL_TOP - 1.2, 16.5), ctx.theme.trim, { collide = false }),
		}
		for _, x in { -18, -6, 6, 18 } do
			local colour = if x < 0 then ctx.accent else ctx.second
			table.insert(specs, part(v(1, 1.2, 1), v(x, WALL_TOP - 2.2, 16.5), DARK, { collide = false }))
			table.insert(
				specs,
				part(v(0.8, 0.8, 0.1), v(x, WALL_TOP - 2.4, 15.9), colour, {
					rotation = v(-30, 0, 0),
					material = NEON,
					collide = false,
					light = { colour = colour, brightness = 2, range = 40, spot = 45 },
					lightRole = "spot",
					beam = { length = 26, width = 3 },
				})
			)
		end
		return specs
	end,
	lounge = function(ctx)
		local f = ctx.theme.fabric
		return {
			part(v(4, 1.4, 12), v(20.5, TOP + 0.7, 2), f),
			part(v(1, 2.6, 12), v(22.4, TOP + 1.7, 2), f),
			part(v(4, 1.8, 1), v(20.5, TOP + 1.2, -4.4), f),
			part(v(4, 1.8, 1), v(20.5, TOP + 1.2, 8.4), f),
			part(v(2.4, 1.4, 4), v(16.6, TOP + 0.7, 2), ctx.theme.wood),
		}
	end,
	counter = function(ctx)
		local t = ctx.theme
		local specs = {
			part(v(3, 3.4, 12), v(-20.5, TOP + 1.7, 2), t.wood),
			part(v(3.4, 0.3, 12.4), v(-20.5, TOP + 3.55, 2), t.trim),
			part(v(0.2, 0.4, 11), v(-18.9, TOP + 2.6, 2), ctx.accent, { material = NEON, collide = false }),
		}
		for _, z in { -2, 2, 6 } do
			table.insert(
				specs,
				part(v(1.4, 2.4, 1.4), v(-17.4, TOP + 1.2, z), ctx.theme.fabric, {
					shape = Enum.PartType.Cylinder,
					rotation = v(0, 0, 90),
				})
			)
			-- Soda cans on the counter: no alcohol (GDD content rules).
			table.insert(specs, part(v(0.4, 0.7, 0.4), v(-20.5, TOP + 4.05, z), ctx.second, { collide = false }))
		end
		return specs
	end,
	propA = function(ctx)
		return PROPS[ctx.theme.propA](ctx, v(-17, TOP, 14))
	end,
	propB = function(ctx)
		return PROPS[ctx.theme.propB or "banner"](ctx, v(17, TOP, 14))
	end,
	-- A better controller on the booth.
	gear = function(ctx)
		return {
			part(v(6, 0.4, 2.2), v(0, TOP + 3.9, 11.6), DARK, { collide = false }),
			part(
				v(5.6, 0.1, 0.3),
				v(0, TOP + 4.15, 10.7),
				ctx.accent,
				{ material = NEON, collide = false, lightRole = "led" }
			),
		}
	end,
	neon = function(ctx)
		return {
			part(v(12, 2.6, 0.2), v(0, WALL_TOP - 6.2, HZ - 0.2), DARK, {
				text = { text = ctx.theme.slogan, colour = ctx.second },
				light = { colour = ctx.second, brightness = 1, range = 14 },
				lightRole = "neon",
				collide = false,
			}),
		}
	end,
	disco = function(_ctx)
		return {
			part(v(0.1, 2.6, 0.1), v(0, WALL_TOP - 1.3, -1), DARK, { collide = false }),
			part(v(2.6, 2.6, 2.6), v(0, WALL_TOP - 3.6, -1), rgb(220, 220, 230), {
				shape = Enum.PartType.Ball,
				material = Enum.Material.Foil,
				collide = false,
				light = { colour = WHITE, brightness = 1, range = 26 },
				lightRole = "disco",
			}),
		}
	end,
	-- The bigger till next to the register.
	register = function(ctx)
		return {
			part(v(4, 3, 2.4), v(-18, TOP + 1.5, -9.5), ctx.theme.wood),
			part(v(1.8, 1, 0.2), v(-18, TOP + 3.6, -9.6), rgb(120, 255, 160), { material = NEON, collide = false }),
		}
	end,
	-- The star DJ booking board on the left wall (Services/StarDjs puts its prompt on the biggest part).
	board = function(ctx)
		return {
			part(v(0.4, 5, 8), v(-HX + 0.3, TOP + 5, -4), DARK),
			part(v(7.4, 4.4, 0.1), v(-HX + 0.55, TOP + 5, -4), ctx.accent, {
				rotation = v(0, -90, 0), -- its front faces into the room (+X)
				text = { text = "BOOK A DJ", colour = WHITE },
				collide = false,
			}),
		}
	end,
	popper = function(ctx)
		return {
			part(v(1.2, 2.4, 1.2), v(-12.5, TOP + 1.2, -9.5), ctx.accent, { fx = "confetti" }),
			part(v(1.2, 2.4, 1.2), v(12.5, TOP + 1.2, -9.5), ctx.accent, { fx = "confetti" }),
		}
	end,
	co2 = function(_ctx)
		return {
			part(v(1.4, 1.4, 1.4), v(-7, TOP + 0.7, 10), METAL, { fx = "co2" }),
			part(v(1.4, 1.4, 1.4), v(7, TOP + 0.7, 10), METAL, { fx = "co2" }),
		}
	end,
	fireworks = function(_ctx)
		return {
			part(v(1.6, 1, 1.6), v(-21, WALL_TOP + 0.5, 18), DARK, { fx = "fireworks" }),
			part(v(1.6, 1, 1.6), v(21, WALL_TOP + 0.5, 18), DARK, { fx = "fireworks" }),
		}
	end,
}

-- Where guests dance: a grid over the dance floor and round it, nearest the booth first.
local function guestSpots(): { Vector3 }
	local spots = {}
	for x = -10, 10, 2.5 do
		for z = -9, 7, 2.3 do
			table.insert(spots, v(x, TOP, z))
		end
	end
	table.sort(spots, function(a, b)
		return (a - v(0, TOP, 6)).Magnitude < (b - v(0, TOP, 6)).Magnitude
	end)
	return spots
end

-- The whole blockout of floor `id`, from its theme and its items.
function FloorKit.build(
	id: string,
	name: string,
	theme: Theme,
	accent: Color3,
	second: Color3,
	items: { Types.Item }
): Types.Blockout
	local ctx: Ctx = { theme = theme, accent = accent, second = second }
	local itemSpecs: { [string]: { Types.PartSpec } } = {}
	local boothId = items[1].id
	local speakerId = nil
	for _, item in items do
		local slot = string.sub(item.id, #id + 2)
		local builder = SLOTS[slot]
		assert(builder, "no room kit slot for " .. item.id)
		local specs = {}
		append(specs, builder(ctx))
		itemSpecs[item.id] = specs
		if slot == "speakers" then
			speakerId = item.id
		end
	end
	local arrival = v(HX - 4, 0, DOOR_Z)
	return {
		shell = shell(ctx, name),
		items = itemSpecs,
		guests = {
			entrance = v(HX - 4, TOP, DOOR_Z),
			spots = guestSpots(),
			lookAt = v(0, TOP, 14),
		},
		decks = {
			itemId = boothId,
			stand = v(0, TOP, 14.6),
			camera = v(0, 9.5, 18.4),
			cameraLookAt = v(0, 2.6, -6),
		},
		speakerItem = speakerId,
		layout = {
			buttonSlots = PlotLayout.buttonSlots,
			register = PlotLayout.register,
			spawn = arrival,
			-- The elevator door fills the doorway in the +X wall; its front (-Z) faces into the room.
			exit = CFrame.new(HX + 0.5, TOP, DOOR_Z) * CFrame.Angles(0, math.pi / 2, 0),
		},
	}
end

return FloorKit
