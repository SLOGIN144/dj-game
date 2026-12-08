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

-- The sockets of the look rig whose own accessory a role's costume replaces, given the sockets the costume's pieces use:
-- a piece on the hair or hat socket takes the look's own hair, a piece on a face socket takes its face accessory (so
-- the promoter's hair and sunglasses are not worn twice). Nothing else is cleared: a costume on the body or feet
-- covers or sits on the look's own clothes.
function GuestView.replacedSockets(costumeSockets: { string }): { [string]: boolean }
	local used: { [string]: boolean } = {}
	for _, socket in costumeSockets do
		used[socket] = true
	end
	local result: { [string]: boolean } = {}
	for _, group in View.socketGroups do
		local hit = false
		for _, socket in group do
			if used[socket] then
				hit = true
				break
			end
		end
		if hit then
			for _, socket in group do
				result[socket] = true
			end
		end
	end
	return result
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

-- `notes`: how many pieces the guest has when its role art brings its own orbit meshes; nil: plain notes by rarity.
-- 0 means the role has art and no orbit, so it gets none (Filip, 2026-11-30: the promoter has nothing spinning around him).
export type Candidate = { rarity: Types.Rarity, distance: number, notes: number? }

-- One ring of an art mesh (Config/GuestView.Ring plus the mesh's own spin, tilt in degrees, and bob in studs).
export type ArtRing = {
	count: number,
	radius: number,
	height: number,
	speed: number,
	tilt: number,
	spin: number,
	bob: number,
}

-- The rings of notes a guest of this rarity has: Config/GuestView's, or on a phone (or with low graphics) fewer in
-- each ring and slower. Nothing for a common guest.
function GuestView.orbitRings(rarity: Types.Rarity, small: boolean): { View.Ring }
	local rings = View.orbits[rarity]
	if not rings then
		return {}
	end
	if not small then
		return rings
	end
	local result: { View.Ring } = {}
	for _, ring in rings do
		table.insert(result, {
			count = math.max(1, math.floor(ring.count * View.orbitLow.count + 0.5)),
			radius = ring.radius,
			speed = ring.speed * View.orbitLow.speed,
			height = ring.height,
		})
	end
	return result
end

-- What circles a guest: "art" (the meshes of its role's own Orbit folder), "notes" (the plain notes, for a rare-or-better
-- role that has no art installed yet) or "none" (a common guest, or a role whose art has no orbit meshes: Filip, 2026-11-30,
-- wanted the promoter plain, so art without an orbit means nothing spins).
function GuestView.orbitKind(rarity: Types.Rarity, hasArt: boolean, orbitMeshes: number): "none" | "art" | "notes"
	if rarity == "common" then
		return "none"
	end
	if not hasArt then
		return "notes"
	end
	return if orbitMeshes > 0 then "art" else "none"
end

-- How many notes a guest of this rarity has in all.
function GuestView.orbitNotes(rarity: Types.Rarity, small: boolean): number
	local total = 0
	for _, ring in GuestView.orbitRings(rarity, small) do
		total += ring.count
	end
	return total
end

-- Where note `index` (1..ring.count) of a ring is at `time` seconds, from the guest's waist: x, y, z in studs, for a
-- guest drawn at `scale` times the normal size.
function GuestView.orbitOffset(ring: View.Ring, index: number, time: number, scale: number): (number, number, number)
	local angle = time * ring.speed + (index - 1) / ring.count * 2 * math.pi
	return math.cos(angle) * ring.radius * scale, ring.height * scale, math.sin(angle) * ring.radius * scale
end

-- Where note `index` (1..ring.count) of an art ring is at `time` seconds, from the guest's waist, for a guest at `scale`:
-- x, y, z in studs and the mesh's own spin angle in radians. The ring lies in a plane tilted `tilt` degrees about the
-- x axis, and bobs up and down by `bob` studs.
function GuestView.artOffset(
	ring: ArtRing,
	index: number,
	time: number,
	scale: number
): (number, number, number, number)
	local angle = time * ring.speed + (index - 1) / ring.count * 2 * math.pi
	local flatX = math.cos(angle) * ring.radius
	local flatZ = math.sin(angle) * ring.radius
	local tilt = math.rad(ring.tilt)
	local y = ring.height - flatZ * math.sin(tilt) + math.sin(time * 2 + index) * ring.bob
	local z = flatZ * math.cos(tilt)
	return flatX * scale, y * scale, z * scale, time * ring.spin
end

-- A ring for a phone or low graphics: fewer pieces and slower (the spin too); the same ring otherwise.
function GuestView.lowRing(ring: ArtRing, small: boolean): ArtRing
	if not small then
		return ring
	end
	return {
		count = math.max(1, math.floor(ring.count * View.orbitLow.count + 0.5)),
		radius = ring.radius,
		height = ring.height,
		speed = ring.speed * View.orbitLow.speed,
		tilt = ring.tilt,
		spin = ring.spin * View.orbitLow.speed,
		bob = ring.bob,
	}
end

-- Which candidates (by place in the list) get their notes: rarest first, nearer first, while the notes fit in
-- `budget`. A guest whose notes do not fit is skipped and a smaller one may still fit. The order is the order of use.
function GuestView.pickOrbits(candidates: { Candidate }, budget: number, small: boolean): { number }
	local order: { number } = {}
	for index in candidates do
		table.insert(order, index)
	end
	table.sort(order, function(a, b)
		local rankA = GuestRarity.index[candidates[a].rarity] or 1
		local rankB = GuestRarity.index[candidates[b].rarity] or 1
		if rankA ~= rankB then
			return rankA > rankB
		end
		if candidates[a].distance ~= candidates[b].distance then
			return candidates[a].distance < candidates[b].distance
		end
		return a < b
	end)
	local picked: { number } = {}
	local left = budget
	for _, index in order do
		local notes = candidates[index].notes or GuestView.orbitNotes(candidates[index].rarity, small)
		if notes > 0 and notes <= left then
			left -= notes
			table.insert(picked, index)
		end
	end
	return picked
end

return GuestView
