# Grow a Club: the tower redesign

2026-11-07. Idea by Filip, shaped in chat the same day. Status: **plan, waiting for Filip's OK**. Nothing in
the code has changed yet. Concept art: `docs/concept/grow-a-club/` (8 images).

## Why

Filip isn't happy with the street map. Same game loop, new frame: every player grows **one tower**. Each
finished floor unlocks a new floor that is built **on top of** the last one, and every floor has a completely
different outside, from a scrappy frat club at the bottom to an Ibiza beach club, a yacht and a space station at
the top. Anyone in the server can see from far away how high everyone has grown.

This replaces the street, the jet, and the facade stages in `Config/Buildings`. It builds on the growing-building
design (`2026-11-05-growing-building-design.md`): floors stacked on top of each other, the old ones sealed and
still paying, the door leading to the newest floor. That idea now becomes the whole game.

## What stays

The core loop and almost every system stay as they are: income, the register, phone orders, the decks and the drop
bonus, self-mixing music, events, guest wishes, DJ crates and star DJs, goals, track shop, settings, saving, UI.
**A floor is a location in the code** (`Config/Locations`), so most modules don't change at all; only the list of
locations and their content grows.

## The player's flow

1. **The plaza** (concept `00-plaza-far-view`): 6 tower plots in a half circle around a fountain, with a city
   skyline behind them. A new player gets a free plot and spawns at its tower's base.
2. **Floor 1** is the frat club at ground level. The player builds it item by item, as now.
3. **Every item placed → floor done → Move On.** The new floor appears on top with a build animation (rising
   from the scaffolding, the crane swinging). The finished floor below is sealed: its inside is removed, its
   outside stays with lit windows and dancing silhouettes, and it keeps paying.
4. **The glass elevator** on the outside of the tower (`07-elevator-closeup`) is the only way up. An "Up"
   prompt at the base takes you to the newest floor: a short ride where the camera follows the cabin up past
   the old floors, then you step out on top. A "Down" prompt takes you back to the plaza. Anyone can ride any
   tower's elevator to visit its top floor.
5. **The crane and scaffolding** always stand on the roof of the newest floor: the next goal is visible.

### The trick that makes it work: the newest floor is always on top

The floor you play on is always the highest one. So it can be a real, open room inside the tower, at its real
height, with no ceiling (the camera looks in from above, as the dorm already does) and its party visible from the
plaza. The floors below are only outside shells, which keeps 6 towers × many floors cheap enough for phones.

## Floors

The full list from the brainstorm, in tower order. Each floor ~10–16 items. **Launch with floors 1–10**; 11–20
come in updates (a new floor is one `Locations` entry plus its items, room, shell and pacing).

| # | Floor | Outside (from the concept art) | Code today |
| --- | --- | --- | --- |
| 1 | Frat Club | brick, wooden porch, banner, string lights, couches | the dorm's items and phone orders, re-themed |
| 2 | Garage | roll-up door, tool shelves, fairy lights, old speaker | new |
| 3 | Laundromat | washing machines in the windows, UV foam, pastels | new |
| 4 | House Party | suburban house, balconies, balloons | `house` |
| 5 | School Gym | tall windows, hoops, "School Dance" banner | new |
| 6 | Warehouse | concrete, graffiti, strobes through vents | `club` (underground) |
| 7 | Roller Disco | 70s rainbow stripes, glowing tile floor | new |
| 8 | Arcade | arcade-cabinet facade, pixel neon, giant joystick | new |
| 9 | Neon Club | black glass, pink and cyan neon, velvet rope | decision 26 (the planned 5th location) |
| 10 | Karaoke | lanterns, neon signs, small karaoke rooms | new |
| 11–16 | Underwater, Jungle, Ice, Volcano, Rooftop, Circus | see the concept art | updates |
| 17 | Beach Club (Ibiza style) | white curves, palms, infinity pool | `ibiza`, moved into the tower |
| 18–20 | Yacht, Cloud Club, Space Station | see the concept art | updates |

- The Ibiza floor gets a made-up name (for example "Isla Club"); "Ibiza" is a real place, so it stays only in
  descriptions.
- Hosts: one character per group of floors instead of one per floor: Max (1–3), Lena (4–6), Rosa (7–10), Solenne
  (the top floors). Their goals become the floor goals of their group.

## Building the tower in Roblox

