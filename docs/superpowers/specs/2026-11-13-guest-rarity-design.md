# Rare guests: the reason to keep grinding

> **Replaced on 2026-11-17 by `2026-11-17-guests-who-stay-design.md`** (guests stay and earn, the owner sends them
> home to make room, better guests per floor). Nothing of this draft was built; the new spec names what it keeps.

2026-11-13. Asked for by Filip ("a hook that makes players want to grind"), shaped in the Claude app on 2026-11-11
after looking at what Grow a Garden, Steal a Brainrot and the pet simulators do. Status: **draft, waiting for
Filip's OK**. Nothing is built.
Branch: `grow-a-club`. Builds on `2026-11-07-guests-and-staff-design.md` and `2026-11-08-living-guests-design.md`
(the door rules stay), and on `2026-11-10-dj-set-design.md` (the stars of a set).

## Why

The loop today is build → Move On → DJ for hype. It is fun but you can see all of it in one session: every guest
is worth the same and nothing surprising ever walks in. The games that hold players add a **random reward with
rarity** on top of the tycoon loop ("one more rare drop"), and a collection that takes weeks to fill.
Here the random reward is already in the game and walks in by the elevator: **the guest**.

On 2026-11-10 Filip chose the hype multiplier over "guests with character" as the DJ set's direction. This does
not replace that: the set stays as it is, and its stars now also raise the chance of a rare guest.

## Rarity

Every guest who joins the queue gets a rarity, rolled on the server (`Economy/Door`, pure, from the guest's number
and the plot's seed). It sets the entry fee as a multiple of the normal fee.

| Rarity | Chance | Fee | Who (fictional, names to check against real people) |
| --- | --- | --- | --- |
| common | 80% | ×1 | the 20 guests of today |
| rare | 15% | ×4 | local influencer, promoter, dancer |
| epic | 4% | ×15 | rapper, footballer, streamer |
| legendary | 0.9% | ×60 | world-famous DJ, film star, billionaire |
| secret | 0.1% | ×300 | alien, robot DJ, time traveller |

- `secret` is new in `Types.Rarity` (today: common, rare, epic, legendary).
- **The floor's pace must not change.** The average fee with these odds is ×2.84 of today's, so `Balance.Door.feeSeconds`
  drops from 8 to about 2.8 and a spec checks that the mean fee stays where it was. Same idea as `activeFactor`.
- At the door's pace (a guest every 6 s while there is room, 240 s stay) floor 1 lets in about 150 guests an hour:
  the first rare guest inside 2 minutes. At that pace an epic would come about every 10 minutes and a legendary
  about every 45; later floors hold more guests, so they come faster there. A new player must meet a rare guest
  before floor 1 is finished, or the hook is never seen.
- **Locked by floor**, so there is always a layer the player hasn't seen: epic from floor 3, legendary from floor 5,
  secret from floor 8. A locked rarity rolls the next one down (the rule `Config/Crates` already uses).
- **Bad-luck protection:** after 200 guests without an epic or better, the next one is at least epic.
- The roll is free and automatic. **Never Robux, never a way to buy a roll** (GDD: no paid random items).

## The DJ set makes luck

For as long as a set's hype lasts, the chance of every rarity above common is multiplied, taken from common:

| Stars | Luck |
| --- | --- |
| none | ×1 |
| 1 | ×1.25 |
| 2 | ×1.5 |
| 3 | ×2.5 |

This is what ties the DJ part to the grind: a good set is the way to hunt a legendary, not only more cash. The
HUD shows the luck beside the hype. Luck earns more at the door, so `activeFactor` is recomputed with it.

## You can see who is special

- A rare or better guest is announced when they join the queue (a sound and a line in the rarity's colour) and
  wears a name tag and a glow in that colour. Legendary and secret are announced to the whole server.
- A special guest who gives up waiting is a real loss, so the door matters more. The bouncer lets them in like
  anyone else.
- **Looks are not decided.** First pass: today's 20 rigs with the tag and glow. Own looks for each special guest
  are an art step of its own; ids are looked up, never invented.

## Guest book

A book of every special guest (first numbers: 6 rare, 5 epic, 4 legendary, 3 secret). Letting one in for the first
time fills their page. A full rarity pays a small permanent bonus to all income (first numbers: +2 / +4 / +8 /
+15%). It is kept across Move On. **Needs Filip's OK: the next save schema version** adds `guestBook`.

## Mutations (later step)

Rolled separately on every guest, multiplying the fee again: Gold 5% ×2, Neon 1% ×5, Diamond 0.2% ×10 (not "VIP":
the VIP event has that name). A Diamond secret guest is 1 in 500,000. With mutations the mean fee is ×3.15, so the
base fee is lowered once more.

## Open questions for Filip

1. Five rarities, or stay with the four the crates use?
2. The VIP event: keep it beside the special guests, or turn the VIP into one of them?
3. Should special guests stay longer or tip more, or is the fee enough?
4. The floors that unlock epic, legendary and secret.

## Not in this spec (each its own decision)

The other things the research turned up, most already open in the GDD:

- **Offline earnings with a cap:** the register already holds 10 minutes of income; filling it for hours while
  away is the return hook (GDD open question).
- **Rebirth:** a new club in a new city with a permanent multiplier and new guests (GDD: the world tour).
- **Other players:** DJ battles between the towers of a server, or winning over a neighbour's special guest.
- **Limited events:** themed weekends with guests who only come then.

## Order of work

1. Rarity in `Economy/Door` with the fee, the floor locks, bad-luck protection and the lowered base fee. Specs.
2. Showing it: the announcement, the name tag and glow, on the owner's and a visitor's screen.
3. Luck from the DJ set.
4. The guest book and its save.
5. Mutations.

## Testing

- Specs: the odds add up to 100, the mean fee equals today's, a locked rarity rolls down, bad-luck protection,
  luck moves chance from common only, the guest book's save migration.
- Studio: a rare guest is announced and pays more, a visitor sees the same guest, luck shows after a 3-star set,
  a page fills once.
- Only Filip can check: whether the first rare guest comes soon enough and feels like an event.
