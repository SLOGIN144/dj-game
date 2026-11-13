# The DJ set: a short minigame that drives the club's hype

2026-11-10. Asked for by Filip, shaped in chat the same day. Status: **design approved by Filip on 2026-11-10**;
order of work 1-5 is built (2026-11-10), 6 (decks from crates) is the next plan. Branch: `grow-a-club`. Builds on `2026-11-07-grow-a-club-design.md` and the living guests.

## Why

Filip: the concept is cool, but after about 10 minutes the game is boring. Asked what he is doing at that
moment, his answer was "waiting for money". The numbers agree: active play earns only 1.3× what standing still
earns (`Balance.Pricing.activeFactor`), a drop comes every 1–2 minutes, a wish every 70 s or more, an event every
3 minutes or more. Waiting is the best move, and there is nothing to do while waiting.

The fix is not another system on the side. It is something to do the whole time that visibly speeds up the
money and fits the theme: the player becomes the DJ. Filip's words: a minigame where mixing isn't too hard but
is still great fun, because you chase multipliers that play sound effects and make the club go wild.

This is not the long timing set that was dropped on 2026-11-03 (tag `set-prototype`). A set is short, optional,
can't be failed, and feeds the tycoon loop instead of replacing it.

## Decided with Filip (2026-11-10)

1. Direction: a hype multiplier the player raises by DJing (over "guests with character" and "nights as rounds").
2. The hands: **a mix of pads on the beat and DJ moves** (filter, crossfader).
3. Length: **a short set that follows the real track**, about 75–85 s, ending in a star rating. Then another set,
   or back to the door and the shop.
4. Not too hard: wide timing windows, a miss never ends a set.

## One set

The owner presses E at the decks ("Play a set"). That press **starts the mix into the next track**: today the
music mixes itself; in a set the player chooses the moment. The set's phases follow the mix the server plans, so
every phase lines up with what is heard.

| # | Phase | Length | The player does | The music does |
| --- | --- | --- | --- | --- |
| 1 | Warm-up | ~16 beats, until the blend starts | hits notes on 4 pads | the current track plays on |
| 2 | Build-up | the blend (`Balance.Transition.blendBars`, 8 bars) | holds and drags the filter after a rising target, then slides the crossfader | the next track blends in; the filter is really heard |
| 3 | Drop | one beat | hits one big note | the incoming track's drop lands |
| 4 | Peak | 96 beats after the drop | hits denser notes; the highest combos happen here | the new track plays from its drop |
| 5 | Rating | a few seconds | reads the result | plays on |

- **Pads:** D F J K on a keyboard, 4 large buttons on touch, the 4 face buttons on a gamepad.
- **The build-up shows one control at a time** (changed 2026-11-13 with Filip, `SetChart.phase`): the lanes give
  way to the filter, then the crossfader from `faderLeadBeats` before its note to one beat after, then the filter
  again (`filterRegrabBeats` before its next tick), and the lanes come back `lanesBackBeats` before the drop so its
  note can fall. One mouse can't hold the filter and slide the crossfader at once.
- **Notes are generated,** not charted by hand: a pure function of the track's beat grid, its sections, the phase
  and a seed. Density rises with the phase (warm-up sparse, peak dense) and gently with the floor. Any track from
  the Track Tagger works with no extra tagging.
- **Filter move:** hold and drag (mouse or finger; pad keys as a fallback) to keep a marker inside a target
  that rises through the build-up. Scored in ticks, one per beat, each a hit or a miss like a note. Ticks start
  4 beats into the build-up (`Balance.Set.filterLeadBeats`, time to grab the slider) and the target starts at
  `filterFloor` (0.35), above the Good window, so a filter at rest never scores.
- **Crossfader move:** one slide across at the bass swap (`bassSwapAt`), scored as one note.
- **Leaving early** (walking away from the decks) ends the set and rates what was played.
- A set started while a blend is already running plays on the incoming track, counts its lead from that
  track's drop, and so runs longer (about 100 s). A set can't start in the last few beats before a planned
  blend, and the player is told to try again in a moment.

## Combo and multiplier

- Every hit adds 1 to the combo. Reaching a threshold steps the multiplier up: ×2, ×3, ×4 (first numbers: combo
  8, 16, 26). The equipped deck sets the highest step (see "Mixing decks from crates").
- Every step up plays its own sound and the club reacts, each step louder than the last: lights, guests
  jumping, a crowd cheer; confetti and the biggest light show at ×4. A hit drop gets the largest reaction of all.
