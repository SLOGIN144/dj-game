---
name: roblox-ui
description: Use when building or changing any screen UI in this Roblox game (panels, buttons, HUD, shop, lists, dialogs), or when a panel looks flat, misaligned, too small on a phone, or has a shadow, outline or ScreenGui that draws wrongly.
---

# Roblox UI

The look is direction C: dark panels, bright chunky buttons for what to press, one outline thickness. The design is `docs/superpowers/specs/2026-11-05-ui-direction-c-design.md`. The values live in `src/client/UI/Style.luau`, and panels never set their own.

## Build with Style

| Need | Use |
| --- | --- |
| A ScreenGui | `Style.screen(name)` |
| A panel | `Style.panel(...)`, last argument `true` for a whole-screen panel |
| A button | `Style.button(..., kind)`: `neutral`, `primary`, `accent`, `danger`, `well` |
| A list and its rows | `Style.list(...)`, `Style.row(...)` |
| Title line, close button | `Style.subtitle(panel, text)`, `Style.closeButton(panel)` |
| Afford or not | `Style.setKind(button, "primary")` |
| Another outline colour | `Style.outline(frame, colour)` |
| A portrait | `Style.portrait(...)` |
| A drawing made of frames | `Style.graphic(frame)` |
| Text with no panel behind it | `Style.overGame(label)` |

The next action is `primary` or `accent`. Everything else stays `neutral`.

**What's always on screen gets no panel.** Filip found the box around the money distracting during play. Panels are for what opens, or for what appears for a moment.

## Rules

- **One outline: 3 px.** `Style.stroke` takes no thickness. Only the letters of `Style.overGame` text differ, at 2 px, since 3 px fills small letters in.
- **Thumb size: 44 px** at least, on every button.
- **Scale what must fit a phone,** with a `UISizeConstraint` for big screens. A fixed 280 px panel collides on 667 px.
- **Long text wraps,** in a box tall enough for two lines. Scaled text on one line shrinks to nothing.
- **No emoji.** Generated icons come later; until then draw with frames and `Style.graphic`.
- **Don't colour the returned frame.** It's invisible on purpose: its look is in its `Shadow` and `Surface` children. Tweening its `BackgroundTransparency` does nothing.

## Check

1. `bash tools/check.sh`
2. Play in Studio, then in the Client: `game.Players.LocalPlayer:SetAttribute("UiCheck", os.clock())`
3. Read `[UiCheck]` in the Output. It covers 667×375, 1024×768, 1366×768 and 1920×1080.
4. Look at it. The checker can't judge how it looks, and positions are computed, not measured. It treats empty text as taking no room, and it doesn't handle automatic sizes.

The rules and their limits are in `src/shared/Util/UiLayout.luau`, tested in `tests/UiLayout.spec.luau`.

## Why it's built this way

| Trap | Reason | Rule |
| --- | --- | --- |
| Shadow vanishes under the panel | A script-made ScreenGui starts on `Global` ZIndexBehavior, so ZIndex is one flat order across the screen | Always `Style.screen` |
| Shadow can't sit behind a frame | With `Sibling`, children draw above their parent | The returned frame is invisible; shadow and surface are its children with negative ZIndex |
| Text under the surface | A child draws above its parent's own text, and the surface is a child | The text is a child label that copies `button.Text` |
| A click on a panel does nothing | Max's dialogue has a full-size tap zone and sat above the shop in DisplayOrder | Anything with a tap zone sits under the panels the player opens |
| One list with several text sizes | Scaled text picks its size per row | Second lines in a list use a fixed `TextSize` |
| Stale positions in a report | A hidden panel's `AbsolutePosition` doesn't update | Don't read it from hidden frames; use the checker |
| The DJ set's grades ran into each other ("MISS PERFECT GOOD" in one row) | Each lane's grade label was wider than its lane | A label that pops per lane is no wider than its lane and the gap |
| A pad's flash "touched" its key letter in the checker | An overlay added as the label's sibling counts as a box over the text | Overlays on a `Style.button` go inside its `Surface`, which also makes them sink with the press |
| The rating card's stars "touched" its 0-star line | The stars were hidden one by one, so their row's box stayed | Hide the container, not its children |
| On a small phone the goal tracker and the HUD's star DJ and event lines lay over the DJ set's lanes | A 375 px tall screen has no room for both; the checker counts every screen-level element as shown | While a set runs their owners hide them (`Hud.setHidden`, `GoalTracker.setHidden`, called by `Controllers/SetPlay`) and mark them with `Style.hold`, which the checker leaves out |
| The DJ set's gold filter band stuck out over the top of its slider near the drop | The band was a fixed height centred on the target, which reaches 1 | A band or marker on a slider is cut to the track's ends (`SetUI` `drawBuildUp`) |
| A guest's bubble drawn over the goals panel | Bubbles and the goal tracker both had DisplayOrder 3, and a tie draws in any order | Labels that follow something in the world (wish and mood bubbles) go in a ScreenGui with DisplayOrder -1, under every panel |

## When something breaks

Add the fix and its reason to the table above, in the same commit as the fix.
| Now-playing panel and goal tracker clipped the money counter and the settings gear | The right column started at y 62/80 but the scaled money counter ends at y 71 (63 on a phone), and the tracker at y 68 sat under the gear's edge (ends y 64 plus its shadow) | Anything stacked under a fixed HUD element starts at that element's scaled bottom plus a gap; shadows and the button lip are off (`SHADOWS` in `Style.addDepth`), they read as a stray line under buttons |
| A white line on top of every button; a button's icon stayed put when the button was pressed; the settings panel covered the money and the knob covered "100%" | The gloss line (`Lift`) read as an underline; the icon was a sibling of `Surface`, which is the part that sinks; the panel started at y 76 under the money counter and the slider bar ended 12 px short of its value label for the knob's radius | No gloss line (`Lift` is hidden); icons on a button go inside its `Surface`; a slider's bar ends the knob radius plus a gap before the next label; panels that open start below the HUD counter |
| The front desk panel (a BillboardGui) was half a phone's height and the owner's head covered its lower row; its disabled row was a light-grey slab | A fixed pixel size never shrinks on a phone; a billboard straight above what the player stands in front of sits behind their head; the kit's `disabled` paint is light | A floating panel is drawn at scale 1, shrunk by a `UIScale` for the screen height (`gui.Size` follows) and names its scale-1 canvas in its `UiCanvas` attribute for the checker; it sits beside its part (`SizeOffset` plus a camera-space `StudsOffset`); a disabled row in a dark panel is a `well`, not `disabled` |
