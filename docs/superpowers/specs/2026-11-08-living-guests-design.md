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
