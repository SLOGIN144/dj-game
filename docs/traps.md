# Known traps

Things that cost real time on this project. Read this before Studio work. When something new
breaks, add the rule and the reason here in the same commit as the fix, so no session hits it twice.

## Game code

- **A part welded to a character falls out of the world when the character ragdolls.** It is unanchored and non-colliding, so it drops with the ragdoll. Drop such things on `Humanoid.Died`.
- **Weak-keyed tables holding Instances lose entries on the client.** Use a plain table and clean up on `Destroying`.
- **UI traps are in the `roblox-ui` skill** (`.claude/skills/roblox-ui/SKILL.md`).
- **A model with a `PrimaryPart` pivots on that part and ignores `WorldPivot`** (measured in Play, 2026-11-06). Set `PrimaryPart.PivotOffset` instead. Setting only `WorldPivot` sank the delivery truck into the road and put the plot walkway and spawn pad inside the plot base, and the Lune simulators hid it by returning `WorldPivot`.
- **A GLB uploaded through Open Cloud arrives grey,** with no colours or materials (measured 2026-11-06). `art/install.luau` sets them again from `art/models/looks.json`.
- **MCP Permissions only work in a published game,** and their buttons just look dead in an unpublished one. Check `game.PlaceId` first.
- **Map traps are in the `roblox-map` skill** (`.claude/skills/roblox-map/SKILL.md`).
- **Game scripts can't write `Lighting.LightingStyle`** (PluginOrOpenCloud capability). Rojo's `$properties` can, and so can `execute_luau` in Edit.
- **`AudioPlayer.TimePosition` moves in ~16 ms steps and sometimes stalls for a few frames.** Smooth it with a local clock (`BeatClock`); never trust a raw read for timing.
- **`AudioPlayer:GetWaveformAsync(range, n)` caps at 8192 samples per call.** Fetch 1 s chunks for real sample rates.
- **Two prompts on the same key closer than their ranges added up show only one** (measured 2026-11-07): Roblox shows one prompt per key (`OnePerButton`), so the door stand's "Let in" right next to the elevator's "Ride down" made E let guests in instead of riding down. Keep prompts on one key more than their two ranges apart; `tests/Config.spec.luau` checks the door stand against the elevator.
- **Rojo-built test copies have streaming off** (Workspace defaults), while a place made from Roblox's template has it on. `default.project.json` now sets the streaming properties and `SignalBehavior`, so test copies and the real place behave the same.
- **With streaming on, the plots reach the client after its scripts start** (measured 2026-11-08). `Guests` and `LightShow` read `PlotMixes.plots()` once in `start()`, got an empty list and never drew a guest or drove a light: money came in at the door but the dance floor stayed empty. A controller that keeps per-plot state registers with `PlotMixes.onPlot(callback)`, which also runs for plots that arrive later; reading `plots()` every frame is fine too.
- **Seated guests clipped into each other** (seen 2026-11-08): the seats were 2.6 studs apart along the blockout couch, but a guest with its arms out is 4 wide, and the imported lounges differ from the blockout (the garage has six tyres round a table). Seats now come from the model that's really built: parts named `Seat<key>` with their `Back<key>` (Util/Seats), cushions in one row joined into a bench, `Balance.Guests.seatWidth` apart. An imported lounge must keep those names.
- **ProximityPrompts only show when their part is on screen,** and E only works once the prompt's UI has shown (about 2 s after arriving). A stuck camera looks like a broken prompt.

- **`tools/cloud/simulate.luau` still fires `DropPress`,** which the DJ set removed (2026-11-10); rewrite it with the rest of the simulation (it is already broken since the old street went).

