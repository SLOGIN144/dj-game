--!strict
-- The rules of the door (docs/superpowers/specs/2026-11-07-guests-and-staff-design.md), pure so they're
-- tested. Guests arrive and queue at the room's entrance; the owner lets them in one at a time, and
-- each pays an entry fee and dances for a while, then goes home. A guest who waits too long leaves
-- the queue. Guests keep coming while the club has room: what the floor has built sets how many it
-- holds. Times are seconds on one clock (the server's os.clock()). Every guest gets a number when they arrive
-- and keeps it until they leave, so clients can tell exactly who walked in, who gave up and who went home.

local Balance = require(script.Parent.Parent.Config.Balance)
local Crowd = require(script.Parent.Crowd)
local Pricing = require(script.Parent.Pricing)

local Door = {}

export type Waiting = { arrived: number, id: number }
export type Inside = { leaves: number, id: number }

export type State = {
	queue: { Waiting }, -- the guests waiting, oldest first
	inside: { Inside }, -- the guests let in, first in first
	lastArrival: number,
	nextId: number, -- the number the next guest to arrive gets
}

function Door.new(now: number): State
	return { queue = {}, inside = {}, lastArrival = now, nextId = 1 }
end

-- The numbers of the guests in a queue or inside, in order, as the plot's "QueueIds" and "InsideIds" attributes
-- carry them to the clients: "4,5,7".
function Door.ids(list: { { id: number } }): string
	local ids = table.create(#list)
	for index, guest in list do
		ids[index] = tostring(guest.id)
	end
	return table.concat(ids, ",")
end

-- When each waiting guest gives up, on the door's clock, in queue order.
function Door.giveUpTimes(state: State): { number }
	local times = table.create(#state.queue)
	for index, guest in state.queue do
		times[index] = guest.arrived + Balance.Door.patienceSeconds
	end
	return times
end

-- Lets `seconds` pass without the waiting guests losing patience (the owner is playing a DJ set).
function Door.hold(state: State, seconds: number)
	for _, guest in state.queue do
		guest.arrived += seconds
	end
end

-- How a waiting guest feels with `secondsLeft` before they give up: calm, restless near the end, then angry.
function Door.mood(secondsLeft: number): "calm" | "restless" | "angry"
	if secondsLeft <= Balance.Door.angrySeconds then
		return "angry"
	elseif secondsLeft <= Balance.Door.restlessSeconds then
		return "restless"
	end
	return "calm"
end

-- How many guests the floor holds at once (inside and waiting): the room its equipment makes
-- (Economy/Crowd), but never fewer than a few, so a new floor gets its first guests straight away.
-- `bonus` is a share more (a star DJ's set), `extra` a number more (a levelled-up bouncer).
function Door.capacity(locationId: string, bought: { [string]: boolean }, bonus: number?, extra: number?): number
	local crowd = Crowd.count(locationId, bought)
	return math.max(Balance.Door.minCapacity, math.ceil(crowd * (1 + (bonus or 0)))) + (extra or 0)
end

-- What one guest pays to come in: some seconds of the floor's income, and at least the same seconds
-- of what the floor earns at its start.
function Door.fee(locationId: string, income: number): number
	local floorIncome = math.max(Pricing.startIncome(locationId), income)
	return math.floor(floorIncome * Balance.Door.feeSeconds + 0.5)
end

-- Moves the door on to `now`: guests who waited too long leave the queue, guests whose time is up
-- go home, and a new guest arrives if it's time and there's room. Returns how many left the queue
-- unserved (for the "they're leaving" hint), and whether one arrived.
function Door.tick(state: State, now: number, capacity: number): (number, boolean)
	local left = 0
	while #state.queue > 0 and now - state.queue[1].arrived >= Balance.Door.patienceSeconds do
		table.remove(state.queue, 1)
		left += 1
	end
	for index = #state.inside, 1, -1 do
		if state.inside[index].leaves <= now then
			table.remove(state.inside, index)
		end
	end
	local room = #state.inside + #state.queue < capacity and #state.queue < Balance.Door.maxQueue
	if room and now - state.lastArrival >= Balance.Door.arriveSeconds then
		table.insert(state.queue, { arrived = now, id = state.nextId })
		state.nextId += 1
		state.lastArrival = now
		return left, true
	end
	if not room then
		state.lastArrival = now -- the next guest comes a full interval after there's room again
	end
	return left, false
end

-- Lets the first guest in the queue in. Returns whether there was one.
function Door.checkIn(state: State, now: number): boolean
	if #state.queue == 0 then
		return false
	end
	local guest = table.remove(state.queue, 1) :: Waiting
	table.insert(state.inside, { leaves = now + Balance.Door.staySeconds, id = guest.id })
	return true
end

return Door
