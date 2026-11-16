--!strict
-- The owner's running DJ set (docs/superpowers/specs/2026-11-10-dj-set-design.md). Builds the set's notes from the
-- plot's "Set" attribute and its mix plan (the same chart the server built), judges presses against what the
-- player hears, tracks the build-up's held pad (down to the drop, let go on it), keeps the score for the screen (Music/SetScore) and reports the judged notes to the server in
-- order. UI/SetUI draws it; Controllers/Decks decides when the player is at the decks and binds the pads.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Dialogue = require(script.Parent.Parent.UI.Dialogue)
local GoalTracker = require(script.Parent.Parent.UI.GoalTracker)
local Hud = require(script.Parent.Parent.UI.Hud)
local MoveOn = require(script.Parent.Parent.UI.MoveOn)
local OwnPlot = require(script.Parent.OwnPlot)
local PlotMixes = require(script.Parent.PlotMixes)
local PlotMusic = require(script.Parent.PlotMusic)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SetChart = require(ReplicatedStorage.Shared.Music.SetChart)
local SetScore = require(ReplicatedStorage.Shared.Music.SetScore)
local SettingsPanel = require(script.Parent.Parent.UI.SettingsPanel)
local SetUI = require(script.Parent.Parent.UI.SetUI)
local Sfx = require(script.Parent.Sfx)
local Shop = require(script.Parent.Parent.UI.Shop)
local Types = require(ReplicatedStorage.Shared.Types)

local SetPlay = {}

-- The pads' keys and gamepad buttons, lane by lane.
SetPlay.KEYS = { Enum.KeyCode.D, Enum.KeyCode.F, Enum.KeyCode.J, Enum.KeyCode.K }
SetPlay.BUTTONS = { Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonA }
-- On a gamepad the held pad is also the left bumper: one thumb can't hold a face button and play the roll.
SetPlay.HOLD_BUTTON = Enum.KeyCode.ButtonL1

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

-- The build-up: whether the held pad is down, the filter that follows it (0..1), and whether the drop has ended it.
local down = false
local pressed = false -- the hold lane's key, button or finger is physically down (also before the hold is due)
local sweep = 0
local riser: AudioPlayer? = nil -- the build-up's riser, made once (nil while its sound isn't chosen)
local rising = false

local function stopRiser()
	local player = riser
	if rising and player then
		player:Stop()
	end
	rising = false
end
local menuOpen: () -> boolean = function()
	return false
end
local dropped = false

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

-- Sets the filter and passes it to the music, heard only while this plot's mix plays here.
local function setSweep(amount: number)
	sweep = math.clamp(amount, 0, 1)
	local own = plot
	if own then
		PlotMusic.setSweep(own, sweep)
	end
end

-- Lets go of the held pad without judging anything: a menu opened, the window lost focus, the set ended.
function SetPlay.releaseAll()
	down = false
	pressed = false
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
		local grade = SetScore.grade(results[applied])
		local stepped = SetScore.apply(state, grade, note.weight)
		SetUI.judged(applied, grade, state, stepped)
		if note.kind == "drop" then
			dropped = true -- the bass coming back is the drop: the filter opens
			down = false
			if grade ~= "miss" then
				Sfx.replay("setImpact", S.impactVolume)
			end
			setSweep(0)
		end
		table.insert(outbox, results[applied])
		if #outbox >= MAX_REPORT then
			send()
		end
	end
end

