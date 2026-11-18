# Guests Who Stay 4: Luck From DJ Sets Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** While a DJ set's hype lasts, the guests who arrive at the door are luckier (`Balance.Guests.luckByStars[stars]`, 1 without hype), and the HUD shows that luck beside the hype.

**Architecture:** `Economy/Boost` (pure) keeps the set's `stars` in the hype and answers `Boost.luck(boost, now)`. `Services/Decks` (which already owns the hype and its expiry) exposes `Decks.luck(state)` and publishes the plot attribute `BoostLuck`. `Services/Door` passes `Decks.luck(state)` to `GuestLine.tick`. The HUD reads `BoostLuck` and shows it in the hype panel. The server decides the luck; the client only displays it.

**Tech Stack:** Luau (`--!strict`), Rojo, Lune specs (`tests/*.spec.luau`), Studio MCP for the final check.

**Spec:** `docs/superpowers/specs/2026-11-17-guests-who-stay-design.md`, section "Luck from DJ sets" (1 star x1.25, 2 stars x1.5, 3 stars x2.5, taken from common; the HUD shows the luck beside the hype).
**Contract:** `docs/superpowers/plans/2026-11-17-guests-who-stay-00-contract.md` (read it first; this plan changes nothing in it).

## Before you start

- [ ] **Read** `CLAUDE.md`, the spec section above, the contract (ownership table, "Rules for every agent"), and `.claude/skills/roblox-ui/SKILL.md` (the HUD part).
- [ ] **Plans 1 and 2 must be done.** Check:

```bash
cd /c/Users/filip/dj-game
ls src/shared/Economy/GuestRoll.luau src/shared/Economy/GuestLine.luau
grep -n "luckByStars" src/shared/Config/Balance.luau
grep -n "GuestLine.tick" src/server/Services/Door.luau
```

Expected: both files listed; one `luckByStars = { 1.25, 1.5, 2.5 }` line; one `GuestLine.tick(` call in `Door.luau`. If any is missing, stop: plan 2 or plan 1 is not finished, and this plan has nothing to build on.
- [ ] **Files this plan may write** (contract, plan 4): `src/shared/Economy/Boost.luau`, `src/server/Services/Door.luau` (luck only), `src/server/Services/Decks.luau` (the stars/luck), `src/client/UI/Hud.luau` (luck beside the hype), `tests/Boost.spec.luau`. Nothing else. Re-read a file right before editing it (other plans share this checkout; vault: "Running Many AI Agents on One Roblox Place"). Stage by path; never `git add -A`.

## File structure

| File | Change |
| --- | --- |
| `src/shared/Economy/Boost.luau` | `Boost.Boost` gets `stars: number?`; `forStars` sets it; `combine` keeps it; new `Boost.luck`, `Boost.hudText` |
| `tests/Boost.spec.luau` | six new specs (stars kept, luck by stars, config sane, odds move, HUD text) |
| `src/server/Services/Decks.luau` | `Decks.luck(state)`; `publishBoost` also sets the plot attribute `BoostLuck` |
| `src/server/Services/Door.luau` | the luck argument of `GuestLine.tick` becomes `Decks.luck(state)` |
| `src/client/UI/Hud.luau` | the hype panel shows the luck (wider panel, text from `Boost.hudText`) |

**Why `stars` is optional (`number?`):** `Services/PlayerState` declares its own local `Boost` type `{ multiplier, endsAt }` for `state.boost`, and plan 4 may not write that file. A type with an optional `stars` accepts a value of that shape in both directions, so nothing else has to change, and a boost without stars simply gives luck 1.

**Why the luck lives in `Decks`:** it already owns `state.boost` (it creates it, publishes it and clears it when the hype ends), and `Door` already requires `Decks` (`Decks.inSet`). Door asks one function; the HUD number and the door's number cannot differ.

---

### Task 1: The hype keeps its stars and gives a luck (pure, with specs)

**Files:**
- Modify: `src/shared/Economy/Boost.luau`
- Modify: `tests/Boost.spec.luau`

