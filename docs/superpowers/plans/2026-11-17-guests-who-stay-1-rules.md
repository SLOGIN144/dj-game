# Guests who stay, plan 1: the pure rules and the pacing simulator

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the pure, tested rules of the new door (rarity roll, guest income, the line with swap, turn away and send home) and a seeded pacing simulator, then tune `activeFactor`, `guestShare` and `timeGrowth` until every floor takes its minutes.

**Architecture:** Three new pure modules in `src/shared/Economy` (`GuestRoll`, `GuestIncome`, `GuestLine`) read one rarity table (`Config/GuestRarity`) and the new `Balance` numbers. `GuestLine` replaces `Economy/Door` later (plan 2); `Economy/Door` and its spec stay untouched here. `tests/PacingSim.luau` plays a typical player through floors 1-10 using only the real rules; `tests/GuestPacing.spec.luau` asserts the spec's targets.

**Tech Stack:** Luau (`--!strict`), Rojo, Lune (specs run by `tools/cloud/runspecs.luau`), Selene, StyLua.

The contract is `docs/superpowers/plans/2026-11-17-guests-who-stay-00-contract.md`; the spec is `docs/superpowers/specs/2026-11-17-guests-who-stay-design.md`. This plan follows both. Read `CLAUDE.md` first. Rules that matter here: `--!strict` everywhere, tuning numbers only in `Config`, stage your own files by path (never `git add -A`), end every commit message with the attribution line from the session.

**Vault notes used** (Filip's vault, `vault.py` searches): "Rarity Ladders and Drop Pacing Math" (pace on the median and the p90, never the mean; cap luck so tiers don't collapse; confirm closed-form numbers by simulation against the real roll function), "RNG Drops and Luck Systems" (one documented luck definition: luck multiplies the rare tiers and common takes the rest; server rolls only; show the odds from the same table), "Drop Tables Rarity and Pity Systems" (odds as data, a check that they add up), "Balancing with Spreadsheets and Data" (percentiles from simulation, a check column that probabilities sum to 100), "Genre Playbook - Tycoons" (the button chain, minutes per step).

**Checked in a scratch copy:** every code block below was run in a scratch copy of the repo (Lune 0.11.1, Selene 0.32.0, StyLua 2.6.0): the new specs pass, Selene and StyLua are clean, and the whole suite goes from 301 to 352 tests. Not checked there: Luau type analysis (`luau-lsp` is only in `tools/cloud/check.sh`); if you have it, run it on the new files.

---

## File structure

| File | What it is |
| --- | --- |
| `src/shared/Types.luau` (modify) | `Rarity` gains `secret`; new `Guest` |
| `src/shared/Util/Rng.luau` (modify) | adds `nextNumber` |
| `src/shared/Config/GuestRarity.luau` (new) | the rarity table, role ids and shown names |
| `src/shared/Config/Balance.luau` (modify) | new `Guests` numbers, `Balance.Away`, `Pricing.timeGrowth`, later the tuned numbers |
| `src/shared/Economy/GuestRoll.luau` (new) | odds, rarity roll, one new guest |
| `src/shared/Economy/GuestIncome.luau` (new) | what a guest earns, a room's total, weakest first |
| `src/shared/Economy/GuestLine.luau` (new) | the front desk's line and the guests inside |
| `tests/GuestRoll.spec.luau`, `GuestIncome.spec.luau`, `GuestLine.spec.luau` (new) | specs for the three modules (the `Rng` test lives in `GuestRoll.spec`) |
| `tests/Config.spec.luau` (modify) | rarity table and new `Balance` number checks |
| `tests/PacingSim.luau` (new) | the simulated player |
| `tests/GuestPacing.spec.luau` (new) | the pacing targets |

`Economy/Door.luau` and `tests/Door.spec.luau` are not touched (plan 2 deletes them). `Config/Crates`, `Economy/Crates` and `UI/DjBoard` need **no** change when `Rarity` gains `secret`: `Config/Crates` types `odds` as `{ [Types.Rarity]: number }` (a table literal may leave keys out), `Economy/Crates` has its own `RARITIES` list of four, and `UI/DjBoard` keeps a `{ [string]: Color3 }` table. Task 1 re-runs `Crates.spec` to prove it.

Additions beyond the contract's names (all additive, nothing renamed): `GuestRarity.roleNames` (the shown names, which the contract lists but gives no field for) and `GuestIncome.floorBase`. `Balance.Start.cash` changes too (Task 2 to 100, Task 7 probably higher): `tests/Economy.spec.luau:122` requires the first paid frat button to cost at most the starting cash, and `timeGrowth` 1.08 (about 62 at `activeFactor` 2.2) and a higher `activeFactor` make it cost more. It is not one of the three tuning knobs; the report says so.

---

### Task 1: `Types.Rarity` with `secret`, `Types.Guest`, `Rng.nextNumber`

**Files:**
- Modify: `src/shared/Types.luau:73-74`
- Modify: `src/shared/Util/Rng.luau` (after `Rng.nextInt`)
- Create: `tests/GuestRoll.spec.luau` (first version: the `Rng` test only; Task 3 replaces it with the full spec)

- [ ] **Step 1: Write the failing test**

Create `tests/GuestRoll.spec.luau`:

```lua
--!strict
local Rng = require(game:GetService("ReplicatedStorage").Shared.Util.Rng)
local T = require(script.Parent.TestUtil)

return {
	["Rng.nextNumber stays from 0 up to, but never reaching, 1, and follows its seed"] = function()
		local a, b = Rng.new(11), Rng.new(11)
		for _ = 1, 2000 do
			local x = a:nextNumber()
			T.truthy(x >= 0 and x < 1, tostring(x))
			T.equal(x, b:nextNumber())
		end
		T.truthy(Rng.new(1):nextNumber() ~= Rng.new(2):nextNumber(), "other seeds differ")
	end,
}
```

- [ ] **Step 2: Run it to see it fail**

```bash
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o /tmp/sm-tagger.json && lune run tools/cloud/runspecs.luau "$PWD" /tmp/sm-tagger.json GuestRoll.spec
```

Expected: a line `[Tests] FAIL GuestRoll.spec > Rng.nextNumber stays ...` mentioning `nextNumber`, then `[Tests] 0 passed, 1 failed`.

- [ ] **Step 3: Add `nextNumber` to `Rng`**

In `src/shared/Util/Rng.luau`, insert after the end of `Rng.nextInt` (before `return Rng`):

```lua
-- A number from 0 up to, but never reaching, 1. The state runs 1 to MODULUS - 1, so (state - 1) / (MODULUS - 1) is
-- 0 at the lowest and just under 1 at the highest.
function Rng.nextNumber(self: Rng): number
	self._state = (self._state * MULTIPLIER) % MODULUS
	return (self._state - 1) / (MODULUS - 1)
end
```

- [ ] **Step 4: Add `secret` and `Guest` to `Types.luau`**

Replace these lines in `src/shared/Types.luau`:

```lua
-- How rare a star DJ is: it sets which crates they come out of and how often (Config/Crates).
export type Rarity = "common" | "rare" | "epic" | "legendary"
```

with:

```lua
-- How rare a star DJ or a guest is. For a star DJ it sets which crates they come out of and how often (Config/Crates;
-- the crates never list "secret"); for a guest it sets what they earn (Config/GuestRarity).
export type Rarity = "common" | "rare" | "epic" | "legendary" | "secret"

-- One guest of a club. `floor` is the guest's home floor: its index in Config/Locations (1 = Frat Club), kept for
-- life, so a guest earns the same on every floor. `role` indexes the rarity's `roles` (0 for a common). `look`
-- indexes Config/Guests.outfits (1..20): a common's whole look, and the body under a special guest's costume.
-- `id` is the plot's running number for the guest; it is not saved (ids are given again on load).
export type Guest = { id: number, floor: number, rarity: Rarity, role: number, look: number }
```

Touch nothing else in `Types.luau` (plan 2 edits the event and goal kinds there).

- [ ] **Step 5: Run the new test and the crate specs**

```bash
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o /tmp/sm-tagger.json && lune run tools/cloud/runspecs.luau "$PWD" /tmp/sm-tagger.json GuestRoll.spec
```

Expected: `[Tests] 1 passed, 0 failed`.

```bash
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o /tmp/sm-tagger.json && lune run tools/cloud/runspecs.luau "$PWD" /tmp/sm-tagger.json Crates.spec
```

Expected: all pass (the crates did not change). Also run `grep -rn "Types.Rarity" src` and confirm the users are `Config/Crates`, `Economy/Crates` and `Types` only; none builds a table that must list every rarity.

- [ ] **Step 6: Commit**

```bash
git add src/shared/Types.luau src/shared/Util/Rng.luau tests/GuestRoll.spec.luau
git commit -m "Guests: Rarity gains secret, Types.Guest, Rng.nextNumber"
```

(Add the attribution line from the session to the commit message.)

---

### Task 2: `Config/GuestRarity`, the new `Balance` numbers and their config checks

**Files:**
- Create: `src/shared/Config/GuestRarity.luau`
- Modify: `src/shared/Config/Balance.luau` (`Start.cash` at line 54, `Pricing.timeGrowth` at line 64, the `Guests` table at lines 204-213, a new `Balance.Away`)
- Modify: `tests/Config.spec.luau` (requires near line 13; new tests before `item ids are unique ...`)

- [ ] **Step 1: Write the failing tests**

In `tests/Config.spec.luau`, add these two requires in the require block (alphabetical: `Crates` after the `Blockouts` lines, `GuestRarity` just before the `Guests` line):

```lua
local Crates = require(Shared.Config.Crates)
local GuestRarity = require(Shared.Config.GuestRarity)
```

Then insert these tests directly before the test named `["item ids are unique and carry their location's prefix"]`:

```lua
	["the guest rarities are one table: odds that add up, in order, with roles, names and sizes"] = function()
		local total, lastFloor = 0, 1
		local seenRoles: { [string]: boolean } = {}
		for position, tier in GuestRarity.tiers do
			total += tier.chance
			T.equal(GuestRarity.byId[tier.id], tier, tier.id)
			T.equal(GuestRarity.index[tier.id], position, tier.id)
			T.truthy(tier.chance > 0 and tier.earns >= 1 and tier.scale >= 1 and tier.patience > 0, tier.id)
			T.truthy(tier.firstFloor >= lastFloor and tier.firstFloor <= #Locations, "unlock order of " .. tier.id)
			lastFloor = tier.firstFloor
			T.equal(#tier.roles > 0, position > 1, "only a common has no roles: " .. tier.id)
			for _, role in tier.roles do
				T.truthy(not seenRoles[role], "role used twice: " .. role)
				seenRoles[role] = true
				T.truthy(GuestRarity.roleNames[role] ~= nil, "a shown name for " .. role)
			end
		end
		T.near(total, 100, 1e-9, "the odds add up to 100")
		T.equal(GuestRarity.tiers[1].firstFloor, 1, "a common can always come")
		T.truthy(GuestRarity.tiers[1].earns == 1, "a common is the unit")
		T.truthy(GuestRarity.byId.rare.patience > GuestRarity.byId.common.patience, "special guests wait longer")
	end,

	["every rarity has a colour of its own, and the earnings and sizes only grow"] = function()
		local seen: { [string]: boolean } = {}
		for position, tier in GuestRarity.tiers do
			local key = tostring(tier.colour)
			T.truthy(not seen[key], "colour used twice: " .. tier.id)
			seen[key] = true
			if position > 1 then
				T.truthy(tier.earns > GuestRarity.tiers[position - 1].earns, "earns " .. tier.id)
				T.truthy(tier.scale >= GuestRarity.tiers[position - 1].scale, "scale " .. tier.id)
			end
		end
	end,

	["the crates' odds only name rarities, and may leave out secret"] = function()
		for _, crate in Crates do
			for rarity in crate.odds do
				T.truthy(GuestRarity.byId[rarity] ~= nil, crate.id .. " names " .. rarity)
			end
			T.equal(crate.odds.secret, nil, crate.id .. " has no secret DJs")
		end
	end,

	["the guest numbers of Balance are in range"] = function()
		local G = Balance.Guests
		T.truthy(G.guestShare > 0 and G.guestShare <= 1, "guestShare")
		T.truthy(G.arriveSecondsFull >= Balance.Door.arriveSeconds, "full clubs get guests more slowly")
		T.truthy(G.firstRareArrival >= 1, "firstRareArrival")
		T.equal(#G.luckByStars, #Balance.Set.hype, "a luck for every star count")
		for index, luck in G.luckByStars do
			T.truthy(luck >= 1 and (index == 1 or luck > G.luckByStars[index - 1]), "luck grows with stars")
		end
		T.truthy(Balance.Pricing.timeGrowth >= 1 and Balance.Pricing.timeGrowth <= 1.15, "timeGrowth")
		T.truthy(Balance.Away.share > 0 and Balance.Away.share < 1 and Balance.Away.vipLineMax >= 1, "Away")
		T.truthy(Balance.Away.maxSeconds > Balance.Away.rollSeconds, "at least one roll fits in the longest absence")
		T.truthy(Balance.Away.minSeconds >= 0 and Balance.Away.minSeconds < Balance.Away.rollSeconds, "minSeconds")
	end,
```

