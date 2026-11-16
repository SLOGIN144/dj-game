--!strict
-- The save file: what a player's club is when they leave, so rejoining restores it. `migrate`
-- turns anything loaded (nothing, an older version, a damaged value) into a valid current save;
-- `sanitize` drops ids the game no longer knows and keeps numbers in range. Adding a field means
-- a new version and a migration step here.
--   Version 1 (approved by Filip on 2026-11-04): cash, location, items, tracks, goals, register.
--   Version 2 (2026-11-04, autonomous run; see docs/decisions.md): counted goal progress, star DJ
--   rest times and the settings (volumes, low graphics). Version 1 saves load with all three empty.
--   Version 3 (2026-11-05, written while Filip was away; waiting for his OK, see docs/decisions.md):
--   the star DJs the player has found in crates. Older saves load with none (starter DJs are always
--   theirs).
--   Version 4 (approved by Filip on 2026-11-07): the staff hired on the current floor (role id ->
--   level; docs/superpowers/specs/2026-11-07-guests-and-staff-design.md). Older saves load with none.
-- A setting is not a new field of the save: `cleanSettings` fills every missing one with its default,
-- so `settings.cinematic` (2026-11-14, the DJ set's camera director; on when missing) needed no version.

local Balance = require(script.Parent.Parent.Config.Balance)
local Goals = require(script.Parent.Parent.Config.Goals)
local Items = require(script.Parent.Parent.Config.Items)
local Locations = require(script.Parent.Parent.Config.Locations)
local Staff = require(script.Parent.Parent.Economy.Staff)
local StarDjs = require(script.Parent.Parent.Config.StarDjs)
local Tracks = require(script.Parent.Parent.Config.Tracks)
local Types = require(script.Parent.Parent.Types)

local SaveSchema = {}

SaveSchema.VERSION = 4

export type Stats = { perfectDrops: number, goodDrops: number, eventsDone: number, playSeconds: number }

export type SaveData = {
	version: number,
	cash: number,
	totalEarned: number,
	location: string,
	boughtItems: { string }, -- item ids at the current location
	ownedTracks: { string },
	goalsDone: { string },
	register: number, -- cash waiting in the register
	stats: Stats,
	goalProgress: { [string]: number }, -- counted goals at the current location, by goal id
	djRestUntil: { [string]: number }, -- star DJ id -> when they can be booked again (os.time)
	ownedDjs: { string }, -- star DJs found in crates (a starter is always owned)
	settings: Settings,
	staff: { [string]: number }, -- role id -> level, hired on the current floor
}

-- Volumes are 0..1; low graphics draws fewer guests, no beams and fewer particles; cinematic lets the
-- camera cut round the club during a DJ set (off: the fixed shot).
export type Settings = {
	masterVolume: number,
	musicVolume: number,
	sfxVolume: number,
	lowGraphics: boolean,
	cinematic: boolean,
}

function SaveSchema.default(): SaveData
	return {
		version = SaveSchema.VERSION,
		cash = Balance.Start.cash,
		totalEarned = 0,
		location = Balance.Start.locationId,
		boughtItems = {},
		ownedTracks = table.clone(Balance.Start.tracks),
		goalsDone = {},
		register = 0,
		stats = { perfectDrops = 0, goodDrops = 0, eventsDone = 0, playSeconds = 0 },
		goalProgress = {},
		djRestUntil = {},
		ownedDjs = {},
		settings = { masterVolume = 1, musicVolume = 1, sfxVolume = 1, lowGraphics = false, cinematic = true },
		staff = {},
	}
end

local function number(value: any, fallback: number): number
	if typeof(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return fallback
	end
	return math.max(0, value)
end

-- The strings in `list` that `known` accepts, once each, in their original order.
local function strings(list: any, known: (string) -> boolean): { string }
	local result = {}
	if typeof(list) ~= "table" then
		return result
	end
	for _, value in list do
		if typeof(value) == "string" and known(value) and not table.find(result, value) then
			table.insert(result, value)
		end
	end
	return result
end

local function isLocation(id: string): boolean
	for _, location in Locations do
		if location.id == id then
			return true
		end
	end
	return false
end

local function isDj(id: string): boolean
	for _, dj in StarDjs do
		if dj.id == id then
			return true
		end
	end
	return false
end

-- The entries of `map` whose key `known` accepts, with whole, non-negative counts.
local function counts(map: any, known: (string) -> boolean, whole: boolean): { [string]: number }
	local result = {}
	if typeof(map) ~= "table" then
		return result
	end
	for key, value in map do
		if typeof(key) == "string" and known(key) and typeof(value) == "number" then
			local clean = number(value, 0)
			result[key] = if whole then math.floor(clean) else clean
		end
	end
	return result
end

local function isTrack(id: string): boolean
	for _, track in Tracks do
		if track.id == id then
			return true
		end
	end
	return false
end

-- Settings from anything (a save, a client's request): volumes 0..1, full volume when broken; low
-- graphics only when true; the cinematic camera on unless false (missing in saves from before it).
function SaveSchema.cleanSettings(raw: any): Settings
	local settings = if typeof(raw) == "table" then raw else {}
	return {
		masterVolume = math.min(1, number(settings.masterVolume, 1)),
		musicVolume = math.min(1, number(settings.musicVolume, 1)),
		sfxVolume = math.min(1, number(settings.sfxVolume, 1)),
		lowGraphics = settings.lowGraphics == true,
		cinematic = settings.cinematic ~= false,
	}
end

-- Any loaded value as a valid current save. Unknown items, tracks and goals are dropped, the
-- starter tracks are always owned, and broken numbers fall back to their defaults.
function SaveSchema.sanitize(raw: { [string]: any }): SaveData
	local defaults = SaveSchema.default()
	local location = if typeof(raw.location) == "string" and isLocation(raw.location)
		then raw.location
		else defaults.location
	local items: { Types.Item } = Items[location] or {}
	local goals = Goals[location]

	local owned = strings(raw.ownedTracks, isTrack)
	for _, trackId in Balance.Start.tracks do
		if not table.find(owned, trackId) then
			table.insert(owned, trackId)
		end
	end

	local function isGoal(id: string): boolean
		if goals then
			for _, goal in goals.goals do
				if goal.id == id then
					return true
				end
			end
		end
		return false
	end

	local stats = if typeof(raw.stats) == "table" then raw.stats else {}
	return {
		version = SaveSchema.VERSION,
		cash = number(raw.cash, defaults.cash),
		totalEarned = number(raw.totalEarned, 0),
		location = location,
		boughtItems = strings(raw.boughtItems, function(id)
			for _, item in items do
				if item.id == id then
					return true
				end
			end
			return false
		end),
		ownedTracks = owned,
		goalsDone = strings(raw.goalsDone, isGoal),
		register = number(raw.register, 0),
		stats = {
			perfectDrops = number(stats.perfectDrops, 0),
			goodDrops = number(stats.goodDrops, 0),
			eventsDone = number(stats.eventsDone, 0),
			playSeconds = number(stats.playSeconds, 0),
		},
		goalProgress = counts(raw.goalProgress, isGoal, true),
		djRestUntil = counts(raw.djRestUntil, isDj, false),
		ownedDjs = strings(raw.ownedDjs, isDj),
		settings = SaveSchema.cleanSettings(raw.settings),
		staff = Staff.clean(raw.staff),
	}
end

-- Whatever was loaded (nil for a new player) as a valid current save.
function SaveSchema.migrate(raw: any): SaveData
	if typeof(raw) ~= "table" then
		return SaveSchema.default()
	end
	-- Steps from older versions, oldest first.
	local version = if typeof(raw.version) == "number" then raw.version else 1
	if version < 2 then
		-- Version 2 added goal progress, star DJ rests and settings; all start empty.
		raw.goalProgress = {}
		raw.djRestUntil = {}
		raw.settings = nil
	end
	if version < 3 then
		raw.ownedDjs = {} -- version 3 added the DJs from crates; none yet
	end
	if version < 4 then
		raw.staff = {} -- version 4 added staff; nobody hired yet
	end
	return SaveSchema.sanitize(raw)
end

return SaveSchema
