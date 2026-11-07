# Guests at the door and staff

2026-11-07. Idea by Filip, shaped in chat the same day. Status: **approved by Filip on 2026-11-07**, not built yet.
Branch: `grow-a-club`. Builds on `2026-11-07-grow-a-club-design.md`.

## Why

Filip wants the player to have more to do: guests arriving who have to be let in, and staff to hire who take
chores over. The classic tycoon pattern: at first you do everything yourself; hiring people frees you for the
fun part (drops, new floors), and each hire is visible progress.

## Guests at the door

- Guests arrive by the elevator and **queue at the room's entrance**.
- The owner lets one in with **E** ("Check in") at the door: the guest pays an entry fee and goes to dance.
- A guest who waits too long leaves, so a neglected door means an emptier, poorer club.
- Queue length, arrival rate and the fee grow with the floor. All numbers in `Balance` (a new `Door` section).
- Visitors can't check guests in; the prompt carries the owner's id, as every owner prompt does.

## Staff

Each staff member takes over one chore the player now does by hand:

| Staff | Does | Takes over |
| --- | --- | --- |
| Bouncer | lets guests in on their own, a little slower than the player | the door |
| Cashier | empties the register every few minutes | collecting |
| Technician | fixes a blown speaker | the blown speaker event |
| Host | greets VIPs | the VIP event |
| Bartender | serves soda, juice and water; guests are happier (bigger tips) | a new "drink" wish |
| Promoter | brings more guests at once | a longer queue |

Decided with Filip (2026-11-07):

1. **Hired in the B shop**, on a new **Staff** tab next to the upgrades.
2. **Staff is hired per floor.** Moving on leaves them with the sealed floor; the new floor starts with nobody,
   like its upgrades. Each staff member has levels 1–3 (faster, more).
3. **Save schema version 4** adds `staff` (role → level, for the current floor). Older saves load with no staff.

- **Each level adds a bonus you can see** (Filip, 2026-11-07): level 1 does the chore; levels 2 and 3 add more.
  Doing the chore faster alone was worth nothing, since the register holds 10 minutes of income and guests only
  arrive so fast. Bouncer: room for +2 / +4 more guests. Cashier: +5% / +10% on all cash collected from the
  register. Technician: +3% / +6% income (better sound). Host: +25% / +50% on VIP tips, and only hired on floors
  that get VIPs. Numbers in `Config/Staff`.
- Paid with in-game cash only, never Robux (GDD monetization rules).
- Staff stand where they work and can be seen: the bouncer at the door, the cashier at the register.
- Prices come from `Pricing` as seconds of the floor's income, so they grow with the career.

## Order of work

1. Separate, bigger interiors (agreed the same day; see the Grow a Club plan).
2. Guests at the door.
3. Staff, one at a time: bouncer and cashier first, then technician and host, then bartender and promoter.

## Testing

- Pure specs: queue timing, fees, who may check in, staff prices and levels, save schema v4 migration.
- Studio: a queue forms, check-in pays, a guest who waits leaves, a bouncer lets guests in alone, a cashier empties
  the register, staff go away on Move On.