- [ ] **Step 2: Run them to see them fail**

```bash
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o /tmp/sm-tagger.json && lune run tools/cloud/runspecs.luau "$PWD" /tmp/sm-tagger.json Config.spec
```

Expected: `[Tests] Config.spec failed to load: ...` naming `GuestRarity`, then `[Tests] 0 passed, 1 failed`.

- [ ] **Step 3: Create the rarity table**

Create `src/shared/Config/GuestRarity.luau`:

```lua
--!strict
-- The rarities of the club's guests (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md). A rarity is one
-- entry in `tiers`, in order from the most common; an update adds one more (and its looks) without touching the
-- code. First numbers, tuned with the pacing simulator (tests/PacingSim) and Filip's playtest.
-- A tier's `chance` is what the roll starts from: GuestRoll moves a locked tier's share to the tier below it, and
-- luck (a DJ set's hype) takes chance away from common. `UI/DjBoard` keeps its own colour table: that is star DJs.

local Types = require(script.Parent.Parent.Types)

local GuestRarity = {}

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

local rgb = Color3.fromRGB

-- New tiers are only ever appended at the end: the save stores a rarity as its index here (GuestRarity.index), so putting
-- one between two others would change every saved guest.
GuestRarity.tiers = {
	{
		id = "common",
		chance = 80,
		earns = 1,
		firstFloor = 1,
		scale = 1.0,
		patience = 40,
		colour = rgb(190, 190, 206),
		roles = {},
	},
	{
		id = "rare",
		chance = 15,
		earns = 2,
		firstFloor = 1,
		scale = 1.0,
		patience = 90,
		colour = rgb(80, 160, 255),
		roles = { "promoter", "dancer", "skater", "influencer" },
	},
	{
		id = "epic",
		chance = 4,
		earns = 5,
		firstFloor = 2,
		scale = 1.2,
		patience = 90,
		colour = rgb(190, 100, 255),
		roles = { "streamer", "rapper", "football_star" },
	},
	{
		id = "legendary",
		chance = 0.9,
		earns = 15,
		firstFloor = 3,
		scale = 1.6,
		patience = 90,
		colour = rgb(255, 190, 60),
		roles = { "movie_star", "champion", "famous_dj" },
	},
	{
		id = "secret",
		chance = 0.1,
		earns = 50,
		firstFloor = 5,
		scale = 2.2,
		patience = 90,
		colour = rgb(255, 80, 200),
		roles = { "alien", "robot_dj", "time_traveller" },
	},
} :: { Tier }

-- The name each role is shown with (the role ids are the art's file names).
GuestRarity.roleNames = {
	promoter = "Promoter",
	dancer = "Dancer",
	skater = "Skater",
	influencer = "Local Influencer",
	streamer = "Streamer",
	rapper = "Rapper",
	football_star = "Football Star",
	movie_star = "Movie Star",
	champion = "World Champion",
	famous_dj = "Famous DJ",
	alien = "Alien",
	robot_dj = "Robot DJ",
	time_traveller = "Time Traveller",
} :: { [string]: string }

GuestRarity.byId = {} :: { [Types.Rarity]: Tier }
-- 1..5, the number the save stores for a rarity.
GuestRarity.index = {} :: { [Types.Rarity]: number }
for position, tier in GuestRarity.tiers do
	GuestRarity.byId[tier.id] = tier
	GuestRarity.index[tier.id] = position
end

return GuestRarity
```

- [ ] **Step 4: Change `Balance`**

In `src/shared/Config/Balance.luau`:

1. In `Balance.Start`, change the `cash` line to (the first paid frat button now costs about 62, and `Economy.spec` line 122 needs it to cost at most this; Task 7 may raise it again):

```lua
	cash = 100, -- enough for the first paid button right away (Economy.spec checks it)
```

2. In `Balance.Pricing`, change the `timeGrowth` line to (leave `activeFactor` at 2.2 for now; Task 7 tunes it):

```lua
	timeGrowth = 1.08, -- each button takes this much longer to save for than the one before (was 1.15)
```

3. In `Balance.Guests`, replace the last line and the closing brace

```lua
	sodaSeconds = 40, -- how long a guest holds the soda they were served
}
```

with:

```lua
	sodaSeconds = 40, -- how long a guest holds the soda they were served
	-- Guests who stay (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md). First numbers; tests/PacingSim
	-- tunes guestShare together with Pricing.activeFactor and timeGrowth (the result is written above Balance.Pricing).
	guestShare = 0.3, -- a full room of a floor's commons earns this share of the finished floor's item income
	rarityOn = true, -- false: every guest is common (the stranger test's control group)
	arriveSecondsFull = 15, -- a guest joins the line this often while the club is full (Door.arriveSeconds when not)
	firstRareArrival = 2, -- the arrival of a new save that is always at least rare
	luckByStars = { 1.25, 1.5, 2.5 }, -- the luck while a set's hype lasts, by stars
}

-- Income while away and the VIP line (Economy/Away, docs/superpowers/specs/2026-11-17-guests-who-stay-design.md).
Balance.Away = {
	maxSeconds = 8 * 3600, -- the most time away that counts
	share = 0.03, -- the share of the income per second the club earns while away
	minSeconds = 60, -- less time away than this claims nothing and shows no card (a quick rejoin or server hop)
	rollSeconds = 20 * 60, -- one door roll for the VIP line per this much time away
	vipLineMax = 3, -- the most guests waiting in the VIP line
}
```

Do not touch `Balance.Door` (its `staySeconds` and `feeSeconds` go in plan 2).

- [ ] **Step 5: Run the config spec and the whole check**

```bash
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o /tmp/sm-tagger.json && lune run tools/cloud/runspecs.luau "$PWD" /tmp/sm-tagger.json Config.spec
```

Expected: all pass. Then `bash tools/check.sh`. Expected: `All 4 checks passed.` (If `Economy.spec` fails at line 122, "a new player can afford the first paid button", `Start.cash` was not raised in Step 4. If it fails elsewhere, `timeGrowth` was mistyped: it must be exactly 1.08.)

- [ ] **Step 6: Commit**

```bash
git add src/shared/Config/GuestRarity.luau src/shared/Config/Balance.luau tests/Config.spec.luau
git commit -m "Guests: the rarity table, the new Balance numbers, timeGrowth 1.08"
```

---

### Task 3: `GuestRoll`

**Files:**
- Create: `src/shared/Economy/GuestRoll.luau`
- Replace: `tests/GuestRoll.spec.luau` (the full spec; it keeps the `Rng` test from Task 1)

