--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local GuestLine = require(Shared.Economy.GuestLine)
local GuestRarity = require(Shared.Config.GuestRarity)
local Items = require(Shared.Config.Items)
local Locations = require(Shared.Config.Locations)
local T = require(script.Parent.TestUtil)

local D = Balance.Door

local function boughtFirst(locationId: string, count: number): { [string]: boolean }
	local bought = {}
	for index = 1, count do
		bought[Items[locationId][index].id] = true
	end
	return bought
end

-- A guest for building a state by hand: id, home floor, rarity.
local function guest(id: number, floor: number, rarity: any): any
	return { id = id, floor = floor, rarity = rarity, role = 0, look = 1 }
end

-- Fills `state.inside` with `count` common floor 1 guests, numbered 1..count.
local function fillInside(state: GuestLine.State, count: number)
	for id = 1, count do
		table.insert(state.inside, guest(id, 1, "common"))
	end
	state.nextId = count + 1
end

-- Runs `body` with every guest common (Balance.Guests.rarityOn off), then puts the setting back.
local function allCommon(body: () -> ())
	local before = Balance.Guests.rarityOn
	Balance.Guests.rarityOn = false
	local ok, err = pcall(body)
	Balance.Guests.rarityOn = before
	if not ok then
		error(err, 0)
	end
end

local function lineIds(state: GuestLine.State): string
	local ids = {}
	for _, waiting in state.line do
		table.insert(ids, waiting.guest.id)
	end
	return table.concat(ids, ",")
end