- **One footprint for every floor**, about 48 × 40 studs and 16 studs high, so floors stack cleanly. Shapes can
  stick out (porch, balconies, pool, yacht) but the core stays the same box. 10 floors ≈ 160 studs, 20 ≈ 320.
- **Each floor has two parts:** the *room* (the inside, built while it is the newest floor) and the *shell* (the
  outside, a single model that stays once sealed). Blockouts first from code, as now; the shells are the first
  thing to replace with real models (Blender pipeline, `docs/art-pipeline.md`), each within 6–10k triangles.
- **The elevator** is one model per tower, which grows with it. The ride is a camera tween plus a teleport (moving
  a real player inside a moving cabin is jittery in Roblox). The cabin model rides up so others see it.
- **Seen from far:** Roblox streaming would hide distant towers, so every tower's shells are kept loaded
  (`ModelStreamingMode = Persistent`, checked in the docs before use). This is the main performance risk and gets
  measured early: 6 towers × 10 shells.
- **The plaza:** fountain in the middle, lamps, benches, the leaderboard, city skyline backdrop. Built with the
  `roblox-map` skill and its checker (reach every elevator, see every tower from the fountain).

## Delivery

The truck can't drive up a tower. Proposal: **the phone stays, the truck goes.** Ordered items arrive as boxes in
a delivery lift spot on the newest floor, and the player carries each one to its outline as now. This keeps the
carrying and placing that Filip liked, and removes the street, which no longer exists.

## Money and saving

- Same economy. `Balance.Pricing` gets one entry per floor. Proposed pacing for floors 1–10: about 5, 10, 15, 25,
  35, 50, 60, 70, 80, 90 minutes of active play (≈ 7.5 hours to floor 10). Old floors keep paying through the
  existing `carryOver`.
- **Save:** the shape doesn't change (`location` holds the current floor id, `boughtItems` its items). The set of
  valid floor ids changes, so a save at `dorm` would start over; nothing is published yet, so no real player is
  hit. Still a data change, so **Filip's OK** (working rule 9).

## What changes in the code

| Part | Change |
| --- | --- |
| `Config/Locations`, `Items`, `Goals`, `Balance` | 10 floors instead of 4; the dorm becomes the frat club |
| `Config/Blockouts/` | a room per floor (6 new ones), on the shared footprint |
| `Config/Buildings` → `Config/Shells` | one outside shell per floor instead of street facades |
| `World/Street*`, `Skyline`, `Truck`, `Services/Travel` (jet), `Controllers/JetGate` | replaced by `World/Plaza`, `World/Tower`, `Services/Elevator`, `Controllers/ElevatorRide` |
| `World/PlotView` | builds the tower: sealed shells, the newest room on top, elevator, crane |
| `Services/Progression` | Move On builds the next floor on top and seals the old one |
| `Services/Delivery` | boxes appear on the newest floor, no truck |
| `Config/PlotLayout`, `Util/PlotSpace` | plaza positions; floor height instead of venue spaces |
| `UI/Guide`, the HUD | a floor counter ("Floor 3 / 10"), the arrow points at the elevator |
| GDD, `CLAUDE.md` | rename to Grow a Club, new plots and locations sections |

## Order of work (each step playtested in Studio and committed)

1. **Plaza + one tower with the frat club**: plots around the fountain, floor 1 as now, the elevator to the plaza.
2. **Move On stacks floors**: floor 2 (Garage) built on top, floor 1 sealed into its shell, the elevator ride.
3. **Phone delivery without the truck.**
4. **Floors 3–10**: rooms, shells, items, pacing, hosts' goals, carrying over house, club and neon club.
5. **Seen from far**: persistent shells, a performance pass with 6 full towers, phone check.
6. **Polish**: the build animation and crane, silhouettes in old floors, the floor counter.

Work goes on a new branch `grow-a-club`, made from `prototype`, so the old street version stays.

## Open for Filip

1. Floor 1 as the frat club with the dorm's items re-themed (proposed), or keep a dorm room below it?
2. Launch with floors 1–10 (proposed), or fewer floors with the beach club reached earlier?
3. The truck: drop it and keep only the phone (proposed), or keep a truck at the tower's base and carry the
   boxes up in the elevator?
4. Visitors: anyone can ride any elevator to the top floor (proposed), or only friends?
5. Save: OK to change the floor ids (old test saves restart)?
