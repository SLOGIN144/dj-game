# Guests who stay: send ordinary guests home to make room for better ones

2026-11-17. Asked for by Filip after an agent debate on whether the game holds players with only more floors and
models (it doesn't: every agent scored that 2-4/10; the debate is summarised under "Why"). Shaped in chat the same
day. Status: **draft, waiting for Filip's OK**. Nothing is built.
Branch: `grow-a-club`. **Replaces** the rare-guest draft `2026-11-13-guest-rarity-design.md` (nothing of it was
built; what it keeps is named below). Builds on `2026-11-07-guests-and-staff-design.md`,
`2026-11-08-living-guests-design.md`, `2026-11-16-front-desk-design.md` and `2026-11-10-dj-set-design.md`.

## Decided with Filip (2026-11-17, in chat)

1. **Guests stay.** A guest who is let in no longer goes home after 240 s; they stay in the club and earn.
2. **The owner sends guests home** to make room for better and rare ones that turn up at the door.
3. **Every new floor brings better guests.** The guests of the floor below come up with you on Move On; they are now
   the weakest in the room, and you send them home as the new floor's guests arrive.
4. **No merging.** Turning several guests into one better guest was compared and dropped: odd for people, it would
   remove the choice of who goes home, and it costs much more (every guest saved, a merge screen, duplication checks).

Proposed in this spec and **not yet approved**: the fans meter, luck from DJ sets (carried over from the old draft),
the VIP line and income while away, the save change, and every number.

## Why

The debate (5 agents, 2 rounds, the vault's debate roles) agreed on three things:

- **More floors and models alone won't hold players.** Art helps the click and the first minutes; players quit at
  30-90 minutes and the next day, where art changes nothing. Real Frat Club models were uploaded on 11-07, and on
  11-10 Filip still found the game boring after 10 minutes ("waiting for money").
- **The rare thing has to stay with you.** Every big collection game today (eggs, pets, animals that sit on your plot
  and earn) lets the player keep the rare thing. The old draft's rare guest paid once and left after 240 s; it scored
  3-4/10. A kept rare guest that earns, plus income while away, scored 6-7/10, the best of everything argued.
- **Nothing brings a player back tomorrow.** The register stops filling at 10 minutes and there is no daily reason.

Filip's idea adds what the kept guests were missing: **a choice** (who goes home) and a reason every new floor feels
like a step up (better guests).

## The loop

1. Guests arrive by the elevator and queue at the front desk, as today. **E** lets the first one in.
2. While the club has room, everyone gets in. Each guest inside **earns money every second** for as long as they stay,
   which is until the owner sends them home.
3. Once the club is full, a guest only joins the queue if they **earn more than your weakest unlocked guest**.
   Everyone else walks past. So when the club is full, everyone in the queue is an upgrade. If every guest is locked,
   nobody queues until there is room.
4. Letting in a guest when the club is full **sends home your weakest unlocked guest**. The desk shows the trade
   before you press E: "Rare Promoter, Garage, $1.8/s in, Frat guest, $0.3/s out".
5. To send home someone else, open the guest list at the desk and send them home first. A **lock** on a guest keeps
   them from ever being sent home by E (a favourite, or one you are collecting).
6. A guest sent home waves and walks to the elevator. No throwing out (players are young; the tone stays friendly).
   Every guest sent home gives **fans** (below).
7. **Move On:** every guest inside comes up with you to the new floor. The floors' room never shrinks (Frat 10 at
   most, Karaoke 56), so the room has spots for all of them. They may fill it past the new floor's starting capacity
   (`guests.min`, 4 on the Garage); until the floor's equipment makes more room, the club counts as full. The new
   floor's guests earn more, so the first minutes on a new floor are a burst of swaps, one after another.

## What a guest earns

Today guests pay once at the door (`Balance.Door.feeSeconds = 8` s of income) and leave after 240 s, and nearly all
the money comes from items. Now the guests become a real part of the income; items still earn and still make room.

- **A common guest from floor N earns** `guestShare × endIncome(N) / guests.max(N)` per second: a full room of the
  floor's commons earns `guestShare` of what the finished floor earns from items. First number: `guestShare = 0.3`,
  about what the door pays today at full capacity (10 guests × 8 s fee per 240 s stay = 0.33 of the income).
- **A guest keeps the floor they came from.** A Frat guest earns Frat money on every floor. That is what makes old
  guests the weakest on a new floor.
- **Rarity multiplies it.** First numbers:

| Rarity | Chance | Earns | Looks | First floor it can come | Who (fictional roles, names checked against real people) |
| --- | --- | --- | --- | --- | --- |
| common | 80% | ×1 | as today | 1 | the 20 guests of today |
| rare | 15% | ×2 | name tag and glow in the rarity's colour | 1 | promoter, dancer, skater, local influencer |
| epic | 4% | ×5 | 1.2× size, aura | 2 | streamer, rapper, football star |
| legendary | 0.9% | ×15 | 1.6× size, stronger aura | 3 | movie star, world champion, famous DJ (made up) |
| secret | 0.1% | ×50 | 2.2× size, own accessory | 5 | alien, robot DJ, time traveller |

- The guest-earning numbers per floor with these numbers (from `Balance.Pricing` and `Config/Locations`): a common
  earns $0.3/s on floor 1, $0.9 on 2, $1.9 on 3, $4 on 4, $9 on 5, $21 on 6, $55 on 7, $149 on 8, $394 on 9 and
  $1,054 on 10. Each floor's commons earn about 2.1-3× the floor below.
- **How long a lucky find lasts:** a rare loses to the next floor's commons; an epic lasts about 2 floors; a legendary
  from floor 3 ($29/s) still beats floor 6's commons ($21/s); a secret from floor 5 ($467/s) lasts to floor 9. So a
  lucky find stays useful for a while but not forever.
- A locked rarity rolls the next one down (the rule `Config/Crates` already uses). **The second guest of a new save is
  always rare**, so every player meets the hook in the first minute.
- `secret` is new in `Types.Rarity` (today: common, rare, epic, legendary). Crate odds tables don't list it; the
  config spec accepts that.
- The roll is free and automatic, on the server. **Never Robux, never a way to buy a roll** (GDD: no paid random
  items). The odds are shown in the guest list.

## Luck

- **From DJ sets** (kept from the old draft): while a set's hype lasts, the chance of every rarity above common is
  multiplied, taken from common: 1 star ×1.25, 2 stars ×1.5, 3 stars ×2.5. A good set is the way to hunt a legendary,
  not only more cash. The HUD shows the luck beside the hype.
- **Fans** (proposed, replaces the old draft's bad-luck protection): every guest sent home gives fans (common 1, rare
  3, epic 8, legendary 20, secret 50). When the meter reaches 25, the next guest at the door is **at least rare**
  ("Fan favourite!"); every 4th time it fills, at least **epic** (floor locks still apply: on the Frat Club an epic
  rolls down to rare). The meter sits on the front desk panel. Sending a guest home costs a place in the club but
  always gives something back.

## Seeing who is special

- A rare or better guest is announced when they join the queue: a sound and a line in the rarity's colour.
  Legendary and secret are announced to the whole server, so others can ride the elevator to see them.
- Rare and better guests have **more patience** at the door (first number 90 s instead of 40), so the owner can come
  from the decks. While the owner plays a set the queue already waits (`Door.hold`).
- **Size is what makes rare look rare.** A gold glow on an ordinary guest isn't enough at thumbnail size (the
  market agent's test: rare tiers must look far better than commons). Epic and up are bigger and have an aura. The
  map checker confirms a 2.2× guest fits through the room's paths and seats (a too-big guest dances, doesn't sit).