-- A press on a pad: the earliest unjudged note on that lane inside the window. On the hold lane during the
-- build-up the press also puts the held pad down: at its note, or again after letting go early.
function SetPlay.press(lane: number)
	local current = chart
	if not current then
		return
	end
	local now = PlotMixes.now()
	local grabbed = false
	if lane == current.holdLane then
		pressed = true
	end
	if lane == current.holdLane and not dropped and now >= current.holdTime - S.goodWindow then
		down = true
		grabbed = true
	end
	for index = applied + 1, #current.notes do
		local note = current.notes[index]
		if note.time - now > S.goodWindow then
			break
		end
		-- Ticks are judged by the pad being down when they fall due, not by a press.
		if results[index] == nil and note.lane == lane and note.kind ~= "tick" then
			local err = offset(note, now)
			if math.abs(err) <= S.goodWindow then
				-- The drop is played by letting go; pressed instead (the pad wasn't held) it is Good at best.
				if note.kind == "drop" and math.abs(err) <= S.perfectWindow then
					err = S.perfectWindow + 0.001
				end
				results[index] = err
				SetUI.hit(lane, index)
				flush()
				return
			end
		end
	end
	if not grabbed then
		SetUI.stray(lane) -- a press on nothing: no penalty
	end
end

-- A pad let go. On the held pad this is the drop's note, judged by time as the server judges it; let go too
-- early, the pad is just up (its ticks miss) and can be pressed again.
function SetPlay.release(lane: number)
	local current = chart
	if not current or lane ~= current.holdLane then
		return
	end
	pressed = false
	if not down then
		return
	end
	down = false
	local now = PlotMixes.now()
	for index = applied + 1, #current.notes do
		local note = current.notes[index]
		if note.kind == "drop" then
			if results[index] == nil then
				local err = offset(note, now)
				if math.abs(err) <= S.goodWindow then
					results[index] = err
					SetUI.hit(lane, index)
					flush()
				end
			end
			return
		end
	end
end

-- The goal tracker and the HUD's star DJ and event lines would cover the lanes on a small phone.
local function clearScreen(clear: boolean)
	Hud.setHidden(clear)
	GoalTracker.setHidden(clear)
	MoveOn.setHidden(clear)
	Shop.setHidden(clear)
	SettingsPanel.setHidden(clear)
	Dialogue.setQuiet(clear)
end

-- Every way a set ends comes here: its last note, walking away, dying (the server clears "Set").
local function stop()
	chart, score, setText = nil, nil, nil
	SetPlay.releaseAll()
	setSweep(0)
	stopRiser()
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
	dropped = false
	SetPlay.releaseAll()
	setSweep(0)
	SetUI.begin(chart :: SetChart.Chart)
	SetUI.setTrack(bTrack.title, bTrack.bpm)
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

-- The filter during the build-up: while the pad is held it rises with the build-up, let go it falls back, and
-- it opens at once on the drop.
local function moveSweep(current: SetChart.Chart, now: number, dt: number)
	if dropped or now >= current.dropTime then
		if sweep ~= 0 then
			setSweep(0)
		end
		return
	end
	local target = 0
	if down and now >= current.buildTime then
		target = (now - current.buildTime) / math.max(0.001, current.dropTime - current.buildTime)
	end
	if sweep ~= target then
		local step = dt * S.sweepEase
		setSweep(if sweep < target then math.min(target, sweep + step) else math.max(target, sweep - step))
	end
end

-- The riser: started so that it ends on the drop, full while the pad is held and ducked while it is up.
local function moveRiser(current: SetChart.Chart, now: number)
	local player = riser
	if not player then
		return
	end
	if dropped or now >= current.dropTime then
		stopRiser()
		return
	end
	local length = player.TimeLength
	local from = math.max(current.buildTime, current.dropTime - length)
	if length <= 0 or now < from then
		return
	end
	if not rising then
		rising = true
		player.TimePosition = math.max(0, length - (current.dropTime - now))
		player:Play()
	end
	player.Volume = S.riserVolume * (if down then 1 else S.riserDuck)
end

-- Every frame while a set runs (idle otherwise): the filter moves, the held pad's ticks are judged when they're
-- due (a hit when the pad is down), notes past their window are misses, reports go out.
local function update(dt: number)
	local current = chart
	if not current then
		return
	end
	local now = PlotMixes.now()
	-- The pad went down before its note and stayed down: it holds from the note on, and the note is a Good.
	if pressed and not down and not dropped and now >= current.holdTime and now < current.dropTime then
		down = true
		for index = applied + 1, #current.notes do
			local note = current.notes[index]
			if note.time > now then
				break
			end
			if note.kind == "hold" and results[index] == nil then
				results[index] = S.perfectWindow + 0.001
				SetUI.hit(note.lane, index)
			end
		end
	end
	moveSweep(current, now, dt)
	moveRiser(current, now)
	for index = applied + 1, #current.notes do
		local note = current.notes[index]
		if note.time > now then
			break
		end
		if note.kind == "tick" and results[index] == nil then
			results[index] = if down then 0 else SetScore.MISS
		end
	end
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
	-- A pad already down before its note shows as held, so the screen doesn't ask to HOLD under a held finger.
	SetUI.update(now, down or (pressed and not dropped and now < current.holdTime))
end

-- The lane of the running set's held pad (nil without a set): the gamepad's bumper presses it.
function SetPlay.holdLane(): number?
	local current = chart
	return if current then current.holdLane else nil
end

function SetPlay.active(): boolean
	return chart ~= nil
end

-- The owner leaves the decks: the server ends the set and rates what was played.
function SetPlay.leave()
	SetPlay.releaseAll()
	setSweep(0) -- the sound is back at once, before the server's end of the set arrives
	stopRiser()
	if chart then
		dropped = true -- and stays open until then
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

-- What a key's button shows on a keyboard, by the player's layout (not KeyCode.Name: non-QWERTY keyboards). Keys
-- that type no visible letter come back as blanks (Space gives " ", measured 2026-11-10): those show their name.
local function keyLabel(key: Enum.KeyCode): string
	if not UserInputService.KeyboardEnabled then
		return ""
	end
	local text = UserInputService:GetStringForKeyCode(key)
	return if string.find(text, "%S") then text else key.Name
end

local function keyLabels(): { string }
	local labels = {}
	for lane, key in SetPlay.KEYS do
		labels[lane] = keyLabel(key)
	end
	return labels
end

-- Whether a menu is open over the decks (Decks passes the check on from Main): the on-screen pads don't judge then.
function SetPlay.setMenuCheck(check: () -> boolean)
	menuOpen = check
end

function SetPlay.start()
	SetUI.build({
		pad = function(lane: number)
			if not menuOpen() then
				SetPlay.press(lane)
			end
		end,
		keys = keyLabels(),
		padUp = SetPlay.release,
	})
	riser = Sfx.prepare("setRiser")
	Sfx.prepare("setImpact")
	UserInputService.WindowFocusReleased:Connect(SetPlay.releaseAll) -- no key-up arrives once the window is away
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
