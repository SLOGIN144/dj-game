---
name: roblox-ui
description: Use when building or changing any screen UI in this Roblox game (panels, buttons, HUD, shop, lists, dialogs), or when a panel looks flat, misaligned, too small on a phone, or has a shadow, outline or ScreenGui that draws wrongly.
---

# Roblox UI

The look is UI Kit v2: glass violet panels, a pink-orange title plaque, chunky gradient buttons, one outline thickness. The reference pictures are `docs/concept/ui-v2/` (960x540, untracked; the main checkout has them), and `docs/concept/ui-v2-compare/` shows each next to the game. The numbers live in `src/shared/Config/UiKit.luau`, the builders in `src/client/UI/Style.luau`, and panels never set their own.

**Design px.** Everything is laid out in px of a 1920x1080 screen: a reference px is 2 design px, so a size read off a picture is doubled. `Style.canvas(gui)` is the frame a module builds in; it scales the design to the real screen by height, never below 0.68 (`UiKit.PHONE_SCALE`). A canvas narrower than 1300 design px is a phone (`Style.isPhone()`) and gets its own arrangement from `11-hud-phone.png` and `10-dj-set-phone.png`.

## Build with Style

| Need | Use |
| --- | --- |
| A ScreenGui | `Style.screen(name)`, then `Style.canvas(gui)` to build in |
| Something that moves with the screen size | `Style.onResize(fn)`, `Style.isPhone()`, `Style.designSize()` |
| A panel that must fit a small screen | `Style.fit(panel, w, h)` (`math.huge` for "width only") |
| A list panel's top edge | `Style.panelTop()` |
| A panel | `Style.panel(...)`, last argument `true` for a whole-screen panel |
| A button | `Style.button(..., kind)`: `neutral`, `primary`, `accent`, `danger`, `well` |
| A list and its rows | `Style.list(...)`, `Style.listRow(...)` (tile, name, detail, price pill, BUY), `Style.setRowState`, `Style.rowButtonWidth`, `Style.setOwnedLook` |
| An icon before a button's word | `Style.buttonIcon(button, "arrow")`, `Style.buttonText(button, size)` |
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
- **Thumb size: 44 real px** at least, on every button: 66 design px at the phone's 0.68.
- **Text at least 12 real px:** 18 design px (`UiKit.CAPTION`) for anything that shows on a phone.
- **Real px vs design px.** `AbsoluteSize`, `AbsolutePosition` and `TextBounds` are real screen px; divide by `Style.scale()` before using them as offsets on a canvas.
- **Long text wraps,** in a box tall enough for two lines. Scaled text on one line shrinks to nothing.
- **No emoji.** Generated icons come later; until then draw with frames and `Style.graphic`.
- **Don't colour the returned frame.** It's invisible on purpose: its look is in its `Shadow` and `Surface` children. Tweening its `BackgroundTransparency` does nothing.

## Check

1. `bash tools/check.sh`
2. Play in Studio, then in the Client: `game.Players.LocalPlayer:SetAttribute("UiCheck", os.clock())`
3. Read `[UiCheck]` in the Output. It covers 667×375, 1024×768, 1366×768 and 1920×1080.
4. Look at it. The checker can't judge how it looks, and positions are computed, not measured. It treats empty text as taking no room, and it doesn't handle automatic sizes. It can't know a layout that is chosen once for a phone (the DJ set), so it checks the current one on all four sizes.
5. To see a phone in Studio: in the test copy's Edit, `workspace:SetAttribute("UiTestScreen", Vector2.new(667, 375))`, then Play. Every canvas draws as if the screen were that size, in a box in the middle of the window (Studio only). `Vector2.new(1440, 810)` gives a 16:9 box to compare with the pictures.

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
| The shop's panel didn't open; the money read "$11.8" without its K; the floor bar lit segments 1 and 3 | `Style.fit` divided by a `math.huge` height (scale 0); `TextBounds` is real px but was used as design px on a scaled canvas; a `UIListLayout` sorts by name unless told otherwise ("Segment10" before "Segment2") | `math.huge` means "fit the width only"; divide real px by `Style.scale()`; every list layout sets `SortOrder = LayoutOrder` |
| "TRACKS" and "CINEMATIC" broke onto two lines | An auto-sized label wraps to its parent's width | A button's word has `TextWrapped = false` |
| The DJ set came up in the phone layout on a big screen | It picks its layout once, when built at startup, while the camera still reported a 1x1 viewport | `Style.waitForScreen()` before choosing a layout once |
| The small MOVE ON button sat on the dialogue | The dialogue moved to the bottom of the screen (08-dialogue.png) | Buttons that come and go sit in the right column under the shop button |
| The front desk panel (a BillboardGui) was half a phone's height and the owner's head covered its lower row; its disabled row was a light-grey slab | A fixed pixel size never shrinks on a phone; a billboard straight above what the player stands in front of sits behind their head; the kit's `disabled` paint is light | A floating panel is drawn at scale 1, shrunk by a `UIScale` for the screen height (`gui.Size` follows) and names its scale-1 canvas in its `UiCanvas` attribute for the checker; it sits beside its part (`SizeOffset` plus a camera-space `StudsOffset`); a disabled row in a dark panel is a `well`, not `disabled` |