Behaviour (contract): `odds(floor, luck)` gives percent per rarity adding to 100. A locked tier's chance goes to the highest unlocked tier below it (so floor 1 is 80% common, 20% rare). Luck multiplies every unlocked tier above common and common takes the rest; a luck below 1 counts as 1, and the tiers above common never take more than 100 together (the vault's "cap the luck"). `rarityOn = false` gives `{ common = 100 }`. `rarity(r, floor, luck)` walks the tiers from common up. `guest(rng, id, floor, luck, atLeast)` rolls the rarity, raises it to `atLeast` (capped by the floor's locks, ignored when `rarityOn` is off), then rolls a role and a look.

- [ ] **Step 1: Write the full spec**

Replace the whole of `tests/GuestRoll.spec.luau` with:

```lua
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local GuestRarity = require(Shared.Config.GuestRarity)
local GuestRoll = require(Shared.Economy.GuestRoll)
local Guests = require(Shared.Config.Guests)
local Rng = require(Shared.Util.Rng)
local T = require(script.Parent.TestUtil)

local function sum(odds: any): number
	local total = 0
	for _, chance in odds do
		total += chance
	end
	return total
end

-- Runs `body` with Balance.Guests.rarityOn set to `value`, then puts it back.
local function withRarityOn(value: boolean, body: () -> ())
	local before = Balance.Guests.rarityOn
	Balance.Guests.rarityOn = value
	local ok, err = pcall(body)
	Balance.Guests.rarityOn = before
	if not ok then
		error(err, 0)
	end
end

return {
	["Rng.nextNumber stays from 0 up to, but never reaching, 1, and follows its seed"] = function()
		local a, b = Rng.new(11), Rng.new(11)
		for _ = 1, 2000 do
			local x = a:nextNumber()
			T.truthy(x >= 0 and x < 1, tostring(x))
			T.equal(x, b:nextNumber())
		end
		T.truthy(Rng.new(1):nextNumber() ~= Rng.new(2):nextNumber(), "other seeds differ")
	end,

	["the rarities add up to 100 percent, in order from common, and the save's numbers are 1 to 5"] = function()
		local total = 0
		for position, tier in GuestRarity.tiers do
			total += tier.chance
			T.equal(GuestRarity.byId[tier.id], tier)
			T.equal(GuestRarity.index[tier.id], position)
			T.equal(#tier.roles > 0, tier.id ~= "common", "only a common has no roles: " .. tier.id)
		end
		T.near(total, 100, 1e-9)
		T.equal(#GuestRarity.tiers, 5)
		T.equal(GuestRarity.tiers[1].id, "common")
		T.equal(GuestRarity.tiers[5].id, "secret")
	end,

	["the odds add up to 100 on every floor, with and without luck"] = function()
		for floor = 1, 10 do
			for _, luck in { 1, 1.25, 1.5, 2.5 } do
				T.near(sum(GuestRoll.odds(floor, luck)), 100, 1e-9, string.format("floor %d luck %s", floor, luck))
			end
		end
	end,

	["a locked rarity rolls down to the highest unlocked one below it"] = function()
		local first = GuestRoll.odds(1, 1)
		T.near(first.common, 80, 1e-9)
		T.near(first.rare, 20, 1e-9, "epic, legendary and secret all land on rare on floor 1")
		T.equal(first.epic, 0)
		T.equal(first.legendary, 0)
		T.equal(first.secret, 0)
		local second = GuestRoll.odds(2, 1)
		T.near(second.rare, 15, 1e-9)
		T.near(second.epic, 5, 1e-9, "legendary and secret land on epic on floor 2")
		local third = GuestRoll.odds(3, 1)
		T.near(third.epic, 4, 1e-9)
		T.near(third.legendary, 1, 1e-9, "secret lands on legendary until floor 5")
		local fifth = GuestRoll.odds(5, 1)
		T.near(fifth.legendary, 0.9, 1e-9)
		T.near(fifth.secret, 0.1, 1e-9)
		T.near(fifth.common, 80, 1e-9)
	end,

	["luck only moves chance away from common, and never past 100"] = function()
		local plain: any, lucky: any = GuestRoll.odds(5, 1), GuestRoll.odds(5, 2.5)
		T.truthy(lucky.common < plain.common, "common gives way")
		for _, id in { "rare", "epic", "legendary", "secret" } do
			T.near(lucky[id], plain[id] * 2.5, 1e-9, id)
		end
		T.near(GuestRoll.odds(5, 0.2).common, plain.common, 1e-9, "a luck below 1 counts as 1")
		local huge = GuestRoll.odds(5, 1000)
		T.near(huge.common, 0, 1e-9)
		T.near(sum(huge), 100, 1e-9)
		T.equal(GuestRoll.odds(1, 2.5).epic, 0, "luck can't unlock a locked rarity")
	end,

	["with rarity off every guest is common, even the always-rare one"] = function()
		withRarityOn(false, function()
			T.equal(GuestRoll.odds(10, 2.5).common, 100)
			local rng = Rng.new(3)
			for id = 1, 50 do
				T.equal(GuestRoll.guest(rng, id, 10, 2.5, "legendary").rarity, "common")
			end
		end)
	end,

	["a roll lands on a rarity by its place in the odds"] = function()
		T.equal(GuestRoll.rarity(0, 1, 1), "common")
		T.equal(GuestRoll.rarity(0.7999, 1, 1), "common")
		T.equal(GuestRoll.rarity(0.8001, 1, 1), "rare")
		T.equal(GuestRoll.rarity(0.9999999, 1, 1), "rare", "floor 1 has nothing above rare")
		T.equal(GuestRoll.rarity(0.9999999, 10, 1), "secret")
		T.equal(GuestRoll.rarity(0.9995, 5, 1), "secret")
		T.equal(GuestRoll.rarity(0.9985, 5, 1), "legendary")
		T.equal(GuestRoll.rarity(0.97, 5, 1), "epic")
		T.equal(GuestRoll.rarity(0.9, 5, 1), "rare")
	end,

	["many rolls match the odds"] = function()
		local rng = Rng.new(12345)
		local counts: { [string]: number } = { common = 0, rare = 0, epic = 0, legendary = 0, secret = 0 }
		local rolls = 40000
		for _ = 1, rolls do
			local rarity = GuestRoll.rarity(rng:nextNumber(), 5, 1)
			counts[rarity] += 1
		end
		T.near(counts.common / rolls * 100, 80, 1, "common")
		T.near(counts.rare / rolls * 100, 15, 1, "rare")
		T.near(counts.epic / rolls * 100, 4, 0.6, "epic")
		T.truthy(counts.legendary > 0 and counts.legendary < 0.02 * rolls, "legendary is seen, and rare")
	end,

	["a guest has its floor, a look and a role, and a common has no role"] = function()
		local rng = Rng.new(99)
		for id = 1, 400 do
			local floor = id % 10 + 1
			local guest = GuestRoll.guest(rng, id, floor, 1)
			T.equal(guest.id, id)
			T.equal(guest.floor, floor)
			T.truthy(guest.look >= 1 and guest.look <= #Guests.outfits, "look")
			local roles = GuestRarity.byId[guest.rarity].roles
			if #roles == 0 then
				T.equal(guest.role, 0)
			else
				T.truthy(guest.role >= 1 and guest.role <= #roles, "role")
			end
			T.truthy(floor >= GuestRarity.byId[guest.rarity].firstFloor, "never a locked rarity")
		end
	end,

	["the same seed rolls the same guests"] = function()
		local a, b = Rng.new(7), Rng.new(7)
		for id = 1, 30 do
			local x, y = GuestRoll.guest(a, id, 4, 1.5), GuestRoll.guest(b, id, 4, 1.5)
			T.equal(x.rarity, y.rarity)
			T.equal(x.role, y.role)
			T.equal(x.look, y.look)
		end
	end,

	["atLeast raises a lower roll, but never past the floor's locks"] = function()
		local rng = Rng.new(5)
		for id = 1, 200 do
			T.truthy(GuestRoll.guest(rng, id, 1, 1, "rare").rarity ~= "common", "floor 1: rare or better")
		end
		for id = 1, 200 do
			local guest = GuestRoll.guest(rng, id, 1, 1, "legendary")
			T.equal(guest.rarity, "rare", "floor 1 has nothing above rare")
		end
		local ranks = {}
		for id = 1, 400 do
			local guest = GuestRoll.guest(rng, id, 3, 1, "epic")
			T.truthy(GuestRarity.index[guest.rarity] >= GuestRarity.index.epic, "floor 3: epic or better")
			ranks[guest.rarity] = true
		end
		T.truthy(ranks.epic, "an epic comes up")
		T.equal(GuestRoll.guest(rng, 1, 1, 1, "common").floor, 1, "common asks for nothing")
	end,
}
```

- [ ] **Step 2: Run it to see it fail**

```bash
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o /tmp/sm-tagger.json && lune run tools/cloud/runspecs.luau "$PWD" /tmp/sm-tagger.json GuestRoll.spec
```

Expected: `[Tests] GuestRoll.spec failed to load: ...` (no `GuestRoll` in `Shared.Economy`), `[Tests] 0 passed, 1 failed`.

- [ ] **Step 3: Implement**

Create `src/shared/Economy/GuestRoll.luau`:

```lua
--!strict
-- Rolls the guests who come to the door (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md): a rarity from
-- the odds in Config/GuestRarity, moved by the floor's locks and by luck, then which role and which look. Pure, so
-- the server's roll and the specs use the same code. Never for sale: no Robux, no way to buy a roll (GDD).

local Balance = require(script.Parent.Parent.Config.Balance)
local Guests = require(script.Parent.Parent.Config.Guests)
local GuestRarity = require(script.Parent.Parent.Config.GuestRarity)
local Rng = require(script.Parent.Parent.Util.Rng)
local Types = require(script.Parent.Parent.Types)

local GuestRoll = {}

local tiers = GuestRarity.tiers

-- The tier a roll of tier `index` lands on at `floor`: itself, or the highest unlocked tier below it.
local function unlockedAtOrBelow(index: number, floor: number): number
	while index > 1 and floor < tiers[index].firstFloor do
		index -= 1
	end
	return index
end

-- The chance, in percent, of each rarity on `floor`. A locked rarity's chance goes to the highest unlocked rarity
-- below it. Luck multiplies every unlocked rarity above common and common takes the rest, so luck only ever moves
-- chance away from common (a luck below 1 counts as 1, and the rarities above common never take more than 100).
function GuestRoll.odds(floor: number, luck: number): { [Types.Rarity]: number }
	local result: { [Types.Rarity]: number } = {}
	for _, tier in tiers do
		result[tier.id] = 0
	end
	if not Balance.Guests.rarityOn then
		result.common = 100
		return result
	end
	for index, tier in tiers do
		local target = tiers[unlockedAtOrBelow(index, floor)]
		result[target.id] += tier.chance
	end
	local factor = math.max(1, luck)
	local above = 0
	for index = 2, #tiers do
		local id = tiers[index].id
		result[id] *= factor
		above += result[id]
	end
	if above > 100 then
		for index = 2, #tiers do
			local id = tiers[index].id
			result[id] *= 100 / above
		end
		above = 100
	end
	result.common = 100 - above
	return result
end

-- The rarity a roll `r` (from 0 up to, but never reaching, 1) lands on: the lowest r is common, the highest the rarest
-- tier that can come.
function GuestRoll.rarity(r: number, floor: number, luck: number): Types.Rarity
	local chances = GuestRoll.odds(floor, luck)
	local pick = r * 100
	local last: Types.Rarity = "common"
	for _, tier in tiers do
		local chance = chances[tier.id]
		if chance > 0 then
			last = tier.id
			pick -= chance
			if pick < 0 then
				return tier.id
			end
		end
	end
	return last -- only when rounding leaves r a hair past the end
end

-- One new guest for `floor`'s door. `atLeast` raises a lower roll to that rarity, but never past what the floor
-- has unlocked (and with rarityOn off every guest is common, whatever is asked).
function GuestRoll.guest(rng: Rng.Rng, id: number, floor: number, luck: number, atLeast: Types.Rarity?): Types.Guest
	local rarity = GuestRoll.rarity(rng:nextNumber(), floor, luck)
	if atLeast and Balance.Guests.rarityOn then
		local wanted = unlockedAtOrBelow(GuestRarity.index[atLeast], floor)
		if GuestRarity.index[rarity] < wanted then
			rarity = tiers[wanted].id
		end
	end
	local roles = GuestRarity.byId[rarity].roles
	local role = if #roles > 0 then rng:nextInt(#roles) else 0
	local look = rng:nextInt(#Guests.outfits)
	return { id = id, floor = floor, rarity = rarity, role = role, look = look }
end

return GuestRoll
```

- [ ] **Step 4: Run to see it pass**

```bash
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o /tmp/sm-tagger.json && lune run tools/cloud/runspecs.luau "$PWD" /tmp/sm-tagger.json GuestRoll.spec
```

Expected: `[Tests] 11 passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add src/shared/Economy/GuestRoll.luau tests/GuestRoll.spec.luau
git commit -m "Guests: GuestRoll, the rarity odds and the guest roll"
```

---

### Task 4: `GuestIncome`

**Files:**
- Create: `src/shared/Economy/GuestIncome.luau`
- Create: `tests/GuestIncome.spec.luau`

`floorBase(floor)` is an addition to the contract's three functions: what a common of that floor earns, so the pacing simulator can work it out once per floor instead of once per guest per second (`Pricing.endIncome` walks every floor below). `perSecond` is `floorBase` times the rarity's `earns`.

- [ ] **Step 1: Write the failing spec**

Create `tests/GuestIncome.spec.luau`:

```lua
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local GuestIncome = require(Shared.Economy.GuestIncome)
local GuestRarity = require(Shared.Config.GuestRarity)
local Locations = require(Shared.Config.Locations)
local Pricing = require(Shared.Economy.Pricing)
local T = require(script.Parent.TestUtil)

local function guest(id: number, floor: number, rarity: any): any
	return { id = id, floor = floor, rarity = rarity, role = 0, look = 1 }
end

return {
	["a common earns a share of the floor's finished income, split over a full room"] = function()
		for floor, location in Locations do
			local expected = Balance.Guests.guestShare * Pricing.endIncome(location.id) / location.guests.max
			T.near(GuestIncome.perSecond(guest(1, floor, "common")), expected, 1e-9, location.id)
		end
		T.near(GuestIncome.floorBase(1), Balance.Guests.guestShare * 10 / 10, 1e-9, "floor 1: end income 10, 10 guests")
	end,

	["a full room of a floor's commons earns the guest share of the floor's items"] = function()
		for floor, location in Locations do
			local room = {}
			for id = 1, location.guests.max do
				table.insert(room, guest(id, floor, "common"))
			end
			T.near(
				GuestIncome.total(room),
				Balance.Guests.guestShare * Pricing.endIncome(location.id),
				1e-6,
				location.id
			)
		end
	end,

	["rarity multiplies what a guest earns"] = function()
		for _, tier in GuestRarity.tiers do
			local floor = 4
			T.near(
				GuestIncome.perSecond(guest(1, floor, tier.id)),
				GuestIncome.perSecond(guest(1, floor, "common")) * tier.earns,
				1e-9,
				tier.id
			)
		end
	end,

	["a guest earns the same on every floor, because it keeps the floor it came from"] = function()
		local old = guest(1, 2, "rare")
		local before = GuestIncome.perSecond(old)
		-- Nothing about the club's current floor is an input: the guest alone says what it earns.
		T.equal(GuestIncome.perSecond(old), before)
		T.truthy(
			GuestIncome.perSecond(guest(2, 3, "common")) > GuestIncome.perSecond(guest(3, 2, "common")),
			"floors earn more"
		)
	end,

	["a lucky find lasts a while: a floor 3 legendary beats floor 6's commons, a floor 2 rare doesn't beat floor 3's"] = function()
		T.truthy(GuestIncome.perSecond(guest(1, 3, "legendary")) > GuestIncome.perSecond(guest(2, 6, "common")))
		T.truthy(GuestIncome.perSecond(guest(1, 2, "rare")) < GuestIncome.perSecond(guest(2, 3, "common")))
		T.truthy(GuestIncome.perSecond(guest(1, 5, "secret")) > GuestIncome.perSecond(guest(2, 8, "common")))
	end,

	["the total adds every guest, and an empty club earns nothing"] = function()
		T.equal(GuestIncome.total({}), 0)
		local a, b = guest(1, 1, "common"), guest(2, 2, "epic")
		T.near(GuestIncome.total({ a, b }), GuestIncome.perSecond(a) + GuestIncome.perSecond(b), 1e-9)
	end,

	["weakest first sorts a copy, the same earners by number"] = function()
		local list = {
			guest(4, 3, "common"),
			guest(2, 1, "common"),
			guest(3, 1, "common"),
			guest(1, 1, "rare"),
			guest(5, 2, "common"),
		}
		local sorted = GuestIncome.weakestFirst(list)
		local order = {}
		for _, one in sorted do
			table.insert(order, one.id)
		end
		-- Floor 1 commons earn 0.3 (numbers 2 and 3), the floor 1 rare 0.6, the floor 2 common 0.9, the floor 3 common 1.9.
		T.equal(table.concat(order, ","), "2,3,1,5,4")
		T.equal(list[1].id, 4, "the original list is untouched")
		T.equal(#sorted, 5)
	end,
}
```

- [ ] **Step 2: Run it to see it fail**

```bash
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o /tmp/sm-tagger.json && lune run tools/cloud/runspecs.luau "$PWD" /tmp/sm-tagger.json GuestIncome.spec
```

Expected: `failed to load`, `[Tests] 0 passed, 1 failed`.

- [ ] **Step 3: Implement**

Create `src/shared/Economy/GuestIncome.luau`:

```lua
--!strict
-- What the guests inside earn (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md). A guest keeps the floor
-- they came from, so a Frat guest earns Frat money on every floor: that is what makes old guests the weakest on a
-- new floor. Pure.

local Balance = require(script.Parent.Parent.Config.Balance)
local GuestRarity = require(script.Parent.Parent.Config.GuestRarity)
local Locations = require(script.Parent.Parent.Config.Locations)
local Pricing = require(script.Parent.Pricing)
local Types = require(script.Parent.Parent.Types)

local GuestIncome = {}

-- What a common guest of `floor` earns per second: a full room of the floor's commons earns Guests.guestShare of what
-- the finished floor earns from its items.
function GuestIncome.floorBase(floor: number): number
	local location = assert(Locations[floor], "unknown floor " .. tostring(floor))
	return Balance.Guests.guestShare * Pricing.endIncome(location.id) / location.guests.max
end

function GuestIncome.perSecond(guest: Types.Guest): number
	return GuestIncome.floorBase(guest.floor) * GuestRarity.byId[guest.rarity].earns
end

function GuestIncome.total(guests: { Types.Guest }): number
	local sum = 0
	for _, guest in guests do
		sum += GuestIncome.perSecond(guest)
	end
	return sum
end

-- A sorted copy, the one who earns least first; guests who earn the same go in the order of their numbers.
function GuestIncome.weakestFirst(guests: { Types.Guest }): { Types.Guest }
	local earns = {}
	for _, guest in guests do
		earns[guest] = GuestIncome.perSecond(guest)
	end
	local sorted = table.clone(guests)
	table.sort(sorted, function(a, b)
		if earns[a] ~= earns[b] then
			return earns[a] < earns[b]
		end
		return a.id < b.id
	end)
	return sorted
end

return GuestIncome
```

- [ ] **Step 4: Run to see it pass**

```bash
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o /tmp/sm-tagger.json && lune run tools/cloud/runspecs.luau "$PWD" /tmp/sm-tagger.json GuestIncome.spec
```

Expected: `[Tests] 7 passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add src/shared/Economy/GuestIncome.luau tests/GuestIncome.spec.luau
git commit -m "Guests: GuestIncome, what guests earn"
```

---

### Task 5: `GuestLine`

**Files:**
- Create: `src/shared/Economy/GuestLine.luau`
- Create: `tests/GuestLine.spec.luau`

Behaviour beyond the contract's signatures, so nothing is guessed:
- Order in the line: rare-and-better guests first (in arrival order), then commons (in arrival order). `join` and arrivals both use it.
- `tick`: patience is checked first (a guest with `patience == nil` never leaves). Then an arrival is due when `now - lastArrival` reaches `Door.arriveSeconds` (or `Guests.arriveSecondsFull` when `#inside >= capacity`). Each due arrival rolls a guest (`GuestRoll.guest`, `luck`, `atLeast = "rare"` for arrival number `firstRareArrival` of a `firstRare` door) and resets the timer even if nobody joins. A full line (`Door.maxQueue`): a common turns round; a special pushes out the last common (counted as left); with no common to push out nobody arrives and no number is used.
- `swap` and `sendHome` never choose a guest; `letIn` refuses when full; `tick` never touches `inside`.
- `new` keeps the saved guests' ids and starts `nextId` one past the highest (1 when empty), and warms the seed up by four draws (a small seed's first draws are tiny, and a tiny draw is a legendary guest).
- `giveUpTimes` gives `math.huge` for a guest without patience (no holes).
- `join` gives the guest the next number and is not an arrival.

