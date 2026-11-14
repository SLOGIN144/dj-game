--!strict
-- The DJ set screen (docs/superpowers/specs/2026-11-10-dj-set-design.md): four lanes over the decks where the
-- set's notes fall onto a hit line, four pads under them (keys D F J K, the touch buttons), the combo and the
-- multiplier beside the lanes with a bar to the next step, a grade at the pad on every judged note, and the
-- rating card at the end. Controllers/SetPlay feeds it. The drop note is wider and gold.
--
-- The build-up (docs/superpowers/specs/2026-11-13-build-up-hold-design.md) stays on the lanes: a long bar falls
-- in the hold lane from the pad's press to the drop, lit while the pad is down, with the gold drop note on its
-- top end; the roll falls in the other lanes. Nothing is dragged and no control replaces the lanes.
--
-- Nothing is created per frame or per note: the notes come from a pool, and the pops and flashes are animated
-- in `update` from the time they started, not with a tween per hit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local SetChart = require(ReplicatedStorage.Shared.Music.SetChart)
local SetScore = require(ReplicatedStorage.Shared.Music.SetScore)
local Style = require(script.Parent.Style)

local SetUI = {}

export type Handlers = {
	pad: (lane: number) -> (),
	keys: { string }, -- the label on each pad ("" for none), e.g. from UserInputService:GetStringForKeyCode
	padUp: (lane: number) -> (), -- the mouse button or finger that pressed the pad was let go
}
export type Result = {
	stars: number,
	share: number, -- the score as a share of the best possible one
	top: number, -- the highest multiplier reached
	tip: number,
	hype: number, -- the plot's income multiplier now
	hypeSeconds: number, -- how long it lasts
}

local LANES = 4
local PAD_WIDTH = 72
local PAD_HEIGHT = 64 -- at least 64 px on the small phone (the plan)
local PAD_SHADOW = 5 -- room under the pads for their shadow
local GAP = 10 -- between lanes and between pads
local LANES_WIDTH = LANES * PAD_WIDTH + (LANES - 1) * GAP
local SIDE_WIDTH = 140 -- the combo column left of the lanes
local SIDE_HEIGHT = 100 -- short enough to stay clear of the decks' Tracks button on a small phone
SetUI.STAGE_WIDTH = LANES_WIDTH + 2 * (SIDE_WIDTH + GAP)
SetUI.LANES_WIDTH = LANES_WIDTH -- the decks screen puts its side buttons just outside the lanes
local STAGE_HEIGHT = 0.58 -- of the screen, under the HUD's hype line on a small phone
local MAX_STAGE_HEIGHT = 520
local FALL_PIXELS_PER_SECOND = 420 -- the fastest a note falls
local MIN_LOOKAHEAD = 0.9 -- seconds a note is on screen at least: on a short phone screen notes fall slower
local MAX_LOOKAHEAD = 1.6 -- and at most
local POOL = 24 -- note frames; a dense peak shows about 10 at once
local NOTE_HEIGHT = 18
local DROP_HEIGHT = 28
local DROP_EXTRA = 14 -- px the drop note is wider than a lane
local LANE_INSET = 6 -- px a note is narrower than its lane on each side
local GRADE_SECONDS = 0.6 -- a grade rises and fades this long
local GRADE_RISE = 46 -- px
local FLASH_SECONDS = 0.18 -- a pad flash
local POP_SECONDS = 0.35 -- the multiplier pop
local POP_SCALE = 0.45 -- how much bigger the multiplier gets when it steps up
local RESULT_SECONDS = 6
local NOTICE_SECONDS = 2
local STAR_SIZE = 46
local HOLD_INSET = 16 -- px the held pad's long bar is narrower than its lane on each side
local HOLD_HELD = 0.1 -- the bar's transparency while the pad is down
local HOLD_IDLE = 0.65 -- and while it is up
local HELD_PAD = 0.5 -- the held pad's own glow

local GRADE_TEXT = { perfect = "PERFECT!", good = "GOOD", miss = "MISS" }
local GRADE_COLOUR = { perfect = Style.GOLD, good = Style.GOOD, miss = Style.MUTED }

type Slot = { frame: Frame, look: string }

