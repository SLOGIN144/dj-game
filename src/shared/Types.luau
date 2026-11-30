--!strict
-- Types shared by the client, the server and the dev tools.

export type SectionKind = "intro" | "build" | "drop" | "breakdown" | "outro"

export type Section = {
	kind: SectionKind,
	startBeat: number, -- beats from the first downbeat, always on a bar (a multiple of 4)
}

export type Track = {
	id: string, -- internal key, snake_case
	assetId: number, -- rbxassetid, provided by Filip
	title: string,
	artist: string,
	genre: string,
	bpm: number,
	firstBeat: number, -- seconds to the first downbeat
	sections: { Section },
	cuePoint: number, -- beat where an incoming mix starts
	energy: number, -- 1..5
	tier: number,
	price: number,
}

-- How a track came into a plot's mix: the first track, a beat-synced blend, or a short fade.
export type MixIn = "start" | "sync" | "fade"

-- One track's turn in a plot's mix. The server plans these (Music/MixPlanner) and replicates them;
-- times are server times (workspace:GetServerTimeNow()), beats count from the track's first downbeat.
export type MixSegment = {
	n: number, -- running number on the plot; the two decks take turns by it
	trackId: string,
	startTime: number, -- when the track starts playing, at fromBeat
	fromBeat: number,
	dropBeat: number, -- the drop it comes in on, at the end of its blend
	speed: number, -- playback speed while it blends in (the outgoing tempo); eases back to 1 after the drop
	mixIn: MixIn,
	outBeat: number, -- where the transition to the next track starts
	endBeat: number?, -- where it stops; set once the next segment is planned
}

export type ItemKind = "income" | "gear" | "feature"

-- What a feature item switches on.
--   booking: the star DJ board; confetti, co2, fireworks, sparks: a payoff on every drop;
--   register: the register holds more.
export type Feature = "booking" | "confetti" | "co2" | "fireworks" | "sparks" | "register"

export type Item = {
	id: string, -- unique across all locations, prefixed with its location ("dorm_lamp")
	name: string, -- shown on the button
	slot: string?, -- the room kit piece it builds (Config/Items); it also sets the room it makes for guests
	kind: ItemKind, -- income and feature items add cash per second; gear multiplies the plot's income
	feature: Feature?, -- what a feature item switches on
	replaces: string?, -- an item of the same location this one takes the place of (its parts are hidden)
}

-- Club events (GDD: club life). speaker: a speaker blows and has to be fixed; photographer: a photographer by the
-- decks wants a caught drop. (The VIP event was removed on 2026-11-17: guests who stay replace it.)
export type EventKind = "speaker" | "photographer"

export type Location = {
	id: string,
	name: string,
	colour: Color3, -- neon accent for this location's UI and lights
	lights: { Color3 }, -- the light show's palette; the first is the location's own colour
	guests: { min: number, max: number }, -- room for guests, with just the free booth and once everything is built
	events: { EventKind }, -- the club events that can happen here
	sky: string?, -- a look from Config/Skies while the camera is in the location's room
}

-- How rare a star DJ or a guest is. For a star DJ it sets which crates they come out of and how often (Config/Crates;
-- the crates never list "secret"); for a guest it sets what they earn (Config/GuestRarity).
export type Rarity = "common" | "rare" | "epic" | "legendary" | "secret"

-- One guest of a club. `floor` is the guest's home floor: its index in Config/Locations (1 = Frat Club), kept for
-- life, so a guest earns the same on every floor. `role` indexes the rarity's `roles` (0 for a common). `look`
-- indexes Config/Guests.outfits (1..20): a common's whole look, and the body under a special guest's costume.
-- `id` is the plot's running number for the guest; it is not saved (ids are given again on load).
export type Guest = { id: number, floor: number, rarity: Rarity, role: number, look: number }

-- A fictional star DJ the player can book for a guest set (GDD: star DJs). Never a real DJ.
export type StarDj = {
	id: string,
	rarity: Rarity,
	starter: boolean?, -- owned from the start, once the location has a booking board
	name: string,
	style: string, -- a few words about their sound, for the booking board
	location: string, -- the location that unlocks them; they stay bookable after it
	price: number, -- cash per booking
	multiplier: number, -- the plot's income multiplier during their set
	colour: Color3, -- their signature colour: the board, their portrait, the lights in their set
	look: { skin: Color3, hair: Color3, top: Color3, accent: Color3, hat: StarDjHat? }, -- their figure at the decks
}

-- A star DJ's signature hat (model sheet "Characters").
export type StarDjHat = "bucket" | "sun" | "visor"

-- What the client's light show does with a part on the beat (see Controllers/LightShow).
--   led: the main colour wash; speaker: pumps on every kick; spot: alternating fixtures that
--   strobe on drops; disco: spins and sparkles; screen: flickers; neon: a sign that flashes on drops;
--   wall: a big LED wall that shows level bars on the beat (Controllers/LedWall); string: warm string lights that
--   flash on the kick in a drop; fill: the room's own soft light. Shared/Lights/LightCue says what each does when.
export type LightRole = "led" | "speaker" | "spot" | "disco" | "screen" | "neon" | "wall" | "string" | "fill"

