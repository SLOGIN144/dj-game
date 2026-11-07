--!strict
-- The staff a floor can hire (docs/superpowers/specs/2026-11-07-guests-and-staff-design.md). Each takes
-- over one chore the player does by hand, and gets better with each level. Staff is hired per floor
-- in the B shop's Staff tab, with in-game cash only, never Robux; moving on leaves them with the
-- sealed floor. A level's price is `priceSeconds` of the floor's finished income (Economy/Staff), so
-- it grows with the career. `every` is how often they do their job, in seconds. Starting values, to
-- tune in playtests. Bouncer and cashier first; technician, host, bartender and promoter follow.

export type Role = {
	id: string,
	name: string,
	job: string, -- one line for the shop
	priceSeconds: { number }, -- per level, 1 to 3
	every: { number }, -- seconds between two jobs, per level
}

local Staff: { Role } = {
	{
		id = "bouncer",
		name = "Bouncer",
		job = "Lets guests in at the door",
		priceSeconds = { 25, 70, 180 },
		every = { 6, 4, 2.5 },
	},
	{
		id = "cashier",
		name = "Cashier",
		job = "Empties the register",
		priceSeconds = { 35, 90, 220 },
		every = { 90, 45, 20 },
	},
}

return Staff