local gui: ScreenGui
local stage: Frame
local lanes: Frame
local slots: { Slot } = {}
local shown = 0 -- slots in use last frame
local pads: { TextButton } = {}
local flashes: { Frame } = {}
local flashAt: { number } = {}
local grades: { TextLabel } = {} -- one per lane
local gradeAt: { number } = {}
local gradeBase: { UDim2 } = {}
local multiplierLabel: TextLabel
local multiplierScale: UIScale
local comboLabel: TextLabel
local stepFill: Frame
local popAt = -math.huge
local notice: TextLabel
local noticeToken = 0
local card: Frame
local cardScale: UIScale
local cardStars: { Frame } = {}
local cardStarRow: Frame
local cardNoStars: TextLabel
local cardLines: { TextLabel } = {}
local cardToken = 0

local chart: SetChart.Chart? = nil
local first = 1 -- the first note that may still be on screen
local gone: { [number]: boolean } = {} -- notes hit: they leave the lane at once

-- The build-up.
local holdBar: Frame
local holdHint: TextLabel
local hintShown = false
local padInputs: { [number]: InputObject } = {} -- the mouse button or finger holding each on-screen pad
local onPadUp: (lane: number) -> () = function(_: number) end
local dropDone = false

local function laneX(lane: number): number
	return (lane - 1) * (PAD_WIDTH + GAP) + PAD_WIDTH / 2
end

-- An eight-pointed star from two rotated squares, until there are generated icons.
local function star(parent: Instance, name: string, position: UDim2): Frame
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = position
	holder.Size = UDim2.fromOffset(STAR_SIZE, STAR_SIZE)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	Style.graphic(holder)
	for index, rotation in { 0, 45 } do
		local square = Instance.new("Frame")
		square.Name = "Point" .. index
		square.AnchorPoint = Vector2.new(0.5, 0.5)
		square.Position = UDim2.fromScale(0.5, 0.5)
		square.Size = UDim2.fromScale(0.72, 0.72)
		square.Rotation = rotation
		square.BorderSizePixel = 0
		square.BackgroundColor3 = Style.GOLD
		square.Parent = holder
		Style.corner(square, UDim.new(0, 4))
		Style.stroke(square, Style.OUTLINE_COLOUR)
	end
	return holder
end

local function paintStar(holder: Frame, lit: boolean)
	for _, child in holder:GetChildren() do
		if child:IsA("Frame") then
			child.BackgroundColor3 = if lit then Style.GOLD else Style.WELL
		end
	end
end

local function buildLanes()
	lanes = Instance.new("Frame")
	lanes.Name = "Lanes"
	lanes.AnchorPoint = Vector2.new(0.5, 0)
	lanes.Position = UDim2.fromScale(0.5, 0)
	lanes.Size = UDim2.new(0, LANES_WIDTH, 1, -(PAD_HEIGHT + PAD_SHADOW + GAP))
	lanes.BackgroundTransparency = 1
	lanes.ClipsDescendants = true -- a note leaves at the hit line
	lanes.Parent = stage
	Style.graphic(lanes)

	for lane = 1, LANES do
		local strip = Instance.new("Frame")
		strip.Name = "Lane" .. lane
		strip.AnchorPoint = Vector2.new(0.5, 0)
		strip.Position = UDim2.fromOffset(laneX(lane), 0)
		strip.Size = UDim2.new(0, PAD_WIDTH, 1, 0)
		strip.BackgroundColor3 = Style.WELL
		strip.BackgroundTransparency = 0.45
		strip.BorderSizePixel = 0
		strip.Parent = lanes
		Style.corner(strip)
	end

	local line = Instance.new("Frame")
	line.Name = "HitLine"
	line.AnchorPoint = Vector2.new(0, 1)
	line.Position = UDim2.fromScale(0, 1)
	line.Size = UDim2.new(1, 0, 0, 4)
	line.BorderSizePixel = 0
	line.ZIndex = 2
	line.Parent = lanes
	Style.follow(line, "BackgroundColor3")

	for index = 1, POOL do
		local frame = Instance.new("Frame")
		frame.Name = "Note" .. index
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Size = UDim2.fromOffset(PAD_WIDTH - 2 * LANE_INSET, NOTE_HEIGHT)
		frame.BackgroundColor3 = Style.TEXT
		frame.BorderSizePixel = 0
		frame.Visible = false
		frame.ZIndex = 3
		frame.Parent = lanes
		Style.corner(frame, UDim.new(0, 6))
		Style.stroke(frame, Style.OUTLINE_COLOUR)
		slots[index] = { frame = frame, look = "pad" }
	end

	holdBar = Instance.new("Frame")
	holdBar.Name = "Hold"
	holdBar.AnchorPoint = Vector2.new(0.5, 0)
	holdBar.BackgroundTransparency = HOLD_IDLE
	holdBar.BorderSizePixel = 0
	holdBar.Visible = false
	holdBar.ZIndex = 2
	holdBar.Parent = lanes
	Style.follow(holdBar, "BackgroundColor3")
	Style.corner(holdBar, UDim.new(0, 6))

	holdHint = Style.label(lanes, "HoldHint", "HOLD", UDim2.fromOffset(PAD_WIDTH + GAP, 24), UDim2.new(), Style.WARN)
	holdHint.AnchorPoint = Vector2.new(0.5, 1)
	holdHint.ZIndex = 4
	holdHint.Visible = false
	Style.overGame(holdHint)

	for lane = 1, LANES do
		local grade = Style.label(
			lanes,
			"Grade" .. lane,
			"",
			UDim2.fromOffset(PAD_WIDTH + GAP, 24), -- no wider than a lane and its gap: side by side they overlapped
			UDim2.new(0, laneX(lane), 1, -20),
			Style.GOLD
		)
		grade.AnchorPoint = Vector2.new(0.5, 1)
		grade.ZIndex = 4
		grade.TextTransparency = 1
		Style.overGame(grade)
		grades[lane] = grade
		gradeAt[lane] = -math.huge
		gradeBase[lane] = grade.Position
	end
