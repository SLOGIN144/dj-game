# Guests Who Stay 5: While You're Away Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** When a player rejoins, the club pays 3% of its income for the time they were away (up to 8 hours) into the register, rare guests who "came while you were gone" wait in a VIP line at the front desk, and one "Welcome back" card says so.

**Architecture:** A new pure module `Economy/Away` does all the arithmetic and is covered by specs: seconds away, cash, door rolls, the VIP line, and one function `Away.claim` that turns a loaded save into a settled save. `Services/PlayerData` runs `Away.claim` right after it loads a save and writes the whole claim (new `awayAt`, the VIP line and the cash in the register) in ONE write before anything is paid, then tells the owner once. `Services/PlayerState` carries the VIP line and writes `awayAt = os.time()` in every snapshot; `Services/Door` seats the VIP line at the front of the line with no patience and keeps the saved list current. A new `UI/WelcomeBack` shows the card, only when there is something to say, and only when nothing else is open or talking.

**Tech Stack:** Luau (`--!strict`), Rojo, Lune specs, Studio MCP for the final check.

**Spec:** `docs/superpowers/specs/2026-11-17-guests-who-stay-design.md`, section "While you're away".
**Contract:** `docs/superpowers/plans/2026-11-17-guests-who-stay-00-contract.md` (read it first; nothing in it is changed here).

## Vault rules this plan follows (cite them in the report)

Vault: `C:\Users\filip\OneDrive\Desktop\fwjelaa-vault-0.1.0\fwjelaa`.

- **"Retention and Return Hooks"**, "Common mistakes" and "Checklist" (read in full): server `os.time()` only, never the client clock; pay only after the claim is marked ("Mark, save, then pay"); soft rewards scale with the player's stage (the pay is a share of the club's own income); offline earnings capped, a fraction of active income, and none for a brand-new save (`awayAt = 0`); never more than one automatic pop-up at a time (the card waits for the dialogue, the shop and the other panels).
- **"Saving Correctly - Autosave and BindToClose"** ("Common mistakes", "Checklist"): never save defaults after a failed load (this plan only writes after a successful load, through `PlayerData.save`, which refuses unless this server holds the claim); no saving on every change (the claim write happens once per join, and only when there is something to pay or tell).
- **`skills/fwjelaa-datastore-safety/SKILL.md`**: one module writes player data (`PlayerData`); every grant at most once (the cash and the mark are one write); no yield inside an `UpdateAsync` transform (the claim is computed before the call); save writes go through the session lock; Studio must not reach live keys (the Studio check uses a test universe only).
- **"Testing Time-Based Features with a Controllable Clock"** and **"Offline Earnings"** (atlas): boundary cases for time features (zero, the cap, a clock that went backwards) are specs; QA time travel is done by editing the saved timestamp in the test universe, never by waiting.
- **"Running Many AI Agents on One Roblox Place"**: one writer per file; re-read a file right before editing; stage by path.
- **`.claude/skills/roblox-ui/SKILL.md`** for the card; `studio-mcp-testing-quirks` (memory) for the Studio check.

## Before you start

- [ ] **Plans 1, 2 and 4 must be done** (plan 5 waits for 4 because both change `Services/Door`). Check:

```bash
cd /c/Users/filip/dj-game
ls src/shared/Economy/GuestRoll.luau src/shared/Economy/GuestIncome.luau src/shared/Economy/GuestLine.luau src/shared/Config/GuestRarity.luau
grep -n "Away = {" -A5 src/shared/Config/Balance.luau
grep -n "AwayReport" src/shared/Remotes.luau
grep -n "awayAt\|vipLine\|SavedGuest\|function SaveSchema.guestsFromSaved\|function SaveSchema.guestsToSaved" src/shared/Data/SaveSchema.luau | head -20
grep -n "Decks.luck" src/server/Services/Door.luau
grep -n "function Income.perSecond" src/shared/Economy/Income.luau
grep -n "function GuestLine.join\|function GuestLine.new" src/shared/Economy/GuestLine.luau
```

Expected: the four files exist; `Balance.Away` with `maxSeconds`, `share`, `rollSeconds`, `vipLineMax`, `minSeconds`; `"AwayReport"` in `Remotes.luau`; `awayAt`, `vipLine`, `SavedGuest`, `guestsFromSaved` (saved list to guests numbered 1..n) and `guestsToSaved` in `SaveSchema.luau`; `Decks.luck` in `Door.luau` (plan 4); `Income.perSecond(locationId, bought)` unchanged; `GuestLine.join` and `GuestLine.new`. If any is missing, stop and say which plan is unfinished.
- [ ] **What plan 2 left in `PlayerState`.** Run:

```bash
grep -n "vipLine\|awayAt\|guests" src/server/Services/PlayerState.luau
```

