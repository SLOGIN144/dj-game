# Guests who stay: shared contract for the plans

2026-11-17. The spec is `docs/superpowers/specs/2026-11-17-guests-who-stay-design.md` (approved by Filip the same
day). It is too big for one plan, so it is split into the plans below. **Every agent that writes or executes one of
these plans reads this file first.** It locks the names that cross plans, says who owns which file, and sets the
rules. A plan may add private helpers; it may not rename or change anything in "Shared names" without changing this
file first.

How agents work together comes from Filip's vault: "Running Many AI Agents on One Roblox Place" (one writer per
file, an ownership map on disk, re-read before every edit), "Agent Review Loops and Guardrails in Practice" (an
independent reviewer gets the spec and the diff, not the author's summary; at most 2-3 rounds; reports that make
human acceptance a checklist) and "AI Agents and Autonomous Workflows" (Studio rules).

## The plans

| # | File | What it builds | Needs | Can run beside |
| --- | --- | --- | --- | --- |
| 1 | `2026-11-17-guests-who-stay-1-rules.md` | the pure rules and the pacing simulator, with specs; all new `Balance` numbers | nothing | 7 |
| 2 | `2026-11-17-guests-who-stay-2-server.md` | the server uses the rules, save version 5, all new remotes, the VIP event and host removed, two goals changed | 1 | 7 |
| 3 | `2026-11-17-guests-who-stay-3-client.md` | first-pass looks (size, tag, spinning notes), the make-room panel, the guest list, visitors' view, phone budget | 2 | 4, 7 |
| 4 | `2026-11-17-guests-who-stay-4-luck.md` | luck from DJ sets, shown on the HUD | 2 | 3, 7 |
| 5 | `2026-11-17-guests-who-stay-5-away.md` | income while away, the VIP line, the Welcome back card | 4 | 7 |
| 6 | `2026-11-17-guests-who-stay-6-stranger-test.md` | the test with 6-8 new players: funnel events, the rarity switch, the script for Filip | 5 | 7 |
| 7 | `2026-11-17-guests-who-stay-7-looks.md` | the 13 rare-and-up looks in Blender, uploaded and installed | the role ids below | everything |

Plans 4 and 5 both change `Services/Door`, so 5 waits for 4. Plan 7 only touches art folders and Studio's
`ServerStorage > Art > guests`, so it can run at any time. **Plans 2 and 3 ship together:** after plan 2 alone a full
club has no panel to make room, so Filip doesn't playtest between them.

## Ownership: one writer per file

While a plan runs, only its agent writes the files listed for it. Another plan that needs a change there waits, or
leaves a note in its report. Files not listed here are read-only for every plan.

