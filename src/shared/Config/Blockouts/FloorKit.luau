--!strict
-- Builds a floor's blockout (Types.Blockout) from a short theme (Config/Blockouts/Floors): the room
-- and every item slot (Config/Items: "<floor>_<slot>"). The room is an interior of its own, away from
-- the plaza (Shared/Util/PlotSpace), so it can be bigger than the tower looks from outside; each floor
-- sets its own size, and the booth, dance floor and door keep the same places relative to the walls.
-- Only colours, materials, size and the two themed props change. These are blockouts: real models
-- replace them later (docs/art-pipeline.md).
--
-- Room space: the origin is the centre of the floor at floor level. The room is x -hx..hx,
-- z -hz..hz; the booth is at the back (+Z), the elevator door is in the front wall (-Z) near the
-- right corner (+X), where players arrive. The floor's top is at y = 0.2; the room has a ceiling.

local PlotLayout = require(script.Parent.Parent.PlotLayout)
local Types = require(script.Parent.Parent.Parent.Types)

local FloorKit = {}

export type Theme = {
	size: Vector3, -- the room inside: width (X), wall height (Y), depth (Z)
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
	stringLights: boolean?, -- the lights item also hangs warm string lights across the room
}

local v = Vector3.new
local rgb = Color3.fromRGB

local DARK = rgb(26, 26, 32)
local METAL = rgb(120, 124, 136)
local WHITE = rgb(236, 236, 244)
local GLASS = rgb(150, 190, 230)
local NEON = Enum.Material.Neon

local TOP = 0.2 -- the floor's surface
local DOOR_HALF = 3.5 -- half the doorway's width (the door frame is 7 wide)
local DOOR_HEIGHT = 9
local WALL = 1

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

-- Everything a builder needs: the theme, the colours and the room's measurements.
type Ctx = {
	theme: Theme,
	accent: Color3,
	second: Color3,
	hx: number, -- half the inner width
	hz: number, -- half the inner depth
	wallTop: number, -- y of the ceiling's underside
	back: number, -- z of the back wall's inner face (hz)
	doorX: number, -- x of the elevator door in the front wall
	danceFront: number, -- the dance floor's front and back edges (z) and half width
	danceBack: number,
	danceHalf: number,
}

-- The room that's always there: floor, walls with the elevator doorway, a ceiling, the floor's name
-- on the back wall, an accent strip round the top of the walls and soft fill lights.
local function shell(ctx: Ctx, name: string): { Types.PartSpec }
	local t = ctx.theme
	local hx, hz = ctx.hx, ctx.hz
	local width, depth = hx * 2 + WALL * 2, hz * 2 + WALL * 2
	local h = ctx.wallTop - TOP
	local wallY = TOP + h / 2
	local wallMat = t.wallMaterial or Enum.Material.SmoothPlastic
	local specs: { Types.PartSpec } = {
		part(v(width, 0.2, depth), v(0, TOP - 0.1, 0), t.floor, { material = t.floorMaterial }),
		part(v(width, 0.6, depth), v(0, ctx.wallTop + 0.3, 0), t.wall, { material = wallMat }),
		-- The back wall, with the floor's name in its accent colour.
		part(v(width, h, WALL), v(0, wallY, hz + WALL / 2), t.wall, { material = wallMat }),
		part(v(18, 2.6, 0.2), v(0, ctx.wallTop - 2.4, hz - 0.15), DARK, { -- its front (-Z) faces the room
			text = { text = string.upper(name), colour = ctx.accent },
			collide = false,
		}),
		-- The side walls.
		part(v(WALL, h, depth), v(-hx - WALL / 2, wallY, 0), t.wall, { material = wallMat }),
		part(v(WALL, h, depth), v(hx + WALL / 2, wallY, 0), t.wall, { material = wallMat }),
	}
	-- The front wall, with the doorway the elevator door fills.
	local left, right = ctx.doorX - DOOR_HALF, ctx.doorX + DOOR_HALF
	local leftLen = left + hx
	local rightLen = hx - right
	local z = -hz - WALL / 2
	table.insert(specs, part(v(leftLen, h, WALL), v(-hx + leftLen / 2, wallY, z), t.wall, { material = wallMat }))
	if rightLen > 0 then
		table.insert(specs, part(v(rightLen, h, WALL), v(hx - rightLen / 2, wallY, z), t.wall, { material = wallMat }))
	end
	table.insert(
		specs,
		part(
			v(DOOR_HALF * 2, h - DOOR_HEIGHT, WALL),
			v(ctx.doorX, TOP + DOOR_HEIGHT + (h - DOOR_HEIGHT) / 2, z),
			t.wall,
			{ material = wallMat }
		)
	)
	-- Soft fill lights under the ceiling, so an empty room isn't black (the bought lights do the show).
	for x = -hx + 12, hx - 11, 22 do
		for lz = -hz + 10, hz - 9, 20 do
			table.insert(
				specs,
				part(v(1, 1, 1), v(x, ctx.wallTop - 1, lz), ctx.accent, {
					transparency = 1,
					collide = false,
					light = { colour = ctx.accent:Lerp(WHITE, 0.6), brightness = 0.9, range = 30 },
					lightRole = "fill", -- dims and goes dark in a DJ set's build-up (Shared/Lights/LightCue)
				})
			)
		end
	end
	-- Skirting at the back and the accent strip round the top of the walls.
	table.insert(specs, part(v(hx * 2, 0.6, 0.2), v(0, TOP + 0.3, hz - 0.1), t.trim, { collide = false }))
	for _, sz in { hz - 0.2, -hz + 0.2 } do
		table.insert(
			specs,
			part(v(hx * 2, 0.4, 0.3), v(0, ctx.wallTop - 0.4, sz), ctx.accent, { material = NEON, collide = false })
		)
	end
	for _, sx in { hx - 0.2, -hx + 0.2 } do
		table.insert(
			specs,
			part(v(0.3, 0.4, hz * 2), v(sx, ctx.wallTop - 0.4, 0), ctx.accent, { material = NEON, collide = false })
		)
	end
	return specs
