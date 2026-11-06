---
name: roblox-map
description: Use first for any map, room, street or location work in this Roblox game (DJ Club Tycoon): laying out or changing a location, a room that feels empty or cramped, a place players get stuck, lighting a location, checking that a map works. Decides which other map skill applies.
---

# Maps in DJ Club Tycoon

A map is a space a player moves through, not a pile of parts. Every claim gets checked against the real movement numbers.

The world here is **built from code at server start**: `src/shared/Config/Blockouts/` (rooms), `src/server/World/` (street, plots), `Config/PlotLayout`, `Config/Buildings`, `Config/Skies`. Real art replaces blockouts through `docs/art-pipeline.md`. So a map change is a code change in those files, never parts placed in Studio.

## Which skill

| Job | Use |
| --- | --- |
| Change anything in the game's world | This skill |
| Plan or critique a layout, composition, palette | `fwjelaa-worldbuilding`, then bring the result back here as Config |
| A throwaway map in a **separate empty place**, to try an idea or borrow its methods | `make-map` (local only, not in git) |

**`make-map` is blocked right now through the MCP:** on Studio 0.746 (2026-11-06) `execute_luau` refuses its `127.0.0.1:8777` requests ("not in the Assistant HTTP allowlist"), and the kit loads its modules and maps that way. Its setup check passes, but no map has been built with it here. Do not work around the allowlist; tell Filip. By hand in the Command Bar is untested.

**Never run `make-map` in the game place.** It writes into `Workspace.Map_<id>`, moves the template parts and changes global lighting; the game's server builds its own world and would overlap or overwrite it. Its `run.py` commands use `python`; on this machine that is `py`.

## Rules for this game

1. **Numbers go in Config** (`Balance`, `PlotLayout`, `Blockouts`, `MapCheck`), and each names its source. Guesses are listed in the report.
2. **New location:** one entry in `Locations.luau`, its items, pacing, room in `Blockouts/`, host in `Goals.luau`, building stage in `Buildings.luau`, look in `Skies.luau`.
3. **One dominant colour per location**, plus white beams. A dark room is tinted, never black. See `references/game-numbers.md`.
4. **Lighting has one owner:** `Controllers/Ambience` blends the look on the client, `World/NightLook` sets the street's. Game scripts can't write `LightingStyle`; it lives in `default.project.json`.
5. **Buttons:** next one always in view, one to three available, near the last build.
6. **Prompts:** on the object at chest height. Keep them about 20 studs apart at the default range, and check nothing decorative blocks them. A prompt only shows when its part is on screen.
7. **Decor doesn't collide.** Solid only what a player should bump into. Big free-standing furniture in the middle of a room can break routes; put it against walls.
8. **Moving a player between spaces** streams the destination first, once streaming is on.
9. **Content rules win:** no alcohol, no real brands or DJs. Free packs and models need Filip's approval and a script check. Vault advice never overrides the GDD.

## Build order

Layout first: floor, walls, route, spawn, hero. Then primary forms, a composition pass from the player's camera (close, mid, far, phone), medium props in story groups, small detail last. Judge each pass before the next. Layout decides most of the result; props only finish it.

## Check a map (all four)

1. `bash tools/check.sh` passes.
2. **MapCheck in Play.** Build a test copy (`rojo build default.project.json -o <scratchpad>\DjMapTest.rbxl`), open it, start Play, then on the Server: `workspace:SetAttribute("MapCheck", os.clock())`. Read the `[MapCheck]` lines in the console, up to `done`.
3. **Look:** screenshots from the start, each zone's entrance and overview. To get lit rooms right, park the real camera and capture with no camera arguments. Judge against `fwjelaa-worldbuilding/references/world-rubric.md`.
4. **Walk:** go to each button, prompt and door in Play, and try to leave past every edge.

Never test in Filip's own window. Read `docs/traps.md` first.

### What MapCheck covers (Filip's nine)

| # | Check | How |
| --- | --- | --- |
| 1 | Floating platforms | Counted |
| 2 | Tops you can't stand on | Counted |
| 3 | High ground out of reach | Listed for a person: roofs are meant to be |
| 4 | Reachable spots that shouldn't be | Listed for a person |
| 5 | Pits you can't get out of | Counted |
| 6 | Sight lines too open or closed, landmarks | Counted |
| 7 | Parts stuck in each other | Counted |
| 8 | Uneven rings of platforms | Not checked: this game has none |
| 9 | Falls shorter than ragdoll recovery | Reports the highest drop and fall time only: the game has no fall ragdoll |

It uses a grid (2 studs in rooms, 4 on the street), so it can miss gaps narrower than the grid. On the street it only covers the `Ground` part's area, not the airstrip past the gate. It only sees rooms that are built, so with a fresh save that is the dorm; move the plot on to check the others. It doesn't replace walking the map.

A control test on 2026-11-06 found a pit, a floating part and stuck parts placed on purpose; a second one found a floating part, a narrow top and stuck parts after the fixes.

It builds the shell only, so bought items are not checked, and it does not notice that a player can walk around the airstrip gate: `Ground` ends where the gate stands.

## Reference

- `references/game-numbers.md`: this game's real sizes, and the numbers that conflict with the vault's.
- `references/vault-notes/README.md`: which vault note to read for which job.
- `CREDITS.md`: where the copied material comes from and its licence.

When something breaks, write the rule and its reason here or in `docs/traps.md`, in the same commit as the fix.
