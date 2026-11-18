# Guests who stay, plan 6: the test that decides (stranger test) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Log what 6-8 players who have never seen the game do in their first session (and whether they come back), give half of them every guest as common, and give Filip a plain-words script to run the test and read the result.

**Architecture:** A pure rules module (`Economy/FunnelRules`) decides the group, the step order and the "came back" rule, and has specs. A server service (`Services/Funnel`) keeps one small record per player in its own DataStore (readable later with a script), and also sends the steps to `AnalyticsService`. The control group is a per-player value: for a control player `Services/Door` runs its rolls inside `FunnelRules.asGroup("control", ...)`, which switches `Balance.Guests.rarityOn` off for that one non-yielding call (plan 1's `GuestRoll` reads the switch on every call, and its own specs flip it the same way), so every guest rolled is common and the forced first rare is ignored. `rarityOn` stays the global kill switch and its default is not changed. The human part is `docs/stranger-test.md`.

**Tech Stack:** Luau `--!strict`, `AnalyticsService` (`LogOnboardingFunnelStepEvent`, `LogCustomEvent`), `DataStoreService`, Lune (specs and the report script), Roblox Creator Hub (Open Cloud DataStore read).

Read first: `docs/superpowers/plans/2026-11-17-guests-who-stay-00-contract.md` (every name below that is not defined here comes from it), the spec `docs/superpowers/specs/2026-11-17-guests-who-stay-design.md` ("Order of work" step 6, "Testing"), `CLAUDE.md`.

**Needs:** plans 1-5 done (this plan edits `Services/Door` after plan 5).

---

## Decisions, and what differs from the brief

1. **Per-player split, balanced, not parity alone.** With 6-8 players, parity of `UserId` can give 6 against 2. The group is chosen on a player's first join by a tiny counter (`meta` key in the funnel DataStore): the smaller group gets the next player, ties by `UserId` parity. It is stored in the player's record, so it is stable on day 2. Until the record has loaded, `Door` uses a **provisional** group, the deterministic UserId parity (`Funnel.groupFor`), and `Funnel` remembers that it served it: a **new** record then takes the group that was actually applied (`FunnelRules.adopt`), so the stored group is the one the player saw. Without a DataStore (Studio, or a failed read) the group is parity and that record is never saved (a failed read is never "a new player": vault `fwjelaa-datastore-safety`, step 4). A returning player whose stored group differs from the provisional one switches to the stored one when it loads; the switch is logged (`GroupSwitched`).
2. **Control = `rarityOn` off for the control player's own roll calls.** Luck `0` does not work: plan 1 writes that a luck below 1 counts as 1. A per-call switch is the only way inside the contract, which says `rarityOn = false` gives `{ common = 100 }`. `FunnelRules.asGroup` (pure, specced) turns the global switch off around one call and puts it back, also when the call errors. The call must not yield (Luau does not preempt, so nobody else sees the switch while it is off): `GuestLine.tick` and `GuestRoll.*` are pure and do not. Task 3 has a spec that proves this against the real `GuestRoll`. If it fails (for example `atLeast` is not ignored when the switch is off: the contract leaves that open, plan 1's text says it is ignored), STOP and report to the contract owner; do not edit `GuestRoll`. A cleaner design for later: a `rarityOn` argument on `GuestRoll` and `GuestLine.tick`, which is plan 1's file.
3. **The VIP line is rolled by plan 5 in `PlayerData` at join, outside `Door`**, so `asGroup` cannot cover it. The contract rule: a control player's VIP line is cleared when it is seated. `Door` removes every non-common guest from a control player's line and `state.vipLine` (right after plan 5's `seatVip` in `Door.begin`, and on every tick, which also covers a group that loads late), and logs how many (`VipLineCleared`). Task 6 Step 5.
3b. **The plot attribute `RarityOn`** (false for control) is published by `Door` so the client hides the odds line (contract, "Plot attributes").
3c. **Funnel store.** Because 8 players are too few for Roblox's dashboard to show (events also arrive from published servers only, and with a delay), every player also gets a record in `DataStore "StrangerTest_v1"`, and `tools/funnel/report.luau` prints the table. The analytics events are sent too (the dashboard is a bonus).
4. **Steps** (Onboarding funnel, forward-only; the Roblox call is made only for a number higher than any logged before, the store keeps the real time of every step): 1 joined, 2 firstItem, 3 firstGuest (a guest let in), 4 firstRare (a rare or better guest arrived in the line), 5 firstMakeRoom (the owner answered the make-room panel: send home or turn away), 6 floor2, 7 floor3, 8 cameBack (a join on a later UTC day, at least 6 h after the last visit). "Left the game" is not a funnel step (a step would block later steps in a forward-only funnel): it is the custom event `SessionEnd` (value = minutes played, field 1 = group, field 2 = the furthest step id). The control group never reaches step 4; the docs say a skipped step counts earlier ones as complete.
5. **No user ids in analytics fields** (vault "Analytics and Funnels", common mistakes). The DataStore record is keyed by user id because Filip needs to match a player to his notes; it is Roblox's own storage in Filip's test experience, and `docs/stranger-test.md` says to delete it after the test.

## Ownership changes (flag these in the report)

The contract's ownership map lets plan 6 write only `Services/Funnel`, the `rarityOn` default and `docs/stranger-test.md`. This plan also needs:

| File | Change | Why |
| --- | --- | --- |
| `src/server/Services/Door.luau` (plans 2/3/4/5) | **runs after plan 5**: group lookup, the rolls wrapped in `FunnelRules.asGroup`, three `Funnel.reach` calls | the roll happens in Door; there is no other place |
| `src/server/Main.server.luau` (nobody) | one require and `Funnel.start()` | start the service |
| new `src/shared/Config/Funnel.luau`, `src/shared/Economy/FunnelRules.luau`, `tests/FunnelRules.spec.luau`, `tests/RarityGroup.spec.luau`, `tools/funnel/report.luau`, `tools/funnel/sample.json` | new files, nobody else writes them | pure rules, specs and the report |

`Door` requires `Funnel`; `Funnel` requires `Shop` and `Progression` only (neither requires `Door`), so there is no require cycle.

## File structure

| File | Responsibility |
| --- | --- |
| `src/shared/Config/Funnel.luau` | the steps, store names, timings, the `forcedGroup` switch |
| `src/shared/Economy/FunnelRules.luau` | pure: group choice, record, step order, came-back rule, merge, `asGroup` |
| `src/server/Services/Funnel.luau` | load/save the record, log to `AnalyticsService`, `reach`, `groupFor`, `peekGroup`, `note`, `start` |
| `tests/FunnelRules.spec.luau`, `tests/RarityGroup.spec.luau` | the rules; `asGroup` against the real `GuestRoll` |
| `tools/funnel/report.luau`, `tools/funnel/sample.json` | read the records (Open Cloud or a file) and print the table |
| `docs/stranger-test.md` | Filip's guide (full text is in Task 9) |

Vault notes used: "Analytics and Funnels", "Measuring Onboarding - Funnels, Drop-off and A-B Tests", "Playtesting", "Launch Strategy - The First Two Weeks", "Publishing an Experience", "Places Universes and Experience Settings", "Age Checks and Safety Features", "Retention and Return Hooks", skill `fwjelaa-datastore-safety`. API checked on the official docs on 2026-11-17: `AnalyticsService:LogOnboardingFunnelStepEvent(player, step, stepName, customFields)`, `:LogCustomEvent(player, eventName, value, customFields)`, enum `AnalyticsCustomFieldKeys` (`CustomField01..03`); Open Cloud v2 `GET /cloud/v2/universes/{universe_id}/data-stores/{data_store_id}/entries` (the page does not give the header or the response shape; Task 7 prints the raw reply when it differs from what the script expects).

---

### Task 1: Config and the pure rules, with specs

**Files:**
- Create: `src/shared/Config/Funnel.luau`
- Create: `src/shared/Economy/FunnelRules.luau`
- Create: `tests/FunnelRules.spec.luau`

- [ ] **Step 1: Write the config**

`src/shared/Config/Funnel.luau`:

```lua
--!strict
-- The stranger test (docs/superpowers/plans/2026-11-17-guests-who-stay-6-stranger-test.md): the funnel steps and
-- the numbers of Services/Funnel. Step ids are what the code uses; names are what AnalyticsService shows.
-- Never reorder the steps once real players have logged them: add a new funnel version instead (vault
-- "Measuring Onboarding"): change `storeName` too.

local Funnel = {}

export type Group = "rarity" | "control" -- control: every guest is common
export type Step = { id: string, name: string }

Funnel.steps = {
	{ id = "joined", name = "Joined" },
	{ id = "firstItem", name = "FirstItemBought" },
	{ id = "firstGuest", name = "FirstGuestLetIn" },
	{ id = "firstRare", name = "FirstRareGuestSeen" },
	{ id = "firstMakeRoom", name = "FirstMakeRoomChoice" },
	{ id = "floor2", name = "Floor2" },
	{ id = "floor3", name = "Floor3" },
	{ id = "cameBack", name = "CameBackNextDay" },
} :: { Step }

-- The floor (index in Config/Locations) that reaching earns a step.
Funnel.floorSteps = { [2] = "floor2", [3] = "floor3" } :: { [number]: string }

Funnel.storeName = "StrangerTest_v1" -- a DataStore of the test experience only
Funnel.keyPrefix = "u" -- a player's key is "u" .. UserId
Funnel.metaKey = "meta" -- the counter that keeps the two groups the same size
Funnel.version = 1 -- the record's shape
Funnel.cameBackSeconds = 6 * 3600 -- a join this long after the last visit, on a later UTC day, is "came back"
Funnel.flushSeconds = 5 -- a changed record is written after this long
Funnel.saveRetries = 3
Funnel.storeInStudio = false -- Studio has no test DataStore: records stay in memory
Funnel.forcedGroup = nil :: Group? -- set to "rarity" or "control" to give every NEW player that group (for the dry run)

return Funnel
```

- [ ] **Step 2: Write the failing spec**

`tests/FunnelRules.spec.luau`:

```lua
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Funnel)
local FunnelRules = require(Shared.Economy.FunnelRules)
local T = require(script.Parent.TestUtil)

local DAY = 86400

return {
	["the smaller group gets the next player, ties go by parity"] = function()
		local meta, group = FunnelRules.enrol(nil, 10, nil)
		T.equal(group, "rarity", "even id, empty counter")
		T.equal(meta.rarity, 1)
		local _, second = FunnelRules.enrol(meta, 10, nil)
		T.equal(second, "control", "the smaller group")
		local _, third = FunnelRules.enrol({ rarity = 1, control = 3 }, 11, nil)
		T.equal(third, "rarity")
		local _, odd = FunnelRules.enrol({ rarity = 2, control = 2 }, 11, nil)
		T.equal(odd, "control", "tie, odd id")
	end,

	["eight players in a row end up four and four"] = function()
		local meta: FunnelRules.Meta? = nil
		for userId = 1000, 1007 do
			local nextMeta, _ = FunnelRules.enrol(meta, userId * 7 + 3, nil)
			meta = nextMeta
		end
		T.equal((meta :: FunnelRules.Meta).rarity, 4)
		T.equal((meta :: FunnelRules.Meta).control, 4)
	end,

	["a forced group wins, and a broken counter counts as zero"] = function()
		local _, group = FunnelRules.enrol({ rarity = 0, control = 5 }, 2, "control")
		T.equal(group, "control")
		local meta, fromBroken = FunnelRules.enrol({ rarity = "x" :: any, control = -3 }, 4, nil)
		T.equal(fromBroken, "rarity")
		T.equal(meta.control, 0)
	end,

	["without a counter the group falls back to parity"] = function()
		T.equal(FunnelRules.fallbackGroup(8, nil), "rarity")
		T.equal(FunnelRules.fallbackGroup(9, nil), "control")
		T.equal(FunnelRules.fallbackGroup(9, "rarity"), "rarity")
	end,

	["a step counts once, and the analytics call only goes forward"] = function()
		local record = FunnelRules.newRecord("rarity", 100)
		local isNew, log = FunnelRules.reach(record, "joined", 100)
		T.equal(isNew, true)
		T.equal(log, true)
		local again, logAgain = FunnelRules.reach(record, "joined", 101)
		T.equal(again, false)
		T.equal(logAgain, false)
		T.equal(record.steps.joined, 100, "the first time stays")
		-- floor2 (6) before firstRare (4): the late step is kept in the record but not sent
		FunnelRules.reach(record, "floor2", 200)
		local late, lateLog = FunnelRules.reach(record, "firstRare", 300)
		T.equal(late, true)
		T.equal(lateLog, false)
		T.equal(record.steps.firstRare, 300)
		local unknown, unknownLog = FunnelRules.reach(record, "nope", 1)
		T.equal(unknown, false)
		T.equal(unknownLog, false)
	end,

	["a new record adopts the group that was served, an old one does not"] = function()
		local fresh = FunnelRules.newRecord("rarity", 5)
		T.equal(FunnelRules.adopt(fresh, "control"), true)
		T.equal(fresh.group, "control")
		T.equal(FunnelRules.adopt(fresh, "control"), false, "nothing to change")
		T.equal(FunnelRules.adopt(FunnelRules.newRecord("rarity", 5), nil), false, "nothing was served")
		local old = FunnelRules.newRecord("rarity", 5)
		FunnelRules.join(old, 6)
		T.equal(FunnelRules.adopt(old, "control"), false, "an old record keeps its group")
		T.equal(old.group, "rarity")
	end,

	["step numbers follow the config order"] = function()
		for index, step in Config.steps do
			T.equal(FunnelRules.stepNumber(step.id), index)
		end
		T.equal(FunnelRules.stepNumber("nope"), 0)
	end,

	["came back needs a later UTC day and six hours"] = function()
		local day0 = 10 * DAY + 20 * 3600 -- 20:00 UTC
		local record = FunnelRules.newRecord("control", day0)
		T.equal(FunnelRules.join(record, day0), false, "first join")
		T.equal(record.sessions, 1)
		FunnelRules.leave(record, day0 + 1800)
		T.equal(record.playSeconds, 1800)
		T.equal(FunnelRules.join(record, day0 + 3600), false, "same evening")
		FunnelRules.leave(record, day0 + 3600 + 600)
		-- 02:00 the next UTC day: a later day, but only 5.8 h after leaving
		T.equal(FunnelRules.join(record, 11 * DAY + 2 * 3600), false, "too soon")
		FunnelRules.leave(record, 11 * DAY + 2 * 3600 + 60)
		T.equal(FunnelRules.join(record, 11 * DAY + 19 * 3600), true, "next day evening")
		FunnelRules.reach(record, "cameBack", 11 * DAY + 19 * 3600)
		T.equal(FunnelRules.join(record, 12 * DAY + 19 * 3600), false, "only the first return counts")
	end,

	["the furthest step is the highest one reached"] = function()
		local record = FunnelRules.newRecord("rarity", 0)
		T.equal(FunnelRules.furthest(record), "none")
		FunnelRules.reach(record, "joined", 1)
		FunnelRules.reach(record, "firstGuest", 2)
		T.equal(FunnelRules.furthest(record), "firstGuest")
	end,

	["merging keeps the group and the earliest times"] = function()
		local old = FunnelRules.newRecord("control", 100)
		FunnelRules.reach(old, "joined", 100)
		FunnelRules.reach(old, "firstItem", 150)
		local new = FunnelRules.newRecord("rarity", 120)
		FunnelRules.reach(new, "firstItem", 140)
		FunnelRules.reach(new, "firstGuest", 160)
		new.playSeconds = 90
		local merged = FunnelRules.merge(old, new)
		T.equal(merged.group, "control")
		T.equal(merged.firstJoin, 100)
		T.equal(merged.steps.firstItem, 140)
		T.equal(merged.steps.firstGuest, 160)
		T.equal(merged.playSeconds, 90)
		T.equal(FunnelRules.merge(nil, new), new)
		T.equal(FunnelRules.merge("junk" :: any, new), new)
	end,

	["a stored record that is not a record is refused"] = function()
		T.equal(FunnelRules.valid(FunnelRules.newRecord("rarity", 5)), true)
		T.equal(FunnelRules.valid(nil), false)
		T.equal(FunnelRules.valid({ group = "bogus" }), false)
		local broken: any = FunnelRules.newRecord("rarity", 5)
		broken.steps = nil
		T.equal(FunnelRules.valid(broken), false)
	end,

	["asGroup passes results through and always puts the switch back"] = function()
		local Balance = require(Shared.Config.Balance)
		local a, b = FunnelRules.asGroup("rarity", function()
			return 1, 2
		end)
		T.equal(a, 1)
		T.equal(b, 2)
		local inside = FunnelRules.asGroup("control", function()
			return Balance.Guests.rarityOn
		end)
		T.equal(inside, false, "off inside for control")
		T.equal(Balance.Guests.rarityOn, true, "back after")
		local seen = FunnelRules.asGroup("rarity", function()
			return Balance.Guests.rarityOn
		end)
		T.equal(seen, true, "untouched for rarity")
		local ok = pcall(FunnelRules.asGroup, "control", function()
			error("boom")
		end)
		T.equal(ok, false)
		T.equal(Balance.Guests.rarityOn, true, "back after an error")
	end,
}
```

- [ ] **Step 3: Run it to see it fail**

Run: `bash tools/check.sh`
Expected: the "== specs" section reports a failure that `FunnelRules` cannot be required (module missing).

- [ ] **Step 4: Write the rules**

`src/shared/Economy/FunnelRules.luau`:

```lua
--!strict
-- The pure rules of the stranger test (Services/Funnel does the I/O): which group a new player joins, the order of
-- the funnel steps, when a join counts as "came back next day", and how two copies of a record merge.

local Balance = require(script.Parent.Parent.Config.Balance)
local Config = require(script.Parent.Parent.Config.Funnel)

local FunnelRules = {}

export type Group = Config.Group

-- One player's record, kept in the test experience's DataStore. Times are os.time().
export type Record = {
	v: number,
	group: Group,
	firstJoin: number,
	lastJoin: number,
	lastLeave: number, -- 0 until the first visit ends
	sessions: number,
	playSeconds: number,
	steps: { [string]: number }, -- step id -> when it was first reached
	logged: number, -- the highest step number sent to AnalyticsService
}

-- How many players each group has had (the counter that keeps them level).
export type Meta = { rarity: number, control: number }

local DAY = 86400

local function utcDay(at: number): number
	return math.floor(at / DAY)
end

local function count(value: any): number
	local number = tonumber(value)
	if number == nil or number ~= number or number < 0 then
		return 0
	end
	return math.floor(number)
end

-- The group without a counter: parity of the user id (also what a forced group falls back to).
function FunnelRules.fallbackGroup(userId: number, forced: Group?): Group
	if forced then
		return forced
	end
	return if userId % 2 == 0 then "rarity" else "control"
end

-- The next player's group, and the counter after them: the smaller group gets them, ties go by parity.
function FunnelRules.enrol(old: Meta?, userId: number, forced: Group?): (Meta, Group)
	local rarity = count(if old then old.rarity else nil)
	local control = count(if old then old.control else nil)
	local group: Group
	if forced then
		group = forced
	elseif rarity < control then
		group = "rarity"
	elseif control < rarity then
		group = "control"
	else
		group = FunnelRules.fallbackGroup(userId, nil)
	end
	if group == "rarity" then
		rarity += 1
	else
		control += 1
	end
	return { rarity = rarity, control = control }, group
end

-- A NEW record (no visit yet) takes the group that was already applied to the player before it loaded, so the group
-- stored is the group the player played with. Returns whether it changed the record.
function FunnelRules.adopt(record: Record, served: Group?): boolean
	if served and record.sessions == 0 and record.group ~= served then
		record.group = served
		return true
	end
	return false
end

function FunnelRules.newRecord(group: Group, now: number): Record
	return {
		v = Config.version,
		group = group,
		firstJoin = now,
		lastJoin = now,
		lastLeave = 0,
		sessions = 0,
		playSeconds = 0,
		steps = {},
		logged = 0,
	}
end

-- Whether a value read from the DataStore is a record this code can use.
function FunnelRules.valid(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	if value.group ~= "rarity" and value.group ~= "control" then
		return false
	end
	if type(value.steps) ~= "table" then
		return false
	end
	for _, field in { "v", "firstJoin", "lastJoin", "lastLeave", "sessions", "playSeconds", "logged" } do
		if type(value[field]) ~= "number" then
			return false
		end
	end
	return true
end

-- A step's number in the funnel (1-based), 0 for an id that is not a step.
function FunnelRules.stepNumber(id: string): number
	for index, step in Config.steps do
		if step.id == id then
			return index
		end
	end
	return 0
end

-- Marks a step reached. Returns (first time, send to AnalyticsService): the record keeps the first time of every
-- step, but the funnel is forward-only, so a step below one already sent is kept and not sent.
function FunnelRules.reach(record: Record, id: string, now: number): (boolean, boolean)
	local number = FunnelRules.stepNumber(id)
	if number == 0 or record.steps[id] ~= nil then
		return false, false
	end
	record.steps[id] = now
	local send = number > record.logged
	if send then
		record.logged = number
	end
	return true, send
end

-- A visit begins. Returns whether it is the first return on a later day (the cameBack step).
function FunnelRules.join(record: Record, now: number): boolean
	local previous = math.max(record.lastLeave, record.lastJoin)
	record.sessions += 1
	local cameBack = record.sessions >= 2
		and record.steps.cameBack == nil
		and now - previous >= Config.cameBackSeconds
		and utcDay(now) > utcDay(record.firstJoin)
	record.lastJoin = now
	return cameBack
end

-- A visit ends.
function FunnelRules.leave(record: Record, now: number)
	record.playSeconds += math.max(0, now - record.lastJoin)
	record.lastLeave = now
end

-- The id of the highest step reached, "none" before the first.
function FunnelRules.furthest(record: Record): string
	local best = "none"
	local bestNumber = 0
	for id in record.steps do
		local number = FunnelRules.stepNumber(id)
		if number > bestNumber then
			best, bestNumber = id, number
		end
	end
	return best
end

-- What to write when the stored copy and ours differ (two servers): the stored group stays, times are the earliest.
function FunnelRules.merge(old: any, new: Record): Record
	if not FunnelRules.valid(old) then
		return new
	end
	local base = old :: Record
	local steps = table.clone(base.steps)
	for id, at in new.steps do
		local existing = steps[id]
		if existing == nil or at < existing then
			steps[id] = at
		end
	end
	return {
		v = new.v,
		group = base.group,
		firstJoin = math.min(base.firstJoin, new.firstJoin),
		lastJoin = math.max(base.lastJoin, new.lastJoin),
		lastLeave = math.max(base.lastLeave, new.lastLeave),
		sessions = math.max(base.sessions, new.sessions),
		playSeconds = math.max(base.playSeconds, new.playSeconds),
		steps = steps,
		logged = math.max(base.logged, new.logged),
	}
end

-- Runs `body` as the stranger test's group and returns what it returns. For "control" Balance.Guests.rarityOn is off
-- during the call, so every guest rolled inside it is common and the forced first rare is ignored (Economy/GuestRoll
-- reads the switch on every call). `body` must not yield: the switch is global. It is put back even if `body` errors.
function FunnelRules.asGroup(group: Group, body: () -> ...any): ...any
	if group ~= "control" or not Balance.Guests.rarityOn then
		return body()
	end
	Balance.Guests.rarityOn = false
	local results = table.pack(pcall(body))
	Balance.Guests.rarityOn = true
	if not results[1] then
		error(results[2], 0)
	end
	return table.unpack(results, 2, results.n)
end

return FunnelRules
```

- [ ] **Step 5: Run the checks**

Run: `bash tools/check.sh`
Expected: `ok` for rojo, the specs line shows every `FunnelRules` test passing, selene and stylua `ok`, final line `PASSED` (or the line that says it passed). If StyLua complains, run `stylua src/shared/Config/Funnel.luau src/shared/Economy/FunnelRules.luau tests/FunnelRules.spec.luau` and re-run.

- [ ] **Step 6: Commit**

```bash
git add src/shared/Config/Funnel.luau src/shared/Economy/FunnelRules.luau tests/FunnelRules.spec.luau
git commit -m "Stranger test: funnel config and pure rules (group choice, steps, came-back rule)

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Add the new numbers to the config spec

**Files:**
- Modify: `tests/FunnelRules.spec.luau` (append two tests, keep the file's own returned table)

- [ ] **Step 1: Add tests before the closing `}` of the returned table**

```lua
	["every floor step names a real floor and a real step"] = function()
		local Locations = require(Shared.Config.Locations)
		for floor, id in Config.floorSteps do
			T.truthy(Locations[floor], "floor " .. floor)
			T.truthy(FunnelRules.stepNumber(id) > 0, id)
		end
	end,

	["step ids and names are unique"] = function()
		local ids, names = {}, {}
		for _, step in Config.steps do
			T.equal(ids[step.id], nil, step.id)
			T.equal(names[step.name], nil, step.name)
			ids[step.id], names[step.name] = true, true
		end
	end,
