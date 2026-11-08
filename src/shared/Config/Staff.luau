--!strict
-- The staff a floor can hire (docs/superpowers/specs/2026-11-07-guests-and-staff-design.md). Each takes
-- over one chore the player does by hand. Staff is hired per floor in the B shop's Staff tab, with
-- in-game cash only, never Robux; moving on leaves them with the sealed floor. A level's price is
-- `priceSeconds` of the floor's finished income (Economy/Staff), so it grows with the career. `every`
-- is how often they do their job, in seconds. Starting values, to tune in playtests.
--
-- Levels 2 and 3 each add a bonus you can see as more cash (Filip, 2026-11-07): doing the chore
-- faster alone was worth nothing, since the register holds 10 minutes of income and guests arrive
-- only so fast. `bonus` per level: extra guests the club holds (bouncer), a share added to the cash
-- collected from the register (cashier), a share more income (technician: better sound), or a share
-- more on VIP tips (host). A role with an `event` only works on floors that have that event.

local Types = require(script.Parent.Parent.Types)

export type BonusKind = "guests" | "share" | "income" | "tip" | "sodaTip"

export type Role = {
	id: string,
	name: string,
	job: string, -- one line for the shop
	priceSeconds: { number }, -- per level, 1 to 3
	every: { number }, -- seconds between two jobs, per level
	bonusKind: BonusKind,
	bonus: { number }, -- per level
	event: Types.EventKind?, -- the club event this role deals with; only hired where it happens
}

local Staff: { Role } = {
	{
		id = "bouncer",
		name = "Bouncer",
		job = "Lets guests in at the door",
		priceSeconds = { 25, 70, 180 },
		every = { 6, 4, 2.5 },
		bonusKind = "guests",
		bonus = { 0, 2, 4 }, -- room for this many more guests in the club
	},
	{
		id = "cashier",
		name = "Cashier",
		job = "Empties the register",
		priceSeconds = { 35, 90, 220 },
		every = { 90, 45, 20 },
		bonusKind = "share",
		bonus = { 0, 0.05, 0.1 }, -- added to everything collected from the register
	},
	{
		id = "technician",
		name = "Technician",
		job = "Fixes a blown speaker",
		priceSeconds = { 40, 110, 260 },
		every = { 20, 12, 6 }, -- seconds after the speaker blows
		bonusKind = "income",
		bonus = { 0, 0.03, 0.06 }, -- better sound: this share more income
		event = "speaker",
	},
	{
		id = "host",
		name = "Host",
		job = "Greets VIPs at the door",
		priceSeconds = { 45, 120, 280 },
		every = { 20, 12, 6 }, -- seconds after a VIP arrives (they wait 60)
		bonusKind = "tip",
		bonus = { 0, 0.25, 0.5 }, -- this share more on every VIP tip
		event = "vip",
	},
	{
		id = "bartender",
		name = "Bartender",
		job = "Serves soda at the counter",
		priceSeconds = { 30, 80, 200 },
		every = { 20, 12, 6 }, -- seconds after a guest wishes for a soda (a wish stays up 75)
		bonusKind = "sodaTip",
		bonus = { 0, 0.25, 0.5 }, -- this share more on every soda tip
	},
}

return Staff