- A miss drops the multiplier **one step and the combo to that step's threshold**, never to zero. There is no
  fail state.
- Step sounds found 2026-11-10 in the Creator Store (ids in `src/shared/Config/Sounds.luau`): x2 `setStep2`
  9120438387 "Vision Transition 2 (SFX)", x3 `setStep3` 9114075649 "Diesel Truck Horn Air Horn Exterior 4 (SFX)",
  x4 `setStep4` 9120974708 "Wrestling Crowd 8 (SFX)". Filip still has to approve them by ear.
- Timing windows start wider than `Balance.Timing` (first numbers: perfect ±0.09 s, good ±0.2 s), because no
  latency calibration exists yet.
- Visitors on the floor see and hear all of it: the reactions run from plot attributes, as the drop boost does.

## Reward

- **Score** = hits weighted by the multiplier they were made at, as a share of the best possible score. Stars: 1, 2 and 3 at score thresholds (first numbers: 15%, 40%, 75%). A set below the first threshold earns no star, no hype and no tip, so pressing E and walking away is worth nothing.
- **Hype:** after the set the plot's income is multiplied for a few minutes by the stars earned (first numbers:
  ×1.5 / ×2 / ×3 for 150 s with a basic deck; a better deck's higher top step adds to it). A new set replaces a weaker hype and never stacks, the rule `Economy/Boost` already
  has. This **replaces today's single drop press**; the photographer event that waits for a caught drop then
  waits for a hit drop inside a set.
- **A tip burst** at the end, in seconds of the floor's income **from what it has built** (without the hype), by stars, so hype doesn't multiply the tip.
- **The door is kind during a set:** guests in the queue don't lose patience while the owner plays.
- The HUD shows the hype and its remaining time beside the income.

## Economy (Filip's call, proposed)

For the set to end the waiting, active play must be worth clearly more than standing still: about 2–2.5× instead
of 1.3×. Proposal: raise `Balance.Pricing.activeFactor` to match what a player averaging 2 stars with a set every
few minutes earns, and let `Economy/Pricing` recompute prices from it, so **the minutes per floor stay the same
for a player who plays sets and get longer for one who only waits**. Pacing assumes a basic deck early and about
one rarity up every few floors; a lucky deck makes a floor faster, which is the point of the crate.

Staff must not bring the waiting back. Bouncer, cashier and bartender take chores away; none of them plays a
set. The hype always comes from the owner.

## Mixing decks from crates (Filip, 2026-11-10)

Filip, while the spec was being written: remove the star DJs and the DJ crates, and put **mixing decks** in the
crates instead, in rarities, to equip and see on the floor. It fits the set: a star DJ played *instead of* the
player, a deck makes the player's own set stronger.

- **Removed:** `Config/StarDjs`, `Services/StarDjs`, `Economy/Booking`, `Controllers/StarDjView`, `UI/DjBoard`'s
  booking list, the booked-set income multiplier, and goals that ask for a booking. The code stays on the
  `prototype` branch and in git history. The booking board in each room becomes the **crate stand**.
- **Decks:** a new `Config/Decks`, about 2–3 decks per rarity (1–2 mythic, 1 secret), 7 rarities: **basic,
  common, rare, epic, legendary, mythic, secret** (mythic and secret added with Filip the same day). The secret
  deck shows in the deck list as a dark silhouette named "???" until it is found; its odds are still shown, as
  for every rarity (content rules: crate odds are always visible). Names and looks are made up, no real brands (content rules). Every player owns one basic deck from
  the start.
- **What a deck gives** (Filip: "a bigger multiplier and more earnings overall"):
  1. **The highest multiplier a set can reach.** First numbers: basic ×4, common ×5, rare ×6, epic ×7,
     legendary ×8, mythic ×9, secret ×10. The steps above ×4 need longer combos (first numbers: 38, 52, 68, 86,
     106, 124 for ×5 to ×10), each with its own sound and a bigger reaction. Every threshold must fit inside
     one set and the top step takes a nearly clean one, so `SetChart` makes at least 140 notes per set
     (`Balance.Set`), and a spec checks that each track's chart has enough notes for the highest step. The hype after a set grows with the top step reached.
  2. **A standing income bonus** on the floor it stands on. First numbers: +0% / +5% / +10% / +20% / +35% /
     +50% / +65%. Kept
     small on purpose, so the deck's worth is mostly in sets and waiting doesn't become the best move again.
  3. **Its look and sound:** each deck has its own model at the booth and its own colour in the light show.
