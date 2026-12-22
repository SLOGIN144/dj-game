# Decisions log: the autonomous run of 2026-11-04

Filip went to sleep and asked for the whole game to be finished without questions ("finish the
game to the end ... don't ask me anything"). Some of the working rules say to ask him first, so
every decision that would normally wait for his OK is listed here: what was decided, why, and how
to change it. Nothing here touches monetization. **Each point still needs his OK.**

As Filip asked, the whole game from this run is on the branch `prototype` (it was built on
`claude/step2-plots-shop-hud`, which holds the same). The version from before the run
(Milestone 1, the dorm only) is kept on the branch `prototype-m1`. Nothing was merged into `main`.
None of it has run in Roblox yet: the cloud session had no Studio. Every module passes StyLua,
Selene, a type check against the Roblox API and the Lune specs, and a simulation ran the real
server and client together through a whole session. `docs/studio-checklist.md` is the list to
work through in Studio. `docs/renders/blockouts.png` shows every location as the code builds it
(an offline render, not Roblox's lighting).

## Needs Filip's OK first (working rule 9)

| # | Decision | Why | How to change it |
| --- | --- | --- | --- |
| 1 | **Save schema version 2** adds `goalProgress` (counted goals like "3 Perfect drops"), `djRestUntil` (star DJ rest times) and `settings` (master, music and SFX volume, low graphics). Version 1 saves load with all three empty. | Without them a rejoin would forget goal counts and DJ rests, and settings wouldn't follow the player. Nothing is published yet, so no real save exists to break. | `Data/SaveSchema.luau` (`VERSION`, `default`, `sanitize`, `migrate`). Dropping v2 means removing the three fields and the step. |
| 2 | **Building past Milestone 1**: the house party, club and Ibiza, Move on, the jet, star DJs, the VIP and photographer, the leaderboard and settings. | Filip asked for the whole game. The GDD says to build only the current milestone, so the dorm-only version stays on `prototype-m1`. | Use the `prototype-m1` branch for the M1 playtest. |

## Design calls the GDD left open

| # | Decision | Why | Where |
| --- | --- | --- | --- |
| 3 | **The house party and the club are open-front rooms on the plot**, like the dorm. Moving on replaces the room; the building behind it grows. They aren't separate spaces behind a door. | Players walking past see each club and hear it, the street stays lively, and it reuses everything the dorm already does. The open question "How doors work" proposed separate spaces; that's still possible. | `Config/Locations.luau` (`space = "plot"`). `"venue"` puts a location away from the street. |
| 4 | **Ibiza is a venue of its own per plot**, far from the street (from x = 3000, 900 studs apart). The register, buttons and spawn move there. While the owner is away, the street plot keeps the finished club up as a showcase that still lights up to the mix. | Each player needs their own Ibiza at full size. The street mustn't go dark. | `Shared/Util/PlotSpace.luau`, `World/PlotView.setLocation`, `Config/PlotLayout.venues` |
| 5 | **The jet**: a prompt at the airstrip gate at the end of the street. It's locked (the host says why) until the player reaches Ibiza, then it flies them there. A second jet at the venue flies them back. No visiting other players' venues yet (the open question's proposed default). | It keeps the jet in sight as the big goal from the start. | `Services/Travel.luau`, `Controllers/JetGate.luau` |
| 6 | **Move on**: once every button is bought, a gold Move On pad takes the middle slot. Moving on keeps cash, the register, tracks, finished goals and DJ rests, and resets the bought items and goal counts. The screen fades while the room changes. | The GDD's "Move on" rule, with a fade so the rebuild isn't seen. | `Services/Progression.luau`, `Services/Shop.luau` |
| 7 | **Pacing**: house 40 min, club 150 min, Ibiza 330 min of active play; incomes grow ×15, ×20, ×25. That's about 8.8 hours from the dorm to a finished Ibiza (GDD: about 10). Each location's free first item earns what the last one ended on. | The GDD's target times per location. | `Config/Balance.luau` → `Pricing.locations` |
| 8 | **Item lists**: 15 items for the house party, 20 for the club, 25 for Ibiza, taken from the model sheets on the design canvas. | GDD: about 15, 20 and 25 buttons. | `Config/Items.luau` |
| 9 | **Solenne's Ibiza goals** (the GDD said TBD): 5 Perfect drops at sunset, buy the fireworks, book Mira Sundial, own every track. Lena's and Rosa's are the GDD's examples. Rewards are 1–2 minutes of the location's income. | A short, fitting end to the career. | `Config/Goals.luau` |
| 10 | **Star DJs**: Kiko Wavelength (house party, ×3, $15K), Tamsin Flux (club, ×3.5, $200K), Ondra Voltz (club, ×4, $450K) and Mira Sundial (Ibiza, ×5, $8M). A set lasts 3 minutes, then the DJ rests for 15. **Check that no name matches a real artist before launch** (open question). | Names and looks are made up; a set pays back two to four times its price at the income a player has when they buy the board. | `Config/StarDjs.luau`, `Balance.StarDjs` |
| 11 | **A star DJ's set counts like a boost**: the stronger one applies and they never stack. The star catches every drop, so everyone sees the payoff, but the owner gets no extra drop boost and can't use the decks. The crowd is 25% bigger. | The GDD's "×3 income" and "a new boost replaces a weaker one". | `Services/PlayerState.updateIncome`, `Services/StarDjs.luau` |
| 12 | **Events per location**: the dorm has only the blown speaker; the house party adds the photographer; the club and Ibiza have all three. VIP: wait 60 s, tip 2 min of income. Photographer: wait 30 s, a caught drop pays 3 min. | The GDD's table; the dorm stays the simple tutorial. | `Config/Locations.luau` (`events`), `Balance.Events` |
| 13 | **Leaderboard**: this server only, on the billboard at the near end of the street, by total cash earned. | The GDD at launch; a global board comes later. | `Services/Leaderboard.luau` |
| 14 | **Settings**: master, music and SFX volume sliders and a High/Low graphics switch behind a Settings button at the top left (the top right is where Roblox shows its player list), all saved. Low graphics draws at most 15 guests (as on touch devices), turns the light beams off and thins the particles. | GDD: settings, and "a graphics-quality setting scales guests, particles and beams". | `UI/SettingsPanel.luau`, `Controllers/Preferences.luau`, `Balance.Guests` |
| 15 | **Ibiza's sunset**: the client blends the sky to a sunset (`Config/Skies.luau`) while the camera is at a venue. The time of day jumps, hidden by the travel fade. | The concept art's sunset. Lighting set on a client only affects that client. | `Controllers/Ambience.luau` |
| 16 | **Drop payoffs from bought features**: the confetti popper, CO2 jets and fireworks fire on every drop of the mix, pressed or not. A Perfect press also gives confetti over the dance floor. | GDD: "confetti and CO2 are payoffs on drops, never constant decoration". | `Controllers/Effects.luau`, `PartSpec.fx` |
| 17 | **Moving heads sweep their beams** on the beat. Beams are `Beam` instances made from `PartSpec.beam`. | GDD: "beams cutting through haze from a rig above the booth". | `World/PartFactory.luau`, `Controllers/LightShow.luau` |
| 18 | **Content rules**: every bar serves soda, juice or water only. The concept art's bottles and red cups became soda cans and juice. There are no brands, no logos and no real DJs. | Content and platform rules. | the blockouts in `Config/Blockouts/` |
| 19 | **New sound slots** (`moveOn`, `jet`, `vip`, `camera`, `notice`, `starDj`, `co2`, `firework`, `click`, `crowd`) are all 0, so they're silent until Filip picks Creator Store sounds. | Never invent asset IDs. | `Config/Sounds.luau` |
| 20 | **Studio-only testing shortcuts**: with the F2 overlay open, F3 gives cash, F4 finishes the location, F6 starts an event and F7 rests the DJs. The server only listens in Studio. | Testing four locations by playing through them would take about 9 hours. | `Services/DevTools.luau`, `UI/DebugOverlay.luau` |
| 21 | **Cloud checks in the repo** (`tools/cloud/`): the Lune spec runner, the world build, a renderer, and a simulation that runs the real server and client together through a whole session. They're dev tools, not packages, and nothing in them ships. | They found a real start-up bug (the client waiting for remotes the server made late) that no type check could. Future sessions without Studio can run them. | `tools/cloud/README.md` |

## Phone orders and the bigger dorm (2026-11-05, with Filip in chat)

Not part of the autonomous run: built in a Studio session after Filip's playtest, from his references and answers.

| # | Decision | Why | Where |
| --- | --- | --- | --- |
| 22 | **The dorm buys through the phone and a truck**, not floor pads. Other locations still use pads until they are rebuilt. | Filip's new mechanic (`docs/superpowers/specs/2026-11-05-truck-delivery-design.md`). The dorm goes first, to test the loop. | `Services/Delivery`, `World/Truck`, `UI/Phone` |
| 23 | **Cash paid for boxes not yet placed is saved as cash** (`PlayerState.inFlight`, added back in `snapshot`), instead of refunding on leave. No schema change. | It also covers a crash or an autosave mid-order, which the spec's refund did not. | `Services/PlayerState` |
| 24 | **Carrying is a server weld**, not a client controller; pick-up and place are prompts the server checks. | Everyone sees the box, and no extra remotes. | `Services/Delivery` |
| 25 | **The dorm is 36 x 32 studs** (was 24 x 20), laid out after Filip's reference, with 16 items: the reference's 12 plus lamp, disco ball, party lights and neon. Prices still come from `Pricing`, not the numbers on the image. The register fixture stays; the reference's "Cash register" is a feature item that doubles its capacity. | Filip: bigger rooms, more space; items may be added; prices as in the GDD. | `Config/Blockouts/Dorm`, `Config/Items` |
| 26 | **A fifth location** from the neon-club reference (ticket desk, entrance gate, scanner, arcade, photo booth) goes between the house party and the underground club. Not built yet. | Filip confirmed it. Its prices fit between the two. | to do |
| 27 | **Lighting mode**: `Lighting.Technology` is deprecated; `default.project.json` sets `LightingStyle = Realistic` and `PrioritizeLightingQuality = true`, the same look. | Game scripts can't write those properties. | `default.project.json` |
| 28 | **The dorm is a floor behind the building's door** and anyone can enter another player's newest floor (design: `docs/superpowers/specs/2026-11-05-growing-building-design.md`). Built for the dorm; the other locations still use open rooms on the plot until converted, so Move On to the house party currently lands you on the street. | Filip: the building grows, old floors stay and pay, the door teleports you to the newest floor. | `World/PlotView`, `Services/Travel` |
| 29 | **Guests with wishes**: one friend at a time wishes for a caught drop, a new track, another built item or an emptied register; granting it within 75 s pays a tip of 45 s of income. | Filip asked for it; the cheapest version, with no guest interaction. | `Services/Wishes`, `Config/Wishes`, `Balance.Wishes` |
| 30 | **DJ crates** (Street and Gold) hatch the star DJs, who are no longer bookable until owned (Kiko is the starter). 4 new fictional DJs bring the list to 8 with rarities. Crates cost seconds of the location's finished income, **in-game cash only, never Robux**; the odds are shown on the board; a DJ you already have pays back 40%. Booking a set still costs its fee. **Needs Filip's OK: save schema version 3** (adds `ownedDjs`; older saves load with none). Check the 4 new names against real artists. | Filip: hatch DJs instead of buying them. The GDD forbids paid random loot boxes, so Robux is not involved. | `Services/Crates`, `Config/Crates`, `Data/SaveSchema` |

## The DJ set (2026-11-10)

Design: `docs/superpowers/specs/2026-11-10-dj-set-design.md`. Built and checked by one player in Studio, not by ear.

| # | Decision | Why | Where |
| --- | --- | --- | --- |
| 31 | **The three step sounds**: x2 `setStep2` 9120438387 "Vision Transition 2 (SFX)", x3 `setStep3` 9114075649 "Diesel Truck Horn Air Horn Exterior 4 (SFX)", x4 `setStep4` 9120974708 "Wrestling Crowd 8 (SFX)". Steps above x4 reuse x4's (`setStepUp` is 0). **Filip, 2026-12-22: the x3 air horn is removed (x3 is silent); he did not object to x2 and x4.** | Found in the Creator Store, all by the creator "ProSoundEffects"; nothing else fit the three tiers. | `Config/Sounds.luau`, `Controllers/SetCheers` |
| 32 | **`activeFactor` 2.2** (was 1.3) and the higher prices that follow from it. Whether floor 1 still takes about 5 minutes isn't checked. | Active play was only 1.3x idling, so waiting was the best move. | `Balance.Pricing.activeFactor` |
| 33 | **The set's first tuning numbers**: windows (perfect 0.09 s, good 0.2 s, filter 0.12 and 0.25), combo steps 8, 16, 26 ..., the filter floor 0.35 and 4 lead beats, the drop's weight 5, 96 peak beats, the hype and tip by stars, the club's reaction per step. | First numbers, to be tuned from a playtest by hand and ear. | `Balance.Set` |
| 34 | **The goal tracker and the HUD lines are hidden during a set**, so the screen is clear on a small phone. | The notes, pads and sliders need the room. The star DJ and event lines are hidden too. | `Controllers/SetPlay` (`Hud.setHidden`, `GoalTracker.setHidden`) |
| 35 | ~~The lanes stay during the build-up~~ **Replaced on 2026-11-13 (Filip's OK in chat): the build-up shows one control at a time.** Filter (ticks from beat 5), crossfader (from `faderLeadBeats` before its note to one beat after), filter again (ticks `filterRegrabBeats` 2 beats after it shows), then the lanes `lanesBackBeats` 3 beats before the drop. The lanes hide while a control shows; a hidden filter keeps its sound. About 9 fewer filter ticks a set. | With both at once one mouse couldn't hold the filter and slide the crossfader (Filip's playtest). | `Music/SetChart` (`phase`), `Balance.Set`, `UI/SetUI`, `Controllers/SetPlay` |
| 36 | **The keyboard and gamepad filter has to be pulsed**: a held key raises it at 1.5 per second (`filterHoldRise`) with no stop at the target band, and a filter nobody holds falls at 0.9 per second (`filterFall`). Dragging with mouse or touch is unchanged. First numbers, for Filip to judge by hand. | A held key used to follow the target band exactly, so every tick was Perfect and a released filter stayed Good for seconds. | `Balance.Set`, `Controllers/SetPlay` |

## Polish added on top (tune freely)

These need no OK, but they're Filip's to like or change:

| What | Where to tune |
| --- | --- |
| A gold guide arrow over the next thing to do (the free button, the register, the decks, Move On) | `UI/Guide.luau` |
| The camera takes a short look at each new part when you buy standing still | `Controllers/Camera.luau` (`PEEK_*`) |
| Each room has its own light while you're inside: purple dorm, warm house party, deep blue club with thicker haze | `Config/Skies.luau` |
| Ibiza's sea is terrain water right behind the stage; the LED wall shows level bars to the music | `World/WaterLook.luau`, `Controllers/LedWall.luau` |
| The street's empty lots have apartment blocks with shopfronts (VINYL, NOODLES, ARCADE, LAUNDRY); lamps glow warm orange | `World/StreetBlocks.luau`, `World/Street.luau` |
| Guests have hair; they dance bigger during a star DJ's set | `Controllers/Guests.luau` |
| A crowd sound that follows the guest count (silent until it has an ID) | `Controllers/CrowdAmbience.luau`, `Config/Sounds.luau` |
| The club's bar shelves hold soda cans | `Config/Blockouts/Club.luau` |
| Total cash earned also shows in Roblox's player list | `Services/Leaderboard.luau` |
| The star DJs wear their signature hats from the model sheet (Kiko's bucket hat, Ondra's visor, Mira's sun hat) | `Config/StarDjs.luau`, `Controllers/StarDjView.luau` |
| The club is laid out like its concept: the soda bar along the left wall from the stairs, the lounge and VIP booth on the right | `Config/Blockouts/Club.luau` |

## Not done (later, or needs Filip)

- Rebirth and the world tour, offline earnings, a global leaderboard, B2B, club likes.
- Monetization: untouched, as the rules say.
- Real art: everything is a code blockout. `docs/art-pipeline.md` explains how imported models replace it, and the design canvas has a sheet for every model.
- Guests and characters with R15 rigs and dance animations need animation IDs.
- Sound effect IDs and a latency calibration screen.
- Tuning by eye and ear in Studio: light levels, the sunset, beams, guest moves and the decks camera shots of the new locations.
