--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Pricing = require(Shared.Economy.Pricing)
local SaveSchema = require(Shared.Data.SaveSchema)
local Staff = require(Shared.Economy.Staff)
local StaffConfig = require(Shared.Config.Staff)
local T = require(script.Parent.TestUtil)

return {
	["every role has three levels that cost more and work faster"] = function()
		local seen = {}
		for _, role in StaffConfig do
			T.truthy(not seen[role.id], "unique " .. role.id)
			seen[role.id] = true
			T.equal(#role.priceSeconds, 3, role.id)
			T.equal(#role.every, 3, role.id)
			for level = 2, 3 do
				T.truthy(role.priceSeconds[level] > role.priceSeconds[level - 1], role.id .. " costs more")
				T.truthy(role.every[level] < role.every[level - 1], role.id .. " works faster")
			end
		end
	end,

	["hiring buys the next level, up to the top"] = function()
		local bouncer = Staff.find("bouncer") :: any
		T.equal(Staff.nextLevel(bouncer, {}), 1)
		T.equal(Staff.nextLevel(bouncer, { bouncer = 2 }), 3)
		T.equal(Staff.nextLevel(bouncer, { bouncer = 3 }), nil)
		T.equal(Staff.every(bouncer, {}), nil, "nobody hired")
		T.equal(Staff.every(bouncer, { bouncer = 1 }), bouncer.every[1])
	end,

	["a level costs seconds of the floor's finished income, so higher floors pay more"] = function()
		local cashier = Staff.find("cashier") :: any
		T.equal(Staff.price(cashier, 1, "frat"), math.floor(Pricing.endIncome("frat") * cashier.priceSeconds[1] + 0.5))
		T.truthy(Staff.price(cashier, 1, "karaoke") > Staff.price(cashier, 1, "frat"))
	end,

	["each reason not to hire is named"] = function()
		local price = Staff.price(Staff.find("bouncer") :: any, 1, "frat")
		T.equal(Staff.refusal("bouncer", {}, price, "frat"), nil)
		T.equal(Staff.refusal("bouncer", {}, price - 1, "frat"), "cash")
		T.equal(Staff.refusal("bouncer", { bouncer = 3 }, 1e12, "frat"), "max")
		T.equal(Staff.refusal("janitor", {}, 1e12, "frat"), "unknown")
	end,

	["levels 2 and 3 each add a bonus you can see, level 1 does the job"] = function()
		for _, role in StaffConfig do
			T.equal(role.bonus[1], 0, role.id .. ": level 1 just does the job")
			T.truthy(role.bonus[2] > 0 and role.bonus[3] > role.bonus[2], role.id .. ": each level adds more")
		end
		T.equal(Staff.bonus("cashier", {}), 0, "nobody hired")
		T.equal(Staff.bonus("cashier", { cashier = 3 }), (Staff.find("cashier") :: any).bonus[3])
		T.equal(Staff.bonusText(Staff.find("cashier") :: any, 2), "+5% register cash")
		T.equal(Staff.bonusText(Staff.find("bouncer") :: any, 3), "+4 guests")
		T.equal(Staff.bonusText(Staff.find("bouncer") :: any, 1), nil)
	end,

	["a role that deals with an event is only hired where it happens, and the host is gone"] = function()
		T.equal(Staff.find("host"), nil, "no VIPs, no host")
		T.equal(Staff.refusal("host", {}, 1e12, "gym"), "unknown")
		T.equal(Staff.worksOn(Staff.find("technician") :: any, "frat"), true, "every floor has a speaker to blow")
		T.equal(Staff.bonusText(Staff.find("technician") :: any, 3), "+6% income")
		for _, role in StaffConfig do
			T.truthy((role.bonusKind :: string) ~= "tip", role.id .. " has no VIP tip bonus")
		end
	end,

	["saved staff is cleaned: known roles, whole levels in range"] = function()
		local hired = Staff.clean({ bouncer = 2.7, cashier = 9, janitor = 1, [5] = 1, host = 2 })
		T.equal(hired.bouncer, 2)
		T.equal(hired.cashier, 3, "capped at the top level")
		T.equal(hired.janitor, nil)
		T.equal(hired.host, nil, "a hired host from an old save is dropped")
		T.equal(Staff.clean("lots").bouncer, nil)
		T.equal(Staff.clean({ bouncer = 0 / 0 }).bouncer, nil)
	end,

	["version 3 saves load with no staff, and staff survives a load"] = function()
		local old = SaveSchema.migrate({ version = 3, cash = 10, location = "frat" })
		T.equal(old.version, SaveSchema.VERSION)
		T.equal(next(old.staff), nil)
		local fresh = SaveSchema.migrate({ version = 4, location = "frat", staff = { bouncer = 2, nobody = 1 } })
		T.equal(fresh.staff.bouncer, 2)
		T.equal(fresh.staff.nobody, nil)
	end,

	["the bartender serves soda and earns more soda tips with each level"] = function()
		local role = Staff.find("bartender")
		T.truthy(role ~= nil)
		if role then
			T.equal(Staff.bonusText(role, 1), nil)
			T.equal(Staff.bonusText(role, 2), "+25% soda tips")
			T.equal(Staff.bonus("bartender", { bartender = 3 }), 0.5)
			T.truthy(Staff.worksOn(role, "frat"), "every floor has a counter")
		end
	end,
}