Per the contract, plan 2 already gives `PlayerState.State` the fields `guests`, `vipLine` and `firstRare`, fills `vipLine` in `create` from `saved.vipLine`, and writes `guests`, `vipLine` and `awayAt` in `snapshot`. Task 3 only verifies that; this plan adds no second field or second key for any of them (a repeated key in the `snapshot` table would trip Selene's duplicate-keys lint).
- [ ] **Files this plan may write** (contract, plan 5): new `src/shared/Economy/Away.luau`, `tests/Away.spec.luau`; `src/server/Services/PlayerData.luau`, `PlayerState.luau` (join), `Door.luau` (the VIP line); new `src/client/UI/WelcomeBack.luau`; `src/client/Main.client.luau` (starts `WelcomeBack`); `src/client/UI/UiChecker.luau` (adds `WelcomeBack` to the checked GUIs).

## File structure

| File | Responsibility |
| --- | --- |
| `src/shared/Economy/Away.luau` (new) | seconds away, cash, rolls, the VIP line, `claim` (with the `minSeconds` gate), card texts. Pure. |
| `tests/Away.spec.luau` (new) | 16 specs |
| `src/server/Services/PlayerData.luau` | `claimAway` after a successful load; `PlayerData.announceAway` |
| `src/server/Services/PlayerState.luau` | only `create` calls `announceAway` (plan 2 already carries `vipLine` and writes `awayAt`) |
| `src/server/Services/Door.luau` | `seatVip` at `Door.begin`; `syncVip` keeps `state.vipLine` current |
| `src/client/UI/WelcomeBack.luau` (new) | the card |
| `src/client/Main.client.luau` | `WelcomeBack.start()` |
| `src/client/UI/UiChecker.luau` | `"WelcomeBack"` added to `GUIS` |

## Decisions made here (and why)

1. **The cash and the mark are one write.** The contract says "write the claim into the save first (new `awayAt` = now, the VIP line, the register amount), save, then pay into the register". `claimAway` puts all three into the settled save and writes it once; `PlayerState.create` then builds the state from that same save, so "paying" is only reading what was written. There is no moment where the cash is paid and the mark is not, so it can never be paid twice (vault: "Paying before marking the claim"). If the write fails (DataStore hiccup) the settled save is still used in memory: `snapshot` always writes `awayAt` and the cash together, so the next autosave stores both or neither; a crash before it stores neither, and the next join pays once.
2. **What counts as the club's income per second:** the items' income (`Income.perSecond`) plus the saved guests inside (`GuestIncome.total`), no hype, no star DJ, no blown speaker, no track bonus. A conservative reading of "its income per second (items + guests, no hype)"; 3% of it is already generous.
3. **The report goes out twice on purpose:** the remote `AwayReport` (the contract) and the Player attribute `AwayReport` = `"seconds,cash,vip"`. A DataStore load can finish before the client's UI has started, and a remote fired before the client connects is lost; the attribute is still there when it does.
4. **"Something to say"** means at least `Balance.Away.minSeconds` (60 s) away, and then cash of at least $1 or at least one new guest in the VIP line. Less than a minute away counts as none: no cash, no rolls, no DataStore write, no card (a quick rejoin or server hop must not show "You were away 8s").

---

### Task 1: `Economy/Away`, pure, with specs

**Files:**
- Create: `src/shared/Economy/Away.luau`
- Create: `tests/Away.spec.luau`

- [ ] **Step 1: Write the failing specs**

Create `tests/Away.spec.luau`:

```lua
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Away = require(Shared.Economy.Away)
local Balance = require(Shared.Config.Balance)
local GuestIncome = require(Shared.Economy.GuestIncome)
local GuestRarity = require(Shared.Config.GuestRarity)
local Income = require(Shared.Economy.Income)
local Items = require(Shared.Config.Items)
local Register = require(Shared.Economy.Register)
local Rng = require(Shared.Util.Rng)
local SaveSchema = require(Shared.Data.SaveSchema)
local T = require(script.Parent.TestUtil)
local Types = require(Shared.Types)

local NOW = 1_800_000_000
local HOUR = 3600

-- A save with every item of its floor bought, that was last saved at `awayAt`.
local function savedAt(awayAt: number): SaveSchema.SaveData
	local data = SaveSchema.default()
	local items: { Types.Item } = Items[data.location] or {}
	local ids = {}
	for _, item in items do
		table.insert(ids, item.id)
	end
	data.boughtItems = ids
	data.awayAt = awayAt
	return data
end

local function incomeOf(data: SaveSchema.SaveData): number
	local bought: { [string]: boolean } = {}
	for _, id in data.boughtItems do
		bought[id] = true
	end
	return Income.perSecond(data.location, bought)
end

local function guest(id: number, floor: number, rarity: Types.Rarity): Types.Guest
	return { id = id, floor = floor, rarity = rarity, role = if rarity == "common" then 0 else 1, look = 1 }
end

return {
	["time away is clamped to the cap, and is 0 for a new save or a clock that went backwards"] = function()
		T.equal(Away.seconds(0, NOW), 0, "awayAt 0: never saved")
		T.equal(Away.seconds(NOW - 100, NOW), 100)
		T.equal(Away.seconds(NOW, NOW), 0, "no time at all")
		T.equal(Away.seconds(NOW - 10 * HOUR, NOW), Balance.Away.maxSeconds, "capped")
		T.equal(Away.seconds(NOW + 500, NOW), 0, "the clock went backwards")
		T.equal(Away.seconds(NOW + 100 * HOUR, NOW), 0, "a save from the far future")
	end,

	["the cash is a share of the income per second, never negative"] = function()
		T.equal(Away.cash(10, 100), math.floor(10 * Balance.Away.share * 100))
		T.equal(Away.cash(0, 5000), 0)
		T.equal(Away.cash(-5, 5000), 0, "negative income pays nothing")
		T.equal(Away.cash(10, 0), 0)
		-- At the cap the pay is what 8 hours at the share gives, and no more.
		T.equal(Away.cash(1, Away.seconds(NOW - 99 * HOUR, NOW)), math.floor(Balance.Away.share * Balance.Away.maxSeconds))
	end,

	["there is one door roll for every full rollSeconds away"] = function()
		T.equal(Away.rolls(0), 0)
		T.equal(Away.rolls(Balance.Away.rollSeconds - 1), 0)
		T.equal(Away.rolls(Balance.Away.rollSeconds), 1)
		T.equal(Away.rolls(Balance.Away.rollSeconds * 2.5), 2)
		T.equal(Away.rolls(Balance.Away.maxSeconds), math.floor(Balance.Away.maxSeconds / Balance.Away.rollSeconds))
	end,

	["the best guests by earnings stay, and a tie keeps the one who was first"] = function()
		local pool = {
			guest(1, 1, "rare"),
			guest(2, 1, "epic"),
			guest(3, 1, "rare"),
			guest(4, 1, "legendary"),
			guest(5, 1, "rare"),
		}
		local best = Away.best(pool)
		T.equal(#best, Balance.Away.vipLineMax)
		T.equal(best[1].rarity, "legendary")
		T.equal(best[2].rarity, "epic")
		T.equal(best[3].id, 1, "the first of the rares wins the tie")
		T.equal(#Away.best({}), 0)
	end,

	["the VIP line only holds rare or better guests, best first, and never too many"] = function()
		local any = false
		for seed = 1, 60 do
			local line = Away.vipLine(Rng.new(seed), 5, Balance.Away.maxSeconds, {})
			T.truthy(#line <= Balance.Away.vipLineMax, "cap, seed " .. seed)
			for index, member in line do
				T.truthy(member.rarity ~= "common", "no commons, seed " .. seed)
				T.equal(member.id, index, "ids follow the line")
				if index > 1 then
					T.truthy(GuestIncome.perSecond(line[index - 1]) >= GuestIncome.perSecond(member), "best first")
				end
				any = true
			end
		end
		T.truthy(any, "24 rolls on floor 5 find a rare guest for some seed")
	end,

	["new guests never push out equal ones who were already waiting"] = function()
		-- On floor 1 nothing above rare can come, so every rolled guest earns what a waiting rare earns.
		local waiting = { guest(1, 1, "rare"), guest(2, 1, "rare"), guest(3, 1, "rare") }
		for seed = 1, 30 do
			local line, joined = Away.vipLine(Rng.new(seed), 1, Balance.Away.maxSeconds, waiting)
			T.equal(#line, 3)
			T.equal(joined, 0, "nobody new, seed " .. seed)
		end
		local same, joined = Away.vipLine(Rng.new(1), 1, 0, waiting)
		T.equal(#same, 3, "no time away: the line stays")
		T.equal(joined, 0)
	end,

	["a claim pays the cash into the register, moves awayAt to now and leaves the input alone"] = function()
		local data = savedAt(NOW - 3 * HOUR)
		data.register = 50
		local settled, report, news = Away.claim(data, NOW, 7)
		local expected = math.floor(incomeOf(data) * Balance.Away.share * 3 * HOUR)
		T.truthy(expected > 0, "the test club earns something")
		T.equal(report.seconds, 3 * HOUR)
		T.equal(report.cash, expected)
		T.equal(settled.register, 50 + expected)
		T.equal(settled.awayAt, NOW)
		T.equal(news, true)
		T.equal(#settled.vipLine, report.vip)
		T.equal(data.register, 50, "the loaded save is not changed")
		T.equal(data.awayAt, NOW - 3 * HOUR, "the loaded save is not changed")
	end,

	["a claim for a new save pays nothing and says nothing"] = function()
		local data = savedAt(0)
		local settled, report, news = Away.claim(data, NOW, 7)
		T.equal(report.cash, 0)
		T.equal(report.seconds, 0)
		T.equal(news, false)
		T.equal(settled.register, data.register)
		T.equal(settled.awayAt, NOW, "the next save starts counting from now")
	end,

	["a claim cannot be paid twice"] = function()
		local first = Away.claim(savedAt(NOW - 5 * HOUR), NOW, 3)
		local again, report, news = Away.claim(first, NOW, 4)
		T.equal(report.cash, 0)
		T.equal(news, false)
		T.equal(again.register, first.register)
	end,

	["a clock that went backwards pays nothing and resets awayAt"] = function()
		local settled, report, news = Away.claim(savedAt(NOW + 2 * HOUR), NOW, 5)
		T.equal(report.cash, 0)
		T.equal(news, false)
		T.equal(settled.awayAt, NOW)
	end,

	["more than the cap away pays only the cap"] = function()
		local week = select(2, Away.claim(savedAt(NOW - 7 * 24 * HOUR), NOW, 9))
		local cap = select(2, Away.claim(savedAt(NOW - Balance.Away.maxSeconds), NOW, 9))
		T.equal(week.cash, cap.cash)
		T.equal(week.seconds, Balance.Away.maxSeconds)
	end,

	["the guests inside add to the income that is paid"] = function()
		local without = savedAt(NOW - 3 * HOUR)
		local with = savedAt(NOW - 3 * HOUR)
		local rare = { floor = 1, rarity = GuestRarity.index.rare, role = 1, look = 1 }
		with.guests = { rare }
		local extra = GuestIncome.perSecond(guest(1, 1, "rare"))
		local expected = math.floor((incomeOf(without) + extra) * Balance.Away.share * 3 * HOUR)
		T.equal(select(2, Away.claim(with, NOW, 1)).cash, expected)
		T.truthy(select(2, Away.claim(with, NOW, 1)).cash > select(2, Away.claim(without, NOW, 1)).cash)
	end,

	["paid cash above the register's cap is kept, not cut back"] = function()
		local income = 10
		local cap = Register.capacity(income, false)
		T.equal(Register.fill(cap + 5000, income, 30, false), cap + 5000)
	end,

	["less than minSeconds away claims nothing, says nothing and writes nothing new"] = function()
		local data = savedAt(NOW - (Balance.Away.minSeconds - 1))
		data.register = 12
		local settled, report, news = Away.claim(data, NOW, 7)
		T.equal(report.cash, 0)
		T.equal(report.seconds, 0, "a quick rejoin counts no time")
		T.equal(news, false)
		T.equal(settled.register, 12)
		T.equal(#settled.vipLine, #data.vipLine)
		-- At exactly minSeconds the time counts (cash may still be under $1 for a tiny club).
		local _, onTime = Away.claim(savedAt(NOW - Balance.Away.minSeconds), NOW, 7)
		T.equal(onTime.seconds, Balance.Away.minSeconds)
	end,

	["what a claim writes is a save that sanitize keeps"] = function()
		local kept = false
		for seed = 1, 40 do
			local settled = Away.claim(savedAt(NOW - 8 * HOUR), NOW, seed)
			local loaded = SaveSchema.migrate(settled)
			T.equal(#loaded.vipLine, #settled.vipLine, "the VIP line survives the save, seed " .. seed)
			T.equal(loaded.awayAt, NOW)
			kept = kept or #loaded.vipLine > 0
		end
		T.truthy(kept, "some seed finds a VIP guest in 8 hours")
	end,

	["the card's texts"] = function()
		T.equal(Away.duration(0), "0s")
		T.equal(Away.duration(40), "40s")
		T.equal(Away.duration(2700), "45m")
		T.equal(Away.duration(3 * HOUR), "3h")
		T.equal(Away.duration(3 * HOUR + 12 * 60), "3h 12m")
		T.equal(Away.duration(Balance.Away.maxSeconds), tostring(Balance.Away.maxSeconds / HOUR) .. "h+")
		T.equal(Away.vipText(1), "1 guest in the VIP line")
		T.equal(Away.vipText(3), "3 guests in the VIP line")
	end,
}
```

- [ ] **Step 2: Run the specs to verify they fail**

```bash
cd /c/Users/filip/dj-game
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o "$TEMP/sourcemap-tagger.json" && lune run tools/cloud/runspecs.luau "$PWD" "$TEMP/sourcemap-tagger.json" Away
```

Expected: `[Tests] Away.spec failed to load: ... Away is not a valid member` (or `Economy.Away` not found) and `[Tests] 0 passed, 1 failed`.

- [ ] **Step 3: Write the implementation**

Create `src/shared/Economy/Away.luau`:

```lua
--!strict
-- While the owner is away (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md): the club earns a share
-- of its income per second for up to Balance.Away.maxSeconds, and one door roll per Balance.Away.rollSeconds
-- brings rare guests to a VIP line. `claim` turns a loaded save into the settled save that Services/PlayerData
-- writes before anything is paid. Pure: the clock and the seed come in as numbers. Server time only (os.time()),
-- never the client's (vault: "Retention and Return Hooks").

local Balance = require(script.Parent.Parent.Config.Balance)
local GuestIncome = require(script.Parent.GuestIncome)
local GuestRoll = require(script.Parent.GuestRoll)
local Income = require(script.Parent.Income)
local Locations = require(script.Parent.Parent.Config.Locations)
local Rng = require(script.Parent.Parent.Util.Rng)
local SaveSchema = require(script.Parent.Parent.Data.SaveSchema)
local Types = require(script.Parent.Parent.Types)

local Away = {}

-- What the owner is told: the time counted, the cash paid, and the guests now waiting in the VIP line.
export type Report = { seconds: number, cash: number, vip: number }

type Entry = { guest: Types.Guest, earns: number, order: number, fresh: boolean }

-- Seconds of the time away that count: 0 for a save that was never saved (`awayAt` 0), 0 for a clock that went
-- backwards, at most Balance.Away.maxSeconds.
function Away.seconds(awayAt: number, now: number): number
	if awayAt <= 0 then
		return 0
	end
	return math.clamp(now - awayAt, 0, Balance.Away.maxSeconds)
end

-- The whole dollars the club earns in `seconds` at `incomePerSecond`.
function Away.cash(incomePerSecond: number, seconds: number): number
	return math.floor(math.max(0, incomePerSecond) * Balance.Away.share * seconds)
end

-- How many door rolls the time away brings.
function Away.rolls(seconds: number): number
	return math.floor(seconds / Balance.Away.rollSeconds)
end

-- The best Balance.Away.vipLineMax entries: highest earnings first, and for equal earnings the earlier one, so a
-- new guest never pushes out an equal one who was already waiting.
local function top(entries: { Entry }): { Entry }
	table.sort(entries, function(a, b)
		if a.earns ~= b.earns then
			return a.earns > b.earns
		end
		return a.order < b.order
	end)
	local kept: { Entry } = {}
	for index = 1, math.min(#entries, Balance.Away.vipLineMax) do
		kept[index] = entries[index]
	end
	return kept
end

function Away.best(guests: { Types.Guest }): { Types.Guest }
	local entries: { Entry } = {}
	for index, guest in guests do
		entries[index] = { guest = guest, earns = GuestIncome.perSecond(guest), order = index, fresh = false }
	end
	local result: { Types.Guest } = {}
	for index, entry in top(entries) do
		result[index] = entry.guest
	end
	return result
end

-- The VIP line after `seconds` away: one door roll (luck 1, the floor's odds) for every Balance.Away.rollSeconds,
-- the rare and better results merged with the guests already waiting, the best Balance.Away.vipLineMax kept.
-- Returns the line (ids 1..n) and how many of its guests are new.
function Away.vipLine(rng: Rng.Rng, floor: number, seconds: number, waiting: { Types.Guest }): ({ Types.Guest }, number)
	local entries: { Entry } = {}
	for index, guest in waiting do
		table.insert(entries, { guest = guest, earns = GuestIncome.perSecond(guest), order = index, fresh = false })
	end
	for roll = 1, Away.rolls(seconds) do
		local rolled = GuestRoll.guest(rng, roll, floor, 1)
		if rolled.rarity ~= "common" then
			table.insert(
				entries,
				{ guest = rolled, earns = GuestIncome.perSecond(rolled), order = #waiting + roll, fresh = true }
			)
		end
	end
	local line: { Types.Guest } = {}
	local joined = 0
	for index, entry in top(entries) do
		local member = table.clone(entry.guest)
		member.id = index
		line[index] = member
		if entry.fresh then
			joined += 1
		end
	end
	return line, joined
end

local function floorOf(locationId: string): number
	for index, location in Locations do
		if location.id == locationId then
			return index
		end
	end
	return 1
end

-- The save a joining player is settled to: `awayAt` is now, the VIP line holds the guests who came, and the cash
-- is added to the register (past its cap: Register.fill leaves an amount above the cap alone). The caller writes
-- this whole save at once, so the mark and the cash can't come apart. `news` is false when there is nothing to
-- pay or tell. Less time away than Balance.Away.minSeconds (a quick rejoin, a server hop) counts as none: no cash,
-- no rolls, no news. `saved` is not changed. Guests are converted with plan 2's SaveSchema.guestsFromSaved and
-- guestsToSaved.
function Away.claim(saved: SaveSchema.SaveData, now: number, seed: number): (SaveSchema.SaveData, Report, boolean)
	local away = Away.seconds(saved.awayAt, now)
	local seconds = if away >= Balance.Away.minSeconds then away else 0
	local bought: { [string]: boolean } = {}
	for _, id in saved.boughtItems do
		bought[id] = true
	end
	local perSecond = Income.perSecond(saved.location, bought)
		+ GuestIncome.total(SaveSchema.guestsFromSaved(saved.guests))
	local cash = Away.cash(perSecond, seconds)
	local line, joined = Away.vipLine(
		Rng.new(seed),
		floorOf(saved.location),
		seconds,
		SaveSchema.guestsFromSaved(saved.vipLine)
	)
	local settled = table.clone(saved)
	settled.awayAt = now
	settled.register = saved.register + cash
	settled.vipLine = SaveSchema.guestsToSaved(line)
	return settled, { seconds = seconds, cash = cash, vip = #line }, cash >= 1 or joined > 0
end

-- "3h 12m", "45m", "40s"; "8h+" at the cap (the club earned for 8 hours, the player was away at least that).
function Away.duration(seconds: number): string
	local whole = math.floor(seconds)
	if whole >= Balance.Away.maxSeconds then
		return string.format("%dh+", math.floor(Balance.Away.maxSeconds / 3600))
	end
	if whole >= 3600 then
		local hours = math.floor(whole / 3600)
		local minutes = math.floor(whole % 3600 / 60)
		return if minutes > 0 then string.format("%dh %dm", hours, minutes) else string.format("%dh", hours)
	end
	if whole >= 60 then
		return string.format("%dm", math.floor(whole / 60))
	end
	return string.format("%ds", whole)
end

function Away.vipText(count: number): string
	return string.format("%d %s in the VIP line", count, if count == 1 then "guest" else "guests")
end

return Away
```

- [ ] **Step 4: Format and run the specs**

```bash
cd /c/Users/filip/dj-game
export PATH="$PATH:$HOME/.rokit/bin"
stylua src/shared/Economy/Away.luau tests/Away.spec.luau
rojo sourcemap tagger.project.json -o "$TEMP/sourcemap-tagger.json" && lune run tools/cloud/runspecs.luau "$PWD" "$TEMP/sourcemap-tagger.json" Away
```

Expected: `[Tests] 16 passed, 0 failed`.

If "new guests never push out equal ones" fails with `joined > 0`, read `Config/GuestRarity` and `GuestRoll.rarity`: the spec assumes that on floor 1 nothing above rare can come (contract: epic `firstFloor` 2). A failure means plan 1's tier table or lock rule differs from the contract; report it, do not weaken the spec. If "what a claim writes is a save that sanitize keeps" fails, `SaveSchema.sanitize` (plan 2) drops a valid guest: report it with the guest's fields.

- [ ] **Step 5: Run the whole check, then commit**

```bash
cd /c/Users/filip/dj-game
bash tools/check.sh
```

Expected: `All 4 checks passed.`

```bash
git add src/shared/Economy/Away.luau tests/Away.spec.luau
git commit -m "Away: pure rules for income while away and the VIP line, with specs" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 2: `PlayerData` settles the claim on load and announces it

**Files:**
- Modify: `src/server/Services/PlayerData.luau` (requires lines 13-15; state near line 32; before `PlayerData.load` line 106; `load` line 129; `save` lines 148-165; a new function after `isSaving`)

Nothing here runs under Lune (DataStore); `check.sh` covers build, lint and format, Task 6 covers Play.

- [ ] **Step 1: Re-read the file. Add the requires and the report table**

Re-read `src/server/Services/PlayerData.luau`. After `local Balance = require(ReplicatedStorage.Shared.Config.Balance)` add `Away` before it in alphabetical order, and `Remotes` between the schema and the lock requires, so the block reads:

```lua
local Away = require(ReplicatedStorage.Shared.Economy.Away)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SaveSchema = require(ReplicatedStorage.Shared.Data.SaveSchema)
local SessionLock = require(ReplicatedStorage.Shared.Data.SessionLock)
```

After `local inFlight = 0 -- saves running right now` add:

```lua
local reports: { [number]: Away.Report } = {} -- what each joining owner is told once their club stands (announceAway)
```

- [ ] **Step 2: Add `claimAway` before `PlayerData.load`**

Insert directly above the comment `-- Claims and loads a joining player's club. Yields.`:

```lua
-- Settles the time a joining player was away (Economy/Away) on the save they just loaded. The new awayAt, the VIP
-- line and the cash for the register are ONE write, made before anything is paid: Services/PlayerState builds the
-- club from the settled save, so "paying" is only reading what was written, and a crash can never pay it twice
-- (vault: "Retention and Return Hooks", mark then pay; fwjelaa-datastore-safety, one write per grant). When there is
-- nothing to pay or tell nothing is written; the next save carries the new awayAt. If the write fails the settled
-- save is still used: PlayerState.snapshot always writes awayAt and the cash together, so the next autosave stores
-- both or neither. Yields (it saves).
local function claimAway(player: Player, data: SaveSchema.SaveData): SaveSchema.SaveData
	local seed = Random.new():NextInteger(1, 2 ^ 30)
	local settled, report, news = Away.claim(data, os.time(), seed)
	if not news then
		return settled
	end
	if not PlayerData.save(player.UserId, settled, false) then
		warn(string.format("[PlayerData] Could not save %d's time away yet; the next autosave will", player.UserId))
	end
	reports[player.UserId] = report
	return settled
end
```

- [ ] **Step 3: Use it in `load`**

In `PlayerData.load`, replace

```lua
		if outcome == "claimed" then
			claimed[player.UserId] = true
			return SaveSchema.migrate(loaded), "loaded"
```

with

```lua
		if outcome == "claimed" then
			claimed[player.UserId] = true
			return claimAway(player, SaveSchema.migrate(loaded)), "loaded"
```

(`claimed[...] = true` is set first, so `PlayerData.save` inside `claimAway` is allowed to write.)

- [ ] **Step 4: Forget a leaver's report, and add `announceAway`**

In `PlayerData.save`, replace

```lua
	if release then
		claimed[userId] = nil -- later saves for this player (autosave, shutdown) are skipped
	end
```

with

```lua
	if release then
		claimed[userId] = nil -- later saves for this player (autosave, shutdown) are skipped
		reports[userId] = nil
	end
```

After `PlayerData.isSaving` add:

```lua
-- Tells the owner what their time away earned, once, when their club stands (Services/PlayerState.create). It goes
-- out twice on purpose: the remote for a client that is already listening, and the Player attribute "AwayReport"
-- ("seconds,cash,vip") for one whose UI has not started yet: a DataStore load can finish before the client's
-- start-up, and a remote fired before the client connects is lost.
function PlayerData.announceAway(player: Player)
	local report = reports[player.UserId]
	if not report then
		return
	end
	reports[player.UserId] = nil
	player:SetAttribute("AwayReport", string.format("%d,%d,%d", report.seconds, report.cash, report.vip))
	Remotes.event("AwayReport"):FireClient(player, report)
end
```

- [ ] **Step 5: Header comment, format, check, commit**

In the file's header comment (lines 1-6) add one sentence after "...(Data/SessionLock) so two servers never write the same player": no, leave the first paragraph alone and add at its end: `On load it also settles the time away (Economy/Away), see claimAway.` Then:

```bash
cd /c/Users/filip/dj-game
export PATH="$PATH:$HOME/.rokit/bin"
stylua src/server/Services/PlayerData.luau
bash tools/check.sh
```

Expected: `All 4 checks passed.`

```bash
git add src/server/Services/PlayerData.luau
git commit -m "PlayerData: settle time away in one write on load, announce it once" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 3: `PlayerState` announces the time away (and a check of plan 2's lines)

**Files:**
- Modify: `src/server/Services/PlayerState.luau` (one `require`, one line in `create`)

Plan 2 already did the rest (contract, "Save version 5"): the `vipLine` field on `State`, `vipLine = SaveSchema.guestsFromSaved(saved.vipLine)` in `create`, and `vipLine`, `guests` and `awayAt = os.time()` in `snapshot`. This task checks them and adds nothing a second time.

- [ ] **Step 1: Verify plan 2's lines (verify only)**

```bash
cd /c/Users/filip/dj-game
grep -n "vipLine\|awayAt" src/server/Services/PlayerState.luau
```

Expected: the `vipLine` type field; `vipLine = SaveSchema.guestsFromSaved(saved.vipLine)` (or the same through the helper) in `create`; exactly one `vipLine = ...guestsToSaved(state.vipLine)` and one `awayAt = os.time()` in `snapshot`. If one is missing, plan 2 is unfinished: stop and report it. Do not add any of these lines yourself (a second `vipLine`/`awayAt` key in the same table trips Selene's duplicate-keys lint).

- [ ] **Step 2: Announce on join**

Add `local PlayerData = require(script.Parent.PlayerData)` in alphabetical order with the other requires (`PlayerData` does not require `PlayerState`, so there is no cycle). At the end of `create`, just before `return state`, add:

```lua
	PlayerData.announceAway(player) -- the "Welcome back" card, if the time away earned anything
```

- [ ] **Step 3: Format, check, commit**

```bash
cd /c/Users/filip/dj-game
export PATH="$PATH:$HOME/.rokit/bin"
stylua src/server/Services/PlayerState.luau
bash tools/check.sh
grep -n "announceAway" src/server/Services/PlayerState.luau
```

Expected: `All 4 checks passed.`; one `announceAway` line.

```bash
git add src/server/Services/PlayerState.luau
git commit -m "PlayerState: announce time away when the club stands" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 4: `Door` seats the VIP line and keeps it saved

**Files:**
- Modify: `src/server/Services/Door.luau` (two helpers; `Door.begin`; the first line of `publish`)

Plan 2 rewrote this file and plan 4 edited it; its local names are not known here, so find the places by grep.

- [ ] **Step 1: Find the places**

```bash
cd /c/Users/filip/dj-game
grep -n "local function publish\|function Door.begin\|GuestLine.new\|require(ReplicatedStorage.Shared.Types)\|local GuestLine" src/server/Services/Door.luau
```

Expected: `local GuestLine = require(...)`; a `Door.begin` that calls `GuestLine.new(now, seed, inside, firstRare)`; `local function publish(state, door)`. If `Types` is not required, add `local Types = require(ReplicatedStorage.Shared.Types)` in alphabetical order.

- [ ] **Step 2: Add the two helpers above `publish`**

```lua
-- Rare guests who came while the owner was away wait at the front of the line with no patience timer, until the
-- owner lets them in or turns them away (Economy/Away, Services/PlayerData). The save keeps them as state.vipLine;
-- this runs each time a door begins, also after Move On, so they are still waiting on the new floor. It is the one
-- place the line is seated, so plan 6 clears a control player's VIP line here. `GuestLine.join` gives the guest its
-- id and advances `door.nextId` itself, so nothing is numbered here.
local function seatVip(state: PlayerState.State, door: GuestLine.State, now: number)
	for _, guest in state.vipLine do
		GuestLine.join(door, guest, now, nil)
	end
end

-- Keeps state.vipLine as the guests in the line who have no patience timer, so a save while they wait keeps them
-- and one who was let in or turned away is not saved twice.
local function syncVip(state: PlayerState.State, door: GuestLine.State)
	local waiting: { Types.Guest } = {}
	for _, entry in door.line do
		if entry.patience == nil then
			table.insert(waiting, entry.guest)
		end
	end
	state.vipLine = waiting
end
```

- [ ] **Step 3: Call them**

In `Door.begin`, right after the line that creates the door's `GuestLine` state (the one with `GuestLine.new`) and stores it in `doors`, add (use the local name that file gives the state; `door` is used here):

```lua
	seatVip(state, door, os.clock())
```

and make `syncVip(state, door)` the first statement of `publish` (it runs after every change of the line, in `Door.begin` as well as in the tick loop, which keeps `state.vipLine` at most one tick behind).

- [ ] **Step 4: Verify, format, commit**

```bash
cd /c/Users/filip/dj-game
export PATH="$PATH:$HOME/.rokit/bin"
grep -n "seatVip\|syncVip" src/server/Services/Door.luau
stylua src/server/Services/Door.luau
bash tools/check.sh
```

Expected: `seatVip` defined once and called once; `syncVip` defined once and called once (in `publish`); `All 4 checks passed.`

```bash
git add src/server/Services/Door.luau
git commit -m "Door: seat the VIP line at the front with no patience and keep it saved" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 5: The "Welcome back" card

**Files:**
- Create: `src/client/UI/WelcomeBack.luau`
- Modify: `src/client/Main.client.luau` (a `require` and `WelcomeBack.start()`)
- Modify: `src/client/UI/UiChecker.luau` (`"WelcomeBack"` added to `GUIS`)

Rules from `roblox-ui` that this card follows: built only from `Style` (panel, title plaque, button, row, label); one outline; no emoji; text at least 18 design px (`UiKit.TAB_TEXT` is 20); the button is 68 design px high; a panel that has to fit a phone goes through `Style.fit`; "what appears for a moment gets a panel". The card has no colours of its own except the kit's (`Style.GOOD` for the money, `Style.GOLD` for the VIP tag).

- [ ] **Step 1: Write the card**

Create `src/client/UI/WelcomeBack.luau`:

```lua
--!strict
-- The "Welcome back" card: what the club earned while the owner was away (Economy/Away, Services/PlayerData).
-- One card, once per join, and only when there is something to say. It waits until nothing else is open or talking
-- (vault: "Retention and Return Hooks": never more than one automatic pop-up at a time). The report comes by the
-- remote "AwayReport" and by the Player attribute of the same name ("seconds,cash,vip"): the server may finish
-- loading before this UI has started, and a remote fired before then is lost. Whichever comes first is used; the
-- other is ignored.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Away = require(ReplicatedStorage.Shared.Economy.Away)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local DjBoard = require(script.Parent.DjBoard)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local OwnPlot = require(script.Parent.Parent.Controllers.OwnPlot)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SettingsPanel = require(script.Parent.SettingsPanel)
local Sfx = require(script.Parent.Parent.Controllers.Sfx)
local Shop = require(script.Parent.Shop)
local Style = require(script.Parent.Style)
local TrackShop = require(script.Parent.TrackShop)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)