return {
	["a guest arrives one interval apart while the club has room"] = function()
		local state = GuestLine.new(0, 1)
		local _, arrived = GuestLine.tick(state, D.arriveSeconds - 0.1, 10, 1, 1)
		T.equal(arrived, nil, "not before the interval")
		_, arrived = GuestLine.tick(state, D.arriveSeconds, 10, 1, 1)
		T.truthy(arrived, "arrived on the interval")
		T.equal(#state.line, 1)
		T.equal(state.arrivals, 1)
		T.equal(state.nextId, 2)
		_, arrived = GuestLine.tick(state, D.arriveSeconds + 1, 10, 1, 1)
		T.equal(arrived, nil, "the next one waits a full interval")
	end,

	["a full club still gets guests in line, only slower"] = function()
		allCommon(function()
			local state = GuestLine.new(0, 1)
			fillInside(state, 10)
			T.truthy(GuestLine.isFull(state, 10))
			local _, arrived = GuestLine.tick(state, D.arriveSeconds, 10, 1, 1)
			T.equal(arrived, nil, "the quick interval is over, the slow one isn't")
			_, arrived = GuestLine.tick(state, Balance.Guests.arriveSecondsFull, 10, 1, 1)
			T.truthy(arrived, "commons line up even when the club is full")
			T.equal(#state.line, 1)
		end)
	end,

	["the line never grows past the longest line"] = function()
		allCommon(function()
			local state = GuestLine.new(0, 1)
			local longest = 0
			for step = 1, 60 do
				GuestLine.tick(state, step * D.arriveSeconds, 1000, 1, 1)
				longest = math.max(longest, #state.line)
			end
			T.equal(longest, D.maxQueue)
		end)
	end,

	["a guest who waits too long leaves, and the room's patience depends on rarity"] = function()
		local state = GuestLine.new(0, 1)
		GuestLine.join(state, guest(0, 1, "common"), 0, GuestRarity.byId.common.patience)
		GuestLine.join(state, guest(0, 1, "rare"), 0, GuestRarity.byId.rare.patience)
		T.equal(lineIds(state), "2,1", "the rare is first, the common behind")
		-- Let them wait without new arrivals: a huge interval is not an option, so look at the line right after
		-- the common's patience, before any arrival could matter (the club is open, but the clock stands still).
		state.lastArrival = 1e9
		local left = GuestLine.tick(state, GuestRarity.byId.common.patience, 10, 1, 1)
		T.equal(left, 1, "the common gave up")
		T.equal(#state.line, 1)
		T.equal(state.line[1].guest.rarity, "rare", "the rare is still waiting")
		T.truthy(GuestRarity.byId.rare.patience > GuestRarity.byId.common.patience, "special guests wait longer")
		left = GuestLine.tick(state, GuestRarity.byId.rare.patience, 10, 1, 1)
		T.equal(left, 1, "and then the rare gave up too")
		T.equal(#state.line, 0)
	end,

	["a guest without patience waits until served"] = function()
		local state = GuestLine.new(0, 1)
		state.lastArrival = 1e9
		GuestLine.join(state, guest(0, 3, "legendary"), 0, nil)
		GuestLine.tick(state, 1e6, 10, 3, 1)
		T.equal(#state.line, 1, "a million seconds later")
		local times = GuestLine.giveUpTimes(state)
		T.equal(times[1], math.huge, "no time to give up")
	end,

	["rare and better guests line up ahead of commons, each group in arrival order"] = function()
		local state = GuestLine.new(0, 1)
		GuestLine.join(state, guest(0, 1, "common"), 0, 40) -- 1
		GuestLine.join(state, guest(0, 1, "common"), 0, 40) -- 2
		GuestLine.join(state, guest(0, 2, "epic"), 0, 90) -- 3 goes to the front
		GuestLine.join(state, guest(0, 1, "common"), 0, 40) -- 4
		GuestLine.join(state, guest(0, 1, "rare"), 0, 90) -- 5 behind the epic, ahead of the commons
		T.equal(lineIds(state), "3,5,1,2,4")
		T.equal(state.nextId, 6, "joining gives the next number and no arrival")
		T.equal(state.arrivals, 0)
	end,

	["a rare guest arriving at a full line pushes out the last common"] = function()
		local state = GuestLine.new(0, 1)
		for _ = 1, D.maxQueue do
			GuestLine.join(state, guest(0, 1, "common"), 0, 40)
		end
		T.equal(lineIds(state), "1,2,3,4,5,6")
		-- At floor 5 with a huge luck, every roll is special (common's chance is gone).
		local left, arrived = GuestLine.tick(state, D.arriveSeconds, 10, 5, 1000)
		local newcomer = arrived :: any
		T.truthy(newcomer and newcomer.rarity ~= "common", "a special guest arrived")
		T.equal(left, 1, "the last common left")
		T.equal(#state.line, D.maxQueue)
		T.equal(state.line[1].guest.id, 7, "the newcomer is first")
		T.equal(lineIds(state), "7,1,2,3,4,5", "number 6, the last common, was pushed out")
	end,

	["with no common to push out, a special guest at a full line doesn't arrive"] = function()
		local state = GuestLine.new(0, 1)
		for _ = 1, D.maxQueue do
			GuestLine.join(state, guest(0, 2, "epic"), 0, 90)
		end
		local left, arrived = GuestLine.tick(state, D.arriveSeconds, 10, 5, 1000)
		T.equal(arrived, nil)
		T.equal(left, 0)
		T.equal(lineIds(state), "1,2,3,4,5,6")
		T.equal(state.nextId, D.maxQueue + 1, "no number was used")
		T.equal(state.arrivals, 0)
	end,

	["a common arriving at a full line turns round"] = function()
		allCommon(function()
			local state = GuestLine.new(0, 1)
			for _ = 1, D.maxQueue do
				GuestLine.join(state, guest(0, 1, "common"), 0, 40)
			end
			local left, arrived = GuestLine.tick(state, D.arriveSeconds, 10, 1, 1)
			T.equal(arrived, nil)
			T.equal(left, 0)
			T.equal(lineIds(state), "1,2,3,4,5,6")
		end)
	end,

	["the second guest of a new save is always rare or better, and only that one"] = function()
		for seed = 1, 30 do
			local state = GuestLine.new(0, seed, nil, true)
			local _, first = GuestLine.tick(state, D.arriveSeconds, 10, 1, 1)
			local _, second = GuestLine.tick(state, 2 * D.arriveSeconds, 10, 1, 1)
			T.truthy(first and second, "two arrivals")
			T.truthy((second :: any).rarity ~= "common", "the second is special, seed " .. seed)
			T.equal(state.firstRare, false, "the gift is given once")
			T.equal(state.arrivals, Balance.Guests.firstRareArrival)
		end
	end,

	["a saved club doesn't get a first rare guest"] = function()
		local seenCommon = false
		for seed = 1, 40 do
			local state = GuestLine.new(0, seed, nil, false)
			GuestLine.tick(state, D.arriveSeconds, 10, 1, 1)
			local _, second = GuestLine.tick(state, 2 * D.arriveSeconds, 10, 1, 1)
			seenCommon = seenCommon or (second :: any).rarity == "common"
		end
		T.truthy(seenCommon, "the second guest is a plain roll")
	end,

	["letting in takes the first in line while there is room, and never when full"] = function()
		local state = GuestLine.new(0, 1)
		T.equal(GuestLine.letIn(state, 10), nil, "nobody waiting")
		GuestLine.join(state, guest(0, 1, "common"), 0, 40)
		GuestLine.join(state, guest(0, 2, "rare"), 0, 90)
		local came = GuestLine.letIn(state, 10) :: any
		T.equal(came.rarity, "rare", "the rare is first in line")
		T.equal(#state.inside, 1)
		T.equal(#state.line, 1)
		T.equal(GuestLine.letIn(state, 1), nil, "full: one inside, room for one")
		T.equal(#state.inside, 1, "nobody was sent home")
		T.equal(#state.line, 1)
	end,

	["letting in when full needs a chosen guest to send home, and sends exactly that one"] = function()
		local state = GuestLine.new(0, 1)
		fillInside(state, 3)
		GuestLine.join(state, guest(0, 2, "epic"), 0, 90) -- 4
		local came, home = GuestLine.swap(state, 2)
		T.equal((came :: any).id, 4)
		T.equal((home :: any).id, 2)
		T.equal(#state.inside, 3, "the club is as full as before")
		local ids = {}
		for _, one in state.inside do
			table.insert(ids, one.id)
		end
		T.equal(table.concat(ids, ","), "1,3,4")
		T.equal(#state.line, 0)
	end,

	["a swap with nobody to send home or nobody in line changes nothing"] = function()
		local state = GuestLine.new(0, 1)
		fillInside(state, 3)
		local came, home = GuestLine.swap(state, 2)
		T.equal(came, nil, "nobody in line")
		T.equal(home, nil)
		T.equal(#state.inside, 3, "and nobody was sent home")
		GuestLine.join(state, guest(0, 1, "rare"), 0, 90)
		came, home = GuestLine.swap(state, 99)
		T.equal(came, nil, "no guest 99 inside")
		T.equal(home, nil)
		T.equal(#state.inside, 3)
		T.equal(#state.line, 1, "the newcomer is still waiting")
	end,

	["time and arrivals never send anyone home by themselves"] = function()
		local state = GuestLine.new(0, 1)
		fillInside(state, 3)
		for step = 1, 200 do
			GuestLine.tick(state, step * D.arriveSeconds, 3, 5, 2.5)
		end
		T.equal(#state.inside, 3)
		for id, one in state.inside do
			T.equal(one.id, id)
		end
	end,

	["turning away takes the first in line and lets nobody in"] = function()
		local state = GuestLine.new(0, 1)
		fillInside(state, 2)
		T.equal(GuestLine.turnAway(state), nil, "nobody waiting")
		GuestLine.join(state, guest(0, 1, "common"), 0, 40) -- 3
		GuestLine.join(state, guest(0, 1, "common"), 0, 40) -- 4
		local gone = GuestLine.turnAway(state) :: any
		T.equal(gone.id, 3)
		T.equal(#state.inside, 2, "nobody came in")
		T.equal(lineIds(state), "4")
	end,

	["any guest inside can be sent home at any time"] = function()
		local state = GuestLine.new(0, 1)
		fillInside(state, 3)
		T.equal(GuestLine.sendHome(state, 9), nil)
		local home = GuestLine.sendHome(state, 1) :: any
		T.equal(home.id, 1)
		T.equal(#state.inside, 2)
		T.equal(GuestLine.sendHome(state, 1), nil, "only once")
	end,

	["holding the door keeps waiting guests from losing patience"] = function()
		local state = GuestLine.new(0, 1)
		state.lastArrival = 1e9
		GuestLine.join(state, guest(0, 1, "common"), 0, 40)
		GuestLine.hold(state, 30)
		local left = GuestLine.tick(state, 50, 10, 1, 1)
		T.equal(left, 0, "the 30 s didn't count")
		T.equal(#state.line, 1)
		left = GuestLine.tick(state, 70, 10, 1, 1)
		T.equal(left, 1, "then the patience runs out")
	end,

	["a waiting guest gets restless, then angry, before giving up"] = function()
		local state = GuestLine.new(0, 1)
		GuestLine.join(state, guest(0, 1, "common"), 5, 40)
		T.equal(GuestLine.giveUpTimes(state)[1], 45)
		T.equal(GuestLine.mood(D.patienceSeconds), "calm")
		T.equal(GuestLine.mood(D.restlessSeconds), "restless")
		T.equal(GuestLine.mood(D.angrySeconds), "angry")
		T.equal(GuestLine.mood(0), "angry")
	end,

	["a floor has room for a few guests, and every piece of equipment can make more"] = function()
		T.equal(GuestLine.capacity("frat", {}), D.minCapacity)
		local all = boughtFirst("frat", #Items.frat)
		T.equal(GuestLine.capacity("frat", all), Locations[1].guests.max)
		T.truthy(GuestLine.capacity("frat", all, 0.25) > GuestLine.capacity("frat", all), "a star DJ draws more")
		T.equal(GuestLine.capacity("frat", all, 0, 4), GuestLine.capacity("frat", all) + 4, "a levelled-up bouncer")
		T.equal(GuestLine.capacity("frat", {}, 0, 2), D.minCapacity + 2)
	end,

	["guests who come up on Move On can fill the room past the new floor's capacity"] = function()
		local state = GuestLine.new(0, 1)
		fillInside(state, 10)
		local capacity = GuestLine.capacity("garage", {})
		T.truthy(capacity < 10)
		T.truthy(GuestLine.isFull(state, capacity), "counts as full until the floor makes more room")
		GuestLine.join(state, guest(0, 2, "common"), 0, 40)
		T.equal(GuestLine.letIn(state, capacity), nil)
	end,

	["a saved club's guests keep their numbers, the next number is one past the highest, and they are copied"] = function()
		local saved = { guest(40, 2, "rare"), guest(41, 1, "common") }
		local state = GuestLine.new(0, 1, saved)
		T.equal(state.inside[1].id, 40)
		T.equal(state.inside[2].id, 41)
		T.equal(state.nextId, 42)
		T.equal(GuestLine.new(0, 1).nextId, 1, "1 when empty")
		T.truthy(state.inside[1] ~= saved[1], "a copy")
		T.equal(state.inside[1].rarity, "rare")
		T.equal(state.arrivals, 0)
	end,

	["the same seed gives the same arrivals"] = function()
		local function run(seed: number): string
			local state = GuestLine.new(0, seed)
			local seen = {}
			for step = 1, 40 do
				local _, arrived = GuestLine.tick(state, step * D.arriveSeconds, 1000, 4, 1.5)
				if arrived then
					table.insert(seen, GuestLine.encode({ arrived }))
				end
			end
			return table.concat(seen, ";")
		end
		T.equal(run(5), run(5))
		T.truthy(run(5) ~= run(6), "another seed, another crowd")
	end,

	["guests are written as text and read back, and bad text is skipped"] = function()
		local list = {
			{ id = 3, floor = 2, rarity = "epic", role = 2, look = 17 },
			{ id = 4, floor = 10, rarity = "secret", role = 3, look = 1 },
			{ id = 5, floor = 1, rarity = "common", role = 0, look = 20 },
		} :: { any }
		local text = GuestLine.encode(list)
		T.equal(text, "3.2.3.2.17,4.10.5.3.1,5.1.1.0.20")
		local back = GuestLine.decode(text)
		T.equal(#back, 3)
		for index, one in list do
			T.equal(back[index].id, one.id)
			T.equal(back[index].floor, one.floor)
			T.equal(back[index].rarity, one.rarity)
			T.equal(back[index].role, one.role)
			T.equal(back[index].look, one.look)
		end
		T.equal(GuestLine.encode({}), "")
		T.equal(#GuestLine.decode(""), 0)
		T.equal(
			#GuestLine.decode("1.1.9.0.1,x,1.1.1.0,1.1.1.0.1.1,2.1.1.0.1"),
			1,
			"unknown rarity and bad shapes skipped"
		)
	end,
}