- [ ] **Step 1: Write the failing specs**

Replace the whole of `tests/Boost.spec.luau` with this (the four existing specs are kept word for word; six are new):

```lua
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Boost = require(Shared.Economy.Boost)
local GuestRoll = require(Shared.Economy.GuestRoll)
local T = require(script.Parent.TestUtil)

local HYPE = Balance.Set.hype
local LUCK = Balance.Guests.luckByStars

return {
	["a set's stars give the hype, and no stars give none"] = function()
		local two = Boost.forStars(2, 10) :: Boost.Boost
		T.equal(two.multiplier, HYPE[2].multiplier)
		T.equal(two.endsAt, 10 + HYPE[2].seconds)
		T.equal(Boost.forStars(0, 10), nil)
	end,

	["a stronger hype replaces a weaker one, never the other way round"] = function()
		local one = Boost.forStars(1, 0)
		local three = Boost.forStars(3, 5)
		T.equal(Boost.combine(one, three, 5), three)
		T.equal(Boost.combine(three, Boost.forStars(1, 6), 6), three)
	end,

	["hype never stacks; an equal one only extends the time"] = function()
		local first = Boost.forStars(2, 0)
		local second = Boost.forStars(2, 10) :: Boost.Boost
		local combined = Boost.combine(first, second, 10) :: Boost.Boost
		T.equal(combined.multiplier, HYPE[2].multiplier)
		T.equal(combined.endsAt, second.endsAt)
	end,

	["an expired hype counts for nothing"] = function()
		local one = Boost.forStars(1, 0)
		T.equal(Boost.multiplier(one, 1), HYPE[1].multiplier)
		T.equal(Boost.multiplier(one, HYPE[1].seconds + 1), 1)
		local later = Boost.forStars(1, 1000)
		T.equal(Boost.combine(Boost.forStars(3, 0), later, 1000), later)
	end,

	["a set's hype remembers its stars"] = function()
		for stars = 1, #HYPE do
			local boost = Boost.forStars(stars, 0) :: Boost.Boost
			T.equal(boost.stars, stars, "stars " .. stars)
		end
	end,

	["the stars of the hype that stays in effect are kept"] = function()
		local one = Boost.forStars(1, 0)
		local three = Boost.forStars(3, 5)
		T.equal((Boost.combine(one, three, 5) :: Boost.Boost).stars, 3, "stronger replaces")
		T.equal((Boost.combine(three, Boost.forStars(1, 6), 6) :: Boost.Boost).stars, 3, "weaker is ignored")
		local extended = Boost.combine(Boost.forStars(2, 0), Boost.forStars(2, 10), 10) :: Boost.Boost
		T.equal(extended.stars, 2, "an equal one extends and keeps the stars")
	end,

	["the luck follows the stars while the hype lasts and is 1 otherwise"] = function()
		for stars = 1, #HYPE do
			T.equal(Boost.luck(Boost.forStars(stars, 0), 1), LUCK[stars], "stars " .. stars)
		end
		T.equal(Boost.luck(nil, 0), 1, "no hype")
		T.equal(Boost.luck(Boost.forStars(3, 0), HYPE[3].seconds + 1), 1, "expired")
		T.equal(Boost.luck({ multiplier = 2, endsAt = 100 }, 1), 1, "a hype without stars gives no luck")
	end,

	["every hype has a luck above 1 and a better set is luckier"] = function()
		T.equal(#LUCK, #HYPE, "one luck per hype")
		for stars = 1, #LUCK do
			T.truthy(LUCK[stars] > 1, "luck above 1 at " .. stars)
			if stars > 1 then
				T.truthy(LUCK[stars] > LUCK[stars - 1], "luck rises with the stars")
			end
		end
	end,

	["a 3-star set's luck moves chance from common to the rarer guests"] = function()
		local luck = Boost.luck(Boost.forStars(3, 0), 1)
		local floor = 3 -- every tier up to legendary can come here
		-- The stranger test switches rarity off for its control group (plan 6); this spec is about the odds, so it
		-- turns rarity on for its own two calls and puts the setting back.
		local wasOn = Balance.Guests.rarityOn
		Balance.Guests.rarityOn = true
		local base = GuestRoll.odds(floor, 1)
		local lucky = GuestRoll.odds(floor, luck)
		Balance.Guests.rarityOn = wasOn
		T.truthy(lucky.common < base.common, "fewer commons")
		T.near(lucky.legendary, base.legendary * luck, 1e-9, "legendary chance is multiplied by the luck")
		T.near(lucky.epic, base.epic * luck, 1e-9, "epic chance is multiplied by the luck")
		local sum = 0
		for _, chance in lucky do
			sum += chance
		end
		T.near(sum, 100, 1e-6, "the odds still add up to 100")
	end,

	["the hype line shows the luck beside the hype only when there is some"] = function()
		T.equal(Boost.hudText(3, 2.5, 120), "x3 HYPE  x2.5 LUCK  120s")
		T.equal(Boost.hudText(2, 1, 90), "x2 HYPE  90s")
		T.equal(Boost.hudText(1.5, 1.25, 7), "x1.5 HYPE  x1.25 LUCK  7s")
	end,
}
```

