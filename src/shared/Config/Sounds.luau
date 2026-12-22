--!strict
-- Sound effect asset IDs. Roblox library SFX only; never invent IDs: each one is looked up in the
-- Creator Store (Filip picks or approves it by ear). 0 means not chosen yet, and that sound stays silent.

local Sounds: { [string]: number } = {
	-- Those with an ID were picked by Filip by ear on 2026-12-22, by "ProSoundEffects" unless noted.
	cheer = 9120974515, -- crowd cheer swell on a Perfect drop: "Wrestling Crowd 6 (SFX)", 5.3 s
	cash = 9126073001, -- collecting from the register: a bright bell ding, 1.2 s
	buildPop = 9119669224, -- a bought item popping in: a suction pop, 0.6 s (on trial, Filip may change it)
	speakerBlow = 0, -- the speaker blowing
	fix = 0, -- the speaker fixed
	goal = 9116394545, -- a goal done: soft chimes, 2.1 s
	knock = 0, -- a door knock when a friend arrives
	buy = 0, -- buying a track in the shop
	moveOn = 9038919496, -- moving on to the next floor: "Totally Go For It - Tag3" by APMOfficial, upbeat pop synths and piano, 3 s
	elevator = 9114301515, -- an ordinary ride in the elevator, up or down: "Elevator Bell Synth Chimes 2 (SFX)", 2.4 s
	jet = 0, -- the jet taking off, during the travel fade
	camera = 0, -- the photographer's camera shutter and flash
	notice = 9119802009, -- an event that needs the player: a synth chime, 1.6 s
	starDj = 0, -- a star DJ taking over the decks (crowd roar)
	co2 = 0, -- a CO2 jet's hiss on a drop
	firework = 0, -- a firework bursting
	click = 9119717529, -- UI buttons: a switch click, 0.5 s
	crowd = 9112836965, -- a looping crowd bed, "Nightclub Walla 4", 44.5 s; its volume follows the guest count
	-- A DJ set's multiplier steps (Controllers/SetCheers). Found 2026-11-10 in the Creator Store, all by the creator
	-- "ProSoundEffects" (Pro Sound Effects' library licensed to Roblox).
	setStep2 = 9120438387, -- x2: "Vision Transition 2 (SFX)", a reversed airy whoosh rising into the step, 2.8 s
	setStep3 = 0, -- x3: silent; Filip had the air horn removed (2026-12-22)
	setStep4 = 9120974708, -- x4: "Wrestling Crowd 8 (SFX)", a crowd cheering in surges, 3.8 s
	-- The build-up of a DJ set (Controllers/SetPlay), heard by the owner. Found 2026-11-14 in the Creator Store, from
	-- the libraries licensed to Roblox; waiting for Filip's ear.
	setRiser = 1837834536, -- "RISER-Peristent Riser" by APMOfficial, 12.7 s; timed to end on the drop
	setImpact = 9126009906, -- "Subwoofer Impact Deep Rumbling Pops Booming 6" by ProSoundEffects, 2.6 s; on a hit drop
	setStepUp = 0, -- every step above x4 (better decks, a later plan); x4's sound plays while this is 0
}

return Sounds