local WelcomeBack = {}

-- Design px (Style.canvas).
local PANEL_WIDTH = 760
local PAD = 40
local PLAQUE_WIDTH = 380
local CAPTION_TOP = 60
local LINE_HEIGHT = 30
local AMOUNT_HEIGHT = 92
local AMOUNT_SIZE = 76
local ROW_HEIGHT = 84
local GAP = 10
local BUTTON_WIDTH = 320
local BOTTOM_PAD = 32
local POLL = 0.5 -- seconds between looks at whether the card may open
local CALM_SECONDS = 1.5 -- nothing open or talking for this long before the card opens

local gui: ScreenGui
local panel: Frame
local caption: TextLabel
local amount: TextLabel
local hint: TextLabel
local timeLine: TextLabel
local vipRow: Frame
local vipText: TextLabel
local button: TextButton
local pending: Away.Report? = nil
local got = false -- a report was taken, from the remote or the attribute

-- Whether the host's line is on screen. Dialogue has no "is showing", so look at its panel: the ScreenGui is named
-- "Dialogue" and holds a canvas with a frame "Panel" (UI/Dialogue).
local function dialogueShowing(): boolean
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local dialogue = if playerGui then playerGui:FindFirstChild("Dialogue") else nil
	local canvas = if dialogue then dialogue:FindFirstChild("Canvas") else nil
	local host = if canvas then canvas:FindFirstChild("Panel") else nil
	return host ~= nil and host:IsA("GuiObject") and host.Visible