- Every guest shows a small tag on hover or tap: rarity, home floor, $/s.
- On a phone (15 guests drawn), the rarest guests are drawn first.
- Visitors see the owner's guests on the top floor, with the same tags.

## While you're away (proposed)

The debate's cheapest fix for "nothing brings a player back tomorrow". It is here because the VIP line uses the guests.

- Every save writes `awayAt` (server `os.time()`, never the client's clock).
- On join: up to **8 hours** away count. The club earns **3%** of its income per second while away (first numbers),
  about 15 minutes of play for 8 hours. It goes into the register, past its 10-minute cap.
- **The VIP line:** one door roll for every 20 minutes away (24 in 8 hours), at the floor's odds without luck. Rare and
  better results are kept, the best 3, and they wait at the desk with no patience timer until the owner lets them in
  or sends them away.
- A **Welcome back** card says what happened: "While you were away: $4.2K, 2 guests in the VIP line". One pop-up, not
  more (vault: "Retention and Return Hooks").
- Pay after saving the claim (mark, save, then pay), so a crash can't pay twice.

## The wait inside a floor

The debate's last open point: each item takes 1.15× longer to save for than the one before
(`Balance.Pricing.timeGrowth`), so the last item of floor 10 takes about 15.6 minutes. Guests coming to the door are
what fills those minutes now, but the numbers are checked, not hoped:

- `timeGrowth` from 1.15 to **1.08** (first number).
- A pure **pacing simulator** plays a typical player (buys the next item as soon as it can, lets in every upgrade,
  plays a set whenever the hype runs out) and measures, per floor: the minutes to finish it, and **the longest gap with
  nothing to do** (no item affordable and no better guest at the door).
- The targets: every floor within ±15% of its minutes in `Balance.Pricing`, and no gap longer than **2 minutes**.
  `activeFactor`, `guestShare` and `timeGrowth` are retuned until they are met. Kept guests earn more than the
  average guest (you keep the best of many), so the old draft's trick (lower the base fee until the mean fee is the
  same) doesn't work here; only the simulator can say.

## Staff

- The **bouncer** keeps letting guests in while there is room. They **never send anyone home**: who goes stays the
  owner's choice.
- Staff stay with the sealed floor (as today, `Services/Progression`); the guests come up.

## What changes in the code

