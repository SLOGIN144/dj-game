--!strict
-- Each player's game state while they're in the server. The server owns every cash value; Cash,
-- Income, owned tracks and finished goals are mirrored as Player attributes so the client can
-- show them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Income = require(ReplicatedStorage.Shared.Economy.Income)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local GuestIncome = require(ReplicatedStorage.Shared.Economy.GuestIncome)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local PlayerData = require(script.Parent.PlayerData)
local SaveSchema = require(ReplicatedStorage.Shared.Data.SaveSchema)
local StaffRules = require(ReplicatedStorage.Shared.Economy.Staff)
local Types = require(ReplicatedStorage.Shared.Types)

-- A drop boost: its income multiplier until `endsAt` (server time).
export type Boost = { multiplier: number, endsAt: number }

-- Counters kept for goals and, later, the save file.
export type Stats = { perfectDrops: number, goodDrops: number, eventsDone: number, playSeconds: number }

export type State = {
	player: Player,
	plot: Model,
	cash: number,
	totalEarned: number, -- every bit of cash ever earned (for the leaderboard later)
	locationId: string,
	bought: { [string]: boolean }, -- item ids bought at the current location
	ownedTracks: { [string]: boolean }, -- track ids in the plot's mix
	register: number, -- cash waiting in the plot's register
	baseIncome: number, -- cash per second from the bought items alone
	income: number, -- cash per second with every bonus, what the register fills with
	boost: Boost?,
	speakerBlown: boolean,
	goalsDone: { [string]: boolean }, -- the host character's goals finished
	goalProgress: { [string]: number }, -- counted goals on their way, by goal id
	djRestUntil: { [string]: number }, -- star DJ id -> when they can be booked again (os.time)
	ownedDjs: { [string]: boolean }, -- star DJs found in crates (a starter is always owned)
	starDj: StarDjSet?, -- the star DJ playing a guest set right now
	settings: SaveSchema.Settings,
	stats: Stats,
	staff: { [string]: number }, -- role id -> level, hired on the current floor (Services/Staff)
	guests: { Types.Guest }, -- the guests inside the club; Services/Door keeps it current (setGuests) so a save can store them
	vipLine: { Types.Guest }, -- the guests waiting in the VIP line; Services/Door seats and keeps them (Economy/Away fills them while away)
	firstRare: boolean, -- a brand-new save: its door gives the first rare guest, once (SaveSchema.isBrandNew)
}

-- A star DJ's guest set: who, their income multiplier, and when it ends (server time).
export type StarDjSet = { djId: string, multiplier: number, endsAt: number }

local PlayerState = {}

local states: { [Player]: State } = {}

-- The player's state on their plot, from their save (Data/SaveSchema; a new player's is the default).
function PlayerState.create(player: Player, plot: Model, saved: SaveSchema.SaveData): State
	local function set(ids: { string }): { [string]: boolean }
		local result = {}
		for _, id in ids do
			result[id] = true
		end
		return result
	end
	local state: State = {
		player = player,
		plot = plot,
		cash = saved.cash,
		totalEarned = saved.totalEarned,
		locationId = saved.location,
		bought = set(saved.boughtItems),
		ownedTracks = set(saved.ownedTracks),
		register = saved.register,
		baseIncome = 0,
		income = 0,
		boost = nil,
		speakerBlown = false,
		goalsDone = set(saved.goalsDone),
		goalProgress = table.clone(saved.goalProgress),
		djRestUntil = table.clone(saved.djRestUntil),
		ownedDjs = set(saved.ownedDjs),
		starDj = nil,
		settings = table.clone(saved.settings),
		stats = table.clone(saved.stats),
		staff = table.clone(saved.staff),
		guests = SaveSchema.guestsFromSaved(saved.guests),
		vipLine = SaveSchema.guestsFromSaved(saved.vipLine),
		firstRare = SaveSchema.isBrandNew(saved),
	}
	states[player] = state
	PlayerState.setCash(state, state.cash)
	PlayerState.updateIncome(state)
	PlayerState.mirror(state)
	PlayerData.announceAway(player) -- the "Welcome back" card, if the time away earned anything
	return state
end

-- The state as a save file (Data/SaveSchema).
function PlayerState.snapshot(state: State): SaveSchema.SaveData
	local function list(set: { [string]: boolean }): { string }
		local ids = {}
		for id in set do
			table.insert(ids, id)
		end
		table.sort(ids)
		return ids
	end
	return {
		version = SaveSchema.VERSION,
		cash = state.cash,
		totalEarned = state.totalEarned,
		location = state.locationId,
		boughtItems = list(state.bought),
		ownedTracks = list(state.ownedTracks),
		goalsDone = list(state.goalsDone),
		register = state.register,
		stats = table.clone(state.stats),
		goalProgress = table.clone(state.goalProgress),
		djRestUntil = table.clone(state.djRestUntil),
		ownedDjs = list(state.ownedDjs),
		settings = table.clone(state.settings),
		staff = table.clone(state.staff),
		guests = SaveSchema.guestsToSaved(state.guests),
		awayAt = os.time(), -- the server's clock, never the client's; Services/PlayerData settles the time away from it on load
		vipLine = SaveSchema.guestsToSaved(state.vipLine),
	}
