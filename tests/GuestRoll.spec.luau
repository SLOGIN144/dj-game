--!strict
local Rng = require(game:GetService("ReplicatedStorage").Shared.Util.Rng)
local T = require(script.Parent.TestUtil)

return {
	["Rng.nextNumber stays from 0 up to, but never reaching, 1, and follows its seed"] = function()
		local a, b = Rng.new(11), Rng.new(11)
		for _ = 1, 2000 do
			local x = a:nextNumber()
			T.truthy(x >= 0 and x < 1, tostring(x))
			T.equal(x, b:nextNumber())
		end
		T.truthy(Rng.new(1):nextNumber() ~= Rng.new(2):nextNumber(), "other seeds differ")
	end,
}
