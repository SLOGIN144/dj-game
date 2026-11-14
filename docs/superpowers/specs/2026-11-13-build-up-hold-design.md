# Build-up redesign: hold, roll, release on the drop

2026-11-13. Asked for by Filip: "the slider and the effect aren't really to my liking, maybe a redesign".
Status: **approved by Filip on 2026-11-13, built 2026-11-14** (order of work 1 to 4) and playtested through the
Studio MCP in a test copy: hold with D, roll on J K, release on the drop, letting go early and pressing again, a
pad pressed early and kept down, the riser ducking and ending on the drop, the impact, the room dimming.
Sounds (`Config/Sounds`): riser 1837834536 "RISER-Peristent Riser" (APM), impact 9126009906 "Subwoofer Impact"
(Pro Sound Effects); a gentle high-pass (`Balance.Set.sweepHz`, 500 Hz) also rises while the pad is held.
Changed from the plan: the riser plays to its end instead of cutting half a beat early, and guests dance faster
and bounce instead of raising their hands (that needs an animation).
Not checked: touch, gamepad, a visitor's view, and by ear: the feel, the riser, the impact, the high-pass.
Branch: `grow-a-club`. Replaces the build-up phase of `2026-11-10-dj-set-design.md` (phase 2 of "One set", the
filter move and the crossfader move). Everything else in that spec stays.

## What Filip said (2026-11-13)

All four were wrong with the build-up: dragging with the mouse, the sound of the filter, the controls swapping
(lanes, filter, crossfader, filter, lanes), and no feeling of tension towards the drop. Chosen direction:
**hold and release**.

## The new build-up

The four lanes never leave the screen. Nothing is dragged.

| When | The player does | Seen and heard |
| --- | --- | --- |
| Build-up starts | presses and **holds** one pad (a long note in lane 1) | a ring starts filling around the pad; the riser starts |
| Through the 8 bars | keeps holding, and **taps a roll** on the other lanes with the other hand: every 2 beats, then every beat, then half beats in the last bar | lights narrow and dim, guests raise their hands, the riser climbs |
| The drop | **lets go** on the beat | flash, the crowd jumps, today's drop reaction |

- **One hold, not four.** A phone has two thumbs: one holds, one taps. The held pad is random per set, one of
  D F J K (Filip, 2026-11-14: not always D); the roll is on the other hand's two lanes.
- **Letting go early** costs the hold's ticks until the pad is pressed again. No fail state, as before.
- **The crossfader is gone.** The bass swap happens by itself, as it does when no set is running.
- **Gamepad:** hold on the left bumper (L1), roll on the face buttons (one thumb can't hold and tap). To check
  on a pad.

## Scoring

- The hold's start is one note, judged on time like a pad.
- While held, one tick per bar (8 ticks; the filter had about 28). A tick is a hit when the pad is down.
- The roll's notes are ordinary pad notes.
- **The release is the drop note** (weight `dropWeight`, 5), judged on the time the pad is let go. A player
  who isn't holding at the drop can still hit it with a press, graded Good at best.
- `minNotes` (140) must still hold; a spec checks every track.

## Sound

The high-pass filter driven by a slider goes. In its place:

- **A riser** that plays through the build-up and climbs with time, cut for the last half beat before the drop,
  then **an impact** on the release. Both are sounds to find in the Creator Store (ids looked up, never
  invented) and for Filip to approve by ear.
- Letting go early ducks the riser until the pad is held again, so the hold is heard, not only seen.
- Open: keep a gentle automatic high-pass under the riser (lower than today's 1800 Hz), or none. Decided by ear.

## What changes in the code

From a read of the code on 2026-11-13 (a medium change, mostly client, chart and score):

| Unit | Change |
| --- | --- |
| `Music/SetChart` | kinds `filter` and `fader` out, `hold` (with an end time) and its ticks in; the roll; `phase` and the chart's phase fields out |
| `Music/SetScore` | the filter's distance grading out; grading for a tick and for a release in |
| `Balance.Set` | about 11 filter and fader numbers out; hold lane, tick spacing, roll density, riser numbers in |
| `SetPlay` (client) | sweep, drag, hold-as-filter and slide out; hold and release judging in |
| `SetUI` (client) | filter slider, crossfader knob and their pointer code out; the long note and the ring in |
| `Controllers/Decks` | the Space and R1 slide binding out; key-up events for the hold in |
| `AudioEngine`, `PlotMusic` | the "Sweep" filter out or made automatic; `setDeckSweep` and the per-deck filters are unused today and go |
| `Services/Decks`, the `SetHits` remote | unchanged: a hold reports one error value per note, as every note does |

The server can't see whether a pad is really held, as it can't see the filter's position today. Not worse, and
not fixed here.

## Order of work (each step playtested in a Studio copy and committed)

1. `SetChart` and `SetScore` with their specs rewritten (hold, ticks, roll, release as the drop).
2. Client: `SetPlay`, `Controllers/Decks`, `SetUI` with the `roblox-ui` skill. Slider and crossfader removed.
3. Sound: riser and impact, the sweep removed or automatic.
4. Tension on the floor: lights narrowing, guests' hands up, the ring.

## Testing

- Specs: one hold per set starting at the build-up and ending on the drop; ticks only inside it; the roll gets
  denser and never lands on the hold's lane; the release grades by time; `minNotes` holds for every track.
- Studio: hold with D and roll with J K; let go early and press again; release on the drop; touch layout on the
  small phone size.
- Only Filip can check: whether it builds tension, whether the riser sounds right, touch and gamepad in the hand.
