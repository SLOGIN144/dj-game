--!strict
-- A pure, seeded simulation of a typical player climbing from floor 1 to floor 10, one second at a time
-- (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md, "The wait inside a floor"). It uses the real rules
-- (Pricing, Income, Crowd, GuestRoll, GuestIncome, GuestLine) and the player below, so tuning Balance.Pricing.activeFactor,
-- Balance.Pricing.timeGrowth and Balance.Guests.guestShare shows at once in the minutes each floor takes. Not a spec
-- itself: tests/GuestPacing.spec asserts the targets, and prints this table.
--
-- The typical player:
--   * buys the next item the moment its price is in their cash (one action per second, like a click);
--   * lets the first guest in the line in while the club has room, and when it is full swaps the weakest guest for the
--     first in line if the newcomer earns more; a worse guest is left to give up (turning away is a chore with no gain);
--   * plays a DJ set (`setSeconds` long, the line waits) whenever the hype has run out and nothing else is to do,
--     and earns `stars` stars, then the hype and the luck of that many stars, and the tip;
--   * grants a guest's wish and fixes a blown speaker when they have nothing better to do (a wish comes every
--     Balance.Wishes.minSeconds to maxSeconds once 2 guests are in, lapses after waitSeconds; a speaker blows every
--     Balance.Events.minSeconds to maxSeconds; each pays its tip). Both count as things to do, so they end a gap;
--   * collects income every second (the register's cap is ignored).
-- Left out, so the real game can be a little faster: tracks bought in the shop, the photographer (it needs a caught drop),
-- goal rewards, the income lost while a speaker is blown (the player fixes it at once).
-- Assumed (check them against Services/Income when the server moves onto the new rules): the hype multiplies the
-- guests' income as well as the items'; a set's tip is `tipSeconds` of the items' income; Move On empties the line
-- but every guest inside comes up and the hype keeps running; Move On costs nothing and keeps the cash.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local GuestIncome = require(Shared.Economy.GuestIncome)
local GuestLine = require(Shared.Economy.GuestLine)
local GuestRarity = require(Shared.Config.GuestRarity)
local Income = require(Shared.Economy.Income)
local Items = require(Shared.Config.Items)
local Locations = require(Shared.Config.Locations)
local Pricing = require(Shared.Economy.Pricing)
local Rng = require(Shared.Util.Rng)
local Types = require(Shared.Types)

local PacingSim = {}

-- The typical player's numbers.
PacingSim.player = {
	-- Two stars: a set earns a star at 15%, 40% and 75% of the best possible score (Balance.Set.starShares), so
	-- 2 stars is a player who plays the pads but misses a lot; 1 star is a beginner, 3 a practised player.
	stars = 2,
	setSeconds = 80, -- one DJ set, from E at the decks to the result
}

-- The longest the simulation runs before it gives up on a player who can't afford the next item.
local GIVE_UP_SECONDS = 60 * 3600

export type Options = {
	seed: number,
	stars: number?, -- the player's stars per set (PacingSim.player.stars when nil)
	stopAtRares: boolean?, -- stop once an epic and a legendary have both come to the door
}

export type Floor = {
	seconds: number, -- from the Move On (or the start) to the last item of the floor
	longestGap: number, -- the most seconds in a row with nothing to do
	swaps: number, -- guests sent home to make room
}

export type Result = {
	floors: { Floor },
	seconds: number,
	finished: boolean, -- false when the player never afforded an item within GIVE_UP_SECONDS
	firstEpic: number?, -- the second an epic or better came to the door
	firstLegendary: number?, -- the second a legendary or better came to the door
}

-- One play-through to floor 10 (or until both rare guests have come to the door, with `stopAtRares`).
function PacingSim.run(options: Options): Result
	local stars = options.stars or PacingSim.player.stars
	local hype = Balance.Set.hype[stars]
	local luckOfHype = Balance.Guests.luckByStars[stars]
	local epicRank, legendaryRank = GuestRarity.index.epic, GuestRarity.index.legendary

	-- What a guest earns, from numbers worked out once (GuestIncome.perSecond gives the same, slower).
	local base = {}
	for floor in Locations do
		base[floor] = GuestIncome.floorBase(floor)
	end
	local function earns(guest: Types.Guest): number
		return base[guest.floor] * GuestRarity.byId[guest.rarity].earns
	end

	local door = GuestLine.new(0, options.seed, nil, true)
	local result: Result = { floors = {}, seconds = 0, finished = false }
	local cash = Balance.Start.cash
	local now = 0
	local guestIncome = 0
	local hypeEnds, setEnds = 0, nil :: number?
	-- Wishes and blown speakers come on their own clock (Balance.Wishes, Balance.Events); the player does them when free.
	local chance = Rng.new(options.seed * 3 + 11)
	local function after(range: { min: number, max: number }): number
		return now + range.min + chance:nextNumber() * (range.max - range.min)
	end
	local wishRange = { min = Balance.Wishes.minSeconds, max = Balance.Wishes.maxSeconds }
	local eventRange = { min = Balance.Events.minSeconds, max = Balance.Events.maxSeconds }
	local nextWish, wishUntil, wishWaiting = after(wishRange), 0, false
	local nextEvent, eventWaiting = after(eventRange), false

	for floor, location in Locations do
		local items = Items[location.id]
		local costs = Pricing.effects(location.id)
		local bought: { [string]: boolean } = { [items[1].id] = true } -- the first item is free
		local owned = 1
		local itemIncome = Income.perSecond(location.id, bought)
		local capacity = GuestLine.capacity(location.id, bought)
		local started = now
		local gap, longestGap, swaps = 0, 0, 0
		door.line = {} -- the new floor's door starts empty; the guests inside came up
		door.lastArrival = now

		while owned < #items do
			if now - started > GIVE_UP_SECONDS then
				result.seconds = now
				return result
			end
			-- One second passes: income comes in, the door moves on.
			local hyped = now < hypeEnds
			cash += (itemIncome + guestIncome) * (if hyped then hype.multiplier else 1)
			now += 1
			local _, arrived = GuestLine.tick(door, now, capacity, floor, if hyped then luckOfHype else 1)
			if arrived then
				local rank = GuestRarity.index[arrived.rarity]
				if rank >= epicRank and not result.firstEpic then
					result.firstEpic = now
				end
				if rank >= legendaryRank and not result.firstLegendary then
					result.firstLegendary = now
				end
				if options.stopAtRares and result.firstEpic and result.firstLegendary then
					result.seconds = now
					return result
				end
			end

			if not wishWaiting and now >= nextWish and #door.inside >= Balance.Wishes.minGuests then
				wishWaiting, wishUntil = true, now + Balance.Wishes.waitSeconds
			elseif wishWaiting and now >= wishUntil then
				wishWaiting, nextWish = false, after(wishRange) -- it lapsed
			end
			if not eventWaiting and now >= nextEvent then
				eventWaiting = true
			end

			if setEnds then
				GuestLine.hold(door, 1) -- the line waits while the owner is at the decks
				gap = 0
				if now >= setEnds then
					setEnds = nil
					hypeEnds = now + hype.seconds
					cash += math.floor(itemIncome * Balance.Set.tipSeconds[stars] + 0.5)
				end
				continue
			end

			-- The player does one thing: buy, let in or swap, or start a set; otherwise they wait.
			local cost = costs[items[owned + 1].id].cost
			local head = door.line[1]
			local acted = false
			if cash >= cost then
				cash -= cost
				owned += 1
				bought[items[owned].id] = true
				itemIncome = Income.perSecond(location.id, bought)
				capacity = GuestLine.capacity(location.id, bought)
				acted = true
			elseif head then
				if not GuestLine.isFull(door, capacity) then
					GuestLine.letIn(door, capacity)
					guestIncome += earns(head.guest)
					acted = true
				else
					local weakest = door.inside[1]
					for _, guest in door.inside do
						if earns(guest) < earns(weakest) then
							weakest = guest
						end
					end
					if earns(head.guest) > earns(weakest) then
						guestIncome += earns(head.guest) - earns(weakest)
						GuestLine.swap(door, weakest.id)
						swaps += 1
						acted = true
					end
				end
			end
			if not acted and wishWaiting then
				cash += math.max(Balance.Wishes.minTip, math.floor(itemIncome * Balance.Wishes.tipSeconds + 0.5))
				wishWaiting, nextWish = false, after(wishRange)
				acted = true
			end
			if not acted and eventWaiting then
				cash += math.floor(itemIncome * Balance.Events.speaker.tipSeconds + 0.5)
				eventWaiting, nextEvent = false, after(eventRange)
				acted = true
			end
			if not acted and now >= hypeEnds then
				setEnds = now + PacingSim.player.setSeconds
				acted = true
			end
			if acted then
				gap = 0
			else
				gap += 1
				longestGap = math.max(longestGap, gap)
			end
		end
		result.floors[floor] = { seconds = now - started, longestGap = longestGap, swaps = swaps }
	end
	result.seconds = now
	result.finished = true
	return result
end

-- The `share` (0..1) percentile of a list of numbers: the smallest value that `share` of them don't exceed.
function PacingSim.percentile(values: { number }, share: number): number
	local sorted = table.clone(values)
	table.sort(sorted)
	return sorted[math.max(1, math.ceil(share * #sorted))]
end

-- The seed of the `index`th simulated player: spread out, so neighbours don't share a lot of luck.
function PacingSim.seedFor(index: number): number
	return 1000 + index * 7919
end

export type FloorStudy = {
	minutes: number, -- the median over the players
	slowest: number,
	fastest: number,
	longestGap: number, -- the worst gap of any player, in seconds
}

export type Study = {
	players: number,
	floors: { FloorStudy },
	totalMinutes: number, -- the median total
}

-- `players` play-throughs to floor 10. Used for the floors' minutes and gaps.
function PacingSim.study(players: number, stars: number?): Study
	local minutes: { { number } } = {}
	local gaps: { number } = {}
	local totals: { number } = {}
	for floor in Locations do
		minutes[floor] = {}
		gaps[floor] = 0
	end
	for index = 1, players do
		local result = PacingSim.run({ seed = PacingSim.seedFor(index), stars = stars })
		assert(result.finished, "the simulated player never finished")
		table.insert(totals, result.seconds / 60)
		for floor, one in result.floors do
			table.insert(minutes[floor], one.seconds / 60)
			gaps[floor] = math.max(gaps[floor], one.longestGap)
		end
	end
	local study: Study = { players = players, floors = {}, totalMinutes = PacingSim.percentile(totals, 0.5) }
	for floor in Locations do
		study.floors[floor] = {
			minutes = PacingSim.percentile(minutes[floor], 0.5),
			slowest = PacingSim.percentile(minutes[floor], 1),
			fastest = PacingSim.percentile(minutes[floor], 0),
			longestGap = gaps[floor],
		}
	end
	return study
end

export type RareStudy = { players: number, epic: number, legendary: number, never: number }

-- The 90th percentile of the minutes until an epic, and until a legendary, first comes to the door, over `players`
-- who each play until both have come (a player who never sees one counts as infinity: `never` says how many).
function PacingSim.rareStudy(players: number, stars: number?): RareStudy
	local epics: { number } = {}
	local legendaries: { number } = {}
	local never = 0
	for index = 1, players do
		local result = PacingSim.run({ seed = PacingSim.seedFor(index), stars = stars, stopAtRares = true })
		table.insert(epics, if result.firstEpic then result.firstEpic / 60 else math.huge)
		table.insert(legendaries, if result.firstLegendary then result.firstLegendary / 60 else math.huge)
		if not (result.firstEpic and result.firstLegendary) then
			never += 1
		end
	end
	return {
		players = players,
		epic = PacingSim.percentile(epics, 0.9),
		legendary = PacingSim.percentile(legendaries, 0.9),
		never = never,
	}
end

-- The numbers as a table of text, for the tuning log.
function PacingSim.report(study: Study, rares: RareStudy): string
	local lines = {
		string.format("%d simulated players, %d stars a set", study.players, PacingSim.player.stars),
		"floor        target  median   range          longest gap",
	}
	for floor, location in Locations do
		local one = study.floors[floor]
		local target = Balance.Pricing.locations[location.id].minutes
		table.insert(
			lines,
			string.format(
				"%-11s %5.0f  %6.1f   %5.1f-%5.1f   %4d s   (%+.0f%%)",
				location.id,
				target,
				one.minutes,
				one.fastest,
				one.slowest,
				one.longestGap,
				(one.minutes / target - 1) * 100
			)
		)
	end
	table.insert(lines, string.format("whole climb, median: %.0f minutes", study.totalMinutes))
	table.insert(
		lines,
		string.format(
			"unluckiest 10%% (%d players): first epic after %.0f min, first legendary after %.0f min, %d never in the run",
			rares.players,
			rares.epic,
			rares.legendary,
			rares.never
		)
	)
	return table.concat(lines, "\n")
end

return PacingSim
