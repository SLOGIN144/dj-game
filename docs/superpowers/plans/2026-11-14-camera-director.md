# Camera Director Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** While the owner plays a DJ set at the decks, the camera cuts round the club on the music like a concert
film (part A of `docs/superpowers/specs/2026-11-14-dj-set-immersion-design.md`), with depth of field, a wall check
and a "cinematic camera" switch in the settings.

**Architecture:** Shots are data (`Config/Shots.luau`): camera and look points as offsets from anchors every floor
already has (the DJ's stand, the decks, the dance floor's centre, the room's front corners). A pure module
(`Shared/Camera/ShotSpace.luau`) turns them into room-space positions per floor and poses them along a shot; a
second pure module (`Shared/Camera/ShotPlan.luau`) turns a set's bar grid into a seeded list of cuts. The client
controller (`Controllers/CameraDirector.luau`) builds the plan when the plot's "Set" attribute changes, drops shots
that look through a wall, and gives `Controllers/Camera.luau` a pose per frame; Camera keeps today's fixed shot when
there is no directed pose or the switch is off.

**Tech Stack:** Luau `--!strict`, Rojo, Lune specs (`tools/check.sh`), Roblox Camera, DepthOfFieldEffect,
WorldRoot:Raycast with RaycastParams.

Roblox API checked on create.roblox.com (2026-11-14): `DepthOfFieldEffect` (FarIntensity, FocusDistance,
InFocusRadius, NearIntensity; Enabled from PostEffect), `RaycastParams` (FilterType, FilterDescendantsInstances,
RespectCanCollide, IgnoreWater), `Enum.RaycastFilterType.Exclude`, `WorldRoot:Raycast(origin, direction, params)`
returning `RaycastResult?` (Instance, Position, Distance), `Camera.FieldOfView`, `Camera.CameraType` Scriptable.
That an effect under the Camera draws only for its player comes from the spec's own check of the same date.

---

## File structure

| File | Does |
| --- | --- |
| Create `src/shared/Config/Shots.luau` | The shot lists (Frat Club's own, and the fallback every other floor uses), the cut rules' numbers, the drop kick and depth of field tuning |
| Create `src/shared/Camera/ShotSpace.luau` | Pure: a floor's anchors and its shots in room space, and a shot's camera and look point at a moment |
| Create `src/shared/Camera/ShotPlan.luau` | Pure: a set's bar grid from its two mix segments (`timeline`), and the seeded cut list (`plan`) |
| Create `tests/ShotPlan.spec.luau` | The cut rules, the bar grid on a real mix, and every floor's shots staying inside its room |
| Create `src/client/Controllers/CameraDirector.luau` | Builds and plays the plan, the wall check, the depth of field under the Camera |
| Modify `src/client/Controllers/Camera.luau` | Asks the director for a pose while at the decks; the FOV kick; gives the FOV back on release |
| Modify `src/client/Controllers/Preferences.luau` | `cinematic` in the levels, `Preferences.cinematic()`, sent and read |
| Modify `src/client/UI/SettingsPanel.luau` | A "Camera: Cinematic / Fixed" switch under Graphics |
| Modify `src/server/Services/Settings.luau` | The fifth argument of `SetSettings` |
| Modify `src/server/Services/PlayerState.luau` | `cinematic=1/0` in the mirrored "Settings" attribute |
| Modify `src/shared/Data/SaveSchema.luau` | `settings.cinematic`, optional, on when missing (no version bump: `cleanSettings` already fills every missing setting) |
| Modify `src/shared/Remotes.luau` | The comment on `SetSettings` |
| Modify `tests/SaveData.spec.luau` | Old settings load with the cinematic camera on; off stays off |

Not touched: `LightShow.luau`, `Effects.luau`, `NightLook.luau` (sessions B and C), `Decks.luau`, `SetPlay.luau`.

## Shapes

```lua
-- Config/Shots
export type Kind = "shoulder" | "front" | "wide" | "hands" | "crowd" | "orbit" | "push"
export type Anchor = "dj" | "hands" | "floor" | "frontLeft" | "frontRight"
export type Point = { at: Anchor, offset: Vector3 }
export type Shot = {
	id: string,
	kind: Kind,
	from: Point, -- the camera at the shot's start
	to: Point?, -- the camera at its end (a slow move); stays at `from` when nil
	look: Point, -- what it looks at, in focus
	fov: number,
	orbit: number?, -- degrees the camera circles `look` over the shot (instead of from -> to)
}

-- Shared/Camera/ShotPlan
export type Timeline = { bars: { number }, buildBar: number, dropBar: number } -- bar-line times, indices
export type Moment = "cut" | "push" | "drop"
export type Cut = { time: number, bar: number, shot: string, moment: Moment }
export type Pick = { id: string, kind: string }
ShotPlan.timeline(a, aTrack, b, bTrack, startTime, endTime): Timeline?
ShotPlan.plan(timeline: Timeline, shots: { Pick }, seed: number): { Cut }

-- Shared/Camera/ShotSpace
export type Placed = { shot: Shots.Shot, from: Vector3, to: Vector3, look: Vector3 } -- room space
ShotSpace.anchors(locationId): { [Shots.Anchor]: Vector3 }?
ShotSpace.room(locationId): Vector3? -- half width, ceiling height, half depth
ShotSpace.placed(locationId): { Placed }
ShotSpace.pose(placed: Placed, alpha: number): (Vector3, Vector3) -- camera, look; alpha 0..1, eased here
```

## The cut rules (ShotPlan.plan)

All cuts fall on bar lines (`timeline.bars`). Tuning in `Shots.Cuts`: `normalBars = 8`, `buildBars = {1, 1, 2, 2, 4, 4}`
(shot lengths counted back from the push, then `normalBars`), `pushBars = 1`, `minBars = 2`,
`dropKinds = {"wide", "front"}`.

1. Before the build-up: a cut on the first bar, then every `normalBars`, while before `buildBar`.
2. The build-up: counted back from the drop: the push at `dropBar - 1`, then cuts at offsets
   `1 + 1, + 1, + 2, + 2, + 4, + 4, + 8...` from the drop while strictly after `buildBar`; `buildBar` itself is a
   cut unless the last cut before it is less than `minBars` back. Then, while a build-up shot is shorter than the
   one after it, the cut between them goes (shots only get shorter towards the drop).
3. The last bar before the drop: the push shot (kind "push"), no cut in it. Without a push shot, nothing cuts there.
4. The drop's bar: a hard cut to a shot of a `dropKinds` kind (any non-push one when none is left).
5. After the drop: every `normalBars`, while at least `minBars` remain before the last bar.
6. Shots are picked with `Rng.new(seed)`, never the same as the previous cut's; a cut with no other shot left
   is skipped (the shot runs on).

```lua
function ShotPlan.plan(timeline: Timeline, shots: { Pick }, seed: number): { Cut }
	local C = Shots.Cuts
	local bars, dropBar = timeline.bars, timeline.dropBar
	local buildBar = math.min(timeline.buildBar, dropBar)
	local pushBar = dropBar - C.pushBars
	local marks: { number } = {}
	local last: number? = nil
	for bar = 1, buildBar - 1, C.normalBars do
		table.insert(marks, bar)
		last = bar
	end
	local build: { number } = {}
	local offset, tier = C.pushBars, 1
	while true do
		offset += C.buildBars[tier] or C.normalBars
		tier += 1
		local bar = dropBar - offset
		if bar <= buildBar then
			break
		end
		table.insert(build, 1, bar)
	end
	if buildBar < pushBar and (last == nil or buildBar - last >= C.minBars) then
		table.insert(build, 1, buildBar)
	end
	-- Shots only get shorter towards the drop: merge a build-up shot into the one before when it is shorter than the
	-- next. `edge` is where the shot running into the build-up started.
	local edge = if #build > 0 and build[1] == buildBar then nil else last
	local function list(): { number }
		local all = {}
		if edge then
			table.insert(all, edge)
		end
		table.move(build, 1, #build, #all + 1, all)
		table.insert(all, pushBar)
		return all
	end
	local merged = true
	while merged do
		merged = false
		local all = list()
		for k = 1, #all - 2 do
			if all[k + 1] - all[k] < all[k + 2] - all[k + 1] and table.find(build, all[k + 1]) then
				table.remove(build, table.find(build, all[k + 1]))
				merged = true
				break
			end
		end
	end
	...
end
```

## Tasks

### Task 1: Config/Shots and ShotSpace, with the "inside the room" spec

- [ ] Write `tests/ShotPlan.spec.luau` with the test "every floor's shots stay inside its room": for each
  `Locations` entry, `ShotSpace.placed(id)` is not empty, has a push shot and a `dropKinds` shot, and for alpha in
  0, 0.25, 0.5, 0.75, 1 the camera and look point lie inside `ShotSpace.room(id)` with a 0.5 stud margin.
- [ ] Run `bash tools/check.sh`: fails (modules missing).
- [ ] Write `Config/Shots.luau` (Frat Club list tuned against `tools/models/frat.py`: fireplace on the left wall
  at z 17, pool table at (21, 16.6), arcade at (27.6, 21.6), truss at y 16.9; fallback list for the rest) and
  `ShotSpace.luau`.
- [ ] Run `bash tools/check.sh`: passes. Commit.

### Task 2: ShotPlan with its spec

- [ ] Add tests on a synthetic timeline (40 bars of 2 s, build-up from bar 11, drop on bar 19), with a shot list
  of every kind:
  - the same seed gives the same plan; another seed another one;
  - every cut is on a bar line, and before the build-up they are 8 bars apart from the first bar;
  - in the build-up the shots never get longer towards the drop, and include a 1-bar shot;
  - a 16-bar build-up starts with a long shot and still ends in 1-bar shots;
  - the bar before the drop is the push, with no cut inside it; without a push shot nothing cuts there;
  - the drop's cut is on the drop's bar, of kind wide or front;
  - after the drop, cuts every 8 bars;
  - never the same shot twice in a row, also with only two shots;
  - `ShotPlan.timeline` on a real mix (`MixPlanner.start`, `mixNow`, `SetChart.build` as in `SetChart.spec`):
    bars ascending, at least a beat apart, the drop's time is a bar, `buildBar` is the first bar at or after the
    incoming track's start.
- [ ] Run: fails. Write `ShotPlan.luau`. Run: passes. Commit.

### Task 3: CameraDirector, DOF, wall check, and Camera using it

- [ ] `CameraDirector.view(plot, now): View?` (`{ cframe, fov, focus }`): rebuilds when the plot's "Set" changes
  (decode, find segments a and b in `PlotMixes.get(plot).plan`, `SetChart.build` for start and end,
  `ShotPlan.timeline`, the wall check, `ShotPlan.plan`); nil before the first cut and after the set's end.
- [ ] The wall check: for each placed shot, at alpha 0, 0.5, 1, a ray from the look point to the camera with
  `RespectCanCollide = true`, excluding every player's character; a hit closer than the camera less
  `Shots.Tuning.wallMargin` drops the shot for this room. Cached per room origin and location.
- [ ] Depth of field: one `DepthOfFieldEffect` named `DirectorFocus` under `workspace.CurrentCamera`, enabled only
  while a pose is given and not `Preferences.lowGraphics()`; `FocusDistance` = camera to look point.
- [ ] `Camera.luau`: in `render`, when `Preferences.cinematic()` and the director gives a view, use it (drift and
  shake still on top) and set the FOV with the drop's kick; else today's shot at the saved FOV. `release` turns the
  director's focus off and restores the FOV.
- [ ] `bash tools/check.sh`. Commit.

### Task 4: The cinematic switch

- [ ] `SaveSchema`: `Settings.cinematic: boolean`, default true, `cleanSettings`: `settings.cinematic ~= false`;
  header note. `SaveData.spec`: a save with settings but no `cinematic` loads with it on; `false` stays off.
- [ ] `Settings.luau`: a fifth `Validate.boolean()`; `PlayerState.mirror`: `cinematic = 1/0`.
- [ ] `Preferences`: `cinematic` field, `Preferences.cinematic()`, fired as the fifth argument, read from the
  attribute. `Remotes` comment.
- [ ] `SettingsPanel`: a "Camera" row with a `Style.button` toggling "Cinematic" / "Fixed", panel 52 px taller.
- [ ] `bash tools/check.sh`. Commit.

### Task 5: Hand-over

- [ ] Final `bash tools/check.sh` (say if the specs did not run). Notes in the shared notes folder, and the report
  for Filip in Slovenian, with what still needs Studio:
  - play a set in the Frat Club with the switch on: screenshot each shot kind and the drop cut;
  - check no shot looks through a wall (and which shots the wall check dropped: `[CameraDirector]` line);
  - the switch off gives today's fixed shot; low graphics turns depth of field off;
  - the settings panel on a small phone (`UiCheck`);
  - whether the cuts disturb playing on the beat (Filip plays with the switch on and off).
