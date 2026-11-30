--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GoalCheck = require(Shared.Economy.GoalCheck)
local Goals = require(Shared.Config.Goals)
local GuestRarity = require(Shared.Config.GuestRarity)
local Items = require(Shared.Config.Items)
local Locations = require(Shared.Config.Locations)
local StarDjs = require(Shared.Config.StarDjs)
local T = require(script.Parent.TestUtil)

local FRAT = Goals.frat

local function ids(goals: { any }): string
	local list = {}
	for _, goal in goals do
		table.insert(list, goal.id)
	end
	return table.concat(list, ",")
end

return {
	["every location has a host with goals that make sense"] = function()
		local seen = {}
		for _, location in Locations do
			local host = Goals[location.id]
			T.truthy(host, "a host for " .. location.id)
			T.truthy(#host.goals >= 2 and #host.goals <= 5, "2-5 goals")
			for _, goal in host.goals do
				T.truthy(not seen[goal.id], "unique id " .. goal.id)
				seen[goal.id] = true
				T.truthy(goal.reward > 0, "a reward")
				T.truthy(#goal.line > 0 and #goal.text > 0, "text and a line")
				if goal.kind == "book" and goal.target then
					local found = false
					for _, dj in StarDjs do
						found = found or dj.id == goal.target
					end
					T.truthy(found, "book goal targets a real DJ: " .. goal.target)
				end
				if goal.kind == "buy" then
					local found = false
					for _, item in Items[location.id] do
						found = found or item.id == goal.target
					end
					T.truthy(found, "buy goal targets a real item: " .. tostring(goal.target))
				end
			end
		end
	end,

	["collecting finishes the collect goal"] = function()
		T.equal(ids(GoalCheck.advance(FRAT, {}, {}, { kind = "collect" })), "frat_collect")
	end,

	["buying only counts for the goal's own item"] = function()
		T.equal(ids(GoalCheck.advance(FRAT, {}, {}, { kind = "buy", itemId = "frat_lounge" })), "")
		T.equal(ids(GoalCheck.advance(FRAT, {}, {}, { kind = "buy", itemId = "frat_speakers" })), "frat_speakers")
	end,

	["catching a drop finishes the drop goal"] = function()
		T.equal(ids(GoalCheck.advance(FRAT, {}, {}, { kind = "drop" })), "frat_drop")
	end,

	["a finished goal never pays twice"] = function()
		T.equal(ids(GoalCheck.advance(FRAT, { frat_collect = true }, {}, { kind = "collect" })), "")
	end,

	["the frat club is done once all of Max's goals are"] = function()
		T.equal(GoalCheck.allDone(FRAT, { frat_collect = true, frat_speakers = true }), false)
		T.equal(
			GoalCheck.allDone(FRAT, { frat_door = true, frat_collect = true, frat_speakers = true, frat_drop = true }),
			true
		)
	end,

	["letting guests in counts for the door goal, and only on the last one"] = function()
		local progress = {}
		T.equal(ids(GoalCheck.advance(FRAT, {}, progress, { kind = "checkin" })), "")
		T.equal(ids(GoalCheck.advance(FRAT, {}, progress, { kind = "checkin" })), "")
		T.equal(ids(GoalCheck.advance(FRAT, {}, progress, { kind = "checkin" })), "frat_door")
	end,

	["counted goals finish on their last count and show how far along they are"] = function()
		local progress = {}
		local perfect = Goals.house.goals[1]
		T.equal(perfect.id, "house_perfect")
		T.equal(ids(GoalCheck.advance(Goals.house, {}, progress, { kind = "perfect" })), "")
		T.equal(ids(GoalCheck.advance(Goals.house, {}, progress, { kind = "perfect" })), "")
		T.equal(GoalCheck.count(perfect, progress, 0), 2)
		T.equal(ids(GoalCheck.advance(Goals.house, {}, progress, { kind = "perfect" })), "house_perfect")
		T.equal(GoalCheck.count(perfect, progress, 0), 3)
	end,

	["owning tracks counts what the player owns, not purchases"] = function()
		local warehouse = Goals.warehouse
		T.equal(ids(GoalCheck.advance(warehouse, {}, {}, { kind = "tracks", tracksOwned = 4 })), "")
		T.equal(ids(GoalCheck.advance(warehouse, {}, {}, { kind = "tracks", tracksOwned = 5 })), "warehouse_tracks")
		T.equal(GoalCheck.count(warehouse.goals[1], {}, 7), 5, "never past the goal")
	end,

	["booking counts any DJ, or only the goal's own one"] = function()
		T.equal(ids(GoalCheck.advance(Goals.house, {}, {}, { kind = "book", djId = "dj_kiko" })), "house_book")
		T.equal(ids(GoalCheck.advance(Goals.karaoke, {}, {}, { kind = "book", djId = "dj_kiko" })), "")
		T.equal(ids(GoalCheck.advance(Goals.karaoke, {}, {}, { kind = "book", djId = "dj_mira" })), "karaoke_book")
	end,

	["a guest goal names a real rarity that can come by its floor"] = function()
		local found = 0
		for index, location in Locations do
			for _, goal in Goals[location.id].goals do
				if goal.kind == "guest" then
					found += 1
					local tier = GuestRarity.byId[goal.target :: any]
					T.truthy(tier, goal.id .. " names a rarity")
					T.truthy(tier.firstFloor <= index, goal.id .. " can come by floor " .. index)
				end
			end
		end
		T.equal(found, 3, "gym_vip, warehouse_vips and arcade_vips")
	end,

	["an epic guest finishes the gym's goal, a better one too, a rare one doesn't"] = function()
		T.equal(Goals.gym.goals[1].id, "gym_vip")
		T.equal(Goals.gym.goals[1].text, "Let in an epic guest")
		T.equal(ids(GoalCheck.advance(Goals.gym, {}, {}, { kind = "guest", rarity = "rare" })), "")
		T.equal(ids(GoalCheck.advance(Goals.gym, {}, {}, { kind = "guest", rarity = "epic" })), "gym_vip")
		T.equal(ids(GoalCheck.advance(Goals.gym, {}, {}, { kind = "guest", rarity = "legendary" })), "gym_vip")
		T.equal(ids(GoalCheck.advance(Goals.gym, {}, {}, { kind = "guest" })), "", "no rarity, no goal")
		T.equal(ids(GoalCheck.advance(Goals.gym, {}, {}, { kind = "checkin" })), "", "a plain check-in is not it")
	end,

	["the warehouse wants a legendary guest, the arcade three epic ones"] = function()
		T.equal(Goals.warehouse.goals[2].id, "warehouse_vips")
		T.equal(Goals.warehouse.goals[2].text, "Let in a legendary guest")
		T.equal(ids(GoalCheck.advance(Goals.warehouse, {}, {}, { kind = "guest", rarity = "epic" })), "")
		T.equal(
			ids(GoalCheck.advance(Goals.warehouse, {}, {}, { kind = "guest", rarity = "legendary" })),
			"warehouse_vips"
		)
		T.equal(
			ids(GoalCheck.advance(Goals.warehouse, {}, {}, { kind = "guest", rarity = "secret" })),
			"warehouse_vips"
		)
		local progress = {}
		T.equal(ids(GoalCheck.advance(Goals.arcade, {}, progress, { kind = "guest", rarity = "epic" })), "")
		T.equal(ids(GoalCheck.advance(Goals.arcade, {}, progress, { kind = "guest", rarity = "rare" })), "")
		T.equal(ids(GoalCheck.advance(Goals.arcade, {}, progress, { kind = "guest", rarity = "legendary" })), "")
		T.equal(ids(GoalCheck.advance(Goals.arcade, {}, progress, { kind = "guest", rarity = "epic" })), "arcade_vips")
	end,
}