| Plan | Writes |
| --- | --- |
| 1 | new `src/shared/Config/GuestRarity.luau`; `src/shared/Types.luau` (Rarity, Guest); `src/shared/Util/Rng.luau` (adds `nextNumber`); new `src/shared/Economy/GuestRoll.luau`, `GuestIncome.luau`, `GuestLine.luau`; `src/shared/Config/Balance.luau` (adds the numbers below, changes `Pricing.timeGrowth` and `activeFactor`); new `tests/GuestRoll.spec.luau`, `tests/GuestIncome.spec.luau`, `tests/GuestLine.spec.luau`, `tests/PacingSim.luau`, `tests/GuestPacing.spec.luau`; `tests/Config.spec.luau` (rarity table checks) |
| 2 | `src/server/Services/Door.luau` (rewrite), `Progression.luau`, `PlayerState.luau`, `PlayerData.luau`, `Events.luau`, `Staff.luau`, `Goals.luau`, `Guard.luau` (limits), `RemoteFuzz.luau`; `src/shared/Data/SaveSchema.luau`; `src/shared/Remotes.luau`; `src/shared/Economy/Income.luau`, `Staff.luau`; `src/shared/Config/Staff.luau`, `Goals.luau`, `Balance.luau` (removes `Door.staySeconds`, `Door.feeSeconds`, `Events.vip`); `src/server/World/Figures.luau`; `src/client/UI/Hud.luau` and `UI/Shop.luau` (VIP and host lines only); deletes `src/shared/Economy/Door.luau` and `tests/Door.spec.luau`; `tests/SaveData.spec.luau`, `tests/Staff.spec.luau`, `tests/Config.spec.luau`, `tests/Goals.spec.luau`; added after plan 2's review of the code: `src/shared/Types.luau` (event and goal kinds only), `src/shared/Config/Locations.luau`, `UiKit.luau`, `Sounds.luau` (VIP entries), `src/shared/Economy/GoalCheck.luau`, `src/client/Controllers/StaffFigures.luau`, `src/client/Controllers/Guests.luau` (the one `mood` call), `tests/Economy.spec.luau`, `tools/cloud/buildworld.luau`, new `src/server/Services/GuestScenario.luau` |
| 3 | `src/client/Controllers/Guests.luau`; new `src/client/Controllers/GuestOrbits.luau`; `src/server/World/GuestRigs.luau`; `src/client/UI/FrontDeskHud.luau`; new `src/client/UI/GuestList.luau`; `src/server/Services/Door.luau` only to stop publishing `QueueIds`/`InsideIds` at the end; added after plan 3's review: new `src/shared/Config/GuestView.luau` (plan 3's numbers, so it stays out of `Balance`), new `src/shared/Util/GuestView.luau` and `tests/GuestView.spec.luau`, new `src/client/UI/GuestTag.luau`, new `src/client/Controllers/GuestFit.luau` (the Studio fit check), `src/client/UI/UiChecker.luau` (one line: check the new panels) |
| 4 | `src/shared/Economy/Boost.luau`; `src/server/Services/Door.luau` (luck); `src/server/Services/Decks.luau` if the stars must be kept; `src/client/UI/Hud.luau` (luck beside the hype); `tests/Boost.spec.luau` |
| 5 | new `src/shared/Economy/Away.luau`, `tests/Away.spec.luau`; `src/server/Services/PlayerData.luau`, `PlayerState.luau` (join), `Door.luau` (VIP line); new `src/client/UI/WelcomeBack.luau`; `src/client/Main.client.luau` (starts `WelcomeBack`); `src/client/UI/UiChecker.luau` (adds `WelcomeBack` to the checked GUIs) |
| 6 | new `src/server/Services/Funnel.luau`; `src/shared/Config/Balance.luau` (only `Guests.rarityOn` if its default changes); new `docs/stranger-test.md`; added after plan 6's review: `src/server/Services/Door.luau` (the per-player rarity group, after plan 5), `src/server/Main.server.luau`, new `src/shared/Config/Funnel.luau`, `src/shared/Economy/FunnelRules.luau`, their two specs, `tools/funnel/*` |
| 7 | new `tools/models/guests/*`, `art/models/guests/*`, `art/models/assets.json` (guest entries only), `art/review/guests/*`; `docs/traps.md` (the fit-check rule, if its threshold changes) |

## Shared names (locked)

### Types (`src/shared/Types.luau`, plan 1)

```lua
export type Rarity = "common" | "rare" | "epic" | "legendary" | "secret"

-- One guest of a club. `floor` is the guest's home floor: its index in Config/Locations (1 = Frat Club), kept for
-- life, so a guest earns the same on every floor. `role` indexes the rarity's `roles` (0 for a common). `look`
-- indexes Config/Guests.outfits (1..20): a common's whole look, and the body under a special guest's costume.
-- `id` is the plot's running number for the guest; it is not saved (ids are given again on load, 1..n).
export type Guest = { id: number, floor: number, rarity: Rarity, role: number, look: number }
```

### Rarities (`src/shared/Config/GuestRarity.luau`, plan 1)