- [ ] **Step 2: Run the specs to verify they fail**

```bash
cd /c/Users/filip/dj-game
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o "$TEMP/sourcemap-tagger.json" && lune run tools/cloud/runspecs.luau "$PWD" "$TEMP/sourcemap-tagger.json" Boost
```

Expected: several `[Tests] FAIL Boost.spec > ...` lines (`attempt to call a nil value`, `expected 1, got nil`) and a final `[Tests] 4 passed, 6 failed`.

- [ ] **Step 3: Write the minimal implementation**

In `src/shared/Economy/Boost.luau`, replace the header comment, the `Boost` type, `forStars`, and `combine`, and add `luck` and `hudText` before `return Boost`. The complete new file:

```lua
--!strict
-- The hype after a DJ set: what a set's stars earn, and how a new hype meets the one already running (a
-- stronger one takes over, an equal one extends it, a weaker one is ignored; it never stacks). The hype also
-- gives luck at the door (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md, "Luck from DJ sets"): the
-- set's stars say how much, and the luck lasts exactly as long as the hype.

local Balance = require(script.Parent.Parent.Config.Balance)

local Boost = {}

-- An income multiplier until `endsAt` (server time). `stars` is the set that gave it; services/PlayerState's own
-- copy of this type has no `stars`, so it is optional: a boost without stars gives no luck.
export type Boost = { multiplier: number, endsAt: number, stars: number? }

function Boost.forStars(stars: number, now: number): Boost?
	local spec = Balance.Set.hype[stars]
	if not spec then
		return nil
	end
	return { multiplier = spec.multiplier, endsAt = now + spec.seconds, stars = stars }
end

-- The boost in effect after earning `new` at `now`.
function Boost.combine(current: Boost?, new: Boost?, now: number): Boost?
	local running = if current and current.endsAt > now then current else nil
	if not new then
		return running
	end
	if not running or new.multiplier > running.multiplier then
		return new
	end
	if new.multiplier == running.multiplier then
		return {
			multiplier = new.multiplier,
			endsAt = math.max(new.endsAt, running.endsAt),
			stars = new.stars or running.stars,
		}
	end
	return running
end

function Boost.multiplier(current: Boost?, now: number): number
	return if current and current.endsAt > now then current.multiplier else 1
end

-- The luck the door has while this hype lasts (Balance.Guests.luckByStars), 1 without one. GuestRoll.odds
-- multiplies every rarity above common by it, taking the chance from common.
function Boost.luck(current: Boost?, now: number): number
	if not current or current.endsAt <= now then
		return 1
	end
	local stars = current.stars
	if not stars then
		return 1
	end
	return Balance.Guests.luckByStars[stars] or 1
end

-- The hype panel's line: "x3 HYPE  x2.5 LUCK  120s", or without the luck when there is none.
function Boost.hudText(multiplier: number, luck: number, secondsLeft: number): string
	if luck > 1 then
		return string.format("x%s HYPE  x%s LUCK  %ds", tostring(multiplier), tostring(luck), secondsLeft)
	end
	return string.format("x%s HYPE  %ds", tostring(multiplier), secondsLeft)
end

return Boost
```

