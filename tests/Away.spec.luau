--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Away = require(Shared.Economy.Away)
local Balance = require(Shared.Config.Balance)
local GuestIncome = require(Shared.Economy.GuestIncome)
local GuestRarity = require(Shared.Config.GuestRarity)
local Income = require(Shared.Economy.Income)
local Items = require(Shared.Config.Items)
local Register = require(Shared.Economy.Register)
local Rng = require(Shared.Util.Rng)
local SaveSchema = require(Shared.Data.SaveSchema)
local T = require(script.Parent.TestUtil)
local Types = require(Shared.Types)

local NOW = 1_800_000_000
local HOUR = 3600

-- A save with every item of its floor bought, that was last saved at `awayAt`.
local function savedAt(awayAt: number): SaveSchema.SaveData
	local data = SaveSchema.default()
	local items: { Types.Item } = Items[data.location] or {}
	local ids = {}
	for _, item in items do
		table.insert(ids, item.id)
	end
	data.boughtItems = ids
	data.awayAt = awayAt
	return data
end

local function incomeOf(data: SaveSchema.SaveData): number
	local bought: { [string]: boolean } = {}
	for _, id in data.boughtItems do
		bought[id] = true
	end
	return Income.perSecond(data.location, bought)
end

local function guest(id: number, floor: number, rarity: Types.Rarity): Types.Guest
	return { id = id, floor = floor, rarity = rarity, role = if rarity == "common" then 0 else 1, look = 1 }
end