- [ ] **Step 1: Write the failing spec**

Create `tests/GuestLine.spec.luau`:

```lua
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local GuestLine = require(Shared.Economy.GuestLine)
local GuestRarity = require(Shared.Config.GuestRarity)
local Items = require(Shared.Config.Items)
local Locations = require(Shared.Config.Locations)
local T = require(script.Parent.TestUtil)

local D = Balance.Door

local function boughtFirst(locationId: string, count: number): { [string]: boolean }
	local bought = {}
	for index = 1, count do
		bought[Items[locationId][index].id] = true
	end
	return bought
end

-- A guest for building a state by hand: id, home floor, rarity.
local function guest(id: number, floor: number, rarity: any): any
	return { id = id, floor = floor, rarity = rarity, role = 0, look = 1 }
end

-- Fills `state.inside` with `count` common floor 1 guests, numbered 1..count.
local function fillInside(state: GuestLine.State, count: number)
	for id = 1, count do
		table.insert(state.inside, guest(id, 1, "common"))
	end
	state.nextId = count + 1
end

-- Runs `body` with every guest common (Balance.Guests.rarityOn off), then puts the setting back.
local function allCommon(body: () -> ())
	local before = Balance.Guests.rarityOn
	Balance.Guests.rarityOn = false
	local ok, err = pcall(body)
	Balance.Guests.rarityOn = before
	if not ok then
		error(err, 0)
	end
end

local function lineIds(state: GuestLine.State): string
	local ids = {}
	for _, waiting in state.line do
		table.insert(ids, waiting.guest.id)
	end
	return table.concat(ids, ",")
end

return {
	["a guest arrives one interval apart while the club has room"] = function()
		local state = GuestLine.new(0, 1)
		local _, arrived = GuestLine.tick(state, D.arriveSeconds - 0.1, 10, 1, 1)
		T.equal(arrived, nil, "not before the interval")
		_, arrived = GuestLine.tick(state, D.arriveSeconds, 10, 1, 1)
		T.truthy(arrived, "arrived on the interval")
		T.equal(#state.line, 1)
		T.equal(state.arrivals, 1)
		T.equal(state.nextId, 2)
		_, arrived = GuestLine.tick(state, D.arriveSeconds + 1, 10, 1, 1)
		T.equal(arrived, nil, "the next one waits a full interval")
	end,

	["a full club still gets guests in line, only slower"] = function()
		allCommon(function()
			local state = GuestLine.new(0, 1)
			fillInside(state, 10)
			T.truthy(GuestLine.isFull(state, 10))
			local _, arrived = GuestLine.tick(state, D.arriveSeconds, 10, 1, 1)
			T.equal(arrived, nil, "the quick interval is over, the slow one isn't")
			_, arrived = GuestLine.tick(state, Balance.Guests.arriveSecondsFull, 10, 1, 1)
			T.truthy(arrived, "commons line up even when the club is full")
			T.equal(#state.line, 1)
		end)
	end,

	["the line never grows past the longest line"] = function()
		allCommon(function()
			local state = GuestLine.new(0, 1)
			local longest = 0
			for step = 1, 60 do
				GuestLine.tick(state, step * D.arriveSeconds, 1000, 1, 1)
				longest = math.max(longest, #state.line)
			end
			T.equal(longest, D.maxQueue)
		end)
	end,

	["a guest who waits too long leaves, and the room's patience depends on rarity"] = function()
		local state = GuestLine.new(0, 1)
		GuestLine.join(state, guest(0, 1, "common"), 0, GuestRarity.byId.common.patience)
		GuestLine.join(state, guest(0, 1, "rare"), 0, GuestRarity.byId.rare.patience)
		T.equal(lineIds(state), "2,1", "the rare is first, the common behind")
		-- Let them wait without new arrivals: a huge interval is not an option, so look at the line right after
		-- the common's patience, before any arrival could matter (the club is open, but the clock stands still).
		state.lastArrival = 1e9
		local left = GuestLine.tick(state, GuestRarity.byId.common.patience, 10, 1, 1)
		T.equal(left, 1, "the common gave up")
		T.equal(#state.line, 1)
		T.equal(state.line[1].guest.rarity, "rare", "the rare is still waiting")
		T.truthy(GuestRarity.byId.rare.patience > GuestRarity.byId.common.patience, "special guests wait longer")
		left = GuestLine.tick(state, GuestRarity.byId.rare.patience, 10, 1, 1)
		T.equal(left, 1, "and then the rare gave up too")
		T.equal(#state.line, 0)
	end,

	["a guest without patience waits until served"] = function()
		local state = GuestLine.new(0, 1)
		state.lastArrival = 1e9
		GuestLine.join(state, guest(0, 3, "legendary"), 0, nil)
		GuestLine.tick(state, 1e6, 10, 3, 1)
		T.equal(#state.line, 1, "a million seconds later")
		local times = GuestLine.giveUpTimes(state)
		T.equal(times[1], math.huge, "no time to give up")
	end,

	["rare and better guests line up ahead of commons, each group in arrival order"] = function()
		local state = GuestLine.new(0, 1)
		GuestLine.join(state, guest(0, 1, "common"), 0, 40) -- 1
		GuestLine.join(state, guest(0, 1, "common"), 0, 40) -- 2
		GuestLine.join(state, guest(0, 2, "epic"), 0, 90) -- 3 goes to the front
		GuestLine.join(state, guest(0, 1, "common"), 0, 40) -- 4
		GuestLine.join(state, guest(0, 1, "rare"), 0, 90) -- 5 behind the epic, ahead of the commons
		T.equal(lineIds(state), "3,5,1,2,4")
		T.equal(state.nextId, 6, "joining gives the next number and no arrival")
		T.equal(state.arrivals, 0)
	end,

	["a rare guest arriving at a full line pushes out the last common"] = function()
		local state = GuestLine.new(0, 1)
		for _ = 1, D.maxQueue do
			GuestLine.join(state, guest(0, 1, "common"), 0, 40)
		end
		T.equal(lineIds(state), "1,2,3,4,5,6")
		-- At floor 5 with a huge luck, every roll is special (common's chance is gone).
		local left, arrived = GuestLine.tick(state, D.arriveSeconds, 10, 5, 1000)
		local newcomer = arrived :: any
		T.truthy(newcomer and newcomer.rarity ~= "common", "a special guest arrived")
		T.equal(left, 1, "the last common left")
		T.equal(#state.line, D.maxQueue)
		T.equal(state.line[1].guest.id, 7, "the newcomer is first")
		T.equal(lineIds(state), "7,1,2,3,4,5", "number 6, the last common, was pushed out")
	end,

	["with no common to push out, a special guest at a full line doesn't arrive"] = function()
		local state = GuestLine.new(0, 1)
		for _ = 1, D.maxQueue do
			GuestLine.join(state, guest(0, 2, "epic"), 0, 90)
		end
		local left, arrived = GuestLine.tick(state, D.arriveSeconds, 10, 5, 1000)
		T.equal(arrived, nil)
		T.equal(left, 0)
		T.equal(lineIds(state), "1,2,3,4,5,6")
		T.equal(state.nextId, D.maxQueue + 1, "no number was used")
		T.equal(state.arrivals, 0)
	end,

	["a common arriving at a full line turns round"] = function()
		allCommon(function()
			local state = GuestLine.new(0, 1)
			for _ = 1, D.maxQueue do
				GuestLine.join(state, guest(0, 1, "common"), 0, 40)
			end
			local left, arrived = GuestLine.tick(state, D.arriveSeconds, 10, 1, 1)
			T.equal(arrived, nil)
			T.equal(left, 0)
			T.equal(lineIds(state), "1,2,3,4,5,6")
		end)
	end,

	["the second guest of a new save is always rare or better, and only that one"] = function()
		for seed = 1, 30 do
			local state = GuestLine.new(0, seed, nil, true)
			local _, first = GuestLine.tick(state, D.arriveSeconds, 10, 1, 1)
			local _, second = GuestLine.tick(state, 2 * D.arriveSeconds, 10, 1, 1)
			T.truthy(first and second, "two arrivals")
			T.truthy((second :: any).rarity ~= "common", "the second is special, seed " .. seed)
			T.equal(state.firstRare, false, "the gift is given once")
			T.equal(state.arrivals, Balance.Guests.firstRareArrival)
		end
	end,

	["a saved club doesn't get a first rare guest"] = function()
		local seenCommon = false
		for seed = 1, 40 do
			local state = GuestLine.new(0, seed, nil, false)
			GuestLine.tick(state, D.arriveSeconds, 10, 1, 1)
			local _, second = GuestLine.tick(state, 2 * D.arriveSeconds, 10, 1, 1)
			seenCommon = seenCommon or (second :: any).rarity == "common"
		end
		T.truthy(seenCommon, "the second guest is a plain roll")
	end,

	["letting in takes the first in line while there is room, and never when full"] = function()
		local state = GuestLine.new(0, 1)
		T.equal(GuestLine.letIn(state, 10), nil, "nobody waiting")
		GuestLine.join(state, guest(0, 1, "common"), 0, 40)
		GuestLine.join(state, guest(0, 2, "rare"), 0, 90)
		local came = GuestLine.letIn(state, 10) :: any
		T.equal(came.rarity, "rare", "the rare is first in line")
		T.equal(#state.inside, 1)
		T.equal(#state.line, 1)
		T.equal(GuestLine.letIn(state, 1), nil, "full: one inside, room for one")
		T.equal(#state.inside, 1, "nobody was sent home")
		T.equal(#state.line, 1)
	end,

	["letting in when full needs a chosen guest to send home, and sends exactly that one"] = function()
		local state = GuestLine.new(0, 1)
		fillInside(state, 3)
		GuestLine.join(state, guest(0, 2, "epic"), 0, 90) -- 4
		local came, home = GuestLine.swap(state, 2)
		T.equal((came :: any).id, 4)
		T.equal((home :: any).id, 2)
		T.equal(#state.inside, 3, "the club is as full as before")
		local ids = {}
		for _, one in state.inside do
			table.insert(ids, one.id)
		end
		T.equal(table.concat(ids, ","), "1,3,4")
		T.equal(#state.line, 0)
	end,

	["a swap with nobody to send home or nobody in line changes nothing"] = function()
		local state = GuestLine.new(0, 1)
		fillInside(state, 3)
		local came, home = GuestLine.swap(state, 2)
		T.equal(came, nil, "nobody in line")
		T.equal(home, nil)
		T.equal(#state.inside, 3, "and nobody was sent home")
		GuestLine.join(state, guest(0, 1, "rare"), 0, 90)
		came, home = GuestLine.swap(state, 99)
		T.equal(came, nil, "no guest 99 inside")
		T.equal(home, nil)
		T.equal(#state.inside, 3)
		T.equal(#state.line, 1, "the newcomer is still waiting")
	end,

	["time and arrivals never send anyone home by themselves"] = function()
		local state = GuestLine.new(0, 1)
		fillInside(state, 3)
		for step = 1, 200 do
			GuestLine.tick(state, step * D.arriveSeconds, 3, 5, 2.5)
		end
		T.equal(#state.inside, 3)
		for id, one in state.inside do
			T.equal(one.id, id)
		end
	end,

	["turning away takes the first in line and lets nobody in"] = function()
		local state = GuestLine.new(0, 1)
		fillInside(state, 2)
		T.equal(GuestLine.turnAway(state), nil, "nobody waiting")
		GuestLine.join(state, guest(0, 1, "common"), 0, 40) -- 3
		GuestLine.join(state, guest(0, 1, "common"), 0, 40) -- 4
		local gone = GuestLine.turnAway(state) :: any
		T.equal(gone.id, 3)
		T.equal(#state.inside, 2, "nobody came in")
		T.equal(lineIds(state), "4")
	end,

	["any guest inside can be sent home at any time"] = function()
		local state = GuestLine.new(0, 1)
		fillInside(state, 3)
		T.equal(GuestLine.sendHome(state, 9), nil)
		local home = GuestLine.sendHome(state, 1) :: any
		T.equal(home.id, 1)
		T.equal(#state.inside, 2)
		T.equal(GuestLine.sendHome(state, 1), nil, "only once")
	end,

	["holding the door keeps waiting guests from losing patience"] = function()
		local state = GuestLine.new(0, 1)
		state.lastArrival = 1e9
		GuestLine.join(state, guest(0, 1, "common"), 0, 40)
		GuestLine.hold(state, 30)
		local left = GuestLine.tick(state, 50, 10, 1, 1)
		T.equal(left, 0, "the 30 s didn't count")
		T.equal(#state.line, 1)
		left = GuestLine.tick(state, 70, 10, 1, 1)
		T.equal(left, 1, "then the patience runs out")
	end,

	["a waiting guest gets restless, then angry, before giving up"] = function()
		local state = GuestLine.new(0, 1)
		GuestLine.join(state, guest(0, 1, "common"), 5, 40)
		T.equal(GuestLine.giveUpTimes(state)[1], 45)
		T.equal(GuestLine.mood(D.patienceSeconds), "calm")
		T.equal(GuestLine.mood(D.restlessSeconds), "restless")
		T.equal(GuestLine.mood(D.angrySeconds), "angry")
		T.equal(GuestLine.mood(0), "angry")
	end,

	["a floor has room for a few guests, and every piece of equipment can make more"] = function()
		T.equal(GuestLine.capacity("frat", {}), D.minCapacity)
		local all = boughtFirst("frat", #Items.frat)
		T.equal(GuestLine.capacity("frat", all), Locations[1].guests.max)
		T.truthy(GuestLine.capacity("frat", all, 0.25) > GuestLine.capacity("frat", all), "a star DJ draws more")
		T.equal(GuestLine.capacity("frat", all, 0, 4), GuestLine.capacity("frat", all) + 4, "a levelled-up bouncer")
		T.equal(GuestLine.capacity("frat", {}, 0, 2), D.minCapacity + 2)
	end,

	["guests who come up on Move On can fill the room past the new floor's capacity"] = function()
		local state = GuestLine.new(0, 1)
		fillInside(state, 10)
		local capacity = GuestLine.capacity("garage", {})
		T.truthy(capacity < 10)
		T.truthy(GuestLine.isFull(state, capacity), "counts as full until the floor makes more room")
		GuestLine.join(state, guest(0, 2, "common"), 0, 40)
		T.equal(GuestLine.letIn(state, capacity), nil)
	end,

	["a saved club's guests keep their numbers, the next number is one past the highest, and they are copied"] = function()
		local saved = { guest(40, 2, "rare"), guest(41, 1, "common") }
		local state = GuestLine.new(0, 1, saved)
		T.equal(state.inside[1].id, 40)
		T.equal(state.inside[2].id, 41)
		T.equal(state.nextId, 42)
		T.equal(GuestLine.new(0, 1).nextId, 1, "1 when empty")
		T.truthy(state.inside[1] ~= saved[1], "a copy")
		T.equal(state.inside[1].rarity, "rare")
		T.equal(state.arrivals, 0)
	end,

	["the same seed gives the same arrivals"] = function()
		local function run(seed: number): string
			local state = GuestLine.new(0, seed)
			local seen = {}
			for step = 1, 40 do
				local _, arrived = GuestLine.tick(state, step * D.arriveSeconds, 1000, 4, 1.5)
				if arrived then
					table.insert(seen, GuestLine.encode({ arrived }))
				end
			end
			return table.concat(seen, ";")
		end
		T.equal(run(5), run(5))
		T.truthy(run(5) ~= run(6), "another seed, another crowd")
	end,

	["guests are written as text and read back, and bad text is skipped"] = function()
		local list = {
			{ id = 3, floor = 2, rarity = "epic", role = 2, look = 17 },
			{ id = 4, floor = 10, rarity = "secret", role = 3, look = 1 },
			{ id = 5, floor = 1, rarity = "common", role = 0, look = 20 },
		} :: { any }
		local text = GuestLine.encode(list)
		T.equal(text, "3.2.3.2.17,4.10.5.3.1,5.1.1.0.20")
		local back = GuestLine.decode(text)
		T.equal(#back, 3)
		for index, one in list do
			T.equal(back[index].id, one.id)
			T.equal(back[index].floor, one.floor)
			T.equal(back[index].rarity, one.rarity)
			T.equal(back[index].role, one.role)
			T.equal(back[index].look, one.look)
		end
		T.equal(GuestLine.encode({}), "")
		T.equal(#GuestLine.decode(""), 0)
		T.equal(
			#GuestLine.decode("1.1.9.0.1,x,1.1.1.0,1.1.1.0.1.1,2.1.1.0.1"),
			1,
			"unknown rarity and bad shapes skipped"
		)
	end,
}
```