-- One blockout part, placed relative to a plot's origin (centre of the plot base's top face,
-- local -Z towards the plaza).
export type PartSpec = {
	name: string?, -- the part's name; "Seat<key>" and "Back<key>" mark a seat and its backrest (Util/Seats)
	size: Vector3,
	offset: Vector3, -- centre of the part
	colour: Color3,
	material: Enum.Material?, -- SmoothPlastic when nil
	shape: Enum.PartType?, -- Block when nil
	rotation: Vector3?, -- degrees around X, Y, Z
	transparency: number?,
	collide: boolean?, -- true when nil
	-- A PointLight in the part, or a SpotLight shining out of its front (-Z) face with `spot`.
	light: { colour: Color3?, brightness: number, range: number, spot: number? }?,
	text: { text: string, colour: Color3 }?, -- glowing text on the part's front (-Z) face
	lightRole: LightRole?, -- the client's light show drives this part on the beat
	beam: { length: number, width: number }?, -- a light beam out of the front face (moving heads, lasers)
	smoke: { colour: Color3, opacity: number, size: number, rise: number }?, -- haze or smoke from the part
	fx: DropFx?, -- the client fires this effect from the part on every drop
	-- Fill the part's box with smooth terrain of this material instead (the sea: real water). An
	-- invisible marker part keeps the box, so the terrain goes when its room is cleared.
	terrain: Enum.Material?,
}

-- Payoffs a part fires on every drop, once its feature item is bought.
export type DropFx = "confetti" | "co2" | "fireworks" | "sparks"

-- A location's look: the room that's always there, what each bought item adds, and where the
-- guests, the decks and the event props are. Positions are relative to the floor's origin (PlotSpace).
export type Blockout = {
	shell: { PartSpec },
	items: { [string]: { PartSpec } },
	guests: {
		entrance: Vector3, -- where friends walk in from
		spots: { Vector3 }, -- where they dance, in the order they arrive
		lookAt: Vector3, -- what they face (the DJ)
	},
	decks: {
		itemId: string, -- the item that is the DJ booth
		stand: Vector3, -- where the DJ stands, on the floor
		camera: Vector3, -- the shot while playing
		cameraLookAt: Vector3,
		-- Where the photographer event stands, on the floor facing the DJ; a few studs in front
		-- of the stand when nil.
		photographer: Vector3?,
	},
	speakerItem: string?, -- the item the blown speaker event happens to
	loungeItem: string?, -- the item whose seats guests sit on (its Seat/Back parts, Util/Seats)
	-- The counter where the owner serves soda (a guest's wish): the item, the point on its top for the prompt, and
	-- where a bartender stands, on the floor.
	bar: { itemId: string, counter: Vector3, bartender: Vector3 }?,
	-- Where the buttons and the register go, when not where Config/PlotLayout says. `spawn` is where one
	-- arrives from the elevator and `exit` where the elevator door stands, facing out of the room.
	-- `door`: the front desk where the owner lets guests in and collects (its bottom centre `stand`, its size `desk`,
	-- the point its prompts sit on), and the queue behind it, from its head along `step`.
	layout: {
		buttonSlots: { Vector3 },
		register: Vector3,
		spawn: Vector3,
		exit: CFrame,
		door: { stand: Vector3, desk: Vector3, prompt: Vector3, queue: Vector3, step: Vector3 },
	}?,
}

-- What a goal counts: collecting from the register, buying a given item, catching a drop
-- (Perfect or Good) or a Perfect one at the decks, fixing the blown speaker, owning a number of
-- tracks, letting a guest of a rarity (or a better one) in, or booking a star DJ (a given one, or any).
export type GoalKind = "collect" | "buy" | "drop" | "perfect" | "fix" | "tracks" | "guest" | "book" | "checkin"

export type Goal = {
	id: string, -- unique across locations, prefixed with its location
	text: string, -- shown in the tracker
	kind: GoalKind,
	target: string?, -- the item id for "buy", the DJ id for "book" (any DJ when nil), the lowest rarity id for "guest"
	count: number?, -- how many: tracks owned, or times for "perfect", "guest", "drop", "collect", "fix"
	reward: number, -- cash
	line: string, -- what the host says when it's done
}

-- A location's host character: their goals and the lines they say.
export type Host = {
	name: string,
	role: string,
	colour: Color3, -- their portrait colour
	goals: { Goal },
	lines: {
		intro: string, -- a new player's first line
		done: string, -- after the location's last button
		speakerBlown: string,
		speakerFixed: string,
		photographer: string?, -- when a photographer turns up
	},
}

-- What one item costs and does to its plot's income.
export type ItemEffect = {
	cost: number,
	flat: number, -- cash per second it adds (0 for gear)
	multiplier: number, -- what it multiplies the plot's income by (1 unless gear)
}

return {}
