--!strict
-- How guests look to the owner and to visitors, as rules without Studio (docs/superpowers/specs/2026-11-17-guests-who-
-- stay-design.md, "Seeing who is special"): who is drawn first within the render budget, what a tag says, the odds
-- line, a notice, the spinning notes' maths, and the check of a payload the server sent. The numbers are in
-- Config/GuestView; the screens that use this are Controllers/Guests, Controllers/GuestOrbits, UI/GuestTag and
-- UI/GuestList.

local Format = require(script.Parent.Format)
local GuestConfig = require(script.Parent.Parent.Config.Guests)
local GuestIncome = require(script.Parent.Parent.Economy.GuestIncome)
local GuestRarity = require(script.Parent.Parent.Config.GuestRarity)
local Locations = require(script.Parent.Parent.Config.Locations)
local Types = require(script.Parent.Parent.Types)
local View = require(script.Parent.Parent.Config.GuestView)

local GuestView = {}

export type Tag = { title: string, detail: string, rate: string }

local function rank(guest: Types.Guest): number
	return GuestRarity.index[guest.rarity] or 1
end

-- Rarest first; then the one that earns more; then the lower number.
local function before(a: Types.Guest, b: Types.Guest): boolean
	local rankA, rankB = rank(a), rank(b)
	if rankA ~= rankB then
		return rankA > rankB
	end
	local earnA, earnB = GuestIncome.perSecond(a), GuestIncome.perSecond(b)
	if earnA ~= earnB then
		return earnA > earnB
	end
	return a.id < b.id
end

-- A sorted copy of `guests`, the one drawn first at the front.
function GuestView.drawOrder(guests: { Types.Guest }): { Types.Guest }
	local copy = table.clone(guests)
	table.sort(copy, before)
	return copy
end

-- Which guests (by number) get drawn when only `allowed` can be: the rarest of the room and the line together.
function GuestView.wanted(inside: { Types.Guest }, line: { Types.Guest }, allowed: number): { [number]: boolean }
	local all: { Types.Guest } = {}
	for _, guest in inside do
		table.insert(all, guest)
	end
	for _, guest in line do
		table.insert(all, guest)
	end
	local picked: { [number]: boolean } = {}
	for index, guest in GuestView.drawOrder(all) do
		if index > allowed then
			break
		end
		picked[guest.id] = true
	end
	return picked
end

function GuestView.scaleOf(guest: Types.Guest): number
	return GuestRarity.byId[guest.rarity].scale
end

-- The index of the rig that dresses this guest: its saved look, counted round if there are fewer rigs.
function GuestView.lookIndex(guest: Types.Guest, rigCount: number): number
	return (guest.look - 1) % rigCount + 1
end

-- Whether a guest fits a seat `seatWidth` studs wide. A seat's width is made for the widest look with its arms out
-- (View.armSpan at scale 1), so that is what is scaled. A bigger guest dances instead of sitting.
function GuestView.fitsSeat(guest: Types.Guest, seatWidth: number): boolean
	return View.armSpan * GuestView.scaleOf(guest) <= seatWidth + 1e-6
end

-- The role's shown name; "Guest" for a common.
function GuestView.roleName(guest: Types.Guest): string
	local id = GuestRarity.byId[guest.rarity].roles[guest.role]
	if not id then
		return "Guest"
	end
	return GuestRarity.roleNames[id] or id
end

local function capital(word: string): string
	return string.upper(string.sub(word, 1, 1)) .. string.sub(word, 2)
end

local function percent(value: number): string
	local text = string.gsub(string.format("%.1f", value), "%.0$", "")
	return text .. "%"
end

-- "Epic Streamer", or "Common guest".
function GuestView.title(guest: Types.Guest): string
	if guest.rarity == "common" then
		return "Common guest"
	end
	return capital(guest.rarity) .. " " .. GuestView.roleName(guest)
end

