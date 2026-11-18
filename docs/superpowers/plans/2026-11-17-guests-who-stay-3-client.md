# Guests who stay, plan 3: what you see, first pass

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The guests of a club look like who they are: each is dressed by its saved look, sized by its rarity, circled by spinning notes when rare or better, tagged on hover or tap, and the owner can choose who goes home (make-room panel) or look at and send home any guest (guest list), with a line and a sound when a rare guest joins.

**Architecture:** `Controllers/Guests` stops reading `QueueIds`/`InsideIds` and reads `InsideGuests`/`LineGuests` (decoded with `GuestLine.decode`, only when the text changes). A new pure module `Util/GuestView` holds every rule that can be tested without Studio (draw order within the budget, tag text, odds line, orbit maths, validation of server payloads) and a new `Config/GuestView` holds its numbers. Client modules only draw: `GuestOrbits` (pooled notes on one shared loop with an idle gate), `GuestTag` (hover and tap), `GuestList` (two panels through `Style`), plus a third row on the front desk panel. The server's `GuestRigs` copies the role art (`ServerStorage > Art > guests`) to `ReplicatedStorage.GuestArt` once; the client clones the guest's look rig, adds the role's `Costume` accessories and `GuestOrbits` spins its `Orbit` meshes (plain notes when a role has no art).

**Tech Stack:** Luau `--!strict`, Rojo, Lune specs (`tools/check.sh`), Roblox Studio through the MCP for the visual checks.

**Needs:** plan 1 (`GuestRarity`, `GuestRoll`, `GuestIncome`, `GuestLine`, `Types.Guest`) and plan 2 (the remotes `MakeRoomAsk`, `MakeRoom`, `SendHome`, `GuestNotice`, the plot attributes `InsideGuests`, `LineGuests`, `QueueGiveUp`, `Capacity`, `Guests`) merged. The shared contract is `docs/superpowers/plans/2026-11-17-guests-who-stay-00-contract.md`; this plan changes none of its names.

## Contract state (read before starting)

The contract's ownership row for plan 3 already lists everything this plan writes (added after plan 3's review): the new `Config/GuestView.luau`, `Util/GuestView.luau`, `tests/GuestView.spec.luau`, `UI/GuestTag.luau`, `Controllers/GuestFit.luau`, and one line in `UI/UiChecker.luau` for the new panels. Task 1 checks it. Role names live in `GuestRarity.roleNames` (plan 1); this plan keeps no copy. Plan 5, not plan 3, adds `WelcomeBack` to `UiChecker`'s list. `Main.client.luau` is not touched: `Guests.start` starts `GuestOrbits` and `GuestFit`, `FrontDeskHud.start` starts `GuestList`, and `GuestList.start` starts `GuestTag`.

## Vault notes used (Filip's vault, `C:\Users\filip\OneDrive\Desktop\fwjelaa-vault-0.1.0\fwjelaa`)

Looked up with `py "fwjelaa vault/_tools/vault.py" "<task>"`; read in full: "Common mistakes" of both notes below.
- **Script Performance**: every per-frame loop has an idle gate; one shared loop over a list, not one connection per object; no writes of unchanged values; no work while hidden (Tasks 7, 8, 9).
- **VFX Performance Budgets and Culling**: a cap and a pool instead of clone and destroy; two thresholds so an effect does not flicker at a distance boundary; onlookers get less; decoration is dropped before gameplay (Task 8).
- **Responsive UI for Phone Tablet Console and PC**, **Layout - Scale Offset and Constraints**: 12 px text, 44 px taps, one design resolution with one scale, no `TouchEnabled` as "is a phone" (Tasks 10-13). The repo's own `roblox-ui` skill decides every number; the vault note only backs it.
- Not used, and why: pooling and mobile notes beyond the two above (nothing in this plan clones per hit).

Numbers this plan invents are marked `GUESS` in `Config/GuestView` and listed in Task 17; the frame-time check (Task 15) and the measure in Task 14 replace them.

## File structure

| File | Task | What it is |
| --- | --- | --- |
| `src/shared/Config/GuestView.luau` (new) | 2 | numbers and shown names |
| `src/shared/Util/GuestView.luau` (new) | 3, 4 | pure rules |
| `tests/GuestView.spec.luau` (new) | 3, 4 | their specs |
| `src/server/World/GuestRigs.luau` | 6 | shares the role art with the clients |
| `src/client/Controllers/Guests.luau` | 7, 8, 9 | new attributes, look, scale, budget order, orbit targets, `Guests.pick` |
| `src/client/Controllers/GuestOrbits.luau` (new) | 8 | the spinning art meshes and plain notes |
| `src/client/UI/GuestTag.luau` (new) | 9 | hover/tap tag |
| `src/client/UI/FrontDeskHud.luau` | 10 | a third row "Guests" and the G key |
| `src/client/UI/GuestList.luau` (new) | 11, 12 | the guest list, the make-room panel, the notices |
| `src/client/UI/UiChecker.luau` | 13 | registers the two new screens |
| `src/client/Controllers/GuestFit.luau` (new) | 14 | Studio-only fit check |
| `src/server/Services/Door.luau` | 16 | stops publishing `QueueIds`/`InsideIds` (after plan 4) |

Commit rule for every task: stage the task's files by path (this checkout is shared; never `git add -A`), run `bash tools/check.sh` first (it must end with `All 4 checks passed.`), and end the message with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.

---

### Task 1: Check what plans 1 and 2 delivered

**Files:** none changed.

- [ ] **Step 1: Confirm the contract row lists the files**

Run: `grep -n "GuestTag\|GuestFit\|Config/GuestView" docs/superpowers/plans/2026-11-17-guests-who-stay-00-contract.md`
Expected: at least one line naming plan 3 and these files. If there is none, stop and ask the caller.

- [ ] **Step 2: Confirm plan 1's modules exist with the contract's signatures**

Run:
```bash
ls src/shared/Config/GuestRarity.luau src/shared/Economy/GuestRoll.luau src/shared/Economy/GuestIncome.luau src/shared/Economy/GuestLine.luau
grep -n "^function GuestIncome\.\(perSecond\|weakestFirst\)\|^function GuestLine\.\(decode\|encode\|mood\)\|^function GuestRoll\.odds" src/shared/Economy/*.luau
grep -n "export type Guest" src/shared/Types.luau
```
Expected: the four files exist; each named function is found once; `export type Guest` is found. If anything is missing, plan 1 is not merged: stop.

- [ ] **Step 3: Confirm plan 2's remotes and attributes**

Run:
```bash
grep -n "MakeRoomAsk\|\"MakeRoom\"\|\"SendHome\"\|GuestNotice" src/shared/Remotes.luau
grep -n "roleNames" src/shared/Config/GuestRarity.luau
grep -n "vip" src/shared/Config/Sounds.luau || echo "no vip sound key"
grep -n "InsideGuests\|LineGuests" src/server/Services/Door.luau
test ! -f src/shared/Economy/Door.luau && echo "old Economy/Door gone"
```
Expected: the four remote names; both attribute names; `old Economy/Door gone`. Plan 2 already moved `Controllers/Guests.luau` from `Economy/Door` to `GuestLine` (one require and the `mood` call); plan 3 owns the rest of that file.

- [ ] **Step 4: Baseline**

Run: `bash tools/check.sh`
Expected: `All 4 checks passed.` (if the specs fail before you touched anything, report it and stop.)

---

### Task 2: `Config/GuestView`

**Files:**
- Create: `src/shared/Config/GuestView.luau`

- [ ] **Step 1: Write the config**

```lua
--!strict
-- What a guest looks like on screen besides its look and size (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md,
-- "Seeing who is special"): the shown role names, the spinning notes, the hover tag, the sounds and the make-room
-- panel. Size, colour and patience per rarity are in Config/GuestRarity; what a guest earns is Economy/GuestIncome.
-- Numbers marked GUESS wait for Task 14's measure and Task 15's frame-time check (plan 2026-11-17-guests-who-stay-3).

local Types = require(script.Parent.Parent.Types)

local GuestView = {}

-- One ring of spinning notes: how many, how far from the guest (studs at scale 1), how fast (radians per second;
-- negative goes the other way) and how high above the guest's waist (studs at scale 1).
export type Ring = { count: number, radius: number, speed: number, height: number }

-- The size of a standing guest at scale 1, in studs. `armSpan` is the widest look with its arms out, 4 at WidthScale 1
-- (the comment on Balance.Guests.seatWidth), which is what a seat's width is made for: a guest sits only if
-- armSpan * scale fits Balance.Guests.seatWidth. `bodyWidth` (about 2.6 across the shoulders) and `standHeight` (5.6) are
-- GUESS until Task 14 prints the real rigs' sizes; they size the box that is checked against the room's paths.
GuestView.armSpan = 4
GuestView.bodyWidth = 2.6
GuestView.standHeight = 5.6

-- The spinning notes (spec: "a small ring of 3 music notes", epic a ring and notes going the other way, legendary two
-- rings, secret the most). Plain notes until a role's own art brings its orbit parts.
GuestView.orbits = {
	rare = { { count = 3, radius = 2.4, speed = 1.4, height = 0.8 } },
	epic = {
		{ count = 4, radius = 2.8, speed = 1.6, height = 1.1 },
		{ count = 3, radius = 3.2, speed = -1.2, height = 0.2 },
	},
	legendary = {
		{ count = 5, radius = 3.0, speed = 1.8, height = 1.2 },
		{ count = 5, radius = 3.6, speed = -1.4, height = 0.3 },
	},
	secret = {
		{ count = 6, radius = 4.0, speed = 1.6, height = 1.4 },
		{ count = 6, radius = 4.8, speed = -1.2, height = 0.6 },
		{ count = 4, radius = 3.0, speed = 2.2, height = 2.0 },
	},
} :: { [Types.Rarity]: { Ring } }

-- On a phone or with low graphics: fewer notes in each ring and slower.
GuestView.orbitLow = { count = 0.5, speed = 0.6 }

-- The most notes alive at once on this client (the pool's size), and where they are drawn. GUESS: tuned in Task 15.
GuestView.orbitBudget = { notes = 90, notesSmall = 24 }
-- A guest's notes show within `near` studs of the camera and go on until `far` (two thresholds, so they do not
-- flicker at the edge).
GuestView.orbitNear = 55
GuestView.orbitFar = 65
GuestView.orbitNearSmall = 35
GuestView.orbitFarSmall = 42
GuestView.noteSize = 1.2 -- studs

-- The coloured name tag over a rare-or-better guest whose role has no art yet (studs).
GuestView.nameTagDistance = 40

-- The hover and tap tag: the smallest screen distance (px) from the pointer to a guest that counts, how often a
-- moving mouse is looked at (seconds) and how long a tapped tag stays.
GuestView.hoverRadius = 36
GuestView.hoverEvery = 0.08
GuestView.tagSeconds = 3

-- The panels: seconds after opening before Enter counts (so a double press cannot swap by accident), and seconds a
-- rare guest's "SURE?" stays armed in the guest list.
GuestView.armSeconds = 0.35
GuestView.confirmSeconds = 3

-- Config/Sounds keys played when a guest of this rarity joins the line (keys that exist after plan 2 removed `vip`: a
-- spec checks it). The ids behind them are 0 until Filip picks them by ear (CLAUDE.md: never invent an id), so the
-- lines are silent for now.
GuestView.noticeSounds = {
	rare = "notice",
	epic = "notice",
	legendary = "starDj",
	secret = "starDj",
} :: { [Types.Rarity]: string }

-- The colour of a guest's tile in a list (a key of UiKit.PAINT).
GuestView.tilePaints = {
	common = "glass",
	rare = "confirm",
	epic = "special",
	legendary = "gold",
	secret = "main",
} :: { [Types.Rarity]: string }

return GuestView
```

- [ ] **Step 2: Check it builds and is formatted**

Run: `bash tools/check.sh`
Expected: `All 4 checks passed.` (nothing uses the file yet.)

- [ ] **Step 3: Commit**

```bash
git add src/shared/Config/GuestView.luau
git commit -m "Guests who stay: Config/GuestView (orbit rings, budgets, notice sounds)" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 3: `Util/GuestView`, part 1: what to show (TDD)

**Files:**
- Create: `tests/GuestView.spec.luau`
- Create: `src/shared/Util/GuestView.luau`

- [ ] **Step 1: Write the failing specs**

```lua
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local GuestIncome = require(Shared.Economy.GuestIncome)
local GuestRarity = require(Shared.Config.GuestRarity)
local GuestView = require(Shared.Util.GuestView)
local T = require(script.Parent.TestUtil)
local Sounds = require(Shared.Config.Sounds)
local Types = require(Shared.Types)
local View = require(Shared.Config.GuestView)

local function guest(id: number, rarity: Types.Rarity, role: number, floor: number?): Types.Guest
	return { id = id, floor = floor or 1, rarity = rarity, role = role, look = 1 }
end

local function ids(list: { Types.Guest }): string
	local result = {}
	for _, one in list do
		table.insert(result, tostring(one.id))
	end
	return table.concat(result, ",")
end

return {
	["every role has a shown name and every special rarity has orbits, a sound and a tile paint"] = function()
		for _, tier in GuestRarity.tiers do
			for _, role in tier.roles do
				T.truthy(GuestRarity.roleNames[role], "name of " .. role)
			end
			T.truthy(View.tilePaints[tier.id], "paint of " .. tier.id)
			if tier.id ~= "common" then
				T.truthy(View.orbits[tier.id], "orbits of " .. tier.id)
				T.truthy(View.noticeSounds[tier.id], "sound of " .. tier.id)
			end
		end
	end,

	["every sound key this plan plays exists in Config/Sounds"] = function()
		for _, key in { "click", "knock" } do
			T.truthy(Sounds[key] ~= nil, "Sounds." .. key)
		end
		for rarity, key in View.noticeSounds do
			T.truthy(Sounds[key] ~= nil, "Sounds." .. key .. " for " .. rarity)
		end
	end,

	["drawn rarest first, then who earns more, then the lower number"] = function()
		local list = {
			guest(1, "common", 0),
			guest(2, "rare", 1),
			guest(3, "secret", 1, 5),
			guest(4, "epic", 1, 2),
			guest(5, "common", 0, 2),
		}
		T.equal(ids(GuestView.drawOrder(list)), "3,4,2,5,1")
		T.equal(ids(GuestView.drawOrder({ guest(7, "common", 0), guest(6, "common", 0) })), "6,7")
		T.equal(ids(list), "1,2,3,4,5", "the list given is not changed")
	end,

	["the budget keeps the rarest of the line and the room together"] = function()
		local inside = { guest(1, "common", 0), guest(2, "rare", 1), guest(3, "common", 0) }
		local line = { guest(4, "legendary", 1, 3), guest(5, "common", 0) }
		local two = GuestView.wanted(inside, line, 2)
		T.equal(two[4], true)
		T.equal(two[2], true)
		T.equal(two[1], nil)
		T.equal(next(GuestView.wanted(inside, line, 0)), nil)
		local all = GuestView.wanted(inside, line, 99)
		for id = 1, 5 do
			T.equal(all[id], true)
		end
	end,

	["a guest's size and look come from its rarity and its saved look"] = function()
		T.equal(GuestView.scaleOf(guest(1, "secret", 1)), GuestRarity.byId.secret.scale)
		T.equal(GuestView.scaleOf(guest(1, "common", 0)), GuestRarity.byId.common.scale)
		T.equal(GuestView.lookIndex({ id = 1, floor = 1, rarity = "common", role = 0, look = 20 }, 20), 20)
		T.equal(GuestView.lookIndex({ id = 1, floor = 1, rarity = "common", role = 0, look = 21 }, 20), 1)
	end,

	["a guest too big for the seats dances and does not sit"] = function()
		T.equal(GuestView.fitsSeat(guest(1, "common", 0), Balance.Guests.seatWidth), true)
		T.equal(GuestView.fitsSeat(guest(1, "rare", 1), Balance.Guests.seatWidth), true)
		T.equal(GuestView.fitsSeat(guest(1, "epic", 1), Balance.Guests.seatWidth), false, "arms out, 4 x 1.2 > the seat")
		T.equal(GuestView.fitsSeat(guest(1, "secret", 1), Balance.Guests.seatWidth), false)
	end,

	["the tag says rarity, role, home floor and what the guest earns"] = function()
		local legend = guest(1, "legendary", 1, 3)
		local tag = GuestView.tag(legend)
		T.equal(tag.title, "Legendary Movie Star")
		T.equal(tag.detail, "Floor 3: Laundromat")
		T.equal(tag.rate, GuestView.rateText(GuestIncome.perSecond(legend)))
		T.equal(GuestView.tag(guest(2, "common", 0)).title, "Common guest")
		T.equal(GuestView.roleName(guest(3, "epic", 3, 2)), "Football Star")
		T.equal(GuestView.roleName(guest(4, "common", 0)), "Guest")
	end,

	["a rate has no plus sign and reads in $ per second"] = function()
		T.equal(GuestView.rateText(0.3), "$0.3/s")
		T.equal(GuestView.rateText(21), "$21/s")
		T.equal(GuestView.rateText(52700), "$52.7K/s")
		T.equal(GuestView.gainText(0.6), "+$0.6/s")
		T.equal(GuestView.gainText(-2), "-$2/s")
		T.equal(GuestView.gainText(0), "+$0/s")
	end,

	["the odds line lists the rarities that can come, in order"] = function()
		T.equal(
			GuestView.oddsLine({ common = 80, rare = 15, epic = 4, legendary = 0.9, secret = 0.1 }),
			"Common 80%  ·  Rare 15%  ·  Epic 4%  ·  Legendary 0.9%  ·  Secret 0.1%"
		)
		T.equal(GuestView.oddsLine({ common = 100 }), "Common 100%")
		T.equal(GuestView.oddsLine({ common = 95, rare = 5, epic = 0 }), "Common 95%  ·  Rare 5%")
	end,

	["the swap gain is what the newcomer earns minus who goes home"] = function()
		local weak = guest(1, "common", 0)
		local strong = guest(2, "rare", 1)
		T.near(GuestView.swapGain(strong, weak), GuestIncome.perSecond(strong) - GuestIncome.perSecond(weak))
		T.truthy(GuestView.swapGain(weak, strong) < 0)
	end,

	["only rare and better guests ask twice before going home from the list"] = function()
		T.equal(GuestView.needsConfirm(guest(1, "common", 0)), false)
		T.equal(GuestView.needsConfirm(guest(1, "rare", 1)), true)
	end,

	["a notice is a line for a rare guest and nothing for a common one"] = function()
		T.equal(GuestView.noticeLine(guest(1, "epic", 1), "Filip", true), "Epic Streamer joined your line!")
		T.equal(
			GuestView.noticeLine(guest(2, "legendary", 1, 3), "Filip", false),
			"Legendary Movie Star joined Filip's line!"
		)
		T.equal(GuestView.noticeLine(guest(3, "common", 0), "Filip", true), "")
		T.equal(GuestView.noticeSound("secret"), View.noticeSounds.secret)
		T.equal(GuestView.noticeSound("common"), nil)
	end,

	["a payload from the server is checked before it is used"] = function()
		local good = GuestView.validGuest({ id = 4, floor = 2, rarity = "epic", role = 1, look = 7 })
		T.truthy(good)
		T.equal((good :: Types.Guest).look, 7)
		T.equal(GuestView.validGuest("nope"), nil)
		T.equal(GuestView.validGuest({ id = 4, floor = 2, rarity = "mythic", role = 1, look = 7 }), nil)
		T.equal(GuestView.validGuest({ id = 4, floor = 2, rarity = "epic", role = 9, look = 7 }), nil, "no such role")
		T.equal(GuestView.validGuest({ id = 4, floor = 2, rarity = "common", role = 0, look = 99 }), nil, "no such look")
		T.equal(GuestView.validGuest({ id = 4.5, floor = 2, rarity = "common", role = 0, look = 1 }), nil, "not whole")
		T.equal(GuestView.validGuest({ id = 4, floor = 99, rarity = "common", role = 0, look = 1 }), nil, "no such floor")
	end,

	["the give-up times keep their place in the line, blanks included"] = function()
		local times = GuestView.parseGiveUps("10,,12")
		T.equal(times[1], 10)
		T.equal(times[2], nil)
		T.equal(times[3], 12)
		T.equal(next(GuestView.parseGiveUps("")), nil)
	end,
}
```

- [ ] **Step 2: Run it to see it fail**

Run:
```bash
export PATH="$PATH:$HOME/.rokit/bin"; TMP=$(mktemp -d)
rojo sourcemap tagger.project.json -o "$TMP/sm.json" && lune run tools/cloud/runspecs.luau "$PWD" "$TMP/sm.json" GuestView
```
Expected: FAIL, the spec cannot load `Shared.Util.GuestView` (module not found).

- [ ] **Step 3: Write the module (part 1)**

```lua
--!strict
-- How guests look to the owner and to visitors, as rules without Studio (docs/superpowers/specs/2026-11-17-guests-who-
-- stay-design.md, "Seeing who is special"): who is drawn first within the render budget, what a tag says, the odds
-- line, a notice, the spinning notes' maths, and the check of a payload the server sent. The numbers are in
-- Config/GuestView; the screens that use this are Controllers/Guests, Controllers/GuestOrbits, UI/GuestTag and
-- UI/GuestList.

