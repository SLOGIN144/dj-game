--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local GuestRarity = require(Shared.Config.GuestRarity)
local GuestRoll = require(Shared.Economy.GuestRoll)
local Guests = require(Shared.Config.Guests)
local Rng = require(Shared.Util.Rng)
local T = require(script.Parent.TestUtil)

local function sum(odds: any): number
	local total = 0
	for _, chance in odds do
		total += chance
	end
	return total
end

-- Runs `body` with Balance.Guests.rarityOn set to `value`, then puts it back.
local function withRarityOn(value: boolean, body: () -> ())
	local before = Balance.Guests.rarityOn
	Balance.Guests.rarityOn = value
	local ok, err = pcall(body)
	Balance.Guests.rarityOn = before
	if not ok then
		error(err, 0)
	end
end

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

	["the rarities add up to 100 percent, in order from common, and the save's numbers are 1 to 5"] = function()
		local total = 0
		for position, tier in GuestRarity.tiers do
			total += tier.chance
			T.equal(GuestRarity.byId[tier.id], tier)
			T.equal(GuestRarity.index[tier.id], position)
			T.equal(#tier.roles > 0, tier.id ~= "common", "only a common has no roles: " .. tier.id)
		end
		T.near(total, 100, 1e-9)
		T.equal(#GuestRarity.tiers, 5)
		T.equal(GuestRarity.tiers[1].id, "common")
		T.equal(GuestRarity.tiers[5].id, "secret")
	end,

	["the odds add up to 100 on every floor, with and without luck"] = function()
		for floor = 1, 10 do
			for _, luck in { 1, 1.25, 1.5, 2.5 } do
				T.near(sum(GuestRoll.odds(floor, luck)), 100, 1e-9, string.format("floor %d luck %s", floor, luck))
			end
		end
	end,

	["a locked rarity rolls down to the highest unlocked one below it"] = function()
		local first = GuestRoll.odds(1, 1)
		T.near(first.common, 80, 1e-9)
		T.near(first.rare, 20, 1e-9, "epic, legendary and secret all land on rare on floor 1")
		T.equal(first.epic, 0)
		T.equal(first.legendary, 0)
		T.equal(first.secret, 0)
		local second = GuestRoll.odds(2, 1)
		T.near(second.rare, 15, 1e-9)
		T.near(second.epic, 5, 1e-9, "legendary and secret land on epic on floor 2")
		local third = GuestRoll.odds(3, 1)
		T.near(third.epic, 4, 1e-9)
		T.near(third.legendary, 1, 1e-9, "secret lands on legendary until floor 5")
		local fifth = GuestRoll.odds(5, 1)
		T.near(fifth.legendary, 0.9, 1e-9)
		T.near(fifth.secret, 0.1, 1e-9)
		T.near(fifth.common, 80, 1e-9)
	end,

	["luck only moves chance away from common, and never past 100"] = function()
		local plain: any, lucky: any = GuestRoll.odds(5, 1), GuestRoll.odds(5, 2.5)
		T.truthy(lucky.common < plain.common, "common gives way")
		for _, id in { "rare", "epic", "legendary", "secret" } do
			T.near(lucky[id], plain[id] * 2.5, 1e-9, id)
		end
		T.near(GuestRoll.odds(5, 0.2).common, plain.common, 1e-9, "a luck below 1 counts as 1")
		local huge = GuestRoll.odds(5, 1000)
		T.near(huge.common, 0, 1e-9)
		T.near(sum(huge), 100, 1e-9)
		T.equal(GuestRoll.odds(1, 2.5).epic, 0, "luck can't unlock a locked rarity")
		for floor = 1, 10 do
			for _, luck in { 1, 2.5, 5, 7, 11, 100, 1000, 1e9 } do
				for id, chance in GuestRoll.odds(floor, luck) do
					T.truthy(chance >= 0, string.format("%s is never below 0 (floor %d, luck %s)", id, floor, luck))
				end
			end
		end
	end,

	["with rarity off every guest is common, even the always-rare one"] = function()
		withRarityOn(false, function()
			T.equal(GuestRoll.odds(10, 2.5).common, 100)
			local rng = Rng.new(3)
			for id = 1, 50 do
				T.equal(GuestRoll.guest(rng, id, 10, 2.5, "legendary").rarity, "common")
			end
		end)
	end,

	["a roll lands on a rarity by its place in the odds"] = function()
		T.equal(GuestRoll.rarity(0, 1, 1), "common")
		T.equal(GuestRoll.rarity(0.7999, 1, 1), "common")
		T.equal(GuestRoll.rarity(0.8001, 1, 1), "rare")
		T.equal(GuestRoll.rarity(0.9999999, 1, 1), "rare", "floor 1 has nothing above rare")
		T.equal(GuestRoll.rarity(0.9999999, 10, 1), "secret")
		T.equal(GuestRoll.rarity(0.9995, 5, 1), "secret")
		T.equal(GuestRoll.rarity(0.9985, 5, 1), "legendary")
		T.equal(GuestRoll.rarity(0.97, 5, 1), "epic")
		T.equal(GuestRoll.rarity(0.9, 5, 1), "rare")
	end,

	["many rolls match the odds"] = function()
		local rng = Rng.new(12345)
		local counts: { [string]: number } = { common = 0, rare = 0, epic = 0, legendary = 0, secret = 0 }
		local rolls = 40000
		for _ = 1, rolls do
			local rarity = GuestRoll.rarity(rng:nextNumber(), 5, 1)
			counts[rarity] += 1
		end
		T.near(counts.common / rolls * 100, 80, 1, "common")
		T.near(counts.rare / rolls * 100, 15, 1, "rare")
		T.near(counts.epic / rolls * 100, 4, 0.6, "epic")
		T.truthy(counts.legendary > 0 and counts.legendary < 0.02 * rolls, "legendary is seen, and rare")
	end,

	["a guest has its floor, a look and a role, and a common has no role"] = function()
		local rng = Rng.new(99)
		for id = 1, 400 do
			local floor = id % 10 + 1
			local guest = GuestRoll.guest(rng, id, floor, 1)
			T.equal(guest.id, id)
			T.equal(guest.floor, floor)
			T.truthy(guest.look >= 1 and guest.look <= #Guests.outfits, "look")
			local roles = GuestRarity.byId[guest.rarity].roles
			if #roles == 0 then
				T.equal(guest.role, 0)
			else
				T.truthy(guest.role >= 1 and guest.role <= #roles, "role")
			end
			T.truthy(floor >= GuestRarity.byId[guest.rarity].firstFloor, "never a locked rarity")
		end
	end,

	["the same seed rolls the same guests"] = function()
		local a, b = Rng.new(7), Rng.new(7)
		for id = 1, 30 do
			local x, y = GuestRoll.guest(a, id, 4, 1.5), GuestRoll.guest(b, id, 4, 1.5)
			T.equal(x.rarity, y.rarity)
			T.equal(x.role, y.role)
			T.equal(x.look, y.look)
		end
	end,

	["atLeast raises a lower roll, but never past the floor's locks"] = function()
		local rng = Rng.new(5)
		for id = 1, 200 do
			T.truthy(GuestRoll.guest(rng, id, 1, 1, "rare").rarity ~= "common", "floor 1: rare or better")
		end
		for id = 1, 200 do
			local guest = GuestRoll.guest(rng, id, 1, 1, "legendary")
			T.equal(guest.rarity, "rare", "floor 1 has nothing above rare")
		end
		local ranks = {}
		for id = 1, 400 do
			local guest = GuestRoll.guest(rng, id, 3, 1, "epic")
			T.truthy(GuestRarity.index[guest.rarity] >= GuestRarity.index.epic, "floor 3: epic or better")
			ranks[guest.rarity] = true
		end
		T.truthy(ranks.epic, "an epic comes up")
		T.equal(GuestRoll.guest(rng, 1, 1, 1, "common").floor, 1, "common asks for nothing")
	end,
}