- **Crates stay as they are in shape** (`Config/Crates`, `Economy/Crates`, `Services/Crates`): opened at the crate
  stand for in-game cash only, never Robux; odds shown to the player; the price in seconds of the floor's
  income; a deck already owned pays back `duplicateShare`. `Types.Rarity` gets `basic`, `mythic` and `secret`; basic
  decks never drop from a crate, and mythic and secret drop only from the Gold Crate (first numbers: 0.5% and
  0.05%, taken from its common share).
- **Equip:** owned decks are listed at the crate stand (and in the B shop on a "Decks" tab). One deck is equipped
  at a time; it appears on the booth of the **current floor** in place of that floor's controller item's model,
  and visitors see it. Moving on carries the equipped deck to the new floor. Sealed floors don't need one.
- **Save schema version 5** (Filip asked for the change, so working rule 9 is met): `ownedDjs` is dropped,
  `ownedDecks: { string }` and `equippedDeck: string` are added. Older saves load with the basic deck owned and
  equipped. Nothing is published, so no real player loses a DJ.
- **Models:** blockouts from code first; real deck models are a later art step (5 looks at least, checked for
  triangle count before import).

## How it's built

Rules stay pure modules with specs; all numbers in a new `Balance.Set`; remote names in `Remotes.luau`.

| Unit | Where | What it does |
| --- | --- | --- |
| `Music/SetChart` | shared, pure | track + mix plan + seed → the set's phases, notes and filter targets, in beats |
| `Music/SetScore` | shared, pure | a list of judged hits → combo, multiplier steps, score, stars |
| `Economy/Boost` | shared, pure, changed | the hype from stars instead of perfect/good |
| `Services/Decks` | server, changed | starts a set (owner at the decks, rate limited), asks the mix for a transition, checks the result, grants hype and tips, sets the plot's attributes |
| `Controllers/Decks`, `UI/DecksUI` | client, changed | input, the note lanes, the filter and crossfader, judging against `BeatClock` |
| `Controllers/LightShow`, `Sfx`, `Effects`, `Guests` | client, changed | the club's reaction to each multiplier step and to the drop |
| `Config/Sounds` | changed | the step sounds; asset ids looked up, never invented |

- **The server stays the authority:** the client sends its judged hits with their times; the server rebuilds the
  same chart from the same seed and rejects a result with more hits than notes, hits outside a note's window
  (with `lagAllowance` and `clockSlack`, as the drop press does), or a set that wasn't started. The reward comes
  from the server's own scoring of the accepted hits.
- **The filter is audible to the owner** through the new Audio API (an `AudioFilter` on the owner's own mix), checked against the
  docs before use. Visitors don't hear it in this version (that would need the filter position streamed through the server).
- **UI** with the `roblox-ui` skill: depth stack through `Style.luau`, generated icons, the 4 screen sizes in the
  checker. Pads sit within thumb reach on a small phone.

## Not in this version

Hand-made charts per track, a score leaderboard per track, latency calibration in Settings, other players joining
a set, special abilities per deck, trading decks, note density rising with the floor.

## Testing

- Specs: `SetChart` (every note on the beat grid and inside its phase, same seed gives the same chart, every
  tagged track produces a playable chart), `SetScore` (combo steps, a miss drops one step, stars), `Boost` (hype
  replaces a weaker one), the server's result check (too many hits, hits off the chart, no set started).
- Studio: a set starts on E, the blend follows, notes sit on the beat, the filter is heard, each step's sound and
  reaction fires, the hype shows in the HUD and in the income, a visitor sees and hears it, touch layout on the
  small phone size.
- What can't be checked without Filip: whether the set is fun, whether notes feel on the beat by ear, whether
  the difficulty is right.

## Order of work (each step playtested in a Studio copy and committed)

1. `SetChart` and `SetScore` with specs.
2. Pads only: a set with warm-up, drop and peak, the UI, the server check, hype instead of the drop boost.
3. The player starts the mix; the build-up phase with the filter and the crossfader.
4. The club's reaction: step sounds, lights, guests, confetti.
5. Economy: the new `activeFactor`, prices recomputed, the door's patience paused during a set.
6. Star DJs out, decks in: `Config/Decks`, crates drop decks, equip, the deck on the booth, save schema v5.
