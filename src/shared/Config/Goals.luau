--!strict
-- Each floor's host character, their goals and their lines (GDD: characters and goals). One host
-- looks after a group of floors: Max the first three, Lena the next three, Rosa the top four. The
-- frat club's goals are the tutorial; each goal pays cash (about a minute or two of the floor's
-- income) and plays a short line. Tone: aspirational and fun, never edgy. Names are placeholders.

local Types = require(script.Parent.Parent.Types)

local rgb = Color3.fromRGB

local MAX = { name = "Max", role = "Your roommate", colour = rgb(255, 170, 60) }
local LENA = { name = "Lena", role = "Your best friend", colour = rgb(255, 70, 200) }
local ROSA = { name = "Rosa", role = "The club owner", colour = rgb(60, 100, 255) }

type Who = { name: string, role: string, colour: Color3 }

local function host(who: Who, goals: { Types.Goal }, lines: { [string]: string }): Types.Host
	return {
		name = who.name,
		role = who.role,
		colour = who.colour,
		goals = goals,
		lines = lines :: any,
	}
end

local Goals: { [string]: Types.Host } = {
	frat = host(MAX, {
		{
			id = "frat_door",
			text = "Let 3 guests in at the door",
			kind = "checkin",
			count = 3,
			reward = 30,
			line = "Three in! Everyone pays at the door. Keep an eye on the queue, people don't wait forever.",
		},
		{
			id = "frat_collect",
			text = "Collect cash from the register",
			kind = "collect",
			reward = 40,
			line = "Cha-ching! Guests pay, the register fills up. Grab it often, it stops when it's full.",
		},
		{
			id = "frat_speakers",
			text = "Buy the Old Speakers",
			kind = "buy",
			target = "frat_speakers",
			reward = 100,
			line = "Now THAT's bass. The whole plaza can hear us. Keep upgrading!",
		},
		{
			id = "frat_drop",
			text = "Catch a drop at the laptop",
			kind = "drop",
			reward = 250,
			line = "YOU CAUGHT IT! Hit the drop right on the beat and the whole room goes off.",
		},
	}, {
		intro = "Yo! This is our frat club, floor one of our tower. Guests are queuing at the door, let them in (E)! Then open the shop (B), the laptop's free.",
		done = "Floor one is maxed! Time to build a new floor on top. Step on Move On!",
		speakerBlown = "Uh... is the speaker supposed to smoke? Hold E on it, quick!",
		speakerFixed = "Good as new. Mostly. Let's not tell anyone.",
	}),
	garage = host(MAX, {
		{
			id = "garage_perfect",
			text = "Catch a Perfect drop",
			kind = "perfect",
			count = 1,
			reward = 900,
			line = "PERFECT! The tools are rattling off the shelves.",
		},
		{
			id = "garage_fix",
			text = "Fix a blown speaker",
			kind = "fix",
			reward = 1200,
			line = "Fixed it with a wrench. Very garage of you.",
		},
	}, {
		intro = "A whole garage on top of our club! Loud floors, loud music. Let's fill it.",
		done = "The garage is done. Next floor up: I've got a weird idea involving washing machines. Move On!",
		speakerBlown = "Speaker's smoking again! Hold E on it!",
		speakerFixed = "Back in business.",
	}),
	laundromat = host(MAX, {
		{
			id = "laundromat_tracks",
			text = "Own 3 tracks",
			kind = "tracks",
			count = 3,
			reward = 3000,
			line = "Three tracks! The mix keeps spinning, just like the washers.",
		},
		{
			id = "laundromat_drops",
			text = "Catch 3 drops",
			kind = "drop",
			count = 3,
			reward = 4000,
			line = "Three drops, zero socks lost. Legendary.",
		},
	}, {
		intro = "A laundromat party. Trust me. The bubbles alone are worth it.",
		done = "Clean sweep! Lena wants the next floor for a real house party. Move On!",
		speakerBlown = "The speaker's foaming. Okay, smoking. Hold E on it!",
		speakerFixed = "Squeaky clean.",
		photographer = "A photographer! Catch the next drop, look natural.",
	}),
	house = host(LENA, {
		{
			id = "house_perfect",
			text = "Catch 3 Perfect drops",
			kind = "perfect",
			count = 3,
			reward = 12000,
			line = "Three perfect drops! People are filming this. You're officially a thing.",
		},
		{
			id = "house_book",
			text = "Book your first star DJ",
			kind = "book",
			reward = 15000,
			line = "A real star DJ at our party. I'm framing this night.",
		},
		{
			id = "house_fix",
			text = "Fix a blown speaker",
			kind = "fix",
			reward = 9000,
			line = "Speaker saved, party saved. You're basically a superhero with a screwdriver.",
		},
	}, {
		intro = "A house party, four floors up! Build it up, keep the beat, I'll bring the crowd.",
		done = "Best party in the whole plaza. Next up: the old school gym. Move On!",
		speakerBlown = "Nooo, the speaker! Hold E on it before everyone thinks we stopped!",
		speakerFixed = "And we're back! Nobody noticed. Okay, everybody noticed.",
		photographer = "There's a photographer here! Catch the next drop and we're famous.",
	}),
	gym = host(LENA, {
		{
			id = "gym_vip",
			text = "Greet a VIP",
			kind = "vip",
			count = 1,
			reward = 40000,
			line = "A VIP at a school dance. Times have changed.",
		},
		{
			id = "gym_perfect",
			text = "Catch 3 Perfect drops",
			kind = "perfect",
			count = 3,
			reward = 50000,
			line = "Slam dunk. Three of them.",
		},
	}, {
		intro = "The school dance we never had. Bleachers, hoops, and you on the decks.",
		done = "The gym is packed. Time to go underground. Well, upstairs. Move On!",
		speakerBlown = "A PA speaker blew! Hold E on it!",
		speakerFixed = "Back on the court.",
		vip = "A VIP just walked in. Go say hi!",
		photographer = "The yearbook photographer is here! Catch a drop.",
	}),
	warehouse = host(LENA, {
		{
			id = "warehouse_tracks",
			text = "Own 5 tracks",
			kind = "tracks",
			count = 5,
			reward = 120000,
			line = "Five tracks deep. The crowd never knows what's coming. Good.",
		},
		{
			id = "warehouse_vips",
			text = "Greet 3 VIPs",
			kind = "vip",
			count = 3,
			reward = 160000,
			line = "The VIPs keep coming back. That's how a club gets a name.",
		},
	}, {
		intro = "A warehouse rave on floor six. Concrete, strobes and bass. Make it loud.",
		done = "Rosa saw the warehouse and wants to meet you. Next floor: roller disco! Move On!",
		speakerBlown = "A stack just blew. Hold E on it. A silent rave is a dead rave.",
		speakerFixed = "Fixed. Keep the bass, lose the smoke.",
		vip = "VIP at the door. Go say hi before they wander off.",
		photographer = "Photographer by the booth. Give them a drop worth printing.",
	}),
	roller = host(ROSA, {
		{
			id = "roller_perfect",
			text = "Catch 5 Perfect drops",
			kind = "perfect",
			count = 5,
			reward = 400000,
			line = "Five perfect drops and nobody fell over. Mostly.",
		},
		{
			id = "roller_book",
			text = "Book a star DJ",
			kind = "book",
			reward = 450000,
			line = "A star DJ on roller skates. I've seen it all now.",
		},
	}, {
		intro = "So you're the one building the tower everyone's talking about. Roller disco? I'm in.",
		done = "The rink is full. The next floor needs more buttons. Literally. Move On!",
		speakerBlown = "A rink speaker blew! Hold E on it!",
		speakerFixed = "Rolling again.",
		vip = "VIP on skates at the entrance. Go greet them.",
		photographer = "Photographer on the rink. Catch a drop!",
	}),
	arcade = host(ROSA, {
		{
			id = "arcade_vips",
			text = "Greet 3 VIPs",
			kind = "vip",
			count = 3,
			reward = 1200000,
			line = "High score: three VIPs. Insert coin to continue.",
		},
		{
			id = "arcade_drops",
			text = "Catch 10 drops",
			kind = "drop",
			count = 10,
			reward = 1500000,
			line = "Ten drops. Combo multiplier: maximum.",
		},
	}, {
		intro = "An arcade club. Pixels, chiptunes and a crowd that never wants to go home.",
		done = "Game over? Nope, next level. My neon club goes on top. Move On!",
		speakerBlown = "A speaker glitched out! Hold E on it!",
		speakerFixed = "Bug fixed.",
		vip = "A VIP is waiting at the entrance. Player two has entered the game.",
		photographer = "Photographer by the cabinets. Catch a drop!",
	}),
	neon = host(ROSA, {
		{
			id = "neon_fireworks",
			text = "Buy the Fireworks",
			kind = "buy",
			target = "neon_fireworks",
			reward = 3500000,
			line = "Fireworks over the plaza on every drop. Now we're talking.",
		},
		{
			id = "neon_tracks",
			text = "Own every track",
			kind = "tracks",
			count = 7,
			reward = 4000000,
			line = "Every track in the crate. A real selector.",
		},
	}, {
		intro = "The Neon Club. Black glass, pink light, a line round the plaza. This is the big time.",
		done = "My club, your tower, and the whole city watching. One more floor: karaoke. Move On!",
		speakerBlown = "A line array's smoking! Hold E on it!",
		speakerFixed = "Perfect.",
		vip = "VIP at the velvet rope. Go welcome them.",
		photographer = "A magazine photographer! Catch a drop for the cover.",
	}),
	karaoke = host(ROSA, {
		{
			id = "karaoke_perfect",
			text = "Catch 5 Perfect drops",
			kind = "perfect",
			count = 5,
			reward = 10000000,
			line = "Five perfect drops. The whole floor sang along.",
		},
		{
			id = "karaoke_book",
			text = "Book Mira Sundial",
			kind = "book",
			target = "dj_mira",
			reward = 12000000,
			line = "A star DJ AND a karaoke stage. Ten floors. You did it.",
		},
	}, {
		intro = "Floor ten! Lanterns, a stage and everyone singing. Let's finish this tower in style.",
		done = "Ten floors, from a frat club to the top of the plaza. More floors are coming soon!",
		speakerBlown = "A stage monitor blew! Hold E on it!",
		speakerFixed = "Mic check, one two. All good.",
		vip = "A VIP wants the next song. Go greet them.",
		photographer = "Photographer by the stage! Catch a drop.",
	}),
}

return Goals
