--!strict
-- Guests at the door (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md). Guests arrive and queue at the
-- front desk of each owner's floor; the owner lets them in (E). A guest let in stays and earns until the owner sends
-- them home. While the club has room, E lets the first guest in; at a full club E asks the owner who goes home
-- ("MakeRoomAsk"), and the answer comes back as "MakeRoom" (newcomerId, sendHomeId: send that guest home for the
-- newcomer, or turn the newcomer away; dropped when the first in line is no longer newcomerId) or, from the guest
-- list, "SendHome". The rules are in Economy/GuestLine (queue, patience, swaps), the rolls in Economy/GuestRoll
-- (luckier while the owner's DJ-set hype lasts, Services/Decks); this service runs them for every plot and mirrors
-- them for the clients.
--
-- The plot's attributes: "InsideGuests" and "LineGuests" (GuestLine.encode of who is inside and who waits),
-- "QueueGiveUp" (when each waiting guest gives up, server time in whole seconds; empty for a guest without patience),
-- "Capacity" (how many the floor holds), and "Queue" and "Guests" (the two counts). The luck of a DJ-set hype is
-- published by Services/Decks ("BoostLuck"), not here.
-- The guests inside are also kept in PlayerState.guests, and the VIP guests who wait without patience in
-- PlayerState.vipLine (syncVip), so a save can store them without this service.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Decks = require(script.Parent.Decks)
local FrontDesk = require(script.Parent.Parent.World.FrontDesk)
local Guard = require(script.Parent.Guard)
local GuestLine = require(ReplicatedStorage.Shared.Economy.GuestLine)
local GuestRarity = require(ReplicatedStorage.Shared.Config.GuestRarity)
local GuestRoll = require(ReplicatedStorage.Shared.Economy.GuestRoll)
local PlayerState = require(script.Parent.PlayerState)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Progression = require(script.Parent.Progression)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local StaffRules = require(ReplicatedStorage.Shared.Economy.Staff)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)

local Door = {}

-- Fires (state, guest) each time a guest is let in: by the owner, by the bouncer, or in a swap at a full club.
Door.checkedIn = Signal.new()
-- Fires (state, guest) each time the owner sends a guest inside home.
Door.sentHome = Signal.new()

local TICK = 0.25 -- seconds between two runs of the door
local PRESS_LOCK = 0.2 -- seconds between two presses of E from one player
local ASK_LOCK = 0.5 -- seconds between two make-room panels opened for one player
-- Legendary and better arrive "to the whole server", so others can ride the elevator to see them.
local WHOLE_SERVER_FROM = GuestRarity.index.legendary
-- The plot attributes this service owns; cleared when the owner leaves.
local ATTRIBUTES = {
	"InsideGuests",
	"LineGuests",
	"QueueGiveUp",
	"Capacity",
	"Queue",
	"Guests",
}

-- The door runs on os.clock(); clients read server time. The gap between the two is fixed for the server's life.
local CLOCK_TO_SERVER = workspace:GetServerTimeNow() - os.clock()

-- Doors are seeded from the server's own random, so nobody can guess the next guest.
local seeds = Random.new()

local doors: { [Player]: GuestLine.State } = {}
local lastPress: { [Player]: number } = {}
local lastAsk: { [Player]: number } = {}

-- How many guests the owner's floor holds right now; a star DJ's set draws more, and so does a
-- levelled-up bouncer.
function Door.capacity(state: PlayerState.State): number
	local bonus = if state.starDj then Balance.StarDjs.crowdBonus else 0
	return GuestLine.capacity(state.locationId, state.bought, bonus, StaffRules.bonus("bouncer", state.staff))
end

-- The owner's floor as its number in Config/Locations: the home floor of the guests who arrive.
local function floorOf(state: PlayerState.State): number
	return PlotSpace.floorNumber(state.locationId) or 1
end

-- Rare guests who came while the owner was away wait at the front of the line with no patience timer, until the
-- owner lets them in or turns them away (Economy/Away, Services/PlayerData). The save keeps them as state.vipLine;
-- this runs each time a door begins, also after Move On, so they are still waiting on the new floor. It is the one
-- place the line is seated, so plan 6 clears a control player's VIP line here. `GuestLine.join` gives the guest its
-- id and advances `door.nextId` itself, so nothing is numbered here.
local function seatVip(state: PlayerState.State, door: GuestLine.State, now: number)
	for _, guest in state.vipLine do
		GuestLine.join(door, guest, now, nil)
	end
end

-- Keeps state.vipLine as the guests in the line who have no patience timer, so a save while they wait keeps them
-- and one who was let in or turned away is not saved twice. Runs first in `publish`, in the same step as the change
-- of the line (nothing yields between), so a save never sees a guest both inside and in the VIP line.
local function syncVip(state: PlayerState.State, door: GuestLine.State)
	local waiting: { Types.Guest } = {}
	for _, entry in door.line do
		if entry.patience == nil then
			table.insert(waiting, entry.guest)
		end
	end
	state.vipLine = waiting
