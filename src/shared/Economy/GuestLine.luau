--!strict
-- The front desk's rules (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md), pure so they're tested. Every
-- guest, common or special, lines up at the door; the owner lets them in while there is room, and when the club is
-- full chooses who goes home to make room (`swap`) or turns the newcomer away. A guest who is let in stays and earns
-- until sent home. Rare and better guests go to the front of the line, and a rare arrival at a full line pushes out
-- the last common. Times are seconds on one clock (the server's os.clock()). Every guest has a number from arriving
-- until leaving, so clients can tell exactly who walked in, who gave up and who went home.
-- Economy/Door does the same job for the old door and stays until the server moves on to this module.

local Balance = require(script.Parent.Parent.Config.Balance)
local Crowd = require(script.Parent.Crowd)
local GuestRarity = require(script.Parent.Parent.Config.GuestRarity)
local GuestRoll = require(script.Parent.GuestRoll)
local Rng = require(script.Parent.Parent.Util.Rng)
local Types = require(script.Parent.Parent.Types)

local GuestLine = {}

-- A guest at the door. `patience` is how long they wait; nil waits until served (the VIP line).
export type Waiting = { guest: Types.Guest, arrived: number, patience: number? }

export type State = {
	line: { Waiting }, -- rare and better first (in arrival order), then commons (in arrival order)
	inside: { Types.Guest },
	lastArrival: number,
	nextId: number, -- the number the next guest to arrive gets
	arrivals: number, -- how many guests have arrived at this door
	firstRare: boolean, -- this door gives the save's first rare guest (arrival Balance.Guests.firstRareArrival)
	rng: Rng.Rng,
}

-- `inside` are the guests a saved club had (kept with their numbers; the next number is one past the highest, 1 when
-- there are none). `firstRare` is true for a new save only. The seed is warmed up: a small seed's first draws are tiny,
-- and a tiny draw is a legendary guest.
function GuestLine.new(now: number, seed: number, inside: { Types.Guest }?, firstRare: boolean?): State
	local rng = Rng.new(seed)
	for _ = 1, 4 do
		rng:nextNumber()
	end
	local kept = {}
	local highest = 0
	for index, guest in inside or {} do
		kept[index] = table.clone(guest)
		highest = math.max(highest, guest.id)
	end
	return {
		line = {},
		inside = kept,
		lastArrival = now,
		nextId = highest + 1,
		arrivals = 0,
		firstRare = firstRare == true,
		rng = rng,
	}
end

-- How many guests the floor holds at once: the room its equipment makes (Economy/Crowd), but never fewer than a few,
-- so a new floor gets its first guests straight away. `bonus` is a share more (a star DJ's set), `extra` a number
-- more (a levelled-up bouncer).
function GuestLine.capacity(locationId: string, bought: { [string]: boolean }, bonus: number?, extra: number?): number
	local crowd = Crowd.count(locationId, bought)
	return math.max(Balance.Door.minCapacity, math.ceil(crowd * (1 + (bonus or 0)))) + (extra or 0)
end

-- Full: no room to let anyone in. After Move On the guests who came up can fill the room past the new floor's
-- capacity, and then the club counts as full until the floor makes more room.
function GuestLine.isFull(state: State, capacity: number): boolean
	return #state.inside >= capacity
end

local function isSpecial(guest: Types.Guest): boolean
	return GuestRarity.index[guest.rarity] > 1
end

-- Puts a guest in the line: rare and better after the last one of theirs, a common at the back.
local function enqueue(state: State, waiting: Waiting)
	local at = #state.line + 1
	if isSpecial(waiting.guest) then
		at = 1
		for index, other in state.line do
			if isSpecial(other.guest) then
				at = index + 1
			end
		end
	end
	table.insert(state.line, at, waiting)
end

-- The place of the last common in the line, if there is one.
local function lastCommon(state: State): number?
	for index = #state.line, 1, -1 do
		if not isSpecial(state.line[index].guest) then
			return index
		end
	end
	return nil
end

-- Moves the door on to `now`: guests who waited too long leave, and a new guest arrives if it's time: every
-- Door.arriveSeconds, or every Guests.arriveSecondsFull when the club is full, while the line is shorter than
-- Door.maxQueue. At a full line a common newcomer turns round, and a special one pushes out the last common (counted
-- as left); with no common to push out nobody arrives. `luck` multiplies the odds of special guests. Returns how
-- many left the line unserved (for the "they're leaving" hint), and who arrived.
function GuestLine.tick(
	state: State,
	now: number,
	capacity: number,
	floor: number,
	luck: number
): (number, Types.Guest?)
	local left = 0
	for index = #state.line, 1, -1 do
		local waiting = state.line[index]
		if waiting.patience and now - waiting.arrived >= waiting.patience then
			table.remove(state.line, index)
			left += 1
		end
	end

	local interval = if GuestLine.isFull(state, capacity)
		then Balance.Guests.arriveSecondsFull
		else Balance.Door.arriveSeconds
	if now - state.lastArrival < interval then
		return left, nil
	end
	state.lastArrival = now

	local atLeast: Types.Rarity? = nil
	if state.firstRare and state.arrivals + 1 == Balance.Guests.firstRareArrival then
		atLeast = "rare"
	end
	local guest = GuestRoll.guest(state.rng, state.nextId, floor, luck, atLeast)
	if #state.line >= Balance.Door.maxQueue then
		local pushed = if isSpecial(guest) then lastCommon(state) else nil
		if not pushed then
			return left, nil
		end
		table.remove(state.line, pushed)
		left += 1
	end
	if atLeast then
		state.firstRare = false
	end
	enqueue(state, { guest = guest, arrived = now, patience = GuestRarity.byId[guest.rarity].patience })
	state.nextId += 1
	state.arrivals += 1
	return left, guest
end

-- Lets the first guest in the line in, if the club isn't full. Returns who came in.
function GuestLine.letIn(state: State, capacity: number): Types.Guest?
	if #state.line == 0 or GuestLine.isFull(state, capacity) then
		return nil
	end
	local waiting = table.remove(state.line, 1) :: Waiting
	table.insert(state.inside, waiting.guest)
	return waiting.guest
end

-- The first guest in the line comes in and the guest inside with number `sendHomeId` goes home. Returns (came in,
-- went home), both nil when there's nobody in line or nobody inside with that number. Never picks who goes home.
function GuestLine.swap(state: State, sendHomeId: number): (Types.Guest?, Types.Guest?)
	if #state.line == 0 then
		return nil, nil
	end
	local home = GuestLine.sendHome(state, sendHomeId)
	if not home then
		return nil, nil
	end
	local waiting = table.remove(state.line, 1) :: Waiting
	table.insert(state.inside, waiting.guest)
	return waiting.guest, home
end

-- The first guest in the line leaves.
function GuestLine.turnAway(state: State): Types.Guest?
	local waiting = table.remove(state.line, 1)
	return if waiting then waiting.guest else nil
end

-- Sends a guest inside home, at any time.
function GuestLine.sendHome(state: State, id: number): Types.Guest?
	for index, guest in state.inside do
		if guest.id == id then
			return table.remove(state.inside, index)
		end
	end
	return nil
end

-- Puts a guest in the line without an arrival (the VIP line of a club that was away). The guest gets the next
-- number. `patience` nil waits until served.
function GuestLine.join(state: State, guest: Types.Guest, now: number, patience: number?)
	local copy = table.clone(guest)
	copy.id = state.nextId
	state.nextId += 1
	enqueue(state, { guest = copy, arrived = now, patience = patience })
end

-- Lets `seconds` pass without the waiting guests losing patience (the owner is playing a DJ set).
function GuestLine.hold(state: State, seconds: number)
	for _, waiting in state.line do
		waiting.arrived += seconds
	end
end

-- When each waiting guest gives up, on the door's clock, in line order; math.huge for a guest without patience.
function GuestLine.giveUpTimes(state: State): { number }
	local times = table.create(#state.line)
	for index, waiting in state.line do
		times[index] = if waiting.patience then waiting.arrived + waiting.patience else math.huge
	end
	return times
end

-- How a waiting guest feels with `secondsLeft` before they give up: calm, restless near the end, then angry.
function GuestLine.mood(secondsLeft: number): "calm" | "restless" | "angry"
	if secondsLeft <= Balance.Door.angrySeconds then
		return "angry"
	elseif secondsLeft <= Balance.Door.restlessSeconds then
		return "restless"
	end
	return "calm"
end

-- "id.floor.rarityIndex.role.look,..." for the plot's InsideGuests and LineGuests attributes.
function GuestLine.encode(guests: { Types.Guest }): string
	local parts = table.create(#guests)
	for index, guest in guests do
		parts[index] = string.format(
			"%d.%d.%d.%d.%d",
			guest.id,
			guest.floor,
			GuestRarity.index[guest.rarity],
			guest.role,
			guest.look
		)
	end
	return table.concat(parts, ",")
end

-- The guests in an encoded list. Anything that isn't five whole numbers with a known rarity is skipped.
function GuestLine.decode(text: string): { Types.Guest }
	local guests = {}
	for part in string.gmatch(text, "[^,]+") do
		local id, floor, rarity, role, look = string.match(part, "^(%d+)%.(%d+)%.(%d+)%.(%d+)%.(%d+)$")
		local tier = GuestRarity.tiers[tonumber(rarity) or 0]
		if id and tier then
			table.insert(guests, {
				id = tonumber(id) :: number,
				floor = tonumber(floor) :: number,
				rarity = tier.id,
				role = tonumber(role) :: number,
				look = tonumber(look) :: number,
			})
		end
	end
	return guests
end

return GuestLine
