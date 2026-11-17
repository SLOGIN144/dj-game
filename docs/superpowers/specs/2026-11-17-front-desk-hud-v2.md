# Front desk HUD v2 (2026-11-17)

A restyle of the FRONT DESK panel (`src/client/UI/FrontDeskHud.luau`, spec
`2026-11-16-front-desk-design.md` section 4). Behaviour stays: owner only, appears within
`Balance.FrontDesk.hudRange`, rows hold the prompts on tap or click (`InputHoldBegin/End`), gamepad glyphs,
a row that can't be used stays in place.

## What was wrong (screenshot of v1, 2026-11-16)

- A fixed 264x192 px panel: half a small phone's height, and it never got smaller.
- It floated straight above the desk, so the owner's head covered its lower row.
- The disabled "Collect" row was the kit's light-grey `disabled` paint: a bright slab on a dark panel.
- The amount was hidden while the jar was empty, so the row read "Collect" with nothing to collect.
- The key chips were dark wells, unlike the white "B" chip on the Shop button.
- A title, a gradient bar and a subtitle line took a third of the height before the first row.

## What changes, and which reference it follows

| Change | Reference |
| --- | --- |
| Title is the kit's pink-orange plaque on the panel's top edge, with the ticket icon, instead of a title line, a bar and a subtitle | `05-dj-board.png`, `06-move-on.png` (DJ BOARD / MOVE ON plaques) |
| Each row is a DJ-board row: a coloured icon tile, the action on top, a detail line under it | `05-dj-board.png` (tile, name, grey detail) |
| "Let in" row: purple tile with the person icon; detail "3 waiting" / "Queue empty" (the old subtitle) | `05-dj-board.png` |
| "Collect" row: the gold coin; the amount always shows in gold, `$0` too | `01-hud.png` money counter, `05-dj-board.png` price pill |
| Key chips are small white tiles with a dark letter and the ink outline, like the "B" on the Shop button; dimmed while the key doesn't work yet; hidden on a touch screen (the row itself is the button, as the Shop hides its "B") | `01-hud.png` Shop button |
| A row that can't be used turns into a dark well with muted text and a dim tile: dimmed, still in the dark theme | `05-dj-board.png` keeps every row dark; only its button greys |
| Register full: the collect row turns pink-orange (the kit's "next action" paint), the amount turns white, a small orange FULL tag sits on the row's corner and the key chip pulses | `06-move-on.png` MOVE ON button, `09-dj-set.png` HOLD tag |
| Smaller: 236x164 px canvas (was 264x192), scaled with the screen height (0.75 on a 375 px phone, up to 1.15 on full HD) | skill: scale what must fit a phone |
| Placed beside the desk, not over it: its bottom-left corner sits a little above the desk top and to the screen-right of it, so the owner (standing in front of the desk) doesn't cover it | Filip's v1 screenshot |
| Pops in from that bottom-left corner (scale and fade), the corner nearest the desk | |

All tuning numbers (placement, scale range) are in `Balance.FrontDesk`. "Full" comes from the server
(`PlotView.setRegister` mirrors it as the plot's `RegisterFull` attribute), since only the server knows
whether the Bigger Register is owned.

## Not changed

The prompts, their ranges, the server checks and the tip jar model.
