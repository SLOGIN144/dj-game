--!strict
-- While the owner is away (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md): the club earns a share
-- of its income per second for up to Balance.Away.maxSeconds, and one door roll per Balance.Away.rollSeconds
-- brings rare guests to a VIP line. `claim` turns a loaded save into the settled save that Services/PlayerData
-- writes before anything is paid. Pure: the clock and the seed come in as numbers. Server time only (os.time()),
-- never the client's (vault: "Retention and Return Hooks").

local Balance = require(script.Parent.Parent.Config.Balance)
local GuestIncome = require(script.Parent.GuestIncome)
local GuestRoll = require(script.Parent.GuestRoll)
local Income = require(script.Parent.Income)
local Locations = require(script.Parent.Parent.Config.Locations)
local Rng = require(script.Parent.Parent.Util.Rng)
local SaveSchema = require(script.Parent.Parent.Data.SaveSchema)
local Types = require(script.Parent.Parent.Types)

local Away = {}

-- What the owner is told: the time counted, the cash paid, and the guests now waiting in the VIP line.
export type Report = { seconds: number, cash: number, vip: number }

type Entry = { guest: Types.Guest, earns: number, order: number, fresh: boolean }

-- Seconds of the time away that count: 0 for a save that was never saved (`awayAt` 0), 0 for a clock that went
-- backwards, at most Balance.Away.maxSeconds.
function Away.seconds(awayAt: number, now: number): number
	if awayAt <= 0 then
		return 0
	end
	return math.clamp(now - awayAt, 0, Balance.Away.maxSeconds)
end

-- The whole dollars the club earns in `seconds` at `incomePerSecond`.
function Away.cash(incomePerSecond: number, seconds: number): number
	return math.floor(math.max(0, incomePerSecond) * Balance.Away.share * seconds)
end

-- How many door rolls the time away brings.
function Away.rolls(seconds: number): number
	return math.floor(seconds / Balance.Away.rollSeconds)
end

-- The best Balance.Away.vipLineMax entries: highest earnings first, and for equal earnings the earlier one, so a
-- new guest never pushes out an equal one who was already waiting.
local function top(entries: { Entry }): { Entry }
	table.sort(entries, function(a, b)
		if a.earns ~= b.earns then
			return a.earns > b.earns
		end
		return a.order < b.order
	end)
	local kept: { Entry } = {}
	for index = 1, math.min(#entries, Balance.Away.vipLineMax) do
		kept[index] = entries[index]
	end
	return kept
end

function Away.best(guests: { Types.Guest }): { Types.Guest }
	local entries: { Entry } = {}
	for index, guest in guests do
		entries[index] = { guest = guest, earns = GuestIncome.perSecond(guest), order = index, fresh = false }
	end
	local result: { Types.Guest } = {}
	for index, entry in top(entries) do
		result[index] = entry.guest
	end
	return result
end

-- The VIP line after `seconds` away: one door roll (luck 1, the floor's odds) for every Balance.Away.rollSeconds,
-- the rare and better results merged with the guests already waiting, the best Balance.Away.vipLineMax kept.
-- Returns the line (ids 1..n) and how many of its guests are new.
function Away.vipLine(rng: Rng.Rng, floor: number, seconds: number, waiting: { Types.Guest }): ({ Types.Guest }, number)
	-- Warm the seed up, as GuestLine.new does: a small seed's first draws are tiny and would all roll the same.
	for _ = 1, 4 do
		rng:nextNumber()
	end
	local entries: { Entry } = {}
	for index, guest in waiting do
		table.insert(entries, { guest = guest, earns = GuestIncome.perSecond(guest), order = index, fresh = false })
	end
	for roll = 1, Away.rolls(seconds) do
		local rolled = GuestRoll.guest(rng, roll, floor, 1)
		if rolled.rarity ~= "common" then
			table.insert(
				entries,
				{ guest = rolled, earns = GuestIncome.perSecond(rolled), order = #waiting + roll, fresh = true }
			)
		end
	end
	local line: { Types.Guest } = {}
	local joined = 0
	for index, entry in top(entries) do
		local member = table.clone(entry.guest)
		member.id = index
		line[index] = member
		if entry.fresh then
			joined += 1
		end
	end
	return line, joined
end

local function floorOf(locationId: string): number
	for index, location in Locations do
		if location.id == locationId then
			return index
		end
	end
	return 1
end

-- The save a joining player is settled to: `awayAt` is now, the VIP line holds the guests who came, and the cash
-- is added to the register (past its cap: Register.fill leaves an amount above the cap alone). The caller writes
-- this whole save at once, so the mark and the cash can't come apart. `news` is false when there is nothing to
-- pay or tell. Less time away than Balance.Away.minSeconds (a quick rejoin, a server hop) counts as none: no cash,
-- no rolls, no news. A brand-new save (SaveSchema.isBrandNew) gets no rolls either: a VIP guest would come before
-- the game is learnt and would take away the guaranteed first rare guest, since a filled vipLine is no longer brand
-- new. `saved` is not changed. Guests are converted with plan 2's SaveSchema.guestsFromSaved and guestsToSaved.
function Away.claim(saved: SaveSchema.SaveData, now: number, seed: number): (SaveSchema.SaveData, Report, boolean)
	local away = Away.seconds(saved.awayAt, now)
	local seconds = if away >= Balance.Away.minSeconds then away else 0
	local bought: { [string]: boolean } = {}
	for _, id in saved.boughtItems do
		bought[id] = true
	end
	local perSecond = Income.perSecond(saved.location, bought)
		+ GuestIncome.total(SaveSchema.guestsFromSaved(saved.guests))
	local cash = Away.cash(perSecond, seconds)
	local rollSeconds = if SaveSchema.isBrandNew(saved) then 0 else seconds
	local line, joined =
		Away.vipLine(Rng.new(seed), floorOf(saved.location), rollSeconds, SaveSchema.guestsFromSaved(saved.vipLine))
	local settled = table.clone(saved)
	settled.awayAt = now
	settled.register = saved.register + cash
	settled.vipLine = SaveSchema.guestsToSaved(line)
	return settled, { seconds = seconds, cash = cash, vip = #line }, cash >= 1 or joined > 0
end

-- "3h 12m", "45m", "40s"; "8h+" at the cap (the club earned for 8 hours, the player was away at least that).
function Away.duration(seconds: number): string
	local whole = math.floor(seconds)
	if whole >= Balance.Away.maxSeconds then
		return string.format("%dh+", math.floor(Balance.Away.maxSeconds / 3600))
	end
	if whole >= 3600 then
		local hours = math.floor(whole / 3600)
		local minutes = math.floor(whole % 3600 / 60)
		return if minutes > 0 then string.format("%dh %dm", hours, minutes) else string.format("%dh", hours)
	end
	if whole >= 60 then
		return string.format("%dm", math.floor(whole / 60))
	end
	return string.format("%ds", whole)
end

function Away.vipText(count: number): string
	return string.format("%d %s in the VIP line", count, if count == 1 then "guest" else "guests")
end

return Away