end

-- Whether `input` ending releases the pad held by `held`. A finger is only released by its own InputObject
-- (lifting another finger must not let go); the mouse button matches by type.
local function ends(held: InputObject, input: InputObject): boolean
	if input == held then
		return true
	end
	return held.UserInputType == Enum.UserInputType.MouseButton1
		and input.UserInputType == Enum.UserInputType.MouseButton1
end

local function letGo(lane: number)
	if padInputs[lane] then
		padInputs[lane] = nil
		onPadUp(lane)
	end
end

-- Lets go of an on-screen pad when its mouse button or finger ends, or the window is lost.
local function watchPads()
	UserInputService.InputEnded:Connect(function(input)
		for lane = 1, LANES do
			local held = padInputs[lane]
			if held and ends(held, input) then
				letGo(lane)
			end
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		for lane = 1, LANES do
			letGo(lane)
		end
	end)
end

local function buildPads(handlers: Handlers)
	local row = Instance.new("Frame")
	row.Name = "Pads"
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.fromScale(0.5, 1)
	row.Size = UDim2.fromOffset(LANES_WIDTH, PAD_HEIGHT + PAD_SHADOW)
	row.BackgroundTransparency = 1
	row.Parent = stage
	for lane = 1, LANES do
		local pad = Style.button(
			row,
			"Pad" .. lane,
			handlers.keys[lane] or "",
			UDim2.fromOffset(PAD_WIDTH, PAD_HEIGHT),
			UDim2.fromOffset((lane - 1) * (PAD_WIDTH + GAP), 0),
			"accent"
		)
		-- A deliberate exception to "buttons use Activated": that fires on release, and a rhythm pad has to
		-- react (and be judged) on the press. The pad is a TextButton, so it is Active and gets InputBegan.
		pad.InputBegan:Connect(function(input)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				padInputs[lane] = input
				handlers.pad(lane)
			end
		end)
		local flash = Instance.new("Frame")
		flash.Name = "Flash"
		flash.Size = UDim2.fromScale(1, 1)
		flash.BackgroundColor3 = Style.TEXT
		flash.BackgroundTransparency = 1
		flash.BorderSizePixel = 0
		-- Part of the pad's look, so it sinks with the press and stays under the key letter; as the label's
		-- sibling it counted as a box touching the letter (UI/UiChecker).
		flash.Parent = pad:FindFirstChild("Surface")
		Style.corner(flash)
		pads[lane] = pad
		flashes[lane] = flash
		flashAt[lane] = -math.huge
	end
end

