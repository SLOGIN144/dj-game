--!strict
-- Guests at the door (docs/superpowers/specs/2026-11-07-guests-and-staff-design.md). Guests arrive and
-- queue at the entrance of each owner's room; the owner lets them in at the door stand ("Let in",
-- E), each pays an entry fee and dances for a while, then goes home. A guest who waits too long
-- leaves, so a neglected door means an emptier club. The rules are in Economy/Door; this service
-- runs them for every plot and mirrors them for the clients: the plot's "Queue" attribute (guests
-- waiting), "Guests" (guests inside, who the dance floor shows) and "Capacity" (how many the
-- floor holds, from its equipment), and "QueueIds" and "InsideIds", the numbers of the guests waiting and inside,
-- which the clients' guests follow (Controllers/Guests), with "QueueGiveUp", when each waiting guest gives up
-- (server time, whole seconds).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local DoorRules = require(ReplicatedStorage.Shared.Economy.Door)
local Decks = require(script.Parent.Decks)
local Economy = require(script.Parent.Economy)
local PlayerState = require(script.Parent.PlayerState)
local Progression = require(script.Parent.Progression)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local StaffRules = require(ReplicatedStorage.Shared.Economy.Staff)

local Door = {}

-- Fires (state) each time the owner lets a guest in.
Door.checkedIn = Signal.new()

local TICK = 0.25 -- seconds between two runs of the door
local PRESS_LOCK = 0.2 -- seconds between two check-ins from one player

-- The door runs on os.clock(); clients read server time. The gap between the two is fixed for the server's life.
local CLOCK_TO_SERVER = workspace:GetServerTimeNow() - os.clock()

local doors: { [Player]: DoorRules.State } = {}
local lastPress: { [Player]: number } = {}

-- How many guests the owner's floor holds right now; a star DJ's set draws more, and so does a
-- levelled-up bouncer.
local function capacity(state: PlayerState.State): number
	local bonus = if state.starDj then Balance.StarDjs.crowdBonus else 0
	return DoorRules.capacity(state.locationId, state.bought, bonus, StaffRules.bonus("bouncer", state.staff))
end

-- Mirrors the door for the clients. An attribute set to the value it already has fires no change,
-- so this runs on every run of the door.
local function publish(state: PlayerState.State, door: DoorRules.State)
	state.plot:SetAttribute("Queue", #door.queue)
	state.plot:SetAttribute("Guests", #door.inside)
	state.plot:SetAttribute("QueueIds", DoorRules.ids(door.queue))
	state.plot:SetAttribute("InsideIds", DoorRules.ids(door.inside))
	local giveUp = DoorRules.giveUpTimes(door)
	for index, at in giveUp do
		giveUp[index] = math.floor(at + CLOCK_TO_SERVER + 0.5)
	end
	state.plot:SetAttribute("QueueGiveUp", table.concat(giveUp, ","))
	state.plot:SetAttribute("Capacity", capacity(state))
end

-- Starts an empty door for the owner's current floor (a new plot, or after moving on).
function Door.begin(state: PlayerState.State)
	local door = DoorRules.new(os.clock())
	doors[state.player] = door
	publish(state, door)
end

function Door.stop(state: PlayerState.State)
	doors[state.player] = nil
	lastPress[state.player] = nil
end

-- Lets the first guest in, if the owner stands at their door stand. Returns the fee, or nil.
function Door.checkIn(state: PlayerState.State): number?
	local door = doors[state.player]
	if not door or not DoorRules.checkIn(door, os.clock()) then
		return nil
	end
	local fee = DoorRules.fee(state.locationId, state.income)
	Economy.reward(state, fee)
	publish(state, door)
	Door.checkedIn:fire(state)
	return fee
end

local function near(player: Player, prompt: ProximityPrompt): boolean
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local part = prompt.Parent
	return root ~= nil
		and root:IsA("BasePart")
		and part ~= nil
		and part:IsA("BasePart")
		and (root.Position - part.Position).Magnitude <= Balance.Door.checkInRange + 4
end

function Door.start()
	-- A new floor starts with an empty door.
	Progression.moved:connect(function(state: PlayerState.State)
		Door.begin(state)
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		local plotIndex = prompt:GetAttribute("CheckIn")
		if typeof(plotIndex) ~= "number" then
			return
		end
		local state = PlayerState.get(player)
		if not state or state.plot:GetAttribute("PlotIndex") ~= plotIndex or not near(player, prompt) then
			return
		end
		local now = os.clock()
		if now - (lastPress[player] or 0) < PRESS_LOCK then
			return
		end
		lastPress[player] = now
		Door.checkIn(state)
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
					DoorRules.hold(door, TICK)
				end
				DoorRules.tick(door, now, capacity(state))
				publish(state, door)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		doors[player] = nil
		lastPress[player] = nil
	end)
end

return Door
