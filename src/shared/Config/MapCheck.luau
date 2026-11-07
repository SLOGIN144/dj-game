--!strict
-- The numbers World/MapChecker checks the map against. Each one names its source; "guess" means
-- nothing measured it yet, and the checker lists those in every report.

return {
	-- Movement. The game leaves these at Roblox's defaults; the checker warns if the live values differ.
	walkSpeed = 16, -- Roblox default (StarterPlayer.CharacterWalkSpeed)
	jumpHeight = 7.2, -- Roblox default (StarterPlayer.CharacterJumpHeight)
	safety = 0.85, -- guess: share of a perfect jump a normal player manages

	-- The space a player takes up. Height: vault note Level Design for Roblox.
	agentHeight = 5,
	agentWidth = 2, -- guess: a default character's shoulders

	-- Grid sizes for the search, in studs: fine in rooms, coarse on the big plaza.
	stepRoom = 2,
	stepPlaza = 4,
	-- The plaza region: out to the backs of the plots (Config/PlotLayout: ring 110 + half a plot 36,
	-- plus a margin), and up past a 10-floor tower with its crane (10 × 16 + 30).
	plazaHalf = 160,
	plazaHeight = 200,
	surfacesPerColumn = 6, -- floors stacked over one spot before the search stops looking

	-- What counts as a finding.
	floatingGap = 1, -- guess: studs of air under a part before it floats
	narrowTop = 1.5, -- guess: a top narrower than this can't be stood on
	overlapDepth = 0.5, -- guess: solid parts sunk further into each other than this are stuck
	highGround = 3, -- guess: studs above the start before a reachable spot counts as high ground
	sightRays = 24, -- rays in the view fan around the start
	sightLength = 400, -- Roblox's default maximum camera zoom (vault note Level Design Principles)
	sightClosed = 8, -- guess: a median view shorter than this feels shut in
	sightOpen = 350, -- guess: a median view longer than this has nothing to look at

	-- What each space must show from its start: the fountain, the plaza's centre (vault: Lobby and Hub Design).
	landmarks = { plaza = { "Fountain" } },

	guesses = {
		"safety",
		"agentWidth",
		"floatingGap",
		"narrowTop",
		"overlapDepth",
		"highGround",
		"sightClosed",
		"sightOpen",
	},
}