- [ ] **Step 3b: Format the two files**

```bash
cd /c/Users/filip/dj-game
export PATH="$PATH:$HOME/.rokit/bin"
stylua src/shared/Economy/Boost.luau tests/Boost.spec.luau
```

Expected: no output.

- [ ] **Step 4: Run the specs to verify they pass**

```bash
cd /c/Users/filip/dj-game
export PATH="$PATH:$HOME/.rokit/bin"
rojo sourcemap tagger.project.json -o "$TEMP/sourcemap-tagger.json" && lune run tools/cloud/runspecs.luau "$PWD" "$TEMP/sourcemap-tagger.json" Boost
```

Expected: `[Tests] 10 passed, 0 failed`.

If "a 3-star set's luck moves chance..." fails on `legendary`, read plan 1's `GuestRoll.odds` (contract: luck multiplies every unlocked tier above common and common takes the rest) before changing anything here: a failure there is plan 1's bug or a contract mismatch, not something to patch in `Boost`. Write it in the report.

- [ ] **Step 5: Run the whole check, then commit**

```bash
cd /c/Users/filip/dj-game
bash tools/check.sh
```

Expected: `All 4 checks passed.` (If it prints that the specs did NOT run, Lune is missing: fix that first; do not commit on "3 of 4".)

```bash
git add src/shared/Economy/Boost.luau tests/Boost.spec.luau
git commit -m "Hype keeps its stars and gives the door luck (Boost.luck), with specs" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Decks gives the luck and publishes it

**Files:**
- Modify: `src/server/Services/Decks.luau` (header comment lines 6-7, `publishBoost` at lines 60-64, after `Decks.inSet` at lines 184-187)

Nothing here runs under Lune (Decks needs real Roblox services); it is checked by `check.sh` (build, lint, format) and in Studio in Task 5.

- [ ] **Step 1: Re-read the file, then edit `publishBoost`**

Re-read `src/server/Services/Decks.luau` (another plan may have touched it). Then replace

```lua
local function publishBoost(state: PlayerState.State)
	local boost = state.boost
	state.plot:SetAttribute("Boost", if boost then boost.multiplier else nil)
	state.plot:SetAttribute("BoostEndsAt", if boost then boost.endsAt else nil)
end
```

with

```lua
local function publishBoost(state: PlayerState.State)
	local boost = state.boost
	state.plot:SetAttribute("Boost", if boost then boost.multiplier else nil)
	state.plot:SetAttribute("BoostEndsAt", if boost then boost.endsAt else nil)
	-- The luck the hype gives the door, for the HUD. Door asks for the same number through Decks.luck.
	local luck = Boost.luck(boost, workspace:GetServerTimeNow())
	state.plot:SetAttribute("BoostLuck", if luck > 1 then luck else nil)
end
```

`publishBoost` already runs when a set gives hype (`finish`) and when the hype expires (the Heartbeat check), so the attribute is set and cleared with `Boost`.

- [ ] **Step 2: Add `Decks.luck` after `Decks.inSet`**

Replace

```lua
-- Whether the player is playing a set right now (the door is kind to them, Services/Door).
function Decks.inSet(player: Player): boolean
	return runs[player] ~= nil
end
```

with

```lua
-- Whether the player is playing a set right now (the door is kind to them, Services/Door).
function Decks.inSet(player: Player): boolean
	return runs[player] ~= nil
end

