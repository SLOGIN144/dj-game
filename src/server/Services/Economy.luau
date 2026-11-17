--!strict
-- Income piling up in every plot's register (the front desk's tip jar), and its owner collecting it with the
-- desk's "Collect" prompt (World/FrontDesk).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FrontDesk = require(script.Parent.Parent.World.FrontDesk)
local Jar = require(ReplicatedStorage.Shared.Economy.Jar)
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
	PlotView.setRegister(state.plot, state.register, Jar.cap(state.income), state.income > 0 and state.register >= cap)
end

-- Empties the owner's register into their cash (the owner pressed "Collect", or their cashier did). A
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
	PlotView.collectBurst(state.plot)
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
function Economy.start()
	-- The desk's "Collect" prompt: only on the player's own plot, and only standing at the desk.
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		local plotIndex = prompt:GetAttribute("Collect")
		if typeof(plotIndex) ~= "number" then
			return
		end
		local state = PlayerState.get(player)
		if state and state.plot:GetAttribute("PlotIndex") == plotIndex and FrontDesk.inReach(player, prompt) then
			collect(state)
		end
	end)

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