local function buildSide()
	local side = Instance.new("Frame")
	side.Name = "Combo"
	side.Size = UDim2.fromOffset(SIDE_WIDTH, SIDE_HEIGHT)
	side.BackgroundTransparency = 1
	side.Parent = stage

	multiplierLabel = Style.label(side, "Multiplier", "x1", UDim2.fromOffset(SIDE_WIDTH, 52), UDim2.new(), Style.GOLD)
	Style.overGame(multiplierLabel)
	multiplierScale = Instance.new("UIScale")
	multiplierScale.Parent = multiplierLabel
	comboLabel = Style.label(side, "Count", "COMBO 0", UDim2.fromOffset(SIDE_WIDTH, 22), UDim2.fromOffset(0, 56))
	Style.overGame(comboLabel)

	local bar = Instance.new("Frame")
	bar.Name = "Step"
	bar.Position = UDim2.fromOffset(8, 86)
	bar.Size = UDim2.fromOffset(SIDE_WIDTH - 16, 10)
	bar.BackgroundColor3 = Style.WELL
	bar.BorderSizePixel = 0
	bar.Parent = side
	Style.graphic(bar)
	Style.corner(bar, UDim.new(1, 0))
	Style.stroke(bar, Style.OUTLINE_COLOUR)
	stepFill = Instance.new("Frame")
	stepFill.Name = "Fill"
	stepFill.Size = UDim2.fromScale(0, 1)
	stepFill.BorderSizePixel = 0
	stepFill.Parent = bar
	Style.follow(stepFill, "BackgroundColor3")
	Style.corner(stepFill, UDim.new(1, 0))
end