end

local function busy(): boolean
	return Shop.isOpen() or TrackShop.isOpen() or SettingsPanel.isOpen() or DjBoard.isOpen() or dialogueShowing()
end

-- Puts the lines one under another, the money and the VIP row only when there are some, and sizes the panel to fit.
-- Returns the panel's height.
local function arrange(hasCash: boolean, hasVip: boolean): number
	local y = CAPTION_TOP
	caption.Position = UDim2.fromOffset(PAD, y)
	y += LINE_HEIGHT + GAP
	amount.Visible = hasCash
	hint.Visible = hasCash
	if hasCash then
		amount.Position = UDim2.fromOffset(PAD, y)
		y += AMOUNT_HEIGHT
		hint.Position = UDim2.fromOffset(PAD, y)
		y += LINE_HEIGHT + GAP
	end
	timeLine.Position = UDim2.fromOffset(PAD, y)
	y += LINE_HEIGHT + GAP * 2
	vipRow.Visible = hasVip
	if hasVip then
		vipRow.Position = UDim2.fromOffset(PAD, y)
		y += ROW_HEIGHT + GAP * 2
	end
	button.Position = UDim2.new(0.5, 0, 0, y)
	local height = y + UiKit.BUTTON_HEIGHT + BOTTOM_PAD
	panel.Size = UDim2.fromOffset(PANEL_WIDTH, height)
	return height
