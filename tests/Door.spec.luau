--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Door = require(Shared.Economy.Door)
local Items = require(Shared.Config.Items)
local Locations = require(Shared.Config.Locations)
local Pricing = require(Shared.Economy.Pricing)
local T = require(script.Parent.TestUtil)

local D = Balance.Door

local function boughtFirst(locationId: string, count: number): { [string]: boolean }
	local bought = {}
	for index = 1, count do
		bought[Items[locationId][index].id] = true
	end
	return bought
end

return {
	["guests arrive one interval apart while there's room"] = function()
		local door = Door.new(0)
		local _, arrived = Door.tick(door, D.arriveSeconds - 0.1, 10)
		T.equal(arrived, false, "not before the interval")
		_, arrived = Door.tick(door, D.arriveSeconds, 10)
		T.equal(arrived, true)
		T.equal(#door.queue, 1)
		_, arrived = Door.tick(door, D.arriveSeconds + 1, 10)
		T.equal(arrived, false, "the next one waits a full interval")
	end,

	["the queue never grows past the club's room or the longest queue"] = function()
		local door = Door.new(0)
		for step = 1, 40 do
			Door.tick(door, step * D.arriveSeconds, 2)
		end
		T.equal(#door.queue, 2, "room for two")
		door = Door.new(0)
		for step = 1, 40 do
			Door.tick(door, step * D.arriveSeconds, 1000)
		end
		T.truthy(#door.queue <= D.maxQueue, tostring(#door.queue))
	end,

	["a guest who waits too long leaves"] = function()
		local door = Door.new(0)
		Door.tick(door, D.arriveSeconds, 10)
		local left = Door.tick(door, D.arriveSeconds + D.patienceSeconds, 10)
		T.equal(left, 1)
		-- The queue is free again, so the next guest has already arrived in their place.
		T.equal(#door.queue, 1)
		T.equal(door.queue[1].arrived, D.arriveSeconds + D.patienceSeconds)
	end,

	["letting a guest in takes the first in the queue, who stays a while then goes home"] = function()
		local door = Door.new(0)
		T.equal(Door.checkIn(door, 0), false, "nobody waiting")
		Door.tick(door, D.arriveSeconds, 10)
		T.equal(Door.checkIn(door, 10), true)
		T.equal(#door.queue, 0)
		T.equal(#door.inside, 1)
		Door.tick(door, 10 + D.staySeconds - 1, 10)
		T.equal(#door.inside, 1, "still dancing")
		Door.tick(door, 10 + D.staySeconds, 10)
		T.equal(#door.inside, 0, "gone home")
	end,

	["every guest keeps one number from arriving to going home, and the lists say who is where"] = function()
		local door = Door.new(0)
		Door.tick(door, D.arriveSeconds, 10)
		Door.tick(door, 2 * D.arriveSeconds, 10)
		T.equal(Door.ids(door.queue), "1,2")
		T.equal(Door.ids(door.inside), "")
		Door.checkIn(door, 2 * D.arriveSeconds)
		T.equal(Door.ids(door.queue), "2", "the first in the queue went in")
		T.equal(Door.ids(door.inside), "1", "with the same number")
		Door.tick(door, 3 * D.arriveSeconds, 10)
		T.equal(Door.ids(door.queue), "2,3", "numbers keep counting up")
		Door.tick(door, 2 * D.arriveSeconds + D.staySeconds, 10)
		T.equal(Door.ids(door.inside), "", "number 1 went home")
	end,

	["a waiting guest gets restless, then angry, before giving up at the end of their patience"] = function()
		local door = Door.new(0)
		Door.tick(door, D.arriveSeconds, 10)
		T.equal(Door.giveUpTimes(door)[1], D.arriveSeconds + D.patienceSeconds)
		T.equal(Door.mood(D.patienceSeconds), "calm")
		T.equal(Door.mood(D.restlessSeconds), "restless")
		T.equal(Door.mood(D.angrySeconds), "angry")
		T.equal(Door.mood(0), "angry")
		T.truthy(D.angrySeconds < D.restlessSeconds and D.restlessSeconds < D.patienceSeconds)
	end,

	["guests inside count against the room, so a full club gets no new arrivals"] = function()
		local door = Door.new(0)
		door.inside = { { leaves = 1e9, id = 1 }, { leaves = 1e9, id = 2 }, { leaves = 1e9, id = 3 } }
		local _, arrived = Door.tick(door, 100, 3)
		T.equal(arrived, false)
	end,

	["a floor always has room for a few guests, and every piece of equipment can make more"] = function()
		T.equal(Door.capacity("frat", {}), D.minCapacity)
		local all = boughtFirst("frat", #Items.frat)
		T.equal(Door.capacity("frat", all), Locations[1].guests.max)
		T.truthy(Door.capacity("frat", all, 0.25) > Door.capacity("frat", all), "a star DJ draws more")
	end,

	["a levelled-up bouncer makes room for more guests"] = function()
		local all = boughtFirst("frat", #Items.frat)
		T.equal(Door.capacity("frat", all, 0, 4), Door.capacity("frat", all) + 4)
		T.equal(Door.capacity("frat", {}, 0, 2), D.minCapacity + 2)
	end,

	["the fee is seconds of the floor's income, and never below its start"] = function()
		T.equal(Door.fee("frat", 0), math.floor(Pricing.startIncome("frat") * D.feeSeconds + 0.5))
		T.equal(Door.fee("frat", 100), 100 * D.feeSeconds)
		T.truthy(Door.fee("karaoke", 0) > Door.fee("frat", 0), "higher floors pay more")
	end,

	["holding the door keeps waiting guests from losing patience"] = function()
		local door = Door.new(0)
		Door.tick(door, D.arriveSeconds, 5)
		T.equal(#door.queue, 1)
		local arrived = door.queue[1].arrived
		Door.hold(door, 30)
		T.equal(door.queue[1].arrived, arrived + 30)
		Door.tick(door, arrived + D.patienceSeconds + 1, 5)
		T.equal(#door.queue >= 1, true, "still waiting: the 30 s didn't count")
		T.equal(door.queue[1].id, 1, "the same guest, not a replacement")
	end,
}