- **`UserInputService:GetStringForKeyCode(Enum.KeyCode.Space)` returns `" "`** (measured 2026-11-10), so the crossfader's key label came out blank. Labels come from `GetStringForKeyCode` for the layout's letters, and fall back to `KeyCode.Name` only when the string has no visible character (`Controllers/SetPlay`'s `keyLabel`).

## Testing through the Studio MCP

- **`execute_luau` can't fire remotes or require game modules** (Network capability). Drive the game with `user_keyboard_input` and `user_mouse_input`.
- **`execute_luau` saves `CameraType` when it starts and restores it when it ends,** so a camera set from it is lost or stuck. Use `task.delay` to change it after the script returns, or `RunService:BindToRenderStep` above Camera priority to hold a test view.
- **`user_keyboard_input` text does not land in Roblox TextBoxes, and `user_mouse_input` x/y don't match `screen_capture` pixels.** Set `TextBox.Text` with `execute_luau` in the Client datamodel, and click buttons by `instance_path`. Name UI instances so the paths are stable.
- **Pressing on an exact moment:** in one message, send a Client `execute_luau` that waits until T-5 s, then `user_keyboard_input` with a 4900 ms wait and the key.
- **Playing a DJ set through the MCP** (measured 2026-11-10): each `keyPress` costs about 110 ms on top of its `wait` (390 ms waits gave presses 500 ms apart), the keyboard call starts about 30 ms after the Client `execute_luau` before it returns, and a new tool call starts 10-20 s after the last result was read. Two sets missed every note because the "wait until T" was already past when it ran. Build the set's notes in Lune from the plot's `Set` and `MixPlan` attributes (a throwaway spec that calls `SetChart.build`), aim T at least 30 s ahead, and subtract 110 ms from each wait. Log grades with a `GetPropertyChangedSignal("Text")` on the set screen's labels. For the build-up, which starts only 16-20 s after the press, send the press and the timed calls in one message and let the first Client `execute_luau` read the build-up's start from the `Set` attribute (its 6th field) and wait for it: a first try that waited for a time worked out between messages arrived after the build-up was over.
- **`user_mouse_input` x/y match the game view's `AbsolutePosition` pixels** (measured 2026-11-10: a press at the filter slider's computed centre set it to 0.500), so a drag can follow a computed path; `moveTo` an `instance_path` goes to the centre.
- **Frame time from `RenderStepped`'s `dt` says nothing in Studio** (measured 2026-11-10): it is held at 16.67 ms by vsync in every phase, so a light burst with 7 guests looked free whatever it cost. Sample `Stats.RenderCPUFrameTime` per frame instead (about 3.6 ms on Filip's PC). `_G` survives between `execute_luau` calls in the same datamodel, so a probe installed in one call can be read out in a later one.
- **Every reopen gives Studio a new `studio_id`.** Call `list_roblox_studios` again.
- **While Studio isn't the front window, the game view stops:** the viewport reads 1×1, `screen_capture` and `user_mouse_input` time out, and keys never reach the game. Scripts, `execute_luau` and the Output still work. Ask Filip to bring it forward before testing input or taking captures.
- **`require` of game modules fails in `execute_luau` in Edit too** (Network capability), so a UI can't be previewed in Edit with the real `Style`.
- **The console line `rbxassetid://203785492 ... Asset type does not match` is a Roblox UI sound,** not our code.

- **Studio 0.746 refuses `127.0.0.1` from `execute_luau`** ("not in the Assistant HTTP allowlist"). Tools that serve files to Studio over localhost, like the `make-map` kit, stop working through the MCP. Get code in with Rojo instead, and do not work around the allowlist.

## Studio windows

- **Never close Filip's window.** Test in a copy built to the scratchpad with `rojo build default.project.json -o <scratchpad>\DjTest.rbxl`, opened with `Start-Process`. The Rojo plugin reconnects to the running `rojo serve`, so edits sync live.
- **`open_application` on Roblox Studio starts another empty Studio.** To focus a window, use `(New-Object -ComObject WScript.Shell).AppActivate(<pid>)`.
- **Studio's login can lapse mid-session.** Never fill in the login form; Filip logs in.
- **A copy synced from two projects can end up with duplicate folders,** such as two `Tests`.