```lua
export type Tier = {
	id: Types.Rarity,
	chance: number, -- percent; the tiers add up to 100
	earns: number, -- multiplier on a common guest's earnings
	firstFloor: number, -- the first floor (Locations index) where it can come; below it, it rolls down
	scale: number, -- the guest's size
	patience: number, -- seconds a guest of this rarity waits in line
	colour: Color3,
	roles: { string }, -- role ids, also the art names (art/models/guests/<role>.glb); empty for common
}
GuestRarity.tiers: { Tier } -- in order: common, rare, epic, legendary, secret
GuestRarity.byId: { [Types.Rarity]: Tier }
GuestRarity.index: { [Types.Rarity]: number } -- 1..5, the number the save stores
GuestRarity.roleNames: { [string]: string } -- role id -> shown name; the only place the shown names live
```

`GuestIncome.floorBase(floor)` (what a common of that floor earns) is also shared. Plan 3's `GuestView` reads
`GuestRarity.roleNames` and keeps no copy. Plan 1 may also raise `Balance.Start.cash` (to 100 in its dry run), so
the first paid item stays affordable when `activeFactor` rises.

First numbers (from the spec): common 80 / ×1 / floor 1 / 1.0 / 40 s; rare 15 / ×2 / 1 / 1.0 / 90 s; epic 4 / ×5 / 2 /
1.2 / 90 s; legendary 0.9 / ×15 / 3 / 1.6 / 90 s; secret 0.1 / ×50 / 5 / 2.2 / 90 s. Colours: common
(190, 190, 206), rare (80, 160, 255), epic (190, 100, 255), legendary (255, 190, 60), the colours `UI/DjBoard`
already uses; secret (255, 80, 200). `UI/DjBoard` keeps its own table (it is star DJs, not guests).

Role ids (plan 7 names its files after them; names are made-up roles, checked against real people):
rare `promoter`, `dancer`, `skater`, `influencer`; epic `streamer`, `rapper`, `football_star`; legendary
`movie_star`, `champion`, `famous_dj`; secret `alien`, `robot_dj`, `time_traveller`. Shown names: "Promoter",
"Dancer", "Skater", "Local Influencer", "Streamer", "Rapper", "Football Star", "Movie Star", "World Champion",
"Famous DJ", "Alien", "Robot DJ", "Time Traveller".

### Balance (`src/shared/Config/Balance.luau`, plan 1 adds all of these)

```lua
-- added to the existing Balance.Guests table
guestShare = 0.3, -- a full room of a floor's commons earns this share of the finished floor's item income
rarityOn = true, -- false: every guest is common (the stranger test's control group)
arriveSecondsFull = 15, -- a guest joins the line this often while the club is full (Door.arriveSeconds when not)
firstRareArrival = 2, -- the arrival of a new save that is always at least rare
luckByStars = { 1.25, 1.5, 2.5 }, -- the luck while a set's hype lasts, by stars

Balance.Away = {
	maxSeconds = 8 * 3600, -- the most time away that counts
	share = 0.03, -- the share of the income per second the club earns while away
	rollSeconds = 20 * 60, -- one door roll for the VIP line per this much time away
	vipLineMax = 3, -- the most guests waiting in the VIP line
	minSeconds = 60, -- less time away than this claims nothing and shows no card (a quick rejoin or server hop)
}
```

`Balance.Door.arriveSeconds`, `maxQueue`, `patienceSeconds`, `restlessSeconds`, `angrySeconds`, `minCapacity` and
`room` stay. `Pricing.timeGrowth` becomes 1.08 and `activeFactor` whatever the simulator needs (plan 1).

### Pure modules (plan 1)

