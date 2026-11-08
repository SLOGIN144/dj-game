# Living guests

2026-11-08. Asked for by Filip, shaped in chat the same day. Status: **draft, waiting for Filip's OK**.
Branch: `grow-a-club`. Builds on `2026-11-07-guests-and-staff-design.md` (the door rules stay as they are).

## Why

The door already works in code: guests queue, the owner lets them in with E, they pay and count for goals. But in
Filip's playtest the money went up and **the dance floor stayed empty**. And even when they show, guests are block
figures that slide into place. Filip wants people you believe in: real Roblox characters who walk, dance and react.

## Filip's answers (2026-11-08)

- Wanted: real Roblox characters, walking through the room, dance animations, and fixing the empty dance floor.
- Animations: Roblox's own default ones first (dance, walk, idle), our own later as a separate step.
- At most about 40 guests drawn on PC and 15 on a phone (the existing `Balance.Guests` budget).
- Besides dancing: wish bubbles (exist, move them onto the new characters), guests who wait too long leave visibly
  angry, guests sit down now and then and drink soda. **The owner can hand out soda himself when there's no
  bartender**; a bartender does it for him. Soda, juice and water only (content rules: no alcohol).
- Order: the bug first, then characters and walking, then dancing, then angry guests, then sitting and soda.
- **The room's equipment sets how many guests fit** (Filip, after the bug fix). Done 2026-11-08: each item makes
  room by its slot's weight (`Balance.Door.room`: dance floor 4, seats 3, booth, speakers and counter 2, lights and
  decor 1, register and controller 0), filling the floor's `guests` range from `Config/Locations` (the frat club
  now 3 to 10). The shop shows "+N guests" per item, the HUD "Guests 3/4" beside the income.

## Outfits (proposed 2026-11-08, waiting for Filip's OK)

Filip chose Roblox catalog items over generated avatars (most Roblox games dress NPCs this way, and they look like
the players). Only **free items made by Roblox** (creator "Roblox", price 0), read from the catalog API
(`catalog.roblox.com/v2/search/items/details?CreatorName=Roblox&MaxPrice=0`) on 2026-11-08. Classic shirts and
pants plus one hair each, because they're the lightest (17 parts a guest); layered clothing is left out. Shirts
with the Roblox logo are left out (content rules: no real brands). A test lineup of 8 loaded in 2 s:
`docs/renders/2026-11-08-guest-lineup.jpg`.

- **Hair (26):** 9243992729 Short and Sleek Black, 6993758617 Short and Sleek Brown, 9244021842 Side Part Black,
  7193386173 Side Part Blonde, 7193442167 Pony Tail Black, 9244095135 Pony Tail Blonde, 7193444640 Pony Tail Red,
  9174355709 Sideswept Dreads Black, 7193448258 Wavy Middle Part Brown, 7193445686 Wavy Middle Part Blonde,
  3814476174 Colorful Braids, 6993754725 Straight Bangs Black, 7193449810 Straight Bangs Brown, 9174354743 Top Knot
  Black, 9244038785 Surfer Red, 9174353649 Surfer Black, 7193450455 Curly Afro Black, 7193405096 Curly Fade Black,
  9244010432 Curly Fade Brown, 7193454569 Braided Hair Black, 9244148336 Braided Hair Blonde, 7193452166 Short Curls
  Black, 451221329 True Blue Hair, 451220849 Lavender Updo, 3814474927 Cool Side Shave, 7193401217 Short Fringe Black.
- **Shirts (11):** 398633584 Denim Jacket with White Hoodie, 144076358 Blue and Black Motorcycle Shirt, 382538059
  Green Jersey, 398634295 Pastel Starburst Top with Gray Jacket, 398635081 Blue Plaid Shirt, 4047886060 Purple and
  Teal Top, 4047884939 My Favorite Pizza Shirt, 4047884046 Guitar Tee with Black Jacket, 382537702 Teal Shirt,
  144076436 Grey Striped Shirt with Denim Jacket, 382537085 I <3 Pizza Shirt.
- **Pants (8):** 398633812 Black Jeans with White Shoes, 398635338 Ripped Skater Pants, 398634487 Beautiful You
  Jeans, 144076760 Dark Green Jeans, 382538503 Black Jeans with Sneakers, 382537569 Black Jeans, 382537950 Jean
  Shorts with White Shoes, 382537806 Jean Shorts.