local Format = require(script.Parent.Format)
local GuestConfig = require(script.Parent.Parent.Config.Guests)
local GuestIncome = require(script.Parent.Parent.Economy.GuestIncome)
local GuestRarity = require(script.Parent.Parent.Config.GuestRarity)
local Locations = require(script.Parent.Parent.Config.Locations)
local Types = require(script.Parent.Parent.Types)
local View = require(script.Parent.Parent.Config.GuestView)

local GuestView = {}

export type Tag = { title: string, detail: string, rate: string }

local function rank(guest: Types.Guest): number
	return GuestRarity.index[guest.rarity] or 1
end

-- Rarest first; then the one that earns more; then the lower number.
local function before(a: Types.Guest, b: Types.Guest): boolean
	local rankA, rankB = rank(a), rank(b)
	if rankA ~= rankB then
		return rankA > rankB
	end
	local earnA, earnB = GuestIncome.perSecond(a), GuestIncome.perSecond(b)
	if earnA ~= earnB then
		return earnA > earnB
	end
	return a.id < b.id
end

-- A sorted copy of `guests`, the one drawn first at the front.
function GuestView.drawOrder(guests: { Types.Guest }): { Types.Guest }
	local copy = table.clone(guests)
	table.sort(copy, before)
	return copy
end

-- Which guests (by number) get drawn when only `allowed` can be: the rarest of the room and the line together.
function GuestView.wanted(inside: { Types.Guest }, line: { Types.Guest }, allowed: number): { [number]: boolean }
	local all: { Types.Guest } = {}
	for _, guest in inside do
		table.insert(all, guest)
	end
	for _, guest in line do
		table.insert(all, guest)
	end
	local picked: { [number]: boolean } = {}
	for index, guest in GuestView.drawOrder(all) do
		if index > allowed then
			break
		end
		picked[guest.id] = true
	end
	return picked
end

function GuestView.scaleOf(guest: Types.Guest): number
	return GuestRarity.byId[guest.rarity].scale
end

-- The index of the rig that dresses this guest: its saved look, counted round if there are fewer rigs.
function GuestView.lookIndex(guest: Types.Guest, rigCount: number): number
	return (guest.look - 1) % rigCount + 1
end

-- Whether a guest fits a seat `seatWidth` studs wide. A seat's width is made for the widest look with its arms out
-- (View.armSpan at scale 1), so that is what is scaled. A bigger guest dances instead of sitting.
function GuestView.fitsSeat(guest: Types.Guest, seatWidth: number): boolean
	return View.armSpan * GuestView.scaleOf(guest) <= seatWidth + 1e-6
end

-- The role's shown name; "Guest" for a common.
function GuestView.roleName(guest: Types.Guest): string
	local id = GuestRarity.byId[guest.rarity].roles[guest.role]
	if not id then
		return "Guest"
	end
	return GuestRarity.roleNames[id] or id
end

local function capital(word: string): string
	return string.upper(string.sub(word, 1, 1)) .. string.sub(word, 2)
end

local function percent(value: number): string
	local text = string.gsub(string.format("%.1f", value), "%.0$", "")
	return text .. "%"
end

-- "Epic Streamer", or "Common guest".
function GuestView.title(guest: Types.Guest): string
	if guest.rarity == "common" then
		return "Common guest"
	end
	return capital(guest.rarity) .. " " .. GuestView.roleName(guest)
end

-- "Floor 3: Laundromat".
function GuestView.floorName(guest: Types.Guest): string
	local location = Locations[guest.floor]
	if location then
		return string.format("Floor %d: %s", guest.floor, location.name)
	end
	return string.format("Floor %d", guest.floor)
end

-- "$1.9/s": what a guest earns, with no plus sign (Format.rate has one).
function GuestView.rateText(perSecond: number): string
	return (string.gsub(Format.rate(perSecond), "^%+", ""))
end

-- "+$0.6/s" or "-$2/s": what a swap changes.
function GuestView.gainText(gain: number): string
	if gain >= 0 then
		return "+" .. GuestView.rateText(gain)
	end
	return "-" .. GuestView.rateText(-gain)
end

function GuestView.tag(guest: Types.Guest): Tag
	return {
		title = GuestView.title(guest),
		detail = GuestView.floorName(guest),
		rate = GuestView.rateText(GuestIncome.perSecond(guest)),
	}
end

-- What the newcomer earns minus what the guest sent home earned (per second).
function GuestView.swapGain(newcomer: Types.Guest, goesHome: Types.Guest): number
	return GuestIncome.perSecond(newcomer) - GuestIncome.perSecond(goesHome)
end

-- Sending a rare-or-better guest home from the guest list takes a second press.
function GuestView.needsConfirm(guest: Types.Guest): boolean
	return guest.rarity ~= "common"
end

-- "Common 80%  ·  Rare 15%": the rarities with a chance above 0, in the table's order.
function GuestView.oddsLine(odds: { [Types.Rarity]: number }): string
	local parts: { string } = {}
	for _, tier in GuestRarity.tiers do
		local chance = odds[tier.id] or 0
		if chance > 0 then
			table.insert(parts, capital(tier.id) .. " " .. percent(chance))
		end
	end
	return table.concat(parts, "  ·  ")
end

-- The line for a guest who joined a line, in the rarity's colour; "" for a common (no announcement).
function GuestView.noticeLine(guest: Types.Guest, ownerName: string, mine: boolean): string
	if guest.rarity == "common" then
		return ""
	end
	local whose = if mine then "your" else ownerName .. "'s"
	return string.format("%s joined %s line!", GuestView.title(guest), whose)
end

-- The Config/Sounds key to play for it, or nil.
function GuestView.noticeSound(rarity: Types.Rarity): string?
	return View.noticeSounds[rarity]
end

local function whole(value: unknown, low: number, high: number): number?
	if type(value) ~= "number" or value % 1 ~= 0 or value < low or value > high then
		return nil
	end
	return value
end