end

local function show(report: Away.Report)
	amount.Text = "+" .. Format.money(report.cash)
	timeLine.Text = "You were away " .. Away.duration(report.seconds)
	vipText.Text = Away.vipText(report.vip)
	arrange(report.cash >= 1, report.vip > 0)
	gui.Enabled = true
	Sfx.play("cash")
end

local function dismiss()
	gui.Enabled = false
end

-- Takes a report once; anything that is not a finite number is ignored (the server is trusted, but this is cheap).
local function accept(seconds: unknown, cash: unknown, vip: unknown)
	if got or typeof(seconds) ~= "number" or typeof(cash) ~= "number" or typeof(vip) ~= "number" then
		return
	end
	if seconds ~= seconds or cash ~= cash or vip ~= vip then
		return -- NaN
	end
	got = true
	pending = {
		seconds = math.max(0, seconds),
		cash = math.max(0, cash),
		vip = math.floor(math.clamp(vip, 0, Balance.Away.vipLineMax)),
	}
end

local function small(parent: Instance, name: string, text: string, colour: Color3, font: Font): TextLabel
	local label = Style.label(parent, name, text, UDim2.new(1, -2 * PAD, 0, LINE_HEIGHT), UDim2.new(), colour, font)
	label.TextScaled = false
	label.TextSize = UiKit.TAB_TEXT
	label.TextXAlignment = Enum.TextXAlignment.Left
	return label