```

- [ ] **Step 2: Run** `bash tools/check.sh`. Expected: PASSED.
- [ ] **Step 3: Commit**

```bash
git add tests/FunnelRules.spec.luau
git commit -m "Stranger test: spec the floor steps and unique step names

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Prove the control group against the real `GuestRoll`

This is the one assumption that crosses plans: with `rarityOn` off, plan 1's `GuestRoll` rolls only commons and ignores a forced rarity. It needs plan 1's `Economy/GuestRoll` and `Config/GuestRarity`.

**Files:**
- Create: `tests/RarityGroup.spec.luau`

- [ ] **Step 1: Write the spec**

```lua
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local FunnelRules = require(Shared.Economy.FunnelRules)
local GuestRoll = require(Shared.Economy.GuestRoll)
local Locations = require(Shared.Config.Locations)
local Rng = require(Shared.Util.Rng)
local T = require(script.Parent.TestUtil)

return {
	["inside asGroup control every floor's odds are 100 percent common, even with luck"] = function()
		FunnelRules.asGroup("control", function()
			for floor = 1, #Locations do
				T.near(GuestRoll.odds(floor, 2.5).common, 100, 1e-9, "floor " .. floor)
			end
		end)
	end,

	["a control player never rolls anything above common"] = function()
		FunnelRules.asGroup("control", function()
			for floor = 1, #Locations do
				for step = 0, 999 do
					T.equal(GuestRoll.rarity(step / 1000, floor, 2.5), "common", "floor " .. floor .. " r " .. step)
				end
			end
		end)
	end,

	["a control player's guest stays common even when a rare is asked for"] = function()
		local guest = FunnelRules.asGroup("control", function()
			return GuestRoll.guest(Rng.new(7), 2, 3, 1, "rare")
		end)
		T.equal((guest :: any).rarity, "common")
	end,

	["a rarity player on floor 3 has odds above common, and they add up"] = function()
		local odds = FunnelRules.asGroup("rarity", function()
			return GuestRoll.odds(3, 1)
		end) :: any
		T.truthy(odds.common < 100)
		local total = 0
		for _, chance in odds do
			total += chance
		end
		T.near(total, 100, 1e-6)
	end,

	["the switch is back on after every control call"] = function()
		FunnelRules.asGroup("control", function()
			return GuestRoll.odds(1, 1)
		end)
		T.equal(Balance.Guests.rarityOn, true)
	end,
}
```