-- The luck at the owner's door right now: the stars of the running hype (Economy/Boost), 1 without one. A star DJ's
-- guest set gives hype to nobody's luck: only a DJ set the owner played does.
function Decks.luck(state: PlayerState.State): number
	return Boost.luck(state.boost, workspace:GetServerTimeNow())
end
```

- [ ] **Step 3: Update the header comment**

Replace

```lua
-- the club's reaction on every client. At the end the stars give the hype ("Boost", "BoostEndsAt") and a tip.
```

with

```lua
-- the club's reaction on every client. At the end the stars give the hype ("Boost", "BoostEndsAt"), the luck it
-- gives the door ("BoostLuck", only above 1) and a tip.
```

- [ ] **Step 4: Check and commit**

```bash
cd /c/Users/filip/dj-game
export PATH="$PATH:$HOME/.rokit/bin"
stylua src/server/Services/Decks.luau
bash tools/check.sh
```

Expected: `All 4 checks passed.`

```bash
git add src/server/Services/Decks.luau
git commit -m "Decks: Decks.luck(state) and the plot attribute BoostLuck" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 3: The door uses the luck

**Files:**
- Modify: `src/server/Services/Door.luau` (the one `GuestLine.tick` call, and the `Decks` require if missing)

Plan 2 rewrote this file; its local names are not known here, so find the call instead of trusting a line number.

- [ ] **Step 1: Find the call**

```bash
cd /c/Users/filip/dj-game
grep -n "GuestLine.tick\|require(script.Parent.Decks)\|Decks\." src/server/Services/Door.luau
```

Expected: one `GuestLine.tick(<line>, <now>, <capacity>, <floor>, <luck>)` call (contract: `GuestLine.tick(state, now, capacity, floor, luck)`); a `Decks` require; `Decks.inSet(player)` (the DJ-set hold). If `GuestLine.tick` shows up more than once, give every call the luck the same way; if it shows up zero times, plan 2 is not finished: stop.

- [ ] **Step 2: Pass the owner's luck**

In the call's last argument, plan 2 passes the literal `1` (contract: no stub function, no named local). Replace only that argument with `Decks.luck(state)`, where `state` is the owner's `PlayerState.State` that the tick loop already has (the loop is `for player, state in PlayerState.all() do`). Example of the shape (names in your file may differ; only the last argument changes):

```lua
-- before (plan 2)
local left, arrived = GuestLine.tick(line, now, capacity(state), floor, 1)
-- after (plan 4): the DJ set's hype makes the arrivals luckier (Services/Decks, Economy/Boost)
local left, arrived = GuestLine.tick(line, now, capacity(state), floor, Decks.luck(state))
```

Use `Edit` with the exact line from the grep output. If the `Decks` require is missing, add `local Decks = require(script.Parent.Decks)` in alphabetical order with the others. Do not touch anything else in `Door.luau` (plans 2, 3 and 5 own the rest).

- [ ] **Step 3: Verify**

```bash
cd /c/Users/filip/dj-game
export PATH="$PATH:$HOME/.rokit/bin"
grep -n "Decks.luck(state)" src/server/Services/Door.luau
stylua src/server/Services/Door.luau
bash tools/check.sh
```

Expected: one match for `Decks.luck(state)` per `GuestLine.tick` call; `All 4 checks passed.`

- [ ] **Step 4: Commit**