## Tools on this Windows machine

- **`rojo serve` crashes when StyLua rewrites files** (Os NotFound in `change_processor.rs`). Restart it after formatting.
- **A `rojo serve` that survived StyLua can keep running with a stale tree** (2026-11-10): the process was alive, the plugin connected and offered only a Lighting patch, and the new `SetPlay` module never reached Studio. Check that a new file exists in Studio, not just that the plugin says Connected; if not, stop and restart `rojo serve`, then Disconnect and Connect in the plugin.
- **PowerShell 5.1 mangles double quotes in native-command arguments.** Commit messages containing `"` go through `git commit -F <file>`.
- **`tools/cloud/setup.sh` downloads Linux binaries,** so `tools/cloud/check.sh` doesn't run here. Use `tools/check.sh`.
- **Rojo's plugin doesn't always reconnect to a freshly opened copy.** Check a script's `Source` before trusting a test; if it's old, rebuild the copy and reopen it.
- **Specs in Studio, if Lune isn't available:** temporarily add `"Tests": { "$path": "tests" }` under ServerScriptService in `default.project.json`, Play, and read `[Tests] N passed`. The TrackTagger specs fail to load there, which is expected. Revert the file afterwards.

## Art names: "Glow" inside a name (2026-11-07)

The installer made a part Neon only when its name started with `Glow`, so the frat facade's window panes
(`Front19GlowPane`, named after their window) came in as dull plastic and the house looked dark. Now any
name with `Glow` in it is Neon (`tools/models/install.luau`). Roles still need the `Glow_<role>` prefix.

## A solid slab on non-solid legs reads as floating (2026-11-07)

MapCheck flagged the frat pool table as a floating part: only its top was `Solid...`, its legs weren't. A
solid piece of art must stand on solid parts too (`SolidPoolLegs`).

## Dusk after sunset reads as black (2026-11-07)

With `LightingStyle` Realistic, a `ClockTime` just after sunset (18.1, sun direction y below 0) gave the
plaza no key light at all, whatever the ambient: it looked black. At 17.8 the sun sits just above the
horizon and the plaza reads. Near-black surfaces (the old 24-62 grey ground) also stay black under any
light; keep big surfaces at mid values. Inside, a warm ambient on red brick turned the frat room red; a
near-neutral ambient with warm lights reads better.

## A thin pole on a plot's axis hides the fountain (2026-11-07)

The string lights' poles first stood in front of each plot, exactly on the line from its spawn to the
fountain. MapCheck casts one ray per start, so a 0.5-stud pole there reported "Fountain NOT in sight" from
every spawn, and players walking straight to the fountain bumped it. Keep props off the line from a spawn
to the fountain (`festoon.poleShift`).

## Python on Windows writes CRLF (2026-11-07)

`open(p, 'w')` in `py` turns `\n` into `\r\n`, and StyLua then reports the whole file as changed. Pass
`newline=''` (or run `sed -i 's/\r$//'` after) when a script rewrites a source file.

## `Activated` fires on release; time-critical input listens to `InputBegan` (2026-11-10)

