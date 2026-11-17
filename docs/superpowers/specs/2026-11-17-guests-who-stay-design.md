# Guests who stay: send guests home to make room for better ones

2026-11-17. Asked for by Filip after an agent debate on whether the game holds players with only more floors and
models (it doesn't: every agent scored that 2-4/10; the debate is summarised under "Why"). Shaped in chat the same
day. Status: **design approved by Filip on 2026-11-17** with the answers below; the numbers are first numbers for
the pacing simulator and the playtest. Nothing is built.
Branch: `grow-a-club`. **Replaces** the rare-guest draft `2026-11-13-guest-rarity-design.md` (nothing of it was
built; what it keeps is named below). Builds on `2026-11-07-guests-and-staff-design.md`,
`2026-11-08-living-guests-design.md`, `2026-11-16-front-desk-design.md` and `2026-11-10-dj-set-design.md`.

## Decided with Filip (2026-11-17, in chat)

1. **Guests stay.** A guest who is let in no longer goes home after 240 s; they stay in the club and earn every second.
2. **Every guest lines up, the owner decides.** Common guests keep coming to the door even when the club is full of
   good guests. The owner chooses whether to let each one in or not.
3. **Letting someone in when the club is full means choosing who goes home.** E never picks for you: it opens a
   choice of which of your guests to send home (or to turn the newcomer away).
4. **A guest list** at the front desk shows every guest inside.
5. **Every new floor brings better guests.** The guests of the floor below come up with you on Move On; they are now
   the weakest in the room, and you send them home as the new floor's guests arrive.
6. **Lucky finds last a while:** a legendary from a lower floor still beats the commons of the next few floors.
7. **The rarer the guest, the crazier they look.** Rare guests and up are designed in Blender, with things spinning
   around them, more and wilder the rarer they are.
8. **The second guest of a new save is always rare.**
9. **Five rarities at launch** (common, rare, epic, legendary, secret); more can come in updates, so a rarity is one
   config entry.
10. **Income while away and a VIP line** for rare guests who came while you were gone: yes.
11. **Luck from DJ sets:** yes.
12. **Saving the guests you have:** yes (save version 5).
13. **The VIP event is removed** from the game.
14. **No fans meter** for now; it is an idea for an update.
15. **No merging** guests into a better one (compared and dropped: odd for people, it would remove the choice of who
    goes home, and it costs much more).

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

1. Guests arrive by the elevator and queue at the front desk, as today. Every guest, common or rare, lines up.
2. While the club has room, **E** lets the first guest in, as today. Each guest inside **earns money every second**
   for as long as they stay, which is until the owner sends them home.
3. When the club is full, **E opens the make-room panel** instead:
   - at the top, the newcomer: rarity, home floor, $/s;
   - below, your guests, weakest first, each with their $/s and a **Send home** button; the weakest is highlighted, so
     a quick swap is one more click;
   - **Turn away** sends the newcomer off instead.
   Sending someone home lets the newcomer in, in their place.
4. **Rare and better guests go to the front of the line.** If the line is full, the common guest at its back leaves
   to make space. A rare guest is never stuck behind commons.
5. While the club is full, guests arrive more slowly (first number: one every 15 s instead of 6), so the line doesn't
   churn with guests giving up. Guests who are never let in leave when their patience runs out, as today.
6. A guest sent home waves and walks to the elevator. No throwing out (players are young; the tone stays friendly).
7. **The guest list** (a button on the front desk panel) shows every guest inside with rarity, home floor and $/s, and
   can send any of them home at any time, not only when someone is waiting.
8. **Move On:** every guest inside comes up with you to the new floor. The floors' room never shrinks (Frat 10 at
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

| Rarity | Chance | Earns | First floor it can come | Who (fictional roles, names checked against real people) |
| --- | --- | --- | --- | --- |
| common | 80% | ×1 | 1 | the 20 guests of today |
| rare | 15% | ×2 | 1 | promoter, dancer, skater, local influencer |
| epic | 4% | ×5 | 2 | streamer, rapper, football star |
| legendary | 0.9% | ×15 | 3 | movie star, world champion, famous DJ (made up) |
| secret | 0.1% | ×50 | 5 | alien, robot DJ, time traveller |

- What a common earns per floor with these numbers (from `Balance.Pricing` and `Config/Locations`): $0.3/s on floor 1,
  $0.9 on 2, $1.9 on 3, $4 on 4, $9 on 5, $21 on 6, $55 on 7, $149 on 8, $394 on 9 and $1,054 on 10. Each floor's
  commons earn about 2.1-3× the floor below.
- **How long a lucky find lasts:** a rare loses to the next floor's commons; an epic lasts about 2 floors; a legendary
  from floor 3 ($29/s) still beats floor 6's commons ($21/s); a secret from floor 5 ($467/s) lasts to floor 9. So a
  lucky find stays useful for a while but not forever.
- A locked rarity rolls the next one down (the rule `Config/Crates` already uses). **The second guest of a new save is
  always rare**, so every player meets the hook in the first minute.
- `secret` is new in `Types.Rarity` (today: common, rare, epic, legendary). Crate odds tables don't list it; the
  config spec accepts that. A rarity is one entry in the rarity table, so an update can add more.
- The roll is free and automatic, on the server. **Never Robux, never a way to buy a roll** (GDD: no paid random
  items). The odds are shown in the guest list.
- No bad-luck protection at launch. The pacing simulator reports how long the unluckiest 10% of players wait for
  their first epic and first legendary; if that is too long, the fans meter (under "Later") is the first fix.

## Luck from DJ sets

Kept from the old draft: while a set's hype lasts, the chance of every rarity above common is multiplied, taken from
common: 1 star ×1.25, 2 stars ×1.5, 3 stars ×2.5. A good set is the way to hunt a legendary, not only more cash.
The HUD shows the luck beside the hype.

## Seeing who is special

- A rare or better guest is announced when they join the line: a sound and a line in the rarity's colour.
  Legendary and secret are announced to the whole server, so others can ride the elevator to see them.
- Rare and better guests have **more patience** at the door (first number 90 s instead of 40), so the owner can come
  from the decks. While the owner plays a set the line already waits (`Door.hold`).
- Every guest shows a small tag on hover or tap: rarity, home floor, $/s.
- On a phone (15 guests drawn), the rarest guests are drawn first.
- Visitors see the owner's guests on the top floor, with the same tags.

### The looks: the rarer, the crazier (Blender)

Common guests stay today's 20 R15 looks. Every rare-and-up **role** in the table above gets its own look, modelled in
Blender (`fwjelaa-blender-modeling` skill, every step), on today's R15 rigs so they still walk, sit and dance with the
same animations: 4 rare, 3 epic, 3 legendary and 3 secret looks, **13 in all**.

The table is a first idea for the art step, not a decision; each look is shown to Filip as a render before upload.

| Rarity | Size | What they wear | What spins around them |
| --- | --- | --- | --- |
| rare | 1× | one standout piece (jacket, headphones, cap) | a small ring of 3 music notes |
| epic | 1.2× | a costume (top, shoes, a prop in hand) | a ring of lights, and notes going the other way |
| legendary | 1.6× | a full outfit with a glowing part | two rings and a trail of sparkles |
| secret | 2.2× | a whole special character (alien head, robot DJ, time traveller gear) | big orbiting objects of their own (a mini UFO, records, clocks) |

- **Built as accessories and orbit parts,** not new bodies: the costume pieces attach to the rig's attachment points;
  the spinning things are separate small meshes that the client spins in a circle around the guest.
- **Triangle budget per guest** (first numbers, checked before import): rare 2k, epic 4k, legendary 6k, secret 10k, no
  mesh over 10k (vault: aim 6-10k per mesh, Roblox's limit is 20k).
- **The spinning runs on the client only,** pooled, only for guests on screen and near the camera, slower and fewer
  with low graphics or on a phone (vault scripting rules: an idle gate on every per-frame loop).
- **Until a role's model exists,** the guest uses today's look with its size, a name tag in the rarity's colour and
  plain spinning notes, so code never waits for art.
- The map checker confirms a 2.2× guest fits the room's paths and seats (a too-big guest dances and doesn't sit).
- No real brands, no real people's faces or outfits (content rules). Asset ids are looked up, never invented.

## While you're away

- Every save writes `awayAt` (server `os.time()`, never the client's clock).
- On join: up to **8 hours** away count. The club earns **3%** of its income per second while away (first numbers),
  about 15 minutes of play for 8 hours. It goes into the register, past its 10-minute cap.
- **The VIP line:** one door roll for every 20 minutes away (24 in 8 hours), at the floor's odds without luck. Rare and
  better results are kept, the best 3, and they wait at the front of the line with no patience timer until the owner
  lets them in (choosing who goes home, as always) or turns them away.
- A **Welcome back** card says what happened: "While you were away: $4.2K, 2 guests in the VIP line". One pop-up, not
  more (vault: "Retention and Return Hooks").
- Pay after saving the claim (mark, save, then pay), so a crash can't pay twice.

## The wait inside a floor

The debate's last open point: each item takes 1.15× longer to save for than the one before
(`Balance.Pricing.timeGrowth`), so the last item of floor 10 takes about 15.6 minutes. Guests coming to the door are
what fills those minutes now, but the numbers are checked, not hoped:

- `timeGrowth` from 1.15 to **1.08** (first number).
- A pure **pacing simulator** plays a typical player (buys the next item as soon as it can, lets in a guest when they
  earn more than its weakest, plays a set whenever the hype runs out) and measures, per floor: the minutes to finish
  it, **the longest gap with nothing to do** (no item affordable and no better guest at the door), and how long the
  unluckiest 10% wait for their first epic and legendary.
- The targets: every floor within ±15% of its minutes in `Balance.Pricing`, and no gap longer than **2 minutes**.
  `activeFactor`, `guestShare` and `timeGrowth` are retuned until they are met. Kept guests earn more than the
  average guest (you keep the best of many), so the old draft's trick (lower the base fee until the mean fee is the
  same) doesn't work here; only the simulator can say.

## Staff

- The **bouncer** lets guests in while there is room. They **never send anyone home**: who goes is the owner's choice.
  When the club is full, the line waits for the owner.
- The **host** is removed with the VIP event: greeting VIPs was its only job (`Config/Staff`, `Services/Staff`,
  `UI/Shop`).
- Staff stay with the sealed floor (as today, `Services/Progression`); the guests come up.

## Removing the VIP event

Filip's call (2026-11-17). Removing the host and the two new goal texts follow from it and are proposed, not asked
yet. What goes: the `vip` event in `Services/Events` (`greetVip`), `Balance.Events.vip`,
`Figures.vip`, the VIP lines in `UI/Hud`, the host (above), and the VIP specs in `tests/Staff.spec` and
`tests/Config.spec`. The two VIP goals change to the new guests: `gym_vip` "Greet a VIP" becomes "Let in an epic
guest", `warehouse_vips` "Greet 3 VIPs" becomes "Let in a legendary guest" (host lines rewritten to match). The blown
speaker and the photographer stay.

## What changes in the code

| Part | Change |
| --- | --- |
| `Config/Guests` (or a new `Config/GuestRarity`) | rarities: odds, earnings, size, colour, patience, first floor, roles, look per role |
| `Config/Balance` | `Guests.guestShare`, the slower arrivals when full, away numbers; `Door.staySeconds`, `Door.feeSeconds` and `Events.vip` go; `Pricing.timeGrowth` |
| `Types.Rarity` | adds `secret` |
| `Economy/GuestRoll` (new, pure) | rolls a guest: rarity from odds × luck × floor locks, seeded on the server |
| `Economy/GuestIncome` (new, pure) | what a guest earns; a room's total |
| `Economy/Door` | guests carry home floor, rarity, role and look; no leaving time; patience by rarity; rare guests to the front; slower arrivals when full; `checkIn` when there's room; `swap(newcomer, sendHomeId)`; `turnAway`; `sendHome` |
| `Economy/Income` | the total adds the guests' income |
| `Services/Door` | the roll, announcements, the make-room choice, send home, turn away, the VIP line; remotes through `Guard` |
| `Services/Progression` | guests come up on Move On instead of being dropped |
| `Services/Events`, `Services/Staff`, `Config/Staff`, `Config/Goals`, `World/Figures`, `UI/Hud`, `UI/Shop` | the VIP event and the host removed; two goals changed |
| `Data/SaveSchema` | version 5 (below) |
| `World/GuestRigs`, `Controllers/Guests` | size, the role's look, the spinning parts, the tag; a guest's look comes from the saved guest, not the id order |
| `UI/FrontDeskHud` | the make-room panel, the guest list, the odds |
| new `UI/WelcomeBack` | the away card |
| `Remotes.luau` | `MakeRoom` (send home this guest for the newcomer, or turn them away), `SendHome` |
| `art/models/guests/` (new) | the 13 Blender looks, one GLB per role |

## Save: version 5 (Filip's OK, 2026-11-17)

- `guests`: the guests inside, each `{ floor, rarity, role, look }` as small numbers. At most 56 (floor 10's room), so
  it stays small.
- `awayAt`, `vipLine` (up to 3 guests).
- From version 4: no guests saved, so the club starts with an empty room on the saved floor, as it does today.

## Safety (vault: "fwjelaa-secure-remotes", `Services/Guard`)

- Only the owner can let in, send home or turn away; the guest must be in their club or at its front of the line;
  rate limits at 1.5-2× honest use.
- The server decides every roll and every number; the client only asks.
- `RemoteFuzz` covers the two new remotes.

## Order of work

Each step playtested in Studio and committed.

1. **The rules, pure, with specs:** `GuestRoll`, `GuestIncome`, the new `Door`, the pacing simulator. Retune until the
   simulator's targets are met. `tools/check.sh` passes.
2. **Server and save:** rolls, the make-room choice, send home, turn away, guests riding up on Move On,
   announcements, save version 5. The VIP event and the host removed, the two goals changed.
3. **What you see, first pass:** sizes, name tags, plain spinning notes, the make-room panel, the guest list,
   visitors' view, the phone budget.
4. **Luck from DJ sets.**
5. **While you're away:** away income, the VIP line, the Welcome back card.
6. **The test that decides:** 6-8 players who have never seen the game play floors 1-3 (two floors have real art).
   Half get rarity switched off (`Balance.Guests.rarityOn = false`; guests still stay and still get better per floor).
   Watch whether they stop at "waiting for money", and whether they come back the next day.
7. **The 13 guest looks in Blender**, rare first (a rare guest is seen in the first minute), then the art for floors
   3-10 and outfits per floor.

## Testing

- **Specs:** the odds add up to 100; a locked rarity rolls down; the second guest of a new save is rare; luck only
  moves chance away from common; commons still line up when the club is full; a rare guest goes to the front and
  pushes out the last common of a full line; letting in when full needs a chosen guest to send home, and never sends
  one home by itself; turning away lets nobody in; guests come up on Move On and fit; a guest earns the same on every
  floor; away income is capped at 8 hours and ignores a clock that went backwards; the save migrates from 4 to 5; no
  VIP event or host is left in the config; the pacing simulator's targets.
- **Studio (through the MCP, in a test copy):** a full club and a guest at the door; the make-room panel by keyboard,
  mouse and touch; sending home from the list; a legendary announced to a second client; Move On with 10 guests; a
  2.2× guest walking the room's paths; a rejoin after a faked 3 hours away; frame time with 40 guests and spinning
  parts.
- **Only Filip and real players can check:** whether choosing who goes home feels good or like a chore, whether the
  first rare guest feels like an event, whether the looks are crazy enough, and whether the Welcome back card makes
  you want to play.

## Later (not in this spec)

- **A fans meter:** every guest sent home gives fans, and a full meter guarantees a rare guest. Filip is 50-50; it
  waits for an update, or comes first if the simulator shows unlucky players waiting too long.
- **More rarities** in updates (one config entry each, plus their looks).
- **A guest book** (a page for every special guest ever had, with bonuses): the old draft's idea.
- **Mutations** (gold, neon, diamond guests).
- **Outfits per floor**: first pass, a guest's home floor shows on its tag; later, each group of floors gets its own
  free Roblox catalog outfits (Frat in hoodies, the top floors dressed up).
- **Playing together:** the debate found no path with a reason to play with friends. Ideas: a bonus for visiting a
  friend's club, or lending a guest to a friend's party.
- **Rebirth / world tour:** only matters to players who finish floor 10; before floors 11-20.
- **A new job for a host** (for example, rare guests wait longer), if staff feel thin without one.
