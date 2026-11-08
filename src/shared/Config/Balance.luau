--!strict
-- Every tuning number in the game. Starting values from the GDD; change them here, never in the
-- code that uses them.

local Balance = {}

-- How close a press has to be to its target beat, in seconds either side. Wider than a rhythm
-- game's, since the drop press is a bonus, not a test.
Balance.Timing = {
	perfectWindow = 0.06,
	goodWindow = 0.14,
	-- Added to every press to make up for the delay before the player hears a beat.
	-- Calibrated in Settings later; 0 until then.
	latencyOffset = 0,
}

-- How the game mixes one track into the next.
Balance.Transition = {
	blendBars = 8, -- length of the blend; the incoming track's drop lands at its end
	playDropBars = 32, -- how long a track plays from its drop before it mixes out (about one drop every 1-2 minutes)
	phraseBeats = 16, -- transitions start on a multiple of this many beats
	leadBeats = 32, -- the next transition is planned at least this far ahead
	countdownBeats = 4, -- the 4-3-2-1 before a timed press
	bassSwapAt = 0.5, -- progress through the blend where the bass swaps decks
	tempoReturnBars = 16, -- after a blend, the new track eases back to its own tempo over this
	syncToleranceSeconds = 0.012, -- the incoming deck is nudged back when it drifts further than this
	tempoRange = 0.08, -- tracks within ±8% of each other's tempo get a synced blend
	fadeBars = 2, -- tracks further apart: the outgoing one fades out over this, then the next one starts
}

-- How the server plans and publishes each plot's mix.
Balance.Mix = {
	startDelay = 3, -- seconds from planning a plot's first track to it starting, so clients can load it
	planAheadSeconds = 60, -- the next transition is always planned at least this far ahead
	recentTracks = 2, -- a track doesn't come back while it's among the last this many played, if there's a choice
}

-- How a plot's mix sounds on each client, and how tightly the decks follow the plan.
Balance.Music = {
	streetVolume = 0.35, -- a plot's mix heard from the street, before it fades with distance
	hearDistance = 60, -- studs from a plot's edge where its mix has faded out completely
	muffleHz = 700, -- the low-pass on a mix heard from outside its plot
	switchMargin = 4, -- studs another plot must be closer by before the music switches to it
	seekThreshold = 0.25, -- seconds: a deck this far off the plan jumps back into place
	correctionSeconds = 2, -- a smaller drift is pulled back by nudging the speed over this long
	maxNudge = 0.01, -- the most a nudge changes a deck's speed
	scheduleLead = 0.5, -- seconds before a planned start that a deck is scheduled on the mixer clock
	loadTimeout = 10, -- seconds a track gets to load before the deck tries again later
	retrySeconds = 5,
	blownVolume = 0.5, -- music volume while the plot's speaker is blown
}

Balance.Start = {
	cash = 50, -- enough for the first paid button right away
	locationId = "frat",
	tracks = { "until_sunrise", "london_loves" }, -- the tracks a new player owns
}

-- Pacing per floor (proposed 2026-11-07: about 7.5 hours of active play to the top of floor 10). Buying a location's items in order takes its income from startIncome to
-- startIncome × incomeGrowth, and saving for all of them takes about `minutes` of active play.
-- Only the first location sets startIncome; later ones start from the previous one's end.
Balance.Pricing = {
	activeFactor = 1.3, -- active play (drops, events) earns this much more than idling
	timeGrowth = 1.15, -- each button takes this much longer to save for than the one before
	carryOver = 1.0, -- a location's free first item earns this share of the previous location's end income
	locations = {
		frat = { minutes = 5, startIncome = 1, incomeGrowth = 10 },
		garage = { minutes = 10, incomeGrowth = 3 },
		laundromat = { minutes = 15, incomeGrowth = 3 },
		house = { minutes = 25, incomeGrowth = 3 },
		gym = { minutes = 35, incomeGrowth = 3 },
		warehouse = { minutes = 50, incomeGrowth = 3 },
		roller = { minutes = 60, incomeGrowth = 3 },
		arcade = { minutes = 70, incomeGrowth = 3 },
		neon = { minutes = 80, incomeGrowth = 3 },
		karaoke = { minutes = 90, incomeGrowth = 3 },
	} :: { [string]: { minutes: number, incomeGrowth: number, startIncome: number? } },
}

-- The drop bonus at the decks. A new boost replaces a weaker one; boosts never stack.
Balance.Boost = {
	perfect = { multiplier = 2, seconds = 30 },
	good = { multiplier = 1.5, seconds = 20 },
	lagAllowance = 0.4, -- seconds the server allows between a press and its message arriving
	clockSlack = 0.15, -- a client's copy of the server clock may run this far ahead
	pressWindow = 0.5, -- seconds either side of a drop within which a press is for that drop
	decksRange = 8, -- studs from the DJ spot within which the owner counts as at the decks
}