`GuiButton.Activated` fires on mouse-up or finger-up, so a rhythm pad was judged late by the length of the
press. Anything timing-critical (the set's pads) listens to `InputBegan` for `MouseButton1` and `Touch`
instead, on an `Active` button. Every other button still uses `Activated`.

## One control at a time, and a band drawn inside its slider (2026-11-13)

Filip's playtest: the build-up asked for the filter and the crossfader at once, which one mouse can't do, so
filter ticks were lost to every slide; and the target band, drawn centred on the target, stuck out over the
top of the slider near the drop. What shows when is now a pure function of the chart (`SetChart.phase`, with
specs), and the screen, the input and the filter's sound all read it; a hidden control lets go. Bands and
markers are cut to their track's ends. After a counted slide the knob is locked: it kept following the drag,
so pulling back slid it home again.

## Testing drags through the Studio MCP (2026-11-13)

`user_mouse_input` animates every `moveTo` (about 400 to 800 px/s) and a step starts roughly 0.35 s after the
call; time a drag from the logged crossing, not from when the call was sent. A real cursor resting over the game
view sends its own `MouseMovement` events in between, which shows up as a dragged control flickering between two
places: read the logged positions before blaming the game. Give `mouseButtonDown`/`Up` explicit x and y.

## A touch release is matched to its own InputObject (2026-11-10)

Matching an ended input to a held control by `UserInputType` made lifting any finger release both the
filter and the crossfader knob. Each control keeps the `InputObject` that grabbed it, and a `Touch` ends it
only when `input == held`; only `MouseButton1` matches by type (there is one mouse).

## A held pad is a key that is down, not a press that arrived in time (2026-11-14)

The build-up's held pad first went "down" only on a press inside the hold note's window. Pressed 0.3 s early
and kept down, it never counted: the screen kept asking to HOLD under a finger that was holding. Anything that
is held is tracked as the physical state of its key, button or finger (`SetPlay`'s `pressed`), and the game
reads that state when the hold falls due; only the note's grade depends on when the press came (early and
still down is a Good).

## Imported art drops the light roles its names don't spell (2026-11-14)

Reading the Frat Club's models for light show 2.0: the installer gives a mesh a `LightRole` only for a
`Glow_<role>` name, so the string-light bulbs (`GlowBulbs`) and the room's wall lights (`GlowSconces`) came in
without one, and the light show only looked in `Items`, never in the room's `Shell`. The build-up could not
darken them. `Controllers/LightShow` now scans `Shell` too and maps such names in `Config/LightCues.artRoles`;
new art names its glowing parts `Glow_<role>` (now including `string` and `fill`).

## The Studio MCP's keyboard calls can start seconds late (2026-11-14)

A `user_keyboard_input` call landed 0.2 s after it was sent in one session and about 6.7 s after in the next,
steadily. Don't time a key from when the call is sent: log `UserInputService.InputBegan` in a recorder, measure
the delay with a throwaway key first, and plan the real press from that.

## "Future" lighting is now two properties, and MaterialVariant textures are plugin-only (2026-11-14)

`Lighting.Technology` is deprecated and non-scriptable; its replacements are `LightingStyle` (`Realistic` is
the old Future, `Soft` the flat retro look) and `PrioritizeLightingQuality`, both already in
`default.project.json`. A place whose Rojo plugin is disconnected can keep the old values: check them first
(`docs/studio-look.md`). A `MaterialVariant`'s `ColorMap`/`NormalMap`/`RoughnessMap` can only be written with
plugin security, so a game script can't create variants: `art/install_materials.luau` makes them once in Studio,
and `World/Art` only sets each part's `MaterialVariant` name (a plain string; a name with no variant is ignored,
so this is safe before the textures are uploaded). The texture ids must be **Image** assets, not Decals.

## Post effects tuned by hand in Studio are overwritten at the next start (2026-11-14)

`World/NightLook` (server) and `Controllers/Ambience` (client, per room) write the bloom, grade, haze and
tonemapper from `Config/Look` and `Config/Skies` on every start and room change. Tune by eye on the effects in
Lighting, then copy the numbers into the config, or the next Play puts the old ones back.

## Lighting a show room by its levels alone (2026-11-16)

The Frat Club's show looked "too light" because the room itself stayed lit (ambient grey 106, exposure 0.3, fill lights at 1) and the spots sat at 0.1-0.15 between chase steps. Dimming the show lights makes it worse: the fix is a darker room *while music plays* (`Skies.<sky>.show`, blended by Controllers/Ambience on whether the room's mix has a main layer) and low fill levels in `Config/LightCues`. The plain look stays for a silent room. Also: a post-effect pulse must be its own `BloomEffect` ("KickBloom", Controllers/BloomPulse); writing Intensity on Ambience's "NeonBloom" fights its tween. And in Studio tests, never teleport the character onto the Move On pad (z about -18 in the room): it moves the plot up a floor mid-test; hold the camera with `BindToRenderStep` instead.

