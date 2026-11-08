--!strict
-- The rules for hiring staff (Config/Staff), pure so they're tested. A floor's staff is a map of role
-- id to level (1 to 3); hiring buys the next level.

local Locations = require(script.Parent.Parent.Config.Locations)
local Pricing = require(script.Parent.Pricing)
local StaffConfig = require(script.Parent.Parent.Config.Staff)

local Staff = {}

export type Hired = { [string]: number }

function Staff.find(roleId: string): StaffConfig.Role?
	for _, role in StaffConfig do
		if role.id == roleId then
			return role
		end
	end
	return nil
end

function Staff.maxLevel(role: StaffConfig.Role): number
	return #role.priceSeconds
end

-- The level the next hire buys, or nil when the role is at its top level.
function Staff.nextLevel(role: StaffConfig.Role, hired: Hired): number?
	local level = (hired[role.id] or 0) + 1
	return if level <= Staff.maxLevel(role) then level else nil
end

-- What a level of a role costs on this floor: seconds of the floor's finished income.
function Staff.price(role: StaffConfig.Role, level: number, locationId: string): number
	return math.floor(Pricing.endIncome(locationId) * role.priceSeconds[level] + 0.5)
end

-- Seconds between two jobs at the role's current level, or nil when nobody is hired.
function Staff.every(role: StaffConfig.Role, hired: Hired): number?
	local level = hired[role.id]
	return if level then role.every[level] else nil
end

-- The bonus a role gives at its current level on this floor (0 when nobody is hired): extra guests
-- for the bouncer, a share of collected cash for the cashier.
function Staff.bonus(roleId: string, hired: Hired): number
	local role = Staff.find(roleId)
	local level = hired[roleId]
	return if role and level then role.bonus[level] or 0 else 0
end

-- A level's bonus as a short line for the shop ("+2 guests", "+5% register cash"), or nil for none.
function Staff.bonusText(role: StaffConfig.Role, level: number): string?
	local bonus = role.bonus[level] or 0
	if bonus <= 0 then
		return nil
	end
	local percent = math.floor(bonus * 100 + 0.5)
	if role.bonusKind == "guests" then
		return string.format("+%d guests", bonus)
	elseif role.bonusKind == "income" then
		return string.format("+%d%% income", percent)
	elseif role.bonusKind == "tip" then
		return string.format("+%d%% VIP tips", percent)
	elseif role.bonusKind == "sodaTip" then
		return string.format("+%d%% soda tips", percent)
	end
	return string.format("+%d%% register cash", percent)
end

-- Whether a role works on this floor: one that deals with an event only where that event happens.
function Staff.worksOn(role: StaffConfig.Role, locationId: string): boolean
	local event = role.event
	if not event then
		return true
	end
	for _, location in Locations do
		if location.id == locationId then
			return table.find(location.events, event) ~= nil
		end
	end
	return false
end

-- Whether the next level can be hired with `cash`, and why not ("unknown", "notHere", "max", "cash").
function Staff.refusal(roleId: string, hired: Hired, cash: number, locationId: string): string?
	local role = Staff.find(roleId)
	if not role then
		return "unknown"
	end
	if not Staff.worksOn(role, locationId) then
		return "notHere"
	end
	local level = Staff.nextLevel(role, hired)
	if not level then
		return "max"
	end
	if cash < Staff.price(role, level, locationId) then
		return "cash"
	end
	return nil
end

-- Any loaded value as valid staff: known roles only, whole levels from 1 to the top.
function Staff.clean(raw: unknown): Hired
	local hired: Hired = {}
	if typeof(raw) ~= "table" then
		return hired
	end
	for roleId, level in raw :: { [any]: any } do
		local role = if typeof(roleId) == "string" then Staff.find(roleId) else nil
		if role and typeof(level) == "number" and level == level then
			local whole = math.floor(level)
			if whole >= 1 then
				hired[role.id] = math.min(whole, Staff.maxLevel(role))
			end
		end
	end
	return hired
end

return Staff
