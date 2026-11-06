--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapRules = require(ReplicatedStorage.Shared.Util.MapRules)
local T = require(script.Parent.TestUtil)

local MOVE: MapRules.Move = { walkSpeed = 16, jumpHeight = 7.2, gravity = 196.2, safety = 0.85 }

local function cell(gx: number, y: number): MapRules.Cell
	return { gx = gx, gz = 0, y = y, name = "cell" .. gx }
end

return {
	["a flat jump carries as far as the numbers say"] = function()
		T.near(MapRules.jumpReach(MOVE), 8.67, 0.01)
	end,

	["a jump can't land higher than it goes"] = function()
		T.equal(MapRules.airTime(MOVE, 8), nil)
		T.equal(MapRules.canCross(0, 7, 2, MOVE), false, "above what a normal player manages")
		T.truthy(MapRules.canCross(0, 6, 2, MOVE), "a step up within the jump")
	end,

	["distance is held to the safe share of a jump"] = function()
		T.truthy(MapRules.canCross(0, 0, 7, MOVE))
		T.equal(MapRules.canCross(0, 0, 8, MOVE), false, "a perfect jump only")
	end,

	["a drop carries further than a flat jump"] = function()
		T.truthy(MapRules.canCross(10, 0, 9, MOVE))
	end,

	["reach follows a walk and stops at a wide gap"] = function()
		local cells = { cell(0, 0), cell(1, 0), cell(2, 0), cell(10, 0) }
		local result = MapRules.reach(cells, { 1 }, 2, MOVE)
		T.truthy(result.reached[3])
		T.equal(result.reached[4], nil, "16 studs is too far to jump")
	end,

	["a pit lets you in but not back out"] = function()
		local cells = { cell(0, 0), cell(1, -20) }
		local result = MapRules.reach(cells, { 1 }, 2, MOVE)
		T.truthy(result.reached[2], "you can fall in")
		T.equal(result.canReturn[2], nil, "you can't climb out")
		T.near(result.maxDrop, 20)
	end,

	["high ground stays out of reach without a step up"] = function()
		local cells = { cell(0, 0), cell(1, 20) }
		local result = MapRules.reach(cells, { 1 }, 2, MOVE)
		T.equal(result.reached[2], nil)
		T.truthy(result.canReturn[2], "dropping back down still works")
		T.near(result.maxDrop, 0, nil, "a drop nobody can get to doesn't count")
	end,

	["a wall between two spots blocks the way"] = function()
		local cells = { cell(0, 0), cell(1, 0) }
		local result = MapRules.reach(cells, { 1 }, 2, MOVE, function()
			return false
		end)
		T.equal(result.reached[2], nil)
	end,

	["a fall's time follows gravity"] = function()
		T.near(MapRules.fallTime(19.62, 196.2), math.sqrt(0.2))
		T.equal(MapRules.fallTime(-1, 196.2), 0)
	end,
}