end

-- Themed props, each a few parts in a 9 x 9 corner `at` (bottom centre), backed against the back wall.
local PROPS: { [string]: (ctx: Ctx, at: Vector3) -> { Types.PartSpec } } = {
	banner = function(ctx, at)
		return {
			-- Decor doesn't collide (roblox-map rule 7): the posts stand in a corner a player may cross.
			part(v(0.3, 9, 0.3), v(at.X - 4, TOP + 4.5, at.Z + 3.5), ctx.theme.wood, { collide = false }),
			part(v(0.3, 9, 0.3), v(at.X + 4, TOP + 4.5, at.Z + 3.5), ctx.theme.wood, { collide = false }),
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
			table.insert(specs, part(v(0.05, 2, 0.05), v(x, ctx.wallTop - 1, z), DARK, { collide = false }))
			table.insert(
				specs,
				part(v(1.8, 2.2, 1.8), v(x, ctx.wallTop - 3, z), ctx.accent, {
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
	schoolbanner = function(ctx, at)
		return {
			part(v(10, 3, 0.15), v(at.X, ctx.wallTop - 3, at.Z + 4), rgb(70, 40, 120), {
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
-- The couch along the right wall and the counter along the left: their lengths, shared by their builders and
-- the bar.
local function loungeLength(ctx: Ctx): number
	return math.min(ctx.hz * 2 - 20, 20)
end

local function counterLength(ctx: Ctx): number
	return math.min(ctx.hz * 2 - 20, 18)
end

-- Warm string lights hung across the room under the ceiling: three thin glowing strands, each with two soft
-- PointLights, all with the "string" light role. Neon blooms white, so the strand is a darker warm colour than it
-- reads (docs/art-pipeline.md). Imported art brings its own bulbs (Config/LightCues.artRoles).
local STRING_GLOW = rgb(190, 120, 55)
local STRING_LIGHT = rgb(255, 180, 100)

local function stringLights(ctx: Ctx): { Types.PartSpec }
	local specs = {}
	local y = ctx.wallTop - 1.6
	for _, z in { -ctx.hz / 2, 0, ctx.hz / 2 } do
		table.insert(
			specs,
			part(v(ctx.hx * 2 - 2, 0.18, 0.18), v(0, y, z), STRING_GLOW, {
				material = NEON,
				collide = false,
				lightRole = "string",
			})
		)
		for _, x in { -ctx.hx / 2, ctx.hx / 2 } do
			table.insert(
				specs,
				part(v(1, 1, 1), v(x, y - 0.5, z), STRING_GLOW, {
					transparency = 1,
					collide = false,
					light = { colour = STRING_LIGHT, brightness = 0.8, range = 20 },
					lightRole = "string",
				})
			)
		end
	end
	return specs
end

local SLOTS: { [string]: (ctx: Ctx) -> { Types.PartSpec } } = {
	-- The DJ booth at the back, facing the room; the decks are the player's (ProximityPrompt "Play").
	booth = function(ctx)
		local t, z = ctx.theme, ctx.back - 7
		return {
			part(v(12, 3.4, 3), v(0, TOP + 1.7, z), t.wood),
			part(v(12.4, 0.3, 3.4), v(0, TOP + 3.55, z), t.trim),
			part(v(11, 0.4, 0.2), v(0, TOP + 2.4, z - 1.55), ctx.accent, {
				material = NEON,
				collide = false,
				lightRole = "led",
			}),
			part(v(3, 0.25, 2), v(-2.2, TOP + 3.8, z), DARK, { collide = false }),
			part(v(3, 0.25, 2), v(2.2, TOP + 3.8, z), DARK, { collide = false }),
			part(v(2.4, 1.6, 0.15), v(0, TOP + 4.6, z + 0.8), ctx.second, {
				rotation = v(-15, 0, 0),
				material = NEON,
				collide = false,
				lightRole = "screen",
			}),
		}
	end,
	speakers = function(ctx)
		local specs = {}
		local z = ctx.back - 6
		for _, x in { -9.5, 9.5 } do
			table.insert(specs, part(v(3.2, 6.4, 3), v(x, TOP + 3.2, z), DARK))
			table.insert(
				specs,
				part(v(0.3, 2.2, 2.2), v(x, TOP + 2.2, z - 1.6), ctx.accent, {
					shape = Enum.PartType.Cylinder,
					rotation = v(0, 90, 0),
					material = NEON,
					collide = false,
					lightRole = "speaker",
				})
			)
			table.insert(
				specs,
				part(v(0.3, 1.2, 1.2), v(x, TOP + 4.8, z - 1.6), WHITE, {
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
		local tile = 5.4
		local columns = math.max(2, math.floor(ctx.danceHalf * 2 / tile))
		local rows = math.max(2, math.floor((ctx.danceBack - ctx.danceFront) / tile))
		local x0 = -(columns - 1) * tile / 2
		local z0 = (ctx.danceFront + ctx.danceBack) / 2 - (rows - 1) * tile / 2
		for row = 0, rows - 1 do
			for column = 0, columns - 1 do
				local colour = if (row + column) % 2 == 0 then ctx.accent else ctx.second
				table.insert(
					specs,
					part(v(5.2, 0.1, 5.2), v(x0 + column * tile, TOP + 0.05, z0 + row * tile), colour, {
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
		local z = ctx.back - 2.5
		local y = ctx.wallTop
		local specs = {
			part(v(ctx.hx * 2 - 4, 0.6, 0.6), v(0, y - 1.2, z), ctx.theme.trim, { collide = false }),
		}
		local count = if ctx.hx > 34 then 6 else 4
		for i = 0, count - 1 do
			local x = -(ctx.hx - 5) + i * (2 * (ctx.hx - 5) / (count - 1))
			local colour = if x < 0 then ctx.accent else ctx.second
			table.insert(specs, part(v(1, 1.2, 1), v(x, y - 2.2, z), DARK, { collide = false }))
			table.insert(
				specs,
				part(v(0.8, 0.8, 0.1), v(x, y - 2.4, z - 0.6), colour, {
					rotation = v(-35, 0, 0),
					material = NEON,
					collide = false,
					light = { colour = colour, brightness = 2, range = 44, spot = 45 },
					lightRole = "spot",
					beam = { length = 30, width = 3 },
				})
			)
		end
		if ctx.theme.stringLights then
			append(specs, stringLights(ctx))
		end
		return specs
	end,
	lounge = function(ctx)
		local f = ctx.theme.fabric
		local x = ctx.hx - 2.5
		local length = loungeLength(ctx)
		return {
			-- The cushion and the backrest are named so guests find the seat (Util/Seats).
			part(v(4, 1.4, length), v(x, TOP + 0.7, 2), f, { name = "Seat0" }),
			part(v(1, 2.6, length), v(x + 1.9, TOP + 1.7, 2), f, { name = "Back0" }),
			part(v(4, 1.8, 1), v(x, TOP + 1.2, 2 - length / 2 - 0.4), f),
			part(v(4, 1.8, 1), v(x, TOP + 1.2, 2 + length / 2 + 0.4), f),
			part(v(2.4, 1.4, 4), v(x - 3.9, TOP + 0.7, 2), ctx.theme.wood),
		}
	end,
	counter = function(ctx)
		local t = ctx.theme
		local x = -ctx.hx + 2.5
		local length = counterLength(ctx)
		local specs = {
			part(v(3, 3.4, length), v(x, TOP + 1.7, 2), t.wood),
			part(v(3.4, 0.3, length + 0.4), v(x, TOP + 3.55, 2), t.trim),
			part(v(0.2, 0.4, length - 1), v(x + 1.6, TOP + 2.6, 2), ctx.accent, { material = NEON, collide = false }),
		}
		for z = 2 - length / 2 + 2, 2 + length / 2 - 2, 4 do
			table.insert(
				specs,
				part(v(1.4, 2.4, 1.4), v(x + 3.1, TOP + 1.2, z), ctx.theme.fabric, {
					shape = Enum.PartType.Cylinder,
					rotation = v(0, 0, 90),
				})
			)
			-- Soda cans on the counter: no alcohol (GDD content rules).
			table.insert(specs, part(v(0.4, 0.7, 0.4), v(x, TOP + 4.05, z), ctx.second, { collide = false }))
		end
		return specs
	end,
	propA = function(ctx)
		return PROPS[ctx.theme.propA](ctx, v(-(ctx.hx - 6), TOP, ctx.back - 5))
	end,
	propB = function(ctx)
		return PROPS[ctx.theme.propB or "banner"](ctx, v(ctx.hx - 6, TOP, ctx.back - 5))
	end,
	-- A better controller on the booth.
	gear = function(ctx)
		local z = ctx.back - 7
		return {
			part(v(6, 0.4, 2.2), v(0, TOP + 3.9, z - 0.4), DARK, { collide = false }),
			part(v(5.6, 0.1, 0.3), v(0, TOP + 4.15, z - 1.3), ctx.accent, {
				material = NEON,
				collide = false,
				lightRole = "led",
			}),
		}
	end,
	neon = function(ctx)
		return {
			part(v(12, 2.6, 0.2), v(0, ctx.wallTop - 6.2, ctx.back - 0.2), DARK, {
				text = { text = ctx.theme.slogan, colour = ctx.second },
				light = { colour = ctx.second, brightness = 1, range = 14 },
				lightRole = "neon",
				collide = false,
			}),
		}
	end,
	disco = function(ctx)
		local z = (ctx.danceFront + ctx.danceBack) / 2
		return {
			part(v(0.1, 2.6, 0.1), v(0, ctx.wallTop - 1.3, z), DARK, { collide = false }),
			part(v(2.6, 2.6, 2.6), v(0, ctx.wallTop - 3.6, z), rgb(220, 220, 230), {
				shape = Enum.PartType.Ball,
				material = Enum.Material.Foil,
				collide = false,
				light = { colour = WHITE, brightness = 1, range = 30 },
				lightRole = "disco",
			}),
		}
	end,
	-- The bigger till in the front-left corner (the register itself is the front desk's tip jar).
	register = function(ctx)
		local x, z = -ctx.hx + 5, -ctx.hz + 9.5
		return {
			part(v(4, 3, 2.4), v(x, TOP + 1.5, z), ctx.theme.wood),
			part(v(1.8, 1, 0.2), v(x, TOP + 3.6, z - 1.25), rgb(120, 255, 160), { material = NEON, collide = false }),
		}
	end,
	-- The star DJ booking board on the left wall (Services/StarDjs puts its prompt on the biggest part).
	board = function(ctx)
		local z = -ctx.hz + 15
		return {
			part(v(0.4, 5, 8), v(-ctx.hx + 0.3, TOP + 5, z), DARK),
			part(v(7.4, 4.4, 0.1), v(-ctx.hx + 0.55, TOP + 5, z), ctx.accent, {
				rotation = v(0, -90, 0), -- its front faces into the room (+X)
				text = { text = "BOOK A DJ", colour = WHITE },
				collide = false,
			}),
		}
	end,
	popper = function(ctx)
		local x, z = ctx.danceHalf + 1.5, ctx.danceFront - 0.5
		return {
			part(v(1.2, 2.4, 1.2), v(-x, TOP + 1.2, z), ctx.accent, { fx = "confetti" }),
			part(v(1.2, 2.4, 1.2), v(x, TOP + 1.2, z), ctx.accent, { fx = "confetti" }),
		}
	end,
	co2 = function(ctx)
		local z = ctx.back - 9.5
		return {
			part(v(1.4, 1.4, 1.4), v(-7, TOP + 0.7, z), METAL, { fx = "co2" }),
			part(v(1.4, 1.4, 1.4), v(7, TOP + 0.7, z), METAL, { fx = "co2" }),
		}
	end,
	-- Cold-spark machines on the booth's top corners (cold sparks, never sparklers on bottles: content rules).
	sparks = function(ctx)
		local y, z = TOP + 3.7 + 0.45, ctx.back - 7 - 0.9
		return {
			part(v(1.1, 0.9, 1.1), v(-5.3, y, z), DARK, { fx = "sparks", collide = false }),
			part(v(1.1, 0.9, 1.1), v(5.3, y, z), DARK, { fx = "sparks", collide = false }),
		}
	end,
	-- Indoor pyro under the ceiling at the back corners.
	fireworks = function(ctx)
		local y, z = ctx.wallTop - 1, ctx.back - 2
		return {
			part(v(1.6, 1, 1.6), v(-(ctx.hx - 3), y, z), DARK, { fx = "fireworks", collide = false }),
			part(v(1.6, 1, 1.6), v(ctx.hx - 3, y, z), DARK, { fx = "fireworks", collide = false }),
		}
	end,
}

-- Where guests dance: a grid over the dance floor, nearest the booth first.
local function guestSpots(ctx: Ctx): { Vector3 }
	local spots = {}
	local half = ctx.danceHalf - 1
	local stepX = math.max(2.5, half * 2 / 9)
	local stepZ = math.max(2.3, (ctx.danceBack - ctx.danceFront - 2) / 7)
	for x = -half, half + 0.01, stepX do
		for z = ctx.danceFront + 1, ctx.danceBack - 1 + 0.01, stepZ do
			table.insert(spots, v(x, TOP, z))
		end
	end
	local booth = v(0, TOP, ctx.back - 7)
	table.sort(spots, function(a, b)
		return (a - booth).Magnitude < (b - booth).Magnitude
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
	local hx, hz = theme.size.X / 2, theme.size.Z / 2
	local ctx: Ctx = {
		theme = theme,
		accent = accent,
		second = second,
		hx = hx,
		hz = hz,
		wallTop = TOP + theme.size.Y,
		back = hz,
		doorX = hx - 6,
		danceFront = -hz + 10,
		danceBack = hz - 10,
		danceHalf = hx - 11,
	}
	local itemSpecs: { [string]: { Types.PartSpec } } = {}
	local boothId = items[1].id
	local speakerId = nil
	local loungeId, counterId = nil, nil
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
		if slot == "lounge" then
			loungeId = item.id
		elseif slot == "counter" then
			counterId = item.id
		end
	end
	local arrival = v(ctx.doorX, 0, -hz + 4)
	local buttons = {}
	for _, slot in PlotLayout.buttonSlots do
		table.insert(buttons, v(slot.X, 0, -hz + 6.5))
	end
	-- The front desk (docs/superpowers/specs/2026-11-16-front-desk-design.md): along the front wall, about 10 studs
	-- left of the elevator door, its front facing into the room. The owner works it from the room side; guests
	-- queue behind it, between the desk and the wall, the first one facing the owner across the table, and the line
	-- runs on along the wall towards the middle.
	local deskX, deskZ = ctx.doorX - 11, -hz + 6
	return {
		shell = shell(ctx, name),
		items = itemSpecs,
		guests = {
			entrance = v(ctx.doorX, TOP, -hz + 3),
			spots = guestSpots(ctx),
			lookAt = v(0, TOP, ctx.back - 4),
		},
		decks = {
			itemId = boothId,
			stand = v(0, TOP, ctx.back - 4.4),
			camera = v(0, math.min(ctx.wallTop - 2, 11), ctx.back - 0.8),
			cameraLookAt = v(0, 2.6, ctx.danceFront),
		},
		speakerItem = speakerId,
		loungeItem = loungeId,
		-- The counter by the left wall (the counter builder): the prompt on its top in the middle, the bartender at
		-- its far end, out of the guests' way.
		bar = if counterId
			then {
				itemId = counterId,
				counter = v(-ctx.hx + 2.5, TOP + 3.7, 2),
				bartender = v(-ctx.hx + 2.5, TOP, 2 + counterLength(ctx) / 2 + 1.6),
			}
			else nil,
		layout = {
			buttonSlots = buttons,
			-- The tip jar on the desk's elevator half: the register's spot (Guide, staff), at floor level.
			register = v(deskX + 1.55, 0, deskZ - 0.15),
			spawn = arrival,
			-- The elevator door fills the doorway in the front wall; its front (-Z) faces into the room.
			exit = CFrame.new(ctx.doorX, TOP, -hz - WALL / 2) * CFrame.Angles(0, math.pi, 0),
			door = {
				stand = v(deskX, 0, deskZ), -- the desk's bottom centre
				desk = v(6, 3, 3), -- its size: along the wall, height of the top, depth
				-- Where both desk prompts sit: just off the room side of the table, towards the clipboard end, so the
				-- elevator's "Ride down" (E too) stays out of range (docs/traps.md, tests/Config.spec).
				prompt = v(deskX - 1.5, TOP + 3, deskZ + 2.5),
				queue = v(deskX, TOP, -hz + 2.5),
				step = v(-2.4, 0, 0),
			},
		},
	}
end

return FloorKit