end

-- Mirrors the door for the clients, and the guests inside for the save and the income. An attribute set to the value
-- it already has fires no change, so this runs on every run of the door.
local function publish(state: PlayerState.State, door: GuestLine.State)
	syncVip(state, door)
	local plot = state.plot
	local waiting = table.create(#door.line)
	for index, entry in door.line do
		waiting[index] = entry.guest
	end
	local inside = GuestLine.encode(door.inside)
	if plot:GetAttribute("InsideGuests") ~= inside then
		PlayerState.setGuests(state, door.inside) -- they earn: the income is worked out again
	end
	plot:SetAttribute("InsideGuests", inside)
	plot:SetAttribute("LineGuests", GuestLine.encode(waiting))
	plot:SetAttribute("Queue", #door.line)
	plot:SetAttribute("Guests", #door.inside)
	-- One entry per waiting guest, in line order; empty for a guest who waits until served. Indexed by the line's
	-- length, because a guest without patience may leave a hole in the list.
	local giveUp = GuestLine.giveUpTimes(door)
	local entries = table.create(#door.line)
	for index = 1, #door.line do
		local at = giveUp[index]
		entries[index] = if at ~= nil and at ~= math.huge then tostring(math.floor(at + CLOCK_TO_SERVER + 0.5)) else ""
	end
	plot:SetAttribute("QueueGiveUp", table.concat(entries, ","))
	plot:SetAttribute("Capacity", Door.capacity(state))
end

-- Tells the owner a rare or better guest has joined the line (legendary and secret: the whole server). The payload
-- is built here from the server's own guest, never from anything a client sent.
local function announce(state: PlayerState.State, guest: Types.Guest)
	local remote = Remotes.event("GuestNotice")
	local payload = { kind = "joined", guest = guest, owner = state.player }
	if GuestRarity.index[guest.rarity] >= WHOLE_SERVER_FROM then
		remote:FireAllClients(payload)
	else
		remote:FireClient(state.player, payload)
	end
end

-- Starts the owner's door on their current floor with the guests they have inside (a new plot, a rejoin, or after
-- moving on: the guests come up with the owner, Services/Progression) and a line that holds only the VIP guests who
-- came while the owner was away (seatVip). A brand-new save gets its first rare guest from this door, once.
-- GuestLine.new keeps the guests' numbers and goes on from one past the highest.
function Door.begin(state: PlayerState.State)
	local old = doors[state.player]
	local door = GuestLine.new(os.clock(), seeds:NextInteger(1, 2147483646), state.guests, state.firstRare)
	if old then
		-- Moving on: a guest who already left or was dropped must not have their number given to a new arrival, or an
		-- answer from a make-room panel that was open during the fade could match the wrong newcomer (review, 2026-11-30).
		door.nextId = math.max(door.nextId, old.nextId)
	end
	state.firstRare = false
	doors[state.player] = door
	seatVip(state, door, os.clock())
	publish(state, door)
end

function Door.stop(state: PlayerState.State)
	doors[state.player] = nil
	lastPress[state.player] = nil
	lastAsk[state.player] = nil
	for _, name in ATTRIBUTES do
		state.plot:SetAttribute(name, nil)
	end
end

-- The owner's door state, for the Studio scenario and the fuzz test (Services/GuestScenario, Services/RemoteFuzz).
function Door.get(state: PlayerState.State): GuestLine.State?
	return doors[state.player]
end

-- The guests the owner has inside right now.
function Door.guests(state: PlayerState.State): { Types.Guest }
	local door = doors[state.player]
	return if door then door.inside else {}
end

-- Lets the first guest in (the owner pressed E at their front desk, or their bouncer did) while there is room.
-- Returns the guest, or nil.
function Door.checkIn(state: PlayerState.State): Types.Guest?
	local door = doors[state.player]
	if not door then
		return nil
	end
	local guest = GuestLine.letIn(door, Door.capacity(state)) -- nil when nobody waits or the club is full
	if not guest then
		return nil
	end
	publish(state, door)
	Door.checkedIn:fire(state, guest)
	return guest
end

-- The owner pressed E at their front desk: the first guest in line comes in while there is room; at a full club the
-- owner is asked who goes home (the make-room panel, UI/FrontDeskHud).
function Door.press(state: PlayerState.State)
	local door = doors[state.player]
	if not door or #door.line == 0 then
		return
	end
	if not GuestLine.isFull(door, Door.capacity(state)) then
		Door.checkIn(state)
		return
	end
	local now = os.clock()
	if now - (lastAsk[state.player] or 0) < ASK_LOCK then
		return
	end
	lastAsk[state.player] = now
	Remotes.event("MakeRoomAsk"):FireClient(state.player, door.line[1].guest)
end

-- The owner's answer to the make-room panel: `sendHomeId` goes home and the first guest in line comes in, or, with 0,
-- the first guest in line is turned away. The answer is for `newcomerId` only: if the first in line is someone else
-- now (the newcomer gave up, or a rarer guest took the front) it is dropped, so nobody is sent home for a guest the
-- owner never saw. Never yields between the checks and the changes.
function Door.makeRoom(state: PlayerState.State, newcomerId: number, sendHomeId: number)
	local door = doors[state.player]
	if not door or #door.line == 0 or door.line[1].guest.id ~= newcomerId then
		return
	end
	if sendHomeId == 0 then
		if GuestLine.turnAway(door) then
			publish(state, door)
		end
		return
	end
	if not GuestLine.isFull(door, Door.capacity(state)) then
		return -- there is room again: E lets the newcomer in without sending anyone home
	end
	local came, went = GuestLine.swap(door, sendHomeId)
	if not came then
		return -- no such guest inside
	end
	publish(state, door)
	if went then
		Door.sentHome:fire(state, went)
	end
	Door.checkedIn:fire(state, came)
end

-- Sends a guest inside home (the guest list), at any time.
function Door.sendHome(state: PlayerState.State, id: number)
	local door = doors[state.player]
	if not door then
		return
	end
	local guest = GuestLine.sendHome(door, id)
	if guest then
		publish(state, door)
		Door.sentHome:fire(state, guest)
	end
end

-- Studio only (Services/GuestScenario): puts `count` guests of at least `rarity`, from `floor`, straight inside.
function Door.studioFill(state: PlayerState.State, count: number, floor: number, rarity: Types.Rarity)
	local door = doors[state.player]
	if not RunService:IsStudio() or not door then
		return
	end
	for _ = 1, count do
		local guest = GuestRoll.guest(door.rng, door.nextId, floor, 1, rarity)
		door.nextId += 1
		table.insert(door.inside, guest)
	end
	publish(state, door)
end

-- Studio only: one guest of at least `rarity` joins the line at once, with the usual patience.
function Door.studioQueue(state: PlayerState.State, rarity: Types.Rarity)
	local door = doors[state.player]
	if not RunService:IsStudio() or not door then
		return
	end
	local guest = GuestRoll.guest(door.rng, door.nextId, floorOf(state), 1, rarity)
	-- `join` gives the guest the next number itself, as a real arrival gets one.
	GuestLine.join(door, guest, os.clock(), GuestRarity.byId[guest.rarity].patience)
	publish(state, door)
end

function Door.start()
	-- A new floor starts with the same guests inside (state.guests) and only the VIP line waiting (state.vipLine).
	Progression.moved:connect(function(state: PlayerState.State)
		Door.begin(state)
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		local plotIndex = prompt:GetAttribute("CheckIn")
		if typeof(plotIndex) ~= "number" then
			return
		end
		local state = PlayerState.get(player)
		if not state or state.plot:GetAttribute("PlotIndex") ~= plotIndex or not FrontDesk.inReach(player, prompt) then
			return
		end
		local now = os.clock()
		if now - (lastPress[player] or 0) < PRESS_LOCK then
			return
		end
		lastPress[player] = now
		Door.press(state)
	end)

	-- The make-room panel's answer. Honest use: one swap a second at the fastest (a burst of swaps on a new floor), so
	-- 2 a second with a burst of 3 (vault: Rate Limiting and Abuse Prevention, 1.5-2x the fastest honest use). The
	-- payload is two guest numbers (the newcomer the owner saw, and who goes home); the plot is always the sender's own.
	Guard.handle("MakeRoom", {
		rate = { burst = 3, perSecond = 2 },
		args = { Validate.number(1, 1000000), Validate.number(0, 1000000) },
	}, function(player, newcomerId: number, sendHomeId: number)
		local state = PlayerState.get(player)
		if state and newcomerId == math.floor(newcomerId) and sendHomeId == math.floor(sendHomeId) then
			Door.makeRoom(state, newcomerId, sendHomeId)
		end
	end)

	-- Sending guests home from the list: the fastest honest use is two clicks a second.
	Guard.handle("SendHome", {
		rate = { burst = 4, perSecond = 3 },
		args = { Validate.number(1, 1000000) },
	}, function(player, id: number)
		local state = PlayerState.get(player)
		if state and id == math.floor(id) then
			Door.sendHome(state, id)
		end
	end)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < TICK then
			return
		end
		elapsed = 0
		local now = os.clock()
		for player, state in PlayerState.all() do
			local door = doors[player]
			if door then
				if Decks.inSet(player) then
					GuestLine.hold(door, TICK)
				end
				-- The DJ set's hype makes the arrivals luckier (Services/Decks, Economy/Boost); 1 without hype.
				local _, arrived = GuestLine.tick(door, now, Door.capacity(state), floorOf(state), Decks.luck(state))
				publish(state, door) -- first, so a client that gets the notice already finds the guest in the line
				if arrived and arrived.rarity ~= "common" then
					announce(state, arrived)
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		doors[player] = nil
		lastPress[player] = nil
		lastAsk[player] = nil
	end)
end

return Door