end

local function build(canvas: Frame)
	panel = Style.panel(canvas, "Panel", UDim2.fromOffset(PANEL_WIDTH, 400), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), true)
	Style.title(panel, "WELCOME BACK", PLAQUE_WIDTH)
	Style.closeButton(panel).Activated:Connect(dismiss)

	caption = small(panel, "Caption", "WHILE YOU WERE AWAY", Style.MUTED, Style.BODY_BOLD)
	amount = Style.label(panel, "Amount", "", UDim2.new(1, -2 * PAD, 0, AMOUNT_HEIGHT), UDim2.new(), Style.GOOD)
	amount.TextScaled = false
	amount.TextSize = AMOUNT_SIZE
	amount.TextXAlignment = Enum.TextXAlignment.Left
	hint = small(panel, "Hint", "Waiting in your register.", Style.MUTED, Style.BODY)
	timeLine = small(panel, "Time", "", Style.MUTED, Style.BODY)

	-- The VIP line: a gold tag and how many wait at the front desk.
	vipRow = Style.row(panel, "VipRow", ROW_HEIGHT, 1)
	vipRow.Size = UDim2.new(1, -2 * PAD, 0, ROW_HEIGHT)
	local tag = Style.label(vipRow, "Tag", "VIP", UDim2.fromOffset(110, 40), UDim2.fromOffset(20, ROW_HEIGHT / 2 - 20), Style.GOLD, Style.BODY_BOLD)
	tag.TextScaled = false
	tag.TextSize = UiKit.ROW_TITLE_SIZE
	tag.TextXAlignment = Enum.TextXAlignment.Left
	vipText = Style.label(
		vipRow,
		"Text",
		"",
		UDim2.new(1, -150, 0, 40),
		UDim2.fromOffset(130, ROW_HEIGHT / 2 - 20),
		Style.TEXT,
		Style.BODY
	)
	vipText.TextScaled = false
	vipText.TextSize = UiKit.ROW_TITLE_SIZE
	vipText.TextXAlignment = Enum.TextXAlignment.Left

	button = Style.button(panel, "Great", "GREAT", UDim2.fromOffset(BUTTON_WIDTH, UiKit.BUTTON_HEIGHT), UDim2.new(), "primary")
	button.AnchorPoint = Vector2.new(0.5, 0)
	button.Activated:Connect(dismiss)

	-- The tallest the card gets (money and VIP row both shown) decides when a small screen shrinks it.
	local tallest = arrange(true, true)
	Style.fit(panel, PANEL_WIDTH + UiKit.CLOSE_SIZE, tallest + 2 * UiKit.PLAQUE_HEIGHT)