end

function PlayerState.get(player: Player): State?
	return states[player]
end

-- Every player with a plot, keyed by player.
function PlayerState.all(): { [Player]: State }
	return states
end

function PlayerState.remove(player: Player)
	states[player] = nil
end

function PlayerState.setCash(state: State, value: number)
	state.cash = value
	state.player:SetAttribute("Cash", value)
end

-- Adds earned cash (collected, goal rewards, tips), which also counts towards totalEarned.
function PlayerState.earn(state: State, amount: number)
	state.totalEarned += amount
	PlayerState.setCash(state, state.cash + amount)
end

function PlayerState.setIncome(state: State, value: number)
	state.income = value
	state.player:SetAttribute("Income", value)
end

local function ids(set: { [string]: boolean }): string
	local list = {}
	for id in set do
		table.insert(list, id)
	end
	table.sort(list)
	return table.concat(list, ",")
end

-- "key=value" pairs, sorted, for a Player attribute.
local function pairsText(map: { [string]: number }): string
	local list = {}
	for key, value in map do
		table.insert(list, key .. "=" .. tostring(value))
	end
	table.sort(list)
	return table.concat(list, ",")
end

-- Mirrors what the client shows as Player attributes: the owned tracks and finished goals
-- (comma-separated ids), goal counts and star DJ rests ("id=number" pairs), and the volume
-- settings ("cinematic=1,low=0,master=1,music=0.8,sfx=1").
function PlayerState.mirror(state: State)
	state.player:SetAttribute("OwnedTracks", ids(state.ownedTracks))
	state.player:SetAttribute("GoalsDone", ids(state.goalsDone))
	state.player:SetAttribute("OwnedDjs", ids(state.ownedDjs))
	state.player:SetAttribute("GoalProgress", pairsText(state.goalProgress))
	-- Staff shows on the plot, so visitors see who works there.
	state.plot:SetAttribute("Staff", pairsText(state.staff))
	local rests = {}
	for djId, at in state.djRestUntil do
		rests[djId] = math.floor(at)
	end
	state.player:SetAttribute("DjRest", pairsText(rests))
	state.player:SetAttribute(
		"Settings",
		pairsText({
			cinematic = if state.settings.cinematic then 1 else 0,
			low = if state.settings.lowGraphics then 1 else 0,
			master = state.settings.masterVolume,
			music = state.settings.musicVolume,
			sfx = state.settings.sfxVolume,
		})
	)
end

-- Sets the guests inside (Services/Door calls it whenever someone comes in or goes home): they earn, so the income
-- is worked out again. The list is copied; the door keeps its own.
function PlayerState.setGuests(state: State, guests: { Types.Guest })
	state.guests = table.clone(guests)
	PlayerState.updateIncome(state)
end

-- Tracks the player bought in the shop (the starter tracks don't count for the bonus).
function PlayerState.tracksBought(state: State): number
	local count = 0
	for trackId in state.ownedTracks do
		if not table.find(Balance.Start.tracks, trackId) then
			count += 1
		end
	end
	return count
end

-- Whether the player has bought an item with this feature at their current location.
function PlayerState.hasFeature(state: State, feature: Types.Feature): boolean
	local items: { Types.Item } = Items[state.locationId] or {}
	for _, item in items do
		if item.feature == feature and state.bought[item.id] then
			return true
		end
	end
	return false
end

-- Recomputes the plot's income from what it has built and what's going on. A star DJ's set counts
-- like a boost (the stronger of the two applies; they never stack). The guests inside (Services/Door keeps
-- `state.guests`) earn on top of the built income and count for the track bonus, the boost and the speaker;
-- `baseIncome` stays the items' alone, for tips.
function PlayerState.updateIncome(state: State)
	state.baseIncome = Income.perSecond(state.locationId, state.bought)
	local boost = if state.boost then state.boost.multiplier else 1
	local starDj = state.starDj
	if starDj then
		boost = math.max(boost, starDj.multiplier)
	end
	-- A levelled-up technician tunes the sound: a share more income (Config/Staff).
	local sound = 1 + StaffRules.bonus("technician", state.staff)
	PlayerState.setIncome(state, Income.total(state.baseIncome, {
		tracksBought = PlayerState.tracksBought(state),
		boost = boost,
		speakerBlown = state.speakerBlown,
		guests = GuestIncome.total(state.guests),
	}) * sound)
end

return PlayerState