```bash
git add src/server/Services/Door.luau
git commit -m "Door: arrivals use the luck of the owner's DJ-set hype" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 4: The HUD shows the luck beside the hype

**Files:**
- Modify: `src/client/UI/Hud.luau` (requires near line 12; layout constants near line 34; the boost panel near line 253; the refresh near lines 276-281)

Rules from `roblox-ui`: no new panel colours (the hype panel keeps its gold outline and text), text at least 18 design px on a phone, the panel must fit on a 667x375 phone. The label is `TextScaled`, so a longer line in the same panel would shrink; the panel is widened while the luck is shown.

- [ ] **Step 1: Re-read the file; add the require and two constants**

Re-read `src/client/UI/Hud.luau` (plan 2 edited its VIP lines). After the `Booking` require add:

```lua
local BoostRules = require(ReplicatedStorage.Shared.Economy.Boost)
```

(`Booking` then `BoostRules` keeps the list in alphabetical order by module name; the local is called `BoostRules` because the panel below is already called `boost`.)

After `local TOAST_SECONDS = 3` add:

```lua
local BOOST_WIDTH = 260 -- the hype panel; wider while the luck is shown ("x3 HYPE  x2.5 LUCK  120s")
local BOOST_WIDE = 400
local BOOST_HEIGHT = 52
```

- [ ] **Step 2: Use the constants where the panel is made**

Replace

```lua
	local boost =
		Style.panel(canvas, "Boost", UDim2.fromOffset(260, 52), UDim2.new(0.5, 0, 0, 140), Vector2.new(0.5, 0))
```

with

```lua
	local boost = Style.panel(
		canvas,
		"Boost",
		UDim2.fromOffset(BOOST_WIDTH, BOOST_HEIGHT),
		UDim2.new(0.5, 0, 0, 140),
		Vector2.new(0.5, 0)
	)
```

- [ ] **Step 3: Show the luck in the refresh**

Replace

```lua
		boost.Visible = multiplier > 1 and left > 0 and not held
		if boost.Visible then
			boostText.Text = string.format("x%s HYPE  %ds", tostring(multiplier), math.ceil(left))
		end
```

with

```lua
		boost.Visible = multiplier > 1 and left > 0 and not held
		if boost.Visible then
			-- The luck the hype gives the door (plot attribute "BoostLuck", Services/Decks); 0 when there is none.
			local luck = if plot then number(plot:GetAttribute("BoostLuck")) else 0
			boostText.Text = BoostRules.hudText(multiplier, luck, math.ceil(left))
			boost.Size = UDim2.fromOffset(if luck > 1 then BOOST_WIDE else BOOST_WIDTH, BOOST_HEIGHT)
		end
```

- [ ] **Step 4: Format, check, commit**

```bash
cd /c/Users/filip/dj-game
export PATH="$PATH:$HOME/.rokit/bin"
stylua src/client/UI/Hud.luau
bash tools/check.sh
```

Expected: `All 4 checks passed.`

```bash
git add src/client/UI/Hud.luau
git commit -m "HUD: show the luck beside the hype" -m "Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Studio check, in a test copy

Memory note `studio-mcp-testing-quirks`: test in a copy, never in Filip's open window; `execute_luau` is for testing only; `open_application` starts a second empty Studio, so do not use it. Only one agent holds Play at a time. The Rojo plugin in the "grow a club" place was disconnected on 2026-11-10: a copy built from the repo does not need it, but then every code change means a rebuild.

**Files:** none changed (unless a failure leaves a rule for `docs/traps.md`, see the last step).

- [ ] **Step 1: Build and open a test copy**