-- A Types.Guest from a value the server sent, or nil when anything is off (a client never trusts a shape).
function GuestView.validGuest(value: unknown): Types.Guest?
	if type(value) ~= "table" then
		return nil
	end
	local raw = value :: { [string]: unknown }
	local rarity = raw.rarity
	local tier = if type(rarity) == "string" then GuestRarity.byId[rarity :: Types.Rarity] else nil
	if not tier then
		return nil
	end
	local id = whole(raw.id, 1, 1e9)
	local floor = whole(raw.floor, 1, #Locations)
	local role = whole(raw.role, 0, #tier.roles)
	local look = whole(raw.look, 1, #GuestConfig.outfits)
	if not id or not floor or not role or not look then
		return nil
	end
	if (tier.id == "common") ~= (role == 0) then
		return nil
	end
	return { id = id, floor = floor, rarity = tier.id, role = role, look = look }
end

-- The plot's "QueueGiveUp" (one server time per guest in line, empty for a guest with no patience) as a map from the
-- place in the line (1 = first) to the time; a blank has no entry.
function GuestView.parseGiveUps(text: string): { [number]: number }
	local result: { [number]: number } = {}
	local index = 0
	for entry in string.gmatch(text .. ",", "([^,]*),") do
		index += 1
		local time = tonumber(entry)
		if time then
			result[index] = time
		end
	end
	return result
end

return GuestView
```

- [ ] **Step 4: Run the specs**

Run the command of Step 2 again.
Expected: every test of `GuestView.spec` passes (the runner prints one line per spec file with a pass count and no `FAIL`). If `tag.detail` fails because `Locations[3].name` is not "Laundromat", read `Config/Locations.luau` (floor 3 is the third entry) and fix the spec, not the module.

- [ ] **Step 5: Whole check and commit**

Run: `bash tools/check.sh`
Expected: `All 4 checks passed.`

```bash
git add src/shared/Util/GuestView.luau tests/GuestView.spec.luau
git commit -m "Guests who stay: Util/GuestView, what a guest shows (draw order, tag, odds, notice, payload check)" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 4: `Util/GuestView`, part 2: the spinning notes' maths (TDD)

**Files:**
- Modify: `tests/GuestView.spec.luau` (append before the final `}`)
- Modify: `src/shared/Util/GuestView.luau` (append before `return GuestView`)

- [ ] **Step 1: Add the failing specs**

Append these entries inside the returned table of `tests/GuestView.spec.luau`:

```lua
	["a rarer guest has more notes, a common none, and a phone has fewer"] = function()
		T.equal(GuestView.orbitNotes("common", false), 0)
		local last = 0
		for _, rarity in { "rare", "epic", "legendary", "secret" } do
			local notes = GuestView.orbitNotes(rarity :: Types.Rarity, false)
			T.truthy(notes > last, rarity .. " has more than the one below")
			T.truthy(GuestView.orbitNotes(rarity :: Types.Rarity, true) < notes, rarity .. " has fewer on a phone")
			T.truthy(GuestView.orbitNotes(rarity :: Types.Rarity, true) >= 1)
			last = notes
		end
	end,

	["an epic guest has a ring going the other way, and a phone's rings are slower"] = function()
		local rings = GuestView.orbitRings("epic", false)
		T.truthy(rings[1].speed > 0)
		T.truthy(rings[2].speed < 0)
		local slow = GuestView.orbitRings("epic", true)
		T.truthy(math.abs(slow[1].speed) < math.abs(rings[1].speed))
		T.equal(#GuestView.orbitRings("common", false), 0)
	end,

	["a note is placed on its ring and moves with the time and the guest's size"] = function()
		local ring = { count = 4, radius = 2, speed = 1, height = 0.5 }
		local x, y, z = GuestView.orbitOffset(ring, 1, 0, 1)
		T.near(x, 2)
		T.near(y, 0.5)
		T.near(z, 0)
		local x2, _, z2 = GuestView.orbitOffset(ring, 2, 0, 1)
		T.near(x2, 0, 1e-9)
		T.near(z2, 2)
		local x3, y3, z3 = GuestView.orbitOffset(ring, 1, 0, 2)
		T.near(x3, 4)
		T.near(y3, 1)
		T.near(z3, 0)
		local x4, _, z4 = GuestView.orbitOffset(ring, 1, math.pi / 2, 1)
		T.near(x4, 0, 1e-9)
		T.near(z4, 2)
	end,

	["an art mesh is placed on its tilted ring, bobs and spins on its own"] = function()
		local ring = { count = 4, radius = 2, height = 1, speed = 1, tilt = 0, spin = 2, bob = 0.5 }
		local x, y, z, spin = GuestView.artOffset(ring, 1, 0, 1)
		T.near(x, 2)
		T.near(y, 1)
		T.near(z, 0)
		T.near(spin, 0)
		local _, _, _, later = GuestView.artOffset(ring, 1, 1, 1)
		T.near(later, 2)
		-- Tilted 90 degrees, the quarter turn that was on z goes up instead.
		local tilted = { count = 4, radius = 2, height = 0, speed = 1, tilt = 90, spin = 0, bob = 0 }
		local _, ty, tz = GuestView.artOffset(tilted, 2, 0, 1)
		T.near(ty, -2, 1e-9)
		T.near(tz, 0, 1e-9)
		-- Scaled with the guest.
		local bx, by = GuestView.artOffset(ring, 1, 0, 2)
		T.near(bx, 4)
		T.near(by, 2)
		-- Fewer and slower on a phone.
		local low = GuestView.lowRing(ring, true)
		T.truthy(low.count < ring.count and low.speed < ring.speed)
		T.equal(GuestView.lowRing(ring, false), ring)
	end,

	["a candidate with its own notes count uses it"] = function()
		local candidates = {
			{ rarity = "rare" :: Types.Rarity, distance = 1, notes = 7 },
			{ rarity = "rare" :: Types.Rarity, distance = 2 },
		}
		T.equal(table.concat(GuestView.pickOrbits(candidates, 7, false), ","), "1")
		T.equal(table.concat(GuestView.pickOrbits(candidates, 7 + GuestView.orbitNotes("rare", false), false), ","), "1,2")
	end,

	["the notes go to the rarest guests, then the nearest, while the budget lasts"] = function()
		local candidates = {
			{ rarity = "secret" :: Types.Rarity, distance = 40 },
			{ rarity = "rare" :: Types.Rarity, distance = 10 },
			{ rarity = "epic" :: Types.Rarity, distance = 5 },
			{ rarity = "common" :: Types.Rarity, distance = 1 },
		}
		local budget = GuestView.orbitNotes("secret", false) + GuestView.orbitNotes("epic", false)
		local picked = GuestView.pickOrbits(candidates, budget, false)
		T.equal(table.concat(picked, ","), "1,3")
		-- A guest whose notes do not fit is skipped, a smaller one still gets its own.
		local skipped = GuestView.pickOrbits(candidates, GuestView.orbitNotes("secret", false) - 1, false)
		T.equal(table.concat(skipped, ","), "3,2")
		T.equal(#GuestView.pickOrbits(candidates, 0, false), 0)
		-- Same rarity: the nearer first.
		local pair = { { rarity = "rare" :: Types.Rarity, distance = 30 }, { rarity = "rare" :: Types.Rarity, distance = 3 } }
		T.equal(GuestView.pickOrbits(pair, GuestView.orbitNotes("rare", false), false)[1], 2)
	end,
```

- [ ] **Step 2: Run to see them fail**

Run the Task 3 Step 2 command. Expected: FAIL (`orbitNotes` is not a function).

- [ ] **Step 3: Append the implementation**

Insert before `return GuestView` in `src/shared/Util/GuestView.luau`:

```lua
-- `notes`: how many pieces the guest has when its role art brings its own orbit meshes; nil: plain notes by rarity.
export type Candidate = { rarity: Types.Rarity, distance: number, notes: number? }

-- One ring of an art mesh (Config/GuestView.Ring plus the mesh's own spin, tilt in degrees, and bob in studs).
export type ArtRing = { count: number, radius: number, height: number, speed: number, tilt: number, spin: number, bob: number }

-- The rings of notes a guest of this rarity has: Config/GuestView's, or on a phone (or with low graphics) fewer in
-- each ring and slower. Nothing for a common guest.
function GuestView.orbitRings(rarity: Types.Rarity, small: boolean): { View.Ring }
	local rings = View.orbits[rarity]
	if not rings then
		return {}
	end
	if not small then
		return rings
	end
	local result: { View.Ring } = {}
	for _, ring in rings do
		table.insert(result, {
			count = math.max(1, math.floor(ring.count * View.orbitLow.count + 0.5)),
			radius = ring.radius,
			speed = ring.speed * View.orbitLow.speed,
			height = ring.height,
		})
	end
	return result
end

-- How many notes a guest of this rarity has in all.
function GuestView.orbitNotes(rarity: Types.Rarity, small: boolean): number
	local total = 0
	for _, ring in GuestView.orbitRings(rarity, small) do
		total += ring.count
	end
	return total
end

-- Where note `index` (1..ring.count) of a ring is at `time` seconds, from the guest's waist: x, y, z in studs, for a
-- guest drawn at `scale` times the normal size.
function GuestView.orbitOffset(ring: View.Ring, index: number, time: number, scale: number): (number, number, number)
	local angle = time * ring.speed + (index - 1) / ring.count * 2 * math.pi
	return math.cos(angle) * ring.radius * scale, ring.height * scale, math.sin(angle) * ring.radius * scale
end

-- Where note `index` (1..ring.count) of an art ring is at `time` seconds, from the guest's waist, for a guest at `scale`:
-- x, y, z in studs and the mesh's own spin angle in radians. The ring lies in a plane tilted `tilt` degrees about the
-- x axis, and bobs up and down by `bob` studs.
function GuestView.artOffset(ring: ArtRing, index: number, time: number, scale: number): (number, number, number, number)
	local angle = time * ring.speed + (index - 1) / ring.count * 2 * math.pi
	local flatX = math.cos(angle) * ring.radius
	local flatZ = math.sin(angle) * ring.radius
	local tilt = math.rad(ring.tilt)
	local y = ring.height - flatZ * math.sin(tilt) + math.sin(time * 2 + index) * ring.bob
	local z = flatZ * math.cos(tilt)
	return flatX * scale, y * scale, z * scale, time * ring.spin
end

-- A ring for a phone or low graphics: fewer pieces and slower (the spin too); the same ring otherwise.
function GuestView.lowRing(ring: ArtRing, small: boolean): ArtRing
	if not small then
		return ring
	end
	return {
		count = math.max(1, math.floor(ring.count * View.orbitLow.count + 0.5)),
		radius = ring.radius,
		height = ring.height,
		speed = ring.speed * View.orbitLow.speed,
		tilt = ring.tilt,
		spin = ring.spin * View.orbitLow.speed,
		bob = ring.bob,
	}
end

-- Which candidates (by place in the list) get their notes: rarest first, nearer first, while the notes fit in
-- `budget`. A guest whose notes do not fit is skipped and a smaller one may still fit. The order is the order of use.
function GuestView.pickOrbits(candidates: { Candidate }, budget: number, small: boolean): { number }
	local order: { number } = {}
	for index in candidates do
		table.insert(order, index)
	end
	table.sort(order, function(a, b)
		local rankA = GuestRarity.index[candidates[a].rarity] or 1
		local rankB = GuestRarity.index[candidates[b].rarity] or 1
		if rankA ~= rankB then
			return rankA > rankB
		end
		if candidates[a].distance ~= candidates[b].distance then
			return candidates[a].distance < candidates[b].distance
		end
		return a < b
	end)
	local picked: { number } = {}
	local left = budget
	for _, index in order do
		local notes = candidates[index].notes or GuestView.orbitNotes(candidates[index].rarity, small)
		if notes > 0 and notes <= left then
			left -= notes
			table.insert(picked, index)
		end
	end
	return picked
end
```

- [ ] **Step 4: Run the specs, then the whole check, then commit**

Run the Task 3 Step 2 command (expected: all pass), then `bash tools/check.sh` (expected `All 4 checks passed.`).

```bash
git add src/shared/Util/GuestView.luau tests/GuestView.spec.luau
git commit -m "Guests who stay: GuestView orbit maths and the notes budget" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Spike in Studio: does `Model:ScaleTo` keep an R15 guest animated?

The plan builds on `rig:ScaleTo(scale)` for the 1.2x, 1.6x and 2.2x guests. Check that first, before 7 tasks lean on it (vault, AI Pitfalls: check an API before building on it; the Roblox docs page for `Model:ScaleTo` was not re-read here, so this is the check).

**Files:** none changed.

- [ ] **Step 1: Make a test copy and open it** (never Filip's own window; the Rojo plugin of the "grow a club" place is disconnected, so a built copy is the only trustworthy place)

```bash
export PATH="$PATH:$HOME/.rokit/bin"
rojo build default.project.json -o "C:/Users/filip/AppData/Local/Temp/claude/cf639156bddfdefb/197892f3-d990-46f3-b6f5-1eaa4cc1b603/scratchpad/GuestsTest.rbxl"
```
Open it: PowerShell `Start-Process "<that path>"`. Then `list_roblox_studios` for the new studio id (each reopen gives a new one; memory: Studio MCP quirks). Never call `open_application` on Studio.

- [ ] **Step 2: Play, then run this in the Client datamodel with `execute_luau`**

It clones a built rig, scales it 2.2x, plays walk and dance and prints sizes. Wait until `ReplicatedStorage.GuestRigs` has rigs (about 10 seconds after Play starts).

```lua
local rigs = game:GetService("ReplicatedStorage"):WaitForChild("GuestRigs")
local template = rigs:GetChildren()[1]
local rig = template:Clone()
local root = rig:WaitForChild("HumanoidRootPart")
local humanoid = rig:FindFirstChildOfClass("Humanoid")
print("scale 1: extents", rig:GetExtentsSize(), "hip", humanoid.HipHeight, "root", root.Size)
rig:ScaleTo(2.2)
print("scale 2.2: extents", rig:GetExtentsSize(), "hip", humanoid.HipHeight, "root", root.Size, "GetScale", rig:GetScale())
rig.Parent = workspace
rig:PivotTo(CFrame.new(0, 40, 0))
local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
local clip = Instance.new("Animation")
clip.AnimationId = "rbxassetid://507771019" -- a dance (Config/Guests.clips)
local track = animator:LoadAnimation(clip)
track:Play()
task.wait(2)
print("playing", track.IsPlaying)
```

Expected: scale 1 extents about 5 studs tall; at 2.2 the extents are 2.2 times that and `GetScale` is 2.2. Note whether `HipHeight` changed. Take `screen_capture` with the camera pointed at (0, 40, 0) (set it with a `RenderStepped` binding, memory: a camera set in `execute_luau` is reset when it ends) and look at the dancing rig: limbs attached, no stretching, feet where the body is.

- [ ] **Step 3: Decide**

- Works: carry on. Record the measured `scale 1` extents (width, height) in this plan's Task 14 notes; they replace the `GUESS` numbers in `Config/GuestView` (`bodyWidth` 2.6, `standHeight` 5.6) in Task 14.
- Limbs detach or stretch: stop, write it in the report, and propose the fallback (server-built rigs scaled through `HumanoidDescription.HeightScale`/`WidthScale`, one set per scale: 20 looks x 4 scales is too many, so only the 13 roles' look). Do not start Task 7 until the caller decides.

No commit (nothing changed).

---

### Task 6: `GuestRigs` shares the role art with the clients

Role art is not a whole rig (contract, "Role art in Studio"): `ServerStorage > Art > guests > <role>` is a Model with a `Costume` folder of Accessories and an `Orbit` folder of MeshParts. The server only copies it, once at start, to `ReplicatedStorage.GuestArt` (a client cannot read `ServerStorage`). The client dresses a clone of the guest's look rig with the costume (Task 7) and `GuestOrbits` spins the orbit meshes (Task 8).

**Files:**
- Modify: `src/server/World/GuestRigs.luau`

- [ ] **Step 1: Add `shareArt`**

In `src/server/World/GuestRigs.luau` add `local ServerStorage = game:GetService("ServerStorage")` under the `ReplicatedStorage` line, and above `function GuestRigs.start()`:

```lua
-- Copies the role art (ServerStorage > Art > guests > <role>, plan 7 of docs/superpowers/specs/2026-11-17-guests-who-
-- stay-design.md) to ReplicatedStorage.GuestArt once, so clients can read it. Scripts in it are removed: art never runs
-- code. Nothing is made when there is no art yet; the client then falls back to the look rig, a coloured name tag and
-- plain notes (Controllers/Guests, Controllers/GuestOrbits).
local function shareArt()
	local root = ServerStorage:FindFirstChild("Art")
	local guests = if root then root:FindFirstChild("guests") else nil
	if not guests then
		return
	end
	local copy = guests:Clone()
	for _, descendant in copy:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		end
	end
	copy.Name = "GuestArt"
	copy.Parent = ReplicatedStorage
end
```

In `GuestRigs.start()` add `shareArt()` as the last line, and change the file's first comment sentence to end with: `... Clients clone them. The role art (costumes and orbit meshes) is shared once by shareArt.`

- [ ] **Step 2: Check, and verify in Studio that nothing breaks without art**

Run: `bash tools/check.sh` (expected `All 4 checks passed.`). In the Studio test copy (Task 5) after a fresh `rojo build`, Play: no warnings and `ReplicatedStorage:FindFirstChild("GuestArt")` is nil, `GuestRigs` still holds 20 rigs. To check the art path, in Edit mode of the copy create `ServerStorage > Art > guests > promoter` (a Model) with an empty `Costume` Folder and an `Orbit` Folder holding one MeshPart `O_test` (`OrbitCount` 3, `OrbitRadius` 3, `OrbitHeight` 1, `OrbitSpeed` 1); Play; expect `ReplicatedStorage.GuestArt.promoter.Orbit.O_test` in the Client. Delete the throwaway afterwards.

- [ ] **Step 3: Commit**

```bash
git add src/server/World/GuestRigs.luau
git commit -m "Guests who stay: GuestRigs shares the role art (costumes, orbit meshes) with the clients" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 7: `Controllers/Guests` reads the new attributes, dresses by look, scales, draws the rarest first

Plan 2 already moved this file from `Economy/Door` to `GuestLine` (its one require and the `mood` call); everything else here is plan 3's. Read the file first: the require block below replaces the whole block, so there is exactly one `GuestLine` require afterwards.

**Files:**
- Modify: `src/client/Controllers/Guests.luau`

- [ ] **Step 1: Header, requires and tuning**

Replace the header comment (lines 2-17) with:

```lua
-- The guests on every plot, as real Roblox characters (docs/superpowers/specs/2026-11-08-living-guests-design.md,
-- docs/superpowers/specs/2026-11-17-guests-who-stay-design.md). The server's door (Services/Door) publishes who is
-- inside and who waits as the plot's "InsideGuests" and "LineGuests" (Economy/GuestLine.encode: a guest's number, home
-- floor, rarity, role and look); this controller follows those lists. A new number in the line walks in from the
-- elevator door to its place; one that moves from the line to inside walks past the door stand to a spot on the dance
-- floor and dances; one that drops out of the line gave up and walks back to the elevator; one that drops out of
-- inside was sent home and goes the same way. The rest of the line steps up when the head goes in. Routes are in
-- Util/GuestPaths. A guest near the end of their patience ("QueueGiveUp") shows it over their head, "..." then "!",
-- and one who gives up shakes their head and stomps off, "Too slow!".
-- Guests inside dance a while, then sit a while on the floor's seats once they're bought (Balance.Guests), and a
-- guest served the soda they wished for holds the can for a while. A guest too big for the seats (Config/GuestView)
-- never sits.
--
-- A guest is dressed by its saved look (the rig of that number among the 20 the server builds at start, World/GuestRigs)
-- and, when rare or better and its role has art (ReplicatedStorage.GuestArt, copied by the server), the role's Costume
-- accessories are added to it. It is drawn at its rarity's size
-- (Config/GuestRarity) and a rare or better one is circled by notes (Controllers/GuestOrbits) and, without role art,
-- wears a coloured name tag. The rigs are anchored at the root and moved from here; an Animator plays Roblox's walk,
-- idle and dance clips (Config/Guests.clips). Only plots near the camera get guests, nearest first, within a budget
-- for the whole client (Balance.Guests: about 40 on PC, 15 on a phone or with low graphics); within a plot the rarest
-- guests are drawn first (Util/GuestView.wanted).
```

Replace the requires block (lines 19-35):

```lua
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Blockouts = require(ReplicatedStorage.Shared.Config.Blockouts)
local GuestConfig = require(ReplicatedStorage.Shared.Config.Guests)
local GuestLine = require(ReplicatedStorage.Shared.Economy.GuestLine)
local GuestPaths = require(ReplicatedStorage.Shared.Util.GuestPaths)
local GuestRarity = require(ReplicatedStorage.Shared.Config.GuestRarity)
local GuestView = require(ReplicatedStorage.Shared.Util.GuestView)
local PlotMixes = require(script.Parent.PlotMixes)
local SetTension = require(script.Parent.SetTension)
local PlotMusic = require(script.Parent.PlotMusic)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Preferences = require(script.Parent.Preferences)
local Sfx = require(script.Parent.Sfx)
local Types = require(ReplicatedStorage.Shared.Types)
local View = require(ReplicatedStorage.Shared.Config.GuestView)
local WishConfig = require(ReplicatedStorage.Shared.Config.Wishes)
```

(`GuestOrbits` is required in Task 8, `GuestFit` in Task 14.)

- [ ] **Step 2: Types and the per-plot cache**

In `type Guest` add after `id: number,`:

```lua
	data: Types.Guest, -- what the door says this guest is: home floor, rarity, role, look
	scale: number, -- its rarity's size (Config/GuestRarity)
	tag: BillboardGui?, -- the coloured name tag of a special guest without role art
	orbit: Instance?, -- the role art's Orbit folder, for Controllers/GuestOrbits
```

Replace `type PlotGuests` with:

```lua
type PlotGuests = {
	guests: { [number]: Guest },
	inside: { number }, -- the guests inside in order, for the wish bubble's "WishGuest"
	queue: { number }, -- the guests in line in order
	inQueue: { [number]: number }, -- a guest's number -> its place in the line
	isInside: { [number]: boolean },
	data: { [number]: Types.Guest }, -- a guest's number -> what the door says it is
	wanted: { [number]: boolean }, -- the guests that fit the render budget, the rarest first
	giveUp: { [number]: number }, -- place in line -> server time that guest gives up
	insideText: string, -- the attributes as they were when the lists above were made
	lineText: string,
	giveText: string,
	allowed: number, -- the budget they were made for; -1 forces a new look at the lists
	taken: { [number]: number }, -- dance spot index -> guest number
	seatsTaken: { [number]: number }, -- seat index -> guest number
	wish: string?, -- the wish that was up last frame, and the guest who wished it
	wisher: number?,
	locationId: string?,
	seen: boolean, -- false until the plot's guests have been placed once: then nobody walks in
	jumpAt: number, -- os.clock() of the last cheer jump, how high it goes and how long it lasts
	jumpHeight: number,
	jumpSeconds: number,
	bubble: TextLabel?,
	seenWishes: number?,
}
```

In `Guests.start`, the entry created in `PlotMixes.onPlot` becomes:

```lua
		plots[plot] = {
			guests = {},
			inside = {},
			queue = {},
			inQueue = {},
			isInside = {},
			data = {},
			wanted = {},
			giveUp = {},
			insideText = "",
			lineText = "",
			giveText = "",
			allowed = -1,
			taken = {},
			seatsTaken = {},
			wish = nil,
			wisher = nil,
			locationId = nil,
			seen = false,
			jumpAt = -math.huge,
			jumpHeight = JUMP_HEIGHT,
			jumpSeconds = JUMP_SECONDS,
			bubble = nil,
			seenWishes = nil,
		}
```

In `clear(entry)` add before `entry.seen = false`: `entry.allowed = -1 -- the lists are looked at again when the plot is back`.

- [ ] **Step 3: Replace `ids`, `rigFor` and `spawnGuest`**

Delete the `ids` helper (lines 113-121) and replace `rigFor` and `spawnGuest` with:

```lua
-- The Studio-only test hook (like Style's "UiTestScreen"): workspace attributes "TestInsideGuests" and "TestLineGuests"
-- stand in for the plots' own lists, so a test copy can show 40 guests the door never made. Never set in a published
-- place.
local studio = RunService:IsStudio()

local function listText(plot: Model, name: string): string
	if studio then
		local test = workspace:GetAttribute("Test" .. name)
		if typeof(test) == "string" then
			return test
		end
	end
	local value = plot:GetAttribute(name)
	return if typeof(value) == "string" then value else ""
end

-- The rig that dresses a guest: the rig of its saved look (counted round if there are fewer rigs than looks). A special
-- guest's costume is added to a clone of it in spawnGuest.
local function rigFor(data: Types.Guest): Model?
	local rigs = ReplicatedStorage:FindFirstChild("GuestRigs")
	if not rigs then
		return nil
	end
	local wanted = GuestView.lookIndex(data, #GuestConfig.outfits)
	local fallback: Model? = nil
	for _, rig in rigs:GetChildren() do
		if rig:IsA("Model") and rig:GetAttribute("Outfit") ~= nil then
			if rig:GetAttribute("Outfit") == wanted then
				return rig
			end
			fallback = fallback or rig
		end
	end
	return fallback -- a look that failed to load is stood in for by another
end

-- The art of a special guest's role (a Model with a Costume and an Orbit folder: ReplicatedStorage.GuestArt), or nil.
local function roleArt(data: Types.Guest): Instance?
	local role = GuestRarity.byId[data.rarity].roles[data.role]
	local root = ReplicatedStorage:FindFirstChild("GuestArt")
	return if role and root then root:FindFirstChild(role) else nil
end

-- Adds the role's costume pieces (Accessories) to a clone of the look rig.
local function dress(humanoid: Humanoid, art: Instance)
	local costume = art:FindFirstChild("Costume")
	if not costume then
		return
	end
	for _, piece in costume:GetChildren() do
		if piece:IsA("Accessory") then
			local accessory = piece:Clone()
			for _, part in accessory:GetDescendants() do
				if part:IsA("BasePart") then
					part.CanCollide = false
					part.CanQuery = false
					part.CanTouch = false
					part.Massless = true
				elseif part:IsA("LuaSourceContainer") then
					part:Destroy()
				end
			end
			humanoid:AddAccessory(accessory)
		end
	end
end

-- The coloured name tag over a special guest whose role has no art yet: the role's name in the rarity's colour.
local function nameTag(data: Types.Guest, head: BasePart, scale: number): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameTag"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(170, 30)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 1.3 * scale, 0)
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = View.nameTagDistance
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromEnum(Enum.Font.BuilderSansExtraBold)
	label.TextSize = 22
	label.Text = GuestView.roleName(data)
	label.TextColor3 = GuestRarity.byId[data.rarity].colour
	label.TextStrokeColor3 = Color3.fromRGB(18, 15, 43)
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	return gui
end

local function spawnGuest(data: Types.Guest, place: Place, position: Vector3, facing: Vector3): Guest?
	local template = rigFor(data)
	if not template then
		return nil
	end
	local rig = template:Clone()
	for _, child in rig:GetDescendants() do
		if child:IsA("BaseScript") then
			child:Destroy()
		end
	end
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	local root = rig:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		rig:Destroy()
		return nil
	end
	humanoid.EvaluateStateMachine = false -- moved from here, never by physics
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local art = if data.rarity ~= "common" then roleArt(data) else nil
	if art then
		dress(humanoid, art) -- before the scaling, so the costume grows with the guest
	end
	-- The root's height above the floor at normal size; a rig scaled by `scale` stands that much times `scale` high.
	local scale = GuestView.scaleOf(data)
	local lift = (humanoid.HipHeight + root.Size.Y / 2) * scale
	if scale ~= 1 then
		rig:ScaleTo(scale)
	end
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	rig.Name = "Guest" .. data.id
	rig.Parent = folder
	local head = rig:FindFirstChild("Head")
	local headPart = if head and head:IsA("BasePart") then head else nil
	local tag: BillboardGui? = nil
	if data.rarity ~= "common" and headPart and not (art and art:FindFirstChild("Costume")) then
		local made = nameTag(data, headPart, scale)
		made.Parent = rig
		tag = made
	end
	local guest: Guest = {
		id = data.id,
		data = data,
		scale = scale,
		tag = tag,
		orbit = if art then art:FindFirstChild("Orbit") else nil,
		rig = rig,
		root = root,
		head = headPart,
		lift = lift,
		walk = animator:LoadAnimation(clips.walk),
		idle = animator:LoadAnimation(clips.idle),
		sit = animator:LoadAnimation(clips.sit),
		dance = animator:LoadAnimation(clips.dances[(data.id - 1) % #clips.dances + 1]),
		playing = nil,
		place = place,
		position = position,
		facing = facing,
		route = nil,
		walked = 0,
		length = 0,
		spot = nil,
		giveUpAt = nil,
		angry = false,
		shakeUntil = 0,
		mood = nil,
		seat = nil,
		seated = false,
		soda = nil,
		sodaUntil = 0,
	}
	guest.walk.Looped = true
	guest.idle.Looped = true
	guest.dance.Looped = true
	guest.sit.Looped = true
	return guest
end
```

- [ ] **Step 4: Scale what hangs on the guest**

In `giveSoda` replace the can's size and position:

Old:
```lua
	can.Size = Vector3.new(0.7, 0.4, 0.4)
```
New:
```lua
	can.Size = Vector3.new(0.7, 0.4, 0.4) * guest.scale
```
Old:
```lua
	can.CFrame = hand.CFrame * CFrame.new(0, -0.35, -0.1) * CFrame.Angles(0, 0, math.pi / 2)
```
New:
```lua
	can.CFrame = hand.CFrame * CFrame.new(0, -0.35 * guest.scale, -0.1 * guest.scale) * CFrame.Angles(0, 0, math.pi / 2)
```

In `wishBubble` change `Vector3.new(0, 2.4, 0)` to `Vector3.new(0, 2.4 * guest.scale, 0)`; in `moodBubbles` change `Vector3.new(0, 2.2, 0)` to `Vector3.new(0, 2.2 * guest.scale, 0)`.

- [ ] **Step 5: Replace `follow` (and add `refreshLists`, `release`)**

Replace the whole `follow` function (the comment above it stays) with:

```lua
-- Looks at the plot's lists again only when their text changed (or the budget did): decoding is not free, and the
-- text is the same on most frames (vault: Script Performance, no work on unchanged values).
local function refreshLists(plot: Model, entry: PlotGuests, allowed: number)
	local insideText = listText(plot, "InsideGuests")
	local lineText = listText(plot, "LineGuests")
	if insideText ~= entry.insideText or lineText ~= entry.lineText or allowed ~= entry.allowed then
		entry.insideText, entry.lineText, entry.allowed = insideText, lineText, allowed
		local insideList = GuestLine.decode(insideText)
		local lineList = GuestLine.decode(lineText)
		entry.wanted = GuestView.wanted(insideList, lineList, allowed)
		entry.data, entry.queue, entry.inside, entry.inQueue, entry.isInside = {}, {}, {}, {}, {}
		for index, guest in lineList do
			entry.data[guest.id] = guest
			entry.queue[index] = guest.id
			entry.inQueue[guest.id] = index
		end
		for index, guest in insideList do
			entry.data[guest.id] = guest
			entry.inside[index] = guest.id
			entry.isInside[guest.id] = true
		end
	end
	local giveText = listText(plot, "QueueGiveUp")
	if giveText ~= entry.giveText then
		entry.giveText = giveText
		entry.giveUp = GuestView.parseGiveUps(giveText)
	end
end

-- Lets go of the dance spot and the seat a guest held.
local function release(entry: PlotGuests, guest: Guest)
	if guest.spot then
		entry.taken[guest.spot] = nil
		guest.spot = nil
	end
	if guest.seat then
		entry.seatsTaken[guest.seat] = nil
		guest.seat = nil
		guest.seated = false
	end
end

-- Brings the plot's guests in line with the door's lists: who arrives, who goes in, who leaves.
local function follow(
	plot: Model,
	entry: PlotGuests,
	blockout: any,
	door: GuestPaths.Door,
	allowed: number,
	seats: { CFrame }
)
	local entrance: Vector3 = blockout.guests.entrance
	local spots: { Vector3 } = blockout.guests.spots
	refreshLists(plot, entry, allowed)
	local queue, inside, data, wanted = entry.queue, entry.inside, entry.data, entry.wanted

	-- Who moved on: in through the door, or out to the elevator. A guest the render budget no longer has room for (a
	-- rarer one came) just goes, without a walk.
	for id, guest in entry.guests do
		local listed = entry.inQueue[id] ~= nil or entry.isInside[id] == true
		if listed and not wanted[id] then
			release(entry, guest)
			remove(guest)
			entry.guests[id] = nil
		elseif guest.place == "queue" and entry.isInside[id] then
			local spot = freeSpot(entry, spots, id)
			if spot then
				guest.place = "inside"
				guest.spot = spot
				walkTo(guest, GuestPaths.letIn(door, guest.position, spots[spot]))
			end
		elseif guest.place ~= "leaving" and not listed then
			release(entry, guest)
			if guest.place == "queue" then
				guest.angry = true
				guest.shakeUntil = os.clock() + SHAKE_SECONDS
			end
			local route = if guest.place == "queue"
				then GuestPaths.walkOut(entrance, guest.position)
				else GuestPaths.home(entrance, door, guest.position)
			guest.place = "leaving"
			walkTo(guest, route)
		end
	end

	-- Who's new: the line walks in from the elevator; guests already inside when the plot comes into view are simply
	-- there. Only guests inside the budget are drawn.
	local drawn = 0
	for _, guest in entry.guests do
		if guest.place ~= "leaving" then
			drawn += 1
		end
	end
	for index, id in queue do
		if not entry.guests[id] and wanted[id] and drawn < allowed then
			local spot = GuestPaths.queueSpot(door, index)
			local guest = spawnGuest(data[id], "queue", if entry.seen then entrance else spot, Vector3.zAxis)
			if guest then
				entry.guests[id] = guest
				drawn += 1
				if entry.seen then
					walkTo(guest, GuestPaths.arrive(entrance, door, index))
				end
			end
		end
	end
	for _, id in inside do
		if not entry.guests[id] and wanted[id] and drawn < allowed then
			local spot = freeSpot(entry, spots, id)
			if spot then
				local guest = spawnGuest(data[id], "inside", spots[spot], Vector3.zAxis)
				if guest then
					guest.spot = spot
					entry.guests[id] = guest
					drawn += 1
					-- A knock at the door when a guest arrives where you are (not for the crowd already there).
					if entry.seen and PlotMusic.listening() == plot then
						Sfx.play("knock")
					end
				end
			end
		end
	end

	-- The line steps up when its head goes in or gives up.
	for index, id in queue do
		local guest = entry.guests[id]
		if guest then
			guest.giveUpAt = entry.giveUp[index]
		end
		local spot = GuestPaths.queueSpot(door, index)
		if guest and guest.place == "queue" and not guest.route and flat(guest.position, spot) > SETTLE then
			walkTo(guest, { guest.position, spot })
		end
	end
	-- Dancers take a seat in their turn, and get up again when it's over (all clients agree: the turn comes from the
	-- server's clock and the guest's number, and seats go to the lowest numbers first). A guest too big for a seat
	-- (Config/GuestView) keeps dancing.
	local canSit = #seats > 0
	local serverNow = workspace:GetServerTimeNow()
	local cycle = Balance.Guests.danceSeconds + Balance.Guests.sitSeconds
	for _, id in inside do
		local guest = entry.guests[id]
		if not guest or guest.place ~= "inside" or guest.route then
			continue
		end
		local fits = GuestView.fitsSeat(guest.data, Balance.Guests.seatWidth)
		local turn = canSit and fits and (serverNow + id * 17.3) % cycle >= Balance.Guests.danceSeconds
		if guest.seat and not turn then
			entry.seatsTaken[guest.seat] = nil
			guest.seat = nil
			guest.seated = false
			if guest.spot then
				walkTo(guest, { guest.position, spots[guest.spot] })
			end
		elseif turn and not guest.seat then
			for index, seat in seats do
				if not entry.seatsTaken[index] then
					entry.seatsTaken[index] = id
					guest.seat = index
					local facing = Vector3.new(seat.LookVector.X, 0, seat.LookVector.Z).Unit
					local front = Vector3.new(seat.X, guest.position.Y, seat.Z) + facing * SEAT_STEP
					walkTo(guest, { guest.position, front })
					break
				end
			end
		end
	end
	entry.seen = true
end
```

- [ ] **Step 6: Scale the walk pace and the sitting height, and replace `moodOf`'s door rules**

In `move`:

Old:
```lua
				play(guest, guest.walk, WALK_CLIP_SPEED * (if guest.angry then STOMP else 1))
```
New (a bigger guest's stride is longer, so the clip runs slower for the same studs per second):
```lua
				play(guest, guest.walk, WALK_CLIP_SPEED / guest.scale * (if guest.angry then STOMP else 1))
```
Old:
```lua
			base = seat.Position + Vector3.new(0, SIT_LIFT + guest.root.Size.Y / 2, 0)
```
New:
```lua
			base = seat.Position + Vector3.new(0, SIT_LIFT * guest.scale + guest.root.Size.Y / 2, 0)
```
`moodOf` already calls `GuestLine.mood` (plan 2 changed that one line); leave it.

- [ ] **Step 7: Check the file compiles and read it once**

Run: `bash tools/check.sh`
Expected: `All 4 checks passed.` If Selene reports an unused variable (`Players` is still used by `bubbleParent`), fix it. Then `grep -n "DoorRules\|QueueIds\|InsideIds\|\bids(" src/client/Controllers/Guests.luau`: expected no match except the header comment's mention of the old names, which Step 1 removed (so no match at all).

- [ ] **Step 8: Studio check (test copy): guests dressed by look, sized, in budget order**

Build a fresh copy (Task 5 Step 1 command), open it, Play. In the Client datamodel with `execute_luau`:

```lua
local parts = {}
local roles = { 0, 4, 3, 3, 3 }
for id = 1, 12 do
	local rarity = 1
	if id == 12 then rarity = 5 elseif id == 9 then rarity = 4 elseif id == 6 then rarity = 3 elseif id % 4 == 0 then rarity = 2 end
	local role = if rarity == 1 then 0 else (id % roles[rarity]) + 1
	table.insert(parts, string.format("%d.1.%d.%d.%d", id, rarity, role, (id - 1) % 20 + 1))
end
workspace:SetAttribute("TestInsideGuests", table.concat(parts, ","))
```
Expected within 2 seconds, with the camera on the club's dance floor (walk the character there with the elevator, or use `character_navigation`): 12 guests dressed in different looks, guest 12 more than twice as tall as a common one, guests 6, 9 and 12 with a coloured role name over their head ("Streamer"/"Rapper"..., "Movie Star"..., "Alien"...), the common ones none. Then `workspace:SetAttribute("TestInsideGuests", nil)`: they leave. Then check the phone budget: Settings, low graphics on, set the test attribute again with 30 guests (change `1, 12` to `1, 30` and add ids with rarity 5 at 28..30): count the guest rigs `#workspace.LocalGuests:GetChildren()` is 15 and the three secret guests (28..30) are among them: `workspace.LocalGuests:FindFirstChild("Guest30") ~= nil`. Take `screen_capture` of both.
Note: `Door` still republishes the real attributes every 0.25 s, but the test attribute wins in `listText`, so nothing fights it.

- [ ] **Step 9: Commit**

```bash
git add src/client/Controllers/Guests.luau
git commit -m "Guests who stay: Controllers/Guests reads InsideGuests/LineGuests, dresses by look, scales by rarity, draws the rarest first" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 8: `Controllers/GuestOrbits`, pooled spinning art meshes and notes

**Files:**
- Create: `src/client/Controllers/GuestOrbits.luau`
- Modify: `src/client/Controllers/Guests.luau`

- [ ] **Step 1: Write the controller**

A role's art brings its own orbit meshes (contract, "Role art in Studio": a `ReplicatedStorage.GuestArt.<role>.Orbit` folder of MeshParts with the attributes `OrbitCount`, `OrbitRadius`, `OrbitHeight`, `OrbitSpeed`, `OrbitTilt`, `OrbitSpin`, `OrbitBob`). This controller spins those when the guest's role has them and falls back to plain notes (the kit's music icon) for every special guest without.

```lua
--!strict
-- The things that spin round a rare-or-better guest (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md, "The
-- looks": more and wilder the rarer they are). Client only. A guest whose role art has an Orbit folder gets those meshes
-- spun by their own numbers; any other special guest gets plain notes.
--
-- Built to cost nothing when nobody needs it (vault: Script Performance, VFX Performance Budgets and Culling):
--   - one shared step, called once a frame by Controllers/Guests with the special guests it moved; it returns at once
--     when there are none and nothing is alive (the idle gate);
--   - only guests on screen and near the camera get pieces, with two distances (`near` to start, `far` to stop) so they
--     do not flicker at the edge, the rarest first, then the nearest (Util/GuestView.pickOrbits);
--   - pools with a cap (Config/GuestView.orbitBudget); nothing is cloned or destroyed per guest;
--   - on a phone or with low graphics fewer, slower pieces and a smaller cap and distance;
--   - the slot lists are made once per rarity or art folder, and all pieces move in one BulkMoveTo.
-- A plain note is an invisible anchored part with a BillboardGui showing the kit's music icon in the rarity's colour.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GuestRarity = require(ReplicatedStorage.Shared.Config.GuestRarity)
local GuestView = require(ReplicatedStorage.Shared.Util.GuestView)
local Types = require(ReplicatedStorage.Shared.Types)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)
local View = require(ReplicatedStorage.Shared.Config.GuestView)

local GuestOrbits = {}

-- A special guest to circle this frame: `key` tells it apart from frame to frame (its rig), `position` is its waist,
-- `orbit` the role art's Orbit folder if it has one.
export type Target = { key: Instance, position: Vector3, rarity: Types.Rarity, scale: number, orbit: Instance? }

-- One place a piece goes: an art mesh (`template`) or a plain note (nil), on a ring, as number `index` of it.
type Slot = { template: BasePart?, ring: GuestView.ArtRing, index: number }
type Piece = { part: BasePart, template: BasePart? }
type ArtEntry = { template: BasePart, ring: GuestView.ArtRing }

local folder: Folder? = nil
local notePool: { BasePart } = {}
local meshPool: { [BasePart]: { BasePart } } = {}
local made = 0 -- pieces ever made, never more than the cap
local used: { [Instance]: { Piece } } = {} -- a guest's rig -> its pieces
local lit: { [Instance]: boolean } = {} -- whose pieces were showing last frame
local slotCache: { [string]: { Slot } } = {}
local artCache: { [Instance]: { ArtEntry } } = {}
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}
local candidates: { GuestView.Candidate } = {}
local chosen: { Target } = {}
local chosenSlots: { { Slot } } = {}

local function newNote(): BasePart
	local part = Instance.new("Part")
	part.Name = "Note"
	part.Size = Vector3.one * 0.2
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	local gui = Instance.new("BillboardGui")
	gui.Name = "Gui"
	gui.Size = UDim2.fromScale(View.noteSize, View.noteSize)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = View.orbitFar * 1.2
	gui.Parent = part
	local image = Instance.new("ImageLabel")
	image.Name = "Image"
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Image = UiKit.ICONS.music
	image.ScaleType = Enum.ScaleType.Fit
	image.Parent = gui
	return part
end

local function newMesh(template: BasePart): BasePart
	local mesh = template:Clone()
	for _, descendant in mesh:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		end
	end
	mesh.Anchored = true
	mesh.CanCollide = false
	mesh.CanQuery = false
	mesh.CanTouch = false
	mesh.CastShadow = false
	return mesh
end

-- A free piece for a slot (`colour` tints a plain note), or nil when the cap is reached.
local function take(template: BasePart?, colour: Color3): BasePart?
	local pool = if template then meshPool[template] else notePool
	local found = if pool then table.remove(pool) else nil
	if not found then
		if made >= View.orbitBudget.notes then
			return nil
		end
		made += 1
		found = if template then newMesh(template) else newNote()
	end
	local piece = found :: BasePart
	if not template then
		((piece:FindFirstChild("Gui") :: BillboardGui):FindFirstChild("Image") :: ImageLabel).ImageColor3 = colour
	end
	piece.Parent = folder
	return piece
end

local function give(pieces: { Piece }, count: number)
	for _ = 1, count do
		local piece = table.remove(pieces)
		if piece then
			piece.part.Parent = nil
			if piece.template then
				local pool = meshPool[piece.template]
				if not pool then
					pool = {}
					meshPool[piece.template] = pool
				end
				table.insert(pool :: { BasePart }, piece.part)
			else
				table.insert(notePool, piece.part)
			end
		end
	end
end

local function attribute(object: Instance, name: string, default: number): number
	local value = object:GetAttribute(name)
	return if typeof(value) == "number" then value else default
end

-- The rings of a role's Orbit folder (read once: art does not change while playing).
local function artRings(orbit: Instance): { ArtEntry }
	local found = artCache[orbit]
	if found then
		return found
	end
	local list: { ArtEntry } = {}
	for _, child in orbit:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(list, {
				template = child,
				ring = {
					count = math.max(1, math.floor(attribute(child, "OrbitCount", 1))),
					radius = attribute(child, "OrbitRadius", 3),
					height = attribute(child, "OrbitHeight", 1),
					speed = attribute(child, "OrbitSpeed", 1),
					tilt = attribute(child, "OrbitTilt", 0),
					spin = attribute(child, "OrbitSpin", 0),
					bob = attribute(child, "OrbitBob", 0),
				},
			})
		end
	end
	artCache[orbit] = list
	return list
end

-- The places for a guest's pieces, made once per art folder (or per rarity for plain notes) and detail.
local function slotsFor(target: Target, small: boolean): { Slot }
	local id = if target.orbit then target.orbit:GetFullName() else target.rarity
	local key = id .. (if small then "/small" else "/full")
	local found = slotCache[key]
	if found then
		return found
	end
	local slots: { Slot } = {}
	local art = if target.orbit then artRings(target.orbit) else {}
	if #art > 0 then
		for _, entry in art do
			local ring = GuestView.lowRing(entry.ring, small)
			for index = 1, ring.count do
				table.insert(slots, { template = entry.template, ring = ring, index = index })
			end
		end
	else
		for _, ring in GuestView.orbitRings(target.rarity, small) do
			local plain: GuestView.ArtRing = {
				count = ring.count,
				radius = ring.radius,
				height = ring.height,
				speed = ring.speed,
				tilt = 0,
				spin = 0,
				bob = 0,
			}
			for index = 1, ring.count do
				table.insert(slots, { template = nil, ring = plain, index = index })
			end
		end
	end
	slotCache[key] = slots
	return slots
end

-- Whether a point is on screen, with a margin so pieces can swing in from the edge.
local function onScreen(camera: Camera, position: Vector3): boolean
	local point = camera:WorldToViewportPoint(position)
	local size = camera.ViewportSize
	local margin = size.Y * 0.1
	return point.Z > 0 and point.X > -margin and point.X < size.X + margin and point.Y > -margin and point.Y < size.Y + margin
end

-- One frame: gives pieces to the special guests in `targets` that are near and on screen (within the budget), takes
-- them from the ones that are not, and moves them all. `small`: a phone or low graphics.
function GuestOrbits.step(targets: { Target }, camera: Camera, small: boolean)
	-- The idle gate: nobody to circle and nothing alive means nothing to do.
	if #targets == 0 and next(used) == nil then
		return
	end
	local eye = camera.CFrame.Position
	local near = if small then View.orbitNearSmall else View.orbitNear
	local far = if small then View.orbitFarSmall else View.orbitFar
	table.clear(candidates)
	table.clear(chosen)
	table.clear(chosenSlots)
	for _, target in targets do
		local distance = (target.position - eye).Magnitude
		if distance <= (if lit[target.key] then far else near) and onScreen(camera, target.position) then
			local slots = slotsFor(target, small)
			table.insert(candidates, { rarity = target.rarity, distance = distance, notes = #slots })
			table.insert(chosen, target)
			table.insert(chosenSlots, slots)
		end
	end
	local budget = if small then View.orbitBudget.notesSmall else View.orbitBudget.notes
	local picked = GuestView.pickOrbits(candidates, budget, small)

	table.clear(lit)
	table.clear(moveParts)
	table.clear(moveFrames)
	local now = os.clock()
	for _, index in picked do
		local target = chosen[index]
		local slots = chosenSlots[index]
		local pieces = used[target.key] or {}
		used[target.key] = pieces
		lit[target.key] = true
		if #pieces > #slots then
			give(pieces, #pieces - #slots)
		end
		local colour = GuestRarity.byId[target.rarity].colour
		for place, slot in slots do
			local piece = pieces[place]
			if piece and piece.template ~= slot.template then
				-- A different kind of piece than this place needs now: only the last can be handed back in order, so
				-- everything from here on is rebuilt.
				give(pieces, #pieces - place + 1)
				piece = nil
			end
			if not piece then
				local part = take(slot.template, colour)
				if not part then
					break
				end
				piece = { part = part, template = slot.template }
				pieces[place] = piece
			end
			local dx, dy, dz, spin = GuestView.artOffset(slot.ring, slot.index, now, target.scale)
			table.insert(moveParts, piece.part)
			table.insert(
				moveFrames,
				CFrame.new(target.position.X + dx, target.position.Y + dy, target.position.Z + dz)
					* CFrame.Angles(0, spin, 0)
			)
		end
	end
	-- Guests that lost their pieces (gone, too far, off screen, or not in the budget) hand them back to the pools.
	for key, pieces in used do
		if not lit[key] then
			give(pieces, #pieces)
			used[key] = nil
		end
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function GuestOrbits.start()
	local holder = Instance.new("Folder")
	holder.Name = "LocalOrbits"
	holder.Parent = workspace
	folder = holder
end

return GuestOrbits
```

- [ ] **Step 2: Wire it into `Guests`**

In `Controllers/Guests.luau`: add `local GuestOrbits = require(script.Parent.GuestOrbits)` to the requires (alphabetical, after `GuestLine`). In `Guests.start()`, after `clips = {...}` add `GuestOrbits.start()`.

In `move`, add the parameter `targets: { GuestOrbits.Target }` after `frames`, and at the very end of the per-guest loop body (after `frames[#frames + 1] = ...`) add:

```lua
		if guest.data.rarity ~= "common" then
			table.insert(targets, {
				key = guest.rig,
				position = frames[#frames].Position,
				rarity = guest.data.rarity,
				scale = guest.scale,
				orbit = guest.orbit,
			})
		end
```

In `Guests.start`'s frame loop: declare `local targets: { GuestOrbits.Target } = {}` next to `roots` and `frames`; pass it to `move(plot, entry, blockout, dt, seats, roots, frames, targets)`; and after the `BulkMoveTo` block add:

```lua
		GuestOrbits.step(targets, camera, small)
```

`small` is defined earlier in the same frame function (`local small = mobile or Preferences.lowGraphics()`); it lives in the `for _, seen in inView` scope's parent, so it is visible there. The `targets` table is created each frame: that is one empty table, and only guests that are rare or better are added; if the frame-time check (Task 15) shows garbage, hoist it to module level and `table.clear` it.

- [ ] **Step 3: Check**

Run: `bash tools/check.sh`. Expected: `All 4 checks passed.`

- [ ] **Step 4: Studio check: notes, pool and idle gate**

Fresh copy, Play, the Task 7 Step 8 test attribute with 12 guests. Expected: guests 4, 6, 9 and 12 (rare, epic, legendary, secret by that script) circled by notes in their colour; a secret guest has the most. Read `#workspace.LocalOrbits:GetChildren()` (Client) while looking at them: the sum of the notes of the guests on screen. Turn the camera away: the number drops to 0 within a frame (notes returned to the pool, `Parent = nil`, so `GetChildren` is empty). Set the attribute to nil: no errors in the console. Idle gate: in the Client run `game:GetService("RunService").RenderStepped:Wait()` with no special guests and confirm with the MicroProfiler/`debug.profilebegin` is not needed; reading the code path is enough, the first `if` returns before touching the camera.
Take two `screen_capture`s (close up of the secret guest; the room).

- [ ] **Step 5: Commit**

```bash
git add src/client/Controllers/GuestOrbits.luau src/client/Controllers/Guests.luau
git commit -m "Guests who stay: GuestOrbits, pooled spinning notes round rare-and-up guests" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 9: The tag on hover or tap (`UI/GuestTag`, `Guests.pick`)

**Files:**
- Modify: `src/client/Controllers/Guests.luau`
- Create: `src/client/UI/GuestTag.luau`

- [ ] **Step 1: Let the controller find the guest under a screen point**

In `Controllers/Guests.luau`, before `function Guests.start()` add:

```lua
-- The guest that a point on the screen (viewport px, the camera's own) is on, if any: for the hover and tap tag
-- (UI/GuestTag). A guest counts when the point is within its body's size on screen, but never less than `radius` px,
-- so a far guest can still be hit. Guests leaving do not count.
export type Picked = { data: Types.Guest, head: BasePart, scale: number }

function Guests.pick(x: number, y: number, radius: number): Picked?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local pixelsPerStud = camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
	local best: Picked? = nil
	local bestDistance = math.huge
	for _, entry in plots do
		for _, guest in entry.guests do
			local head = guest.head
			if guest.place == "leaving" or not head then
				continue
			end
			local point, onScreen = camera:WorldToViewportPoint(guest.root.Position)
			if onScreen then
				local reach = math.max(radius, View.standHeight * guest.scale / 2 * pixelsPerStud / point.Z)
				local distance = (Vector2.new(point.X, point.Y) - Vector2.new(x, y)).Magnitude
				if distance <= reach and distance < bestDistance then
					bestDistance = distance
					best = { data = guest.data, head = head, scale = guest.scale }
				end
			end
		end
	end
	return best
end
```

- [ ] **Step 2: Write the tag**

```lua
--!strict
-- The small tag over a guest on hover (mouse) or tap (touch): rarity and role, home floor, and what it earns per second
-- (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md, "Seeing who is special"). It works for everyone, so a
-- visitor sees the same tags on the owner's guests. Gamepad has no pointer: the guest list (UI/GuestList) shows the
-- same lines there.
--
-- Under every panel (DisplayOrder -1, like the guests' bubbles: roblox-ui skill), through Style. The per-frame follow
-- runs only while the tag shows (vault: Script Performance, idle gate). Started by UI/GuestList.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local GuestRarity = require(ReplicatedStorage.Shared.Config.GuestRarity)
local GuestView = require(ReplicatedStorage.Shared.Util.GuestView)
local Guests = require(script.Parent.Parent.Controllers.Guests)
local Style = require(script.Parent.Style)
local View = require(ReplicatedStorage.Shared.Config.GuestView)

local GuestTag = {}

-- Design px (Style.canvas).
local WIDTH = 360
local HEIGHT = 124
local EDGE = 8
local ABOVE = 1.2 -- studs over the head where the tag's bottom edge sits (times the guest's size)

local panel: Frame
local titleLabel: TextLabel
local detailLabel: TextLabel
local rateLabel: TextLabel
local shown: Guests.Picked? = nil
local hideAt = math.huge -- os.clock() when a tapped tag goes; math.huge while a hovered one stays
local follow: RBXScriptConnection? = nil
local held = false -- a panel is open: no tags
local lastLook = 0

local function hide()
	panel.Visible = false
	shown = nil
	if follow then
		follow:Disconnect()
		follow = nil
	end
end

-- Puts the tag over the guest, kept on the screen.
local function place()
	local picked = shown
	local camera = workspace.CurrentCamera
	if not picked or not camera or not picked.head.Parent or os.clock() > hideAt then
		hide()
		return
	end
	local point, onScreen = camera:WorldToViewportPoint(picked.head.Position + Vector3.new(0, ABOVE * picked.scale, 0))
	if not onScreen then
		hide()
		return
	end
	local scale = Style.scale()
	local width = camera.ViewportSize.X / scale
	local x = math.clamp(point.X / scale, WIDTH / 2 + EDGE, math.max(width - WIDTH / 2 - EDGE, WIDTH / 2 + EDGE))
	local y = math.max(point.Y / scale, HEIGHT + EDGE)
	panel.Position = UDim2.fromOffset(x, y)
end

local function show(picked: Guests.Picked, until_: number)
	local tag = GuestView.tag(picked.data)
	local colour = GuestRarity.byId[picked.data.rarity].colour
	titleLabel.Text = tag.title
	titleLabel.TextColor3 = colour
	detailLabel.Text = tag.detail
	rateLabel.Text = "Earns " .. tag.rate
	Style.outline(panel, colour)
	hideAt = until_
	shown = picked
	panel.Visible = true
	place()
	if not follow then
		follow = RunService.RenderStepped:Connect(place)
	end
end

local function look(at: Vector2, radius: number, until_: number)
	local picked = Guests.pick(at.X, at.Y, radius)
	if picked and not held then
		show(picked, until_)
	elseif shown then
		hide()
	end
end

-- While a panel is open (UI/GuestList) there are no tags.
function GuestTag.hold(on: boolean)
	held = on
	if on and shown then
		hide()
	end
end

function GuestTag.start()
	local gui = Style.screen("GuestTag")
	gui.IgnoreGuiInset = true -- positions are the camera's viewport px, which count the top bar
	gui.DisplayOrder = -1
	local canvas = Style.canvas(gui)
	panel = Style.panel(canvas, "Back", UDim2.fromOffset(WIDTH, HEIGHT), UDim2.new(), Vector2.new(0.5, 1))
	panel.Visible = false
	local function line(name: string, y: number, size: number, colour: Color3, font: Font): TextLabel
		local label = Style.label(panel, name, "", UDim2.new(1, -32, 0, size + 6), UDim2.fromOffset(16, y), colour, font)
		label.TextScaled = false
		label.TextSize = size
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextTruncate = Enum.TextTruncate.AtEnd
		return label
	end
	titleLabel = line("Title", 12, 26, Style.TEXT, Style.BODY_BOLD)
	detailLabel = line("Detail", 50, 20, Style.MUTED, Style.BODY)
	rateLabel = line("Rate", 80, 26, Style.GOLD, Style.FONT)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Mouse: a tag while the pointer is on a guest and not on a panel.
	UserInputService.InputChanged:Connect(function(input, processed)
		if input.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		local now = os.clock()
		if now - lastLook < View.hoverEvery then
			return
		end
		lastLook = now
		if processed then
			if shown then
				hide()
			end
			return
		end
		look(UserInputService:GetMouseLocation(), View.hoverRadius, math.huge)
	end)
	-- Touch: a tap on a guest shows the tag for a few seconds; a tap elsewhere hides it. A touch position counts from
	-- under the top bar; the camera's viewport points count the bar, so it is added back.
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.UserInputType ~= Enum.UserInputType.Touch or processed then
			return
		end
		local at = Vector2.new(input.Position.X, input.Position.Y) + GuiService:GetGuiInset()
		look(at, View.hoverRadius * 1.5, os.clock() + View.tagSeconds)
	end)
end

return GuestTag
```

Note for the implementer: `until_` is used because `until` is a Luau keyword.

- [ ] **Step 3: Check**

Run: `bash tools/check.sh` (expected `All 4 checks passed.`). `GuestTag.start` is not called yet (Task 11 starts it from `GuestList.start`), so the check only proves it compiles and lints.

- [ ] **Step 4: Commit** (the Studio check is in Task 11 Step 8, when it is started)

```bash
git add src/client/Controllers/Guests.luau src/client/UI/GuestTag.luau
git commit -m "Guests who stay: GuestTag, hover and tap tag, and Guests.pick" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 10: A third row "Guests" on the front desk panel, and the G key

The panel grows from 164 to 222 px tall at scale 1 (a third row of 50 px and its 8 px gap), which is 44% of a 375 px phone's height at the smallest scale 0.75 (v2's target was 33%; look at it, Task 13). The "Let in" and "Collect" rows are prompts (E and F); this row is not: it opens the guest list by tap, click, key G or, on a gamepad, Select.

**Files:**
- Modify: `src/client/UI/FrontDeskHud.luau`

- [ ] **Step 1: Requires and constants**

Add to the requires: `local ContextActionService = game:GetService("ContextActionService")` after `local Players...` (keep the list alphabetical: it goes first), and `local GuestList = require(script.Parent.GuestList)` after `local Format...`.

Change `local HEIGHT = 164` to:
```lua
local HEIGHT = 222 -- the plaque's half, three rows of 50 and their gaps (the third row, "Guests", opens the guest list)
```
Add below `local ACTION_SIZE = 20`:
```lua
local GUESTS_PAD = Enum.KeyCode.ButtonSelect -- the gamepad button that opens the guest list (X and Y are Let in and Collect)
```

- [ ] **Step 2: Pull the tile and the key chip out of `makeRow`**

Add above `makeRow` (these are the two blocks of `makeRow` unchanged, so the third row can use them):

```lua
-- The icon tile on the left of a row, like the DJ board's (05-dj-board.png). Returns the tile, its gradient, its paint
-- and its icon.
local function makeTile(
	surface: Frame,
	icon: string,
	paint: { top: Color3, bottom: Color3 }
): (Frame, UIGradient, ColorSequence, ImageLabel)
	local tile = Instance.new("Frame")
	tile.Name = "Tile"
	tile.AnchorPoint = Vector2.new(0, 0.5)
	tile.Position = UDim2.new(0, 8, 0.5, 0)
	tile.Size = UDim2.fromOffset(TILE, TILE)
	tile.BackgroundColor3 = Color3.new(1, 1, 1)
	tile.BorderSizePixel = 0
	tile.Parent = surface
	Style.corner(tile, UDim.new(0, 10))
	Style.stroke(tile, Style.OUTLINE_COLOUR)
	local tilePaint = ColorSequence.new(paint.top, paint.bottom)
	local tileGradient = Instance.new("UIGradient")
	tileGradient.Rotation = 90
	tileGradient.Color = tilePaint
	tileGradient.Parent = tile
	local image = Style.icon(tile, "Icon", icon, UDim2.fromScale(0.68, 0.68), UDim2.fromScale(0.5, 0.5))
	Style.graphic(tile)
	return tile, tileGradient, tilePaint, image
end

-- The key chip on the right of a row: a white tile with a dark letter, like the "B" on the Shop button (01-hud.png),
-- or the gamepad button's picture. Returns the chip, its outline, its pulse scale, the letter and the picture.
local function makeChip(surface: Frame): (Frame, UIStroke, UIScale, TextLabel, ImageLabel)
	local chip = Instance.new("Frame")
	chip.Name = "Chip"
	chip.AnchorPoint = Vector2.new(1, 0.5)
	chip.Position = UDim2.new(1, -8, 0.5, 0)
	chip.Size = UDim2.fromOffset(CHIP, CHIP)
	chip.BackgroundColor3 = Style.TEXT
	chip.BorderSizePixel = 0
	chip.Parent = surface
	Style.corner(chip, UDim.new(0, 8))
	local chipStroke = Style.stroke(chip, Style.OUTLINE_COLOUR)
	local chipScale = Instance.new("UIScale")
	chipScale.Parent = chip
	local key = Style.label(chip, "Key", "", UDim2.fromScale(1, 1), UDim2.new(), UiKit.INK, Style.FONT)
	key.TextScaled = false
	key.TextSize = UiKit.DETAIL_SIZE
	local keyOutline = key:FindFirstChild("TextOutline")
	if keyOutline then
		keyOutline:Destroy() -- a dark letter on a light tile needs none
	end
	local glyph = Instance.new("ImageLabel")
	glyph.Name = "Glyph"
	glyph.BackgroundTransparency = 1
	glyph.Size = UDim2.fromScale(1, 1)
	glyph.ScaleType = Enum.ScaleType.Fit
	glyph.Visible = false
	glyph.Parent = chip
	Style.graphic(chip)
	return chip, chipStroke, chipScale, key, glyph
end
```

In `makeRow`, replace the whole tile block (from `-- The icon tile on the left, like the DJ board's (05-dj-board.png).` through `Style.graphic(tile)`) with:

```lua
	local tile, tileGradient, tilePaint, image = makeTile(surface, icon, paint)
```
and replace the whole chip block (from `-- The key chip on the right: a white tile...` through the `Style.graphic(chip)` that follows the glyph) with:

```lua
	local chip, chipStroke, chipScale, key, glyph = makeChip(surface)
```
Leave the rest of `makeRow` as it is (the `action`/`detail` lines, the FULL tag, the `row` table, the hold handlers).

- [ ] **Step 3: Check that the refactor changed nothing**

Run: `bash tools/check.sh` (expected `All 4 checks passed.`). `UI/GuestList` does not exist yet, so the require added in Step 1 fails the Rojo build's type check only at runtime: create the file stub first if the checker complains: `src/client/UI/GuestList.luau` with `--!strict` and a `local GuestList = {}; function GuestList.start() end; function GuestList.open() end; function GuestList.close() end; function GuestList.isOpen(): boolean return false end; return GuestList` (Task 11 replaces it). Commit only after Task 11 if the stub is needed; otherwise commit now.

- [ ] **Step 4: Add the Guests row**

Add the type and state next to `local rows: { Row } = {}`:

```lua
type GuestsRow = {
	button: TextButton,
	detail: TextLabel,
	chip: Frame,
	chipStroke: UIStroke,
	key: TextLabel,
	glyph: ImageLabel,
}
local guestsRow: GuestsRow? = nil
```

Add below `makeRow` (before `fitScreen`):

```lua
-- The chip of the Guests row: "G" on a keyboard, the gamepad button's picture on a pad, nothing on a touch screen.
local function updateGuestsChip()
	local row = guestsRow
	if not row then
		return
	end
	local input = UserInputService.PreferredInput
	local pad = input == Enum.PreferredInput.Gamepad
	row.chip.Visible = input ~= Enum.PreferredInput.Touch
	row.chip.BackgroundTransparency = if pad then 1 else 0
	row.glyph.Visible = pad
	row.key.Visible = not pad
	row.chipStroke.Enabled = not pad
	if pad then
		row.glyph.Image = UserInputService:GetImageForKeyCode(GUESTS_PAD)
	end
end

-- The third row: how many guests are inside, and a tap, a click or the G key opens the guest list. It is not a
-- prompt, so it is always lit.
local function makeGuestsRow(panel: Frame, y: number): GuestsRow
	local button = Style.button(panel, "Guests", "", UDim2.new(1, -PAD * 2, 0, ROW_HEIGHT), UDim2.fromOffset(PAD, y))
	local lock = button:FindFirstChild("Lock", true)
	if lock then
		lock:Destroy()
	end
	local surface = button:FindFirstChild("Surface") :: Frame
	makeTile(surface, "star", UiKit.PAINT.gold)
	local action = line(
		surface,
		"Action",
		ACTION_SIZE,
		UDim2.fromOffset(TEXT_LEFT, 4),
		UDim.new(1, -(TEXT_LEFT + CHIP_SPACE)),
		Style.TEXT,
		Style.FONT
	)
	action.Text = "Guests"
	local detail = line(
		surface,
		"Detail",
		DETAIL_SIZE,
		UDim2.fromOffset(TEXT_LEFT, 27),
		UDim.new(1, -(TEXT_LEFT + CHIP_SPACE)),
		Style.MUTED,
		Style.BODY
	)
	local chip, chipStroke, _, key, glyph = makeChip(surface)
	key.Text = "G"
	button.Activated:Connect(function()
		GuestList.open()
	end)
	return { button = button, detail = detail, chip = chip, chipStroke = chipStroke, key = key, glyph = glyph }
end

-- The G key (and the gamepad's Select) opens and closes the guest list while the panel shows, that is, within reach of
-- the desk.
local function onGuestsKey(_name: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if GuestList.isOpen() then
		GuestList.close()
	else
		GuestList.open()
	end
	return Enum.ContextActionResult.Sink
end
```

In `build()`, after the second `table.insert(rows, makeRow(... "Collect" ...))` add:

```lua
	guestsRow = makeGuestsRow(panel, FIRST_ROW + (ROW_HEIGHT + ROW_GAP) * 2)
	updateGuestsChip()
```

In `show(on)`: inside `if on then` add `ContextActionService:BindAction("OpenGuestList", onGuestsKey, false, Enum.KeyCode.G, GUESTS_PAD)` after `visible = on` handling, and in the `else` branch `ContextActionService:UnbindAction("OpenGuestList")`. (Binding the same name twice replaces the first, and `show` only acts when `on ~= visible`.)

In `update(plot)` after the line `rows[2].detail.Text = Format.money(cash)` add:

```lua
	local row = guestsRow
	if row then
		row.detail.Text = string.format("%d of %d inside", number(plot, "Guests"), number(plot, "Capacity"))
	end
```

In `FrontDeskHud.start()`: first line becomes `GuestList.start()` (before `build()`), and the `PreferredInput` handler gets `updateGuestsChip()` added inside it, after the loop.

Update the file's header comment: after "...turns the collect row pink-orange with a FULL tag." add "A third row, Guests, is a plain button (tap, click, G, or Select on a gamepad): it shows how many guests are inside and opens the guest list (UI/GuestList)."

- [ ] **Step 5: Check and commit**

Run: `bash tools/check.sh` (expected `All 4 checks passed.`).

```bash
git add src/client/UI/FrontDeskHud.luau
git commit -m "Guests who stay: a third row, Guests, on the front desk panel (G key)" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```
(If Step 3 needed the stub, add `src/client/UI/GuestList.luau` to this commit and say so in the message.)

---

### Task 11: `UI/GuestList`, part 1: shared pieces, the guest list panel, the notices

**Files:**
- Create (or replace the stub): `src/client/UI/GuestList.luau`

- [ ] **Step 1: Write the module's first half**

The module has two screens (`GuestList`, `MakeRoom`; Task 12 adds the second), built the way `UI/DjBoard` builds its list panel: `Style.screen`, `Style.canvas`, `Style.panel(..., true)`, a title plaque, `Style.list` and `Style.listRow`, `Style.fit` and `Style.onResize` for the height. Rows are rebuilt when the plot's `InsideGuests` text changes, only while a panel is open (no per-frame work at all).

```lua
--!strict
-- The guest list and the make-room panel (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md, "The loop"
-- steps 3 and 7), and the rare-guest announcements.
--   - Guest list: every guest inside, the rarest first, each with its rarity, role, home floor and $/s and a SEND HOME
--     button (a rare-or-better guest asks twice: the button turns into SURE?), and the odds at the door. Opened from
--     the front desk panel's Guests row or the G key (UI/FrontDeskHud).
--   - Make-room panel (Task 12): opens when the server says the club is full and the owner pressed E (the remote
--     "MakeRoomAsk"): the newcomer on top, the owner's guests weakest first with what a swap changes, the weakest
--     highlighted; SEND HOME lets the newcomer in, TURN AWAY sends the newcomer off.
--   - Notices: a line in the rarity's colour and a sound when a rare-or-better guest joins a line ("GuestNotice").
-- Every number the player sees comes from Util/GuestView; every action only asks the server (the server decides:
-- Services/Door checks the owner, that the guest exists, and the rate).
-- Built through Style (the roblox-ui skill): checked by UI/UiChecker at four screen sizes. Mouse, touch, keyboard and
-- gamepad all work (see the make-room section for keys).

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local GuestIncome = require(ReplicatedStorage.Shared.Economy.GuestIncome)
local GuestLine = require(ReplicatedStorage.Shared.Economy.GuestLine)
local GuestRarity = require(ReplicatedStorage.Shared.Config.GuestRarity)
local GuestRoll = require(ReplicatedStorage.Shared.Economy.GuestRoll)
local GuestTag = require(script.Parent.GuestTag)
local GuestView = require(ReplicatedStorage.Shared.Util.GuestView)
local Hud = require(script.Parent.Hud)
local OwnPlot = require(script.Parent.Parent.Controllers.OwnPlot)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sfx = require(script.Parent.Parent.Controllers.Sfx)
local Style = require(script.Parent.Style)
local Types = require(ReplicatedStorage.Shared.Types)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)
local View = require(ReplicatedStorage.Shared.Config.GuestView)

local GuestList = {}

-- Design px (Style.canvas), laid out like UI/DjBoard's panel.
local PANEL_WIDTH = 1160
local PAD = UiKit.PANEL_PAD
local SUBTITLE_TOP = 40
local LIST_TOP = 104
local BOTTOM = 28
local SEND_WIDTH = 230 -- SEND HOME, SURE?
local FEW_BOTTOM = 28

type Shell = {
	gui: ScreenGui,
	panel: Frame,
	list: ScrollingFrame,
	fit: UIScale,
	listTop: number,
	bottom: number,
	count: number, -- the rows the list holds now
}

local listShell: Shell
local listLine: TextLabel
local listEmpty: TextLabel
local previewing = false -- UI/UiChecker fills both panels with sample guests (GuestList.preview)

local function plotText(plot: Model, name: string): string
	local value = plot:GetAttribute(name)
	return if typeof(value) == "string" then value else ""
end

local function plotNumber(plot: Model, name: string): number
	local value = plot:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

-- The guests inside the owner's club now (or the sample guests while UI/UiChecker previews).
local function insideNow(): { Types.Guest }
	if previewing then
		return GuestList.sampleInside()
	end
	local plot = OwnPlot.get()
	return if plot then GuestLine.decode(plotText(plot, "InsideGuests")) else {}
end

-- A list panel's height follows its rows (as in UI/DjBoard), and it sits under the HUD.
local function layout(shell: Shell)
	local count = shell.count
	local content = count * UiKit.ROW_HEIGHT
		+ math.max(count - 1, 0) * UiKit.ROW_GAP
		+ Style.OUTLINE * 2
		+ UiKit.ROW_SHADOW
		+ 2
	local room = Style.designSize().Y
	local height = math.min(shell.listTop + content + shell.bottom, (room - Style.panelTop() - 24) / shell.fit.Scale)
	height = math.max(height, shell.listTop + UiKit.ROW_HEIGHT + shell.bottom)
	shell.panel.Size = UDim2.fromOffset(PANEL_WIDTH, height)
	shell.panel.Position = UDim2.new(0.5, 0, 0, Style.panelTop() + height * shell.fit.Scale / 2)
end

-- A screen with a big panel, a title plaque, a close button and a list under `listTop`.
local function makeShell(name: string, title: string, titleWidth: number, listTop: number, bottom: number): Shell
	local gui = Style.screen(name)
	gui.Enabled = false
	gui.DisplayOrder = 10 -- like the DJ board: over the HUD, under nothing the player opens on top
	local canvas = Style.canvas(gui)
	local panel =
		Style.panel(canvas, "Panel", UDim2.fromOffset(PANEL_WIDTH, 400), UDim2.new(), Vector2.new(0.5, 0.5), true)
	Style.title(panel, title, titleWidth)
	local list = Style.list(
		panel,
		"List",
		UDim2.fromOffset(PAD - 4, listTop),
		UDim2.new(0, PANEL_WIDTH - 2 * PAD + 14, 1, -(listTop + bottom))
	)
	local fit = Style.fit(panel, PANEL_WIDTH + 40, math.huge)
	local shell: Shell = { gui = gui, panel = panel, list = list, fit = fit, listTop = listTop, bottom = bottom, count = 0 }
	Style.onResize(function()
		layout(shell)
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return shell
end

local function clearRows(list: ScrollingFrame)
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

-- One guest as a list row (Style.listRow, like the shop's): tile, the title in the rarity's colour, the home floor,
-- what it earns in the price pill, and a SEND HOME button. A special guest's row has the rarity's outline.
local function addRow(list: Instance, guest: Types.Guest, order: number, extra: string?): Style.ListRow
	local tier = GuestRarity.byId[guest.rarity]
	local tag = GuestView.tag(guest)
	local parts = Style.listRow(
		list,
		"Guest" .. guest.id,
		order,
		tag.title,
		if extra then tag.detail .. "  ·  " .. extra else tag.detail,
		"person",
		View.tilePaints[guest.rarity]
	)
	parts.title.TextColor3 = tier.colour
	-- The pill is 156 px wide: "$52.7K/s" at 20 px fits beside the coin.
	parts.amount.TextSize = 20
	parts.amount.Text = tag.rate
	Style.setAffordable(parts.amount, true)
	Style.rowButtonWidth(parts, SEND_WIDTH)
	parts.buy.Text = "SEND HOME"
	Style.setKind(parts.buy, "neutral")
	if guest.rarity ~= "common" then
		Style.outline(parts.row, tier.colour)
	end
	return parts
end

-- A "SEND HOME" button back to rest after a press that was not followed through.
local function rest(button: TextButton)
	if button.Parent then
		button.Text = "SEND HOME"
		Style.setKind(button, "neutral")
	end
end

-- Sends a guest home from the list: a rare-or-better guest asks twice (the button turns into SURE? for a few seconds).
local armedUntil: { [number]: number } = {}

local function pressSendHome(guest: Types.Guest, button: TextButton)
	if GuestView.needsConfirm(guest) and (armedUntil[guest.id] or 0) < os.clock() then
		armedUntil[guest.id] = os.clock() + View.confirmSeconds
		button.Text = "SURE?"
		Style.setKind(button, "danger")
		task.delay(View.confirmSeconds, function()
			if (armedUntil[guest.id] or 0) <= os.clock() then
				rest(button)
			end
		end)
		return
	end
	armedUntil[guest.id] = nil
	Sfx.play("click")
	button.Text = "..."
	Style.setKind(button, "disabled")
	Remotes.event("SendHome"):FireServer(guest.id)
	-- If the server says no (it rate-limits), the row stays; give the button back after a moment.
	task.delay(2, function()
		rest(button)
	end)
end

-- The odds line and the count under the title: "7 of 10 inside  ·  At the door: Common 80%  ·  Rare 15%  ·  ...".
local function summaryText(count: number): string
	local plot = OwnPlot.get()
	local capacity = if plot then plotNumber(plot, "Capacity") else count
	local floor = if plot then PlotSpace.floorNumber(PlotSpace.locationId(plot)) else nil
	local inside = string.format("%d of %d inside", count, math.max(capacity, count))
	-- The control group of the stranger test (every guest common) sees no odds line (contract: "RarityOn", plan 6).
	if plot and plot:GetAttribute("RarityOn") == false then
		return inside
	end
	local luck = if plot and plotNumber(plot, "BoostLuck") > 1 then plotNumber(plot, "BoostLuck") else 1
	local odds = GuestRoll.odds(floor or 1, luck)
	return string.format("%s  ·  At the door: %s", inside, GuestView.oddsLine(odds))
end

local function fillList()
	local inside = insideNow()
	clearRows(listShell.list)
	for order, guest in GuestView.drawOrder(inside) do
		local parts = addRow(listShell.list, guest, order)
		parts.buy.Activated:Connect(function()
			pressSendHome(guest, parts.buy)
		end)
	end
	listShell.count = #inside
	listEmpty.Visible = #inside == 0
	listLine.Text = summaryText(#inside)
	layout(listShell)
end

function GuestList.isOpen(): boolean
	return listShell ~= nil and listShell.gui.Enabled
end

function GuestList.open()
	if GuestList.isOpen() then
		return
	end
	GuestList.closeMakeRoom()
	GuestTag.hold(true)
	listShell.gui.Enabled = true
	fillList()
end

function GuestList.close()
	if listShell.gui.Enabled then
		listShell.gui.Enabled = false
		GuestTag.hold(false)
	end
end

-- Stand-ins for UI/UiChecker, so the panels are checked full of rows: one guest of every rarity and a dozen commons,
-- so the list also scrolls.
function GuestList.sampleInside(): { Types.Guest }
	local list: { Types.Guest } = {}
	local id = 0
	for _, tier in GuestRarity.tiers do
		id += 1
		table.insert(list, { id = id, floor = 1, rarity = tier.id, role = if tier.id == "common" then 0 else 1, look = id })
	end
	for _ = 1, 12 do
		id += 1
		table.insert(list, { id = id, floor = 1, rarity = "common", role = 0, look = (id - 1) % 20 + 1 })
	end
	return list
end

-- The notices: a rare-or-better guest joined a line (the server sends legendary and secret to everyone).
local function onNotice(payload: unknown)
	if type(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	if data.kind ~= "joined" then
		return
	end
	local guest = GuestView.validGuest(data.guest)
	if not guest then
		return
	end
	local owner = data.owner
	local isPlayer = typeof(owner) == "Instance" and owner:IsA("Player")
	local mine = isPlayer and owner == Players.LocalPlayer
	local name = if isPlayer then (owner :: Player).DisplayName else "someone"
	local text = GuestView.noticeLine(guest, name, mine)
	if text == "" then
		return
	end
	Hud.float(text, GuestRarity.byId[guest.rarity].colour)
	local sound = GuestView.noticeSound(guest.rarity)
	if sound then
		Sfx.play(sound)
	end
end

-- Task 12 fills these in; declared here so `open` can close the make-room panel.
function GuestList.closeMakeRoom() end

function GuestList.start()
	GuestTag.start()
	listShell = makeShell("GuestList", "GUESTS", 276, LIST_TOP, BOTTOM)
	Style.closeButton(listShell.panel).Activated:Connect(GuestList.close)
	listLine = Style.subtitle(listShell.panel, "")
	listLine.Position = UDim2.fromOffset(PAD, SUBTITLE_TOP)
	listLine.Size = UDim2.new(1, -2 * PAD - UiKit.CLOSE_SIZE, 0, 48)
	listLine.TextSize = UiKit.DETAIL_SIZE
	listEmpty = Style.label(
		listShell.panel,
		"Empty",
		"Nobody inside yet. Let guests in at the front desk.",
		UDim2.new(1, -2 * PAD, 0, 40),
		UDim2.fromOffset(PAD, LIST_TOP + 24),
		Style.MUTED,
		Style.BODY
	)
	listEmpty.TextScaled = false
	listEmpty.TextSize = UiKit.CAPTION
	listEmpty.Visible = false

	Remotes.event("GuestNotice").OnClientEvent:Connect(onNotice)
	task.spawn(function()
		local plot = OwnPlot.wait()
		for _, name in { "InsideGuests", "Capacity", "BoostLuck", "RarityOn" } do
			plot:GetAttributeChangedSignal(name):Connect(function()
				if GuestList.isOpen() then
					fillList()
				end
			end)
		end
	end)
end

return GuestList
```

Implementer notes: `GuestList.closeMakeRoom` is replaced in Task 12 (delete the empty definition then); `GuestIncome`, `UserInputService`, `ContextActionService`, `GuiService` and `FEW_BOTTOM` are used in Task 12, so Selene will flag them as unused until then: that is expected, do not delete them, and do not commit this task with Selene errors: add `-- selene: allow(unused_variable)` lines for exactly those names until Task 12, or do both tasks before the first commit if that is simpler. `listLine.TextSize`, the empty-state label and `Style.subtitle` follow `UI/DjBoard`'s use of the same builders.

- [ ] **Step 2: Check**

Run: `bash tools/check.sh` (expected `All 4 checks passed.`).

- [ ] **Step 3: Studio check: the list, by mouse**

Fresh copy, Play; `execute_luau` in the Client with the Task 7 Step 8 attribute (12 test guests; they are test data for the client, so SEND HOME will ask the server for ids that are not its guests: expect the server to refuse silently; that is the guard working, read the Server console for the refusal line and note it). Open the list with the real front desk: walk to the desk (about 2 s for the prompt UI, memory), the FRONT DESK panel shows three rows; click Guests (or press G). Expected: the panel opens, the secret guest first with a pink outline, the odds line under the title, the commons last, scrolling works, close button closes. `screen_capture` it. Press SEND HOME on a rare row: it reads SURE?, then reverts after 3 s.

- [ ] **Step 4: Commit** (together with Task 12 if Selene needed the allow-lines)

```bash
git add src/client/UI/GuestList.luau
git commit -m "Guests who stay: UI/GuestList, the guest list with odds, and the rare-guest notices" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 12: `UI/GuestList`, part 2: the make-room panel

Keys of the make-room panel: Up and Down move the highlight, Enter sends the highlighted guest home (only after `View.armSeconds`, so a double press of the opening key cannot swap by accident), Backspace or gamepad B closes the panel (the newcomer stays in line). E is not a key of the panel: the desk's Let in prompt is on E and would fire again. The gamepad's D-pad moves the selection and A presses it (Roblox's own GUI selection; `Style.select` shows its ring). Touch and mouse: the buttons.

**Files:**
- Modify: `src/client/UI/GuestList.luau`

- [ ] **Step 1: Add the panel**

Replace the empty `function GuestList.closeMakeRoom() end` with the following, and add the call in `start` shown after it. All of it goes above `function GuestList.start()`.

```lua
-- The make-room panel -------------------------------------------------------------------------------------------

local NEWCOMER_TOP = 96
local CAPTION_TOP = NEWCOMER_TOP + UiKit.ROW_HEIGHT + 8
local ROOM_LIST_TOP = CAPTION_TOP + 34
local ROOM_BOTTOM = UiKit.BUTTON_HEIGHT + 40 -- the TURN AWAY button and its gaps

local roomShell: Shell
local roomRow: Frame? = nil -- the newcomer's row
local newcomer: Types.Guest? = nil -- who is at the door
local rowButtons: { TextButton } = {} -- SEND HOME of each row, weakest first
local rowGuests: { Types.Guest } = {}
local highlight = 1
local openedAt = 0
local roomPending = false -- a choice was sent; ignore presses until the panel is closed

local function isRoomOpen(): boolean
	return roomShell ~= nil and roomShell.gui.Enabled
end

-- Scrolls the list so the highlighted row shows.
local function reveal(button: GuiObject)
	local row = button.Parent
	if not row or not row:IsA("GuiObject") then
		return
	end
	local list = roomShell.list
	local top = row.AbsolutePosition.Y - list.AbsolutePosition.Y + list.CanvasPosition.Y
	local bottom = top + row.AbsoluteSize.Y
	local window = list.AbsoluteWindowSize.Y
	if top < list.CanvasPosition.Y then
		list.CanvasPosition = Vector2.new(0, top)
	elseif bottom > list.CanvasPosition.Y + window then
		list.CanvasPosition = Vector2.new(0, bottom - window)
	end
end

local function setHighlight(index: number)
	if #rowButtons == 0 then
		return
	end
	highlight = math.clamp(index, 1, #rowButtons)
	for place, button in rowButtons do
		Style.select(button, place == highlight)
		Style.setKind(button, if place == 1 then "primary" else "neutral")
	end
	reveal(rowButtons[highlight])
end

local function closeRoom()
	if isRoomOpen() then
		roomShell.gui.Enabled = false
		GuestTag.hold(false)
		ContextActionService:UnbindAction("MakeRoomKeys")
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(roomShell.gui) then
			GuiService.SelectedObject = nil
		end
	end
	newcomer = nil
end

-- Lets the newcomer in and sends `guest` home (nil: turn the newcomer away, sendHomeId 0): the server decides.
local function choose(guest: Types.Guest?)
	local who = newcomer
	if roomPending or not who then
		return
	end
	roomPending = true
	Sfx.play("click")
	-- (newcomerId, sendHomeId): the server drops the answer if the first in line is no longer this newcomer.
	Remotes.event("MakeRoom"):FireServer(who.id, if guest then guest.id else 0)
	closeRoom()
end

local function confirm()
	if os.clock() - openedAt < View.armSeconds or #rowGuests == 0 then
		return -- too soon after opening, or nobody to send home (Enter never turns the newcomer away)
	end
	choose(rowGuests[highlight])
end

-- The newcomer on top (a row without a button), your guests below, weakest first, each with what a swap changes.
local function fillRoom()
	local inside = insideNow() -- the sample guests while UI/UiChecker previews
	local who = newcomer
	if not who then
		return
	end
	if roomRow then
		roomRow:Destroy()
		roomRow = nil
	end
	local top = addRow(roomShell.panel, who, 1, "at the door")
	top.row.Position = UDim2.fromOffset(PAD, NEWCOMER_TOP)
	top.row.Size = UDim2.new(1, -2 * PAD, 0, UiKit.ROW_HEIGHT)
	top.buy.Visible = false
	top.price.Position = UDim2.new(1, -UiKit.ROW_RIGHT, 0.5, 0)
	roomRow = top.row

	clearRows(roomShell.list)
	table.clear(rowButtons)
	table.clear(rowGuests)
	for order, guest in GuestIncome.weakestFirst(inside) do
		local gain = GuestView.gainText(GuestView.swapGain(who, guest))
		local parts = addRow(roomShell.list, guest, order, "swap " .. gain .. if order == 1 then "  ·  weakest" else "")
		table.insert(rowButtons, parts.buy)
		table.insert(rowGuests, guest)
		parts.buy.SelectionGained:Connect(function()
			highlight = order
		end)
		parts.buy.Activated:Connect(function()
			choose(guest)
		end)
	end
	roomShell.count = #inside
	layout(roomShell)
	setHighlight(math.min(highlight, math.max(#rowButtons, 1)))
end

local function onRoomKey(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.Up then
		setHighlight(highlight - 1)
	elseif key == Enum.KeyCode.Down then
		setHighlight(highlight + 1)
	elseif key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter then
		confirm()
	elseif key == Enum.KeyCode.Backspace or key == Enum.KeyCode.ButtonB then
		closeRoom()
	else
		return Enum.ContextActionResult.Pass
	end
	return Enum.ContextActionResult.Sink
end

local function openRoom(who: Types.Guest)
	GuestList.close()
	newcomer = who
	roomPending = false
	if not isRoomOpen() then
		openedAt = os.clock()
		highlight = 1
		GuestTag.hold(true)
		roomShell.gui.Enabled = true
		ContextActionService:BindActionAtPriority(
			"MakeRoomKeys",
			onRoomKey,
			false,
			Enum.ContextActionPriority.High.Value,
			Enum.KeyCode.Up,
			Enum.KeyCode.Down,
			Enum.KeyCode.Return,
			Enum.KeyCode.KeypadEnter,
			Enum.KeyCode.Backspace,
			Enum.KeyCode.ButtonB
		)
	end
	fillRoom()
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad and rowButtons[highlight] then
		GuiService.SelectedObject = rowButtons[highlight]
	end
end

-- The panel follows the door: it closes when the newcomer is no longer first in line or the club has room again,
-- and its rows follow who is inside.
local function followDoor(plot: Model)
	if not isRoomOpen() or not newcomer or previewing then
		return
	end
	local line = GuestLine.decode(plotText(plot, "LineGuests"))
	local full = plotNumber(plot, "Guests") >= plotNumber(plot, "Capacity")
	if not line[1] or line[1].id ~= newcomer.id or not full then
		closeRoom()
		return
	end
	fillRoom()
end

function GuestList.closeMakeRoom()
	closeRoom()
end

local function buildRoom()
	roomShell = makeShell("MakeRoom", "MAKE ROOM", 300, ROOM_LIST_TOP, ROOM_BOTTOM)
	Style.closeButton(roomShell.panel).Activated:Connect(closeRoom)
	local line = Style.subtitle(roomShell.panel, "The club is full. Send one guest home to let the newcomer in.")
	line.Position = UDim2.fromOffset(PAD, SUBTITLE_TOP)
	line.Size = UDim2.new(1, -2 * PAD - UiKit.CLOSE_SIZE, 0, 48)
	line.TextSize = UiKit.DETAIL_SIZE
	local caption = Style.label(
		roomShell.panel,
		"Caption",
		"YOUR GUESTS, WEAKEST FIRST",
		UDim2.new(1, -2 * PAD, 0, 26),
		UDim2.fromOffset(PAD, CAPTION_TOP),
		Style.MUTED,
		Style.BODY_BOLD
	)
	caption.TextScaled = false
	caption.TextSize = UiKit.CAPTION
	caption.TextXAlignment = Enum.TextXAlignment.Left
	local away = Style.button(
		roomShell.panel,
		"TurnAway",
		"TURN AWAY",
		UDim2.fromOffset(300, UiKit.BUTTON_HEIGHT),
		UDim2.new(0.5, 0, 1, -FEW_BOTTOM),
		"danger"
	)
	away.AnchorPoint = Vector2.new(0.5, 1)
	away.Activated:Connect(function()
		choose(nil)
	end)
end

-- Fills both panels with sample guests, for UI/UiChecker (and a screenshot): opens nothing.
function GuestList.preview(on: boolean)
	previewing = on
	if on then
		newcomer = { id = 99, floor = 3, rarity = "legendary", role = 1, look = 3 }
		fillList()
		fillRoom()
	else
		newcomer = nil
		clearRows(listShell.list)
		clearRows(roomShell.list)
		listShell.count = 0
		roomShell.count = 0
		if roomRow then
			roomRow:Destroy()
			roomRow = nil
		end
	end
end
```

In `GuestList.start()` add, after `Remotes.event("GuestNotice")...`:

```lua
	buildRoom()
	Remotes.event("MakeRoomAsk").OnClientEvent:Connect(function(payload: unknown)
		local who = GuestView.validGuest(payload)
		if who then
			openRoom(who)
		end
	end)
```
and, inside the existing `task.spawn` after `OwnPlot.wait()`, a second watcher for the door:

```lua
		for _, name in { "LineGuests", "InsideGuests", "Guests", "Capacity" } do
			plot:GetAttributeChangedSignal(name):Connect(function()
				followDoor(plot)
			end)
		end
```

- [ ] **Step 2: Check**

Run: `bash tools/check.sh` (expected `All 4 checks passed.`; remove the Task 11 `selene: allow` lines now that the names are used).

- [ ] **Step 3: Studio check: the whole flow against the real server (plan 2)**

Fresh copy built from the branch with plan 2 merged; Play. Get a full club with a guest at the door: use the Studio-only dev shortcut if plan 2 left one (`grep -n "Guests\|Door" src/server/Services/DevTools.luau`) or wait with an owned floor until the queue has a guest while `Guests >= Capacity` (set `Capacity` low by not buying items on the Frat Club: its minimum is 3). Then press E at the desk with the camera on it. Expected, by mouse: the panel opens, the newcomer on top in its rarity colour, your guests below weakest first, the first highlighted green with a white ring and "weakest", `swap +$…` on every row; click SEND HOME on the first row: the panel closes, the newcomer is in, that guest walks to the elevator. Again: press Enter on the keyboard (`user_keyboard_input`, key Return, after 0.5 s) to swap the highlighted one; Down moves the ring; Backspace closes. TURN AWAY: the first in line leaves angry ("Too slow!"), nobody is sent home. The panel closes by itself when a bouncer lets the newcomer in or the line changes. Touch: Studio's device emulator cannot be driven by the MCP; mark touch as not checked.

Read the Output for errors (`get_console_output`). Take `screen_capture` of the panel on the laptop size.

- [ ] **Step 4: Commit**

```bash
git add src/client/UI/GuestList.luau
git commit -m "Guests who stay: the make-room panel (newcomer, guests weakest first, swap, turn away)" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 13: Register both screens with the UI checker and run it at four sizes

**Needs the contract row's `UI/UiChecker.luau` line (it is there).**

**Files:**
- Modify: `src/client/UI/UiChecker.luau`

- [ ] **Step 1: Two lines in the checker**

Add `local GuestList = require(script.Parent.GuestList)` after `local FrontDeskHud = ...`. Change the screens list:

Append `"GuestList", "MakeRoom"` to the end of `GUIS` (today it is `{ "Hud", "Shop", "Goals", "Settings", "Dialogue", "TrackShop", "DjBoard", "Decks", "Set" }`). If plan 5 already added `"WelcomeBack"`, leave it where it is: that name is plan 5's, not this plan's.

In `report()`, directly after `Shop.open()` add `GuestList.preview(true)` and directly after `Shop.close()` add `GuestList.preview(false)`. Both panels' frames are named `Panel`, which `MODAL` already treats as a screen-covering panel.

- [ ] **Step 2: Check**

Run: `bash tools/check.sh` (expected `All 4 checks passed.`).

- [ ] **Step 3: Run the checker**

Fresh copy, Play; in the Client: `game.Players.LocalPlayer:SetAttribute("UiCheck", os.clock())`. Read the Output with `get_console_output`:
Expected: `[UiCheck] done, 0 issues in all`, with the four screen lines (small phone 667x375, tablet 1024x768, laptop 1366x768, full HD) each `0 issues`, and the `FrontDesk` billboard (now 222 px tall) at 0 issues with its per-screen line reporting a smallest text of at least 12 px on every size. Any `[UiCheck]   <rule>` line is a bug to fix in `GuestList`/`FrontDeskHud` (usual causes, from `docs/traps.md` and the roblox-ui table: a button under 44 real px (the SEND HOME row button is `UiKit.BUTTON_HEIGHT` = 68 design px, 46 real at the phone's 0.68: fine), text wider than its box (shorten the label, do not shrink the size), a label touching a sibling (the detail line is long: `TextTruncate = AtEnd` is set by `Style.listRow`)).

- [ ] **Step 4: Look at it** (the checker cannot judge the look)

In the test copy's Edit: `workspace:SetAttribute("UiTestScreen", Vector2.new(667, 375))`, then Play and open the guest list and (via the preview or a real full club) the make-room panel; `screen_capture` both. Then `Vector2.new(1440, 810)` and capture again. Judge against the reference pictures `docs/concept/ui-v2/05-dj-board.png` (the list's look) and ask: is the panel readable on the phone box, does the newcomer row read as "the one at the door", is the weakest row obviously the quick swap? Write what you see in the report. If the front desk panel (now 44% of a phone's height) covers the player or the desk's prompt on the phone box, report it with the capture: do not change `Balance.FrontDesk.hudScaleMin` here (not ours).

- [ ] **Step 5: Commit**

```bash
git add src/client/UI/UiChecker.luau
git commit -m "Guests who stay: the UI checker covers the guest list and the make-room panel" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 14: Studio-only fit check for a 2.2x guest (`Controllers/GuestFit`)

The spec: "The map checker confirms a 2.2x guest fits the room's paths and seats (a too-big guest dances and doesn't sit)". The game's `MapCheck` (`workspace:SetAttribute("MapCheck", ...)` on the Server) is not ours to edit, so the guest's own check lives with the guests and runs the way `UiCheck` does, from the Client: `LocalPlayer:SetAttribute("GuestFit", os.clock())`. It samples every route a guest walks (`arrive`, `letIn`, `home`, `walkOut` from `Util/GuestPaths`, in the floor's real numbers from `Config/Blockouts`) every stud, and asks the engine which solid parts of the built floor a box of the biggest guest's size touches. It follows the `roblox-map` skill's rule: a number names its source, guesses are listed.

**Files:**
- Create: `src/client/Controllers/GuestFit.luau`
- Modify: `src/client/Controllers/Guests.luau` (start it)
- Modify: `src/shared/Config/GuestView.luau` (replace the two `GUESS` body numbers with the measured ones)

- [ ] **Step 1: Write the checker**

```lua
--!strict
-- A Studio-only check that the biggest guest fits the room it walks in (docs/superpowers/specs/2026-11-17-guests-who-
-- stay-design.md, "The looks": a 2.2x guest must fit the room's paths and seats). In the Client during Play:
--   game.Players.LocalPlayer:SetAttribute("GuestFit", os.clock())
-- It prints, for the player's current floor:
--   1. the real size of the guest rigs at scale 1 (to replace the GUESS in Config/GuestView.bodyWidth and standHeight),
--   2. for every rarity, whether it fits a seat (Balance.Guests.seatWidth) and the ceiling (Util/PlotSpace.size),
--   3. every sample point of every route (Util/GuestPaths) where a box of the guest's size touches a solid part, with
--      the part's name.
-- A hit is a finding for a person (docs/traps.md), not an error: the guests do not collide with anything, so a
-- big guest clipping a wall or the desk is ugly, not stuck. The fix is a map change (roblox-map skill), not in code.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Blockouts = require(ReplicatedStorage.Shared.Config.Blockouts)
local GuestPaths = require(ReplicatedStorage.Shared.Util.GuestPaths)
local GuestRarity = require(ReplicatedStorage.Shared.Config.GuestRarity)
local GuestView = require(ReplicatedStorage.Shared.Util.GuestView)
local OwnPlot = require(script.Parent.OwnPlot)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local View = require(ReplicatedStorage.Shared.Config.GuestView)

local GuestFit = {}

local STEP = 1 -- studs between two samples along a route
local FLOOR_CLEAR = 0.6 -- studs above the floor where the box starts, so the floor itself is not a hit

-- The solid parts of the plot a box (plot space) of this size touches at `position` (on the floor).
local function touching(plot: Model, position: Vector3, width: number, height: number): { string }
	local origin = PlotSpace.origin(plot)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { plot }
	local box = origin * CFrame.new(position + Vector3.new(0, FLOOR_CLEAR + (height - FLOOR_CLEAR) / 2, 0))
	local names: { string } = {}
	for _, part in workspace:GetPartBoundsInBox(box, Vector3.new(width, height - FLOOR_CLEAR, width), params) do
		if part.CanCollide then
			table.insert(names, part:GetFullName())
		end
	end
	return names
end

-- Walks a route and prints each place where the box is blocked. Returns how many.
local function walk(plot: Model, label: string, route: GuestPaths.Route, width: number, height: number): number
	local hits = 0
	local length = GuestPaths.length(route)
	local at = 0
	while at <= length do
		local point = GuestPaths.at(route, at)
		local names = touching(plot, point, width, height)
		if #names > 0 then
			hits += 1
			if hits <= 3 then
				print(string.format("[GuestFit]   %s at (%.1f, %.1f): %s", label, point.X, point.Z, names[1]))
			end
		end
		at += STEP
	end
	if hits > 3 then
		print(string.format("[GuestFit]   %s: %d more", label, hits - 3))
	end
	return hits
end

local function report()
	local plot = OwnPlot.get()
	local locationId = if plot then PlotSpace.locationId(plot) else nil
	local blockout = if locationId then Blockouts[locationId] else nil
	local door = PlotSpace.layout(locationId).door
	if not plot or not blockout or not door then
		print("[GuestFit] no floor with a front desk yet")
		return
	end
	local rigs = ReplicatedStorage:FindFirstChild("GuestRigs")
	if rigs then
		local widest, tallest = 0, 0
		for _, rig in rigs:GetChildren() do
			if rig:IsA("Model") then
				local size = rig:GetExtentsSize()
				widest = math.max(widest, size.X, size.Z)
				tallest = math.max(tallest, size.Y)
			end
		end
		print(
			string.format(
				"[GuestFit] rigs at scale 1: widest %.2f studs (arms as built), tallest %.2f; Config says body %.1f, tall %.1f, arms out %d",
				widest,
				tallest,
				View.bodyWidth,
				View.standHeight,
				Balance.Guests.seatWidth
			)
		)
	end
	local ceiling = PlotSpace.size(locationId).Y
	local total = 0
	for _, tier in GuestRarity.tiers do
		local scale = tier.scale
		local width = View.bodyWidth * scale
		local height = View.standHeight * scale
		local seat = View.armSpan * scale <= Balance.Guests.seatWidth + 1e-6
		print(
			string.format(
				"[GuestFit] %s x%.1f: %.1f studs wide, %.1f tall; sits: %s; ceiling %.1f: %s",
				tier.id,
				scale,
				width,
				height,
				if seat then "yes" else "no (dances)",
				ceiling,
				if height <= ceiling then "clear" else "HEAD IN THE CEILING"
			)
		)
		if height > ceiling then
			total += 1
		end
	end
	-- The routes, for the biggest guest (the others are smaller, so a clear route for it is clear for them).
	local biggest = GuestRarity.tiers[#GuestRarity.tiers].scale
	local width = View.bodyWidth * biggest
	local height = View.standHeight * biggest
	local entrance: Vector3 = blockout.guests.entrance
	local spots: { Vector3 } = blockout.guests.spots
	for index = 1, Balance.Door.maxQueue do
		total += walk(plot, "arrive " .. index, GuestPaths.arrive(entrance, door, index), width, height)
	end
	total += walk(plot, "walk out", GuestPaths.walkOut(entrance, GuestPaths.queueSpot(door, 1)), width, height)
	for index = 1, math.min(#spots, 12) do
		total += walk(
			plot,
			"in to spot " .. index,
			GuestPaths.letIn(door, GuestPaths.queueSpot(door, 1), spots[index]),
			width,
			height
		)
		total += walk(plot, "home from spot " .. index, GuestPaths.home(entrance, door, spots[index]), width, height)
	end
	print(string.format("[GuestFit] %s: %d findings for a x%.1f guest (box %.1f x %.1f)", locationId, total, biggest, width, height))
end

function GuestFit.start()
	if not RunService:IsStudio() then
		return
	end
	Players.LocalPlayer:GetAttributeChangedSignal("GuestFit"):Connect(report)
end

return GuestFit
```

Check `GuestPaths.length` and `GuestPaths.at` are exported (the controller calls them: `GuestPaths.length(from)`, `GuestPaths.at(route, walked)`); `GuestPaths.at` returns a position and a facing, so the first value is the point.

In `Guests.luau` add `local GuestFit = require(script.Parent.GuestFit)` and call `GuestFit.start()` in `Guests.start()` next to `GuestOrbits.start()`.

- [ ] **Step 2: Run it in Studio on floors 1-3 and read the numbers**

Fresh copy, Play, wait for the rigs, then in the Client `game.Players.LocalPlayer:SetAttribute("GuestFit", os.clock())`; read `[GuestFit]` lines. Repeat after Move On to floors 2 and 3 (`DevCheat` or the Dev tools if there is a floor-skipping shortcut, `grep -n "moveOn\|floor" src/server/Services/DevTools.luau`; the rest of the floors can wait for Filip's playtest).
Expected output shape: one `rigs at scale 1` line, five rarity lines (common x1.0 ... secret x2.2: sits no, and "clear" or "HEAD IN THE CEILING" against the room's wall height), the route findings, and a final `<floor>: N findings`.

- [ ] **Step 3: Replace the GUESS numbers and record the findings**

Edit `Config/GuestView`: set `bodyWidth` and `standHeight` from the printed `rigs at scale 1` (body width is not "arms as built": use the width of a standing guest's torso, about the extents' X with arms down; if the print gives only the arms-out width, set `bodyWidth` to the HumanoidRootPart-to-shoulder estimate you can measure with `rig.UpperTorso.Size.X` plus the arms `LeftUpperArm.Size.X * 2`, and say what you used in the comment). Rerun the specs (`GuestView.spec` `fitsSeat` asserts a rare sits and an epic and a secret do not (arms out: 4 x scale against the seat): if a measured number flips one, fix the number or the spec's expectation and say why).
For each finding, add a row to `docs/traps.md` under "Known traps" only if it is a rule for the future; otherwise list it in the report: "x2.2 guest clips the desk at ... on floor N" with the options: widen the lane (`AROUND_DESK` in `Util/GuestPaths`), keep secret guests off the spots nearest walls, or let secret guests stand at the line's end only. **Do not change `Blockouts` or `GuestPaths` in this plan** (not ours): the decision is Filip's.

- [ ] **Step 4: Check and commit**

Run: `bash tools/check.sh` (expected `All 4 checks passed.`).

```bash
git add src/client/Controllers/GuestFit.luau src/client/Controllers/Guests.luau src/shared/Config/GuestView.luau
git commit -m "Guests who stay: GuestFit, a Studio check that a x2.2 guest fits paths, seats and ceiling" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 15: Studio check: frame time with 40 guests and orbits, the notices, visitors

**Files:** none changed, unless the numbers need tuning (then `src/shared/Config/GuestView.luau`).

- [ ] **Step 1: Frame time, PC settings**

Fresh copy, Play, camera on the dance floor with the 40 guests in view. Run A: 40 commons. In the Client:

```lua
local parts = {}
for id = 1, 40 do
	table.insert(parts, string.format("%d.%d.1.0.%d", id, 1 + id % 3, (id - 1) % 20 + 1))
end
workspace:SetAttribute("TestInsideGuests", table.concat(parts, ","))
task.wait(6) -- let them walk to their spots
local frames = {}
local connection = game:GetService("RunService").RenderStepped:Connect(function(dt)
	table.insert(frames, dt)
end)
task.wait(8)
connection:Disconnect()
table.sort(frames)
local sum = 0
for _, dt in frames do
	sum += dt
end
print(string.format("[FrameTime] A 40 commons: %d frames, mean %.1f ms, p95 %.1f ms, worst %.1f ms", #frames, sum / #frames * 1000, frames[math.floor(#frames * 0.95)] * 1000, frames[#frames] * 1000))
```
Run B: the same with a mix that has many special guests (rarity by `id`: `id % 13 == 0` secret, `id % 7 == 0` legendary, `id % 4 == 0` epic, `id % 3 == 0` rare; role `(id % roles[rarity]) + 1` with `roles = { 0, 4, 3, 3, 3 }`, as in Task 7 Step 8) and print `[FrameTime] B 40 mixed:` plus `#workspace.LocalOrbits:GetChildren()`.
Expected: B's mean is within about 1 ms of A's and its p95 within 3 ms (a guess; the real target is "no visible hitch": report the numbers). The note count is at most `View.orbitBudget.notes` (90).

- [ ] **Step 2: Phone settings**

Settings panel: low graphics on (the controller reads `Preferences.lowGraphics()`; `mobile` itself cannot be faked here). Run B again as `[FrameTime] C low graphics`. Expected: 15 guests drawn (`#workspace.LocalGuests:GetChildren()` is 15), the secret and legendary guests among them, at most `View.orbitBudget.notesSmall` (24) notes, fewer and slower per guest.
Say plainly in the report: not run on a real phone; a phone's frame time is NOT checked.

- [ ] **Step 3: Tune only if a number misbehaves**

If B costs clearly more than A, lower `orbitBudget.notes` and `orbitNear` in `Config/GuestView`, rerun. If `targets` (a new table per frame in `Guests.start`) shows as garbage, hoist it to a module-level table and `table.clear` it. Commit the config change with the numbers in the message.

- [ ] **Step 4: Notices and visitors**

Visitors and the notices to another client need two players: in Studio, Test tab, "Clients and Servers", 2 players, then local server. If the MCP cannot drive the second client, say so and leave it NOT verified.
- Own notice: with plan 2 merged, wait for a rare guest (a new save's second arrival is always rare: reset the test copy's data or use the Dev tools): a line in blue "Rare Promoter joined your line!" floats at the top, the name tag "Promoter" in blue over the guest at the door.
- Visitor: player 2 rides the elevator to player 1's tower (plan 2 and the existing plaza), looks at the guests: the same looks, sizes, notes and tags (hover the mouse over one: tag shows). On a legendary or secret arrival, player 2 gets the line too (`GuestNotice` goes to everyone for those).
- Sounds: the `Config/Sounds` keys used (`notice`, `starDj`) are 0 until Filip picks ids by ear, so there is no sound yet: say so in the report.

- [ ] **Step 5: Commit** (only if Step 3 changed a file)

```bash
git add src/shared/Config/GuestView.luau src/client/Controllers/Guests.luau
git commit -m "Guests who stay: orbit budget tuned from the frame-time check" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 16: Stop publishing `QueueIds` and `InsideIds`

**Runs after plan 4** (contract: plan 4 also edits `Services/Door`, so the two never edit it at the same time): do Tasks 1-15, wait until plan 4 is merged, then do this one. No client code reads the old attributes any more (Task 7).

**Files:**
- Modify: `src/server/Services/Door.luau`

- [ ] **Step 1: Prove nothing reads them**

Run: `grep -rn "QueueIds\|InsideIds" src tests tools`
Expected: matches only in `src/server/Services/Door.luau` (the two `SetAttribute` lines and the header comment). If a match is anywhere else, stop: some other file still reads them.

- [ ] **Step 2: Remove them**

In `Services/Door.luau` (plan 2's rewrite), delete the two `state.plot:SetAttribute("QueueIds", ...)` and `state.plot:SetAttribute("InsideIds", ...)` lines of `publish`, remove any helper only they used (plan 2's `DoorRules.ids` equivalent), and change the header comment: replace the clause mentioning `"QueueIds" and "InsideIds", the numbers of the guests waiting and inside` with `"InsideGuests" and "LineGuests", the guests inside and in line (Economy/GuestLine.encode)`.

- [ ] **Step 3: Check**

Run: `grep -rn "QueueIds\|InsideIds" src tests tools` (expected: no output), then `bash tools/check.sh` (expected `All 4 checks passed.`). Fresh Studio copy, Play: guests still appear and walk (Task 7's check, one guest from the real door this time) and `workspace.Plaza.Plots.Plot1:GetAttributes()` no longer lists `QueueIds`/`InsideIds`.

- [ ] **Step 4: Commit**

```bash
git add src/server/Services/Door.luau
git commit -m "Guests who stay: the door stops publishing QueueIds and InsideIds (the client reads InsideGuests and LineGuests)" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 17: Close the plan

- [ ] **Step 1: Final check**

Run: `bash tools/check.sh`. Expected: `All 4 checks passed.`

- [ ] **Step 2: Write the report as a checklist** (vault: "Agent Review Loops and Guardrails"; contract rule 7), headings exactly: Changed / Verified (how) / NOT verified (needs Play or Filip) / Risks / Check in Play. It must say:
  - **NOT verified:** touch (taps on guests, the buttons on a real phone), gamepad (selection ring and B), a real phone's frame time, sounds (all ids are 0), a second client's view of legendary notices if Task 15 Step 4 could not be run, whether the 2.2x guest looks right (no art exists: only the plain-notes fallback and a name tag were seen), and whether choosing who goes home feels good (Filip).
  - **GUESS numbers** left in `Config/GuestView`: orbit ring counts, radii and speeds; `orbitBudget`; the near and far distances; `hoverRadius`; `bodyWidth` and `standHeight` if Task 14 could not measure them (`armSpan` is the Balance comment's 4).
  - **Decisions made that the spec did not state:** rare-or-better guests ask twice before "SEND HOME" in the guest list (not in the make-room panel); Enter, not E, confirms in the make-room panel; the guest list is ordered rarest first; a guest too big for the seats dances; the odds line uses `BoostLuck` (contract; luck 1 while missing) and is hidden when `RarityOn` is false; epic and better guests never sit (a seat is made for 4 studs of arms out at scale 1); plain orbit notes use the kit's music icon until a role's `Orbit` meshes exist.
  - **Not covered:** the "waves" when sent home (no clip id was looked up; the guest just walks to the elevator); the role art itself (plan 7: until it exists every special guest gets the look rig, a name tag and plain notes, and the costume and orbit-mesh paths were only tried with a throwaway test model); a common pushed out of a full line leaves with the "Too slow!" stomp (the client cannot tell it from giving up); `Controllers/Decks` is not told that the new panels are menus (`Main.client` is not ours); gamepad has no hover tag (the list shows the same lines).

- [ ] **Step 3: Independent review**

Give a reviewer (not the author) the spec, the contract and `git diff <first commit of this plan>..HEAD`, not a summary (contract rule 8). At most 2 rounds, then Filip decides.

---

## Self-review (against the spec and the contract)

**Spec coverage**
- "Seeing who is special": announcement line in the rarity's colour and a sound (Task 11 `onNotice`; sound ids are 0, flagged); legendary and secret to the whole server (the server's job in plan 2; Task 15 checks the client side); more patience is the server's; the tag on hover or tap (Task 9); phone budget with the rarest drawn first (Tasks 3, 7); visitors see the same guests and tags (Tasks 7, 9, Task 15 Step 4).
- "The looks": size by rarity (Task 7), role rig when `Art` has one and today's look plus a coloured name tag otherwise (Tasks 6, 7), plain spinning notes pooled, on-screen and near only, fewer and slower on a phone or low graphics, with an idle gate (Task 8), the 2.2x fit check and "a too-big guest dances and doesn't sit" (Tasks 3, 7, 14).
- "The loop" steps 3 and 7: make-room panel (Task 12), guest list with Send home and the odds (Task 11), weakest highlighted, turn away; keyboard, mouse, touch, gamepad (touch and gamepad by code, not run).
- Contract: `GuestLine.decode`, `GuestRoll.odds`, `GuestIncome.perSecond/weakestFirst`, `GuestLine.mood`, the remotes and attributes are used by their contract names only; `QueueIds`/`InsideIds` removed last (Task 16).

**Placeholders:** none intended; the two places that depend on plan 2's final code (Task 16, Task 12 Step 3's dev shortcut) say what to grep for.

**Type consistency:** `GuestView.Candidate`, `View.Ring`, `GuestOrbits.Target`, `Guests.Picked`, `Style.ListRow` are each defined once and used with the same fields; `rateText`/`gainText`/`tag.rate` carry no plus sign everywhere (the tag line adds "Earns ").
