--!strict
-- Every upgrade, per floor, in the order they unlock. A floor's first item is free and must be an
-- income item; it's the floor's DJ booth. Costs and effects come from Economy/Pricing, not from here.
-- An item's id is "<floor>_<slot>"; the slot also says which piece of the room kit it builds
-- (Config/Blockouts/FloorKit). The slot decides the kind: `gear` multiplies the plot's income, the
-- feature slots switch something on, everything else adds cash per second.

local Types = require(script.Parent.Parent.Types)

-- Slots that are feature items, and what they switch on.
local FEATURES: { [string]: Types.Feature } = {
	register = "register",
	board = "booking",
	popper = "confetti",
	co2 = "co2",
	fireworks = "fireworks",
	sparks = "sparks",
}

-- One floor's items from { slot, name } pairs, in unlock order.
local function floor(id: string, entries: { { string } }): { Types.Item }
	local items: { Types.Item } = {}
	for _, entry in entries do
		local slot, name = entry[1], entry[2]
		local feature = FEATURES[slot]
		table.insert(items, {
			id = id .. "_" .. slot,
			name = name,
			slot = slot,
			kind = if slot == "gear" then "gear" elseif feature then "feature" else "income",
			feature = feature,
		})
	end
	return items
end

local Items: { [string]: { Types.Item } } = {
	frat = floor("frat", {
		{ "booth", "Laptop on a Crate" },
		{ "speakers", "Old Speakers" },
		{ "lounge", "Worn Couches" },
		{ "lights", "String Lights" },
		{ "counter", "Snack Table" },
		{ "dancefloor", "Dance Rug" },
		{ "propA", "Frat Banner" },
		{ "gear", "Starter Controller" },
		{ "register", "Cash Register" },
		{ "neon", "Neon Sign" },
	}),
	garage = floor("garage", {
		{ "booth", "Workbench Decks" },
		{ "speakers", "Garage Speakers" },
		{ "propA", "Tool Shelves" },
		{ "lights", "Work Lamps" },
		{ "lounge", "Tyre Seats" },
		{ "dancefloor", "Painted Floor" },
		{ "counter", "Soda Fridge" },
		{ "gear", "Two-Deck Controller" },
		{ "propB", "Old Pickup" },
		{ "disco", "Disco Ball" },
	}),
	laundromat = floor("laundromat", {
		{ "booth", "Folding Table Decks" },
		{ "speakers", "Washer Speakers" },
		{ "propA", "Washing Machines" },
		{ "lights", "UV Lights" },
		{ "lounge", "Waiting Chairs" },
		{ "dancefloor", "Tiled Dance Floor" },
		{ "counter", "Vending Machines" },
		{ "propB", "Bubble Machine" },
		{ "gear", "Mixer" },
		{ "neon", "Laundry Neon" },
	}),
	house = floor("house", {
		{ "booth", "DJ Table" },
		{ "speakers", "Party Speakers" },
		{ "lights", "Party Lights" },
		{ "lounge", "Sofa" },
		{ "board", "DJ Booking Board" },
		{ "counter", "Snack Counter" },
		{ "propA", "Balloons" },
		{ "dancefloor", "Living Room Floor" },
		{ "popper", "Confetti Popper" },
		{ "gear", "Three-Deck Controller" },
		{ "neon", "Party Neon" },
	}),
	gym = floor("gym", {
		{ "booth", "Stage Decks" },
		{ "speakers", "PA Speakers" },
		{ "propA", "Basketball Hoops" },
		{ "lights", "Stage Lights" },
		{ "board", "DJ Booking Board" },
		{ "lounge", "Bleachers" },
		{ "dancefloor", "Gym Floor" },
		{ "counter", "Juice Stand" },
		{ "propB", "School Dance Banner" },
		{ "sparks", "Cold Spark Machine" }, -- cold sparks on the booth on every drop (spec 2026-11-14, part B)
		{ "gear", "Pro Mixer" },
		{ "disco", "Big Disco Ball" },
	}),
	warehouse = floor("warehouse", {
		{ "booth", "Riser Booth" },
		{ "speakers", "Speaker Stacks" },
		{ "lights", "Moving Heads" },
		{ "board", "DJ Booking Board" },
		{ "propA", "Graffiti Wall" },
		{ "lounge", "Crate Seating" },
		{ "dancefloor", "Concrete Floor" },
		{ "counter", "Soda Bar" },
		{ "co2", "CO2 Jets" },
		{ "gear", "Four-Deck Setup" },
		{ "neon", "Warehouse Neon" },
	}),
	roller = floor("roller", {
		{ "booth", "Rink Booth" },
		{ "speakers", "Rink Speakers" },
		{ "dancefloor", "Light-Up Rink" },
		{ "lights", "Rainbow Lights" },
		{ "board", "DJ Booking Board" },
		{ "propA", "Rink Rails" },
		{ "lounge", "Skate Benches" },
		{ "counter", "Milkshake Bar" },
		{ "disco", "Mirror Ball" },
		{ "gear", "Disco Mixer" },
		{ "neon", "Roller Neon" },
	}),
	arcade = floor("arcade", {
		{ "booth", "Arcade Booth" },
		{ "speakers", "Chiptune Speakers" },
		{ "propA", "Arcade Cabinets" },
		{ "lights", "Pixel Lights" },
		{ "board", "DJ Booking Board" },
		{ "dancefloor", "Pixel Dance Floor" },
		{ "lounge", "Gamer Seats" },
		{ "counter", "Snack Corner" },
		{ "propB", "Claw Machine" },
		{ "gear", "Controller Wall" },
		{ "neon", "Joystick Sign" },
	}),
	neon = floor("neon", {
		{ "booth", "Glass Booth" },
		{ "speakers", "Line Array" },
		{ "lights", "Laser Rig" },
		{ "board", "DJ Booking Board" },
		{ "dancefloor", "LED Dance Floor" },
		{ "lounge", "VIP Booths" },
		{ "counter", "Neon Bar" },
		{ "propA", "Velvet Rope" },
		{ "fireworks", "Fireworks" },
		{ "gear", "Club Mixer" },
		{ "neon", "Crown Sign" },
	}),
	karaoke = floor("karaoke", {
		{ "booth", "Karaoke Stage" },
		{ "speakers", "Stage Monitors" },
		{ "propA", "Paper Lanterns" },
		{ "lights", "Lantern Lights" },
		{ "board", "DJ Booking Board" },
		{ "lounge", "Karaoke Rooms" },
		{ "dancefloor", "Stage Floor" },
		{ "counter", "Tea Bar" },
		{ "propB", "Lyrics Screen" },
		{ "gear", "Duet Mixer" },
		{ "neon", "Microphone Neon" },
	}),
}

return Items
