# Guests Who Stay, Plan 2: The Server Uses the Rules Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `Services/Door` runs on `GuestLine`, guests stay and earn, the owner chooses who goes home, the club's guests are saved (save version 5) and ride up on Move On, and the VIP event and the host are gone.

**Architecture:** The pure rules (`GuestRoll`, `GuestIncome`, `GuestLine`, `Config/GuestRarity`, the new `Balance` numbers) come from plan 1 and are used as the contract gives them. This plan adds only thin server code around them, plus a few small pure helpers in `Data/SaveSchema` so the save rules are tested without Studio. The server keeps the guests inside in `PlayerState.guests` (a mirror the door updates on every change), so a snapshot can save them without `PlayerState` requiring `Services/Door`.

**Tech Stack:** Luau (`--!strict`), Rojo, Lune specs (`tests/*.spec.luau`), Selene, StyLua, the Studio MCP for the playtest.

Spec: `docs/superpowers/specs/2026-11-17-guests-who-stay-design.md`. Contract: `docs/superpowers/plans/2026-11-17-guests-who-stay-00-contract.md` (read it first; every cross-plan name comes from it). Plan 1 must be finished and merged before this plan starts.

---

## Vault rules this plan follows (cited, not paraphrased)

Filip's vault is at `C:\Users\filip\OneDrive\Desktop\fwjelaa-vault-0.1.0\fwjelaa`. Notes read in full ("Common mistakes" and "Checklist") for this plan, plus `skills/fwjelaa-secure-remotes/SKILL.md` and `skills/fwjelaa-datastore-safety/SKILL.md`:

