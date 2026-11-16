# Front desk: let in and collect at one desk, with a floating HUD

Date: 2026-11-16. Approved by Filip in chat the same day. Branch `grow-a-club`.

## Why

The door stand ("Let in") and the register ("Touch to collect") stand in the middle of the room and in a corner, as
blockouts with Roblox's grey prompt bubble and a floating "$1.6K / Touch to collect" billboard. Filip finds that ugly.
Guests arrive by the elevator, so the place to let them in is next to it.

## What

### 1. One front desk per floor, next to the elevator

- Replaces both the door stand (`doorStand` in `World/PlotView`) and the register (`Register` part). The register as
  a separate object and its "Touch to collect" billboard go away. `Services/Economy` keeps the register *amount*; only
  how it is collected changes (a prompt instead of a touch).
- Position (FloorKit `layout.door`): along the front wall, about 10 studs left of the elevator door
  (`doorX - 10`, `-hz + 6`), the desk's front facing into the room (-Z of the room is the front wall, so the owner
  stands on the room side, guests queue between desk and wall or along the wall towards the middle; the code agent
  picks what reads best and checks it with the map checker). The queue starts in front of the desk and runs along the
  front wall towards the middle (`step` towards -X).
- `layout.register` moves onto the desk (the jar's spot), so everything that reads the register position (Guide,
  goals, staff) follows.
- Floor 1 (Frat Club) gets the imported model `frat_front_desk`. The other 9 floors get a plain blockout desk in the
  same spot with the same two prompts, until their own model exists (`Art.find` falls back to the blockout as today).

### 2. The model: Frat Club front desk with a tip jar (art agent)

- A folding table (plastic top, metal legs), about 6 x 3 studs, top at about 3 studs.
- Left half: a clipboard with a guest list and a small desk lamp. A red rope on two short posts at the desk's queue
  end ("line up here").
- Right half: a big glass **tip jar** (about 1.6 studs wide, 2.4 tall) on the table. Separate meshes:
  `Jar` (glass, transparent in Roblox), and fill levels `Fill1`..`Fill5` (stacks of bills and coins, each one fuller
  than the last; the code shows exactly one, or none when empty). A small sign plate `AmountSign` on the jar's front,
  flat, for a SurfaceGui with the amount.
- Style: the game's stylised Roblox look (see `docs/concept/` and existing models in `art/models/`), dorm/frat
  palette, no real brands, no alcohol.
- Pipeline: `fwjelaa-blender-modeling` skill, every step; front towards -Y in Blender; budget 6-10k triangles for the
  whole desk; visual rubric >= 14/18; export as GLB into `art/models/`, `ROBLOX READY`. No upload to Filip's account
  without his OK (the ids then go into `art/models/assets.json` and `ServerStorage > Art`).

### 3. Prompts

- Two ProximityPrompts on the desk, owner only (the `OwnerUserId` attribute filter as today):
  - `CheckInPrompt`: "Let in", E, gamepad ButtonX. Enabled only when someone is queuing.
  - `CollectPrompt`: "Collect", F, gamepad ButtonY. Enabled only when the register holds at least $1.
- `Style = Enum.ProximityPromptStyle.Custom`, so Roblox draws nothing; the HUD panel draws them.
- MaxActivationDistance about 6 studs; the desk at 10 studs from the elevator keeps "Ride down" (E) out of range
  (`docs/traps.md`: one prompt per key is shown).
- Server checks stay as they are (`Services/Door`, `Services/Economy`, owner check, `COLLECT_LOCK`). The collect remote
  replaces the touch; its name goes in `Remotes.luau`. The touch-to-collect code is removed.

### 4. The front desk HUD (client, `roblox-ui` skill)

- A BillboardGui panel above and beside the desk (`AlwaysOnTop` false, faces the camera), owner only, built on the
  client from the prompts (`ProximityPromptService.PromptShown/PromptHidden` for the custom prompts).
- Appears within about 8 studs with a short scale-and-fade-in tween, fades out when the player walks away.
- Look: Filip's UI v2 kit (`docs/concept/ui-v2/08-dialogue.png`, `Style.luau`, `UiKit`): dark indigo panel, pink to
  magenta gradient bar under the title, rounded corners, title font, gold amounts, the depth stack from `Style.luau`.
  - Title **FRONT DESK** with a generated icon (not emoji); line under it: "N guests waiting" / "Nobody waiting".
  - Row **Let in** with a key chip **[E]**.
  - Row **Collect $1.6K** (gold amount, short format as the HUD) with a key chip **[F]**.
  - A row whose prompt is disabled turns grey; it never disappears, so the panel keeps its shape.
- Input: keyboard E/F (the prompts' own keys); gamepad X/Y, chips show the gamepad glyphs when the last input was a
  gamepad; touch: the rows are buttons calling `prompt:InputHoldBegin()` / `InputHoldEnd()`.
- Checked on the 4 screen sizes of the UI checker.

### 5. The jar fills

- The client (or server, whichever already owns the register amount display) shows `FillN` where
  N = ceil(5 * amount / cap), none at 0. `cap` is a tuning number in `Balance` (start: what floor 1 earns in about
  2 minutes; mark it as a guess).
- The `AmountSign` SurfaceGui shows the amount in gold. On collect: a short burst of bill particles out of the jar and
  the fill drops to empty.
- Visitors see the desk, the jar and its fill, but no HUD.

## Work split

Two agents in parallel, never touching the same files (vault: AI Agents and Autonomous Workflows, ownership rule).

| Agent | Owns | Does not touch |
| --- | --- | --- |
| Art | `art/`, Blender scripts under `art/` | `src/`, `tests/`, Studio |
| Code | `src/`, `tests/`, `docs/traps.md`, Studio test copy | `art/` |

Contract between them: the model `frat_front_desk` with parts named `Desk`, `Jar`, `Fill1`..`Fill5`, `AmountSign`,
`Clipboard`, `Lamp`, `RopePost1`, `RopePost2`, `Rope`; pivot at the bottom centre of the table, front facing the room.
The code builds the same names as a blockout, so the model drops in later through `Art.find`.

## Not checked by agents

Whether the desk and jar look good in the room, whether the HUD feels good, touch and gamepad on real devices.
Filip checks those in a playtest.