- [ ] **Step 2: Run** `bash tools/check.sh`.
Expected: PASSED. **If the third test fails** (the forced rare is not ignored when the switch is off), or any other of them: do not edit `GuestRoll.luau`, `GuestLine.luau` or `GuestRarity.luau` (plan 1's files). Stop, and write the exact failure in the report: the control group then needs a per-call `rarityOn` (or "ignore `atLeast`") in plan 1's modules, which is plan 1's decision.

- [ ] **Step 3: Commit**

```bash
git add tests/RarityGroup.spec.luau
git commit -m "Stranger test: spec that a control player's guests are all common, through the real GuestRoll

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 4: The Funnel service

**Files:**
- Create: `src/server/Services/Funnel.luau`

Rules applied (vault, skill `fwjelaa-datastore-safety`): every DataStore call in `pcall` with bounded retries; `UpdateAsync`, never `SetAsync`; no yield inside a transform; a failed read is never "a new player" (that record is never saved); save on leave and in `BindToClose` (not held open in Studio); analytics are server-only, in `pcall`, fields from a small fixed set.

- [ ] **Step 1: Write the service**

```lua
--!strict
-- The stranger test's funnel (docs/superpowers/plans/2026-11-17-guests-who-stay-6-stranger-test.md): one record per
-- player in the test experience's own DataStore (group, visits, minutes played, the time of every step), and the same
-- steps sent to AnalyticsService. Other services call `reach(player, stepId)`, `groupFor(player)`, `peekGroup(player)` and `note(...)`; none of them yields; this one never
-- requires Door (Door requires this).

local AnalyticsService = game:GetService("AnalyticsService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Funnel)
local FunnelRules = require(ReplicatedStorage.Shared.Economy.FunnelRules)
local Locations = require(ReplicatedStorage.Shared.Config.Locations)
local Progression = require(script.Parent.Progression)
local Shop = require(script.Parent.Shop)

local Funnel = {}

type Entry = {
	userId: number,
	record: FunnelRules.Record,
	persist: boolean, -- false: the stored record could not be read, so this copy is never written
	flushQueued: boolean,
}

local entries: { [Player]: Entry } = {}
local early: { [Player]: { string } } = {} -- steps reached before the record had loaded (set the moment a player joins)
local served: { [Player]: FunnelRules.Group } = {} -- the provisional group Door applied before the record loaded
local store: DataStore? = nil
local inFlight = 0 -- writes that have started and not finished (BindToClose waits for them)

local function key(userId: number): string
	return Config.keyPrefix .. tostring(userId)
end

local function getStore(): DataStore?
	if RunService:IsStudio() and not Config.storeInStudio then
		return nil
	end
	if store then
		return store
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.storeName)
	end)
	if ok then
		store = result
	else
		warn("[Funnel] no DataStore: " .. tostring(result))
	end
	return store