```lua
-- src/shared/Util/Rng.luau (added)
function Rng.nextNumber(self: Rng): number -- in [0, 1)

-- src/shared/Economy/GuestRoll.luau
function GuestRoll.odds(floor: number, luck: number): { [Types.Rarity]: number } -- percent, adds up to 100
-- A locked tier's chance goes to the highest unlocked tier below it; luck multiplies every unlocked tier above
-- common, and common takes the rest. rarityOn = false gives { common = 100 }.
function GuestRoll.rarity(r: number, floor: number, luck: number): Types.Rarity -- r in [0, 1)
function GuestRoll.guest(rng: Rng.Rng, id: number, floor: number, luck: number, atLeast: Types.Rarity?): Types.Guest
-- `atLeast` raises a lower roll to that rarity (still capped by the floor's locks).

-- src/shared/Economy/GuestIncome.luau
function GuestIncome.perSecond(guest: Types.Guest): number
-- common = Balance.Guests.guestShare * Pricing.endIncome(Locations[floor].id) / Locations[floor].guests.max,
-- times the rarity's `earns`
function GuestIncome.total(guests: { Types.Guest }): number
-- The plot's income is (items + guests) × track bonus × hype × blown speaker: every modifier applies to the guests'
-- income too (Economy/Income, plan 2). The pacing simulator (plan 1) computes it the same way.
function GuestIncome.weakestFirst(guests: { Types.Guest }): { Types.Guest } -- a sorted copy; ties: lower id first

-- src/shared/Economy/GuestLine.luau: the line at the front desk and the guests inside
export type Waiting = { guest: Types.Guest, arrived: number, patience: number? } -- nil patience: waits until served
export type State = {
	line: { Waiting }, -- rare and better first (in arrival order), then commons (in arrival order)
	inside: { Types.Guest },
	lastArrival: number,
	nextId: number,
	arrivals: number, -- how many guests have arrived at this door
	firstRare: boolean, -- this door gives the save's first rare guest (arrival Balance.Guests.firstRareArrival)
	rng: Rng.Rng,
}
function GuestLine.new(now: number, seed: number, inside: { Types.Guest }?, firstRare: boolean?): State
-- nextId starts one past the highest id in `inside` (1 when empty).
function GuestLine.capacity(locationId: string, bought: { [string]: boolean }, bonus: number?, extra: number?): number
function GuestLine.isFull(state: State, capacity: number): boolean -- #inside >= capacity
-- Patience runs out (they leave); a new guest arrives every Door.arriveSeconds, or Guests.arriveSecondsFull when
-- full, while the line is shorter than Door.maxQueue. A rare-or-better arrival at a full line pushes out the last
-- common (counted as left); with no common to push out, nobody arrives. Returns how many left, and who arrived.
function GuestLine.tick(state: State, now: number, capacity: number, floor: number, luck: number): (number, Types.Guest?)
function GuestLine.letIn(state: State, capacity: number): Types.Guest? -- not full: the first in line goes in
function GuestLine.swap(state: State, sendHomeId: number): (Types.Guest?, Types.Guest?) -- (came in, went home)
function GuestLine.turnAway(state: State): Types.Guest? -- the first in line leaves
function GuestLine.sendHome(state: State, id: number): Types.Guest? -- any guest inside, at any time
function GuestLine.join(state: State, guest: Types.Guest, now: number, patience: number?) -- the VIP line (plan 5)
function GuestLine.hold(state: State, seconds: number) -- a DJ set: patience pauses
function GuestLine.giveUpTimes(state: State): { number } -- in line order; math.huge for a guest without patience
function GuestLine.mood(secondsLeft: number): "calm" | "restless" | "angry"
function GuestLine.encode(guests: { Types.Guest }): string -- "id.floor.rarityIndex.role.look,..."
function GuestLine.decode(text: string): { Types.Guest }
```

`Economy/Door` stays as it is until plan 2 moves the server onto `GuestLine` and deletes it.

### Save version 5 (`src/shared/Data/SaveSchema.luau`, plan 2; approved by Filip on 2026-11-17)

```lua
export type SavedGuest = { floor: number, rarity: number, role: number, look: number } -- rarity: GuestRarity.index
-- added to SaveData:
guests: { SavedGuest }, -- the guests inside, at most SaveSchema.guestCap(location)
-- guestCap = ceil(guests.max × (1 + Balance.StarDjs.crowdBonus)) + the bouncer's top guest bonus: the door's
-- capacity can pass guests.max, and a save must never delete a guest the player earned.
awayAt: number, -- os.time() of the last save; 0 = never saved
vipLine: { SavedGuest }, -- up to Balance.Away.vipLineMax
```