-- "Floor 3: Laundromat".
function GuestView.floorName(guest: Types.Guest): string
	local location = Locations[guest.floor]
	if location then
		return string.format("Floor %d: %s", guest.floor, location.name)
	end
	return string.format("Floor %d", guest.floor)
end

-- "$1.9/s": what a guest earns, with no plus sign (Format.rate has one).
function GuestView.rateText(perSecond: number): string
	return (string.gsub(Format.rate(perSecond), "^%+", ""))
end

-- "+$0.6/s" or "-$2/s": what a swap changes.
function GuestView.gainText(gain: number): string
	if gain >= 0 then
		return "+" .. GuestView.rateText(gain)
	end
	return "-" .. GuestView.rateText(-gain)
end

function GuestView.tag(guest: Types.Guest): Tag
	return {
		title = GuestView.title(guest),
		detail = GuestView.floorName(guest),
		rate = GuestView.rateText(GuestIncome.perSecond(guest)),
	}
end

-- What the newcomer earns minus what the guest sent home earned (per second).
function GuestView.swapGain(newcomer: Types.Guest, goesHome: Types.Guest): number
	return GuestIncome.perSecond(newcomer) - GuestIncome.perSecond(goesHome)
end

-- Sending a rare-or-better guest home from the guest list takes a second press.
function GuestView.needsConfirm(guest: Types.Guest): boolean
	return guest.rarity ~= "common"
end

-- "Common 80%  ·  Rare 15%": the rarities with a chance above 0, in the table's order.
function GuestView.oddsLine(odds: { [Types.Rarity]: number }): string
	local parts: { string } = {}
	for _, tier in GuestRarity.tiers do
		local chance = odds[tier.id] or 0
		if chance > 0 then
			table.insert(parts, capital(tier.id) .. " " .. percent(chance))
		end
	end
	return table.concat(parts, "  ·  ")
end

-- The line for a guest who joined a line, in the rarity's colour; "" for a common (no announcement).
function GuestView.noticeLine(guest: Types.Guest, ownerName: string, mine: boolean): string
	if guest.rarity == "common" then
		return ""
	end
	local whose = if mine then "your" else ownerName .. "'s"
	return string.format("%s joined %s line!", GuestView.title(guest), whose)
end

-- The Config/Sounds key to play for it, or nil.
function GuestView.noticeSound(rarity: Types.Rarity): string?
	return View.noticeSounds[rarity]
end

local function whole(value: unknown, low: number, high: number): number?
	if type(value) ~= "number" or value % 1 ~= 0 or value < low or value > high then
		return nil
	end
	return value
end

-- A Types.Guest from a value the server sent, or nil when anything is off (a client never trusts a shape).
function GuestView.validGuest(value: unknown): Types.Guest?
	if type(value) ~= "table" then
		return nil
	end
	local raw = value :: { [string]: unknown }
	local rarity = raw.rarity
	local tier = if type(rarity) == "string" then GuestRarity.byId[rarity :: Types.Rarity] else nil
	if not tier then
		return nil
	end
	local id = whole(raw.id, 1, 1e9)
	local floor = whole(raw.floor, 1, #Locations)
	local role = whole(raw.role, 0, #tier.roles)
	local look = whole(raw.look, 1, #GuestConfig.outfits)
	if not id or not floor or not role or not look then
		return nil
	end
	if (tier.id == "common") ~= (role == 0) then
		return nil
	end
	return { id = id, floor = floor, rarity = tier.id, role = role, look = look }
end

-- The plot's "QueueGiveUp" (one server time per guest in line, empty for a guest with no patience) as a map from the
-- place in the line (1 = first) to the time; a blank has no entry.
function GuestView.parseGiveUps(text: string): { [number]: number }
	local result: { [number]: number } = {}
	local index = 0
	for entry in string.gmatch(text .. ",", "([^,]*),") do
		index += 1
		local time = tonumber(entry)
		if time then
			result[index] = time
		end
	end
	return result
end

return GuestView
