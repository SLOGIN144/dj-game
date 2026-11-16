--!strict
-- The camera director's shots and cut rules (docs/superpowers/specs/2026-11-14-dj-set-immersion-design.md, part A):
-- while the owner plays a DJ set, the camera cuts round the club on the music like a concert film.
--
-- A shot's points are offsets in studs from anchors every floor has (Shared/Camera/ShotSpace works them out from the
-- floor's blockout), so nothing is placed by hand in the place. Room space as in Config/Blockouts/FloorKit: the
-- origin is the middle of the floor, +Z is the back wall with the booth, the DJ faces -Z, the elevator is in the
-- front wall (-Z) near +X.
--   dj         the DJ's head, above where they stand behind the booth
--   hands      the decks' tops in front of the DJ, where the hands are
--   floor      the dance floor's centre at a guest's chest height
--   frontLeft  the front wall's corner at -X, on the floor (the camera offset points into the room)
--   frontRight the front wall's corner at +X
-- A shot moves slowly from `from` to `to` over its length, or circles its look point by `orbit` degrees. A shot whose
-- camera ends up behind a wall in a room is dropped there (Controllers/CameraDirector's wall check).
-- Numbers are first guesses for Filip to judge in Studio, except where a line names its source.

export type Kind = "shoulder" | "front" | "wide" | "hands" | "crowd" | "orbit" | "side" | "push"
export type Anchor = "dj" | "hands" | "floor" | "frontLeft" | "frontRight"
export type Point = { at: Anchor, offset: Vector3 }
export type Shot = {
	id: string,
	kind: Kind,
	from: Point, -- the camera at the shot's start
	to: Point?, -- the camera at its end; it stays at `from` when nil
	look: Point, -- what it looks at, kept in focus
	fov: number, -- degrees (Roblox's default camera has 70)
	orbit: number?, -- degrees the camera circles `look` over the shot, instead of moving from `from` to `to`
}

local v = Vector3.new

local function at(anchor: Anchor, x: number, y: number, z: number): Point
	return { at = anchor, offset = v(x, y, z) }
end

-- Every floor's shots: the room kit puts the booth, the dance floor and the corners in the same places relative to
-- the walls, so these fit every room (tests/ShotPlan.spec checks each stays inside each room).
local GENERIC: { Shot } = {
	-- Over the DJ's shoulders towards the crowd, the decks and the head in the foreground.
	{
		id = "shoulderRight",
		kind = "shoulder",
		from = at("dj", 1.8, 1.4, 3),
		to = at("dj", 1.2, 1, 2.4),
		look = at("floor", 0, 0, 2),
		fov = 60,
	},
	{
		id = "shoulderLeft",
		kind = "shoulder",
		from = at("dj", -1.8, 1.4, 3),
		to = at("dj", -1.2, 1, 2.4),
		look = at("floor", 0, 0, 2),
		fov = 60,
	},
	-- High behind the booth, sliding across: the DJ as a silhouette against the whole floor (today's fixed shot
	-- is close to this).
	{
		id = "wideBehind",
		kind = "wide",
		from = at("dj", -4, 6, 3.2),
		to = at("dj", 4, 6, 3.2),
		look = at("floor", 0, -1, 0),
		fov = 70,
	},
	-- The DJ from the front, low, from the dance floor: the camera at a guest's chest height looks up past the decks.
	{
		id = "frontLow",
		kind = "front",
		from = at("dj", 2.5, -2.2, -13),
		to = at("dj", 1.2, -2, -11),
		look = at("dj", 0, 0, 0),
		fov = 55,
	},
	-- Wide from the high front corners, over the whole room to the booth.
	{
		id = "wideCornerLeft",
		kind = "wide",
		from = at("frontLeft", 7, 13, 6),
		to = at("frontLeft", 10, 12.4, 7.5),
		look = at("floor", 0, -1, 7),
		fov = 70,
	},
	{
		id = "wideCornerRight",
		kind = "wide",
		from = at("frontRight", -8, 13, 6),
		to = at("frontRight", -11, 12.4, 7.5),
		look = at("floor", 0, -1, 7),
		fov = 70,
	},
	-- Close on the hands and the controller, from just in front of the booth.
	{
		id = "hands",
		kind = "hands",
		from = at("hands", 2.6, 1.2, -3.4),
		to = at("hands", 1.2, 0.9, -3),
		look = at("hands", 0, 0, 0),
		fov = 45,
	},
	-- Low among the guests, looking at the DJ past them.
	{
		id = "crowdLeft",
		kind = "crowd",
		from = at("floor", -7, -1.4, -6),
		to = at("floor", -3, -1.4, -3.5),
		look = at("dj", 0, 0, 0),
		fov = 65,
	},
	{
		id = "crowdRight",
		kind = "crowd",
		from = at("floor", 7, -1.4, -6),
		to = at("floor", 3, -1.4, -3.5),
		look = at("dj", 0, 0, 0),
		fov = 65,
	},
	-- A slow orbit round the booth, from the front left to the front right.
	{
		id = "orbitBooth",
		kind = "orbit",
		from = at("dj", -7, 1.5, -7),
		look = at("dj", 0, 0, 0),
		fov = 55,
		orbit = -90,
	},
	-- The last bar before the drop: one slow push in on the DJ's face.
	{
		id = "pushDj",
		kind = "push",
		from = at("dj", 0.6, -0.6, -9),
		to = at("dj", 0.3, -0.3, -5.6),
		look = at("dj", 0, 0.2, 0),
		fov = 50,
	},
}

local function with(list: { Shot }, extra: { Shot }): { Shot }
	local result = table.clone(list)
	table.move(extra, 1, #extra, #result + 1, result)
	return result
end

local Shots = {}

-- Floors with shots of their own. Frat Club: numbers checked against its art (tools/models/frat.py: the fireplace
-- on the left wall at z 17, the pool table at (21, 16.6), the arcade at (27.6, 21.6), the truss at y 16.9 and the
-- string lights under the 18.2 ceiling keep the cameras below about y 14).
Shots.floors = {
	frat = with(GENERIC, {
		-- From the fireplace side: the DJ side-on with the warm brick behind. Far enough forward that the view
		-- passes in front of the left speaker stack (x -9.5, z 16.5..19.5, 6.6 high).
		{
			id = "sideFireplace",
			kind = "side",
			from = at("dj", -19, -0.6, -8.5),
			to = at("dj", -16, -0.4, -7.5),
			look = at("dj", 0, -0.4, 0),
			fov = 50,
		},
	}),
} :: { [string]: { Shot } }

-- Every other floor.
Shots.fallback = GENERIC

-- The cut rules (Shared/Camera/ShotPlan). Bars are 4 beats; every cut falls on a bar line.
Shots.Cuts = {
	normalBars = 8, -- outside the build-up, a cut every this many bars (the spec)
	-- In the build-up, shot lengths counted back from the push: 1, 1, 2, 2, 4, 4, then normalBars (the spec's
	-- "8, 4, 2, then 1 bar", read from the drop backwards so an 8-bar blend still gets them all but the 8).
	buildBars = { 1, 1, 2, 2, 4, 4 },
	pushBars = 1, -- the last bar before the drop is one push-in, no cut (the spec)
	minBars = 2, -- no shot shorter than this outside the build-up's last bars
	dropKinds = { "wide", "front" } :: { Kind }, -- the drop cuts to the wide crowd shot or the DJ from the front
}

-- The drop: today's shake (Controllers/Decks) plus a short widening of the view that settles back.
Shots.Drop = {
	fovKick = 12, -- degrees wider on the drop's frame
	kickSeconds = 0.45, -- back to the shot's own field of view after this
}

-- Depth of field under the DJ's camera (off with low graphics). DepthOfFieldEffect: the intensities are 0..1,
-- distances in studs.
Shots.Focus = {
	farIntensity = 0.35,
	nearIntensity = 0.5,
	inFocusRadius = 7, -- studs round the shot's look point kept sharp
}

Shots.wallMargin = 0.5 -- a wall hit closer than this to the camera still counts as the camera being clear

return Shots
