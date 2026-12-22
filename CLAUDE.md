# DJ Club Tycoon

Roblox DJ club tycoon: build your club button by button, from a dorm room to an Ibiza beach club, with real music mixed on the beat.
**The full design and build spec is [docs/GDD.md](docs/GDD.md). Read it at the start of every session.**

## Current focus

**Grow a Club (2026-11-07, branch `grow-a-club`):** Filip redesigned the game: each player grows one tower on a round plaza, every finished floor builds a new one on top. From outside every floor is a closed facade; the rooms are interiors of their own, bigger than the tower, reached by the elevator. Guests at the door and staff (`docs/superpowers/specs/2026-11-07-guests-and-staff-design.md`) are built; since 2026-11-08 guests are 20 real R15 looks that walk in, queue, dance, sit, wish for soda and leave angry if kept waiting (`docs/superpowers/specs/2026-11-08-living-guests-design.md`; not yet checked: 40 guests on a phone, dances on the beat). Since 2026-11-10 the DJ set is built (`docs/superpowers/specs/2026-11-10-dj-set-design.md`, plan `docs/superpowers/plans/2026-11-10-dj-set.md`): at the decks press E, then Space; pads D F J K. Since 2026-11-14 the build-up is hold and release (`docs/superpowers/specs/2026-11-13-build-up-hold-design.md`): one pad, random per set among D F J K, is held to the drop and let go on it, while a roll on the other hand's two lanes gets denser; the slider and crossfader are gone. The owner hears a riser and an impact; the room dims and guests dance faster towards the drop. Playtested through the Studio MCP in a test copy with the keyboard only. Not checked: fun and on the beat by ear, the riser, impact and high-pass by ear (ids in `Config/Sounds` wait for Filip's approval), touch and gamepad (L1 holds), a visitor's view, a phone's frame time, and whether floor 1 still takes about 5 minutes. A draft to make the set less of a chore (longer hype, golden notes, a resident DJ) waits for Filip's OK: `docs/superpowers/specs/2026-11-13-dj-set-pacing-design.md` (nothing built). Star DJs and crates are still in; mixing decks from crates are the next plan (order of work 6 in the spec). On 2026-11-17 an agent debate found that more floors and models alone won't hold players (2-4/10). The grind hook is now `docs/superpowers/specs/2026-11-17-guests-who-stay-design.md` (design approved by Filip on 2026-11-17, nothing built). Guests stay and earn. Every guest lines up, and when the club is full the owner chooses who goes home. Every floor brings better guests, who ride up on Move On. Rare and better guests get crazy Blender looks with things spinning around them. The spec also covers income while away with a VIP line, removing the VIP event, save v5, and a stranger playtest before more art. It replaces the rare-guest draft of 2026-11-13. Its 7 implementation plans are written and reviewed: read `docs/superpowers/plans/2026-11-17-guests-who-stay-00-contract.md` first, then plans 1-7 in order. Plans 1-5 are built (rules and pacing, server and save v5, client looks and the make-room panel, luck, time away with the VIP line and the welcome-back card). Filip playtested them on 2026-12-09 and said it is good; he likes the hover tag on dancing guests. The other 12 guest models and the open fixes (big guests clipping walls, the make-room panel on a phone, the send-home tone) come later, on his call. Plan 6 (stranger test) and plan 7 (the 12 models) are left; Filip plays the build himself first (2026-12-22). Not checked yet: saving and rejoining on real DataStores, and a real DJ set that earns stars and luck. The "grow a club" place was synced again through the Rojo plugin on 2026-12-22. The plan is `docs/superpowers/specs/2026-11-07-grow-a-club-design.md` and it overrides the GDD where they differ (the GDD isn't rewritten yet). Done: the plaza, 10 floors as room-kit blockouts, sealed shells, the elevator, Move On stacking, the B shop buying at once. The old street, dorm, rooms, jet and truck are gone (still on `prototype`). Next: the playtest with Filip, then real shell models in Blender. `tools/cloud/simulate.luau` still expects the old street and is broken.

Before Grow a Club, Milestone 1 (tycoon prototype): the dorm. Step 1 (tooling, track data, Track Tagger) is done and the 7 tracks are tagged. Steps 2–6 are written, but steps 3–6 haven't run in Roblox yet.
On 2026-11-04 Filip asked for the whole game to be finished while he slept. That autonomous run went on to Milestone 2's content as a prototype: Move on, the house party, the club, Ibiza and the jet, star DJs, the VIP and photographer events, the leaderboard and settings. That whole version is on the branch `prototype`; the dorm-only version is on `prototype-m1`. Every decision Filip still has to OK, including save schema v2, is in `docs/decisions.md`.
Next: run `docs/studio-checklist.md` in Studio and fix what breaks, then Filip reviews `docs/decisions.md` and playtests. The old timing-set prototype is under the git tag `set-prototype`.
Art references live in `docs/concept/`. The model sheets for every model are on the Claude Design canvas, and `docs/art-pipeline.md` explains how imported models replace the blockouts.

## Stack

- Roblox Studio on Windows, with its built-in MCP server (Claude reads and playtests the place through it)
- Luau, `--!strict` at the top of every module
- Rojo syncs code from `src/` into Studio; the world (parts, lighting) lives in the place file
- Rokit pins the tools in `rokit.toml`: Rojo, Selene (linter), StyLua (formatter)
- New Audio API (`AudioPlayer`, `Wire`, `AudioDeviceOutput`, ...), not legacy `Sound`

## Layout and commands

| What | Where |
| --- | --- |
| Shared code and config | `src/shared` -> ReplicatedStorage.Shared |
| Server | `src/server` -> ServerScriptService.Server |
| Client | `src/client` -> StarterPlayerScripts.Client |
| Track Tagger (dev only) | `tools/TrackTagger`, in its own place via `tagger.project.json`. Analyses audio by itself (beat grid, sections, cue, energy); keys only fix results. New tracks go in `Picks.luau`, then "Auto-tag picks". |
| Tests | `tests/*.spec.luau`, run on Play in the tagger place |
| Checks without Studio | `tools/cloud/`: `setup.sh` fetches the tools, `check.sh` runs format, lint, types, specs, the world build and a server-and-client simulation in Lune (see its README) |

- Game: `rojo serve` (port 34872), connect from the Rojo plugin in the game place.
- Tagger: `rojo build tagger.project.json -o TrackTagger.rbxl` once, open it, then `rojo serve tagger.project.json` (port 34873).
- Check before opening Studio or committing: `bash tools/check.sh` (Rojo build, specs, Selene, StyLua). It says so when the specs did not run.
- Rokit tools live in `%USERPROFILE%\.rokit\bin`.

## Working rules for Claude Code

1. Read this file and `docs/GDD.md` at the start of every session. Work on the current milestone only.
2. Before each feature, write a short plan (files, APIs, how you'll test it). Wait for Filip's OK on anything big.
3. Check every Roblox class, property and event name against the official docs before using it. The Audio API is newer and changes; prefer it over legacy `Sound` objects.
4. Keep logic data-driven: tuning numbers in `Balance.luau`, content in the `Config` files.
5. Write small, typed, single-purpose modules with English comments. No giant scripts.
6. After every change, playtest through the Studio MCP, read the console output, and fix errors and warnings.
7. Commit to git after every working step with a clear message.
8. Build blockouts and lighting with code and the MCP. Don't attempt detailed art out of parts; mark where imported assets go.
9. Ask Filip before adding packages, changing the data schema, touching monetization or the content rules, or deleting work.
10. Explain Studio steps to Filip in plain words; he's new to Roblox.
11. If stuck after two attempts, stop and explain the problem and the options.
12. Never invent track asset IDs.

Content and platform rules (GDD section of that name) override everything: no alcohol, no real brands or DJs, licensed music only.

## Quality workflow (Filip, 2026-11-05)

Filip's full rule set is [docs/roblox-ai-workflow.md](docs/roblox-ai-workflow.md). Each discipline (code, UI, map, VFX, sound, animation, 3D models) gets its own workflow, tools and way of checking; not everything is generated as parts and scripts.

- **Code only in files,** synced with Rojo; never typed into Studio. `execute_luau` is for testing, not for game code.
- **All tunable numbers in `Config`,** all remote names in `Remotes.luau`.
- **As much as possible checkable without Studio:** game rules stay pure modules with specs, and `tools/check.sh` passes before Studio opens.
- **Every failure leaves a written rule and its reason** in `docs/traps.md`, or in the discipline's skill once it has one, in the same commit as the fix.
- **UI:** use the `roblox-ui` skill. Every panel and button has the depth stack through `Style.luau`, and the checker covers 4 screen sizes, from a small phone to full HD. Icons are generated, not emoji.
- **Map:** use the `roblox-map` skill; `workspace:SetAttribute("MapCheck", os.clock())` on the Server in Play runs the checker. A space to move through, checked with raycasts against the real movement numbers: can you get there, can you get back, what can you see. Every number names its source; guesses are listed in the report.
- **Models:** check the triangle count before import (Roblox limit 20k per mesh, aim for 6–10k). Check licences: Hunyuan3D's excludes the EU, so it is out.
- **API keys** only as environment variables, never in chat or in git.

Where this meets the GDD, the GDD's content rules win: free VFX packs and models still need Filip's approval and a check for scripts before use, and all music stays licensed.