Balance.Tracks = {
	bonusPerTrack = 0.05, -- each track bought in the shop adds this share to the plot's income, for good
}

-- Club events, one at a time (which ones can happen where is in Config/Locations). Tips are in
-- seconds of the plot's income from what it has built.
Balance.Events = {
	minSeconds = 180, -- seconds of the owner being at their club between two events
	maxSeconds = 300,
	speaker = {
		incomeCut = 0.25, -- income lost while the speaker is blown
		holdSeconds = 2, -- holding E this long fixes it
		tipSeconds = 30, -- the tip for fixing it
	},
	vip = {
		waitSeconds = 60, -- how long the VIP waits at the entrance to be greeted
		tipSeconds = 120, -- the VIP's big tip
	},
	photographer = {
		waitSeconds = 30, -- how long the photographer waits for a caught drop
		tipSeconds = 180, -- the bonus for the shot
	},
}

-- Star DJ guest sets (Config/StarDjs has each DJ's price and multiplier).
Balance.StarDjs = {
	setSeconds = 180, -- a guest set lasts this long
	restSeconds = 900, -- then the DJ rests this long before they can be booked again
	crowdBonus = 0.25, -- a set draws this share more guests
}

-- Saving (Services/PlayerData).
Balance.Save = {
	autosaveSeconds = 60,
	staleSeconds = 300, -- another server's claim older than this is taken over (that server died)
	lockRetries = 6, -- tries to claim a club another server still holds (it may be saving right now)
	lockRetrySeconds = 3,
}

Balance.Register = {
	capMinutes = 10, -- the register stops filling at this many minutes of income
	biggerCap = 2, -- the Bigger Register feature multiplies the cap by this
}

-- Guests drawn on this client across every plot in view (GDD: about 40 on PC, 15 on mobile).
Balance.Guests = {
	renderBudget = 40,
	renderBudgetMobile = 15,
	-- Guests inside dance a while, then sit a while if the floor has seats (Controllers/Guests). Each guest's turn starts
	-- at its own point of the cycle, so they don't all sit down at once.
	danceSeconds = 45,
	sitSeconds = 25,
	seatWidth = 4.2, -- studs between two seated guests: the widest look with its arms out is 4 (WidthScale 1)
	sodaSeconds = 40, -- how long a guest holds the soda they were served
}

Balance.Buttons = {
	visible = 3, -- how many of the next items the shop lists to order
}

-- DJ crates (Config/Crates, Economy/Crates).
Balance.Crates = {
	duplicateShare = 0.4, -- a DJ you already have pays back this share of the crate's price
}

-- Guest wishes (Config/Wishes, Services/Wishes): one at a time, while the owner is in their club.
Balance.Wishes = {
	minSeconds = 70, -- seconds in the club between a granted or lapsed wish and the next
	maxSeconds = 130,
	waitSeconds = 75, -- how long a wish stays up
	tipSeconds = 45, -- the tip, in seconds of the plot's base income
	minTip = 5,
	minGuests = 2, -- wishes only start once this many friends are there
	collectSeconds = 12, -- a "collect" wish asks for the register once it holds this many seconds of income
}

-- Guests at the door (Economy/Door, Services/Door; docs/superpowers/specs/2026-11-07-guests-and-staff-design.md).
-- Starting values, to tune in playtests.
Balance.Door = {
	arriveSeconds = 6, -- a new guest joins the queue this often, while the floor has room
	maxQueue = 6, -- the most guests waiting at once
	patienceSeconds = 40, -- a guest waits this long, then leaves
	restlessSeconds = 20, -- seconds before giving up when a waiting guest starts to look restless ("...")
	angrySeconds = 10, -- seconds before giving up when they look angry ("!")
	staySeconds = 240, -- a guest let in dances this long, then goes home
	feeSeconds = 8, -- the entry fee, in seconds of the floor's income
	minCapacity = 3, -- a floor always has room for at least this many guests
	-- How much room each piece of equipment makes for guests, by its room kit slot (Config/Items).
	-- A floor's room runs from its location's guests.min (just the booth) to guests.max (everything),
	-- shared out by these weights: places to dance and sit count most, a register none. Not listed: 0.
	room = {
		dancefloor = 4,
		lounge = 3,
		booth = 2,
		speakers = 2,
		counter = 2,
		lights = 1,
		disco = 1,
		neon = 1,
		propA = 1,
		propB = 1,
	} :: { [string]: number },
	checkInRange = 12, -- studs from the door stand within which the owner can let a guest in
}

Balance.World = {
	plotCount = 6, -- one tower per player; a server holds at most 6 (GDD)
}

return Balance
