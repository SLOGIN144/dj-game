--!strict
-- The owner's running DJ set (docs/superpowers/specs/2026-11-10-dj-set-design.md). Builds the set's notes from the
-- plot's "Set" attribute and its mix plan (the same chart the server built), judges presses against what the
-- player hears, keeps the score for the screen (Music/SetScore) and reports the judged notes to the server in
-- order. UI/SetUI draws it; Controllers/Decks decides when the player is at the decks and binds the pads.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local GoalTracker = require(script.Parent.Parent.UI.GoalTracker)
local Hud = require(script.Parent.Parent.UI.Hud)
local OwnPlot = require(script.Parent.OwnPlot)
local PlotMixes = require(script.Parent.PlotMixes)
local PlotMusic = require(script.Parent.PlotMusic)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SetChart = require(ReplicatedStorage.Shared.Music.SetChart)
local SetScore = require(ReplicatedStorage.Shared.Music.SetScore)
local SetUI = require(script.Parent.Parent.UI.SetUI)
local Types = require(ReplicatedStorage.Shared.Types)

local SetPlay = {}

-- The pads' keys and gamepad buttons, lane by lane.
SetPlay.KEYS = { Enum.KeyCode.D, Enum.KeyCode.F, Enum.KeyCode.J, Enum.KeyCode.K }
SetPlay.BUTTONS = { Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonA }

local S = Balance.Set
local MAX_REPORT = 16 -- notes in one SetHits message, as Services/Decks takes them
-- How long past its time a note waits for the heard audio, when the music here runs behind the plan.
local HEARD_GRACE = 0.3

local plot: Model? = nil
local setText: string? = nil -- the "Set" fingerprint the running chart was built from
local chart: SetChart.Chart? = nil
local score: SetScore.State? = nil
local results: { [number]: number } = {} -- note number -> its error, once judged
local applied = 0 -- notes applied to the score and queued for the server, in order
local outbox: { number } = {}
local outboxFrom = 1
local lastSent = 0
local seed = 0 -- the running set's seed, from its fingerprint; names the set in every report

local function segment(plan: { Types.MixSegment }, n: number): Types.MixSegment?
	for _, entry in plan do
		if entry.n == n then
			return entry
		end
	end
	return nil
end

-- How far `now` is from the note, by the audio the player hears when their decks play this plot.
local function offset(note: SetChart.Note, now: number): number
	local heard = if plot and PlotMusic.listening() == plot then PlotMusic.heardOffset(note.n, note.beat) else nil
	return heard or (now - note.time)
end

local function send()
	if #outbox == 0 then
		return
	end
	Remotes.event("SetHits"):FireServer(seed, outboxFrom, outbox)
	outboxFrom += #outbox
	outbox = {}
	lastSent = os.clock()
end

-- Applies judged notes in order as far as they go, for the screen and the server.
local function flush()
	local current, state = chart, score
	if not current or not state then
		return
	end
	while results[applied + 1] ~= nil do
		applied += 1
		local note = current.notes[applied]
		local grade = SetScore.grade(note.kind, results[applied])
		local stepped = SetScore.apply(state, grade, note.weight)
		SetUI.judged(applied, grade, state, stepped)
		table.insert(outbox, results[applied])
		if #outbox >= MAX_REPORT then
			send()
		end
	end
end

-- A press on a pad: the earliest unjudged note on that lane inside the window.
function SetPlay.press(lane: number)
	local current = chart
	if not current then
		return
	end
	local now = PlotMixes.now()
	for index = applied + 1, #current.notes do
		local note = current.notes[index]
		if note.time - now > S.goodWindow then
			break
		end
		if results[index] == nil and note.lane == lane then
			local err = offset(note, now)
			if math.abs(err) <= S.goodWindow then
				results[index] = err
				SetUI.hit(lane, index)
				flush()
				return
			end
		end
	end
	SetUI.stray(lane) -- a press on nothing: no penalty
end

-- The goal tracker and the HUD's star DJ and event lines would cover the lanes on a small phone.
local function clearScreen(clear: boolean)
	Hud.setHidden(clear)
	GoalTracker.setHidden(clear)
end

-- Every way a set ends comes here: its last note, walking away, dying (the server clears "Set").
local function stop()
	chart, score, setText = nil, nil, nil
	SetUI.stop()
	clearScreen(false)