end

function WelcomeBack.start()
	local player = Players.LocalPlayer
	gui = Style.screen("WelcomeBack")
	gui.DisplayOrder = 6 -- over the HUD and Move On (5), under the shop and the other panels the player opens (7+)
	gui.Enabled = false
	local canvas = Style.canvas(gui)
	build(canvas)
	gui.Parent = player:WaitForChild("PlayerGui")

	Remotes.event("AwayReport").OnClientEvent:Connect(function(report: unknown)
		if typeof(report) == "table" then
			local fields = report :: any
			accept(fields.seconds, fields.cash, fields.vip)
		end
	end)
	local function fromAttribute()
		local value = player:GetAttribute("AwayReport")
		if typeof(value) == "string" then
			local parts = string.split(value, ",")
			accept(tonumber(parts[1]), tonumber(parts[2]), tonumber(parts[3]))
		end
	end
	player:GetAttributeChangedSignal("AwayReport"):Connect(fromAttribute)
	fromAttribute()

	-- Opens the card once the club stands and nothing else has been open or talking for CALM_SECONDS.
	task.spawn(function()
		OwnPlot.wait()
		local calm = 0
		while true do
			task.wait(POLL)
			local report = pending
			if report then
				calm = if busy() then 0 else calm + POLL
				if calm >= CALM_SECONDS then
					pending = nil
					show(report)
					return
				end
			end
		end
	end)
end

return WelcomeBack
```

- [ ] **Step 2: Start it from `Main.client.luau`**

Re-read `src/client/Main.client.luau`. Add `local WelcomeBack = require(script.Parent.UI.WelcomeBack)` after the `UiChecker` require (alphabetical; the file's list is not strictly sorted, keep it near the other UI requires), and add `WelcomeBack.start()` after `task.spawn(FrontDeskHud.start)`:

```lua
local WelcomeBack = require(script.Parent.UI.WelcomeBack)
...
task.spawn(FrontDeskHud.start)
WelcomeBack.start()
```

- [ ] **Step 2b: Put the card under the UI checker**

In `src/client/UI/UiChecker.luau` the checked ScreenGuis are listed in one line (`local GUIS = { "Hud", "Shop", ... }`). Re-read it (plan 3 also adds its panels to this line) and append `"WelcomeBack"` to that list, keeping the other names:

```bash
cd /c/Users/filip/dj-game
grep -n "local GUIS" src/client/UI/UiChecker.luau
```

Edit that one line so it ends `..., "Set", "WelcomeBack" }` (plus whatever plan 3 added). Without this the Task 6 UI check cannot fail for this card.

- [ ] **Step 3: Format and check**

```bash
cd /c/Users/filip/dj-game
export PATH="$PATH:$HOME/.rokit/bin"
stylua src/client/UI/WelcomeBack.luau src/client/Main.client.luau src/client/UI/UiChecker.luau
bash tools/check.sh
grep -n "WelcomeBack" src/client/UI/UiChecker.luau
```

Expected: `All 4 checks passed.`; one `WelcomeBack` match in the `GUIS` line. (The UI itself is checked in Task 6.)

- [ ] **Step 4: Commit**

```bash
git add src/client/UI/WelcomeBack.luau src/client/Main.client.luau src/client/UI/UiChecker.luau
git commit -m "Welcome back card: what the club earned while you were away, one pop-up at a time" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Studio check, in a test copy (a faked 3 hours away)

Memory note `studio-mcp-testing-quirks`: test in a copy, never in Filip's open window; `execute_luau` is for testing only and cannot require game modules or fire remotes; `open_application` starts a second empty Studio, do not use it; one agent holds Play at a time; never use undo. Vault: Studio must not reach live keys (`fwjelaa-datastore-safety`): **the DataStore part below runs only in a test universe that Filip names, never in the live game**. Ask him which place to use before step 4. If no test universe is available, do steps 1-3 and 5 and report step 4 as NOT verified.

