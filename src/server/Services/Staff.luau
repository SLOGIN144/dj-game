--!strict
-- Staff (docs/superpowers/specs/2026-11-07-guests-and-staff-design.md): the owner hires staff for the
-- current floor in the B shop's Staff tab ("HireStaff"), one level at a time, with in-game cash. Each
-- takes over a chore: the bouncer lets queuing guests in while there is room and never sends anyone home (who
-- goes is the owner's choice, Services/Door), the cashier empties the register (Services/Economy), the technician
-- fixes a blown speaker (Services/Events), and the bartender serves a wished-for soda (Services/Wishes). Staff is per floor:
-- moving on starts the new floor with nobody. The rules are in Economy/Staff and the numbers in Config/Staff;
-- the plot's "Staff" attribute (mirrored by PlayerState) lets every client draw who works there.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Door = require(script.Parent.Door)
local Economy = require(script.Parent.Economy)
local Events = require(script.Parent.Events)
local Guard = require(script.Parent.Guard)
local PlayerState = require(script.Parent.PlayerState)
local Progression = require(script.Parent.Progression)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local StaffRules = require(ReplicatedStorage.Shared.Economy.Staff)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)
local Wishes = require(script.Parent.Wishes)

local Staff = {}

-- Fires (state, roleId, level) after the owner hires a level.
Staff.hired = Signal.new()

local TICK = 0.25

-- Per owner, when each hired role next does its job (os.clock()).
local nextJob: { [Player]: { [string]: number } } = {}

local function hire(player: Player, roleId: string, result: RemoteEvent)
	local state = PlayerState.get(player)
	if not state then
		return
	end
	-- Checked and paid in one go, with no yield in between.
	local refusal = StaffRules.refusal(roleId, state.staff, state.cash, state.locationId)
	local role = StaffRules.find(roleId)
	local level = if role then StaffRules.nextLevel(role, state.staff) else nil
	if refusal or not role or not level then
		result:FireClient(player, false, roleId, refusal)
		return
	end
	PlayerState.setCash(state, state.cash - StaffRules.price(role, level, state.locationId))
	state.staff[role.id] = level
	-- A new level works at its own pace from now: drop the old level's timer (a cashier levelled up
	-- from 1 to 3 kept waiting out level 1's 90 seconds, found in the Studio test).
	local timers = nextJob[player]
	if timers then
		timers[role.id] = nil
	end
	PlayerState.mirror(state)
	PlayerState.updateIncome(state) -- a technician's level changes the income
	result:FireClient(player, true, role.id, nil)
	Staff.hired:fire(state, role.id, level)
end

-- One role's job, if it's time: the bouncer lets the next guest in, the cashier empties the register,
-- the technician fixes a blown speaker, each `every` seconds after it began.
local function work(state: PlayerState.State, roleId: string, now: number)
	local role = StaffRules.find(roleId)
	local every = if role then StaffRules.every(role, state.staff) else nil
	if not role or not every then
		return
	end
	-- The bartender serves a soda a guest wished for (Services/Wishes), `every` seconds after the wish came up.
	if roleId == "bartender" then
		local kind, startedAt = Wishes.current(state)
		if kind == "soda" and startedAt and now - startedAt >= every then
			Wishes.serve(state)
		end
		return
	end
	local event = role.event
	if event then
		local kind, startedAt = Events.current(state)
		if kind == event and startedAt and now - startedAt >= every then
			Events.resolve(state, event)
		end
		return
	end
	local timers: { [string]: number } = nextJob[state.player] or {}
	nextJob[state.player] = timers
	local due = timers[roleId]
	if not due then
		timers[roleId] = now + every -- they start a full interval after being hired
		return
	end
	if now < due then
		return
	end
	timers[roleId] = now + every
	if roleId == "bouncer" then
		Door.checkIn(state)
	elseif roleId == "cashier" then
		Economy.collectFor(state)
	end
end

function Staff.start()
	local result = Remotes.event("StaffResult")
	Guard.handle("HireStaff", {
		rate = { burst = 2, perSecond = 3 },
		args = { Validate.string(32) },
	}, function(player, roleId: string)
		hire(player, roleId, result)
	end)

	-- A new floor starts with nobody; their timers go with them.
	Progression.moved:connect(function(state: PlayerState.State)
		nextJob[state.player] = nil
	end)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < TICK then
			return
		end
		elapsed = 0
		local now = os.clock()
		for _, state in PlayerState.all() do
			for roleId in state.staff do
				work(state, roleId, now)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		nextJob[player] = nil
	end)
end

return Staff