- Skin tones: the five the block figures use now.
- **More variety (Filip, 2026-11-08: "more different guests").** All 68 free Roblox hairstyles instead of 26, 8
  skin tones, Orange Shades, Stylish Aviators (376527500, 376526673) or the Jade Necklace (376527115) on about a
  third, and body proportions from `HumanoidDescription` (HeightScale 0.9–1.05, WidthScale and DepthScale 0.8–1,
  HeadScale 0.95–1, BodyTypeScale 0–0.3, ProportionScale 0–1). Tested with 10 guests:
  `docs/renders/2026-11-08-guest-variety.jpg`. Left out: the free "Base Body" bundles (anime style with dynamic heads
  and layered clothes, they'd stand out and cost more on a phone), the flag fedoras and a branded top hat. Shirts
  still repeat: Roblox has only 11 free classic shirts and 8 pants.
- **20 guests (Filip, 2026-11-08: "more varied, 20 models").** `Config/Guests` has 20 whole looks, no hair or shirt
  twice: 11 wear the free Roblox shirts, 9 wear the club's own shirts drawn by `tools/clothing/shirts.ps1`
  (`art/clothing`), uploaded to Filip's account as decals and used by their image id (uploading an image is
  free; only selling clothing on the Marketplace costs Robux). `World/GuestRigs` builds all 20 when the server
  starts into ReplicatedStorage.GuestRigs, all in well under a second here: `docs/renders/2026-11-08-twenty-guests.jpg`.

## How it's built (from the vault's rules)

- **The server owns the truth, every client draws it** (vault: NPC AI and Behaviour, Client-Server Model). The door
  rules stay in `Economy/Door` and `Services/Door`; no guest is a server Humanoid, so the server stays cheap and
  nothing can be pushed around by an exploiter. Each client builds the same guests from the same seeds.
- **Characters:** the server builds a small set of outfit templates once at start (R15, from `HumanoidDescription`s
  in a new `Config/Guests`) and puts them in ReplicatedStorage; clients clone them. Every rig is anchored and moved
  with `BulkMoveTo`; an `Animator` plays the clips on the client. Clothing and hair asset ids are looked up in the
  Creator Store and written down with their source; none are invented.
- **Walking without PathfindingService** (vault: movement without pathfinding): each floor's layout gets fixed
  walk points: elevator → queue → dance spot / seat → back to the elevator. Rooms are open and their furniture is
  known, so straight segments between points are enough, and cheaper.
- **What the client needs to know:** today the server only publishes counts (`Queue`, `Guests`). Walking needs to
  know *which* guest went where, so the plot also gets counters the client can diff: `LetIn` (a guest walked from
  the queue to the floor) and `WalkedOut` (a guest gave up waiting). A count dropping without either means a guest
  finished the night and goes home.
- **Budget:** nearest first within `Balance.Guests`; guests past the budget still count, they're just not drawn.
  Animation LOD (vault: Animation LOD) if the phone check shows frame drops.

## Done: walking and dancing (2026-11-08)

Angry guests (step 4) are done too: 20 s before giving up a waiting guest shows "...", 10 s before "!", and one who
gives up shakes their head and stomps off under "Too slow!" (`docs/renders/2026-11-08-too-slow.jpg`). Playtested.

Sitting and soda (step 5) are done: once the lounge is bought, guests take turns on its seats (45 s dancing, 25 s
sitting, `Balance.Guests`), and a "Soda please!" wish comes up once the counter is bought. The owner serves it with E
at the counter (not at the guest: guests exist only on the clients, so the server can't put a prompt on them), or a
hired bartender does it 20/12/6 s after the wish, +25%/+50% soda tips at levels 2/3. The guest then holds a can for
40 s. F8 in the Studio overlay makes the next wish a soda. Playtested: `docs/renders/2026-11-08-sitting.jpg`,
`docs/renders/2026-11-08-soda.jpg`.

The door gives every guest a number (`Economy/Door`); the plot carries `QueueIds` and `InsideIds`, and
`Controllers/Guests` follows them with clones of the 20 rigs (the number picks the look). Routes are straight legs
between the floor's points (`Util/GuestPaths`, specced on all 10 floors so none cuts through the door stand).
Roblox's default walk, idle and three dance clips play on each rig (`Config/Guests.clips`). Tested in the grow a
club place: a guest walks in from the elevator and waits, walks to the dance floor on E and dances facing the
booth, the line steps up, a guest who waits 40 s walks back to the elevator, and dancers go home after 4
minutes. Not checked: frame time with 40 guests on a phone, and whether the dances feel on the beat (the clips
play at their own pace). The old block figures and `DoorQueue` are gone.

## Order of work (each step playtested in a Studio copy and committed)

1. **The empty dance floor.** Reproduce in Studio, find the cause (systematic debugging), fix it, add the rule
   to `docs/traps.md`.
2. **Characters and walking.** Outfit templates, walk points per floor, queue → dance floor → home.
3. **Dancing.** Roblox's default dance clips, a few per guest, kept on the plot's beat where the clip allows;
   bigger on drops, as now.
4. **Angry guests.** A guest who waits too long shows it (a bubble, a head shake) and walks back to the elevator.
5. **Sitting and soda.** Guests sit on the room's seats now and then. A "soda" wish: the owner serves it with E
   at the guest, or a bartender does it on his own. Bigger tip when served.

## Testing

- Specs: walk-point layouts are on the floor and inside the room, the counters diff right, the soda wish rules.
- Studio, each step: guests appear at the elevator, queue, walk in on E, dance, leave; an angry guest leaves; a
  visitor sees the same as the owner; frame time on the phone-sized check with 15 guests.
- What can't be checked without Filip: whether the dances look good and feel on the beat.