- [ ] **Step 2: Run it to see it fail**

```bash
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o /tmp/sm-tagger.json && lune run tools/cloud/runspecs.luau "$PWD" /tmp/sm-tagger.json GuestLine.spec
```

Expected: `failed to load`, `[Tests] 0 passed, 1 failed`.

- [ ] **Step 3: Implement**

Create `src/shared/Economy/GuestLine.luau`:

```lua
--!strict
-- The front desk's rules (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md), pure so they're tested. Every
-- guest, common or special, lines up at the door; the owner lets them in while there is room, and when the club is
-- full chooses who goes home to make room (`swap`) or turns the newcomer away. A guest who is let in stays and earns
-- until sent home. Rare and better guests go to the front of the line, and a rare arrival at a full line pushes out
-- the last common. Times are seconds on one clock (the server's os.clock()). Every guest has a number from arriving
-- until leaving, so clients can tell exactly who walked in, who gave up and who went home.
-- Economy/Door does the same job for the old door and stays until the server moves on to this module.

local Balance = require(script.Parent.Parent.Config.Balance)
local Crowd = require(script.Parent.Crowd)
local GuestRarity = require(script.Parent.Parent.Config.GuestRarity)
local GuestRoll = require(script.Parent.GuestRoll)
local Rng = require(script.Parent.Parent.Util.Rng)
local Types = require(script.Parent.Parent.Types)

local GuestLine = {}

-- A guest at the door. `patience` is how long they wait; nil waits until served (the VIP line).
export type Waiting = { guest: Types.Guest, arrived: number, patience: number? }

export type State = {
	line: { Waiting }, -- rare and better first (in arrival order), then commons (in arrival order)
	inside: { Types.Guest },
	lastArrival: number,
	nextId: number, -- the number the next guest to arrive gets
	arrivals: number, -- how many guests have arrived at this door
	firstRare: boolean, -- this door gives the save's first rare guest (arrival Balance.Guests.firstRareArrival)
	rng: Rng.Rng,
}

-- `inside` are the guests a saved club had (kept with their numbers; the next number is one past the highest, 1 when
-- there are none). `firstRare` is true for a new save only. The seed is warmed up: a small seed's first draws are tiny, and a tiny draw is a legendary guest.
function GuestLine.new(now: number, seed: number, inside: { Types.Guest }?, firstRare: boolean?): State
	local rng = Rng.new(seed)
	for _ = 1, 4 do
		rng:nextNumber()
	end
	local kept = {}
	local highest = 0
	for index, guest in inside or {} do
		kept[index] = table.clone(guest)
		highest = math.max(highest, guest.id)
	end
	return {
		line = {},
		inside = kept,
		lastArrival = now,
		nextId = highest + 1,
		arrivals = 0,
		firstRare = firstRare == true,
		rng = rng,
	}
end

-- How many guests the floor holds at once: the room its equipment makes (Economy/Crowd), but never fewer than a few,
-- so a new floor gets its first guests straight away. `bonus` is a share more (a star DJ's set), `extra` a number
-- more (a levelled-up bouncer).
function GuestLine.capacity(locationId: string, bought: { [string]: boolean }, bonus: number?, extra: number?): number
	local crowd = Crowd.count(locationId, bought)
	return math.max(Balance.Door.minCapacity, math.ceil(crowd * (1 + (bonus or 0)))) + (extra or 0)
end

-- Full: no room to let anyone in. After Move On the guests who came up can fill the room past the new floor's
-- capacity, and then the club counts as full until the floor makes more room.
function GuestLine.isFull(state: State, capacity: number): boolean
	return #state.inside >= capacity
end

local function isSpecial(guest: Types.Guest): boolean
	return GuestRarity.index[guest.rarity] > 1
end

-- Puts a guest in the line: rare and better after the last one of theirs, a common at the back.
local function enqueue(state: State, waiting: Waiting)
	local at = #state.line + 1
	if isSpecial(waiting.guest) then
		at = 1
		for index, other in state.line do
			if isSpecial(other.guest) then
				at = index + 1
			end
		end
	end
	table.insert(state.line, at, waiting)
end

-- The place of the last common in the line, if there is one.
local function lastCommon(state: State): number?
	for index = #state.line, 1, -1 do
		if not isSpecial(state.line[index].guest) then
			return index
		end
	end
	return nil
end

-- Moves the door on to `now`: guests who waited too long leave, and a new guest arrives if it's time: every
-- Door.arriveSeconds, or every Guests.arriveSecondsFull when the club is full, while the line is shorter than
-- Door.maxQueue. At a full line a common newcomer turns round, and a special one pushes out the last common (counted
-- as left); with no common to push out nobody arrives. `luck` multiplies the odds of special guests. Returns how
-- many left the line unserved (for the "they're leaving" hint), and who arrived.
function GuestLine.tick(
	state: State,
	now: number,
	capacity: number,
	floor: number,
	luck: number
): (number, Types.Guest?)
	local left = 0
	for index = #state.line, 1, -1 do
		local waiting = state.line[index]
		if waiting.patience and now - waiting.arrived >= waiting.patience then
			table.remove(state.line, index)
			left += 1
		end
	end

	local interval = if GuestLine.isFull(state, capacity)
		then Balance.Guests.arriveSecondsFull
		else Balance.Door.arriveSeconds
	if now - state.lastArrival < interval then
		return left, nil
	end
	state.lastArrival = now

	local atLeast: Types.Rarity? = nil
	if state.firstRare and state.arrivals + 1 == Balance.Guests.firstRareArrival then
		atLeast = "rare"
	end
	local guest = GuestRoll.guest(state.rng, state.nextId, floor, luck, atLeast)
	if #state.line >= Balance.Door.maxQueue then
		local pushed = if isSpecial(guest) then lastCommon(state) else nil
		if not pushed then
			return left, nil
		end
		table.remove(state.line, pushed)
		left += 1
	end
	if atLeast then
		state.firstRare = false
	end
	enqueue(state, { guest = guest, arrived = now, patience = GuestRarity.byId[guest.rarity].patience })
	state.nextId += 1
	state.arrivals += 1
	return left, guest
end

-- Lets the first guest in the line in, if the club isn't full. Returns who came in.
function GuestLine.letIn(state: State, capacity: number): Types.Guest?
	if #state.line == 0 or GuestLine.isFull(state, capacity) then
		return nil
	end
	local waiting = table.remove(state.line, 1) :: Waiting
	table.insert(state.inside, waiting.guest)
	return waiting.guest
end

-- The first guest in the line comes in and the guest inside with number `sendHomeId` goes home. Returns (came in,
-- went home), both nil when there's nobody in line or nobody inside with that number. Never picks who goes home.
function GuestLine.swap(state: State, sendHomeId: number): (Types.Guest?, Types.Guest?)
	if #state.line == 0 then
		return nil, nil
	end
	local home = GuestLine.sendHome(state, sendHomeId)
	if not home then
		return nil, nil
	end
	local waiting = table.remove(state.line, 1) :: Waiting
	table.insert(state.inside, waiting.guest)
	return waiting.guest, home
end

-- The first guest in the line leaves.
function GuestLine.turnAway(state: State): Types.Guest?
	local waiting = table.remove(state.line, 1)
	return if waiting then waiting.guest else nil
end

-- Sends a guest inside home, at any time.
function GuestLine.sendHome(state: State, id: number): Types.Guest?
	for index, guest in state.inside do
		if guest.id == id then
			return table.remove(state.inside, index)
		end
	end
	return nil
end

-- Puts a guest in the line without an arrival (the VIP line of a club that was away). The guest gets the next
-- number. `patience` nil waits until served.
function GuestLine.join(state: State, guest: Types.Guest, now: number, patience: number?)
	local copy = table.clone(guest)
	copy.id = state.nextId
	state.nextId += 1
	enqueue(state, { guest = copy, arrived = now, patience = patience })
end

-- Lets `seconds` pass without the waiting guests losing patience (the owner is playing a DJ set).
function GuestLine.hold(state: State, seconds: number)
	for _, waiting in state.line do
		waiting.arrived += seconds
	end
end

-- When each waiting guest gives up, on the door's clock, in line order; math.huge for a guest without patience.
function GuestLine.giveUpTimes(state: State): { number }
	local times = table.create(#state.line)
	for index, waiting in state.line do
		times[index] = if waiting.patience then waiting.arrived + waiting.patience else math.huge
	end
	return times
end

-- How a waiting guest feels with `secondsLeft` before they give up: calm, restless near the end, then angry.
function GuestLine.mood(secondsLeft: number): "calm" | "restless" | "angry"
	if secondsLeft <= Balance.Door.angrySeconds then
		return "angry"
	elseif secondsLeft <= Balance.Door.restlessSeconds then
		return "restless"
	end
	return "calm"
end

-- "id.floor.rarityIndex.role.look,..." for the plot's InsideGuests and LineGuests attributes.
function GuestLine.encode(guests: { Types.Guest }): string
	local parts = table.create(#guests)
	for index, guest in guests do
		parts[index] = string.format(
			"%d.%d.%d.%d.%d",
			guest.id,
			guest.floor,
			GuestRarity.index[guest.rarity],
			guest.role,
			guest.look
		)
	end
	return table.concat(parts, ",")
end

-- The guests in an encoded list. Anything that isn't five whole numbers with a known rarity is skipped.
function GuestLine.decode(text: string): { Types.Guest }
	local guests = {}
	for part in string.gmatch(text, "[^,]+") do
		local id, floor, rarity, role, look = string.match(part, "^(%d+)%.(%d+)%.(%d+)%.(%d+)%.(%d+)$")
		local tier = GuestRarity.tiers[tonumber(rarity) or 0]
		if id and tier then
			table.insert(guests, {
				id = tonumber(id) :: number,
				floor = tonumber(floor) :: number,
				rarity = tier.id,
				role = tonumber(role) :: number,
				look = tonumber(look) :: number,
			})
		end
	end
	return guests
end

return GuestLine
```