end

local function begin(text: string): boolean
	local own = plot
	local entry = if own then PlotMixes.get(own) else nil
	local info = SetChart.decode(text)
	if not own or not entry or not info then
		return false
	end
	local a, b = segment(entry.plan, info.a), segment(entry.plan, info.b)
	local aTrack = if a then PlotMixes.tracks[a.trackId] else nil
	local bTrack = if b then PlotMixes.tracks[b.trackId] else nil
	if not a or not b or not aTrack or not bTrack or not SetChart.matches(info, a, b) then
		return false -- the new plan hasn't arrived yet
	end
	seed = info.seed
	setText = text
	chart = SetChart.build(a, aTrack, b, bTrack, info.time, info.seed)
	score = SetScore.new(S.baseMaxMultiplier)
	results, applied, outbox, outboxFrom, lastSent = {}, 0, {}, 1, os.clock()
	SetUI.begin(chart :: SetChart.Chart)
	clearScreen(true)
	return true
end

-- On a change of the plot's "Set" or "MixPlan": the "Set" attribute can arrive before the plan it needs.
local function refresh()
	local own = plot
	local text = if own then own:GetAttribute("Set") else nil
	if typeof(text) ~= "string" then
		if chart then
			stop()
		end
	elseif text ~= setText then
		if chart then
			stop() -- another set: the server ended the last one
		end
		begin(text)
	end
end

-- Every frame while a set runs (idle otherwise): notes past their window are misses, reports go out.
local function update()
	local current = chart
	if not current then
		return
	end
	local now = PlotMixes.now()
	for index = applied + 1, #current.notes do
		local note = current.notes[index]
		local late = now - note.time
		if late <= S.goodWindow then
			break
		end
		if results[index] == nil then
			-- Still inside the window by the heard audio: the music here is behind the plan, wait for it.
			if offset(note, now) <= S.goodWindow and late <= S.goodWindow + HEARD_GRACE then
				break
			end
			results[index] = SetScore.MISS
		end
	end
	flush()
	if #outbox > 0 and os.clock() - lastSent >= S.reportSeconds then
		send()
	end
	SetUI.update(now)
end

function SetPlay.active(): boolean
	return chart ~= nil
end

-- The owner leaves the decks: the server ends the set and rates what was played.
function SetPlay.leave()
	if chart then
		send()
		Remotes.event("SetLeave"):FireServer()
	end
end

local function hypeSeconds(stars: number): number
	local own = plot
	local endsAt = if own then own:GetAttribute("BoostEndsAt") else nil
	if typeof(endsAt) == "number" then
		return endsAt - workspace:GetServerTimeNow()
	end
	local hype = S.hype[stars]
	return if hype then hype.seconds else 0
end

-- What each pad shows: its key on a keyboard, by the player's layout (not KeyCode.Name: non-QWERTY keyboards).
local function keyLabels(): { string }
	local labels = {}
	for lane, key in SetPlay.KEYS do
		labels[lane] = if UserInputService.KeyboardEnabled then UserInputService:GetStringForKeyCode(key) else ""
	end
	return labels
end

function SetPlay.start()
	SetUI.build({ pad = SetPlay.press, keys = keyLabels() })
	Remotes.event("SetResult").OnClientEvent
		:Connect(function(stars: unknown, share: unknown, top: unknown, tip: unknown, hype: unknown)
			if
				typeof(stars) == "number"
				and typeof(share) == "number"
				and typeof(top) == "number"
				and typeof(tip) == "number"
				and typeof(hype) == "number"
			then
				SetUI.result({
					stars = stars,
					share = share,
					top = top,
					tip = tip,
					hype = hype,
					hypeSeconds = hypeSeconds(stars),
				})
			end
		end)
	Remotes.event("SetRefused").OnClientEvent:Connect(function()
		SetUI.notice("The mix is changing, try again in a moment")
	end)
	RunService.RenderStepped:Connect(update)
	task.spawn(function()
		local own = OwnPlot.wait()
		plot = own
		-- Deferred: PlotMixes decodes the new plan on the same change, in no promised order.
		local function later()
			task.defer(refresh)
		end
		own:GetAttributeChangedSignal("Set"):Connect(later)
		own:GetAttributeChangedSignal("MixPlan"):Connect(later)
		refresh()
	end)
end

return SetPlay