From version 4: `guests = {}`, `awayAt = 0`, `vipLine = {}`. `sanitize` drops a guest with an unknown floor,
rarity, role or look, and trims the lists to their caps. Plan 2 adds all three fields; plan 5 only uses them.
A brand-new save (`SaveSchema.isBrandNew`: nothing earned, no guests, nothing bought, first floor) gets the first
rare guest.

The server's player state (`Services/PlayerState.State`, plan 2) carries them as `state.guests: { Types.Guest }` (the
guests inside, the same table as the door's `inside`), `state.vipLine: { Types.Guest }` and `state.firstRare:
boolean`; `snapshot` writes `guests`, `vipLine` and `awayAt` (now). Plan 5 uses these names and adds no second field
for the same thing.

### Remotes (`src/shared/Remotes.luau`, plan 2 adds all)

| Name | Direction | Payload |
| --- | --- | --- |
| `MakeRoomAsk` | server -> owner | the newcomer `Types.Guest`: E was pressed at a full club, open the make-room panel |
| `MakeRoom` | client -> server | `newcomerId: number, sendHomeId: number`: let the first in line in and send `sendHomeId` home, or `sendHomeId = 0` to turn the first in line away. The server drops the answer if the first in line is no longer `newcomerId` (they gave up, or a rarer guest took the front), so nobody is sent home for a guest the owner never saw. |
| `SendHome` | client -> server | `id: number` (send a guest inside home, from the guest list) |
| `GuestNotice` | server -> owner, or everyone for legendary and secret | `{ kind = "joined", guest = Types.Guest, owner = Player }` |
| `AwayReport` | server -> owner | `{ seconds: number, cash: number, vip: number }` (plan 5 fires it) |

All three client -> server remotes go through `Services/Guard` (owner only, the guest must exist, rate limits at
1.5-2× honest use) and `Services/RemoteFuzz`.

### Role art in Studio (plan 7 installs, plan 3 reads)

`ServerStorage > Art > guests > <role>` is a Model with:

- `Costume`: a Folder of `Accessory` instances, one per piece, named `C_<Socket>_<label>`. Each Handle is the mesh;
  its Attachment is named like the R15 socket it fits (`HatAttachment`, ...). It is put on today's look rig, so the
  guest keeps its walk, sit and dance animations.
- `Orbit`: a Folder of MeshParts named `O_<label>`, each centred on its own origin, with the attributes `OrbitCount`,
  `OrbitRadius`, `OrbitHeight`, `OrbitSpeed` (negative = the other way), `OrbitTilt` (degrees), `OrbitSpin` (the
  mesh's own spin) and `OrbitBob` (studs). Numbers are studs at scale 1 and radians per second.

It is not a whole R15 model: plan 3's `buildRole` puts the costume on the guest's look rig, and
`Controllers/GuestOrbits` spins the `Orbit` meshes, falling back to plain notes when a role has none.

### Plot attributes (plan 2 publishes, plan 3 reads)

- `InsideGuests`, `LineGuests`: `GuestLine.encode` of the guests inside and in line.
- `QueueGiveUp`: as today, one entry per guest in line, empty for a guest without patience.
- `Capacity`, `Queue`, `Guests`: as today.
- `QueueIds` and `InsideIds` keep being published until plan 3 has moved the client onto the new attributes; plan 3
  removes them.
- `BoostLuck` (plan 4): the luck in effect now (1 without hype), for the HUD and the guest list's odds. Read as 1
  while it is missing.
- `RarityOn` (plan 6): false for a player in the stranger test's control group (every guest common). The guest list
  hides the odds line when it is false. Read as true while it is missing.

### Rules that cross plans (from the review, 2026-11-17)

- **Rarities are only appended.** The save stores `GuestRarity.index`, so a new tier goes at the end of
  `GuestRarity.tiers`, never between two existing ones.
- **The pacing gap target.** The simulator counts wishes and events (their timings in `Balance`) as things to do, as
  well as items, better guests and sets. If after tuning a floor still has a gap over 120 s, plan 1 stops and asks
  Filip with the numbers. It doesn't loosen the test itself. Options for him: accept the longer gap, shorten the
  hype, or add something to do. A tolerance table in the spec only goes in with his OK.
- **The control group gets no rare guest from anywhere:** not at the door and not in the VIP line. Plan 6 clears a
  control player's VIP line when it is seated.
- **The client builds a special guest:** a clone of the guest's look rig (`look`), with the role's `Costume`
  accessories added (`Humanoid:AddAccessory`) and its `Orbit` meshes spun by `GuestOrbits`. The server copies
  `ServerStorage > Art > guests` to `ReplicatedStorage` once at start, so clients can read it.
- **Plan 2 passes luck as a literal `1`** to `GuestLine.tick`, with no stub function; plan 4 replaces that argument.
- **Sounds:** a plan plays only keys that exist in `Config/Sounds` after plan 2 (plan 2 removes `vip`); plan 3 adds a
  spec that every key it plays exists there.
- **Order between 3 and 4:** plan 3's last `Services/Door` task (stop publishing `QueueIds`/`InsideIds`) runs after
  plan 4, so the two never edit `Door` at the same time.
- **Every save change goes through plan 2's helpers:** plan 5 uses `SaveSchema.guestsFromSaved` and
  `guestsToSaved`, and only checks (doesn't re-add) the `vipLine`, `create` and `snapshot` lines plan 2 wrote.
- **Each commit keeps `tools/check.sh` green.** A plan whose test turns red in one task and green in a later one
  either merges the two tasks or doesn't commit in between.

## Rules for every agent

1. **Read first:** `CLAUDE.md`, the spec, this contract, and Filip's vault rules: the vault is at
   `C:\Users\filip\OneDrive\Desktop\fwjelaa-vault-0.1.0\fwjelaa`; follow its `AGENTS.md` (run
   `py "fwjelaa vault/_tools/vault.py" "<task>"` from that folder, read TL;DRs, open a section with `--read`). For
   remotes, saves and anything with cash, read the full "Common mistakes" and "Checklist" of the notes it finds
   (`skills/fwjelaa-secure-remotes/SKILL.md`, `skills/fwjelaa-datastore-safety/SKILL.md`). Cite the notes used.
2. **Code:** `--!strict` at the top of every module; small typed modules with English comments; tuning numbers in
   `Config` (mostly `Balance`), remote names in `Remotes.luau`; game rules as pure modules with specs. Code only in
   files, synced by Rojo, never typed into Studio.
3. **Tests:** TDD with `tests/*.spec.luau` and `tests/TestUtil` (`T.equal`, `T.near`, `T.truthy`); a spec module
   returns a table of named test functions. `bash tools/check.sh` runs the Rojo build, the specs (Lune is installed),
   Selene and StyLua; it must pass before each commit.
4. **Studio:** the game place is "grow a club"; test in a copy, not Filip's open window. `execute_luau` is for tests
   only. Only one agent holds Play at a time. Never use undo. The Rojo plugin there was disconnected on 2026-11-10:
   connect it before trusting that place. Read the memory note on Studio MCP quirks if one is provided.
5. **Git:** this checkout is shared with other sessions. Stage your own files by path; never `git add -A` or
   `git add .`. Commit after every working step, with the attribution line of the session that runs the plan (the
   `Co-Authored-By` lines written inside the plans name the model that wrote them; replace them).
6. **Never invent** asset ids, track ids, Roblox API names or numbers; check APIs against the official docs.
7. **Report** at the end of each task as a checklist, not a story (vault: "Agent Review Loops and Guardrails"):
   Changed / Verified (how) / NOT verified (needs Play or Filip) / Risks / Check in Play. Say "not play-tested" when
   it wasn't.
8. **Review:** each plan, and later each executed plan, gets an independent reviewer with the spec, this contract and
   the plan or diff, never the author's summary. At most 2 review rounds; then Filip decides.