- [ ] **Step 4: Run to see it pass**

```bash
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o /tmp/sm-tagger.json && lune run tools/cloud/runspecs.luau "$PWD" /tmp/sm-tagger.json GuestLine.spec
```

Expected: `[Tests] 24 passed, 0 failed`.

- [ ] **Step 5: Run the whole check**

`bash tools/check.sh`. Expected: `All 4 checks passed.` If StyLua complains, run `stylua src tests` (the code above is already formatted) and re-run.

- [ ] **Step 6: Commit**

```bash
git add src/shared/Economy/GuestLine.luau tests/GuestLine.spec.luau
git commit -m "Guests: GuestLine, the front desk's line with swap, turn away and send home"
```

---

### Task 6: The pacing simulator

**Files:**
- Create: `tests/GuestPacing.spec.luau`
- Create: `tests/PacingSim.luau`

**The typical player** (also in the header comment of `PacingSim.luau`; the numbers are in `PacingSim.player`):
- Buys the next item the moment its price (`Pricing.effects`) is in cash, one action per second.
- Lets the first guest in while the club has room; when full, swaps the weakest guest for the first in line only if the newcomer earns more. Worse guests are left to give up (turning away has no gain).
- Plays a DJ set (80 s, the line waits through `GuestLine.hold`) whenever the hype has run out and nothing else is to do. **Typical stars: 2.** `Balance.Set.starShares` gives a star at 15%, 40% and 75% of the best score: a player who plays the pads but misses a lot is at 40%, a beginner at 15%, a practised player at 75%. The spec also checks that 1 star is slower and 3 stars faster, so the choice can be questioned without breaking the targets. A set gives the hype of `Balance.Set.hype[stars]`, the luck `Balance.Guests.luckByStars[stars]` while it lasts, and a tip of `tipSeconds[stars]` of the items' income.
- Grants a guest's wish (one every `Balance.Wishes.minSeconds` to `maxSeconds` once 2 guests are inside, lapsing after `waitSeconds`) and fixes a blown speaker (one every `Balance.Events.minSeconds` to `maxSeconds`) when there is nothing better to do; each pays its tip. They count as things to do (contract rule), so they end a gap. The photographer is left out (it needs a caught drop).
- Income is collected every second (the register cap is ignored) as `(items + guests) x hype`: the contract says every modifier applies to the guests' income too. The track bonus is left out (a typical player has bought no tracks yet), and so is the income lost while a speaker is blown (the player fixes it at once).
- Move On costs nothing, keeps the cash, empties the line, brings every guest inside, and the hype keeps running.