PowerShell (the scratchpad path is the session's):

```powershell
$env:PATH += ";$env:USERPROFILE\.rokit\bin"
rojo build default.project.json -o "$env:TEMP\LuckTest.rbxl"
Start-Process "$env:TEMP\LuckTest.rbxl"
```

Expected: the build prints `Built project to ...`; a new Studio window opens. Then `list_roblox_studios` and pick the copy (the studio id changes on every reopen).

- [ ] **Step 2: Play and fake a 3-star hype on the HUD**

`start_stop_play` to start Play. In the **Server** datamodel, `execute_luau`:

```lua
local player = game.Players:GetPlayers()[1]
local plot = workspace.Plaza.Plots["Plot" .. tostring(player:GetAttribute("PlotIndex"))]
plot:SetAttribute("Boost", 3)
plot:SetAttribute("BoostLuck", 2.5)
plot:SetAttribute("BoostEndsAt", workspace:GetServerTimeNow() + 120)
```

`screen_capture`. Expected: the gold panel under the money reads `x3 HYPE  x2.5 LUCK  1NNs` (a countdown from about 120), the whole text inside the panel, nothing cut off. Then clear `BoostLuck` only (`plot:SetAttribute("BoostLuck", nil)`): the line becomes `x3 HYPE  NNs` and the panel is the narrow one again.

- [ ] **Step 3: Phone-size and the UI checker**

In the **Client** datamodel: `game.Players.LocalPlayer:SetAttribute("UiCheck", os.clock())`, wait 5 s, `get_console_output`. Expected: `[UiCheck]` lines for 667x375, 1024x768, 1366x768 and 1920x1080 with no entry that names the Hud's `Boost` panel. For a look at a phone: stop Play, in Edit `workspace:SetAttribute("UiTestScreen", Vector2.new(667, 375))`, Play, repeat Step 2, `screen_capture`: the wide panel must not touch the money counter or the settings gear. Afterwards `workspace:SetAttribute("UiTestScreen", nil)`.

- [ ] **Step 4: Check the real chain (set, then luck)**

The luck that the HUD shows is the one `Decks.luck` gives the door (same function). Check it from a real set: finish the floor's items with the debug overlay's shortcuts (`DevTools`), stand at the decks, press E then Space, play the set with `user_keyboard_input` (pads D F J K) until it ends. Then in the **Server** datamodel print `plot:GetAttribute("Boost")` and `plot:GetAttribute("BoostLuck")`. Expected: 1 star gives `1.5` / `1.25`, 2 stars `2` / `1.5`, 3 stars `3` / `2.5`; after the hype's seconds are over `BoostLuck` is `nil` and the panel is gone. Getting 3 stars by keyboard is hard; if only 1 or 2 stars come out, write that in "NOT verified" rather than claiming 3.

- [ ] **Step 5: Close the copy and write the report**

Stop Play. Close the copy with "Don't Save" (memory note: `CloseMainWindow()`, check the dialog names the copy before clicking). If anything failed, add its rule and reason to `docs/traps.md` in the same commit as the fix.

Final report, as a checklist (contract rule 7), not a story:

```
Plan 4 (luck from DJ sets)
Changed:   Boost.luau (stars, luck, hudText), Boost.spec.luau (10 specs), Decks.luau (Decks.luck, BoostLuck),
           Door.luau (luck argument only), Hud.luau (luck beside the hype)
Verified:  specs 10/10 (Lune), tools/check.sh passes, <Studio results of steps 2-4, or "not run">
NOT verified (needs Play or Filip): that luck changes who arrives (a statistical effect over many arrivals; the
           odds are covered by the spec through GuestRoll.odds), 3 stars by keyboard, a phone's real screen,
           luck by ear/feel ("does a good set feel like a hunt?")
Risks:     Door's call site was edited from a grep, not from plan 2's code: re-read it if plan 2 changed later;
           a boost loaded from anywhere other than a set has no stars and gives no luck (intended)
Check in Play: play a set to 2+ stars, watch "LUCK" beside the hype, then watch rare guests at the door in the
           following 2.5 minutes
```

---

## Self-review (done when writing this plan)

- **Spec coverage:** "while a set's hype lasts the chance of every rarity above common is multiplied, taken from common: 1 star x1.25, 2 stars x1.5, 3 stars x2.5" is `Balance.Guests.luckByStars` (plan 1) plus `Boost.luck` and the `GuestRoll.odds` spec (Task 1); "The HUD shows the luck beside the hype" is Task 4; the door using it is Task 3. Luck lasts exactly as long as the hype (`Boost.luck` checks `endsAt`; `publishBoost` clears the attribute on expiry).
- **Contract:** names used are `Balance.Guests.luckByStars`, `GuestRoll.odds(floor, luck)`, `GuestLine.tick(state, now, capacity, floor, luck)`; nothing renamed. Files written are the five the contract gives plan 4.
- **Not covered by plan 4 (by design):** a star DJ's guest set gives no luck (spec: DJ sets only); luck is not saved (hype is not saved either).