| Part | Change |
| --- | --- |
| `Config/Guests` (or a new `Config/GuestRarity`) | rarities: odds, earnings, size, colour, patience, first floor, roles |
| `Config/Balance` | `Guests.guestShare`, fans, away numbers; `Door.staySeconds` and `Door.feeSeconds` go; `Pricing.timeGrowth` |
| `Types.Rarity` | adds `secret` |
| `Economy/GuestRoll` (new, pure) | rolls a guest: rarity from odds × luck × floor locks × fans, seeded on the server |
| `Economy/GuestIncome` (new, pure) | what a guest earns; a room's total |
| `Economy/Door` | guests carry home floor, rarity and look; no leaving time; patience by rarity; only upgrades queue when full; `checkIn` sends home the weakest unlocked guest when full; `sendHome`; `lock` |
| `Economy/Income` | the total adds the guests' income |
| `Services/Door` | the roll, announcements, send home, lock, fans, the VIP line; remotes through `Guard` |
| `Services/Progression` | guests come up on Move On instead of being dropped |
| `Data/SaveSchema` | version 5 (below) |
| `World/GuestRigs`, `Controllers/Guests` | scale, aura, tag; a guest's look comes from the saved guest, not the id order |
| `UI/FrontDeskHud` | the trade preview, the fans meter, a guest list with send home and lock, the odds |
| new `UI/WelcomeBack` | the away card |
| `Remotes.luau` | `SendHome`, `LockGuest` |

## Save: version 5 (needs Filip's OK, working rule 9)

- `guests`: the guests inside, each `{ floor, rarity, look, role, locked }` as small numbers. At most 56 (floor 10's
  room), so it stays small.
- `fans`, `fanFills`, `awayAt`, `vipLine` (up to 3 guests).
- From version 4: no guests saved, so the club starts with an empty room on the saved floor, as it does today.

## Safety (vault: "fwjelaa-secure-remotes", `Services/Guard`)

- Only the owner can let in, send home or lock; the guest must be in their club; rate limits at 1.5-2× honest use.
- The server decides every roll and every number; the client only asks.
- `RemoteFuzz` covers the two new remotes.

## Order of work

Each step playtested in Studio and committed.

1. **The rules, pure, with specs:** `GuestRoll`, `GuestIncome`, the new `Door`, the pacing simulator. Retune until the
   simulator's targets are met. `tools/check.sh` passes.
2. **Server and save:** rolls, send home, lock, guests riding up on Move On, announcements; save version 5 (after
   Filip's OK).
3. **What you see:** tags, size, aura, the trade preview, the guest list, visitors' view, the phone budget.
4. **Luck:** from DJ sets, and the fans meter.
5. **While you're away:** away income, the VIP line, the Welcome back card.
6. **The test that decides:** 6-8 players who have never seen the game play floors 1-3 (two floors have real art).
   Half get rarity switched off (`Balance.Guests.rarityOn = false`; guests still stay and still get better per floor).
   Watch whether they stop at "waiting for money", and whether they come back the next day.
7. Only then: the art for floors 3-10, the secret guests' accessories, outfits per floor.

## Testing

- **Specs:** the odds add up to 100; a locked rarity rolls down; the second guest of a new save is rare; luck only
  moves chance away from common; fans give at least rare and every 4th fill at least epic; when full, only upgrades
  join the queue; E sends home the weakest unlocked guest and never a locked one; guests come up on Move On and fit;
  a guest earns the same on every floor; away income is capped at 8 hours and ignores a clock that went backwards;
  the save migrates from 4 to 5; the pacing simulator's targets.
- **Studio (through the MCP, in a test copy):** a full club and a better guest at the door; the trade preview;
  sending home by E and from the list; a legendary announced to a second client; Move On with 10 guests; a 2.2× guest
  walking the room's paths; a rejoin after a faked 3 hours away; frame time with 40 guests and auras.
- **Only Filip and real players can check:** whether sending guests home feels good or like a chore, whether the
  first rare guest feels like an event, and whether the Welcome back card makes you want to play.

## Not in this spec (each its own decision)

- **A guest book** (a page for every special guest ever had, with bonuses): the old draft's idea. The guests you keep
  are the collection for now; a book comes back if players run out of things to chase.
- **Mutations** (gold, neon, diamond guests): later, if the rarities are not enough.
- **Outfits per floor**: first pass, a guest's home floor shows on its tag; later, each group of floors gets its own
  free Roblox catalog outfits (Frat in hoodies, the top floors dressed up).
- **Playing together:** the debate found no path with a reason to play with friends. Ideas for later: a bonus for
  visiting a friend's club, or lending a guest to a friend's party.
- **Rebirth / world tour:** only matters to players who finish floor 10; before floors 11-20.

## Open questions for Filip

1. Do you OK the fans meter, the luck from DJ sets, and income while away with the VIP line?
2. Save version 5: OK?
3. Five rarities with `secret`, or stay with the four the crates use?
4. The VIP event (a VIP who must be greeted): keep it beside the rare guests, or turn it into a rare guest at the door?
5. Should E always send home the weakest guest when the club is full (quick), or should the game ask you every time
   who goes (slower, more choice)? Proposed: the weakest, with locks and the guest list for a different choice.