- **Server Authority and Validation:** the payload carries only an id; the server finds the guest in its own state; value checks (finite, whole, range) and context checks come before any write; no yield between the check and the write (the three handlers below never yield); bad input is dropped silently.
- **Rate Limiting and Abuse Prevention** and **Remote Abuse Patterns and Rate Limiting in Practice:** rate limit first (`Services/Guard` already does that), limits 1.5-2x the fastest honest use, per-player tables cleared on `PlayerRemoving`, no kick, no `warn` per request, relays send a fresh server-built payload (`GuestNotice` is built from the server's own guest table, never from a client argument).
- **Testing Your Own Remotes - Fuzzing and Abuse Tests:** the Studio-only harness stays gated by `RunService:IsStudio()` and no remote trigger; invariants are checked after the junk (here: the guests inside are unchanged); race tests (two requests for one guest) are in the scenario.
- **Data Schema Design and Migrations** and **Schema Migrations - Worked Case Studies:** the version is bumped, the migration step for 4 to 5 is a pure, total, non-yielding step that is never edited afterwards; arrays stay dense; no shared default tables (`default()` builds fresh ones); the date is not used in a step (`awayAt = 0`, nothing else); a newer save is refused (already done by `SessionLock.claim` with `SaveSchema.VERSION`, so an old server will refuse a version 5 save instead of dropping `guests`).
- **Saving Correctly - Autosave and BindToClose** and **DataStore Fundamentals:** nothing in this plan adds a save path or a DataStore call; the guests ride in the existing snapshot (autosave, leave, shutdown, Move On). The size of a save is printed by the scenario (`#JSONEncode`).
- **Saving defaults after a failed load** stays impossible: `PlayerData.load` is not touched.

The contract's "Rules for every agent" apply too (strict, small modules, specs, shared checkout: stage your own files by path, never `git add -A`).

## Decisions this plan makes (the contract and the spec leave them open)

1. **`firstRare` (the brand-new-save rule).** A door gives the save's first rare guest only when the save is brand new: nothing ever earned (`totalEarned == 0`), no guests kept, no VIP line, still on the first floor with nothing bought. It is a pure function `SaveSchema.isBrandNew(data)` computed once when the player's state is created (`PlayerState.create`) and stored in `state.firstRare`; `Services/Door` hands it to `GuestLine.new` once and sets it to false. Why not `awayAt == 0`: a migrated version 4 save also has `awayAt = 0`, and a player who has played for hours must not get a free rare. Why not "never saved": a new player who leaves before the second guest has not met the hook yet, and gets it again on the next join (if the rare guest was let in it is saved in `guests`, so the rule is false).
2. **Guests earn like the rest of the income.** `Income.total` adds the guests' income to the items' income *before* the track bonus, the hype boost and the blown speaker apply: `(base + guests) * tracks * boost * speaker`. `state.baseIncome` (used for tips) stays items only. Plan 1's pacing simulator must model it the same way (report note below).
3. **The save keeps more guests than a floor's `guests.max`.** The contract says the list is trimmed to the current floor's `guests.max`; but `Door.capacity` can exceed `guests.max` (a bouncer at level 3 adds 4, a star DJ's set adds 25%), and trimming would silently delete guests the owner earned. `SaveSchema.guestCap(locationId)` = `ceil(max * (1 + Balance.StarDjs.crowdBonus)) + the bouncer's top bonus`. Reported as a contract deviation.
4. **A full club with a swap request that arrives after room appeared** (a hired bouncer level, a star DJ's set): `MakeRoom(newcomerId, sendHomeId)` with a guest id does nothing (the owner presses E again and the newcomer comes in without sending anyone home). Turning away (`sendHomeId = 0`) works whenever the first in line is still `newcomerId`. Any answer whose `newcomerId` is not the first in line now is dropped (they gave up, or a rarer guest took the front), so nobody is sent home for a guest the owner never saw (contract).
5. **Move On drops the line, keeps the inside.** The waiting guests of the old floor are gone (as today); the new floor's door starts with the same guests inside, same ids, and an empty line.
6. **Goals:** `gym_vip` ("Let in an epic guest") and `warehouse_vips` ("Let in a legendary guest") as the spec says; the goal counts that rarity **or better**. The spec missed `arcade_vips` ("Greet 3 VIPs"); it has the same dead `vip` kind, so it becomes "Let in 3 epic guests". Goal ids stay, so saved `goalsDone` stay valid.

## Ownership additions (files outside the contract's plan-2 list that this plan must touch)

Removing the VIP event and the host cannot be done inside the contract's list. Add these to the contract's ownership table for plan 2 before executing (the edits are tiny and listed per task):

| File | Why |
| --- | --- |
| `src/shared/Types.luau` | `EventKind` loses `"vip"`; `GoalKind` swaps `"vip"` for `"guest"`; `Host.lines.vip` goes |
| `src/shared/Config/Locations.luau` | the six floors that list the `"vip"` event |
| `src/shared/Economy/GoalCheck.luau` | the new `"guest"` goal kind |
| `src/shared/Config/UiKit.luau`, `Config/Sounds.luau` | the host's shop icon, the `vip` sound entry |
| `src/client/Controllers/StaffFigures.luau` | the host figure |
| `src/client/Controllers/Guests.luau` | one require and one call: `DoorRules.mood` becomes `GuestLine.mood` (plan 3 owns the rest of the file) |
| `tests/Economy.spec.luau` | the `Income.total` guests test |
| `tools/cloud/buildworld.luau` | it calls `Figures.vip` |
| new `src/server/Services/GuestScenario.luau` | the Studio-only scenario for the playtest |

`tools/cloud/simulate.luau` also mentions the VIP but is already broken (CLAUDE.md); it is left alone and the plan says so in the report.

## Command conventions

Run from `C:\Users\filip\dj-game` in Git Bash. One spec by name (the filter is a substring of the spec's file name):

```bash
export PATH="$PATH:$HOME/.rokit/bin"; rojo sourcemap tagger.project.json -o "$TEMP/sm.json" && lune run tools/cloud/runspecs.luau "$PWD" "$TEMP/sm.json" SaveData
```

Expected on success: `[Tests] N passed, 0 failed`. A failure prints `[Tests] FAIL <spec> > <test>: <message>`. This command is written `SPEC <filter>` below. Everything: `bash tools/check.sh` (expected last line `All 4 checks passed.`). Format with `stylua src tests tools` before the check.

Commit message form (bash): `git commit -m "<subject>" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"`.

Tasks 4 to 6 (the VIP and host removal) land one after the other: do not playtest between them. Tasks 4 and 5 are one commit (every commit keeps `tools/check.sh` green).

## File structure

| File | Change |
| --- | --- |
| `src/shared/Remotes.luau` | five names added |
| `src/shared/Data/SaveSchema.luau` | version 5, `guests`/`awayAt`/`vipLine`, `cleanGuests`, `guestCap`, `guestsToSaved`, `guestsFromSaved`, `isBrandNew` |
| `src/shared/Economy/Income.luau` | `guests` modifier |
| `src/server/Services/PlayerState.luau` | `guests`, `vipLine`, `firstRare`, `setGuests`, snapshot fields, guest income |
| `src/server/Services/Door.luau` | rewritten on `GuestLine` |
| `src/server/Services/Progression.luau` | comment only (the guests are in `PlayerState`, nothing to carry) |
| `src/server/Services/Events.luau`, `Staff.luau`, `Goals.luau` | VIP and host removed, guest goals |
| `src/server/Services/RemoteFuzz.luau`, new `GuestScenario.luau` | fuzz invariant, Studio scenario |
| `src/server/World/Figures.luau` | `Figures.vip` removed |
| `src/shared/Config/Staff.luau`, `Economy/Staff.luau`, `Config/Goals.luau`, `Config/Balance.luau`, `Types.luau`, `Config/Locations.luau`, `Economy/GoalCheck.luau`, `Config/UiKit.luau`, `Config/Sounds.luau` | VIP and host removed, goals changed, `Door.staySeconds`/`feeSeconds`/`Events.vip` removed |
| `src/client/UI/Hud.luau`, `UI/Shop.luau`, `Controllers/StaffFigures.luau`, `Controllers/Guests.luau` | VIP and host lines only; one `GuestLine.mood` call |
| deleted | `src/shared/Economy/Door.luau`, `tests/Door.spec.luau` |
| `tests/SaveData.spec.luau`, `Staff.spec.luau`, `Config.spec.luau`, `Goals.spec.luau`, `Economy.spec.luau` | new and changed tests |

---

### Task 1: The five remotes

**Files:**
- Modify: `src/shared/Remotes.luau` (the `NAMES` list)

- [ ] **Step 1: Add the names**

In `src/shared/Remotes.luau` replace

```lua
	"MoveOn", -- client -> server: the owner pressed the Move On button of a finished floor
	"DevCheat", -- client -> server, Studio only: a testing shortcut (Services/DevTools)
}
```

with

```lua
	"MoveOn", -- client -> server: the owner pressed the Move On button of a finished floor
	-- Guests who stay (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md). The three the client sends go
	-- through Services/Guard; none carries a plot or a player, only a guest's number.
	"MakeRoomAsk", -- server -> owner: E was pressed at a full club; the payload is the newcomer (a Types.Guest)
	"MakeRoom", -- client -> server: (newcomerId, sendHomeId): send that guest home for the first in line (who must be newcomerId), or 0 to turn them away
	"SendHome", -- client -> server: the number of a guest inside to send home (the guest list)
	"GuestNotice", -- server -> owner, or everyone for legendary and secret: { kind = "joined", guest = Types.Guest, owner = Player }
	"AwayReport", -- server -> owner: { seconds, cash, vip } of the time away (plan 5 fires it)
	"DevCheat", -- client -> server, Studio only: a testing shortcut (Services/DevTools)
}
```

- [ ] **Step 2: Build**

Run: `export PATH="$PATH:$HOME/.rokit/bin"; rojo build default.project.json -o "$TEMP/g.rbxl"`
Expected: `Built project to ...` and exit code 0.

- [ ] **Step 3: Commit**

```bash
git add src/shared/Remotes.luau
git commit -m "Remotes: MakeRoomAsk, MakeRoom, SendHome, GuestNotice, AwayReport" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Save version 5 (guests, awayAt, vipLine)

**Files:**
- Modify: `src/shared/Data/SaveSchema.luau`
- Test: `tests/SaveData.spec.luau`

- [ ] **Step 1: Write the failing tests**

In `tests/SaveData.spec.luau` add after `local SessionLock = ...`:

```lua
local GuestRarity = require(Shared.Config.GuestRarity)
local GuestLine = require(Shared.Economy.GuestLine)
local Guests = require(Shared.Config.Guests)
local Locations = require(Shared.Config.Locations)
```

and, just before the line `-- SessionLock` inside the returned table, add these tests (keep the trailing commas):

```lua
	-- Version 5: the guests
	["a version 4 save loads into version 5 with no guests, no VIP line and never saved"] = function()
		local data = SaveSchema.migrate({ version = 4, cash = 10, location = "frat", staff = { bouncer = 1 } })
		T.equal(SaveSchema.VERSION, 5)
		T.equal(data.version, 5)
		T.equal(#data.guests, 0)
		T.equal(#data.vipLine, 0)
		T.equal(data.awayAt, 0)
		T.equal(data.staff.bouncer, 1, "the rest is kept")
		T.truthy(SaveSchema.default().guests ~= SaveSchema.default().guests, "every default has its own tables")
	end,

	["guests, the away time and the VIP line load back as they were"] = function()
		local data = SaveSchema.migrate({
			version = 5,
			location = "garage",
			guests = {
				{ floor = 1, rarity = 1, role = 0, look = 3 },
				{ floor = 2, rarity = 3, role = 2, look = 20 },
			},
			awayAt = 1800000000.7,
			vipLine = { { floor = 2, rarity = 2, role = 4, look = 1 } },
		})
		T.equal(#data.guests, 2)
		T.equal(data.guests[1].rarity, 1)
		T.equal(data.guests[2].rarity, 3)
		T.equal(data.guests[2].role, 2)
		T.equal(data.guests[2].look, 20)
		T.equal(data.guests[2].floor, 2)
		T.equal(data.awayAt, 1800000000, "whole seconds")
		T.equal(#data.vipLine, 1)
		T.equal(data.vipLine[1].role, 4)
	end,

	["a guest with an unknown floor, rarity, role or look is dropped"] = function()
		local function guest(override: { [string]: any }): any
			local base = { floor = 1, rarity = 2, role = 1, look = 1 }
			for key, value in override do
				base[key] = value
			end
			return base
		end
		local data = SaveSchema.migrate({
			version = 5,
			location = "frat",
			guests = ({
				guest({}),
				guest({ floor = 0 }),
				guest({ floor = #Locations + 1 }),
				guest({ floor = 1.5 }),
				guest({ floor = 0 / 0 }),
				guest({ floor = 2 }), -- from a floor above the save's own (frat is floor 1)
				guest({ rarity = 3, role = 1 }), -- an epic on floor 1: epics start on floor 2 (GuestRarity firstFloor)
				guest({ rarity = 0 }),
				guest({ rarity = #GuestRarity.tiers + 1 }),
				guest({ rarity = 1 }), -- a common with a role
				guest({ role = 0 }), -- a rare with no role
				guest({ role = #GuestRarity.tiers[2].roles + 1 }),
				guest({ look = 0 }),
				guest({ look = #Guests.outfits + 1 }),
				"junk",
				7,
				guest({ rarity = 1, role = 0, look = #Guests.outfits }), -- a valid common
			} :: any),
		})
		T.equal(#data.guests, 2, "the rare and the common stay, the rest go")
		T.equal(data.guests[1].rarity, 2)
		T.equal(data.guests[2].rarity, 1)
		T.equal(SaveSchema.migrate({ version = 5, guests = "lots", vipLine = 3 }).guests[1], nil)
	end,

	["the guest lists are trimmed to their caps"] = function()
		local many = {}
		for _ = 1, 500 do
			table.insert(many, { floor = 1, rarity = 1, role = 0, look = 1 })
		end
		local data = SaveSchema.migrate({ version = 5, location = "frat", guests = many, vipLine = many })
		T.equal(#data.guests, SaveSchema.guestCap("frat"))
		T.equal(#data.vipLine, Balance.Away.vipLineMax)
		T.truthy(SaveSchema.guestCap("frat") >= Locations[1].guests.max, "never less than the floor's room")
		T.truthy(SaveSchema.guestCap("karaoke") > SaveSchema.guestCap("frat"), "a higher floor holds more")
	end,

	["a broken away time loads as never saved"] = function()
		T.equal(SaveSchema.migrate({ version = 5, awayAt = 0 / 0 }).awayAt, 0)
		T.equal(SaveSchema.migrate({ version = 5, awayAt = -5 }).awayAt, 0)
		T.equal(SaveSchema.migrate({ version = 5, awayAt = "yesterday" }).awayAt, 0)
	end,

	["guests become saved numbers and back, with new numbers from 1"] = function()
		local guests = {
			{ id = 7, floor = 1, rarity = "common" :: any, role = 0, look = 4 },
			{ id = 9, floor = 3, rarity = "legendary" :: any, role = 1, look = 12 },
		}
		local saved = SaveSchema.guestsToSaved(guests)
		T.equal(saved[2].rarity, GuestRarity.index.legendary)
		T.equal(saved[2].look, 12)
		local back = SaveSchema.guestsFromSaved(saved)
		T.equal(back[1].id, 1)
		T.equal(back[2].id, 2)
		T.equal(back[2].rarity, "legendary")
		T.equal(back[2].floor, 3)
		T.equal(back[2].role, 1)
	end,

	["on Move On the room never shrinks, so every guest fits, and a door started with them keeps them inside"] = function()
		for index = 2, #Locations do
			T.truthy(Locations[index].guests.max >= Locations[index - 1].guests.max, Locations[index].id .. " room never shrinks")
			T.truthy(SaveSchema.guestCap(Locations[index].id) >= SaveSchema.guestCap(Locations[index - 1].id), "so a save keeps them")
		end
		-- The new floor's door (Services/Door.begin) is GuestLine.new with the guests inside: they stay, the line is empty,
		-- and until the floor's equipment makes more room the club counts as full.
		local inside = {}
		for id = 1, 10 do
			table.insert(inside, { id = id, floor = 1, rarity = "common" :: any, role = 0, look = id })
		end
		local door = GuestLine.new(0, 1, inside, false)
		T.equal(#door.inside, 10)
		T.equal(door.inside[10].id, 10, "same numbers")
		T.equal(#door.line, 0)
		T.equal(GuestLine.isFull(door, Locations[2].guests.min), true, "full until there is more room")
		T.equal(GuestLine.isFull(door, 11), false)
		-- Not covered here (needs Roblox): Door.begin's numbering past the highest id and the plot's attributes; they
		-- are in the Studio scenario (Task 9, Task 11 step 8).
	end,

	["only a brand-new save gets the first rare guest"] = function()
		T.equal(SaveSchema.isBrandNew(SaveSchema.default()), true)
		local played = SaveSchema.default()
		played.totalEarned = 5
		T.equal(SaveSchema.isBrandNew(played), false, "has earned")
		local kept = SaveSchema.default()
		kept.guests = { { floor = 1, rarity = 1, role = 0, look = 1 } }
		T.equal(SaveSchema.isBrandNew(kept), false, "has a guest")
		local bought = SaveSchema.default()
		bought.boughtItems = { "frat_booth" }
		T.equal(SaveSchema.isBrandNew(bought), false, "has bought something")
		local higher = SaveSchema.default()
		higher.location = "garage"
		T.equal(SaveSchema.isBrandNew(higher), false, "past the first floor")
		T.equal(SaveSchema.isBrandNew(SaveSchema.migrate({ version = 4, cash = 50 })), true, "an old save with nothing in it")
		T.equal(SaveSchema.isBrandNew(SaveSchema.migrate({ version = 4, totalEarned = 9000 })), false, "an old save that played")
	end,

```

Note: the first test's last assertion (`default().guests ~= default().guests`) checks two calls return different tables.

- [ ] **Step 2: Run the tests to see them fail**

Run: `SPEC SaveData`
Expected: FAIL for the new tests (`attempt to index nil with 'guestCap'`, `expected 5, got 4`, and so on).

- [ ] **Step 3: Implement**

In `src/shared/Data/SaveSchema.luau`:

(a) Extend the header comment after the Version 4 lines:

```lua
--   Version 5 (approved by Filip on 2026-11-17; docs/superpowers/specs/2026-11-17-guests-who-stay-design.md): the
--   guests inside the club (`guests`), the time of the last save (`awayAt`, whole seconds of os.time(); 0 = never
--   saved) and the VIP line (`vipLine`). Older saves load with none.
```

(b) Replace the requires block and the version line:

```lua
local Balance = require(script.Parent.Parent.Config.Balance)
local Goals = require(script.Parent.Parent.Config.Goals)
local GuestRarity = require(script.Parent.Parent.Config.GuestRarity)
local Guests = require(script.Parent.Parent.Config.Guests)
local Items = require(script.Parent.Parent.Config.Items)
local Locations = require(script.Parent.Parent.Config.Locations)
local Staff = require(script.Parent.Parent.Economy.Staff)
local StarDjs = require(script.Parent.Parent.Config.StarDjs)
local Tracks = require(script.Parent.Parent.Config.Tracks)
local Types = require(script.Parent.Parent.Types)

local SaveSchema = {}

SaveSchema.VERSION = 5

-- One guest as the save keeps it: small numbers only. `rarity` is Config/GuestRarity's index (1 = common). The index
-- is what is stored, so rarities are only ever APPENDED to `GuestRarity.tiers`, never put between two (contract).
export type SavedGuest = { floor: number, rarity: number, role: number, look: number }
```

(c) In `SaveData` add after `staff:`:

```lua
	guests: { SavedGuest }, -- the guests inside the club, at most guestCap(location)
	awayAt: number, -- os.time() of the last save, whole seconds; 0 = never saved
	vipLine: { SavedGuest }, -- up to Balance.Away.vipLineMax guests waiting in the VIP line
```

(d) In `SaveSchema.default()` add after `staff = {},`:

```lua
		guests = {},
		awayAt = 0,
		vipLine = {},
```

(e) Add these functions after `SaveSchema.cleanSettings` (before `SaveSchema.sanitize`):

```lua
-- `value` as a whole number from `min` to `max`, or nil (NaN, infinity, fractions, other types).
local function whole(value: any, min: number, max: number): number?
	if typeof(value) ~= "number" or value ~= value or value ~= math.floor(value) or value < min or value > max then
		return nil
	end
	return value
end

-- How many guests a save may keep on a floor: the floor's room, a star DJ's set (Balance.StarDjs.crowdBonus) and the
-- bouncer's top level can all hold more than `guests.max` (Services/Door), and a save must not drop guests the owner has.
function SaveSchema.guestCap(locationId: string): number
	local room = 0
	for _, location in Locations do
		if location.id == locationId then
			room = math.ceil(location.guests.max * (1 + Balance.StarDjs.crowdBonus))
		end
	end
	local bouncer = Staff.find("bouncer")
	local extra = 0
	if bouncer then
		for _, bonus in bouncer.bonus do
			extra = math.max(extra, bonus)
		end
	end
	return room + extra
end

-- Saved guests from anything: each with a floor (not above `currentFloor`, the save's own floor), a rarity that floor
-- could roll (its `firstFloor` is not above the guest's floor), a role of that rarity (0 for a common) and a look that
-- exist, at most `cap`, in their order.
function SaveSchema.cleanGuests(raw: any, cap: number, currentFloor: number): { SavedGuest }
	local result: { SavedGuest } = {}
	if typeof(raw) ~= "table" then
		return result
	end
	for _, entry in raw :: { any } do
		if #result >= cap then
			break
		end
		if typeof(entry) ~= "table" then
			continue
		end
		local floor = whole(entry.floor, 1, math.min(currentFloor, #Locations))
		local rarity = whole(entry.rarity, 1, #GuestRarity.tiers)
		local tier = if rarity then GuestRarity.tiers[rarity] else nil
		if tier and floor and tier.firstFloor > floor then
			tier = nil -- a rarity that was locked on the guest's own floor cannot be a real guest
		end
		local role = if tier then whole(entry.role, if #tier.roles == 0 then 0 else 1, #tier.roles) else nil
		local look = whole(entry.look, 1, #Guests.outfits)
		if floor and rarity and role and look then
			table.insert(result, { floor = floor, rarity = rarity, role = role, look = look })
		end
	end
	return result
end

-- The guests of the club as the save keeps them (numbers only; a guest's number is not saved).
function SaveSchema.guestsToSaved(guests: { Types.Guest }): { SavedGuest }
	local saved: { SavedGuest } = {}
	for _, guest in guests do
		table.insert(
			saved,
			{ floor = guest.floor, rarity = GuestRarity.index[guest.rarity], role = guest.role, look = guest.look }
		)
	end
	return saved
end

-- Guests from clean saved ones, numbered 1 to n in order.
function SaveSchema.guestsFromSaved(saved: { SavedGuest }): { Types.Guest }
	local guests: { Types.Guest } = {}
	for index, entry in saved do
		table.insert(guests, {
			id = index,
			floor = entry.floor,
			rarity = GuestRarity.tiers[entry.rarity].id,
			role = entry.role,
			look = entry.look,
		})
	end
	return guests
end

-- Whether a save is brand new: nothing ever earned, no guests, nothing bought, still on the first floor. Its door gives
-- the save's first rare guest (Services/Door). A save from before version 5 that has played is not new.
function SaveSchema.isBrandNew(data: SaveData): boolean
	return data.totalEarned == 0
		and #data.guests == 0
		and #data.vipLine == 0
		and #data.boughtItems == 0
		and data.location == Balance.Start.locationId
end
```

(f) In `sanitize`, after the line `local location = ...` (the whole `if ... then ... else defaults.location` statement) add the save's floor number, then in the returned table add after `staff = Staff.clean(raw.staff),`:

```lua
	local currentFloor = 1
	for index, entry in Locations do
		if entry.id == location then
			currentFloor = index
		end
	end
```

and:

```lua
		guests = SaveSchema.cleanGuests(raw.guests, SaveSchema.guestCap(location), currentFloor),
		awayAt = math.floor(number(raw.awayAt, 0)),
		vipLine = SaveSchema.cleanGuests(raw.vipLine, Balance.Away.vipLineMax, currentFloor),
```

(g) In `migrate`, after the `version < 4` step add:

```lua
	if version < 5 then
		-- Version 5 added the guests inside, the time of the last save and the VIP line; all start empty.
		raw.guests = {}
		raw.awayAt = 0
		raw.vipLine = {}
	end
```

- [ ] **Step 4: Run the tests**

Run: `SPEC SaveData`
Expected: `[Tests] N passed, 0 failed`.
Also run `SPEC Staff` (its version 3/4 tests use `SaveSchema.VERSION`): expected 0 failed.

- [ ] **Step 5: Commit**

```bash
stylua src/shared/Data/SaveSchema.luau tests/SaveData.spec.luau
git add src/shared/Data/SaveSchema.luau tests/SaveData.spec.luau
git commit -m "Save version 5: guests, awayAt, vipLine, with migration from 4 and sanitize" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Guests earn (income) and the state keeps them

**Files:**
- Modify: `src/shared/Economy/Income.luau`
- Modify: `src/server/Services/PlayerState.luau`
- Test: `tests/Economy.spec.luau`

- [ ] **Step 1: Write the failing test**

In `tests/Economy.spec.luau`, directly after the test `["bought tracks, boosts and a blown speaker change the income"]` add:

```lua
	["the guests inside add to the income, and the track bonus, the boost and a blown speaker apply to them too"] = function()
		T.near(Income.total(10, { tracksBought = 0, boost = 1, speakerBlown = false, guests = 5 }), 15)
		T.near(Income.total(10, { tracksBought = 0, boost = 1, speakerBlown = false }), 10, nil, "guests are optional")
		T.near(Income.total(0, { tracksBought = 0, boost = 2, speakerBlown = false, guests = 5 }), 10)
		T.near(Income.total(10, { tracksBought = 2, boost = 1, speakerBlown = true, guests = 10 }), 20 * 1.1 * 0.75)
	end,
```

- [ ] **Step 2: Run to fail**

Run: `SPEC Economy`
Expected: FAIL on the new test (`expected 15, got 10`).

- [ ] **Step 3: Implement `Income`**

In `src/shared/Economy/Income.luau` replace the `Modifiers` type and `Income.total`:

```lua
export type Modifiers = {
	tracksBought: number, -- tracks bought in the shop; each adds Balance.Tracks.bonusPerTrack
	boost: number, -- the active drop boost's multiplier, 1 without one
	speakerBlown: boolean, -- a blown speaker cuts income until it's fixed
	guests: number?, -- cash per second the guests inside earn (Economy/GuestIncome.total); they count like built income
}
```

```lua
function Income.total(base: number, modifiers: Modifiers): number
	local tracks = 1 + Balance.Tracks.bonusPerTrack * modifiers.tracksBought
	local speaker = if modifiers.speakerBlown then 1 - Balance.Events.speaker.incomeCut else 1
	return (base + (modifiers.guests or 0)) * tracks * modifiers.boost * speaker
end
```

Also change the file header comment's second line to: `-- bonus, an active drop boost and a blown speaker make of that (`total`), with the guests inside added.`

- [ ] **Step 4: Implement `PlayerState`**

In `src/server/Services/PlayerState.luau`:

(a) Add to the requires (alphabetical position does not matter, keep tidy): `local GuestIncome = require(ReplicatedStorage.Shared.Economy.GuestIncome)`.

(b) In `export type State` add after `staff:`:

```lua
	guests: { Types.Guest }, -- the guests inside the club; Services/Door keeps it current (setGuests) so a save can store them
	vipLine: { Types.Guest }, -- the guests waiting in the VIP line, kept as loaded (plan 5 fills it)
	firstRare: boolean, -- a brand-new save: its door gives the first rare guest, once (SaveSchema.isBrandNew)
```

(c) In `PlayerState.create`, in the `state` table after `staff = table.clone(saved.staff),` add:

```lua
		guests = SaveSchema.guestsFromSaved(saved.guests),
		vipLine = SaveSchema.guestsFromSaved(saved.vipLine),
		firstRare = SaveSchema.isBrandNew(saved),
```

(d) In `PlayerState.snapshot` after `staff = table.clone(state.staff),` add:

```lua
		guests = SaveSchema.guestsToSaved(state.guests),
		awayAt = os.time(), -- the server's clock, never the client's; nothing reads it until plan 5
		vipLine = SaveSchema.guestsToSaved(state.vipLine),
```

(e) Add after `PlayerState.setIncome`:

```lua
-- Sets the guests inside (Services/Door calls it whenever someone comes in or goes home): they earn, so the income
-- is worked out again. The list is copied; the door keeps its own.
function PlayerState.setGuests(state: State, guests: { Types.Guest })
	state.guests = table.clone(guests)
	PlayerState.updateIncome(state)
end
```

(f) In `PlayerState.updateIncome` replace the `Income.total(...)` call's table:

```lua
	PlayerState.setIncome(state, Income.total(state.baseIncome, {
		tracksBought = PlayerState.tracksBought(state),
		boost = boost,
		speakerBlown = state.speakerBlown,
		guests = GuestIncome.total(state.guests),
	}) * sound)
```

and update the comment above the function: replace "The guests shown come from the door (Services/Door): how many the owner has let in." with "The guests inside (Services/Door keeps `state.guests`) earn on top of the built income and count for the track bonus, the boost and the speaker; `baseIncome` stays the items' alone, for tips."

- [ ] **Step 5: Run**

Run: `SPEC Economy` then `SPEC SaveData`
Expected: both `0 failed`.

- [ ] **Step 6: Commit**

```bash
stylua src/shared/Economy/Income.luau src/server/Services/PlayerState.luau tests/Economy.spec.luau
git add src/shared/Economy/Income.luau src/server/Services/PlayerState.luau tests/Economy.spec.luau
git commit -m "Guests earn: the income adds the guests inside; PlayerState keeps and saves them" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 4: The VIP event and the host out of the config and rules

Spec section "Removing the VIP event". Tests first.

**Files:**
- Modify: `src/shared/Types.luau`, `src/shared/Config/Locations.luau`, `src/shared/Config/Staff.luau`, `src/shared/Economy/Staff.luau`, `src/shared/Config/Balance.luau` (`Events.vip` only), `src/shared/Config/UiKit.luau`, `src/shared/Config/Sounds.luau`
- Test: `tests/Config.spec.luau`, `tests/Staff.spec.luau`

- [ ] **Step 1: Write the failing tests**

`tests/Config.spec.luau`: add `local StaffRules = require(Shared.Economy.Staff)` to the requires, rename the test `["people stand in the open: guests, the VIP, the DJ, the photographer, the buttons and the front desk"]` to `["people stand in the open: guests, the DJ, the photographer, the buttons and the front desk"]`, and add before the star DJ test:

```lua
	["no VIP event and no host (the staff role) are left in the config"] = function()
		for _, location in Locations do
			T.equal(table.find(location.events :: any, "vip"), nil, location.id .. " lists no VIP event")
			local host = Goals[location.id]
			for _, goal in host.goals do
				T.truthy((goal.kind :: string) ~= "vip", goal.id .. " is not a VIP goal")
			end
			T.equal((host.lines :: any).vip, nil, location.id .. " has no VIP line")
		end
		T.equal(StaffRules.find("host"), nil, "the staff role is gone")
		T.equal((Balance.Events :: any).vip, nil, "no VIP numbers")
	end,
```

`tests/Staff.spec.luau`: replace the whole test `["a role that deals with an event is only hired where it happens"]` with

```lua
	["a role that deals with an event is only hired where it happens, and the host is gone"] = function()
		T.equal(Staff.find("host"), nil, "no VIPs, no host")
		T.equal(Staff.refusal("host", {}, 1e12, "gym"), "unknown")
		T.equal(Staff.worksOn(Staff.find("technician") :: any, "frat"), true, "every floor has a speaker to blow")
		T.equal(Staff.bonusText(Staff.find("technician") :: any, 3), "+6% income")
		for _, role in StaffConfig do
			T.truthy((role.bonusKind :: string) ~= "tip", role.id .. " has no VIP tip bonus")
		end
	end,
```

and in `["saved staff is cleaned: known roles, whole levels in range"]` change `host = -1` to `host = 2` and add `T.equal(hired.host, nil, "a hired host from an old save is dropped")` after `T.equal(hired.janitor, nil)`.

- [ ] **Step 2: Run to fail**

Run: `SPEC Config` and `SPEC Staff`
Expected: FAIL in `no VIP event ...` and in the two Staff tests.

- [ ] **Step 3: Implement**

`src/shared/Types.luau`:

- Replace

```lua
-- Club events (GDD: club life). speaker: a speaker blows and has to be fixed; vip: a VIP waits
-- at the entrance to be greeted; photographer: a photographer by the decks wants a caught drop.
export type EventKind = "speaker" | "vip" | "photographer"
```

with

```lua
-- Club events (GDD: club life). speaker: a speaker blows and has to be fixed; photographer: a photographer by the
-- decks wants a caught drop. (The VIP event was removed on 2026-11-17: guests who stay replace it.)
export type EventKind = "speaker" | "photographer"
```

- Replace the comment and `GoalKind` above `export type Goal`:

```lua
-- What a goal counts: collecting from the register, buying a given item, catching a drop
-- (Perfect or Good) or a Perfect one at the decks, fixing the blown speaker, owning a number of
-- tracks, letting a guest of a rarity (or a better one) in, or booking a star DJ (a given one, or any).
export type GoalKind = "collect" | "buy" | "drop" | "perfect" | "fix" | "tracks" | "guest" | "book" | "checkin"
```

- In `Goal`, replace the `target` and `count` comments:

```lua
	target: string?, -- the item id for "buy", the DJ id for "book" (any DJ when nil), the lowest rarity id for "guest"
	count: number?, -- how many: tracks owned, or times for "perfect", "guest", "drop", "collect", "fix"
```

- In `Host.lines` delete the line `vip: string?, -- when a VIP arrives`.

`src/shared/Config/Locations.luau` (six floors):

```bash
sed -i 's/events = { "speaker", "vip", "photographer" }/events = { "speaker", "photographer" }/' src/shared/Config/Locations.luau
grep -c '"vip"' src/shared/Config/Locations.luau
```

Expected last line: `0`.

`src/shared/Config/Staff.luau`: delete the whole `host` entry:

```lua
	{
		id = "host",
		name = "Host",
		job = "Greets VIPs at the door",
		priceSeconds = { 45, 120, 280 },
		every = { 20, 12, 6 }, -- seconds after a VIP arrives (they wait 60)
		bonusKind = "tip",
		bonus = { 0, 0.25, 0.5 }, -- this share more on every VIP tip
		event = "vip",
	},
```

change `export type BonusKind = "guests" | "share" | "income" | "tip" | "sodaTip"` to `export type BonusKind = "guests" | "share" | "income" | "sodaTip"`, and in the header comment replace "(technician: better sound), or a share\n-- more on VIP tips (host). A role with an `event`" with "(technician: better sound), or a share\n-- more on soda tips (bartender). A role with an `event`" (keep the line breaks as the file has them).

`src/shared/Economy/Staff.luau`: delete the branch

```lua
	elseif role.bonusKind == "tip" then
		return string.format("+%d%% VIP tips", percent)
```

`src/shared/Config/Balance.luau`: delete the block

```lua
	vip = {
		waitSeconds = 60, -- how long the VIP waits at the entrance to be greeted
		tipSeconds = 120, -- the VIP's big tip
	},
```

`src/shared/Config/UiKit.luau`: delete the line `	host = { icon = "person", paint = "gold" },` and in the comment above `UiKit.SLOT_LOOK` change "bouncer, cashier, technician, bartender, host)" to "bouncer, cashier, technician, bartender)".

`src/shared/Config/Sounds.luau`: delete the line `	vip = 0, -- a VIP arriving at the door (a short fanfare)`.

(`Balance.Door.staySeconds` and `feeSeconds` go in Task 8, after the code that reads them is gone.)

- [ ] **Step 4: Run**

Run: `SPEC Staff` then `SPEC Config`
Expected: `Staff` 0 failed. `Config`'s new test still FAILS here, on `gym_vip`'s `kind = "vip"` and the hosts' `lines.vip`, which Task 5 removes. **Do not commit yet:** each commit must keep `tools/check.sh` green (contract), so Tasks 4 and 5 are one commit, made at the end of Task 5.

- [ ] **Step 5: No commit** (continue with Task 5; its last step commits both tasks' files).

---

### Task 5: The goals count guests

**Files:**
- Modify: `src/shared/Config/Goals.luau`, `src/shared/Economy/GoalCheck.luau`
- Test: `tests/Goals.spec.luau`

- [ ] **Step 1: Write the failing tests**

In `tests/Goals.spec.luau` add `local GuestRarity = require(Shared.Config.GuestRarity)` to the requires, and add at the end of the returned table:

```lua
	["a guest goal names a real rarity that can come by its floor"] = function()
		local found = 0
		for index, location in Locations do
			for _, goal in Goals[location.id].goals do
				if goal.kind == "guest" then
					found += 1
					local tier = GuestRarity.byId[goal.target :: any]
					T.truthy(tier, goal.id .. " names a rarity")
					T.truthy(tier.firstFloor <= index, goal.id .. " can come by floor " .. index)
				end
			end
		end
		T.equal(found, 3, "gym_vip, warehouse_vips and arcade_vips")
	end,

	["an epic guest finishes the gym's goal, a better one too, a rare one doesn't"] = function()
		T.equal(Goals.gym.goals[1].id, "gym_vip")
		T.equal(Goals.gym.goals[1].text, "Let in an epic guest")
		T.equal(ids(GoalCheck.advance(Goals.gym, {}, {}, { kind = "guest", rarity = "rare" })), "")
		T.equal(ids(GoalCheck.advance(Goals.gym, {}, {}, { kind = "guest", rarity = "epic" })), "gym_vip")
		T.equal(ids(GoalCheck.advance(Goals.gym, {}, {}, { kind = "guest", rarity = "legendary" })), "gym_vip")
		T.equal(ids(GoalCheck.advance(Goals.gym, {}, {}, { kind = "guest" })), "", "no rarity, no goal")
		T.equal(ids(GoalCheck.advance(Goals.gym, {}, {}, { kind = "checkin" })), "", "a plain check-in is not it")
	end,

	["the warehouse wants a legendary guest, the arcade three epic ones"] = function()
		T.equal(Goals.warehouse.goals[2].id, "warehouse_vips")
		T.equal(Goals.warehouse.goals[2].text, "Let in a legendary guest")
		T.equal(ids(GoalCheck.advance(Goals.warehouse, {}, {}, { kind = "guest", rarity = "epic" })), "")
		T.equal(
			ids(GoalCheck.advance(Goals.warehouse, {}, {}, { kind = "guest", rarity = "legendary" })),
			"warehouse_vips"
		)
		T.equal(ids(GoalCheck.advance(Goals.warehouse, {}, {}, { kind = "guest", rarity = "secret" })), "warehouse_vips")
		local progress = {}
		T.equal(ids(GoalCheck.advance(Goals.arcade, {}, progress, { kind = "guest", rarity = "epic" })), "")
		T.equal(ids(GoalCheck.advance(Goals.arcade, {}, progress, { kind = "guest", rarity = "rare" })), "")
		T.equal(ids(GoalCheck.advance(Goals.arcade, {}, progress, { kind = "guest", rarity = "legendary" })), "")
		T.equal(ids(GoalCheck.advance(Goals.arcade, {}, progress, { kind = "guest", rarity = "epic" })), "arcade_vips")
	end,
```

- [ ] **Step 2: Run to fail**

Run: `SPEC Goals`
Expected: FAIL (the goals still have `kind = "vip"`; `GoalCheck.advance` ignores `rarity`).

- [ ] **Step 3: Implement `GoalCheck`**

In `src/shared/Economy/GoalCheck.luau`:

```lua
local GuestRarity = require(script.Parent.Parent.Config.GuestRarity)
local Types = require(script.Parent.Parent.Types)
```

```lua
-- What just happened: its kind, the item bought ("buy"), the star DJ booked ("book"), how many tracks the player
-- owns ("tracks") and the rarity of the guest just let in ("guest").
export type Happening = {
	kind: Types.GoalKind,
	itemId: string?,
	djId: string?,
	tracksOwned: number?,
	rarity: Types.Rarity?,
}
```

and in `matches`, before the final `return true`:

```lua
	elseif goal.kind == "guest" then
		-- A guest of the goal's rarity or a better one (the goal's `target` is the lowest that counts).
		local wanted = (GuestRarity.index :: any)[goal.target or ""]
		local got = if happening.rarity then GuestRarity.index[happening.rarity] else nil
		return wanted ~= nil and got ~= nil and got >= wanted
```

(the chain becomes `if ... elseif goal.kind == "buy" ... elseif goal.kind == "book" ... elseif goal.kind == "guest" ... end return true`).

- [ ] **Step 4: Implement the goals' config**

In `src/shared/Config/Goals.luau` replace the three goals:

```lua
			id = "gym_vip",
			text = "Greet a VIP",
			kind = "vip",
			count = 1,
			reward = 40000,
			line = "A VIP at a school dance. Times have changed.",
```
with
```lua
			id = "gym_vip",
			text = "Let in an epic guest",
			kind = "guest",
			target = "epic",
			count = 1,
			reward = 40000,
			line = "An epic guest at a school dance. Times have changed.",
```

```lua
				id = "warehouse_vips",
				text = "Greet 3 VIPs",
				kind = "vip",
				count = 3,
				reward = 160000,
				line = "The VIPs keep coming back. That's how a club gets a name.",
```
(this one is indented one tab less than shown: copy the exact lines from the file) with
```lua
				id = "warehouse_vips",
				text = "Let in a legendary guest",
				kind = "guest",
				target = "legendary",
				count = 1,
				reward = 160000,
				line = "A legend in a warehouse. That's how a club gets a name.",
```

```lua
				id = "arcade_vips",
				text = "Greet 3 VIPs",
				kind = "vip",
				count = 3,
				reward = 1200000,
				line = "High score: three VIPs. Insert coin to continue.",
```
with
```lua
				id = "arcade_vips",
				text = "Let in 3 epic guests",
				kind = "guest",
				target = "epic",
				count = 3,
				reward = 1200000,
				line = "High score: three epic guests. Insert coin to continue.",
```

Then delete every host line `vip = "..."` (six, on gym, warehouse, roller, arcade, neon, karaoke):

```bash
sed -i '/^\t\tvip = "/d' src/shared/Config/Goals.luau
grep -n -i "vip" src/shared/Config/Goals.luau
```

Expected: only the three goal ids (`gym_vip`, `warehouse_vips`, `arcade_vips`), nothing else.

- [ ] **Step 5: Run**

Run: `SPEC Goals` and `SPEC Config`
Expected: both 0 failed (the Config test for the VIP removal passes now). Then `bash tools/check.sh` must end with `All 4 checks passed.`: the services still compile as text (Selene) and no spec is red.

- [ ] **Step 6: Commit (Tasks 4 and 5 together)**

```bash
stylua src/shared tests
git add src/shared/Types.luau src/shared/Config/Locations.luau src/shared/Config/Staff.luau src/shared/Economy/Staff.luau src/shared/Config/Balance.luau src/shared/Config/UiKit.luau src/shared/Config/Sounds.luau tests/Config.spec.luau tests/Staff.spec.luau
git add src/shared/Config/Goals.luau src/shared/Economy/GoalCheck.luau tests/Goals.spec.luau
git commit -m "Remove the VIP event and the host from the config; the VIP goals count guests" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 6: The VIP event and the host out of the services and the client

**Files:**
- Modify: `src/server/Services/Events.luau`, `Staff.luau`, `Goals.luau`; `src/server/World/Figures.luau`; `src/client/UI/Hud.luau`, `UI/Shop.luau`, `Controllers/StaffFigures.luau`; `tools/cloud/buildworld.luau`

No new test (these files need Roblox); the check is `tools/check.sh` (Selene catches an unused or missing name) and the Task 11 playtest.

- [ ] **Step 1: `Services/Events.luau`**

Header comment: replace the three lines

```lua
--   vip: a VIP waits at the entrance for a minute; greeting them (E) pays a big tip.
--   photographer: a photographer stands in front of the decks for 30 seconds; catching a drop
--     while they're there pays a bonus, with a camera flash.
-- Each has an on-screen marker; the owner's client shows a banner (EventNotice).
```
with
```lua
--   photographer: a photographer stands in front of the decks for 30 seconds; catching a drop
--     while they're there pays a bonus, with a camera flash.
-- Each has an on-screen marker; the owner's client shows a banner (EventNotice). (The VIP event was removed on
-- 2026-11-17: guests who stay replace it, Services/Door.)
```

Delete `local StaffRules = require(ReplicatedStorage.Shared.Economy.Staff)`.

Change the comment `-- (state, kind) when the chance passes (the VIP or the photographer left).` to `-- (state, kind) when the chance passes (the photographer left).`

In `type Active`, change `endsAt: number?, -- os.clock() when a VIP or photographer leaves` to `endsAt: number?, -- os.clock() when the photographer leaves`.

Replace `tipFor`:

```lua
local function tipFor(state: PlayerState.State, kind: Types.EventKind): number
	local seconds = Balance.Events[kind].tipSeconds
	return math.max(1, math.floor(state.baseIncome * seconds))
end
```

Delete the whole `greetVip` function (from `local function greetVip(state: PlayerState.State, entry: Entry): boolean` through its closing `end`, the 27 lines that end with `return true\nend` just before `local function photographer`).

In `begin` replace

```lua
		local started = if kind == "speaker"
			then blowSpeaker(state, entry)
			elseif kind == "vip" then greetVip(state, entry)
			else photographer(state, entry)
```
with
```lua
		local started = if kind == "speaker" then blowSpeaker(state, entry) else photographer(state, entry)
```

- [ ] **Step 2: `Services/Staff.luau`**

Header comment: replace "the technician fixes a blown speaker and the host greets VIPs\n-- (Services/Events), and the bartender" with "the technician fixes a blown speaker (Services/Events)\n-- and the bartender" (keep the file's line breaks). Add to the header's bouncer clause: "the bouncer lets queuing guests in while there is room and never sends anyone home: who goes is the owner's choice (Services/Door)".

Replace the comment above `work`: `-- the technician fixes a blown speaker and the host greets a VIP, each `every` seconds after it began.` with `-- the technician fixes a blown speaker, each `every` seconds after it began.` In `work`, nothing else changes: `Door.checkIn(state)` now returns the guest or nil.

- [ ] **Step 3: `Services/Goals.luau`**

Add `local Types = require(ReplicatedStorage.Shared.Types)` to the requires. Header: replace "greeting a VIP, buying a track" with "letting a guest in, buying a track". Replace the `Events.started` handler body and `Events.fixed`:

```lua
	Events.started:connect(function(state: PlayerState.State, kind: string)
		local host = GoalsConfig[state.locationId]
		local line = if not host
			then nil
			elseif kind == "speaker" then host.lines.speakerBlown
			else host.lines.photographer
		if line then
			say(state, line)
		end
	end)
	Events.fixed:connect(function(state: PlayerState.State, kind: string)
		local host = GoalsConfig[state.locationId]
		if kind == "speaker" then
			happen(state, { kind = "fix" })
			if host then
				say(state, host.lines.speakerFixed)
			end
		end
	end)
```

and the check-in handler:

```lua
	Door.checkedIn:connect(function(state: PlayerState.State, guest: Types.Guest)
		happen(state, { kind = "checkin" })
		happen(state, { kind = "guest", rarity = guest.rarity })
	end)
```

- [ ] **Step 4: `World/Figures.luau`**

Delete the function `Figures.vip` (its comment line `-- A VIP: gold jacket...` through `return model\nend`). Change the header's "(the VIP at the door, the\n-- photographer by the decks)" to "(the\n-- photographer by the decks)". `DARK` stays (the photographer uses it).

- [ ] **Step 5: Client**

`src/client/UI/Hud.luau`: delete `	vip = "VIP at the door!",` from `NOTICE_TITLES`, `	vip = "Go greet them.",` from `NOTICES`, `	vip = "The VIP got tired of waiting.",` from `MISSED`; change `Sfx.play(if kind == "speaker" then "speakerBlow" elseif kind == "vip" then "vip" else "notice")` to `Sfx.play(if kind == "speaker" then "speakerBlow" else "notice")`; change the comment `-- A banner while an event needs the player, with how long is left for the VIP and the photographer.` to `-- A banner while an event needs the player, with how long is left for the photographer.`

`src/client/UI/Shop.luau`: change `continue -- a host only where VIPs come` to `continue -- a role that deals with an event only where it happens`.

`src/client/Controllers/StaffFigures.luau`: delete the `host = { shirt = ..., pants = ..., caps = ... },` entry of `LOOKS`; delete the branch

```lua
	elseif roleId == "host" and blockout then
		-- A few steps into the room from the elevator, out of its doorway and of the guests' lane round the front
		-- desk, facing the room.
		return CFrame.new(blockout.guests.entrance + Vector3.new(-2.5, 0, 9)) * CFrame.Angles(0, math.pi, 0)
```

and change the header "the technician by the speakers, the host at the entrance and the bartender at the\n-- end of the counter" to "the technician by the speakers and the bartender at the\n-- end of the counter".

- [ ] **Step 6: `tools/cloud/buildworld.luau`**

Replace

```lua
	local vip = Figures.vip(roblox.CFrame.new(0, 1, 0), plot)
	local photographer, flash = Figures.photographer(roblox.CFrame.new(5, 1, 0), plot)
	print(
		string.format(
			"figures: vip %d parts, photographer %d parts, flash %s",
			#vip:GetChildren(),
			#photographer:GetChildren(),
			flash.Name
		)
	)
	vip:Destroy()
	photographer:Destroy()
```
with
```lua
	local photographer, flash = Figures.photographer(roblox.CFrame.new(5, 1, 0), plot)
	print(string.format("figures: photographer %d parts, flash %s", #photographer:GetChildren(), flash.Name))
	photographer:Destroy()
```

- [ ] **Step 7: Check and commit**

Run: `grep -rn -i '"vip"\|Figures.vip\|greetVip\|lines.vip\|"host"' src tools tests | grep -v simulate.luau`
Expected: no output (the `host` strings in `Staff.spec` and `Config.spec` are the "is gone" checks and sit in quotes: if they show, that is fine; nothing else may).
Run: `bash tools/check.sh`
Expected: `All 4 checks passed.`

```bash
stylua src tools
git add src/server/Services/Events.luau src/server/Services/Staff.luau src/server/Services/Goals.luau src/server/World/Figures.luau src/client/UI/Hud.luau src/client/UI/Shop.luau src/client/Controllers/StaffFigures.luau tools/cloud/buildworld.luau
git commit -m "Remove the VIP event, the host and Figures.vip from the services and the client" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 7: `Services/Door` on `GuestLine`

**Files:**
- Rewrite: `src/server/Services/Door.luau`
- Modify: `src/server/Services/Progression.luau` (comment only)

- [ ] **Step 1: Rewrite the file**

Write `src/server/Services/Door.luau` completely:

```lua
--!strict
-- Guests at the door (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md). Guests arrive and queue at the
-- front desk of each owner's floor; the owner lets them in (E). A guest let in stays and earns until the owner sends
-- them home. While the club has room, E lets the first guest in; at a full club E asks the owner who goes home
-- ("MakeRoomAsk"), and the answer comes back as "MakeRoom" (newcomerId, sendHomeId: send that guest home for the newcomer, or turn the newcomer
-- away; dropped when the first in line is no longer newcomerId) or, from the guest list, "SendHome". The rules are in Economy/GuestLine (queue, patience, swaps), the rolls in
-- Economy/GuestRoll; this service runs them for every plot and mirrors them for the clients.
--
-- The plot's attributes: "InsideGuests" and "LineGuests" (GuestLine.encode of who is inside and who waits), "QueueGiveUp"
-- (when each waiting guest gives up, server time in whole seconds; empty for a guest without patience), "Capacity"
-- (how many the floor holds), "Queue" and "Guests" (the two counts), and "QueueIds" and "InsideIds" (the numbers only;
-- Controllers/Guests still follows these until plan 3 moves it onto the new ones and removes them).
-- The guests inside are also kept in PlayerState.guests, so a save can store them without this service.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Decks = require(script.Parent.Decks)
local FrontDesk = require(script.Parent.Parent.World.FrontDesk)
local Guard = require(script.Parent.Guard)
local GuestLine = require(ReplicatedStorage.Shared.Economy.GuestLine)
local GuestRarity = require(ReplicatedStorage.Shared.Config.GuestRarity)
local GuestRoll = require(ReplicatedStorage.Shared.Economy.GuestRoll)
local PlayerState = require(script.Parent.PlayerState)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Progression = require(script.Parent.Progression)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local StaffRules = require(ReplicatedStorage.Shared.Economy.Staff)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)

local Door = {}

-- Fires (state, guest) each time a guest is let in: by the owner, by the bouncer, or in a swap at a full club.
Door.checkedIn = Signal.new()
-- Fires (state, guest) each time the owner sends a guest inside home.
Door.sentHome = Signal.new()

local TICK = 0.25 -- seconds between two runs of the door
local PRESS_LOCK = 0.2 -- seconds between two presses of E from one player
local ASK_LOCK = 0.5 -- seconds between two make-room panels opened for one player
-- Legendary and better arrive "to the whole server", so others can ride the elevator to see them.
local WHOLE_SERVER_FROM = GuestRarity.index.legendary
-- The plot attributes this service owns; cleared when the owner leaves.
local ATTRIBUTES = {
	"InsideGuests",
	"LineGuests",
	"QueueGiveUp",
	"Capacity",
	"Queue",
	"Guests",
	"QueueIds",
	"InsideIds",
}

-- The door runs on os.clock(); clients read server time. The gap between the two is fixed for the server's life.
local CLOCK_TO_SERVER = workspace:GetServerTimeNow() - os.clock()

-- Doors are seeded from the server's own random, so nobody can guess the next guest.
local seeds = Random.new()

local doors: { [Player]: GuestLine.State } = {}
local lastPress: { [Player]: number } = {}
local lastAsk: { [Player]: number } = {}

-- How many guests the owner's floor holds right now; a star DJ's set draws more, and so does a
-- levelled-up bouncer.
function Door.capacity(state: PlayerState.State): number
	local bonus = if state.starDj then Balance.StarDjs.crowdBonus else 0
	return GuestLine.capacity(state.locationId, state.bought, bonus, StaffRules.bonus("bouncer", state.staff))
end

-- The owner's floor as its number in Config/Locations: the home floor of the guests who arrive.
local function floorOf(state: PlayerState.State): number
	return PlotSpace.floorNumber(state.locationId) or 1
end

local function numbers(guests: { Types.Guest }): string
	local list = table.create(#guests)
	for index, guest in guests do
		list[index] = tostring(guest.id)
	end
	return table.concat(list, ",")
end

-- Mirrors the door for the clients, and the guests inside for the save and the income. An attribute set to the value
-- it already has fires no change, so this runs on every run of the door.
local function publish(state: PlayerState.State, door: GuestLine.State)
	local plot = state.plot
	local waiting = table.create(#door.line)
	for index, entry in door.line do
		waiting[index] = entry.guest
	end
	local inside = GuestLine.encode(door.inside)
	if plot:GetAttribute("InsideGuests") ~= inside then
		PlayerState.setGuests(state, door.inside) -- they earn: the income is worked out again
	end
	plot:SetAttribute("InsideGuests", inside)
	plot:SetAttribute("LineGuests", GuestLine.encode(waiting))
	plot:SetAttribute("Queue", #door.line)
	plot:SetAttribute("Guests", #door.inside)
	plot:SetAttribute("QueueIds", numbers(waiting))
	plot:SetAttribute("InsideIds", numbers(door.inside))
	-- One entry per waiting guest, in line order; empty for a guest who waits until served. Indexed by the line's
	-- length, because a guest without patience may leave a hole in the list.
	local giveUp = GuestLine.giveUpTimes(door)
	local entries = table.create(#door.line)
	for index = 1, #door.line do
		local at = giveUp[index]
		entries[index] = if at ~= nil and at ~= math.huge then tostring(math.floor(at + CLOCK_TO_SERVER + 0.5)) else ""
	end
	plot:SetAttribute("QueueGiveUp", table.concat(entries, ","))
	plot:SetAttribute("Capacity", Door.capacity(state))
end

-- Tells the owner a rare or better guest has joined the line (legendary and secret: the whole server). The payload
-- is built here from the server's own guest, never from anything a client sent.
local function announce(state: PlayerState.State, guest: Types.Guest)
	local remote = Remotes.event("GuestNotice")
	local payload = { kind = "joined", guest = guest, owner = state.player }
	if GuestRarity.index[guest.rarity] >= WHOLE_SERVER_FROM then
		remote:FireAllClients(payload)
	else
		remote:FireClient(state.player, payload)
	end
end

-- Starts the owner's door on their current floor with the guests they have inside (a new plot, a rejoin, or after
-- moving on: the guests come up with the owner, Services/Progression) and an empty line. A brand-new save gets its
-- first rare guest from this door, once.
function Door.begin(state: PlayerState.State)
	local inside = table.clone(state.guests)
	local door = GuestLine.new(os.clock(), seeds:NextInteger(1, 2147483646), inside, state.firstRare)
	state.firstRare = false
	for _, guest in inside do
		door.nextId = math.max(door.nextId, guest.id + 1) -- a new guest never reuses a number of a guest inside
	end
	doors[state.player] = door
	publish(state, door)
end

function Door.stop(state: PlayerState.State)
	doors[state.player] = nil
	lastPress[state.player] = nil
	lastAsk[state.player] = nil
	for _, name in ATTRIBUTES do
		state.plot:SetAttribute(name, nil)
	end
end

-- The owner's door state, for the Studio scenario and the fuzz test (Services/GuestScenario, Services/RemoteFuzz).
function Door.get(state: PlayerState.State): GuestLine.State?
	return doors[state.player]
end

-- The guests the owner has inside right now.
function Door.guests(state: PlayerState.State): { Types.Guest }
	local door = doors[state.player]
	return if door then door.inside else {}
end

-- Lets the first guest in (the owner pressed E at their front desk, or their bouncer did) while there is room.
-- Returns the guest, or nil.
function Door.checkIn(state: PlayerState.State): Types.Guest?
	local door = doors[state.player]
	if not door or GuestLine.isFull(door, Door.capacity(state)) then
		return nil
	end
	local guest = GuestLine.letIn(door, Door.capacity(state))
	if not guest then
		return nil
	end
	publish(state, door)
	Door.checkedIn:fire(state, guest)
	return guest
end

-- The owner pressed E at their front desk: the first guest in line comes in while there is room; at a full club the
-- owner is asked who goes home (the make-room panel, UI/FrontDeskHud).
function Door.press(state: PlayerState.State)
	local door = doors[state.player]
	if not door or #door.line == 0 then
		return
	end
	if not GuestLine.isFull(door, Door.capacity(state)) then
		Door.checkIn(state)
		return
	end
	local now = os.clock()
	if now - (lastAsk[state.player] or 0) < ASK_LOCK then
		return
	end
	lastAsk[state.player] = now
	Remotes.event("MakeRoomAsk"):FireClient(state.player, door.line[1].guest)
end

-- The owner's answer to the make-room panel: `sendHomeId` goes home and the first guest in line comes in, or, with 0,
-- the first guest in line is turned away. The answer is for `newcomerId` only: if the first in line is someone else
-- now (the newcomer gave up, or a rarer guest took the front) it is dropped, so nobody is sent home for a guest the
-- owner never saw. Never yields between the checks and the changes.
function Door.makeRoom(state: PlayerState.State, newcomerId: number, sendHomeId: number)
	local door = doors[state.player]
	if not door or #door.line == 0 or door.line[1].guest.id ~= newcomerId then
		return
	end
	if sendHomeId == 0 then
		if GuestLine.turnAway(door) then
			publish(state, door)
		end
		return
	end
	if not GuestLine.isFull(door, Door.capacity(state)) then
		return -- there is room again: E lets the newcomer in without sending anyone home
	end
	local came, went = GuestLine.swap(door, sendHomeId)
	if not came then
		return -- no such guest inside
	end
	publish(state, door)
	if went then
		Door.sentHome:fire(state, went)
	end
	Door.checkedIn:fire(state, came)
end

-- Sends a guest inside home (the guest list), at any time.
function Door.sendHome(state: PlayerState.State, id: number)
	local door = doors[state.player]
	if not door then
		return
	end
	local guest = GuestLine.sendHome(door, id)
	if guest then
		publish(state, door)
		Door.sentHome:fire(state, guest)
	end
end

-- Studio only (Services/GuestScenario): puts `count` guests of at least `rarity`, from `floor`, straight inside.
function Door.studioFill(state: PlayerState.State, count: number, floor: number, rarity: Types.Rarity)
	local door = doors[state.player]
	if not RunService:IsStudio() or not door then
		return
	end
	for _ = 1, count do
		local guest = GuestRoll.guest(door.rng, door.nextId, floor, 1, rarity)
		door.nextId += 1
		table.insert(door.inside, guest)
	end
	publish(state, door)
end

-- Studio only: one guest of at least `rarity` joins the line at once, with the usual patience.
function Door.studioQueue(state: PlayerState.State, rarity: Types.Rarity)
	local door = doors[state.player]
	if not RunService:IsStudio() or not door then
		return
	end
	local guest = GuestRoll.guest(door.rng, door.nextId, floorOf(state), 1, rarity)
	door.nextId += 1
	GuestLine.join(door, guest, os.clock(), Balance.Door.patienceSeconds)
	publish(state, door)
end

function Door.start()
	-- A new floor starts with the same guests inside (state.guests) and an empty line.
	Progression.moved:connect(function(state: PlayerState.State)
		Door.begin(state)
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		local plotIndex = prompt:GetAttribute("CheckIn")
		if typeof(plotIndex) ~= "number" then
			return
		end
		local state = PlayerState.get(player)
		if not state or state.plot:GetAttribute("PlotIndex") ~= plotIndex or not FrontDesk.inReach(player, prompt) then
			return
		end
		local now = os.clock()
		if now - (lastPress[player] or 0) < PRESS_LOCK then
			return
		end
		lastPress[player] = now
		Door.press(state)
	end)

	-- The make-room panel's answer. Honest use: one swap a second at the fastest (a burst of swaps on a new floor), so
	-- 2 a second with a burst of 3 (vault: Rate Limiting and Abuse Prevention, 1.5-2x the fastest honest use). The
	-- payload is two guest numbers (the newcomer the owner saw, and who goes home); the plot is always the sender's own.
	Guard.handle("MakeRoom", {
		rate = { burst = 3, perSecond = 2 },
		args = { Validate.number(1, 1000000), Validate.number(0, 1000000) },
	}, function(player, newcomerId: number, sendHomeId: number)
		local state = PlayerState.get(player)
		if state and newcomerId == math.floor(newcomerId) and sendHomeId == math.floor(sendHomeId) then
			Door.makeRoom(state, newcomerId, sendHomeId)
		end
	end)

	-- Sending guests home from the list: the fastest honest use is two clicks a second.
	Guard.handle("SendHome", {
		rate = { burst = 4, perSecond = 3 },
		args = { Validate.number(1, 1000000) },
	}, function(player, id: number)
		local state = PlayerState.get(player)
		if state and id == math.floor(id) then
			Door.sendHome(state, id)
		end
	end)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < TICK then
			return
		end
		elapsed = 0
		local now = os.clock()
		for player, state in PlayerState.all() do
			local door = doors[player]
			if door then
				if Decks.inSet(player) then
					GuestLine.hold(door, TICK)
				end
				local _, arrived = GuestLine.tick(door, now, Door.capacity(state), floorOf(state), 1) -- luck 1: plan 4 replaces this argument
				if arrived and arrived.rarity ~= "common" then
					announce(state, arrived)
				end
				publish(state, door)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		doors[player] = nil
		lastPress[player] = nil
		lastAsk[player] = nil
	end)
end

return Door
```

- [ ] **Step 2: `Services/Progression.luau` comment**

Replace the header sentence `Cash, tracks, star DJs and finished goals carry over.` with `Cash, tracks, star DJs, finished goals and the guests inside carry over (they live in PlayerState.guests; the door starts the new floor with them, Services/Door).` No code changes: `moveOn` never touched the guests, and `Progression.moved` already starts the new floor's door.

- [ ] **Step 3: Check**

Run: `bash tools/check.sh`
Expected: `All 4 checks passed.` (Selene prints nothing for these files; run `stylua src` first.)

- [ ] **Step 4: Commit**

```bash
stylua src/server/Services/Door.luau src/server/Services/Progression.luau
git add src/server/Services/Door.luau src/server/Services/Progression.luau
git commit -m "Services/Door on GuestLine: guests stay, make-room and send-home through Guard, GuestNotice, guests ride up on Move On" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 8: Delete `Economy/Door`, its spec, the old numbers

**Files:**
- Delete: `src/shared/Economy/Door.luau`, `tests/Door.spec.luau`
- Modify: `src/client/Controllers/Guests.luau` (two lines), `src/shared/Config/Balance.luau`

- [ ] **Step 1: Make sure plan 1's `GuestLine.spec` already covers what `Door.spec` covered**

Run: `grep -n "capacity\|mood\|hold\|giveUp\|patience" tests/GuestLine.spec.luau | head -20`
Expected: lines for the capacity (room, never fewer than `minCapacity`, bonus and extra), mood, hold and patience. If `capacity` is not covered, port the test `["a floor's room grows with what it has built..."]` from `tests/Door.spec.luau` into `tests/GuestLine.spec.luau` (change `Door.capacity` to `GuestLine.capacity`, `Door.new` to `GuestLine.new`) before deleting. (Plan 1 owns that file; leave a note in your report instead of editing it if plan 1 is still running.)

- [ ] **Step 2: The client's one call**

In `src/client/Controllers/Guests.luau` replace `local DoorRules = require(ReplicatedStorage.Shared.Economy.Door)` with `local GuestLine = require(ReplicatedStorage.Shared.Economy.GuestLine)` and `local mood = DoorRules.mood(guest.giveUpAt - serverNow)` with `local mood = GuestLine.mood(guest.giveUpAt - serverNow)`.

Check the name does not clash: `grep -n "GuestLine" src/client/Controllers/Guests.luau` must show just those two lines.

- [ ] **Step 3: Delete and remove the numbers**

First the test (red until the numbers are gone): in `tests/Config.spec.luau` add before the star DJ test

```lua
	["guests no longer leave by time and pay no entry fee"] = function()
		T.equal((Balance.Door :: any).staySeconds, nil, "guests stay until the owner sends them home")
		T.equal((Balance.Door :: any).feeSeconds, nil, "no entry fee: guests earn")
	end,
```

and run `SPEC Config` (expect FAIL `expected nil, got 240`). Then:

```bash
git rm src/shared/Economy/Door.luau tests/Door.spec.luau
grep -rn "Economy.Door\|Economy/Door\|DoorRules\|staySeconds\|feeSeconds" src tests tools | grep -v simulate.luau
```

In `src/shared/Config/Balance.luau` delete the two lines

```lua
	staySeconds = 240, -- a guest let in dances this long, then goes home
	feeSeconds = 8, -- the entry fee, in seconds of the floor's income
```

and change the comment above `Balance.Door` to `-- Guests at the door (Economy/GuestLine, Services/Door; docs/superpowers/specs/2026-11-17-guests-who-stay-design.md).`

Expected from the grep after the Balance edit: only comment mentions in docs, nothing in code (if `Config/Balance.luau` `Door` comments still say "Economy/Door" fix them).

- [ ] **Step 4: Run everything**

Run: `bash tools/check.sh`
Expected: `All 4 checks passed.` (the Config spec's `no VIP event...` test passes now.)

- [ ] **Step 5: Commit**

```bash
stylua src tests
git add src/client/Controllers/Guests.luau src/shared/Config/Balance.luau tests/Config.spec.luau
git commit -m "Delete Economy/Door and its spec: the door runs on GuestLine; no stay time, no entry fee" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

(`git rm` already staged the two deletions; the commit includes them.)

---

### Task 9: `RemoteFuzz` covers the new remotes; the Studio scenario

**Files:**
- Modify: `src/server/Services/RemoteFuzz.luau`
- Create: `src/server/Services/GuestScenario.luau`

`MakeRoom` (two numbers) and `SendHome` are already in `Guard.names()`, so the fuzz loop sends them its junk with no change (no junk list has two valid numbers). What is missing is the invariant: junk must not change who is inside. And the real handlers need an in-Studio scenario, because `execute_luau` cannot fire remotes (memory: Studio MCP quirks).

- [ ] **Step 1: `RemoteFuzz` invariant**

Add `local Door = require(script.Parent.Door)`, `local GuestLine = require(ReplicatedStorage.Shared.Economy.GuestLine)` and `local GuestScenario = require(script.Parent.GuestScenario)` to the requires, plus `local ReplicatedStorage = game:GetService("ReplicatedStorage")` next to the other services.

In `RemoteFuzz.run`, after `local before = snapshot(state)` add:

```lua
	local guestsBefore = GuestLine.encode(Door.guests(state))
```

and replace the problems block start:

```lua
	local after = snapshot(state)
	local problems = {}
	for key, value in before do
		if after[key] > value then
			table.insert(problems, ("%s went up from %s to %s"):format(key, tostring(value), tostring(after[key])))
		end
	end
	if GuestLine.encode(Door.guests(state)) ~= guestsBefore then
		table.insert(problems, "the guests inside changed (a junk request let in or sent home a guest)")
	end
```

In `RemoteFuzz.start`, after the `Fuzz` connection add:

```lua
	workspace:GetAttributeChangedSignal("GuestScenario"):Connect(function()
		task.spawn(GuestScenario.run)
	end)
```

and add to the header comment: `-- Also: workspace:SetAttribute("GuestScenario", os.clock()) runs Services/GuestScenario (the door and the save).`

- [ ] **Step 2: The scenario**

Create `src/server/Services/GuestScenario.luau`:

```lua
--!strict
-- A Studio-only scenario of the door, the make-room answers, the save and Move On, run through the real handlers
-- (Services/Guard's `simulate`, as the Fuzz test does): execute_luau cannot fire remotes, and a playtest by hand would
-- not catch a race. On the Server during Play, in a TEST COPY (it changes the first player's club: guests, floor):
--   workspace:SetAttribute("GuestScenario", os.clock())
-- The report goes to the Output: "[Scenario] ok: ..." per check, "[Scenario] FAIL: ..." per failure, and it ends with
-- "[Scenario] done, N failed". Start with a fresh club (nothing bought).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Door = require(script.Parent.Door)
local Guard = require(script.Parent.Guard)
local GuestIncome = require(ReplicatedStorage.Shared.Economy.GuestIncome)
local GuestLine = require(ReplicatedStorage.Shared.Economy.GuestLine)
local PlayerState = require(script.Parent.PlayerState)
local Progression = require(script.Parent.Progression)
local SaveSchema = require(ReplicatedStorage.Shared.Data.SaveSchema)
local Types = require(ReplicatedStorage.Shared.Types)

local GuestScenario = {}

local failures = 0

local function check(ok: boolean, text: string)
	if ok then
		print("[Scenario] ok: " .. text)
	else
		failures += 1
		warn("[Scenario] FAIL: " .. text)
	end
end

-- Each guest as "floor.rarity.role.look", the numbers left out (a number is given again on load).
local function describe(guests: { Types.Guest }): string
	local parts = {}
	for _, guest in guests do
		table.insert(parts, ("%d.%s.%d.%d"):format(guest.floor, guest.rarity, guest.role, guest.look))
	end
	return table.concat(parts, ",")
end

local function has(guests: { Types.Guest }, id: number): boolean
	for _, guest in guests do
		if guest.id == id then
			return true
		end
	end
	return false
end

function GuestScenario.run()
	if not RunService:IsStudio() then
		return
	end
	local player = Players:GetPlayers()[1]
	local state = if player then PlayerState.get(player) else nil
	if not player or not state then
		print("[Scenario] needs a player with a plot")
		return
	end
	failures = 0
	local function door(): GuestLine.State
		return Door.get(state) :: GuestLine.State
	end

	-- A clean, empty door on this floor.
	PlayerState.setGuests(state, {})
	Door.begin(state)
	local cap = Door.capacity(state)
	check(cap >= 1 and #door().inside == 0, "an empty door with room for " .. cap)

	-- A full club earns: the income is the guests' total (a fresh club has no items, no tracks, no boost).
	Door.studioFill(state, cap, 1, "common")
	check(#door().inside == cap, "the club is full")
	local total = GuestIncome.total(door().inside)
	check(total > 0 and state.income >= total - 1e-6, ("the income (%.3f) includes the guests' total (%.3f)"):format(state.income, total))
	check(state.plot:GetAttribute("Guests") == cap and #(state.guests) == cap, "the plot and the state show the guests")

	-- E at a full club lets nobody in.
	Door.studioQueue(state, "rare")
	local letIn = 0
	local stopCounting = Door.checkedIn:connect(function()
		letIn += 1
	end)
	Door.press(state)
	check(#door().inside == cap and #door().line == 1 and letIn == 0, "E at a full club lets nobody in (the owner is asked)")

	-- Swap: the weakest goes home, the newcomer comes in.
	local weakest = GuestIncome.weakestFirst(door().inside)[1]
	local incomeBefore = state.income
	local newcomer = door().line[1].guest.id
	task.wait(0.6) -- the MakeRoom bucket holds 3 and refills 2 a second: wait between calls so none is dropped
	Guard.simulate("MakeRoom", player, newcomer, weakest.id)
	check(#door().inside == cap and #door().line == 0, "a swap keeps the club full and empties the line")
	check(not has(door().inside, weakest.id), "the chosen guest went home")
	check(state.income >= incomeBefore - 1e-6, "a rare newcomer earns at least what the weakest did")
	check(letIn == 1, "the swap counted as one guest let in")

	-- The same answer twice (a race): the second finds nobody waiting and does nothing.
	Door.studioQueue(state, "common")
	local second = GuestIncome.weakestFirst(door().inside)[1]
	local secondNewcomer = door().line[1].guest.id
	task.wait(0.6)
	Guard.simulate("MakeRoom", player, secondNewcomer, second.id)
	Guard.simulate("MakeRoom", player, secondNewcomer, second.id)
	check(#door().inside == cap and #door().line == 0 and not has(door().inside, second.id), "two answers for one newcomer swap once")

	-- Turn away.
	Door.studioQueue(state, "common")
	local before = describe(door().inside)
	local third = door().line[1].guest.id
	task.wait(0.6)
	Guard.simulate("MakeRoom", player, third, 0)
	check(#door().line == 0 and describe(door().inside) == before, "turning away lets nobody in and sends nobody home")

	-- A stale answer (the first in line is not the guest the owner saw), an unknown guest, nobody waiting: nothing happens.
	Door.studioQueue(state, "common")
	local waiting = door().line[1].guest.id
	task.wait(0.6)
	Guard.simulate("MakeRoom", player, waiting + 1000, GuestIncome.weakestFirst(door().inside)[1].id)
	check(#door().line == 1 and describe(door().inside) == before, "an answer for the wrong newcomer sends nobody home")
	task.wait(0.6)
	Guard.simulate("MakeRoom", player, waiting, 999999)
	Guard.simulate("SendHome", player, 999999)
	check(#door().line == 1 and describe(door().inside) == before, "an unknown guest number changes nothing")
	task.wait(0.6)
	Guard.simulate("MakeRoom", player, waiting, 0) -- clear the line again

	-- Send home from the list.
	local first = door().inside[1]
	Guard.simulate("SendHome", player, first.id)
	Guard.simulate("SendHome", player, first.id)
	check(#door().inside == cap - 1 and not has(door().inside, first.id), "send home removes the guest once")
	check(state.plot:GetAttribute("Guests") == cap - 1, "the plot shows one guest fewer")

	-- With room, E lets the next one in; the bouncer's call does the same.
	Door.studioQueue(state, "common")
	Door.press(state)
	check(#door().inside == cap and #door().line == 0 and letIn == 3, "with room, E lets the first in line in (3 let in: swap, race swap, this one)")
	stopCounting()

	-- The save: guests, the time, the VIP line; JSON round trip; size.
	local snapshot = PlayerState.snapshot(state)
	check(snapshot.version == SaveSchema.VERSION and #snapshot.guests == cap, "the snapshot is version 5 with the guests")
	check(snapshot.awayAt > 1700000000, "awayAt is the server's time")
	local decoded = HttpService:JSONDecode(HttpService:JSONEncode(snapshot))
	local loaded = SaveSchema.migrate(decoded)
	local back = SaveSchema.guestsFromSaved(loaded.guests)
	check(describe(back) == describe(door().inside), "the guests survive a save and a load")
	check(back[1] ~= nil and back[1].id == 1 and back[#back].id == #back, "loaded guests are numbered 1 to n")
	print(("[Scenario] a save with %d guests is %d characters"):format(cap, #HttpService:JSONEncode(snapshot)))

	-- Move On with guests: they come up, the line is empty, nobody is sent home.
	local fromFloor = state.locationId
	local guestsBefore = describe(door().inside)
	Guard.simulate("DevCheat", player, "finish")
	Progression.moveOn(state)
	check(state.locationId ~= fromFloor, "moved on from " .. fromFloor .. " to " .. state.locationId)
	local newDoor = Door.get(state)
	check(newDoor ~= nil and describe(newDoor.inside) == guestsBefore, "the same guests are inside the new floor")
	check(newDoor ~= nil and #newDoor.line == 0, "the new floor's line starts empty")
	check(state.plot:GetAttribute("Guests") == cap, "the plot shows them")
	check(state.income >= GuestIncome.total(state.guests) - 1e-6, "they still earn")
	print(("[Scenario] club full on the new floor: %s"):format(tostring(newDoor ~= nil and GuestLine.isFull(newDoor, Door.capacity(state)))))
	print(("[Scenario] done, %d failed"):format(failures))
end

return GuestScenario
```

Note for the executor: Guard's rate limit applies to the simulated requests too. The `MakeRoom` bucket (burst 3, 2 a second) refuses calls made too fast, so the scenario waits 0.6 s before each call (the race pair is the only back-to-back one, two tokens). Do not raise the limit.

- [ ] **Step 3: Check**

Run: `stylua src; bash tools/check.sh`
Expected: `All 4 checks passed.`

- [ ] **Step 4: Commit**

```bash
git add src/server/Services/RemoteFuzz.luau src/server/Services/GuestScenario.luau
git commit -m "RemoteFuzz checks the guests inside; Studio scenario for the door, the save and Move On" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 10: Whole check before Studio

- [ ] **Step 1:** `stylua src tests tools && bash tools/check.sh`. Expected last line: `All 4 checks passed.`
- [ ] **Step 2:** `git status --short` shows only files of this plan (other sessions share the checkout: leave their files alone).
- [ ] **Step 3: Grep for leftovers**

```bash
grep -rn "QueueIds\|InsideIds" src | grep -v "Services/Door.luau"
```
Expected: only `src/client/Controllers/Guests.luau` (plan 3 removes them with the client move; the server still publishes both).

---

### Task 11: Studio playtest (in a test copy, through the MCP)

Read `C:\Users\filip\.claude\projects\C--Users-filip-dj-game\memory\studio-mcp-testing-quirks.md` first. Rules from it that matter here: test in a copy, never Filip's open window; the Rojo plugin of the "grow a club" place was disconnected on 2026-11-10, so connect it (or build a copy) before trusting the place; `execute_luau` can set attributes and read state but cannot fire remotes or require game modules, which is why Task 9 exists; `rojo serve` crashes on Windows after StyLua rewrites files (restart it); after a code change, stop and restart Play; each reopen gives a new `studio_id`.

- [ ] **Step 1: Build and open the copy**

```powershell
$scratch = "C:\Users\filip\AppData\Local\Temp\claude\cf639156bddfdefb\197892f3-d990-46f3-b6f5-1eaa4cc1b603\scratchpad"
& "$env:USERPROFILE\.rokit\bin\rojo.exe" build default.project.json -o "$scratch\GuestsTest.rbxl"
Start-Process "$scratch\GuestsTest.rbxl"
```

Then `list_roblox_studios` for the new `studio_id`, and connect the Rojo plugin to `rojo serve` (port 34872) if code changes are needed during the test. If Studio asks to log in, stop and tell Filip (never fill in the login).

- [ ] **Step 2: Attribute size (Edit mode, `execute_luau`)**

```lua
workspace:SetAttribute("SizeTest", string.rep("56.10.5.3.20,", 60))
print(#(workspace:GetAttribute("SizeTest") :: string))
workspace:SetAttribute("SizeTest", nil)
```
Expected: `780`. (A 56-guest `InsideGuests` is about 730 characters; the docs page read for this plan states no limit, so this confirms it. If the printed number is smaller, the attribute is cut: stop and write it in the report as a contract problem, plan 3 reads it.)

- [ ] **Step 3: Play, and the console**

`start_stop_play` to start Play. `get_console_output`: expect no red errors from `Door`, `PlayerState`, `Goals`, `Events`, `Staff`, `SaveSchema`. Expect the DevTools line and, without DataStore access, `[PlayerData] Saving is off on this server` (that is fine: the save round trip is covered by the scenario's JSON round trip).

- [ ] **Step 4: Guests arrive and the client still works**

On the Server (`execute_luau` with server context) wait about 25 s, then read the plot's attributes:

```lua
local plot = workspace:FindFirstChild("Plots") and workspace.Plots:GetChildren()[1]
-- if the plots live elsewhere, find the model with an OwnerUserId attribute
for _, p in workspace:GetDescendants() do
	if p:IsA("Model") and p:GetAttribute("OwnerUserId") then
		print(p.Name, p:GetAttribute("Queue"), p:GetAttribute("Guests"), p:GetAttribute("InsideGuests"), p:GetAttribute("LineGuests"), p:GetAttribute("QueueIds"), p:GetAttribute("QueueGiveUp"))
	end
end
```
Expected: a guest in the line with `LineGuests` like `2.1.2.3.7` (arrival 2 of a new save is rare or better: rarity index 2 or more), `QueueIds` `1,2`, `QueueGiveUp` with whole numbers. `screen_capture` the plot with the Client: guests walk in the queue as before (plan 3 is not here yet).

- [ ] **Step 5: Fill the club and run the scenario**

On the Server: `workspace:SetAttribute("GuestScenario", os.clock())`. Wait for `[Scenario] done`. Expected: every line `ok`, ending `[Scenario] done, 0 failed`; read the printed save size (a few hundred characters; record it). A `FAIL` is a bug in the plan's code: fix it, add the missing rule to `docs/traps.md` in the same commit, and run again.

- [ ] **Step 6: The fuzz test**

On the Server: `workspace:SetAttribute("Fuzz", os.clock())`. Expected in the console for `MakeRoom` and `SendHome`: `0 of 19 junk requests reached the handler; 0 of a 60-request flood got through` (the flood sends a string, which `Validate.number` rejects, so nothing passes; `MakeRoom` now takes two numbers and every junk list has the wrong count or type), and `[Fuzz] passed: nothing was created from nothing` with no `the guests inside changed` problem, then `[Fuzz] done`.

- [ ] **Step 7: Keyboard by hand: E at the front desk (client)**

Run the scenario's first part by hand: with the club full (`GuestScenario` leaves it full on the new floor; or use `Door.studioFill` by re-running on a fresh copy), walk to the front desk (prompt range 6 studs, camera towards it, wait 2 s: memory note) and press `E` through `user_keyboard_input`. Expected: no guest comes in; the server log is silent; (the panel is plan 3's: only the remote fires). Press `E` with room: a guest walks in and `Guests` goes up by one.

- [ ] **Step 8: Move On with guests (covered by the scenario; look at it)**

After the scenario's Move On, `screen_capture` the new floor: the guests stand in the new room (the client reads `InsideIds` and draws them); `InsideGuests` and `Guests` match; the console has no red lines.

- [ ] **Step 9: Rejoin and the real save (only if the copy can save)**

If the console did NOT print `Saving is off`, Studio has DataStore access: with `start_stop_play` stop Play, start it again, and read `Guests`/`InsideGuests` after 5 s: the same guests (with numbers 1 to n) are inside. If saving is off, say "rejoin not tested, the JSON round trip passed in the scenario" in the report.

- [ ] **Step 10: Close the copy**

Stop Play. Close the copy without saving (`CloseMainWindow()`, `AppActivate`, screenshot to confirm the dialog names the copy, then Don't Save).

---

### Task 12: Report (the contract's format)

- [ ] Write the final report as a checklist, not a story:

```
Changed: <files, one line each>
Verified (how): tools/check.sh (All 4 checks passed); specs: SaveData, Staff, Config, Goals, Economy; Studio scenario "[Scenario] done, 0 failed"; Fuzz passed; attribute size 780 chars; console clean; E at full club lets nobody in
NOT verified (needs Play or Filip): GuestNotice on a second client (legendary/secret to everyone); the make-room panel (plan 3); touch and gamepad; whether choosing who goes home feels good; a rejoin on a real DataStore (if saving was off); phone frame time with 56 guests; the old simulate.luau (already broken)
Risks: see list below
Check in Play: see list below
```

Risks to list: (1) until plan 3 the owner cannot send anyone home (no panel, no guest list), so a full club stays full: plans 2 and 3 should ship together; (2) the waiting line of the old floor is lost on Move On; (3) a hired staff `host` in an old save is dropped (staff is per floor; nothing refunded); (4) the goals `gym_vip` (epic or better, floor 5), `warehouse_vips` (legendary or better, floor 6) can take long at 4% and 0.9%: check in the pacing simulator that these goals do not stall the player (they do not block Move On, only a cash reward); (5) `Income.total` adds guest income before the multipliers: plan 1's simulator must do the same; (6) a rare arrival at a full line pushes out a common: announced once.

"Check in Play" for Filip: let a rare guest in at the first minute; fill the club and press E; legendary announced to a second client; Move On with 10 guests.

---

## Self-review (done while writing)

**Spec coverage** (spec section, then task):

- The loop: E lets in while there is room, a full club asks (`MakeRoomAsk`), `MakeRoom`/`SendHome` through `Guard`: Task 7. Rare to the front, patience, slower arrivals when full, `Door.hold` during sets: plan 1's `GuestLine`, wired in Task 7 (`hold`, `tick`).
- A guest keeps their floor, rarity multiplies: plan 1 (`GuestRoll`, `GuestIncome`); the door passes `floorOf(state)`; income in Task 3.
- Luck from DJ sets: a literal `1` is passed to `GuestLine.tick` in Task 7 (plan 4 replaces it).
- Seeing who is special: `GuestNotice` (everyone for legendary and secret): Task 7; tags, looks and spinning notes: plan 3 and 7.
- While you're away: `awayAt` written in Task 3 (snapshot); nothing reads it (plan 5); `vipLine` saved as loaded.
- Staff: bouncer lets in while there is room, never sends anyone home (`Door.checkIn` refuses a full club, nothing in `Staff` calls `sendHome`): Task 7; host removed: Tasks 4 and 6.
- Removing the VIP event: Tasks 4, 5, 6 (`Events`, `Balance.Events.vip`, `Figures.vip`, `Hud`, host, specs, two goals plus `arcade_vips`).
- Save version 5: Task 2 (migration, sanitize, caps), Task 3 (guests saved and loaded with new numbers).
- Move On keeps the guests: Task 7 (`Door.begin` on `Progression.moved` with `state.guests`), Task 11 step 8.
- Safety (owner only, guest must exist, rate limits, `RemoteFuzz`): Task 7 handlers, Task 9.
- Specs listed in the spec's Testing section that belong to plan 2: the save migrates from 4 to 5 (Task 2), no VIP event or host left (Task 4), guests come up on Move On and fit (scenario), a rare guest first for a new save (decision 1, `isBrandNew` spec). The rest of that list is plan 1 (rules) and plan 5 (away).

**Not covered here:** `AwayReport` is only declared (plan 5 fires it); the guest tags, size, notes, make-room panel and guest list (plan 3); luck (plan 4).

**Placeholder scan:** none. The two spots that say "copy the exact lines from the file" (Task 5, the goal's indentation) point to text printed in the same step.

**Type consistency:** `Door.checkIn(state): Types.Guest?`, `Door.checkedIn` fires `(state, guest)` and `Goals` reads `guest.rarity`; `PlayerState.setGuests(state, guests)` is called from `Door.publish`; `SaveSchema.guestsToSaved/guestsFromSaved/isBrandNew/guestCap/cleanGuests` are used by `PlayerState` and the scenario with the same names; `GoalCheck.Happening.rarity` matches what `Goals` sends; the remote names match the contract.

## Execution handoff

Plan saved to `docs/superpowers/plans/2026-11-17-guests-who-stay-2-server.md`. Two ways to run it: subagent-driven (a fresh agent per task, review between tasks; recommended) or inline with `superpowers:executing-plans`. After execution an independent reviewer gets the spec, the contract and this plan (not the author's summary), at most two rounds (contract rule 8).