**Files:** none changed (a failure leaves a rule in `docs/traps.md` in the same commit as its fix).

- [ ] **Step 1: Build and open a test copy**

```powershell
$env:PATH += ";$env:USERPROFILE\.rokit\bin"
rojo build default.project.json -o "$env:TEMP\AwayTest.rbxl"
Start-Process "$env:TEMP\AwayTest.rbxl"
```

Expected: `Built project to ...`; a new Studio window. `list_roblox_studios`, pick the copy.

- [ ] **Step 2: The card and its gate, without a DataStore**

`start_stop_play`. In the **Server** datamodel, `execute_luau`:

```lua
local player = game.Players:GetPlayers()[1]
player:SetAttribute("AwayReport", "10800,5400,2")
```

Wait 3 s, `screen_capture`. Expected: the card "WELCOME BACK" with "WHILE YOU WERE AWAY", "+$5.4K", "Waiting in your register.", "You were away 3h", and a VIP row "2 guests in the VIP line"; GREAT closes it. Then stop Play, start it again (a new join), open the shop (its key) and set the attribute again: the card must NOT show while the shop is open and must appear about 1.5 s after the shop closes. Set the attribute a second time in the same join: nothing (once per join). In a third join set `"0,0,0"`: no card.

- [ ] **Step 3: The card on a phone and the UI checker**

Stop Play. In Edit: `workspace:SetAttribute("UiTestScreen", Vector2.new(667, 375))`, Play, set `"10800,5400,3"`, `screen_capture`: the whole card is on screen (shrunk by `Style.fit`), the button and the close button are tappable size, nothing overlaps. In the **Client**: `game.Players.LocalPlayer:SetAttribute("UiCheck", os.clock())`, wait 5 s, `get_console_output`: no `[UiCheck]` entry names `WelcomeBack`. Afterwards `workspace:SetAttribute("UiTestScreen", nil)`.

- [ ] **Step 4: The claim, with a faked 3 hours away (test universe only)**

Needs: the copy published to the test universe Filip named, "Enable Studio Access to API Services" on. Play once, buy about four items at the B shop (so the club earns), note the HUD's income, wait for an autosave (`Balance.Save.autosaveSeconds`) or stop Play, then stop. In Edit, `execute_luau` (the player's user id is in the console or `game.Players.LocalPlayer.UserId` from a Play session):

```lua
local store = game:GetService("DataStoreService"):GetDataStore("PlayerData")
local key = "player_" .. USERID
store:UpdateAsync(key, function(old)
	old.data.awayAt = os.time() - 3 * 3600
	return old
end)
print("awayAt set", os.time() - 3 * 3600)
```

Play again. Expected: the card says about "You were away 3h"; the cash is `floor(items income per second * 0.03 * 10800)` (read the income from the plot at the previous session; exactly equal when no guests were inside and no extra tracks were bought, within a few percent otherwise); the register on the front desk holds at least that. Then:

1. Stop Play and play again at once: no card (the claim was written; `awayAt` is now).
2. Repeat the edit with `old.data.awayAt = os.time() - 9 * 3600`: the card says "8h+" (capped) and a VIP line is likely (24 rolls: about 99% to have at least one rare). In Play read the front of the line: `workspace.Plaza.Plots["Plot" .. player:GetAttribute("PlotIndex")]:GetAttribute("LineGuests")` (contract, `GuestLine.encode`) starts with a guest whose rarity index is above 1 (the third number), and `QueueGiveUp` starts with an empty entry (no patience). Wait 60 s: the VIP guest is still there. Press E at the desk: that guest comes in first. Stop Play: read `old.data.vipLine` with the same store call: it holds the VIP guests still waiting, not the one let in.
3. `old.data.awayAt = os.time() + 3600` (a clock that went backwards): no card, no cash, no error in the console.

- [ ] **Step 5: Read the console, close the copy, write the report**

`get_console_output` (Server and Client): no errors or warnings that name `Away`, `PlayerData`, `PlayerState`, `Door` or `WelcomeBack`. Stop Play. Close the copy with "Don't Save" (memory: `CloseMainWindow()`, check the dialog names the copy before clicking). Final report as a checklist (contract rule 7), not a story:

```
Plan 5 (while you're away)
Changed:   new Away.luau + Away.spec.luau (16 specs); PlayerData (claimAway, announceAway), PlayerState (announceAway
           only), Door (seatVip, syncVip), new WelcomeBack.luau, Main.client.luau, UiChecker.luau (GUIS)
Verified:  specs 16/16 (Lune), tools/check.sh, <steps 2-4 results, or "step 4 not run: no test universe">
NOT verified (needs Play or Filip): real hours away (only a faked timestamp), a touch phone, whether the card makes
           you want to play, 40 guests plus a VIP line on a phone, the claim on a live server (session lock
           handover with a second server)
Risks:     the claim write and the card depend on plan 2's SaveData fields and on GuestLine.join/State.line
           behaving as the contract says; the card waits for other panels by looking at Dialogue's panel
           (Dialogue has no isShowing); the minSeconds gate (60 s) is a spec, not tried with a real quick rejoin
Check in Play: leave a club that earns for a few minutes, rejoin, read the card; leave a rare guest in the VIP line
           and rejoin
Vault notes: Retention and Return Hooks (Common mistakes, Checklist); Saving Correctly - Autosave and BindToClose
           (Common mistakes, Checklist); fwjelaa-datastore-safety (SKILL.md); Testing Time-Based Features with a
           Controllable Clock; Offline Earnings; Running Many AI Agents on One Roblox Place
```

---

## Self-review (done when writing this plan)

- **Spec coverage:** every save writes `awayAt` (Task 3, `snapshot`); 8 hours cap, 3%, into the register past its cap (Task 1 `Away.seconds`, `Away.cash`, spec "paid cash above the register's cap is kept"); one roll per 20 minutes at the floor's odds without luck, rare and better kept, best 3 by earnings merged with the saved line, capped (Task 1 `Away.vipLine`); VIP guests at the front with no patience, and saved while waiting (Task 4); mark, save, then pay (Task 2, decision 1); the card text "While you were away: $X, N guests in the VIP line", one pop-up only (Task 5, `busy` and `calm`); server `os.time()` only and a clock that went backwards (Task 1 specs).
- **Not covered:** none of the spec's "While you're away" section. The minimum time away is the contract's `Balance.Away.minSeconds`, gated in `Away.claim` and specified.
- **Type and name consistency:** `Away.Report = { seconds, cash, vip }` is the remote's payload (contract) and what `PlayerData` stores and the card reads; `Away.claim` returns `(SaveData, Report, boolean)` in Task 1, Task 2 and the specs; `state.vipLine: { Types.Guest }` in Tasks 3 and 4; `PlayerData.announceAway(player)` defined in Task 2 and called in Task 3; `SaveSchema.guestsFromSaved` and `guestsToSaved` (plan 2) are the only saved-guest conversions; `Away.vipLine`, `Away.best`, `Away.duration`, `Away.vipText` are defined in Task 1 and used with the same signatures later.