return {
	["time away is clamped to the cap, and is 0 for a new save or a clock that went backwards"] = function()
		T.equal(Away.seconds(0, NOW), 0, "awayAt 0: never saved")
		T.equal(Away.seconds(NOW - 100, NOW), 100)
		T.equal(Away.seconds(NOW, NOW), 0, "no time at all")
		T.equal(Away.seconds(NOW - 10 * HOUR, NOW), Balance.Away.maxSeconds, "capped")
		T.equal(Away.seconds(NOW + 500, NOW), 0, "the clock went backwards")
		T.equal(Away.seconds(NOW + 100 * HOUR, NOW), 0, "a save from the far future")
	end,

	["the cash is a share of the income per second, never negative"] = function()
		T.equal(Away.cash(10, 100), math.floor(10 * Balance.Away.share * 100))
		T.equal(Away.cash(0, 5000), 0)
		T.equal(Away.cash(-5, 5000), 0, "negative income pays nothing")
		T.equal(Away.cash(10, 0), 0)
		-- At the cap the pay is what 8 hours at the share gives, and no more.
		T.equal(
			Away.cash(1, Away.seconds(NOW - 99 * HOUR, NOW)),
			math.floor(Balance.Away.share * Balance.Away.maxSeconds)
		)
	end,

	["there is one door roll for every full rollSeconds away"] = function()
		T.equal(Away.rolls(0), 0)
		T.equal(Away.rolls(Balance.Away.rollSeconds - 1), 0)
		T.equal(Away.rolls(Balance.Away.rollSeconds), 1)
		T.equal(Away.rolls(Balance.Away.rollSeconds * 2.5), 2)
		T.equal(Away.rolls(Balance.Away.maxSeconds), math.floor(Balance.Away.maxSeconds / Balance.Away.rollSeconds))
	end,

	["the best guests by earnings stay, and a tie keeps the one who was first"] = function()
		local pool = {
			guest(1, 1, "rare"),
			guest(2, 1, "epic"),
			guest(3, 1, "rare"),
			guest(4, 1, "legendary"),
			guest(5, 1, "rare"),
		}
		local best = Away.best(pool)
		T.equal(#best, Balance.Away.vipLineMax)
		T.equal(best[1].rarity, "legendary")
		T.equal(best[2].rarity, "epic")
		T.equal(best[3].id, 1, "the first of the rares wins the tie")
		T.equal(#Away.best({}), 0)
	end,

	["the VIP line only holds rare or better guests, best first, and never too many"] = function()
		local any = false
		for seed = 1, 60 do
			local line = Away.vipLine(Rng.new(seed), 5, Balance.Away.maxSeconds, {})
			T.truthy(#line <= Balance.Away.vipLineMax, "cap, seed " .. seed)
			for index, member in line do
				T.truthy(member.rarity ~= "common", "no commons, seed " .. seed)
				T.equal(member.id, index, "ids follow the line")
				if index > 1 then
					T.truthy(GuestIncome.perSecond(line[index - 1]) >= GuestIncome.perSecond(member), "best first")
				end
				any = true
			end
		end
		T.truthy(any, "24 rolls on floor 5 find a rare guest for some seed")
	end,

	["new guests never push out equal ones who were already waiting"] = function()
		-- On floor 1 nothing above rare can come, so every rolled guest earns what a waiting rare earns.
		local waiting = { guest(1, 1, "rare"), guest(2, 1, "rare"), guest(3, 1, "rare") }
		for seed = 1, 30 do
			local line, joined = Away.vipLine(Rng.new(seed), 1, Balance.Away.maxSeconds, waiting)
			T.equal(#line, 3)
			T.equal(joined, 0, "nobody new, seed " .. seed)
		end
		local same, joined = Away.vipLine(Rng.new(1), 1, 0, waiting)
		T.equal(#same, 3, "no time away: the line stays")
		T.equal(joined, 0)
	end,

	["a claim pays the cash into the register, moves awayAt to now and leaves the input alone"] = function()
		local data = savedAt(NOW - 3 * HOUR)
		data.register = 50
		local settled, report, news = Away.claim(data, NOW, 7)
		local expected = math.floor(incomeOf(data) * Balance.Away.share * (3 * HOUR))
		T.truthy(expected > 0, "the test club earns something")
		T.equal(report.seconds, 3 * HOUR)
		T.equal(report.cash, expected)
		T.equal(settled.register, 50 + expected)
		T.equal(settled.awayAt, NOW)
		T.equal(news, true)
		T.equal(#settled.vipLine, report.vip)
		T.equal(data.register, 50, "the loaded save is not changed")
		T.equal(data.awayAt, NOW - 3 * HOUR, "the loaded save is not changed")
	end,

	["a claim for a new save pays nothing and says nothing"] = function()
		local data = savedAt(0)
		local settled, report, news = Away.claim(data, NOW, 7)
		T.equal(report.cash, 0)
		T.equal(report.seconds, 0)
		T.equal(news, false)
		T.equal(settled.register, data.register)
		T.equal(settled.awayAt, NOW, "the next save starts counting from now")
	end,

	["a claim cannot be paid twice"] = function()
		local first = Away.claim(savedAt(NOW - 5 * HOUR), NOW, 3)
		local again, report, news = Away.claim(first, NOW, 4)
		T.equal(report.cash, 0)
		T.equal(news, false)
		T.equal(again.register, first.register)
	end,

	["a clock that went backwards pays nothing and resets awayAt"] = function()
		local settled, report, news = Away.claim(savedAt(NOW + 2 * HOUR), NOW, 5)
		T.equal(report.cash, 0)
		T.equal(news, false)
		T.equal(settled.awayAt, NOW)
	end,

	["more than the cap away pays only the cap"] = function()
		local week = select(2, Away.claim(savedAt(NOW - 7 * 24 * HOUR), NOW, 9))
		local cap = select(2, Away.claim(savedAt(NOW - Balance.Away.maxSeconds), NOW, 9))
		T.equal(week.cash, cap.cash)
		T.equal(week.seconds, Balance.Away.maxSeconds)
	end,

	["the guests inside add to the income that is paid"] = function()
		local without = savedAt(NOW - 3 * HOUR)
		local with = savedAt(NOW - 3 * HOUR)
		local rare = { floor = 1, rarity = GuestRarity.index.rare, role = 1, look = 1 }
		with.guests = { rare }
		local extra = GuestIncome.perSecond(guest(1, 1, "rare"))
		local expected = math.floor((incomeOf(without) + extra) * Balance.Away.share * (3 * HOUR))
		T.equal(select(2, Away.claim(with, NOW, 1)).cash, expected)
		T.truthy(select(2, Away.claim(with, NOW, 1)).cash > select(2, Away.claim(without, NOW, 1)).cash)
	end,

	["paid cash above the register's cap is kept, not cut back"] = function()
		local income = 10
		local cap = Register.capacity(income, false)
		T.equal(Register.fill(cap + 5000, income, 30, false), cap + 5000)
	end,

	["less than minSeconds away claims nothing, says nothing and writes nothing new"] = function()
		local data = savedAt(NOW - (Balance.Away.minSeconds - 1))
		data.register = 12
		local settled, report, news = Away.claim(data, NOW, 7)
		T.equal(report.cash, 0)
		T.equal(report.seconds, 0, "a quick rejoin counts no time")
		T.equal(news, false)
		T.equal(settled.register, 12)
		T.equal(#settled.vipLine, #data.vipLine)
		-- At exactly minSeconds the time counts (cash may still be under $1 for a tiny club).
		local _, onTime = Away.claim(savedAt(NOW - Balance.Away.minSeconds), NOW, 7)
		T.equal(onTime.seconds, Balance.Away.minSeconds)
	end,

	["what a claim writes is a save that sanitize keeps"] = function()
		local kept = false
		for seed = 1, 40 do
			local settled = Away.claim(savedAt(NOW - 8 * HOUR), NOW, seed)
			local loaded = SaveSchema.migrate(settled)
			T.equal(#loaded.vipLine, #settled.vipLine, "the VIP line survives the save, seed " .. seed)
			T.equal(loaded.awayAt, NOW)
			kept = kept or #loaded.vipLine > 0
		end
		T.truthy(kept, "some seed finds a VIP guest in 8 hours")
	end,

	["a brand-new save gets no VIP guests for its time away"] = function()
		for seed = 1, 40 do
			local data = SaveSchema.default()
			data.awayAt = NOW - 8 * HOUR
			T.truthy(SaveSchema.isBrandNew(data), "the test save is brand new")
			local settled, report, news = Away.claim(data, NOW, seed)
			T.equal(#settled.vipLine, 0, "nobody waits, seed " .. seed)
			T.equal(report.vip, 0)
			T.equal(report.cash, 0, "a club with nothing in it earns nothing")
			T.equal(news, false)
			T.equal(settled.awayAt, NOW)
			T.truthy(SaveSchema.isBrandNew(settled), "the first rare guest is still owed")
		end
	end,

	["a save that has earned something gets VIP guests for its time away"] = function()
		local found = false
		for seed = 1, 40 do
			local data = SaveSchema.default()
			data.awayAt = NOW - 8 * HOUR
			data.totalEarned = 1
			local _, report = Away.claim(data, NOW, seed)
			found = found or report.vip > 0
		end
		T.truthy(found, "some seed finds a VIP guest in 8 hours")
	end,

	["the card's texts"] = function()
		T.equal(Away.duration(0), "0s")
		T.equal(Away.duration(40), "40s")
		T.equal(Away.duration(2700), "45m")
		T.equal(Away.duration(3 * HOUR), "3h")
		T.equal(Away.duration(3 * HOUR + 12 * 60), "3h 12m")
		T.equal(Away.duration(Balance.Away.maxSeconds), tostring(Balance.Away.maxSeconds / HOUR) .. "h+")
		T.equal(Away.vipText(1), "1 guest in the VIP line")
		T.equal(Away.vipText(3), "3 guests in the VIP line")
	end,
}