## UI Kit v2: an outline on text outlives the fade, and a bottom-strip shadow sticks out at the corners (2026-11-16)

`Style.label` puts a 2 px `UIStroke` on every label. A tween of `TextTransparency` to 1 leaves that stroke at full opacity (the "Going up to floor 1..." line never went away), so `Style.label` now copies `TextTransparency` into the stroke. Never fade text with a stroke by `TextTransparency` alone elsewhere (use `Style.label`). The hard shadow under a glass panel or button is the same rounded shape pushed down, with a `UIGradient` that hides all but the bottom few px (it follows `AbsoluteSize`); a first version made the shadow a short strip along the bottom and its rounded ends stuck out as dark tabs beside the corners. Also: a Play session in Studio gets the Rojo-synced scripts as of its start, so after editing wait for the sync before pressing Play, and check the running copy's `Source` when a fix "doesn't work".

## Button depth: the lip is an overlay, the shadow follows the pill, and glass can't have a cut-off shadow (2026-11-16)

Three things made buttons look wrong in UI Kit v2. (1) The "Lip" was a rounded black bar inside the button; on a pill or tab it showed as a dark stripe under the text. It is now "Shade": a full-size black overlay with the surface's own corners and a `UIGradient` that is clear except for the last `BUTTON_LIP` px, so it follows the curve and no bar exists. (2) `Style.round` and `Style.setTab` changed only some `UICorner`s, so the shadow kept a fixed 20+3 px radius under a 0.5-scale pill or circle; both now go through one `makePill()` that sets surface, shadow, shade, rim and ring together. Rule: any code that changes a surface's corner radius changes the Shadow's too (same scale; offset plus `OUTLINE`). (3) A shadow cut to a flat strip at the bottom is wider than a curved surface at the cut, which leaves dark tabs at the sides of pills, circles and panel corners. A solid surface (transparency up to 0.2, so every button and tab, off tabs included) now keeps the whole pushed-down shadow shape hidden behind it, so only the exact crescent shows. Only real glass (panel, row) keeps a strip, with a ramp that fades out over `radius` px instead of a hard edge. Rule: a button or tab must be solid; do not give a pill a transparent surface.

## The front desk: a world panel, a desk on legs and prompts on one key (2026-11-16)

- **A BillboardGui's buttons report `AbsolutePosition` in the billboard's own pixels,** so `user_mouse_input` with an `instance_path` (or those numbers) clicks the wrong spot. Project the billboard's anchor with `Camera:WorldToViewportPoint` (adornee CFrame times `StudsOffsetWorldSpace`, plus `StudsOffset.X` along the camera's right) and subtract the top inset; that clicked the FRONT DESK's Collect row.
- **The UI checker placed a BillboardGui at the screen's top left** and reported it touching the HUD on every screen. World panels are listed in `UiChecker`'s `BILLBOARDS` and checked alone on their own pixel canvas; their content goes inside the panel frame, or the panel counts as touching its own rows.
- **The desk's solid top on non-solid legs was a "floating part" again** (MapCheck, same as the pool table): the blockout's legs are solid now. The art model's legs don't collide (`Art.place`), but the blockout's invisible legs stay under it.
- **Desk prompts on E sit 15+ studs from the elevator's prompt panel,** more than both ranges added up (6 + 9); `tests/Config.spec` measures from the prompt point to the panel's height, not to the door's foot.

## Guest looks (Blender, plan 7): measuring the R15 body and the pose-fit check (2026-11-18)