local function buildCard()
	-- Named "Panel": a card over the middle of the screen on purpose (UI/UiChecker's modal list).
	card = Style.panel(gui, "Panel", UDim2.fromOffset(300, 236), UDim2.fromScale(0.5, 0.45), Vector2.new(0.5, 0.5))
	card.Visible = false
	cardScale = Instance.new("UIScale")
	cardScale.Parent = card
	Style.label(card, "Title", "Set done!", UDim2.new(1, -84, 0, 30), UDim2.fromOffset(16, 12)).TextXAlignment =
		Enum.TextXAlignment.Left
	Style.closeButton(card).Activated:Connect(function()
		card.Visible = false
	end)

	local stars = Instance.new("Frame")
	cardStarRow = stars
	stars.Name = "Stars"
	stars.AnchorPoint = Vector2.new(0.5, 0)
	stars.Position = UDim2.new(0.5, 0, 0, 62)
	stars.Size = UDim2.fromOffset(3 * STAR_SIZE + 2 * 16, STAR_SIZE)
	stars.BackgroundTransparency = 1
	stars.Parent = card
	Style.graphic(stars)
	for index = 1, 3 do
		cardStars[index] = star(
			stars,
			"Star" .. index,
			UDim2.fromOffset((index - 1) * (STAR_SIZE + 16) + STAR_SIZE / 2, STAR_SIZE / 2)
		)
	end
	cardNoStars = Style.label(
		card,
		"NoStars",
		"Keep the combo going next time",
		UDim2.new(1, -32, 0, STAR_SIZE),
		UDim2.fromOffset(16, 62),
		Style.MUTED,
		Style.BODY
	)
	cardNoStars.TextWrapped = true
	cardNoStars.Visible = false

	for index, colour in { Style.TEXT, Style.GOOD, Style.GOLD } do
		local line = Style.label(
			card,
			"Line" .. index,
			"",
			UDim2.new(1, -32, 0, 26),
			UDim2.fromOffset(16, 116 + (index - 1) * 36),
			colour
		)
		cardLines[index] = line
	end
end

function SetUI.build(handlers: Handlers)
	gui = Style.screen("Set")
	-- Above the decks screen (5) and under the panels the player opens (the shop is 7).
	gui.DisplayOrder = 6

	stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.AnchorPoint = Vector2.new(0.5, 1)
	stage.Position = UDim2.new(0.5, 0, 1, -6)
	stage.Size = UDim2.new(0, SetUI.STAGE_WIDTH, STAGE_HEIGHT, 0)
	stage.BackgroundTransparency = 1
	stage.Visible = false
	stage.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(SetUI.STAGE_WIDTH, MAX_STAGE_HEIGHT)
	limit.Parent = stage

	buildLanes()
	buildPads(handlers)
	buildSide()
	buildCard()
	onPadUp = handlers.padUp
	watchPads()

	-- One line above the decks button (the decks screen's main button is 96 px with its shadow).
	notice = Style.label(gui, "Notice", "", UDim2.fromOffset(360, 26), UDim2.new(0.5, 0, 1, -118), Style.WARN)
	notice.AnchorPoint = Vector2.new(0.5, 1)
	Style.overGame(notice)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function drawScore(score: SetScore.State)
	multiplierLabel.Text = "x" .. score.multiplier
	comboLabel.Text = "COMBO " .. score.combo
	local from = SetScore.threshold(score.multiplier)
	local share = if score.multiplier >= score.maxMultiplier
		then 1
		else (score.combo - from) / math.max(1, SetScore.threshold(score.multiplier + 1) - from)
	stepFill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
end

function SetUI.begin(newChart: SetChart.Chart)
	chart = newChart
	first, gone = 1, {}
	for _, slot in slots do
		slot.frame.Visible = false
	end
	shown = 0
	popAt = -math.huge
	drawScore(SetScore.new(1))
	card.Visible = false
	lanes.Visible = true
	stage.Visible = true
	gui.Enabled = true

	dropDone = false
	table.clear(padInputs)
end

local function show(frame: GuiObject, visible: boolean)
	if frame.Visible ~= visible then
		frame.Visible = visible
	end
end

-- The held pad's long bar: from where its press falls (the hit line, once it is due) up to the drop's note.
local function drawHold(current: SetChart.Chart, now: number, holding: boolean, travel: number, speed: number)
	local S = Balance.Set
	local visible = not dropDone
		and (current.holdTime - now) * speed <= travel
		and now <= current.dropTime + S.goodWindow
	show(holdBar, visible)
	local hint = visible and not holding and now >= current.holdTime - S.goodWindow and now < current.dropTime
	if hint ~= hintShown then
		hintShown = hint
		holdHint.Visible = hint
	end
	if not visible then
		return
	end
	local bottom = math.min(travel, travel - (current.holdTime - now) * speed)
	local top = math.clamp(travel - (current.dropTime - now) * speed, 0, bottom)
	holdBar.Position = UDim2.fromOffset(laneX(current.holdLane), top)
	holdBar.Size = UDim2.fromOffset(PAD_WIDTH - 2 * HOLD_INSET, bottom - top)
	holdBar.BackgroundTransparency = if holding then HOLD_HELD else HOLD_IDLE
	holdHint.Position = UDim2.new(0, laneX(current.holdLane), 0.5, 0)
end

local function fade(started: number, now: number, seconds: number): number
	return math.clamp((now - started) / seconds, 0, 1)
end

-- `holding`: whether the build-up's held pad is down.
function SetUI.update(now: number, holding: boolean)
	local current = chart
	if not current then
		return
	end
	local clock = os.clock()
	-- A held finger can end without an InputEnded (a cancelled touch).
	for lane = 1, LANES do
		local held = padInputs[lane]
		if
			held
			and (held.UserInputState == Enum.UserInputState.End or held.UserInputState == Enum.UserInputState.Cancel)
		then
			letGo(lane)
		end
	end

	-- The notes: each reaches the hit line at its time.
	local travel = lanes.AbsoluteSize.Y
	local lookahead = math.clamp(travel / FALL_PIXELS_PER_SECOND, MIN_LOOKAHEAD, MAX_LOOKAHEAD)
	local speed = travel / lookahead
	drawHold(current, now, holding, travel, speed)
	local notes = current.notes
	while first <= #notes and (now - notes[first].time) * speed > DROP_HEIGHT do
		first += 1
	end
	local used = 0
	for index = first, #notes do
		local note = notes[index]
		local ahead = note.time - now
		if ahead > lookahead or used >= POOL then
			break
		end
		-- The held pad's ticks aren't notes to press: the long bar shows them.
		if not gone[index] and note.kind ~= "tick" then
			used += 1
			local slot = slots[used]
			local look = if note.kind == "drop" then "drop" else "pad"
			if slot.look ~= look then
				slot.look = look
				local drop = look == "drop"
				slot.frame.Size = if drop
					then UDim2.fromOffset(PAD_WIDTH + DROP_EXTRA, DROP_HEIGHT)
					else UDim2.fromOffset(PAD_WIDTH - 2 * LANE_INSET, NOTE_HEIGHT)
				slot.frame.BackgroundColor3 = if drop then Style.GOLD else Style.TEXT
			end
			slot.frame.Position = UDim2.fromOffset(laneX(note.lane), travel - ahead * speed)
			slot.frame.Visible = true
		end
	end
	for index = used + 1, shown do
		slots[index].frame.Visible = false
	end
	shown = used

	-- Grades rise and fade, pads flash, the multiplier pops.
	for key, grade in grades do
		local t = fade(gradeAt[key], clock, GRADE_SECONDS)
		grade.Position = gradeBase[key] - UDim2.fromOffset(0, GRADE_RISE * t)
		grade.TextTransparency = t * t
	end
	for lane = 1, LANES do
		local flash = fade(flashAt[lane], clock, FLASH_SECONDS)
		local idle = if holding and not dropDone and lane == current.holdLane then HELD_PAD else 1
		flashes[lane].BackgroundTransparency = 0.35 + (idle - 0.35) * flash
	end
	local pop = fade(popAt, clock, POP_SECONDS)
	multiplierScale.Scale = 1 + POP_SCALE * (1 - pop) * (1 - pop)
end

-- A press that hit note `index` on `lane`: the note leaves the lane and the pad flashes, before the note's
-- grade is known (it is applied in order, SetUI.judged).
function SetUI.hit(lane: number, index: number)
	gone[index] = true
	flashAt[lane] = os.clock()
	flashes[lane].BackgroundColor3 = Style.TEXT
end

-- A press on nothing: a small, dim pad flash, and no penalty.
function SetUI.stray(lane: number)
	if flashes[lane] then
		flashAt[lane] = os.clock()
		flashes[lane].BackgroundColor3 = Style.MUTED
	end
end

function SetUI.judged(index: number, grade: SetScore.Grade, score: SetScore.State, steppedUp: boolean)
	local current = chart
	local note = if current then current.notes[index] else nil
	if not note then
		return
	end
	-- A tick of the held pad pops only when it was missed: the lit bar already says it is held.
	if note.kind ~= "tick" or grade == "miss" then
		local label = grades[note.lane]
		label.Text = if note.kind == "drop" and grade ~= "miss" then "DROP!" else GRADE_TEXT[grade]
		label.TextColor3 = GRADE_COLOUR[grade]
		gradeAt[note.lane] = os.clock()
	end
	if note.kind == "drop" then
		dropDone = true
	end
	if steppedUp then
		popAt = os.clock()
	end
	drawScore(score)
end

function SetUI.stop()
	chart = nil
	table.clear(padInputs)
	holdBar.Visible = false
	holdHint.Visible = false
	hintShown = false
	stage.Visible = false
	for _, slot in slots do
		slot.frame.Visible = false
	end
	shown = 0
end

local function minutes(seconds: number): string
	local whole = math.max(0, math.floor(seconds + 0.5))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

function SetUI.result(result: Result)
	gui.Enabled = true
	local stars = math.clamp(math.floor(result.stars), 0, 3)
	for index, holder in cardStars do
		paintStar(holder, index <= stars)
	end
	-- The row, not each star: hidden stars still left the row's box over the 0-star line.
	cardStarRow.Visible = stars > 0
	cardNoStars.Visible = stars == 0
	cardLines[1].Text = string.format("Score %d%%   Best x%d", math.floor(result.share * 100 + 0.5), result.top)
	cardLines[2].Text = if result.tip > 0 then "Tip " .. Format.money(result.tip) else "No tip this time"
	cardLines[3].Text = if stars > 0 and result.hype > 1
		then string.format("HYPE x%s for %s", tostring(result.hype), minutes(result.hypeSeconds))
		else ""
	card.Visible = true
	cardScale.Scale = 0.8
	TweenService:Create(cardScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	cardToken += 1
	local token = cardToken
	task.delay(RESULT_SECONDS, function()
		if token == cardToken then
			card.Visible = false
		end
	end)
end

function SetUI.notice(text: string)
	gui.Enabled = true
	notice.Text = text
	noticeToken += 1
	local token = noticeToken
	task.delay(NOTICE_SECONDS, function()
		if token == noticeToken then
			notice.Text = ""
		end
	end)
end

return SetUI
