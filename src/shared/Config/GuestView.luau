--!strict
-- What a guest looks like on screen besides its look and size (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md,
-- "Seeing who is special"): the shown role names, the spinning notes, the hover tag, the sounds and the make-room
-- panel. Size, colour and patience per rarity are in Config/GuestRarity; what a guest earns is Economy/GuestIncome.
-- Numbers marked GUESS wait for Task 14's measure and Task 15's frame-time check (plan 2026-11-17-guests-who-stay-3).

local Types = require(script.Parent.Parent.Types)

local GuestView = {}

-- One ring of spinning notes: how many, how far from the guest (studs at scale 1), how fast (radians per second;
-- negative goes the other way) and how high above the guest's waist (studs at scale 1).
export type Ring = { count: number, radius: number, speed: number, height: number }

-- The size of a standing guest at scale 1, in studs. `armSpan` is the widest look with its arms out, 4 at WidthScale 1
-- (the comment on Balance.Guests.seatWidth), which is what a seat's width is made for: a guest sits only if
-- armSpan * scale fits Balance.Guests.seatWidth. `bodyWidth`, `bodyDepth` and `standHeight` size the box that
-- Controllers/GuestFit checks against the room's paths. Measured 2026-12-08 on the 20 rigs in GuestRigs (their R15 body
-- parts, arms hanging): 3.85 to 4.02 wide, 1.16 to 1.20 deep, 5.17 to 5.20 to the top of the head. Hair adds about
-- 0.3 to the height (the Pizza Fan, the one rig whose hair sits on the head in the template, measures 5.51 with it).
GuestView.armSpan = 4
GuestView.bodyWidth = 4.0
GuestView.bodyDepth = 1.2
GuestView.standHeight = 5.5

-- R15 sockets that sit in the same place, so a costume piece on one takes the look's own accessory off all of them: a
-- hat sits where hair does, and a face accessory may be on the front or the centre of the face.
GuestView.socketGroups = {
	{ "HairAttachment", "HatAttachment" },
	{ "FaceFrontAttachment", "FaceCenterAttachment" },
} :: { { string } }

-- The spinning notes (spec: "a small ring of 3 music notes", epic a ring and notes going the other way, legendary two
-- rings, secret the most). Plain notes are only for a rare-or-better role with no art installed yet; a role with art
-- brings its own orbit meshes, or none (the promoter), and then nothing spins (Util/GuestView.orbitKind).
GuestView.orbits = {
	rare = { { count = 3, radius = 2.4, speed = 1.4, height = 0.8 } },
	epic = {
		{ count = 4, radius = 2.8, speed = 1.6, height = 1.1 },
		{ count = 3, radius = 3.2, speed = -1.2, height = 0.2 },
	},
	legendary = {
		{ count = 5, radius = 3.0, speed = 1.8, height = 1.2 },
		{ count = 5, radius = 3.6, speed = -1.4, height = 0.3 },
	},
	secret = {
		{ count = 6, radius = 4.0, speed = 1.6, height = 1.4 },
		{ count = 6, radius = 4.8, speed = -1.2, height = 0.6 },
		{ count = 4, radius = 3.0, speed = 2.2, height = 2.0 },
	},
} :: { [Types.Rarity]: { Ring } }

-- On a phone or with low graphics: fewer notes in each ring and slower.
GuestView.orbitLow = { count = 0.5, speed = 0.6 }

-- The most notes alive at once on this client (the pool's size), and where they are drawn. GUESS: tuned in Task 15.
GuestView.orbitBudget = { notes = 90, notesSmall = 24 }
-- A guest's notes show within `near` studs of the camera and go on until `far` (two thresholds, so they do not
-- flicker at the edge).
GuestView.orbitNear = 55
GuestView.orbitFar = 65
GuestView.orbitNearSmall = 35
GuestView.orbitFarSmall = 42
GuestView.noteSize = 1.2 -- studs

-- The coloured name tag over a rare-or-better guest whose role has no art yet (studs).
GuestView.nameTagDistance = 40

-- The hover and tap tag: the smallest screen distance (px) from the pointer to a guest that counts, how often a
-- moving mouse is looked at (seconds) and how long a tapped tag stays.
GuestView.hoverRadius = 36
GuestView.hoverEvery = 0.08
GuestView.tagSeconds = 3

-- The panels: seconds after opening before Enter counts (so a double press cannot swap by accident), and seconds a
-- rare guest's "SURE?" stays armed in the guest list.
GuestView.armSeconds = 0.35
GuestView.confirmSeconds = 3

-- Config/Sounds keys played when a guest of this rarity joins the line (keys that exist after plan 2 removed `vip`: a
-- spec checks it). The ids behind them are 0 until Filip picks them by ear (CLAUDE.md: never invent an id), so the
-- lines are silent for now.
GuestView.noticeSounds = {
	rare = "notice",
	epic = "notice",
	legendary = "starDj",
	secret = "starDj",
} :: { [Types.Rarity]: string }

-- The colour of a guest's tile in a list (a key of UiKit.PAINT).
GuestView.tilePaints = {
	common = "glass",
	rare = "confirm",
	epic = "special",
	legendary = "gold",
	secret = "main",
} :: { [Types.Rarity]: string }

return GuestView
