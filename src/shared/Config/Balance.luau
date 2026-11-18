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
	cash = 150, -- enough for the first paid button right away, which costs 120 (Economy.spec checks it)
	locationId = "frat",
	tracks = { "until_sunrise", "london_loves" }, -- the tracks a new player owns
}

-- Pacing per floor (proposed 2026-11-07: about 7.5 hours of active play to the top of floor 10). Buying a location's items in order takes its income from startIncome to
-- startIncome × incomeGrowth, and saving for all of them takes about `minutes` of active play.
-- Only the first location sets startIncome; later ones start from the previous one's end.
-- Tuned with tests/PacingSim (2026-11-18; a typical player: 2 stars a set; 8 players, the same table with 48): minutes per
-- floor against the targets below: frat +10%, garage +12%, laundromat +6%, house 0%, gym -6%, warehouse -7%, roller
-- -9%, arcade -10%, neon -9%, karaoke -10% (whole climb 409 minutes against 440). Unluckiest 10% (200 players): first
-- epic after 14 minutes, first legendary after 59. Longest gap with nothing to do: 79 s (target 120; at the first
-- numbers it was 128 s, so Wishes.minSeconds/maxSeconds went from 70-130 to 40-80, Filip's call on 2026-11-18). Changed
-- from the first numbers: activeFactor 2.2 -> 4.1, guestShare 0.3 -> 0.25, timeGrowth 1.08 (kept), Start.cash 100 -> 150.
Balance.Pricing = {
	activeFactor = 4.1, -- active play (DJ sets, the door, events) earns this much more than idling; tuned with PacingSim
	timeGrowth = 1.08, -- each button takes this much longer to save for than the one before (was 1.15)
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

-- Shared by the decks and the DJ set: how far a client's clock and messages may be off, and where the decks are.
Balance.Boost = {
	lagAllowance = 0.4, -- seconds the server allows between a press and its message arriving
	clockSlack = 0.15, -- a client's copy of the server clock may run this far ahead
	decksRange = 8, -- studs from the DJ spot within which the owner counts as at the decks
}

-- The DJ set (docs/superpowers/specs/2026-11-10-dj-set-design.md). First numbers, to tune after Filip's playtest.
Balance.Set = {
	perfectWindow = 0.09, -- seconds either side of a note; wider than Balance.Timing, there's no latency calibration yet
	goodWindow = 0.2,
	-- The combo that steps the multiplier up to x2, x3, ... x10. The equipped deck sets the highest step.
	steps = { 8, 16, 26, 38, 52, 68, 86, 106, 124 },
	baseMaxMultiplier = 4, -- the highest multiplier without a better deck
	goodValue = 0.7, -- a Good note scores this share of a Perfect one
	dropWeight = 5, -- the drop note counts as this many notes
	leadInBeats = 4, -- beats after the press before the first note
	warmBeats = 32, -- the mix starts on the first phrase at least this many beats after the press
	warmEvery = 2, -- warm-up notes fall on every this-many-th beat
	peakBeats = 96, -- beats of notes after the drop
	offbeatOneIn = 4, -- in the peak, one beat in this many gets an extra note on its half beat
	minLeadBeats = 8, -- a set can't start when the current track mixes out sooner than this
	minNotes = 140, -- every chart has at least this many notes (so the x10 step fits)
	reportSeconds = 0.5, -- the client reports its judged notes at least this often
	settleSeconds = 1.5, -- the server ends a set this long after its last note
	starShares = { 0.15, 0.4, 0.75 }, -- the share of the best possible score for 1, 2 and 3 stars
	hype = { -- the income multiplier after a set, by stars
		{ multiplier = 1.5, seconds = 150 },
		{ multiplier = 2, seconds = 150 },
		{ multiplier = 3, seconds = 150 },
	},
	tipSeconds = { 10, 25, 45 }, -- the tip burst after a set, in seconds of the floor's built income, by stars
	-- The build-up (docs/superpowers/specs/2026-11-13-build-up-hold-design.md): one pad held to the drop while the
	-- other hand plays a roll that gets denser. First numbers, to tune after Filip's playtest.
	holdLeadBeats = 2, -- beats into the build-up before the pad is due down, so the long note can be seen coming
	holdTickBeats = 4, -- a held pad scores one tick on every this-many-th beat of the build-up (each bar line)
	rollSlowShare = 0.4, -- the first share of the build-up has a roll note only every rollSlowEvery beats
	rollSlowEvery = 2,
	rollFastBeats = 4, -- the last beats before the drop have a roll note on every half beat
	-- While the pad is held a gentle high-pass rises with the build-up and opens on the drop (the owner hears it;
	-- Filip disliked the slider's 1800 Hz sweep, 2026-11-13). To judge by ear: 20 turns it off.
	sweepHz = 500, -- the cutoff just before the drop (from 20 Hz, on a log scale)
	sweepEase = 2, -- how fast the filter follows the hold (per second, of its 0..1 range)
	riserVolume = 0.6, -- the riser while the pad is held (it starts so that it ends on the drop)
	riserDuck = 0.2, -- the share of that volume left while the pad is up
	impactVolume = 0.9, -- the impact on a hit drop
	-- The club's reaction to each multiplier step up (Controllers/SetCheers), the same for the owner and visitors.
	-- `step` is the new multiplier (2, 3, 4); each step adds a layer and grows the ones before it (a tier ladder:
	-- vault note "Reward Moments and Celebrations").
	cheer = {
		maxStep = 4, -- steps above this react like this one (x4 is the biggest show today)
		volume = 0.6, -- the step's sound plays at volume + volumePerStep x step (x2 0.8, x4 1), then fades with distance
		volumePerStep = 0.1, -- like the plot's music (Balance.Music.streetVolume, hearDistance)
		lightSeconds = 0.6, -- the light burst lasts lightSeconds + lightPerStep x step: x2 1.0 s, x4 1.4 s
		lightPerStep = 0.2,
		lightStrength = 0.25, -- burst strength per step, 0..1 (x4 = 1); it fades to 0 over the burst
		lightBlast = 0.9, -- how far the lights go to white at full strength (a Perfect drop press is 1.2)
		lightIntensity = 0.3, -- the show's extra intensity at full strength (a running hype adds 0.15)
		lowShare = 0.5, -- the burst's strength with low graphics or on a phone
		jumpHeight = 0.6, -- studs: the dancing guests jump jumpHeight + jumpPerStep x step (x2 1.2, x4 1.8)
		jumpPerStep = 0.3,
		jumpSeconds = 0.35,
		wildFrom = 3, -- from this multiplier on the floor dances harder: faster clips and a bounce on every beat
		wildDanceSpeed = 1.3, -- the dance clips' speed then
		wildBounce = 0.35, -- studs, the bounce on every beat then
		-- The build-up's tension (Controllers/SetTension, 0..1 towards the drop), for the owner and visitors alike.
		tensionDim = 0.6, -- the room's lights lose this share by the drop; the spots pulse on eighth notes instead
		tensionDanceSpeed = 0.4, -- the dance clips run this much faster by the drop
		tensionBounce = 0.25, -- studs, the bounce on every beat by the drop
		confettiFrom = 4, -- confetti over the dance floor from this step on (and on every hit drop, Controllers/Effects)
		-- The owner's camera shake at the decks (Camera.shake, 0..1; a drop is 0.35): shake + shakePerStep x step, so x4 is
		-- 0.25, about 0.4 degrees or 0.5% of the screen's height, small enough to keep reading the notes (vault note
		-- "Hit-Stop and Screen Shake Tuning by Numbers": a heavy hit's kick is 0.5%).
		shake = 0.05,
		shakePerStep = 0.05,
		viewDistance = 180, -- studs from the camera within which a plot's steps fire confetti (LightShow's view distance)
	},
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
	-- Guests who stay (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md). First numbers; tests/PacingSim
	-- tunes guestShare together with Pricing.activeFactor and timeGrowth (the result is written above Balance.Pricing).
	guestShare = 0.25, -- a full room of a floor's commons earns this share of the finished floor's item income
	rarityOn = true, -- false: every guest is common (the stranger test's control group)
	arriveSecondsFull = 15, -- a guest joins the line this often while the club is full (Door.arriveSeconds when not)
	firstRareArrival = 2, -- the arrival of a new save that is always at least rare
	luckByStars = { 1.25, 1.5, 2.5 }, -- the luck while a set's hype lasts, by stars
}

-- Income while away and the VIP line (Economy/Away, docs/superpowers/specs/2026-11-17-guests-who-stay-design.md).
Balance.Away = {
	maxSeconds = 8 * 3600, -- the most time away that counts
	share = 0.03, -- the share of the income per second the club earns while away
	minSeconds = 60, -- less time away than this claims nothing and shows no card (a quick rejoin or server hop)
	rollSeconds = 20 * 60, -- one door roll for the VIP line per this much time away
	vipLineMax = 3, -- the most guests waiting in the VIP line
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
	minSeconds = 40, -- seconds in the club between a granted or lapsed wish and the next (was 70-130; PacingSim:
	maxSeconds = 80, -- with 70-130 a player could wait 128 s with nothing to do, now at most 79 s)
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
}

-- The front desk by the elevator (World/PlotView, UI/FrontDeskHud; docs/superpowers/specs/2026-11-16-front-desk-design.md).
Balance.FrontDesk = {
	-- Studs from the desk's prompt point within which the owner can let in and collect. Kept short so the elevator's
	-- "Ride down" (also E, range 9) is never in range at the same time (docs/traps.md, tests/Config.spec).
	promptRange = 6,
	hudRange = 8, -- studs from the prompt point within which the owner sees the FRONT DESK panel
	-- Where the panel floats (docs/superpowers/specs/2026-11-17-front-desk-hud-v2.md): its bottom-left corner this
	-- many studs above the prompt point and this many to the screen-right of it, clear of the owner's head. GUESS:
	-- from one screenshot with the default camera; check in Filip's playtest.
	hudLift = 2.2,
	hudSide = 1.6,
	-- The panel's scale: the screen height over `hudScaleHeight`, kept between min and max (0.75 on a 375 px phone
	-- keeps its smallest text at 12 px; 1.15 on full HD).
	hudScaleHeight = 800,
	hudScaleMin = 0.75,
	hudScaleMax = 1.15,
	-- The tip jar shows full at this many seconds of the floor's income (Economy/Jar). GUESS: about what floor 1
	-- earns in 2 minutes, to tune in Filip's playtest.
	jarSeconds = 120,
	burstSeconds = 0.35, -- how long bills fly out of the jar on a collect
}

Balance.World = {
	plotCount = 6, -- one tower per player; a server holds at most 6 (GDD)
}

return Balance