end

-- Runs `work` up to Config.saveRetries times with a growing wait. Returns whether it worked.
local function retry(work: () -> ()): boolean
	for attempt = 1, Config.saveRetries do
		local ok, err = pcall(work)
		if ok then
			return true
		end
		warn(string.format("[Funnel] attempt %d failed: %s", attempt, tostring(err)))
		if attempt < Config.saveRetries then
			task.wait(2 ^ attempt)
		end
	end
	return false
end

local function safe(work: () -> ())
	local ok, err = pcall(work)
	if not ok then
		warn("[Funnel] analytics: " .. tostring(err))
	end
end

-- Fixed, tiny sets only (the group, a step id): never a user id or free text (vault: Analytics and Funnels).
local function fields(first: string, second: string?): { [string]: string }
	local out = { [Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = first }
	if second then
		out[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = second
	end
	return out
end

-- The player's record: read it, or create it and pick its group. A failed read gives a copy that is never saved.
local function loadRecord(player: Player): (FunnelRules.Record, boolean)
	local now = os.time()
	local fallback = FunnelRules.fallbackGroup(player.UserId, Config.forcedGroup)
	local s = getStore()
	if not s then
		return FunnelRules.newRecord(fallback, now), false
	end
	local stored: any = nil
	if not retry(function()
		stored = s:GetAsync(key(player.UserId))
	end) then
		return FunnelRules.newRecord(fallback, now), false
	end
	if stored ~= nil then
		if FunnelRules.valid(stored) then
			return stored :: FunnelRules.Record, true
		end
		warn("[Funnel] a stored record is not usable, not touching it: " .. key(player.UserId))
		return FunnelRules.newRecord(fallback, now), false
	end
	-- A new player: the counter picks the smaller group.
	local group: FunnelRules.Group = fallback
	retry(function()
		s:UpdateAsync(Config.metaKey, function(old: any)
			local meta, picked = FunnelRules.enrol(if type(old) == "table" then old else nil, player.UserId, Config.forcedGroup)
			group = picked
			return meta
		end)
	end)
	local created: any = nil
	local ok = retry(function()
		created = s:UpdateAsync(key(player.UserId), function(old: any)
			if FunnelRules.valid(old) then
				return old -- another server made it first
			end
			return FunnelRules.newRecord(group, now)
		end)
	end)
	if ok and FunnelRules.valid(created) then
		return created :: FunnelRules.Record, true
	end
	return FunnelRules.newRecord(group, now), false
end

-- Writes the player's record (merged with whatever is stored). Yields.
local function flush(entry: Entry)
	local s = getStore()
	if not s or not entry.persist then
		return
	end
	retry(function()
		s:UpdateAsync(key(entry.userId), function(old: any)
			return FunnelRules.merge(old, entry.record)
		end)
	end)
end

local function queueFlush(entry: Entry)
	if entry.flushQueued then
		return
	end
	entry.flushQueued = true
	task.delay(Config.flushSeconds, function()
		entry.flushQueued = false
		flush(entry)
	end)
end

-- Marks a step reached for the player (first time only) and sends it to AnalyticsService (forward-only).
-- Safe to call at any time: before the record has loaded the step waits and is replayed.
function Funnel.reach(player: Player, stepId: string)
	local entry = entries[player]
	if not entry then
		local waiting = early[player]
		if waiting and player.Parent then
			table.insert(waiting, stepId)
		end
		return
	end
	local isNew, send = FunnelRules.reach(entry.record, stepId, os.time())
	if not isNew then
		return
	end
	if send then
		local number = FunnelRules.stepNumber(stepId)
		safe(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(
				player,
				number,
				Config.steps[number].name,
				fields(entry.record.group)
			)
		end)
	end
	queueFlush(entry)
end

-- The group to roll with, never yielding. The player's own once the record has loaded; before that the provisional
-- group (UserId parity, or Config.forcedGroup), which is remembered so that a NEW record takes it (onJoin).
function Funnel.groupFor(player: Player): FunnelRules.Group
	local entry = entries[player]
	if entry then
		return entry.record.group
	end
	local group = served[player] or FunnelRules.fallbackGroup(player.UserId, Config.forcedGroup)
	served[player] = group
	return group
end

-- The same, without remembering a provisional group: for attributes and checks that are not a roll.
function Funnel.peekGroup(player: Player): FunnelRules.Group
	local entry = entries[player]
	if entry then
		return entry.record.group
	end
	return served[player] or FunnelRules.fallbackGroup(player.UserId, Config.forcedGroup)
end

-- A one-off analytics event with the player's group (never a user id): for example "VipLineCleared".
function Funnel.note(player: Player, eventName: string, value: number)
	safe(function()
		AnalyticsService:LogCustomEvent(player, eventName, value, fields(Funnel.peekGroup(player)))
	end)
end

-- The player's record, for tests and the dev tools.
function Funnel.recordOf(player: Player): FunnelRules.Record?
	local entry = entries[player]
	return if entry then entry.record else nil
end

local onJoin: (Player) -> ()

-- Called the moment a player is seen, before onJoin's yields: steps fired from now on wait in `early`.
local function track(player: Player)
	if early[player] == nil and entries[player] == nil then
		early[player] = {}
		task.spawn(onJoin, player)
	end
end

onJoin = function(player: Player)
	local record, persist = loadRecord(player)
	if not player.Parent then
		early[player] = nil
		served[player] = nil
		return -- they left while it loaded
	end
	-- A new record takes the provisional group Door already rolled with; an old one keeps its own, and a switch is logged.
	local applied = served[player]
	FunnelRules.adopt(record, applied)
	if applied and applied ~= record.group then
		safe(function()
			AnalyticsService:LogCustomEvent(player, "GroupSwitched", 1, fields(applied, record.group))
		end)
	end
	served[player] = nil
	local cameBack = FunnelRules.join(record, os.time())
	local entry: Entry = { userId = player.UserId, record = record, persist = persist, flushQueued = false }
	entries[player] = entry
	safe(function()
		AnalyticsService:LogCustomEvent(player, "RarityGroup", 1, fields(record.group))
	end)
	Funnel.reach(player, "joined")
	if cameBack then
		Funnel.reach(player, "cameBack")
	end
	for _, stepId in early[player] or {} do
		Funnel.reach(player, stepId)
	end
	early[player] = nil
	queueFlush(entry)
end

local function onLeave(player: Player)
	early[player] = nil
	served[player] = nil
	local entry = entries[player]
	if not entry then
		return
	end
	entries[player] = nil
	FunnelRules.leave(entry.record, os.time())
	local minutes = math.floor(entry.record.playSeconds / 60)
	safe(function()
		AnalyticsService:LogCustomEvent(
			player,
			"SessionEnd",
			minutes,
			fields(entry.record.group, FunnelRules.furthest(entry.record))
		)
	end)
	inFlight += 1 -- counted now, so BindToClose sees it before the task runs
	task.spawn(function()
		flush(entry)
		inFlight -= 1
	end)
end

function Funnel.start()
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(onLeave)

	-- Studio's DevTools also fires Shop.bought (a cheat), which gives a fake firstItem in dev only: a live server has no cheat.
	Shop.bought:connect(function(state)
		Funnel.reach(state.player, "firstItem")
	end)
	Progression.moved:connect(function(state)
		for index, location in Locations do
			if location.id == state.locationId then
				local stepId = Config.floorSteps[index]
				if stepId then
					Funnel.reach(state.player, stepId)
				end
				return
			end
		end
	end)

	if not RunService:IsStudio() then -- never hold Studio's Stop open (skill: fwjelaa-datastore-safety, step 6)
		game:BindToClose(function()
			local deadline = os.clock() + 10
			while inFlight > 0 and os.clock() < deadline do
				task.wait(0.1)
			end
		end)
	end
end

return Funnel
```

Only leave-saves are counted in `inFlight`: `BindToClose` must wait for those; the delayed saves of a player who is still in are superseded by that player's leave-save.

- [ ] **Step 2: Check** `bash tools/check.sh`. Expected: rojo ok, selene ok (no unused variables: `Locations`, `Players`, `RunService` are all used), stylua ok (run `stylua src/server/Services/Funnel.luau` if it only complains about formatting), PASSED.

- [ ] **Step 3: Commit**

```bash
git add src/server/Services/Funnel.luau
git commit -m "Stranger test: Funnel service (record in its own DataStore, analytics steps, group lookup)

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Start it from `Main.server.luau`

**Files:**
- Modify: `src/server/Main.server.luau` (ownership change: no plan owns it)

- [ ] **Step 1: Re-read the file (another plan may have changed it), then add the require in alphabetical place, after `Events`:**

```lua
local Funnel = require(script.Parent.Services.Funnel)
```

and the start right after `Guard.start()`:

```lua
Funnel.start() -- before the plots: a joining player's group must be known when their door begins
```

- [ ] **Step 2:** `bash tools/check.sh`. Expected: PASSED.
- [ ] **Step 3: Commit**

```bash
git add src/server/Main.server.luau
git commit -m "Stranger test: start the Funnel service

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Door: the control group and the three steps (runs after plan 5, ownership change)

**Files:**
- Modify: `src/server/Services/Door.luau` (written by plans 2, 3, 4, 5; **re-read it in full first**, and check `git log -3 -- src/server/Services/Door.luau` shows plan 5 merged, otherwise stop)

By the contract, Door calls `GuestLine.new`, `GuestLine.tick`, `GuestLine.letIn`, `GuestLine.swap`, `GuestLine.turnAway`, `GuestRoll` (plan 5's VIP rolls) and publishes `GuestNotice`. Use the names that are actually in the file; the contract names are the fallback. Every edit below is small.

- [ ] **Step 1: Find the places**

Run:

```bash
grep -n "GuestLine.new\|GuestLine.tick\|GuestLine.letIn\|GuestLine.swap\|GuestLine.turnAway\|GuestRoll\.\|luck\|function Door.begin\|function Door.stop\|PlayerRemoving" src/server/Services/Door.luau
```

Expected: one `GuestLine.new` (in `Door.begin` or its helper), one `GuestLine.tick`, the let-in, swap and turn-away calls, plan 4's luck variable, plan 5's VIP roll(s) via `GuestRoll`.

- [ ] **Step 2: Requires** (top of the file, with the other requires):

```lua
local Funnel = require(script.Parent.Funnel)
local FunnelRules = require(ReplicatedStorage.Shared.Economy.FunnelRules)
```

`Door.begin` must **not** yield (it runs inside the `Plots.assign` chain): this plan never makes it wait. The group comes from `Funnel.groupFor(player)` at the moment of each roll (the player's own once their record has loaded, otherwise the provisional parity group), so there is no per-player table in `Door` and nothing to clear in `Door.stop` or `PlayerRemoving`.

- [ ] **Step 3: Nothing to change in `Door.begin` for the group.** Skip to Step 4.

- [ ] **Step 4: The rolls.** Wrap every roll **that `Door` makes** (they are pure and do not yield) so a control player's rolls are all common: `GuestLine.tick` (which also decides the forced first rare, so `GuestLine.new` needs no change). Plan 5's VIP-line rolls are **not** in `Door` (they run in `PlayerData` at join), so they are handled by Step 5b. The values come back as `any`, so write them as locals:

```lua
local left: any, arrived: any = FunnelRules.asGroup(Funnel.groupFor(state.player), function()
	return GuestLine.tick(door, now, capacity(state), floorIndex, luck)
end)
```

Use the variables the file already has for `door`, `now`, `floorIndex` and `luck` (the argument order is the contract's signature) and keep whatever the file does with the results.

- [ ] **Step 5: The three steps**, each one line, after the call succeeded:

```lua
-- tick returned an arrival that is rare or better:
if arrived and arrived.rarity ~= "common" then
	Funnel.reach(state.player, "firstRare")
end
-- a guest went in (E, the bouncer, or the second result of a swap):
Funnel.reach(state.player, "firstGuest")
-- the owner answered the make-room panel (swap or turn away, in the MakeRoom handler, after Guard accepted it):
Funnel.reach(state.player, "firstMakeRoom")
```

The `firstGuest` line goes where the code fires `Door.checkedIn` (or its plan-2 replacement) and after a successful swap.

- [ ] **Step 5b: Clear a control player's rare guests, and publish `RarityOn`.** Plan 5's `seatVip` (in `Door.begin`) puts the VIP line into the door's line, and a late-loading group can also be "control" after rolls under the provisional one. Add this helper next to `publish` (use the field names the file has: the contract's `GuestLine.State` has `line: { Waiting }`, each `Waiting` has `.guest`, and plan 2 gave `state.vipLine: { Types.Guest }`):

```lua
-- A control player gets no rare guest from anywhere (contract): take any out of the line and the VIP line. Returns how many.
local function purgeRare(state: PlayerState.State, door: GuestLine.State): number
	local removed = 0
	for index = #door.line, 1, -1 do
		if door.line[index].guest.rarity ~= "common" then
			table.remove(door.line, index)
			removed += 1
		end
	end
	for index = #state.vipLine, 1, -1 do
		if state.vipLine[index].rarity ~= "common" then
			table.remove(state.vipLine, index)
			removed += 1
		end
	end
	return removed
end
```

Call it (a) in `Door.begin` right after plan 5's `seatVip(...)` line and (b) at the top of the tick loop body, before `publish`, for every door:

```lua
if Funnel.peekGroup(player) == "control" then
	local removed = purgeRare(state, door)
	if removed > 0 then
		Funnel.note(player, "VipLineCleared", removed)
	end
end
```

(In `Door.begin` use `state.player` for `player`.) And in `publish`, with the other attributes:

```lua
state.plot:SetAttribute("RarityOn", Funnel.peekGroup(state.player) ~= "control")
```

`Funnel.peekGroup` never yields and does not remember a group, so it is safe in `publish`. The attribute is read by plan 3's guest list (the odds line is hidden when it is false).

- [ ] **Step 6: Check** `bash tools/check.sh`. Expected: PASSED (Door is not spec-tested; the types and lint are what this catches).

- [ ] **Step 7: Studio check in a test copy** (not Filip's open window; connect the Rojo plugin first, it was disconnected on 2026-11-10): follow `docs/studio-checklist.md`'s way of starting Play, then on the server (`execute_luau`):

```lua
local Funnel = require(game.ServerScriptService.Server.Services.Funnel)
local player = game.Players:GetPlayers()[1]
print(Funnel.groupFor(player), game:GetService("HttpService"):JSONEncode(Funnel.recordOf(player)))
```

Expected in Studio (no DataStore): a group by parity of the test user's id, a record with `steps.joined` set. Then force each group once: set `Config.forcedGroup` to `"control"` in a scratch edit of `src/shared/Config/Funnel.luau` (not committed), stop and play again, let the club fill and press E at the front desk 12 times over a few minutes (or the dev cheat from `docs/studio-checklist.md`): for `control` every guest in `LineGuests` decodes to rarity index 1 (`GuestLine.decode(plot:GetAttribute("LineGuests"))`) and the plot attribute `RarityOn` is `false` (for `rarity` it is `true`); to check the VIP clearing, give the test save a rare guest in `vipLine` (set `state.vipLine` by `execute_luau` before `Door.begin` runs, or save it in the test save and rejoin): for `control` it is gone from the line after a tick and the second guest is not rare; for `rarity` the second guest is rare and `steps.firstRare` appears. Revert the scratch edit (`git checkout src/shared/Config/Funnel.luau`).
Expected: both claims hold. Not play-tested = say so in the report.

- [ ] **Step 8: Commit**

```bash
git add src/server/Services/Door.luau
git commit -m "Stranger test: control group rolls only commons; Door reports the first rare, guest and make-room

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 7: The report script

**Files:**
- Create: `tools/funnel/report.luau`
- Create: `tools/funnel/sample.json`

The API key is an environment variable only (CLAUDE.md), never in chat or git. Reading needs a Creator Hub Open Cloud API key with DataStore read access for the test experience (Task 9's guide shows Filip how to make one).

- [ ] **Step 1: The fixture** `tools/funnel/sample.json` (four made-up players, no real ids):

```json
[
  { "id": "u1", "value": { "v": 1, "group": "rarity", "firstJoin": 1000, "lastJoin": 1000, "lastLeave": 2800, "sessions": 1, "playSeconds": 1800, "logged": 5, "steps": { "joined": 1000, "firstItem": 1060, "firstGuest": 1200, "firstRare": 1210, "firstMakeRoom": 1500, "floor2": 1900 } } },
  { "id": "u2", "value": { "v": 1, "group": "rarity", "firstJoin": 5000, "lastJoin": 5000, "lastLeave": 5600, "sessions": 1, "playSeconds": 600, "logged": 3, "steps": { "joined": 5000, "firstItem": 5100, "firstGuest": 5300 } } },
  { "id": "u3", "value": { "v": 1, "group": "control", "firstJoin": 2000, "lastJoin": 90000, "lastLeave": 90600, "sessions": 2, "playSeconds": 2400, "logged": 8, "steps": { "joined": 2000, "firstItem": 2100, "firstGuest": 2300, "firstMakeRoom": 2800, "floor2": 3500, "floor3": 4400, "cameBack": 90000 } } },
  { "id": "u4", "value": { "v": 1, "group": "control", "firstJoin": 3000, "lastJoin": 3000, "lastLeave": 3300, "sessions": 1, "playSeconds": 300, "logged": 2, "steps": { "joined": 3000, "firstItem": 3100 } } }
]
```

- [ ] **Step 2: The script**

```lua
--!nocheck
-- Prints the stranger test's funnel (docs/stranger-test.md). Two ways to give it the records:
--   lune run tools/funnel/report.luau -- --file tools/funnel/sample.json
--   ROBLOX_API_KEY=... lune run tools/funnel/report.luau -- <universeId>
-- The key is an Open Cloud API key with DataStore read access, kept in an environment variable only.
-- The second way reads the DataStore "StrangerTest_v1" (Config/Funnel) with the v2 list-entries endpoint. The docs
-- page does not show the reply, so when it is not the shape expected the script prints the raw reply and stops.

local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")

local STEPS = { "joined", "firstItem", "firstGuest", "firstRare", "firstMakeRoom", "floor2", "floor3", "cameBack" }
local STORE = "StrangerTest_v1"

local function median(list)
	table.sort(list)
	local n = #list
	if n == 0 then
		return 0
	end
	if n % 2 == 1 then
		return list[(n + 1) // 2]
	end
	return (list[n // 2] + list[n // 2 + 1]) / 2
end

local function furthest(steps)
	local best = "none"
	for _, id in STEPS do
		if steps[id] then
			best = id
		end
	end
	return best
end

local function loadFile(path)
	return serde.decode("json", fs.readFile(path))
end

local function loadCloud(universeId)
	local key = process.env.ROBLOX_API_KEY
	if not key or key == "" then
		error("Set ROBLOX_API_KEY (an Open Cloud key with DataStore read) in the environment.")
	end
	local entries = {}
	local pageToken = nil
	repeat
		local url = string.format(
			"https://apis.roblox.com/cloud/v2/universes/%s/data-stores/%s/entries?maxPageSize=100",
			universeId,
			STORE
		)
		if pageToken then
			url ..= "&pageToken=" .. pageToken
		end
		local reply = net.request({ url = url, headers = { ["x-api-key"] = key } })
		local body = serde.decode("json", reply.body)
		if not reply.ok or type(body) ~= "table" or type(body.dataStoreEntries) ~= "table" then
			print("Unexpected reply (" .. tostring(reply.statusCode) .. "): " .. reply.body)
			process.exit(1)
		end
		for _, entry in body.dataStoreEntries do
			table.insert(entries, entry)
		end
		pageToken = body.nextPageToken
		if pageToken == "" then
			pageToken = nil
		end
	until not pageToken
	return entries
end

local args = process.args
local entries
if args[1] == "--file" and args[2] then
	entries = loadFile(args[2])
elseif args[1] then
	entries = loadCloud(args[1])
else
	print("Usage: --file <path.json>  or  <universeId> (with ROBLOX_API_KEY set)")
	process.exit(1)
end

local players = {}
for _, entry in entries do
	local id = tostring(entry.id or entry.path or "?")
	local value = entry.value
	if string.sub(id, 1, 1) == "u" and type(value) == "table" and value.group then
		table.insert(players, { id = id, record = value })
	elseif string.sub(id, 1, 1) == "u" then
		print("Skipped (no value in the reply, check the raw entry): " .. id)
	end
end
table.sort(players, function(a, b)
	if a.record.group ~= b.record.group then
		return a.record.group < b.record.group
	end
	return a.id < b.id
end)

print("PLAYERS")
for _, player in players do
	local r = player.record
	print(
		string.format(
			"%s  %-7s  sessions %d  play %5.1f min  last step %s",
			player.id,
			r.group,
			r.sessions,
			r.playSeconds / 60,
			furthest(r.steps)
		)
	)
	local parts = {}
	for _, id in STEPS do
		local at = r.steps[id]
		if at then
			table.insert(parts, string.format("%s +%.1f min", id, (at - r.firstJoin) / 60))
		end
	end
	print("    " .. table.concat(parts, " | "))
end

print("")
print("GROUPS")
for _, group in { "rarity", "control" } do
	local minutes, reached, cameBack, n = {}, {}, 0, 0
	for _, player in players do
		if player.record.group == group then
			n += 1
			table.insert(minutes, player.record.playSeconds / 60)
			for _, id in STEPS do
				if player.record.steps[id] then
					reached[id] = (reached[id] or 0) + 1
				end
			end
			if player.record.steps.cameBack then
				cameBack += 1
			end
		end
	end
	print(string.format("%-7s n=%d  median play %.1f min  came back %d", group, n, median(minutes), cameBack))
	local parts = {}
	for _, id in STEPS do
		table.insert(parts, string.format("%s %d", id, reached[id] or 0))
	end
	print("  " .. table.concat(parts, " | "))
end
```

- [ ] **Step 3: Run it on the fixture**

Run: `lune run tools/funnel/report.luau -- --file tools/funnel/sample.json`
Expected (the group lines must match exactly, the player lines have the four ids sorted by group then id):

```
PLAYERS
u3  control  sessions 2  play  40.0 min  last step cameBack
    joined +0.0 min | firstItem +1.7 min | firstGuest +5.0 min | firstMakeRoom +13.3 min | floor2 +25.0 min | floor3 +40.0 min | cameBack +1466.7 min
u4  control  sessions 1  play   5.0 min  last step firstItem
    joined +0.0 min | firstItem +1.7 min
u1  rarity   sessions 1  play  30.0 min  last step floor2
    joined +0.0 min | firstItem +1.0 min | firstGuest +3.3 min | firstRare +3.5 min | firstMakeRoom +8.3 min | floor2 +15.0 min
u2  rarity   sessions 1  play  10.0 min  last step firstGuest
    joined +0.0 min | firstItem +1.7 min | firstGuest +5.0 min

GROUPS
rarity  n=2  median play 20.0 min  came back 0
  joined 2 | firstItem 2 | firstGuest 2 | firstRare 1 | firstMakeRoom 1 | floor2 1 | floor3 0 | cameBack 0
control n=2  median play 22.5 min  came back 1
  joined 2 | firstItem 2 | firstGuest 1 | firstRare 0 | firstMakeRoom 1 | floor2 1 | floor3 1 | cameBack 1
```

(Column padding may differ by a space; the numbers must match. "control" sorts before "rarity" in the player list.) If a number differs, fix the script, not the fixture.

- [ ] **Step 4: Run** `bash tools/check.sh` (Selene and StyLua cover `tools`). Expected: PASSED. If Selene rejects `@lune/*` requires, look at how `tools/cloud/runspecs.luau` passes (it uses the same requires) and mirror its header.

- [ ] **Step 5: Commit**

```bash
git add tools/funnel/report.luau tools/funnel/sample.json
git commit -m "Stranger test: report script that prints the funnel from the DataStore or a file

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 8: Dry run in the published test experience (needs Filip)

This is the only way to prove the DataStore record, the analytics call and the report script on the real thing. Events from Studio are not sent; they come from published servers only (vault "Measuring Onboarding"). Filip follows `docs/stranger-test.md` section 3 (publish) once with his own account, then section 8 (the report), and a second account if he has one.

- [ ] **Step 1: Filip publishes the test experience** (guide section 3). Rojo plugin connected first; the code is Rojo-synced, the models are in the place file.
- [ ] **Step 2: Filip plays 10 minutes**: buys items, lets guests in, answers the make-room panel once, then leaves. He notes his Roblox user id (Creator Hub shows it on the profile page URL).
- [ ] **Step 3: Filip makes the API key** (guide section 8) and runs: `ROBLOX_API_KEY=... lune run tools/funnel/report.luau -- <universeId>` (PowerShell: `$env:ROBLOX_API_KEY = "..."` first).
Expected: one player row with a group, `sessions 1`, a play time near his, and the steps he actually did. If the reply is "Unexpected reply", the script printed it: send the text (without the key) to the agent, who fixes the script's parsing and re-runs.
- [ ] **Step 4: Filip plays again the next day** (6+ hours later, a later UTC day). Re-run the report. Expected: `sessions 2` and a `cameBack` step.
- [ ] **Step 5: Check Creator Hub analytics** the next day (guide section 6): the onboarding funnel may show his steps. If it shows nothing for a few days with 1 player, that is expected: it is why the DataStore record exists.
- [ ] **Step 6: Delete the dry-run data** (guide section 10), then set `forcedGroup` back to nothing if it was set.

---

### Task 9: Write `docs/stranger-test.md` (Filip's guide)

**Files:**
- Create: `docs/stranger-test.md` (exactly the text between the markers below)

- [ ] **Step 1: Create the file with this content**

`````markdown
# The stranger test: a plain-words guide for Filip

Written 2026-11-17 for plan 6 of "Guests who stay". Everything here is for you, not for code.

## 1. What this test is, and what it can't tell you

You let 6-8 people who have never seen the game play it, and you watch. The question is simple: **do they stop at
"waiting for money", and does the rare guest you keep make them want more?** Half of them get a game where every guest
is a plain common guest (guests still stay and still get better on every floor). The other half get the full thing:
rare guests, the make-room choice. You compare the two halves.

What it can tell you: whether people understand the game in 5 minutes, where they get bored, whether the first rare
guest feels like an event, whether anybody comes back on their own the next day.

What it cannot tell you: anything exact. 4 against 4 players is not a statistic. One player more or less changes every
number, so you decide on stories and on big differences, not on small ones. Friendly testers are also politer than real
players, so a "nice" answer counts for less than something you saw them do.

## 2. Safety and privacy, before anything else

- **Who may play.** The vault's note "Publishing an Experience" says a brand-new Roblox game is first released only to players aged 16 and over who have done Roblox's
  age check, and that games for younger players need a separate Roblox evaluation. **Check this on the screen when you publish: it is from the vault, not confirmed, and Roblox changes these rules.** So the
  test place is **private** and only the people you add can play. On the Creator Hub page where you add testers
  ("Manage Audience", then the "Playtest" tab; the vault says up to 10 early testers, **check the number on the screen**) Roblox tells you if a person can't be added. If
  it refuses someone, that person can't play: do not look for a way around it.
- **Young players.** The game is meant for kids, but this test is not the place to start with strangers' children.
  Use adults (16+, aged-checked accounts) first. If you want a child to try it, only a child you know, with a parent
  sitting beside them who has said yes. Never message a child you don't know to ask them to test. Never ask for
  a name, a school, an address, a photo or a phone number.
- **What is recorded.** Only game numbers: which group, how many minutes, which steps. No chat, no names, no screen
  recording unless the person says yes first, in words, before you start. The records are keyed by Roblox user id
  (you need that to match a player to your notes). Keep your notes on paper or in a file that is not in git, and never
  paste user ids or usernames into the repository or into a chat with an AI.
- **Delete it afterwards.** Section 10 says how. Tell testers up front that you will.
- **Money.** The game has no Robux in it. Do not offer Robux as payment for testing: it is tangled with Roblox's rules,
  and a thank-you message is enough.

## 3. Publish the test version

You do this once. Roblox menu names change; the steps below use the names the vault note "Publishing an Experience"
gives, so if a button is called something slightly different, look for the same idea.

1. **Open the game place "grow a club" in Studio and connect the Rojo plugin** (the plugin in that place was
   disconnected on 2026-11-10). In a terminal in `C:\Users\filip\dj-game` run `rojo serve`, then in Studio's Plugins
   tab press Rojo, then Connect. This puts the newest code in the place. Without it the test runs old code.
2. **Make a separate experience, never publish over your main one.** File menu, "Publish to Roblox As...", choose
   **Create new experience**. Name it "DJ Club Test". The models stay (they are in the place file). A new experience is
   a new "universe", so its saves and its funnel records are separate from your real ones. This needs you to be signed
   in with your Roblox account (your sign-in, I can't do it) and (the vault's note says, **check this on the screen**) the account must be at least 2 days old and have its
   age check done.
3. **Keep it private.** Creator Hub (create.roblox.com) > your experience > the page for publishing/audience
   ("Manage Audience"): leave it **private**. Open the **Playtest** tab and add your testers by their Roblox
   username when you have them (up to 10). You can also turn on "friends only".
4. **Answer the content question** Roblox asks on first publish. Honest answers: no alcohol, no real brands, no chat
   features of your own. Read the screen; if it asks something this guide doesn't cover, stop and ask.
5. **Check the test switches.** In the place, the game code only enables dev cheats in Studio, so a published game has
   none. Check one thing by hand: in `src/shared/Config/Funnel.luau` the line `Funnel.forcedGroup` must be empty (no
   `"rarity"` or `"control"` after it), otherwise every new player gets the same group.
6. **Do the dry run yourself** (plan 6, Task 8): play the test place 10 minutes with your own account, then run the
   report (section 8) and check you appear in it. Then play again a day later and check "came back" shows. Fix what
   the dry run shows before a stranger sees it.

## 4. Where to find 6-8 players you don't know (honestly)

You have no money, so these are the realistic ways, best first:

1. **People one step away from you.** Friends of friends, classmates, people from a course or a university group,
   neighbours' older siblings. They are strangers to the game, not to you. They will be a bit polite. This is the
   easiest way to get 16+ players and it works.
2. **A swap with other Roblox makers.** The Roblox Developer Forum and Roblox developer communities have feedback and
   "playtest swap" places: you test their game for 20 minutes, they test yours. Makers are not your final audience
   (they know how Roblox games work and will forgive a lot), but they give honest, sharp comments. Two or three of
   these are plenty. You contact them on those sites, not inside the game.
3. **Your own followers or a small post** on your own social accounts, asking for "16+ testers, 30 minutes". Expect a
   few replies and fewer who actually show up. Say a time and a date, and confirm the day before.

Be honest with yourself about three things. Getting the 8th person is the hard part; 6 is fine. The people you can reach
are older than your game's audience: if the game only works for adults, that still tells you something, but it does
not prove it works for 10-year-olds. And do not pay your testers in Robux (section 2).

Aim for people who play Roblox tycoons or similar games. Mix phone and PC if you can, because the game has to work on
a phone. Split them yourself only if you must: the game puts each new player in a group by itself, level (4 and 4).

## 5. Run a session (about 40 minutes per player; start with 1 or 2 at a time)

Do the sessions in a call or in person so you can watch. Ask if you may watch their screen; if they say no, ask them to
tell you what they do.

**Before:** they have a Roblox account, can join the test place from a link or your invite, and know they can stop any
time. Say: "I'm testing the game, not you. If something is confusing, that's my fault. I'll stay quiet while you
play, and I'll ask some questions at the end." Do not explain the game. Do not say what the goal is.

**While they play (25-30 minutes):** say nothing for the first 3 minutes unless they are stuck for more than 60
seconds. Then give the smallest hint you can and write down that you had to. Ask them to say what they think out loud.
Write down the time on the clock for each of these (a column per player):

| Moment | What it tells you |
| --- | --- |
| first thing they press | is the start clear |
| first time they buy an item and what they said | the first reward lands |
| first guest they let in (how they found the key) | the front desk is understandable |
| first rare guest: did they notice, what did they say | the hook, in the full group |
| first time the make-room panel opened: did they read it, what did they pick, how long | is choosing fun or a chore |
| the first time they look away, sigh, or check their phone | boredom |
| the first time they say "waiting" or "when do I get more" | the wall |
| where they stop, and what they say when they stop | the answer to the whole test |

**Questions after** (read them as they are, write the answers word for word):

1. In your own words: what is this game? (one sentence)
2. When did you first want to stop? What was happening?
3. What was the best moment? What was the most boring?
4. Did anything surprise you? (do not say "guest" or "rare" first)
5. Did you notice a guest that looked different? What did you think? (rarity group only; for the control group ask:
   "what would make the guests more interesting?")
6. When the game asked you to choose who goes home, how did it feel? (only if it came up)
7. Would you play this again tomorrow? Why or why not? What would make you?
8. Did it work well on your device? Anything slow, small, or hard to press?

**The next day:** do not remind them. Do not message "are you coming back?". If they open the game by themselves, the
record shows it ("cameBack"). That is the strongest sign you can get. You may thank them in a normal message after 48
hours and ask question 7 again.

## 6. How the game remembers what they did

Each player gets one small record in the test experience: which group they are in, how many visits, how many minutes,
and the time of each step: joined, first item bought, first guest let in, first rare guest seen, first make-room
choice, floor 2, floor 3, came back. "Left the game" is not a step: it is saved as minutes played.

The group is picked when a player joins for the first time: the group with fewer players gets them, so 8 players end up
4 and 4. The group stays the same on day 2.

Roblox's own dashboard also gets the steps, but with so few players it may show nothing for days. That is why the game
keeps its own record.

## 7. Reading the result

Run the report (section 8). It prints one line per player and then the two groups side by side. Read it like this:

| You see | It probably means |
| --- | --- |
| many players stop before firstItem | the start is unclear. Fix this before anything else. |
| they buy items but stop before firstGuest | the front desk / E is not understood |
| most stop between firstGuest and floor2 | the wall inside floor 1: "waiting for money" |
| rarity group reaches firstMakeRoom, and answers to question 5/6 are warm | the hook works |
| rarity group stops at the same step and time as control | the rare guest is not the hook |
| floor3 reached by few | the pace of floors 2 and 3 is too slow |
| cameBack empty for everyone | nothing brings them back, whatever the groups did |

Look at play minutes next to the steps: a player who played 30 minutes and reached floor 3 is a good result; one who
played 6 minutes and stopped is the bad one. Look at the notes before the numbers.

## 8. Reading the result with the report script

1. In Creator Hub create an **API key**: create.roblox.com > Credentials (the "Open Cloud" API keys), new key, give it
   the DataStore permission to **read** your test experience only, and no write. Copy it. **Never paste it into chat, a
   file in the repository or a message.** Treat it like a password. (You must be signed in to do this; I can't.)
2. Find the **universe id** of the test experience: Creator Hub, your test experience, the number in the page address
   or in the experience's settings.
3. In PowerShell, in the project folder:

   ```powershell
   $env:ROBLOX_API_KEY = "paste the key here"
   lune run tools/funnel/report.luau -- 1234567890
   ```

   (replace the number with your universe id). The key only lives in that window. Close it when you are done.
4. You will see the players block and the groups block. Copy the text into a file outside git for your notes.

## 9. The decision: go on to plan 7, or stop and rethink

Plan 7 is the 13 guest looks in Blender: a lot of work. Spend it only if the test says the hook is real. Decide by
the rules below, written before you see the numbers, with 8 players in two groups of 4. If you got only 6, use the same
rules and treat each number as one player more or less.

**GO to plan 7** when all four are true:
1. At least 5 of 8 played 20 minutes or more, and at least 5 of 8 reached floor 2 (and at least 3 reached floor 3).
2. In the rarity group at least 3 of 4 noticed the first rare guest without being asked (notes + question 5), and at
   least 3 of 4 made a make-room choice (firstMakeRoom).
3. The rarity group is not worse than the control group by more than one player on floor 2 and on median minutes.
4. At least 2 of 8 came back on their own (cameBack), or at least 4 of 8 gave a specific reason for tomorrow in
   question 7 ("I want to see if I get another X").

**STOP and rethink** (do not build the 13 looks) when any of these is true:
- 5 or more of 8 stop before floor 2 and in question 2 say it was slow, boring or "waiting". The wall inside floor 1 is
  the problem, and looks won't fix it: go back to the pacing numbers (plan 1's simulator) and the first minutes.
- The rarity group does the same as the control group (same steps, same minutes) and nobody mentions the rare guest. Rare
  guests are not the hook: reread `docs/superpowers/specs/2026-11-17-guests-who-stay-design.md` ("Why") and talk it
  through before spending more.
- Nobody understood how to let a guest in or what the make-room panel wanted. That is a UI problem: fix and test again.

**In between** (for example condition 1 and 2 hold but nobody came back): do **not** start all 13 looks. Do only the 4 rare
looks (the first rare guest is seen in the first minute), then run the test again with 4 new players. A second small
test is cheaper than 13 models.

Write the decision, the numbers and two quotes from players in the plan's report so the choice is on record.

## 10. After the test

1. Thank everyone (a plain message, no Robux).
2. **Delete the test data.** In Creator Hub, open the test experience's Data Stores, find `StrangerTest_v1` and delete
   the entries (or the whole experience if you won't use it again). The player's own save for the game is in the same
   test experience; deleting the experience deletes it too.
3. Close the PowerShell window that held the API key and **delete the API key** in Creator Hub.
4. Remove people from the Playtest list.
5. Keep your notes without user ids or usernames.
`````

- [ ] **Step 2: Check it renders and the commands are right.** Read `docs/stranger-test.md` once; confirm the path `tools/funnel/report.luau` and the file `src/shared/Config/Funnel.luau` exist. Do not paste any user id into it.
- [ ] **Step 3: Commit**

```bash
git add docs/stranger-test.md
git commit -m "Stranger test: Filip's guide (publish, find players, run, read, decide)

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 10: Final check and report

- [ ] **Step 1:** `bash tools/check.sh`. Expected: PASSED, the new specs counted.
- [ ] **Step 2: Independent review** (contract rule 8): a fresh reviewer gets the spec, the contract, this plan and the diff (not the author's summary). Questions for them: (0) does `Door.begin` still never yield; (1) can a failed DataStore read ever write over a real record (it must not); (2) can a step fired before a player's record loads be lost (`early`); (3) does `BindToClose` wait for a leave-save; (4) does the control group get a rare guest any other way than a roll left outside `asGroup` (grep `GuestRoll` and `GuestLine.tick` in Door: every roll must be inside it, and none may yield); (5) are user ids anywhere except the DataStore key and the report. At most 2 rounds, then Filip decides.
- [ ] **Step 3: Report** as the contract asks: Changed / Verified (how) / NOT verified (needs Play or Filip: the DataStore path, the analytics call, the report against the real reply, the dry run) / Risks (Open Cloud reply shape and header not confirmed on the docs page; the `asGroup` switch depends on plan 1 ignoring `atLeast` when `rarityOn` is off, and flips a global config switch for one non-yielding call; the `Door` edit depends on the code plans 2-5 left) / Check in Play.
- [ ] **Step 4:** Tell Filip that the next move is his: do Task 8's dry run, then recruit (guide section 4).

---

## Self-review against the spec

- "Half get rarity switched off ... guests still stay and still get better per floor": Task 6 (the rolls inside `asGroup`). The commons keep their home floor because that is plan 1's rule and is untouched.
- "Watch whether they stop at waiting for money, and whether they come back the next day": steps, `SessionEnd`, `cameBack`, the report, and the guide's tables.
- "6-8 players who have never seen the game play floors 1-3": steps `floor2`, `floor3`; the guide's go criteria.
- Brief: funnel events (joined, first item bought, first guest let in, first rare guest, first make-room choice, floor 2, floor 3, left the game, came back next day): all there; "left the game" is the custom event `SessionEnd`, on purpose (decision 4).
- Brief: the control group as a per-player split with the file it must touch: `Services/Door` (ownership change flagged), plus `Main.server.luau`; luck 0 was the first idea and is impossible (plan 1: a luck below 1 counts as 1), hence `asGroup`.
- Spec "Testing": "Only Filip and real players can check" items are the ones the guide asks the testers.
- Type names match across tasks: `FunnelRules.Group`, `Record`, `Meta`, `enrol`, `fallbackGroup`, `newRecord`, `valid`, `stepNumber`, `reach`, `join`, `leave`, `furthest`, `merge`, `asGroup`; `Funnel.reach`, `groupFor`, `peekGroup`, `note`, and `FunnelRules.adopt`, `recordOf`, `start`.
