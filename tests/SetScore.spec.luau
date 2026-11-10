--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local SetScore = require(Shared.Music.SetScore)
local T = require(script.Parent.TestUtil)

local S = Balance.Set

local function hit(state: SetScore.State, count: number)
	for _ = 1, count do
		SetScore.apply(state, "perfect", 1)
	end
end

return {
	["a pad is graded by how far the press was from the note"] = function()
		T.equal(SetScore.grade("pad", 0.05), "perfect")
		T.equal(SetScore.grade("pad", -S.perfectWindow - 0.01), "good")
		T.equal(SetScore.grade("drop", S.goodWindow + 0.01), "miss")
	end,

	["a filter tick is graded by how far the filter was from its target"] = function()
		T.equal(SetScore.grade("filter", 0.1), "perfect")
		T.equal(SetScore.grade("filter", -0.2), "good")
		T.equal(SetScore.grade("filter", 0.3), "miss")
	end,

	["the combo steps the multiplier up at each threshold"] = function()
		local state = SetScore.new(4)
		hit(state, S.steps[1] - 1)
		T.equal(state.multiplier, 1)
		T.equal(SetScore.apply(state, "perfect", 1), true, "the 8th hit steps up")
		T.equal(state.multiplier, 2)
		hit(state, S.steps[2] - S.steps[1])
		T.equal(state.multiplier, 3)
	end,

	["the multiplier stops at the deck's highest step"] = function()
		local state = SetScore.new(4)
		hit(state, 200)
		T.equal(state.multiplier, 4)
		T.equal(state.top, 4)
	end,

	["a miss drops one step and the combo to that step's threshold, never to zero"] = function()
		local state = SetScore.new(4)
		hit(state, S.steps[2] + 3) -- x3, combo 19
		SetScore.apply(state, "miss", 1)
		T.equal(state.multiplier, 2)
		T.equal(state.combo, S.steps[1])
		T.equal(state.top, 3, "the best step reached is kept")
		SetScore.apply(state, "miss", 1)
		SetScore.apply(state, "miss", 1)
		T.equal(state.multiplier, 1)
		T.equal(state.combo, 0)
	end,

	["a hit scores its weight times its grade times the multiplier"] = function()
		local state = SetScore.new(4)
		SetScore.apply(state, "perfect", 1)
		T.near(state.score, 1)
		SetScore.apply(state, "good", 5)
		T.near(state.score, 1 + 5 * S.goodValue)
	end,

	["the best score is every note perfect"] = function()
		local weights = table.create(30, 1)
		local state = SetScore.new(4)
		hit(state, 30)
		T.near(SetScore.best(weights, 4), state.score)
	end,

	["stars come from the share of the best score, and too little earns none"] = function()
		T.equal(SetScore.stars(0, 100), 0)
		T.equal(SetScore.stars(S.starShares[1] * 100, 100), 1)
		T.equal(SetScore.stars(S.starShares[2] * 100 + 1, 100), 2)
		T.equal(SetScore.stars(100, 100), 3)
		T.equal(SetScore.stars(5, 0), 0, "an empty chart earns nothing")
	end,

	["the server refuses a note reported before it could be played or long after"] = function()
		T.equal(SetScore.onTime(100, 100.1), true)
		T.equal(SetScore.onTime(100, 100 - S.goodWindow - Balance.Boost.clockSlack - 0.01), false)
		local late = 100 + 2 * S.goodWindow + S.reportSeconds + Balance.Boost.lagAllowance
		T.equal(SetScore.onTime(100, late + 0.01), false)
	end,

	["a note is overdue once the server's wait for its report is over"] = function()
		local bound = 100 + 2 * S.goodWindow + S.reportSeconds + Balance.Boost.lagAllowance
		T.equal(SetScore.overdue(100, bound), false)
		T.equal(SetScore.overdue(100, bound + 0.01), true)
	end,

	["a report starts where the server's pointer is, skipping notes already judged"] = function()
		T.equal(SetScore.reportStart(5, 5, 4), 1)
		T.equal(SetScore.reportStart(5, 9, 4), 1) -- ahead: the caller misses the gap
		T.equal(SetScore.reportStart(8, 5, 5), 4) -- 3 notes behind with 5 errors
		T.equal(SetScore.reportStart(10, 5, 5), nil) -- entirely behind
		T.equal(SetScore.reportStart(5, 2.5, 4), nil)
		T.equal(SetScore.reportStart(5, 0, 4), nil)
	end,
}
