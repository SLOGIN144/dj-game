--!strict
-- DJ sets on the server (docs/superpowers/specs/2026-11-10-dj-set-design.md). The owner starts a set at their
-- decks; the server brings the next transition forward (Services/Music), builds the set's notes from it
-- (Music/SetChart) and publishes the seed on the plot as "Set", from which the owner's client builds the same
-- notes. The client judges each note and reports them in order; the server grades every report itself, checks it
-- against its own clock, and keeps the score (Music/SetScore). "SetMultiplier" and "SetCombo" on the plot drive
-- the club's reaction on every client. At the end the stars give the hype ("Boost", "BoostEndsAt"), the luck it
-- gives the door ("BoostLuck", only above 1) and a tip.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Blockouts = require(ReplicatedStorage.Shared.Config.Blockouts)
local Boost = require(ReplicatedStorage.Shared.Economy.Boost)
local Guard = require(script.Parent.Guard)
local Music = require(script.Parent.Music)
local PlayerState = require(script.Parent.PlayerState)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SetChart = require(ReplicatedStorage.Shared.Music.SetChart)
local SetScore = require(ReplicatedStorage.Shared.Music.SetScore)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)

local Decks = {}

-- Fires (state, grade) when an owner hits a set's drop Perfect or Good.
Decks.caught = Signal.new()

local CHECK = 0.25 -- seconds between checks for ended sets and expired hype
local MAX_REPORT = 16 -- notes in one SetHits message

type Run = {
	seed: number, -- names the set in the owner's reports
	chart: SetChart.Chart,
	score: SetScore.State,
	best: number, -- the best possible score of the chart
	pointer: number, -- the next note to be judged
}

local runs: { [Player]: Run } = {}

-- Whether the owner stands at their plot's decks, and has bought them.
local function atDecks(state: PlayerState.State): boolean
	local blockout = Blockouts[state.locationId]
	if not blockout or not state.bought[blockout.decks.itemId] then
		return false
	end
	local character = state.player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return false
	end
	local stand = PlotSpace.origin(state.plot) * blockout.decks.stand
	local offset = root.Position - stand
	return Vector2.new(offset.X, offset.Z).Magnitude <= Balance.Boost.decksRange
end

local function publishBoost(state: PlayerState.State)
	local boost = state.boost
	state.plot:SetAttribute("Boost", if boost then boost.multiplier else nil)
	state.plot:SetAttribute("BoostEndsAt", if boost then boost.endsAt else nil)
	-- The luck the hype gives the door, for the HUD and the guest list's odds. Door asks for the same number through
	-- Decks.luck. Only set above 1, so a missing attribute reads as "no luck".
	local luck = Boost.luck(boost, workspace:GetServerTimeNow())
	state.plot:SetAttribute("BoostLuck", if luck > 1 then luck else nil)
end

local function publishRun(state: PlayerState.State, run: Run?)
	state.plot:SetAttribute("SetMultiplier", if run then run.score.multiplier else nil)
	state.plot:SetAttribute("SetCombo", if run then run.score.combo else nil)
end

-- Applies the next note of the run with `grade`.
local function judge(state: PlayerState.State, run: Run, grade: SetScore.Grade, hit: RemoteEvent)
	local note = run.chart.notes[run.pointer]
	run.pointer += 1
	SetScore.apply(run.score, grade, note.weight)
	if note.kind == "drop" and grade ~= "miss" then
		if grade == "perfect" then
			state.stats.perfectDrops += 1
		else
			state.stats.goodDrops += 1
		end
		hit:FireAllClients(state.plot, grade)
		Decks.caught:fire(state, grade)
	end
end

local function finish(player: Player, result: RemoteEvent, hit: RemoteEvent)
	local run = runs[player]
	local state = PlayerState.get(player)
	runs[player] = nil
	if not run or not state then
		return
	end
	while run.pointer <= #run.chart.notes do
		judge(state, run, "miss", hit)
	end
	local now = workspace:GetServerTimeNow()
	local stars = SetScore.stars(run.score.score, run.best)
	local tip = 0
	if stars > 0 then
		state.boost = Boost.combine(state.boost, Boost.forStars(stars, now), now)
		tip = math.floor(state.baseIncome * Balance.Set.tipSeconds[stars] + 0.5)
		PlayerState.earn(state, tip)
		publishBoost(state)
		PlayerState.updateIncome(state)
	end
	state.plot:SetAttribute("Set", nil)
	publishRun(state, nil)
	local boost = state.boost
	result:FireClient(
		player,
		stars,
		if run.best > 0 then run.score.score / run.best else 0,
		run.score.top,
		tip,
		if boost then boost.multiplier else 1
	)
end

