--!strict
-- Income piling up in every plot's register, and its owner collecting it by walking into it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PlayerState = require(script.Parent.PlayerState)
local PlotView = require(script.Parent.Parent.World.PlotView)
local Register = require(ReplicatedStorage.Shared.Economy.Register)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local StaffRules = require(ReplicatedStorage.Shared.Economy.Staff)

local Economy = {}

-- Fires (state, amount) when an owner collects from their register.
Economy.collected = Signal.new()

local LABEL_EVERY = 0.25 -- seconds between register label updates
local COLLECT_LOCK = 0.5 -- seconds between two collects by one player

local lastCollect: { [Player]: number } = {}

local function showRegister(state: PlayerState.State)
	local cap = Register.capacity(state.income, PlayerState.hasFeature(state, "register"))
	PlotView.setRegister(state.plot, state.register, state.income > 0 and state.register >= cap)
end

-- Empties the owner's register into their cash (the owner walked into it, or their cashier did). A
-- levelled-up cashier adds a share on top (Config/Staff). Returns what was collected.
function Economy.collectFor(state: PlayerState.State): number
	local amount = math.floor(state.register)
	if amount <= 0 then
		return 0
	end
	state.register -= amount
	local paid = amount + math.floor(amount * StaffRules.bonus("cashier", state.staff))
	PlayerState.earn(state, paid)
	showRegister(state)
	Remotes.event("Collected"):FireClient(state.player, paid)
	Economy.collected:fire(state, paid)
	return paid
end

local function collect(state: PlayerState.State)
	local now = os.clock()
	if now - (lastCollect[state.player] or 0) < COLLECT_LOCK or state.register < 1 then
		return
	end
	lastCollect[state.player] = now
	Economy.collectFor(state)
end

-- Gives the player cash outside the register (goal rewards, tips) and shows the "+$".
function Economy.reward(state: PlayerState.State, amount: number)
	local whole = math.floor(amount)
	if whole <= 0 then
		return
	end
	PlayerState.earn(state, whole)
	Remotes.event("Collected"):FireClient(state.player, whole)
end

-- Fills the registers and lets each plot's owner collect from theirs.
function Economy.start(plots: { Model })
	for _, plot in plots do
		PlotView.register(plot).Touched:Connect(function(hit)
			local character = hit:FindFirstAncestorOfClass("Model")
			local player = if character then Players:GetPlayerFromCharacter(character) else nil
			local state = if player then PlayerState.get(player) else nil
			if state and state.plot == plot then
				collect(state)
			end
		end)
	end

	local sinceLabel = 0
	RunService.Heartbeat:Connect(function(dt)
		sinceLabel += dt
		local updateLabels = sinceLabel >= LABEL_EVERY
		if updateLabels then
			sinceLabel = 0
		end
		for _, state in PlayerState.all() do
			state.stats.playSeconds += dt
			state.register = Register.fill(state.register, state.income, dt, PlayerState.hasFeature(state, "register"))
			if updateLabels then
				showRegister(state)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastCollect[player] = nil
	end)
end

return Economy