**Measured per floor:** the seconds to finish it (the spec uses the median of 8 simulated players), the longest gap (seconds in a row with no item affordable, no guest to let in or swap, no wish or event to do and no set to start; a set takes the player's time, so it is not a gap), and the number of swaps. Over 200 players: the 90th percentile of the minutes until an epic-or-better and a legendary-or-better first comes to the door.

**Speed** (measured in a scratch copy with this code): one full play-through takes about 0.08 s in Lune; one rare-study player, who stops once both rare guests have come, about 0.007 s. The pacing spec runs 8 + 9 full play-throughs and 200 short ones: about 3 s on top of the 3 s the other specs take. If `tools/check.sh` becomes too slow, run the other specs with a filter, do not shrink the study.

- [ ] **Step 1: Write the failing spec**

Create `tests/GuestPacing.spec.luau`:

```lua
--!strict
-- The pacing targets of docs/superpowers/specs/2026-11-17-guests-who-stay-design.md, checked by the simulated player
-- of tests/PacingSim: every floor within 15% of the minutes in Balance.Pricing, and how long the unluckiest 10% wait for
-- their first epic and legendary. The table also prints the longest gap with nothing to do; the spec's target is no gap over
-- 2 minutes, and the assertion for it only goes in once it passes or Filip has decided (see the plan, Task 7).
-- Run just these (they print the table): lune run tools/cloud/runspecs.luau "$PWD" <sourcemap> GuestPacing

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Locations = require(Shared.Config.Locations)
local PacingSim = require(script.Parent.PacingSim)
local T = require(script.Parent.TestUtil)

local PLAYERS = 8 -- full play-throughs for the minutes and the gaps (about 0.1 s each)
local RARE_PLAYERS = 200 -- play-throughs that stop when both rare guests have come (about 0.007 s each)
local TOLERANCE = 0.15 -- the spec: every floor within 15% of its minutes
-- What the unluckiest 10% may wait (minutes since the start of play). A ceiling that catches a mistake, not a target:
-- the fans meter (spec, "Later") is the fix if real players wait too long.
local EPIC_P90_MAX = 60
local LEGENDARY_P90_MAX = 240

local study: PacingSim.Study? = nil
local rares: PacingSim.RareStudy? = nil

local function getStudy(): PacingSim.Study
	if not study then
		study = PacingSim.study(PLAYERS)
	end
	return study :: PacingSim.Study
end

local function getRares(): PacingSim.RareStudy
	if not rares then
		rares = PacingSim.rareStudy(RARE_PLAYERS)
	end
	return rares :: PacingSim.RareStudy
end

return {
	["every floor takes the minutes it should, within 15%"] = function()
		for floor, location in Locations do
			local target = Balance.Pricing.locations[location.id].minutes
			local median = getStudy().floors[floor].minutes
			T.truthy(
				math.abs(median / target - 1) <= TOLERANCE,
				string.format("%s: %.1f minutes, target %d (+-%d%%)", location.id, median, target, TOLERANCE * 100)
			)
		end
	end,

	["the unluckiest 10% don't wait too long for their first epic and legendary"] = function()
		local found = getRares()
		T.equal(found.never, 0, "players who never saw both in the run")
		T.truthy(found.epic <= EPIC_P90_MAX, string.format("first epic after %.0f minutes", found.epic))
		T.truthy(
			found.legendary <= LEGENDARY_P90_MAX,
			string.format("first legendary after %.0f minutes", found.legendary)
		)
	end,

	["a better player climbs faster: 3 stars beat 2 beat 1"] = function()
		local one = PacingSim.study(3, 1).totalMinutes
		local two = PacingSim.study(3, 2).totalMinutes
		local three = PacingSim.study(3, 3).totalMinutes
		T.truthy(one > two and two > three, string.format("%.0f, %.0f and %.0f minutes", one, two, three))
	end,

	["the same seed plays the same climb"] = function()
		local a = PacingSim.run({ seed = 77 })
		local b = PacingSim.run({ seed = 77 })
		T.equal(a.seconds, b.seconds)
		T.equal(a.finished, true)
		T.equal(a.firstEpic, b.firstEpic)
		T.equal(#a.floors, #Locations)
	end,

	["the table, for the tuning log"] = function()
		warn("\n" .. PacingSim.report(getStudy(), getRares()))
	end,
}
```

- [ ] **Step 2: Run it to see it fail**

```bash
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o /tmp/sm-tagger.json && lune run tools/cloud/runspecs.luau "$PWD" /tmp/sm-tagger.json GuestPacing.spec
```

Expected: `[Tests] GuestPacing.spec failed to load: ...` (no `PacingSim`), `[Tests] 0 passed, 1 failed`.

- [ ] **Step 3: Write the simulator**

Create `tests/PacingSim.luau`:

```lua
--!strict
-- A pure, seeded simulation of a typical player climbing from floor 1 to floor 10, one second at a time
-- (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md, "The wait inside a floor"). It uses the real rules
-- (Pricing, Income, Crowd, GuestRoll, GuestIncome, GuestLine) and the player below, so tuning Balance.Pricing.activeFactor,
-- Balance.Pricing.timeGrowth and Balance.Guests.guestShare shows at once in the minutes each floor takes. Not a spec
-- itself: tests/GuestPacing.spec asserts the targets, and prints this table.
--
-- The typical player:
--   * buys the next item the moment its price is in their cash (one action per second, like a click);
--   * lets the first guest in the line in while the club has room, and when it is full swaps the weakest guest for the
--     first in line if the newcomer earns more; a worse guest is left to give up (turning away is a chore with no gain);
--   * plays a DJ set (`setSeconds` long, the line waits) whenever the hype has run out and nothing else is to do,
--     and earns `stars` stars, then the hype and the luck of that many stars, and the tip;
--   * grants a guest's wish and fixes a blown speaker when they have nothing better to do (a wish comes every
--     Balance.Wishes.minSeconds to maxSeconds once 2 guests are in, lapses after waitSeconds; a speaker blows every
--     Balance.Events.minSeconds to maxSeconds; each pays its tip). Both count as things to do, so they end a gap;
--   * collects income every second (the register's cap is ignored).
-- Left out, so the real game can be a little faster: tracks bought in the shop, the photographer (it needs a caught drop),
-- goal rewards, the income lost while a speaker is blown (the player fixes it at once).
-- Assumed (check them against Services/Income when the server moves onto the new rules): the hype multiplies the
-- guests' income as well as the items'; a set's tip is `tipSeconds` of the items' income; Move On empties the line
-- but every guest inside comes up and the hype keeps running; Move On costs nothing and keeps the cash.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local GuestIncome = require(Shared.Economy.GuestIncome)
local GuestLine = require(Shared.Economy.GuestLine)
local GuestRarity = require(Shared.Config.GuestRarity)
local Income = require(Shared.Economy.Income)
local Items = require(Shared.Config.Items)
local Locations = require(Shared.Config.Locations)
local Pricing = require(Shared.Economy.Pricing)
local Rng = require(Shared.Util.Rng)
local Types = require(Shared.Types)

local PacingSim = {}

-- The typical player's numbers.
PacingSim.player = {
	-- Two stars: a set earns a star at 15%, 40% and 75% of the best possible score (Balance.Set.starShares), so
	-- 2 stars is a player who plays the pads but misses a lot; 1 star is a beginner, 3 a practised player.
	stars = 2,
	setSeconds = 80, -- one DJ set, from E at the decks to the result
}

-- The longest the simulation runs before it gives up on a player who can't afford the next item.
local GIVE_UP_SECONDS = 60 * 3600

export type Options = {
	seed: number,
	stars: number?, -- the player's stars per set (PacingSim.player.stars when nil)
	stopAtRares: boolean?, -- stop once an epic and a legendary have both come to the door
}

export type Floor = {
	seconds: number, -- from the Move On (or the start) to the last item of the floor
	longestGap: number, -- the most seconds in a row with nothing to do
	swaps: number, -- guests sent home to make room
}

export type Result = {
	floors: { Floor },
	seconds: number,
	finished: boolean, -- false when the player never afforded an item within GIVE_UP_SECONDS
	firstEpic: number?, -- the second an epic or better came to the door
	firstLegendary: number?, -- the second a legendary or better came to the door
}

-- One play-through to floor 10 (or until both rare guests have come to the door, with `stopAtRares`).
function PacingSim.run(options: Options): Result
	local stars = options.stars or PacingSim.player.stars
	local hype = Balance.Set.hype[stars]
	local luckOfHype = Balance.Guests.luckByStars[stars]
	local epicRank, legendaryRank = GuestRarity.index.epic, GuestRarity.index.legendary

	-- What a guest earns, from numbers worked out once (GuestIncome.perSecond gives the same, slower).
	local base = {}
	for floor in Locations do
		base[floor] = GuestIncome.floorBase(floor)
	end
	local function earns(guest: Types.Guest): number
		return base[guest.floor] * GuestRarity.byId[guest.rarity].earns
	end

	local door = GuestLine.new(0, options.seed, nil, true)
	local result: Result = { floors = {}, seconds = 0, finished = false }
	local cash = Balance.Start.cash
	local now = 0
	local guestIncome = 0
	local hypeEnds, setEnds = 0, nil :: number?
	-- Wishes and blown speakers come on their own clock (Balance.Wishes, Balance.Events); the player does them when free.
	local chance = Rng.new(options.seed * 3 + 11)
	local function after(range: { min: number, max: number }): number
		return now + range.min + chance:nextNumber() * (range.max - range.min)
	end
	local wishRange = { min = Balance.Wishes.minSeconds, max = Balance.Wishes.maxSeconds }
	local eventRange = { min = Balance.Events.minSeconds, max = Balance.Events.maxSeconds }
	local nextWish, wishUntil, wishWaiting = after(wishRange), 0, false
	local nextEvent, eventWaiting = after(eventRange), false

	for floor, location in Locations do
		local items = Items[location.id]
		local costs = Pricing.effects(location.id)
		local bought: { [string]: boolean } = { [items[1].id] = true } -- the first item is free
		local owned = 1
		local itemIncome = Income.perSecond(location.id, bought)
		local capacity = GuestLine.capacity(location.id, bought)
		local started = now
		local gap, longestGap, swaps = 0, 0, 0
		door.line = {} -- the new floor's door starts empty; the guests inside came up
		door.lastArrival = now

		while owned < #items do
			if now - started > GIVE_UP_SECONDS then
				result.seconds = now
				return result
			end
			-- One second passes: income comes in, the door moves on.
			local hyped = now < hypeEnds
			cash += (itemIncome + guestIncome) * (if hyped then hype.multiplier else 1)
			now += 1
			local _, arrived = GuestLine.tick(door, now, capacity, floor, if hyped then luckOfHype else 1)
			if arrived then
				local rank = GuestRarity.index[arrived.rarity]
				if rank >= epicRank and not result.firstEpic then
					result.firstEpic = now
				end
				if rank >= legendaryRank and not result.firstLegendary then
					result.firstLegendary = now
				end
				if options.stopAtRares and result.firstEpic and result.firstLegendary then
					result.seconds = now
					return result
				end
			end

			if not wishWaiting and now >= nextWish and #door.inside >= Balance.Wishes.minGuests then
				wishWaiting, wishUntil = true, now + Balance.Wishes.waitSeconds
			elseif wishWaiting and now >= wishUntil then
				wishWaiting, nextWish = false, after(wishRange) -- it lapsed
			end
			if not eventWaiting and now >= nextEvent then
				eventWaiting = true
			end

			if setEnds then
				GuestLine.hold(door, 1) -- the line waits while the owner is at the decks
				gap = 0
				if now >= setEnds then
					setEnds = nil
					hypeEnds = now + hype.seconds
					cash += math.floor(itemIncome * Balance.Set.tipSeconds[stars] + 0.5)
				end
				continue
			end

			-- The player does one thing: buy, let in or swap, or start a set; otherwise they wait.
			local cost = costs[items[owned + 1].id].cost
			local head = door.line[1]
			local acted = false
			if cash >= cost then
				cash -= cost
				owned += 1
				bought[items[owned].id] = true
				itemIncome = Income.perSecond(location.id, bought)
				capacity = GuestLine.capacity(location.id, bought)
				acted = true
			elseif head then
				if not GuestLine.isFull(door, capacity) then
					GuestLine.letIn(door, capacity)
					guestIncome += earns(head.guest)
					acted = true
				else
					local weakest = door.inside[1]
					for _, guest in door.inside do
						if earns(guest) < earns(weakest) then
							weakest = guest
						end
					end
					if earns(head.guest) > earns(weakest) then
						guestIncome += earns(head.guest) - earns(weakest)
						GuestLine.swap(door, weakest.id)
						swaps += 1
						acted = true
					end
				end
			end
			if not acted and wishWaiting then
				cash += math.max(Balance.Wishes.minTip, math.floor(itemIncome * Balance.Wishes.tipSeconds + 0.5))
				wishWaiting, nextWish = false, after(wishRange)
				acted = true
			end
			if not acted and eventWaiting then
				cash += math.floor(itemIncome * Balance.Events.speaker.tipSeconds + 0.5)
				eventWaiting, nextEvent = false, after(eventRange)
				acted = true
			end
			if not acted and now >= hypeEnds then
				setEnds = now + PacingSim.player.setSeconds
				acted = true
			end
			if acted then
				gap = 0
			else
				gap += 1
				longestGap = math.max(longestGap, gap)
			end
		end
		result.floors[floor] = { seconds = now - started, longestGap = longestGap, swaps = swaps }
	end
	result.seconds = now
	result.finished = true
	return result
end

-- The `share` (0..1) percentile of a list of numbers: the smallest value that `share` of them don't exceed.
function PacingSim.percentile(values: { number }, share: number): number
	local sorted = table.clone(values)
	table.sort(sorted)
	return sorted[math.max(1, math.ceil(share * #sorted))]
end

-- The seed of the `index`th simulated player: spread out, so neighbours don't share a lot of luck.
function PacingSim.seedFor(index: number): number
	return 1000 + index * 7919
end

export type FloorStudy = {
	minutes: number, -- the median over the players
	slowest: number,
	fastest: number,
	longestGap: number, -- the worst gap of any player, in seconds
}

export type Study = {
	players: number,
	floors: { FloorStudy },
	totalMinutes: number, -- the median total
}

-- `players` play-throughs to floor 10. Used for the floors' minutes and gaps.
function PacingSim.study(players: number, stars: number?): Study
	local minutes: { { number } } = {}
	local gaps: { number } = {}
	local totals: { number } = {}
	for floor in Locations do
		minutes[floor] = {}
		gaps[floor] = 0
	end
	for index = 1, players do
		local result = PacingSim.run({ seed = PacingSim.seedFor(index), stars = stars })
		assert(result.finished, "the simulated player never finished")
		table.insert(totals, result.seconds / 60)
		for floor, one in result.floors do
			table.insert(minutes[floor], one.seconds / 60)
			gaps[floor] = math.max(gaps[floor], one.longestGap)
		end
	end
	local study: Study = { players = players, floors = {}, totalMinutes = PacingSim.percentile(totals, 0.5) }
	for floor in Locations do
		study.floors[floor] = {
			minutes = PacingSim.percentile(minutes[floor], 0.5),
			slowest = PacingSim.percentile(minutes[floor], 1),
			fastest = PacingSim.percentile(minutes[floor], 0),
			longestGap = gaps[floor],
		}
	end
	return study
end

export type RareStudy = { players: number, epic: number, legendary: number, never: number }

-- The 90th percentile of the minutes until an epic, and until a legendary, first comes to the door, over `players`
-- who each play until both have come (a player who never sees one counts as infinity: `never` says how many).
function PacingSim.rareStudy(players: number, stars: number?): RareStudy
	local epics: { number } = {}
	local legendaries: { number } = {}
	local never = 0
	for index = 1, players do
		local result = PacingSim.run({ seed = PacingSim.seedFor(index), stars = stars, stopAtRares = true })
		table.insert(epics, if result.firstEpic then result.firstEpic / 60 else math.huge)
		table.insert(legendaries, if result.firstLegendary then result.firstLegendary / 60 else math.huge)
		if not (result.firstEpic and result.firstLegendary) then
			never += 1
		end
	end
	return {
		players = players,
		epic = PacingSim.percentile(epics, 0.9),
		legendary = PacingSim.percentile(legendaries, 0.9),
		never = never,
	}
end

-- The numbers as a table of text, for the tuning log.
function PacingSim.report(study: Study, rares: RareStudy): string
	local lines = {
		string.format("%d simulated players, %d stars a set", study.players, PacingSim.player.stars),
		"floor        target  median   range          longest gap",
	}
	for floor, location in Locations do
		local one = study.floors[floor]
		local target = Balance.Pricing.locations[location.id].minutes
		table.insert(
			lines,
			string.format(
				"%-11s %5.0f  %6.1f   %5.1f-%5.1f   %4d s   (%+.0f%%)",
				location.id,
				target,
				one.minutes,
				one.fastest,
				one.slowest,
				one.longestGap,
				(one.minutes / target - 1) * 100
			)
		)
	end
	table.insert(lines, string.format("whole climb, median: %.0f minutes", study.totalMinutes))
	table.insert(
		lines,
		string.format(
			"unluckiest 10%% (%d players): first epic after %.0f min, first legendary after %.0f min, %d never in the run",
			rares.players,
			rares.epic,
			rares.legendary,
			rares.never
		)
	)
	return table.concat(lines, "\n")
end

return PacingSim
```

- [ ] **Step 4: Run the spec to see the first numbers**

```bash
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o /tmp/sm-tagger.json && lune run tools/cloud/runspecs.luau "$PWD" /tmp/sm-tagger.json GuestPacing.spec
```

Expected with `activeFactor = 2.2` and `guestShare = 0.3`: the simulator runs without error; "every floor takes the minutes it should" fails with a floor far too fast (in the author's dry run every floor was 23% to 47% too fast); the table is printed after `WARN`. "the same seed", "3 stars beat 2 beat 1" and the table test pass. This failing spec is the starting point of Task 7; do not commit it yet. (The spec has no gap assertion yet: the table prints the gaps, and Task 7 decides.)

- [ ] **Step 5: Commit the simulator alone**

```bash
git add tests/PacingSim.luau
git commit -m "Guests: the pacing simulator (a typical player from floor 1 to 10)"
```

---

### Task 7: Tune, record and commit

**Files:**
- Modify: `src/shared/Config/Balance.luau` (`Pricing.activeFactor`, `Guests.guestShare`, maybe `Pricing.timeGrowth`, `Start.cash`)
- Modify: `tests/GuestPacing.spec.luau` (the two p90 ceilings, and the gap test once it passes)

The final numbers are only known when this task runs. What follows is the method, plus what the author's dry run in a scratch copy found, so you know what to expect; **your numbers win**.

The knobs, in this order (spec: "`activeFactor`, `guestShare` and `timeGrowth` are retuned until they are met"):
1. `Pricing.activeFactor` scales every price: raising it makes every floor take longer by about the same share.
2. `Guests.guestShare` moves time between early and late floors: guests are a bigger share of the income on high floors, so a higher share makes late floors shorter relative to early ones.
3. `Pricing.timeGrowth` (start 1.08) shapes the wait inside a floor and moves the totals only slightly.

- [ ] **Step 1: Print the table**

```bash
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o /tmp/sm-tagger.json && lune run tools/cloud/runspecs.luau "$PWD" /tmp/sm-tagger.json GuestPacing.spec
```

Read the `(+/-%)` column and write down each floor's deviation.

- [ ] **Step 2: Tune `activeFactor`**

Edit `Balance.Pricing.activeFactor` in steps of 0.2 (dry run: 2.2 gave -23% to -45% before wishes and events were counted; with them, 3.4 gave -23% to +6% and 3.8 about -14% to +11%; 4.6 gave +30% on floor 1). Re-run Step 1 after each change. Stop when the floors' deviations are centred around 0%.

- [ ] **Step 3: Tune `guestShare`**

If the early floors are too slow and the late floors too fast (positive on the left, negative on the right; the dry run had +11% on garage and -14% on neon), lower `Guests.guestShare` by 0.02 to 0.05; if the opposite, raise it. The dry run landed on 0.25 (0.2 and 0.3 were worse). After each change adjust `activeFactor` by 0.1 to re-centre. Repeat until every floor is within 15%.

- [ ] **Step 4: If `Economy.spec` complains about the first button**

`Economy.spec` "a new player can afford the first paid button" needs the first paid frat item to cost no more than `Balance.Start.cash`. A higher `activeFactor` makes it cost more (at 3.8 it costs about 110, against the 100 from Task 2). Raise `Balance.Start.cash` to a round number above that cost (the dry run: 150) and re-tune once, since a higher start cash makes floor 1 shorter. Say so in your report: `Start.cash` is not one of the three knobs.

- [ ] **Step 5: If the minutes still fail, change `timeGrowth`**

Only if one floor stays outside 15% after Steps 2-3, change `Pricing.timeGrowth` by 0.02 (keep it between 1.0 and 1.15, which the Config spec checks) and go back to Step 2. If two rounds of this don't bring every floor within 15%, stop (`CLAUDE.md` rule 11) and report the table.

- [ ] **Step 6: The gap target (stop and ask)**

The spec wants no gap over 120 s with nothing to do (no item affordable, no better guest, no wish or event, no set to start). Read the "longest gap" column. The dry run (wishes and events counted) gave 41 s on floor 1, 81-83 s on floors 2-3, then 105 to 126 s on floors 4-10, so a few floors were just over, held up by the 70-130 s spacing of wishes and the 150 s hype. Your numbers decide:

1. If every floor is at or under 120 s: add the constant `local MAX_GAP = 120 -- the spec: no gap with nothing to do over 2 minutes (seconds)` below `TOLERANCE` in `tests/GuestPacing.spec.luau`, and this test inside the returned table, after the minutes test:

```lua
	["no floor leaves the player with nothing to do for more than 2 minutes"] = function()
		for floor, location in Locations do
			local gap = getStudy().floors[floor].longestGap
			T.truthy(gap <= MAX_GAP, string.format("%s: a gap of %d s, allowed %d s", location.id, gap, MAX_GAP))
		end
	end,
```

2. If any floor is over 120 s: **stop here and ask Filip** (CLAUDE.md rule 11), with the table. Do not add the assertion, do not loosen it and do not add a tolerance table without his OK. Options to put to him: accept the longer gap (say how long, on which floors), shorten the hype (`Balance.Set.hype` seconds), or add something to do. Carry on with Steps 7 to 10 without the gap test (the spec prints the gaps), and report the open question; the gap test goes in when he has decided.

- [ ] **Step 7: The 90th percentiles**

The spec's last test prints "unluckiest 10% (200 players): first epic after N min, first legendary after M min" (dry run: 14 and 59 minutes). Set `EPIC_P90_MAX` and `LEGENDARY_P90_MAX` in the spec to the measured value plus 25%, rounded up to the next 5 minutes, so the ceiling catches a mistake but not noise. If the legendary wait is over 3 hours, report it: the spec says the fans meter is the first fix and that is Filip's call.

- [ ] **Step 8: Record the result in `Balance`**

Above `Balance.Pricing` (it already has a comment; add this below that comment) write, with the real numbers of your last table:

```lua
-- Tuned with tests/PacingSim (2026-11-17; a typical player: 2 stars a set; 8 players): minutes per floor against the
-- targets below: frat +X%, garage +X%, ... karaoke +X% (whole climb N minutes). Unluckiest 10% (200 players): first
-- epic after N minutes, first legendary after M. Longest gap with nothing to do: N s (target 120). Changed from the
-- first numbers: activeFactor 2.2 -> A, guestShare 0.3 -> G, timeGrowth 1.08 (kept, or T), Start.cash 100 -> C (if
-- changed again).
```

and put the table the spec printed into your report.

- [ ] **Step 9: Run the whole check**

`bash tools/check.sh`. Expected: `All 4 checks passed.`

- [ ] **Step 10: Commit**

```bash
git add src/shared/Config/Balance.luau tests/GuestPacing.spec.luau
git commit -m "Guests: tune activeFactor and guestShare with the pacing simulator, pacing spec"
```

---

## Self-review (done when writing)

- **Spec coverage:** odds add to 100 (Tasks 2, 3); a locked rarity rolls down (Task 3); the second guest of a new save is rare (Task 5); luck only moves chance away from common (Task 3); commons still line up when the club is full, slower (Task 5); a rare guest goes to the front and pushes out the last common (Task 5); letting in when full needs a chosen guest and never sends one home itself (Task 5); turning away lets nobody in (Task 5); a guest earns the same on every floor (Task 4); the pacing targets (Tasks 6, 7; the gap assertion only once it passes or Filip decides). Not in this plan, by the contract: guests riding up on Move On (plan 2; Task 5 only shows they fit the `isFull` rule), away income (plan 5), the save (plan 2).
- **Names:** `GuestLine.new/capacity/isFull/tick/letIn/swap/turnAway/sendHome/join/hold/giveUpTimes/mood/encode/decode`, `GuestRoll.odds/rarity/guest`, `GuestIncome.perSecond/total/weakestFirst` (+ `floorBase`) and `PacingSim.run/study/rareStudy/report/percentile/seedFor` are the same in every task.
- **Contract updates applied:** `giveUpTimes` returns `{ number }` with `math.huge`; `GuestLine.new` keeps ids and starts `nextId` one past the highest; the simulator multiplies the guests' income by the hype; `Types.luau` edits are only `Rarity` and `Guest`.

## Execution

Two options: subagent-driven (a fresh agent per task, a reviewer between tasks; recommended) or inline with `superpowers:executing-plans`. Every commit keeps `bash tools/check.sh` green: Task 6 commits only the simulator (the pacing spec stays uncommitted and red until Task 7 makes it pass).