local function onStart(player: Player, refused: RemoteEvent)
	local state = PlayerState.get(player)
	if not state or runs[player] then
		return
	end
	if not atDecks(state) or state.starDj then
		return -- away from the decks, or a star DJ is playing them
	end
	local time = math.round(workspace:GetServerTimeNow() * 1000) / 1000 -- to the millisecond, as the plan's times are
	local a, aTrack, b, bTrack = Music.mixNow(state.plot, time)
	if not a or not aTrack or not b or not bTrack then
		refused:FireClient(player)
		return
	end
	local seed = Random.new():NextInteger(1, 2 ^ 30)
	local chart = SetChart.build(a, aTrack, b, bTrack, time, seed)
	local weights = table.create(#chart.notes)
	for index, note in chart.notes do
		weights[index] = note.weight
	end
	local max = Balance.Set.baseMaxMultiplier
	local run: Run = {
		seed = seed,
		chart = chart,
		score = SetScore.new(max),
		best = SetScore.best(weights, max),
		pointer = 1,
	}
	runs[player] = run
	publishRun(state, run)
	-- The set's fingerprint (SetChart.encode): with the plot's MixPlan, all a client needs for the notes, and what
	-- tells it a plan that was replanned since is not the one the set was built from.
	state.plot:SetAttribute("Set", SetChart.encode(seed, time, a, b))
end

-- A report on the set `seed`: the notes from number `from` on, each with its error (SetScore.MISS for a missed one).
local function onHits(player: Player, seed: number, from: number, errors: { number }, hit: RemoteEvent)
	local run = runs[player]
	local state = PlayerState.get(player)
	if not run or not state or seed ~= run.seed then
		return
	end
	-- Notes the Heartbeat already judged as overdue are skipped; the rest of the report still counts.
	local start = SetScore.reportStart(run.pointer, from, #errors)
	local notes = run.chart.notes
	if not start or from + #errors - 1 > #notes then
		return
	end
	local now = workspace:GetServerTimeNow()
	while run.pointer < from do
		judge(state, run, "miss", hit) -- notes the client skipped
	end
	for index = start, #errors do
		local err = errors[index]
		local note = notes[run.pointer]
		local grade = SetScore.grade(err)
		if grade ~= "miss" and not SetScore.onTime(note.time, now) then
			grade = "miss" -- reported before it could be played, or far too late
		end
		judge(state, run, grade, hit)
	end
	publishRun(state, run)
end

-- Whether the player is playing a set right now (the door is kind to them, Services/Door).
function Decks.inSet(player: Player): boolean
	return runs[player] ~= nil
end

-- The luck at the owner's door right now: the stars of the running hype (Economy/Boost), 1 without one. Only a DJ set
-- the owner played gives luck; a star DJ's set does not (it is not in `state.boost`).
function Decks.luck(state: PlayerState.State): number
	return Boost.luck(state.boost, workspace:GetServerTimeNow())
end

function Decks.start()
	local result = Remotes.event("SetResult")
	local refused = Remotes.event("SetRefused")
	local hit = Remotes.event("DropHit")

	Guard.handle("SetStart", { rate = { burst = 2, perSecond = 0.5 }, args = {} }, function(player)
		onStart(player, refused)
	end)
	Guard.handle("SetHits", {
		rate = { burst = 6, perSecond = 4 }, -- about 2x the honest client's 2 reports a second
		args = { Validate.number(1, 2 ^ 30), Validate.number(1, 1000), Validate.numbers(MAX_REPORT, -10, 10) },
	}, function(player, seed: number, from: number, errors: { number })
		onHits(player, seed, from, errors, hit)
	end)
	Guard.handle("SetLeave", { rate = { burst = 2, perSecond = 1 }, args = {} }, function(player)
		finish(player, result, hit)
	end)

	-- Ends sets that are over or walked away from, and hype whose time is up.
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < CHECK then
			return
		end
		elapsed = 0
		local now = workspace:GetServerTimeNow()
		for player, run in runs do
			local state = PlayerState.get(player)
			if state then
				-- Notes the client never reported are misses, so the club's reaction can't stay frozen high.
				local notes = run.chart.notes
				local judged = false
				while run.pointer <= #notes and SetScore.overdue(notes[run.pointer].time, now) do
					judge(state, run, "miss", hit)
					judged = true
				end
				if judged then
					publishRun(state, run)
				end
			end
			if not state or not atDecks(state) or now > run.chart.endTime + Balance.Set.settleSeconds then
				finish(player, result, hit)
			end
		end
		for _, state in PlayerState.all() do
			local boost = state.boost
			if boost and boost.endsAt <= now then
				state.boost = nil
				publishBoost(state)
				PlayerState.updateIncome(state)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		runs[player] = nil
	end)
end

return Decks
