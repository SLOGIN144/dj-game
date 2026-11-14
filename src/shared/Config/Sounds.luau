--!strict
-- Sound effect asset IDs. Roblox library SFX only; never invent IDs: each one is looked up in the
-- Creator Store (Filip picks or approves it by ear). 0 means not chosen yet, and that sound stays silent.

local Sounds: { [string]: number } = {
	cheer = 0, -- crowd cheer swell on a Perfect drop
	cash = 0, -- collecting from the register
	buildPop = 0, -- a bought item popping in
	speakerBlow = 0, -- the speaker blowing
	fix = 0, -- the speaker fixed
	goal = 0, -- a goal done
	knock = 0, -- a door knock when a friend arrives
	buy = 0, -- buying a track in the shop
	moveOn = 0, -- a whoosh when moving on to the next location
	jet = 0, -- the jet taking off, during the travel fade
	vip = 0, -- a VIP arriving at the door (a short fanfare)
	camera = 0, -- the photographer's camera shutter and flash
	notice = 0, -- a soft ping when an event needs the player
	starDj = 0, -- a star DJ taking over the decks (crowd roar)
	co2 = 0, -- a CO2 jet's hiss on a drop
	firework = 0, -- a firework bursting
	click = 0, -- UI buttons
	crowd = 0, -- a looping crowd bed (chatter, whoops); its volume follows the guest count
	-- A DJ set's multiplier steps (Controllers/SetCheers). Found 2026-11-10 in the Creator Store, all by the creator
	-- "ProSoundEffects" (Pro Sound Effects' library licensed to Roblox); waiting for Filip's ear.
	setStep2 = 9120438387, -- x2: "Vision Transition 2 (SFX)", a reversed airy whoosh rising into the step, 2.8 s
	setStep3 = 9114075649, -- x3: "Diesel Truck Horn Air Horn Exterior 4 (SFX)", several air horn blasts, 3.1 s
	setStep4 = 9120974708, -- x4: "Wrestling Crowd 8 (SFX)", a crowd cheering in surges, 3.8 s
	-- The build-up of a DJ set (Controllers/SetPlay), heard by the owner. Found 2026-11-14 in the Creator Store, from
	-- the libraries licensed to Roblox; waiting for Filip's ear.
	setRiser = 1837834536, -- "RISER-Peristent Riser" by APMOfficial, 12.7 s; timed to end on the drop
	setImpact = 9126009906, -- "Subwoofer Impact Deep Rumbling Pops Booming 6" by ProSoundEffects, 2.6 s; on a hit drop
	setStepUp = 0, -- every step above x4 (better decks, a later plan); x4's sound plays while this is 0
}

return Sounds