- **`CreateHumanoidModelFromDescriptionAsync` rigs use `AnimationConstraint`, not `Motor6D`** (Studio 0.748): a joint's pivot is its `Attachment0`, on the parent part. A measuring script that only reads `Motor6D` finds no joints. The 15 joint names are the same (`LeftShoulder`, `Waist`, `Neck`, `Root`...).
- **Never test attachment names with `string.find(name, "Rig")`:** "Right" contains "Rig", so every `Right...` socket was thrown away. The joints' own attachments end in `RigAttachment`.
- **Studio's log file cuts a printed line at about 950 characters,** and a script's `print` goes there as `[FLog::CreatorOutput]`. Print long data in chunks of 600 and `grep` it out of `%LOCALAPPDATA%\Roblox\logs\*_Studio_*_last.log`: no copying through a chat. (`execute_luau` refuses HTTP unless the Assistant's HTTP permissions are set, so posting to a local receiver does not work.)
- **The measured guest bodies are 4.87 to 5.69 studs tall** (the default R15 is 5.46). At the secret size 2.2x the tallest is 12.5 studs, at the legendary 1.6x it is 9.1, and a floor's door is 9: ask before a guest that size is meant to walk through it.
- **The pose-fit check (`tools/models/guests/lib.py`, `fit_check`) fails a piece only when it sinks more than `FIT_SLACK` = 0.25 studs deeper than at rest AND has more than `FIT_AREA` = 0.8 square studs of surface that much deeper inside another body part.** Depth alone cannot work: the body's own bounding boxes sink into each other (measured: the upper arm 0.40 into the head with the arms raised, the torso 0.31 into the arm, the lower torso 0.44 into the thigh when sitting), and a coat panel the thighs poke through sinks just as deep (0.45). What separates a harmless shoulder corner from a panel is area: the promoter's worst corner is 0.65 sq studs, a deliberate panel over the thighs 1.1. Both numbers are guesses calibrated on those two cases and the pose renders; if a look fails by a hair, look at the render before touching them.
- **The check samples the surface of a piece, not just its vertices** (a point every 0.25 studs on every triangle): a big flat piece has no vertices in its middle, so a thigh could go through it unseen. And "inside" is decided by ray parity, not by the sign against the nearest face's normal: near an edge, and for a thin piece such as a flat tie, that sign says a point 2 studs away is inside.
- **The poses are written with their plausible direction** (arms up and out, elbows folded forward, thighs forward, knees back); only bend and head turn are tried both ways. The plan tried every pose with both signs, which fails a look for arms crossed through the chest or elbows bent backwards, which no animation does. A rotation of + degrees about an axis is counter-clockwise seen from that axis's positive side, and the left arm is at -x.
- **`HumanoidRootPart` is not a body part for the check or the renders:** it is an invisible 2x2x1 box over the torso that never moves in a pose.

## Guests who stay, client (plan 3): checker lines, test copies and sizes (2026-12-08)

- **The UI checker's `Panel: N px past its parent` on the small phone is not a bug for a list panel built with `Style.fit`** (shop, track shop, DJ board): the checker reads the panel's design size and does not apply the `UIScale` that `Style.fit` adds. But that scale is also why `Style.fit` is wrong for a panel with buttons and text: on the 667x375 box it shrank the guest list to 0.78 of the canvas's 0.68, so SEND HOME and the close button were 36 px high (touch minimum 44) and the detail line 9.5 px (readable minimum 12), and the checker said nothing. The guest list and the make-room panel are narrower on a narrow screen instead (`layout` in UI/GuestList: width = canvas width minus `PANEL_FIT_MARGIN` on both sides) and, on a screen too short for the make-room caption, start the list higher and hide the caption. The shop, track shop and DJ board still have the `Style.fit` flaw.
- **Run the UI checker once per screen size with `UiTestScreen` set to that size** (`workspace:SetAttribute("UiTestScreen", Vector2.new(667, 375))`, then `LocalPlayer:SetAttribute("UiCheck", os.clock())`, read that size's section): a list panel's height and width come from the live window (`Style.designSize()`), so without it every size is judged with the Studio window's panel. To find what one panel adds, run it twice, once with that panel's ScreenGui `UiHeld` set to true, and subtract the lines (the lines do not name the ScreenGui). The guest list and the make-room panel add none at 667x375, 1024x768, 1366x768 and 1920x1080.
- **A panel that rebuilds its rows takes the focus with them.** The make-room panel rebuilt on every change of `LineGuests`, so a guest joining the back of the line destroyed the SEND HOME button under a click and a gamepad's selection; it now rebuilds only when `InsideGuests` changed and puts the selection back. A SURE? kept in a table outside the rows (`armedUntil`) outlived the rebuilt button, so the next press sent a rare guest home without asking: clear it with the rows. Test both in Studio with a real club (E at the front desk until full) and a Server `execute_luau` that appends to the attribute while the panel is open; a gamepad's selection can be tried by making `usingGamepad` return true in the test copy.
- **`Style.select`'s gamepad ring is a drawing round a button and is marked `UiDecor`:** it is 5 px thick on purpose and sits 3 px over the button's edge, so without the mark the checker reports `outside` and `mixed-outline` for every list row that is selected. Any new "ring round a thing" gets the same mark.
- **`require` of a game module from `execute_luau` gives a second copy of it,** not the game's (the Client's `GuestList.open()` from there fails on `nil.gui`, its `start()` never ran in that copy). Drive panels with `user_keyboard_input` and `user_mouse_input` (`moveTo` takes an `instance_path` or screen x, y that match `screen_capture` pixels at the window's full size), and fire the server's remotes from a Server `execute_luau` (`Remotes.event("MakeRoomAsk"):FireClient(player, line[1])`, where the ask must be for the guest first in `LineGuests` or the client drops it as stale).
- **`get_console_output` returns the whole log every time** (a GuestFit or UiCheck run is 100+ lines each). Capture a check's prints inside the call that starts it: `LogService.MessageOut:Connect` before `SetAttribute("GuestFit", os.clock())`, wait, disconnect, and return only the lines you need.
- **A test copy has no art** (`rojo build` carries code only). To see a role's costume in it: in Edit, `InsertService:LoadAsset(<id>)` works, move the inner model to the Workspace and run the role's part of `art/models/guests/install_guests.luau`; a trimmed paste of the promoter's manifest and sockets is enough. The promoter's `Orbit` folder is empty (Filip: a plain guest), so it gets no orbit and no name tag.
- **A big guest is wider than the lanes it walks.** The rigs are 4.0 studs across with the arms down, 1.2 deep, 5.2 to the top of the head (hair about 0.3 more); at x2.2 a guest is 8.8 wide. `Controllers/GuestFit` (`LocalPlayer:SetAttribute("GuestFit", os.clock())`, Studio only) found on floors 1 to 3: the door frame at the entrance and the back wall along the queue lane (2.5 studs from the lane) clip a legendary (6.4) and a secret guest, and on the laundromat the front desk's leg too. Nothing blocks a guest, so it is ugly, not stuck; the choices (widen the lane, keep big guests at the line's end, a wider door) are Filip's and are not made yet.

## Luck beside the hype (plan 4, 2026-12-09)

- **A panel that is centred in the top row can run into the goal tracker on a 4:3 tablet.** The goal tracker spans x 22 to 542 design px at y 104 to 176, the hype panel is centred at y 140 to 192, so the two touch when half the panel is wider than half the canvas minus 542. The first try (400 wide, to hold "x3 HYPE  x2.5 LUCK  120s") added `Boost: touches Tracker.Goal` at 1024x768 (canvas 1440 wide, half 720); at 340 the checker's four sizes are the same as without luck (32 issues in all, all of them older: the phone already has `Boost: touches Tracker.Goal` and `StarSet: touches Boost`, because both panels sit at the same spot). Before widening a centred panel, work out half the width against 720 minus the tracker's right edge, then run the checker with the wide state on.
- **A new plot attribute goes into `PlotView.clear`'s list.** A plot belongs to the next owner after `Plots.release`; an attribute that is not cleared there stays on the plot. `BoostLuck` is read by `UI/GuestList` without looking at `Boost`, so a leftover value would show the new owner someone else's luck in their odds line.
- **`require` of a game module from `execute_luau` gives a second copy,** so `PlayerState.get(player)` there is `nil` and nothing in it can be changed for the running game. To check luck without a real set, set the plot attributes from a Server `execute_luau` (the HUD only reads attributes), and check the door's side from the code.

## While you're away (plan 5, 2026-12-10)

- **A pop-up that can open while the owner sits at the decks turns the pads off.** `Main.client` passes `Decks.setMenuCheck` the open-panel check, and while it says "a menu is open" the pads stop judging and Space passes its key on. The Welcome back card waits for a calm moment (nothing open or talking for 1.5 s), and its `busy()` must include `Decks.isPlaying()`: a card that opens 1.5 s after a dialogue closes, while the owner already started a set, made every note miss until a mouse click on GREAT (found by the review, reproduced in a test copy). Give such a card Backspace and the gamepad's B too (`WelcomeBackKeys`), and select its button when `PreferredInput` is the gamepad, or a gamepad player who does not know the UI-navigation button cannot close it and cannot DJ.
- **A pop-up's `DisplayOrder` is a number no other screen uses** (a tie draws in any order). Taken now: HUD and goals 3, Welcome back 4, Move On / Dialogue / Decks 5, the DJ set 6, Shop 7, DJ board / track shop / guest list 10, settings 12, fade 50, debug 100.
- **`UI/UiChecker` does not see `Style.fit`'s UIScale and counts empty text as no room.** A panel is checked at its natural design size: on the 667x375 box the canvas is about 468 design px tall, so a card of 470 was "2 px past its parent" although `fit` would have shrunk it at runtime, and a label that is `""` until data arrives is never measured. Keep a card under about 460 design px, build it once with its longest sample text (`"+$888M"`, three VIP guests) and let `show` overwrite it. Two labels may not touch even edge to edge: leave 4 px.
- **A player who rejoins the server that is still writing for them (a leave-save or an autosave in a DataStore retry) reads the old record.** `SessionLock.claim` succeeds at once because the lock is this server's own, `claimAway` then writes, and the late leave-save lands over it and clears the lock, so every later save of the new session is "lost". `PlayerData.save` counts `saving[userId]` for every save and `PlayerData.load` waits (as long as a lock retry would, and not for a player who has left) before it claims. Nothing was ever paid twice; the club's progress would have gone unsaved.
- **Testing time away in a test copy:** a Rojo-built copy has no DataStore, so `PlayerData.load` returns "unsaved" before `claimAway` runs. In the copy only (never in the repo) put a hook at the top of `load` that reads a workspace attribute (seconds away), builds a save with `awayAt = os.time() - seconds` and passes it through `claimAway`, so the real claim, report and card run. A second Server script writing a `Player` attribute with the door's lines and the register (`PlayerState` is a second copy in `execute_luau`) shows what the next save would hold. Set the attribute in Edit, then Play (`multi_edit` and attribute changes need Edit).
- **A brand-new save gets no VIP-line rolls for time away** (`Away.claim`): a player who left in the first seconds would come back to a rare guest before learning the game, and the filled VIP line would cost them the guaranteed first rare guest.

## The camera ignores invisible walls (2026-12-22)

- **Roblox's camera is stopped only by parts that are solid and visible** (`CanCollide`, transparency under 0.25). A room with imported art keeps its blockout walls as invisible ghosts, so on arrival the camera hung outside the brick wall over the void. `PartFactory.cameraStop` adds a solid, opaque part round every solid shell ghost, drawn as a speck by a `BlockMesh` scale. It reaches 0.8 studs into the room, past the door frame's 0.6: a first version sat 0.1 inside the wall, and in the garage, whose art stands 0.2 in front of the wall, the camera stopped behind the concrete and saw black. After adding a room's shell model, ride up on that floor and look at the arrival view.
