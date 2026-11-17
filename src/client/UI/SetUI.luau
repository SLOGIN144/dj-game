--!strict
-- The DJ set screen (docs/superpowers/specs/2026-11-10-dj-set-design.md), in the UI Kit v2 look
-- (docs/concept/ui-v2/09-dj-set.png): four lanes in perspective that run from a vanishing point at the top to
-- the hit line, hex pads on the line (keys D F J K, the touch buttons), a vertical hype meter on the left, the
-- tips, the countdown to the drop and the playing track along the top, the multiplier and BPM as round dials on
-- the right, a grade pop with the tip it earned, and the rating card at the end. Controllers/SetPlay feeds it.
--
-- The build-up (docs/superpowers/specs/2026-11-13-build-up-hold-design.md) stays on the lanes: a long bar falls
-- in the hold lane from the pad's press to the drop, lit while the pad is down, with the gold drop note on its
-- top end; the roll falls in the other lanes. Nothing is dragged and no control replaces the lanes.
--
-- Perspective changes only where a note is drawn, never when: a note's fall is still its time to the hit
-- divided by the look-ahead, and `fall` (0 at the vanishing point, 1 on the hit line) scales its position,
-- width and height. Nothing is created per frame or per note: the notes come from a pool, and the pops and
-- flashes are animated in `update` from the time they started, not with a tween per hit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)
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

-- Design px (Style.canvas), from 09-dj-set.png (reference px x2, measured from under the top bar); a phone takes the
-- numbers of 10-dj-set-phone.png instead (`usePhone`, in build).
local LANES = 4
local SPACING = 200 -- between pad centres, and between the lane lines at the hit line
local PAD_WIDTH = 170 -- the pad tap area
local PAD_HEIGHT = 150
local HEX = 104 -- a pad hexagon, flat side to flat side
local STAGE_TOP = 110 -- the vanishing point, where the lanes meet
local STAGE_BOTTOM = 72 -- the lanes end this far above the canvas's bottom edge
local HIT_FROM_BOTTOM = 110 -- the hit line, from the bottom of the stage
local BOARD_WIDTH = 960 -- the stage: wide enough for the lane lines run down to its bottom edge
SetUI.LANES_WIDTH = 3 * SPACING + PAD_WIDTH -- the pad row
SetUI.STAGE_WIDTH = BOARD_WIDTH
-- What the stage's height was reserved for before perspective (a pad row and a gap under the lanes). The fall time
-- is still worked out from this, so a note falls exactly as long as before.
local FALL_RESERVE = 79 -- what the stage height was reduced by before the stage grew (pad row, shadow, gap)
local FALL_SCREEN_SHARE = 0.58 -- the stage height the fall time is still worked out from, as a share of the screen
local FALL_MAX_STAGE = 520 -- and its cap
local FALL_PIXELS_PER_SECOND = 420 -- the fastest a note falls
local MIN_LOOKAHEAD = 0.9 -- seconds a note is on screen at least: on a short phone screen notes fall slower
local MAX_LOOKAHEAD = 1.6 -- and at most
local POOL = 24 -- note frames; a dense peak shows about 10 at once
local NOTE_WIDTH = 120 -- on the hit line
local NOTE_HEIGHT = 32
local DROP_WIDTH = 150
local DROP_HEIGHT = 44
local MIN_SCALE = 0.04 -- a note far up the lanes is never smaller than this
local LINE_WIDTH = 6 -- the lane line core; glow lines around it are wider
-- The long bar is one straight neon line along its lane's centre: two glow frames and the bright core, widest first.
-- `lit` is how much of the pad-down brightness each layer keeps (transparency = 1 - brightness * lit).
local HOLD_LAYERS = { { width = 56, lit = 0.3 }, { width = 34, lit = 0.55 }, { width = 18, lit = 1 } }
local GRADE_SECONDS = 0.6 -- a grade rises and fades this long
local GRADE_RISE = 50
local GRADE_POP = 0.12 -- seconds the grade takes to settle from its pop
local GRADE_POP_SCALE = 0.35
local TIP_WINDOW = 0.35 -- seconds after a grade in which the tips total's step is shown as its "+$"
local FLASH_SECONDS = 0.18 -- a pad flash
local POP_SECONDS = 0.35 -- the multiplier pop
local POP_SCALE = 0.45 -- how much bigger the multiplier gets when it steps up
local RESULT_SECONDS = 6
local NOTICE_SECONDS = 2
local STAR_SIZE = 72
local HOLD_IDLE = 0.65 -- the long bar's transparency while the pad is up
local HOLD_HELD = 0.1 -- and while it is down
local HELD_PAD = 0.5 -- the held pad's own glow
local HYPE_SEGMENTS = 12
local DROP_SEGMENTS = 4
local DIAL = 160
local DIAL_RING = 10
local CAPTION = UiKit.CAPTION -- small captions
local NOW_PLAYING_WIDTH = 244
local NOW_PLAYING_HEIGHT = 68
local COLUMN_RIGHT = 52 -- the right column's gap to the canvas's right edge
local COLUMN_TOP = 128 -- the now-playing card, under the money counter
local DIAL_GAP = 84 -- between the card and the BPM dial, and between the dials
local TIPS = { x = 52, y = 32, w = 168, h = 92 }
local DROP_PANEL = { y = 24, w = 300, h = 80 }
local HYPE = { x = 52, y = 252, w = 64, bottom = 290 } -- the meter's caption top; it ends `bottom` above the canvas's end
local GRADE_SIZE = 150 -- PERFECT
local TIP_SIZE = 52 -- +$120
local GRADE_AT = 0.27 -- the grade's centre, as a share of the hit line's height
local GRADE_TILT = -4 -- degrees
local BORDER_INSET = 20 -- the faint frame round the set screen
local BORDER_TRANSPARENCY = 0.7

-- 10-dj-set-phone.png, in design px.
local function usePhone()
	SPACING, PAD_WIDTH, PAD_HEIGHT, HEX = 110, 100, 96, 86
	STAGE_TOP, STAGE_BOTTOM, HIT_FROM_BOTTOM, BOARD_WIDTH = 86, 0, 86, 560
	NOTE_WIDTH, NOTE_HEIGHT, DROP_WIDTH, DROP_HEIGHT = 70, 24, 90, 32
	DIAL, DIAL_RING = 88, 7
	NOW_PLAYING_WIDTH, NOW_PLAYING_HEIGHT = 191, 57
	COLUMN_RIGHT, COLUMN_TOP, DIAL_GAP = 23, 108, 12
	TIPS = { x = 22, y = 13, w = 152, h = 66 }
	DROP_PANEL = { y = 10, w = 182, h = 52 }
	HYPE = { x = 30, y = 170, w = 36, bottom = 70 }
	GRADE_SIZE, TIP_SIZE, GRADE_AT = 84, 34, 0.24
	SetUI.LANES_WIDTH = 3 * SPACING + PAD_WIDTH
	SetUI.STAGE_WIDTH = BOARD_WIDTH
end

-- Sampled from docs/concept/ui-v2/09-dj-set.png: the left two lanes are cyan, the right two the kit's pink.
local CYAN = Color3.fromRGB(47, 211, 237)
local CYAN_TOP = Color3.fromRGB(138, 235, 249)
local PINK = UiKit.PAINT.main.top
local PINK_TOP = Color3.fromRGB(255, 118, 172)
local GOLD_TOP = Color3.fromRGB(252, 218, 125)
local GOLD_BOTTOM = Color3.fromRGB(223, 154, 29)
local LANE_COLOUR = { CYAN, CYAN, PINK, PINK }
local LANE_TOP = { CYAN_TOP, CYAN_TOP, PINK_TOP, PINK_TOP }
local DROP_KIND = LANES + 1 -- a note slot's colour key: the lane, or this for the drop
local PAD_FILL = UiKit.PAINT.row.bottom

local SQRT3 = math.sqrt(3)

local GRADE_TEXT = { perfect = "PERFECT", good = "GOOD", miss = "MISS" }
local GRADE_COLOUR = { perfect = Style.GOLD, good = Style.GOOD, miss = Style.MUTED }

type Slot = { frame: Frame, stroke: UIStroke, gradient: UIGradient, glow: Frame, kind: number }

local gui: ScreenGui
local canvas: Frame
local top: Frame -- everything that shows only while a set runs, except the stage
local stage: Frame
local lanes: Frame
local lines: { { Frame } } = {} -- per lane line: its halo, glow and core
local hitLine: Frame
local hitGlows: { Frame } = {}
local hitAt = -math.huge
local padGlows: { { Frame } } = {}
local padGlowShown: { number } = {}
local holdSlices: { Frame } = {}
local holdShownBase = -1
local laneSize = Vector2.zero
local hitY = 0
local slots: { Slot } = {}
local shown = 0 -- slots in use last frame
local pads: { TextButton } = {}
local flashes: { { Frame } } = {}
local flashAt: { number } = {}
local flashShown: { number } = {}
local gradeLabel: TextLabel
local gradeScale: UIScale
local tipLabel: TextLabel
local gradeAt = -math.huge
local gradeBase: UDim2
local tipBase: UDim2
local multiplierLabel: TextLabel
local multiplierScale: UIScale
local comboCaption: TextLabel
local comboSet: (fraction: number) -> ()
local hypeSet: (fraction: number) -> ()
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

-- The strip along the top and the sides.
local tipsLabel: TextLabel
local tipsTotal = 0
local trackLabel: TextLabel
local bpmDial: Frame
local bpmLabel: TextLabel
local bpmSet: (fraction: number) -> ()
local dropPanel: Frame
local dropNumber: TextLabel
local dropSet: (fraction: number) -> ()
local dropShown = -1
local dropCount = -1

local chart: SetChart.Chart? = nil
local first = 1 -- the first note that may still be on screen
local gone: { [number]: boolean } = {} -- notes hit: they leave the lane at once

-- The build-up.
local holdBar: Frame
local holdHint: TextLabel
local holdRing: Frame
local holdRingSet: (fraction: number) -> ()
local hintShown = false
local padInputs: { [number]: InputObject } = {} -- the mouse button or finger holding each on-screen pad
local onPadUp: (lane: number) -> () = function(_: number) end
local dropDone = false

-- Where a lane's centre is across the stage, on the hit line (`scale` 1) or nearer the vanishing point.
local function laneOffset(lane: number, scale: number): number
	return (lane - (LANES + 1) / 2) * SPACING * scale
end

-- A thin-text line (the kit's captions, 12 px) that doesn't scale.
local function caption(parent: Instance, name: string, text: string, size: UDim2, position: UDim2, colour: Color3?)
	local label = Style.label(parent, name, text, size, position, colour or Style.MUTED, Style.BODY)
	label.TextScaled = false
	label.TextSize = CAPTION
	return label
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

-- A regular hexagon (point up once its holder is turned 30 degrees) from three rotated rectangles.
-- `flat` is the distance between two parallel sides.
local function hexLayer(parent: Instance, name: string, flat: number, colour: Color3, z: number): { Frame }
	local parts: { Frame } = {}
	for index, rotation in { 0, 60, 120 } do
		local part = Instance.new("Frame")
		part.Name = name .. index
		part.AnchorPoint = Vector2.new(0.5, 0.5)
		part.Position = UDim2.fromScale(0.5, 0.5)
		part.Size = UDim2.fromOffset(flat / SQRT3, flat)
		part.Rotation = rotation
		part.BackgroundColor3 = colour
		part.BorderSizePixel = 0
		part.ZIndex = z
		part.Parent = parent
		Style.corner(part, UDim.new(0, 4))
		parts[index] = part
	end
	return parts
end

-- A ring of `thickness` px that fills clockwise from the top. `set(fraction)` moves it. Two half-circle
-- clippers each show half of a stroke with a hard-edged gradient, and the gradients are turned: the right half
-- takes the first 180 degrees, the left half the rest.
local function arcRing(
	parent: Instance,
	name: string,
	diameter: number,
	thickness: number,
	colour: Color3
): (Frame, (fraction: number) -> ())
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.Size = UDim2.fromOffset(diameter, diameter)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	Style.graphic(holder)
	local inner = diameter - 2 * thickness -- the stroke is drawn outside the circle it outlines
	local gradients: { UIGradient } = {}
	for index = 1, 2 do
		local right = index == 2
		local clip = Instance.new("Frame")
		clip.Name = if right then "Right" else "Left"
		clip.Size = UDim2.fromOffset(diameter / 2, diameter)
		clip.Position = UDim2.fromOffset(if right then diameter / 2 else 0, 0)
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.Parent = holder
		local circle = Instance.new("Frame")
		circle.Name = "Circle"
		circle.Size = UDim2.fromOffset(inner, inner)
		circle.Position = UDim2.fromOffset(thickness - (if right then diameter / 2 else 0), thickness)
		circle.BackgroundTransparency = 1
		circle.Parent = clip
		Style.corner(circle, UDim.new(0.5, 0))
		local stroke = Instance.new("UIStroke")
		stroke.Color = colour
		stroke.Thickness = thickness
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = circle
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(0.501, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Rotation = if right then 0 else 180
		gradient.Parent = stroke
		gradients[index] = gradient
	end
	local shownRight, shownLeft = 0, 180
	local function set(fraction: number)
		local degrees = math.clamp(fraction, 0, 1) * 360
		local right = math.clamp(degrees, 0, 180)
		local left = math.clamp(degrees, 180, 360)
		if right ~= shownRight then
			shownRight = right
			gradients[2].Rotation = right
		end
		if left ~= shownLeft then
			shownLeft = left
			gradients[1].Rotation = left
		end
	end
	return holder, set
end

-- A round dial: dark glass, an empty track and a ring that fills, the value in the middle and a caption under it.
local function dial(
	parent: Instance,
	name: string,
	position: UDim2,
	colour: Color3
): (Frame, TextLabel, TextLabel, (fraction: number) -> ())
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.AnchorPoint = Vector2.new(1, 0)
	holder.Position = position
	holder.Size = UDim2.fromOffset(DIAL, DIAL)
	holder.BackgroundColor3 = UiKit.WELL
	holder.BackgroundTransparency = UiKit.WELL_TRANSPARENCY
	holder.BorderSizePixel = 0
	holder.Parent = parent
	Style.graphic(holder)
	Style.corner(holder, UDim.new(0.5, 0))
	Style.stroke(holder, Style.OUTLINE_COLOUR)
	local inset = math.max(4, math.floor(DIAL * 0.05))
	local track = Instance.new("Frame")
	track.Name = "Track"
	local trackInner = DIAL - 2 * (inset + DIAL_RING)
	track.Size = UDim2.fromOffset(trackInner, trackInner)
	track.Position = UDim2.fromOffset(inset + DIAL_RING, inset + DIAL_RING)
	track.BackgroundTransparency = 1
	track.Parent = holder
	Style.corner(track, UDim.new(0.5, 0))
	local trackStroke = Instance.new("UIStroke")
	trackStroke.Color = UiKit.TAB_OFF
	trackStroke.Thickness = DIAL_RING
	trackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	trackStroke.Parent = track
	local ring, set = arcRing(holder, "Fill", DIAL - 2 * inset, DIAL_RING, colour)
	ring.Position = UDim2.fromOffset(inset, inset)
	local value =
		Style.label(holder, "Value", "", UDim2.fromScale(0.7, 0.3), UDim2.new(0.15, 0, 0.5, -DIAL * 0.27), Style.TEXT)
	value.TextScaled = false
	value.TextSize = math.floor(DIAL * 0.27)
	local small = Style.label(
		holder,
		"Caption",
		"",
		UDim2.fromScale(0.7, 0.14),
		UDim2.new(0.15, 0, 0.5, DIAL * 0.06),
		Style.MUTED,
		Style.BODY_BOLD
	)
	small.TextScaled = false
	small.TextSize = math.max(UiKit.MIN_TEXT_PHONE, math.floor(DIAL * 0.1))
	return holder, value, small, set
end

-- A vertical segmented meter, the first segments from the bottom lit. `set(fraction)` lights them.
local function verticalBar(
	parent: Instance,
	name: string,
	segments: number,
	size: UDim2,
	position: UDim2
): (Frame, (fraction: number) -> ())
	local bar = Instance.new("Frame")
	bar.Name = name
	bar.Size = size
	bar.Position = position
	bar.BackgroundTransparency = 1
	bar.Parent = parent
	Style.graphic(bar)
	local cells: { Frame } = {}
	local colours: { Color3 } = {}
	for index = 1, segments do
		local cell = Instance.new("Frame")
		cell.Name = "Segment" .. index
		cell.Size = UDim2.new(1, 0, 1 / segments, -6)
		cell.Position = UDim2.fromScale(0, (segments - index) / segments)
		cell.BackgroundColor3 = UiKit.WELL
		cell.BackgroundTransparency = UiKit.WELL_TRANSPARENCY
		cell.BorderSizePixel = 0
		cell.Parent = bar
		Style.corner(cell, UDim.new(0, 8))
		Style.stroke(cell, Style.OUTLINE_COLOUR)
		cells[index] = cell
		-- Pink at the bottom up to the kit's orange.
		colours[index] = UiKit.PAINT.main.top:Lerp(UiKit.PAINT.main.bottom, (index - 1) / math.max(1, segments - 1))
	end
	local lit = -1
	local function set(fraction: number)
		local count = math.floor(math.clamp(fraction, 0, 1) * segments + 0.5)
		if count == lit then
			return
		end
		lit = count
		for index, cell in cells do
			cell.BackgroundColor3 = if index <= count then colours[index] else UiKit.WELL
			cell.BackgroundTransparency = if index <= count then 0 else UiKit.WELL_TRANSPARENCY
		end
	end
	set(0)
	return bar, set
end

-- A lane line from the vanishing point at the top to the bottom of the stage, as one thin rotated frame.
local LINE_LAYERS = {
	{ width = 40, transparency = 0.9 }, -- the halo
	{ width = 18, transparency = 0.7 }, -- the glow
	{ width = LINE_WIDTH, transparency = 0 }, -- the bright core
}

-- A lane line: three stacked frames, a wide faint halo, a glow and the neon core, all turned to the same angle.
local function buildLine(index: number): { Frame }
	local colour = if index < 3 then CYAN elseif index == 3 then Style.TEXT else PINK
	local layers: { Frame } = {}
	for layer, look in LINE_LAYERS do
		local line = Instance.new("Frame")
		line.Name = "Line" .. index .. "_" .. layer
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BorderSizePixel = 0
		line.BackgroundColor3 = colour
		line.BackgroundTransparency = look.transparency
		line.ZIndex = layer
		line.Parent = lanes
		-- Fades in from the vanishing point (the frame's own top end).
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85),
			NumberSequenceKeypoint.new(1, 0),
		})
		fade.Parent = line
		layers[layer] = line
	end
	return layers
end

-- Lays the lane lines and the hit line out for the stage's size: only when it changes.
local function layout()
	-- The stage's real size, in the canvas's design px.
	local size = lanes.AbsoluteSize / Style.scale()
	if size == laneSize or size.Y <= HIT_FROM_BOTTOM + 8 then
		return
	end
	laneSize = size
	hitY = size.Y - HIT_FROM_BOTTOM
	local centre = size.X / 2
	local deepest = size.Y / hitY -- the scale at the bottom edge
	for index = 1, LANES + 1 do
		local across = (index - (LANES + 2) / 2) * SPACING * deepest
		local length = math.sqrt(across * across + size.Y * size.Y)
		for layer, line in lines[index] do
			line.Size = UDim2.fromOffset(LINE_LAYERS[layer].width, length)
			line.Position = UDim2.fromOffset(centre + across / 2, size.Y / 2)
			-- A frame turned clockwise swings its bottom end left: a line whose bottom runs right turns the other way.
			line.Rotation = -math.deg(math.atan2(across, size.Y))
		end
	end
	hitLine.Position = UDim2.fromOffset(centre, hitY)
	for _, glow in hitGlows do
		glow.Position = UDim2.fromOffset(centre, hitY)
	end
	gradeBase = UDim2.new(0.5, 0, 0, math.floor(hitY * GRADE_AT))
	tipBase = gradeBase + UDim2.fromOffset(0, math.floor(GRADE_SIZE * 0.72))
end

local function buildLanes()
	lanes = Instance.new("Frame")
	lanes.Name = "Lanes"
	lanes.Size = UDim2.fromScale(1, 1)
	lanes.BackgroundTransparency = 1
	lanes.ClipsDescendants = true -- the lines and notes end at the stage's edge
	lanes.Parent = stage
	Style.graphic(lanes)

	for index = 1, LANES + 1 do
		lines[index] = buildLine(index)
	end

	-- The hit line: a wide faint halo and a glow under the bright line.
	for index, look in { { height = 40, transparency = 0.9 }, { height = 16, transparency = 0.6 } } do
		local glow = Instance.new("Frame")
		glow.Name = "HitGlow" .. index
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Size = UDim2.fromOffset(LANES * SPACING * 1.08, look.height)
		glow.BorderSizePixel = 0
		glow.BackgroundColor3 = Style.WARN
		glow.BackgroundTransparency = look.transparency
		glow.ZIndex = 1
		glow.Parent = lanes
		Style.corner(glow, UDim.new(0.5, 0))
		hitGlows[index] = glow
	end
	hitLine = Instance.new("Frame")
	hitLine.Name = "HitLine"
	hitLine.AnchorPoint = Vector2.new(0.5, 0.5)
	hitLine.Size = UDim2.fromOffset(LANES * SPACING * 1.08, 5)
	hitLine.BorderSizePixel = 0
	hitLine.BackgroundColor3 = Style.WARN
	hitLine.ZIndex = 2
	hitLine.Parent = lanes

	for index = 1, POOL do
		local frame = Instance.new("Frame")
		frame.Name = "Note" .. index
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Size = UDim2.fromOffset(NOTE_WIDTH, NOTE_HEIGHT)
		frame.BackgroundColor3 = Color3.new(1, 1, 1)
		frame.BorderSizePixel = 0
		frame.Visible = false
		frame.ZIndex = 3
		frame.Parent = lanes
		Style.corner(frame, UDim.new(0.5, 0)) -- a pill
		-- A bright rim in the lane's light colour, and a soft glow of the lane's colour behind the pill (a child
		-- with a negative ZIndex draws under its parent).
		local stroke = Style.stroke(frame, Style.TEXT)
		local glow = Instance.new("Frame")
		glow.Name = "Glow"
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Position = UDim2.fromScale(0.5, 0.5)
		glow.Size = UDim2.new(1, 24, 1, 24)
		glow.BackgroundTransparency = 0.65
		glow.BorderSizePixel = 0
		glow.ZIndex = -1
		glow.Parent = frame
		Style.corner(glow, UDim.new(0.5, 0))
		-- A gem: lighter on top, the lane's colour underneath.
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Parent = frame
		slots[index] = { frame = frame, stroke = stroke, gradient = gradient, glow = glow, kind = 0 }
	end

	-- The held pad's long bar: one straight neon line (three frames: two glows and a core) along the lane's centre
	-- line, turned to the lane's angle.
	holdBar = Instance.new("Frame")
	holdBar.Name = "Hold"
	holdBar.Size = UDim2.fromScale(1, 1)
	holdBar.BackgroundTransparency = 1
	holdBar.Visible = false
	holdBar.ZIndex = 2
	holdBar.Parent = lanes
	Style.graphic(holdBar)
	for index in HOLD_LAYERS do
		local piece = Instance.new("Frame")
		piece.Name = "Line" .. index
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.BackgroundColor3 = Style.WARN
		piece.BorderSizePixel = 0
		piece.Parent = holdBar
		Style.corner(piece, UDim.new(0.5, 0))
		holdSlices[index] = piece
	end

	holdHint = Style.label(lanes, "HoldHint", "HOLD", UDim2.fromOffset(SPACING, 36), UDim2.new(), Style.GOLD)
	holdHint.TextScaled = false
	holdHint.TextSize = math.floor(HEX * 0.28)
	holdHint.AnchorPoint = Vector2.new(0.5, 1)
	holdHint.ZIndex = 4
	holdHint.Visible = false
	Style.overGame(holdHint)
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

local function setFlash(lane: number, transparency: number)
	if flashShown[lane] ~= transparency then
		flashShown[lane] = transparency
		for _, part in flashes[lane] do
			part.BackgroundTransparency = transparency
		end
	end
end

local function colourFlash(lane: number, colour: Color3)
	for _, part in flashes[lane] do
		part.BackgroundColor3 = colour
	end
end

local function buildPads(handlers: Handlers)
	local row = Instance.new("Frame")
	row.Name = "Pads"
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Position = UDim2.new(0.5, 0, 1, -HIT_FROM_BOTTOM)
	row.Size = UDim2.fromOffset(SetUI.LANES_WIDTH, PAD_HEIGHT)
	row.BackgroundTransparency = 1
	row.ZIndex = 3
	row.Parent = stage
	for lane = 1, LANES do
		-- A TextButton for the press, with the hexagon drawn in it. Not a Style.button: that one is a rounded
		-- rectangle, and a rhythm pad has to react (and be judged) on the press, which `Activated` (on release) can't.
		local pad = Instance.new("TextButton")
		pad.Name = "Pad" .. lane
		pad.AnchorPoint = Vector2.new(0.5, 0.5)
		pad.Position = UDim2.fromOffset((lane - 1) * SPACING + PAD_WIDTH / 2, PAD_HEIGHT / 2)
		pad.Size = UDim2.fromOffset(PAD_WIDTH, PAD_HEIGHT)
		pad.BackgroundTransparency = 1
		pad.Text = ""
		pad.AutoButtonColor = false
		pad.Parent = row
		pad.InputBegan:Connect(function(input)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				padInputs[lane] = input
				handlers.pad(lane)
			end
		end)

		local hex = Instance.new("Frame")
		hex.Name = "Hex"
		hex.AnchorPoint = Vector2.new(0.5, 0.5)
		hex.Position = UDim2.fromScale(0.5, 0.5)
		hex.Size = UDim2.fromOffset(HEX, HEX)
		hex.Rotation = 30 -- a point up
		hex.BackgroundTransparency = 1
		hex.Parent = pad
		Style.graphic(hex)
		-- A neon glow ring in the lane's colour round the pad: two soft hexagons under it. They brighten on a hit.
		local glows = hexLayer(hex, "Halo", HEX + 34, LANE_COLOUR[lane], 0)
		for _, part in hexLayer(hex, "Glow", HEX + 18, LANE_COLOUR[lane], 0) do
			table.insert(glows, part)
		end
		for _, part in glows do
			part.BackgroundTransparency = 0.8
		end
		padGlows[lane] = glows
		padGlowShown[lane] = 0.8
		hexLayer(hex, "Outline", HEX + 2 * Style.OUTLINE, Style.OUTLINE_COLOUR, 1)
		hexLayer(hex, "Rim", HEX, LANE_COLOUR[lane], 2)
		hexLayer(hex, "Fill", HEX - 8, PAD_FILL, 3)
		-- The press: a lit hexagon over the dark one.
		local flash = hexLayer(hex, "Flash", HEX - 8, Style.TEXT, 4)
		for _, part in flash do
			part.BackgroundTransparency = 1
		end

		local key = Style.label(
			pad,
			"Key",
			handlers.keys[lane] or "",
			UDim2.fromOffset(HEX * 0.6, HEX * 0.5),
			UDim2.fromScale(0.5, 0.5),
			Style.TEXT
		)
		key.TextScaled = false
		key.TextSize = math.floor(HEX * 0.4)
		key.AnchorPoint = Vector2.new(0.5, 0.5)
		key.ZIndex = 5

		pads[lane] = pad
		flashes[lane] = flash
		flashAt[lane] = -math.huge
		flashShown[lane] = 1
	end

	-- The held pad's ring: fills clockwise through the build-up. It is moved onto the held pad's button in `begin`.
	holdRing, holdRingSet = arcRing(pads[1], "HoldRing", HEX * 1.6, math.max(7, math.floor(HEX * 0.11)), Style.GOLD)
	holdRing.AnchorPoint = Vector2.new(0.5, 0.5)
	holdRing.Position = UDim2.fromScale(0.5, 0.5)
	holdRing.ZIndex = 0
	holdRing.Visible = false
end

-- Tips top left, the countdown to the drop top centre, the playing track top right, the BPM and multiplier dials
-- under it, and the hype meter down the left.
local function buildHud()
	top = Instance.new("Frame")
	top.Name = "Hud"
	top.Size = UDim2.fromScale(1, 1)
	top.BackgroundTransparency = 1
	top.Visible = false
	Style.hold(top, true) -- only while a set runs: the UI checker leaves it out otherwise
	top.Parent = canvas

	-- The thin frame round the whole set screen (09-dj-set.png): a faint rounded outline just inside the canvas.
	local border = Instance.new("Frame")
	border.Name = "Border"
	border.Position = UDim2.fromOffset(BORDER_INSET, BORDER_INSET)
	border.Size = UDim2.new(1, -2 * BORDER_INSET, 1, -2 * BORDER_INSET)
	border.BackgroundTransparency = 1
	border.ZIndex = 0
	border:SetAttribute("UiDecor", true) -- a drawing round everything: the UI checker leaves it out
	border.Parent = top
	Style.corner(border, UDim.new(0, UiKit.PANEL_RADIUS))
	Style.stroke(border, Color3.new(1, 1, 1)).Transparency = BORDER_TRANSPARENCY

	local tips = Style.panel(top, "Tips", UDim2.fromOffset(TIPS.w, TIPS.h), UDim2.fromOffset(TIPS.x, TIPS.y))
	local tipsCaption = caption(
		tips,
		"Caption",
		"TIPS THIS SET",
		UDim2.new(1, -24, 0, CAPTION + 2),
		UDim2.fromOffset(16, TIPS.h * 0.14)
	)
	tipsCaption.TextXAlignment = Enum.TextXAlignment.Left
	tipsLabel = Style.label(
		tips,
		"Amount",
		"$0",
		UDim2.new(1, -24, 0, TIPS.h * 0.4),
		UDim2.fromOffset(16, TIPS.h * 0.42),
		Style.GOLD
	)
	tipsLabel.TextScaled = false
	tipsLabel.TextSize = math.floor(TIPS.h * 0.36)
	tipsLabel.TextXAlignment = Enum.TextXAlignment.Left

	-- DROP IN and the count, centred together, and the four segments under them.
	dropPanel = Style.panel(
		top,
		"DropIn",
		UDim2.fromOffset(DROP_PANEL.w, DROP_PANEL.h),
		UDim2.new(0.5, 0, 0, DROP_PANEL.y),
		Vector2.new(0.5, 0)
	)
	dropPanel.Visible = false
	local textSize = math.floor(DROP_PANEL.h * 0.36)
	local dropText = Style.label(
		dropPanel,
		"Text",
		"DROP IN",
		UDim2.new(0.5, 6, 0, textSize + 6),
		UDim2.fromOffset(0, DROP_PANEL.h * 0.1),
		Style.TEXT
	)
	dropText.TextScaled = false
	dropText.TextSize = textSize
	dropText.TextXAlignment = Enum.TextXAlignment.Right
	dropNumber = Style.label(
		dropPanel,
		"Number",
		"",
		UDim2.new(0.5, -14, 0, textSize + 6),
		UDim2.new(0.5, 14, 0, DROP_PANEL.h * 0.1),
		Style.GOLD
	)
	dropNumber.TextScaled = false
	dropNumber.TextSize = textSize
	dropNumber.TextXAlignment = Enum.TextXAlignment.Left
	local _, set = Style.progressBar(
		dropPanel,
		"Bar",
		DROP_SEGMENTS,
		UDim2.new(1, -52, 0, math.floor(DROP_PANEL.h * 0.15)),
		UDim2.new(0, 26, 1, -math.floor(DROP_PANEL.h * 0.32))
	)
	dropSet = set

	-- The right column under the money counter, which the HUD moves up here during a set.
	local playing = Style.panel(
		top,
		"NowPlaying",
		UDim2.fromOffset(NOW_PLAYING_WIDTH, NOW_PLAYING_HEIGHT),
		UDim2.new(1, -COLUMN_RIGHT, 0, COLUMN_TOP),
		Vector2.new(1, 0)
	)
	local note = Style.icon(
		playing,
		"Note",
		"music",
		UDim2.fromOffset(NOW_PLAYING_HEIGHT * 0.42, NOW_PLAYING_HEIGHT * 0.42),
		UDim2.new(0, NOW_PLAYING_HEIGHT * 0.38, 0.5, 0),
		UiKit.PAINT.main.top
	)
	note.ZIndex = 2
	local textLeft = NOW_PLAYING_HEIGHT * 0.72
	local playingCaption = caption(
		playing,
		"Caption",
		"NOW PLAYING",
		UDim2.new(1, -textLeft - 12, 0, CAPTION + 2),
		UDim2.fromOffset(textLeft, NOW_PLAYING_HEIGHT * 0.14)
	)
	playingCaption.TextXAlignment = Enum.TextXAlignment.Left
	trackLabel = Style.label(
		playing,
		"Track",
		"",
		UDim2.new(1, -textLeft - 12, 0, NOW_PLAYING_HEIGHT * 0.38),
		UDim2.fromOffset(textLeft, NOW_PLAYING_HEIGHT * 0.44),
		Style.TEXT,
		Style.BODY_BOLD
	)
	trackLabel.TextScaled = false
	trackLabel.TextSize = math.floor(NOW_PLAYING_HEIGHT * 0.33)
	trackLabel.TextTruncate = Enum.TextTruncate.AtEnd
	trackLabel.TextXAlignment = Enum.TextXAlignment.Left

	local dialTop = COLUMN_TOP + NOW_PLAYING_HEIGHT + DIAL_GAP
	local bpmCaption: TextLabel
	bpmDial, bpmLabel, bpmCaption, bpmSet = dial(top, "Bpm", UDim2.new(1, -COLUMN_RIGHT, 0, dialTop), CYAN)
	bpmDial.Visible = false
	bpmCaption.Text = "BPM"
	local comboDial, value, small, ring =
		dial(top, "ComboDial", UDim2.new(1, -COLUMN_RIGHT, 0, dialTop + DIAL + DIAL_GAP), Style.WARN)
	multiplierLabel, comboCaption, comboSet = value, small, ring
	multiplierLabel.Text = "x1"
	comboCaption.Text = "COMBO"
	multiplierScale = Instance.new("UIScale")
	multiplierScale.Parent = multiplierLabel
	Style.graphic(comboDial)

	-- The hype meter: the multiplier's steps, filling as the combo climbs.
	local hype = Instance.new("Frame")
	hype.Name = "HypeMeter"
	hype.Position = UDim2.fromOffset(HYPE.x, HYPE.y)
	hype.Size = UDim2.new(0, HYPE.w, 1, -(HYPE.y + HYPE.bottom))
	hype.BackgroundTransparency = 1
	hype.Parent = top
	local hypeCaption =
		caption(hype, "Caption", "HYPE", UDim2.new(1, 24, 0, CAPTION + 2), UDim2.fromOffset(-12, 0), Style.WARN)
	hypeCaption.FontFace = Style.BODY_BOLD
	hypeCaption:SetAttribute("UiOverhang", true) -- the word is wider than the meter
	local _bar, setHype =
		verticalBar(hype, "Bar", HYPE_SEGMENTS, UDim2.new(1, 0, 1, -(CAPTION + 14)), UDim2.fromOffset(0, CAPTION + 14))
	hypeSet = setHype
	-- The right column ends here; the dialogue's chip sits under it (UI/Dialogue, Config/UiKit SET_COLUMN_BOTTOM).
end

local function buildCard()
	-- Named "Panel": a card over the middle of the screen on purpose (UI/UiChecker's modal list).
	card = Style.panel(canvas, "Panel", UDim2.fromOffset(480, 380), UDim2.fromScale(0.5, 0.45), Vector2.new(0.5, 0.5))
	card.Visible = false
	cardScale = Instance.new("UIScale")
	cardScale.Parent = card
	Style.title(card, "SET DONE!", 260)
	Style.closeButton(card).Activated:Connect(function()
		card.Visible = false
	end)

	local stars = Instance.new("Frame")
	cardStarRow = stars
	stars.Name = "Stars"
	stars.AnchorPoint = Vector2.new(0.5, 0)
	stars.Position = UDim2.new(0.5, 0, 0, 70)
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
		UDim2.new(1, -48, 0, STAR_SIZE),
		UDim2.fromOffset(24, 70),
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
			UDim2.new(1, -48, 0, 40),
			UDim2.fromOffset(24, 172 + (index - 1) * 56),
			colour
		)
		cardLines[index] = line
	end
end

function SetUI.build(handlers: Handlers)
	Style.waitForScreen()
	if Style.isPhone() then
		usePhone() -- the screen's arrangement is chosen once, when the set screen is built
	end
	gui = Style.screen("Set")
	-- Above the decks screen (5) and under the panels the player opens (the shop is 7).
	gui.DisplayOrder = 6
	canvas = Style.canvas(gui)

	buildHud()

	stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.AnchorPoint = Vector2.new(0.5, 1)
	stage.Position = UDim2.new(0.5, 0, 1, -STAGE_BOTTOM)
	stage.Size = UDim2.new(0, BOARD_WIDTH, 1, -(STAGE_TOP + STAGE_BOTTOM))
	stage.BackgroundTransparency = 1
	stage.Visible = false
	stage.Parent = canvas
	Style.graphic(stage) -- the pads sit on the lanes on purpose
	Style.hold(stage, true)
	-- Its box is mostly empty (thin lines meeting at the top): what sits beside the lanes may overlap the box.
	stage:SetAttribute("UiModal", true)

	buildLanes()
	buildPads(handlers)

	-- The grade pop and the tip it earned, over the lanes.
	-- PERFECT: big gold-to-orange letters with a thick dark outline, tilted a little (09-dj-set.png).
	gradeLabel = Style.label(
		stage,
		"Grade",
		"",
		UDim2.fromOffset(GRADE_SIZE * 6, GRADE_SIZE * 1.2),
		UDim2.new(0.5, 0, 0, 60),
		Color3.new(1, 1, 1)
	)
	gradeLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	gradeLabel.ZIndex = 6
	gradeLabel.TextScaled = false
	gradeLabel.TextSize = GRADE_SIZE
	gradeLabel.Rotation = GRADE_TILT
	gradeLabel.TextTransparency = 1
	Style.overGame(gradeLabel)
	local gradeOutline = gradeLabel:FindFirstChild("TextOutline") :: UIStroke?
	if gradeOutline then
		gradeOutline.Thickness = math.max(3, math.floor(GRADE_SIZE * 0.06)) -- the reference's thick outline on big letters
	end
	local gradeGradient = Instance.new("UIGradient")
	gradeGradient.Name = "Shine"
	gradeGradient.Color = ColorSequence.new(UiKit.PAINT.gold.top, UiKit.PAINT.gold.bottom)
	gradeGradient.Rotation = 90
	gradeGradient.Parent = gradeLabel
	gradeScale = Instance.new("UIScale")
	gradeScale.Parent = gradeLabel
	tipLabel = Style.label(
		stage,
		"Tip",
		"",
		UDim2.fromOffset(TIP_SIZE * 6, TIP_SIZE * 1.2),
		UDim2.new(0.5, 0, 0, 94),
		Style.GOLD
	)
	tipLabel.TextScaled = false
	tipLabel.TextSize = TIP_SIZE
	tipLabel.Rotation = GRADE_TILT
	tipLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	tipLabel.ZIndex = 6
	tipLabel.TextTransparency = 1
	Style.overGame(tipLabel)
	gradeBase = gradeLabel.Position
	tipBase = tipLabel.Position

	buildCard()
	onPadUp = handlers.padUp
	watchPads()

	-- One line under the countdown.
	notice = Style.label(
		canvas,
		"Notice",
		"",
		UDim2.fromOffset(560, 36),
		UDim2.new(0.5, 0, 0, DROP_PANEL.y + DROP_PANEL.h + 12),
		Style.WARN
	)
	notice.TextScaled = false
	notice.TextSize = 30
	notice.AnchorPoint = Vector2.new(0.5, 0)
	Style.overGame(notice)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function drawScore(score: SetScore.State)
	multiplierLabel.Text = "x" .. score.multiplier
	comboCaption.Text = "COMBO"
	local from = SetScore.threshold(score.multiplier)
	local share = if score.multiplier >= score.maxMultiplier
		then 1
		else (score.combo - from) / math.max(1, SetScore.threshold(score.multiplier + 1) - from)
	share = math.clamp(share, 0, 1)
	comboSet(share)
	hypeSet((score.multiplier - 1 + share) / math.max(1, score.maxMultiplier))
end

function SetUI.begin(newChart: SetChart.Chart)
	chart = newChart
	first, gone = 1, {}
	for _, slot in slots do
		slot.frame.Visible = false
	end
	shown = 0
	popAt = -math.huge
	gradeAt = -math.huge
	drawScore(SetScore.new(1))
	comboSet(0) -- nothing earned yet, whatever the empty score's single step says
	hypeSet(0)
	tipsTotal = 0
	tipsLabel.Text = Format.money(0)
	dropShown, dropCount = -1, -1
	card.Visible = false
	lanes.Visible = true
	Style.hold(top, false)
	top.Visible = true
	Style.hold(stage, false)
	stage.Visible = true
	gui.Enabled = true
	laneSize = Vector2.zero
	layout()
	-- The held pad's ring goes round whichever pad this set holds.
	holdRing.Parent = pads[newChart.holdLane]
	holdRing.Visible = false

	dropDone = false
	table.clear(padInputs)
end

-- The track the set plays over, shown top right as NOW PLAYING; `bpm` (if known) fills the BPM dial.
function SetUI.setTrack(title: string, bpm: number?)
	trackLabel.Text = title
	if bpm and bpm > 0 then
		bpmLabel.Text = tostring(math.floor(bpm + 0.5))
		bpmSet(math.clamp((bpm - 60) / 120, 0, 1)) -- a gauge from 60 to 180 BPM
		bpmDial.Visible = true
	else
		bpmDial.Visible = false
	end
end

-- The tips earned so far this set (the total, not a step). Its step since the last call shows as "+$" under a
-- grade that was just given.
function SetUI.setTips(total: number)
	local step = total - tipsTotal
	tipsTotal = total
	tipsLabel.Text = Format.money(total)
	if step > 0 and os.clock() - gradeAt <= TIP_WINDOW then
		tipLabel.Text = "+" .. Format.money(step)
	end
end

local function show(frame: GuiObject, visible: boolean)
	if frame.Visible ~= visible then
		frame.Visible = visible
	end
end

-- The held pad's long bar: from where its press falls (the hit line, once it is due) up to the drop's note, in
-- perspective along the pad's lane. `lookahead` is the seconds a note takes to fall.
local function drawHold(current: SetChart.Chart, now: number, holding: boolean, lookahead: number)
	local S = Balance.Set
	local visible = not dropDone and (current.holdTime - now) <= lookahead and now <= current.dropTime + S.goodWindow
	show(holdBar, visible)
	local hint = visible and not holding and now >= current.holdTime - S.goodWindow and now < current.dropTime
	if hint ~= hintShown then
		hintShown = hint
		holdHint.Visible = hint
	end
	local ringShown = visible and holding
	show(holdRing, ringShown)
	if ringShown then
		holdRingSet((now - current.holdTime) / math.max(0.001, current.dropTime - current.holdTime))
	end
	if not visible then
		return
	end
	local centre = laneSize.X / 2
	-- How far down the lanes, 0 at the vanishing point and 1 on the hit line.
	local bottom = math.min(1, 1 - (current.holdTime - now) / lookahead)
	local upper = math.clamp(1 - (current.dropTime - now) / lookahead, 0, bottom)
	-- The lane's centre line runs straight from the vanishing point (centre, 0): a point at depth s is at
	-- (centre + offset * s, hitY * s). The bar is one straight line along it, the same width all the way.
	local offset = laneOffset(current.holdLane, 1)
	local dx, dy = offset * (bottom - upper), hitY * (bottom - upper)
	local length = math.sqrt(dx * dx + dy * dy)
	local rotation = -math.deg(math.atan2(dx, dy))
	local middle = (upper + bottom) / 2
	local base = if holding then HOLD_HELD else HOLD_IDLE
	local repaint = base ~= holdShownBase
	holdShownBase = base
	for index, piece in holdSlices do
		piece.Position = UDim2.fromOffset(centre + offset * middle, hitY * middle)
		piece.Size = UDim2.fromOffset(HOLD_LAYERS[index].width, length)
		piece.Rotation = rotation
		if repaint then
			piece.BackgroundTransparency = 1 - (1 - base) * HOLD_LAYERS[index].lit
		end
	end
	holdHint.Position = UDim2.fromOffset(centre + laneOffset(current.holdLane, 1), hitY - PAD_HEIGHT / 2 - 4)
end

local function fade(started: number, now: number, seconds: number): number
	return math.clamp((now - started) / seconds, 0, 1)
end

-- Colours a pooled note for its lane (or the drop) once, when its look changes.
local function paintSlot(slot: Slot, kind: number)
	slot.kind = kind
	if kind == DROP_KIND then
		slot.gradient.Color = ColorSequence.new(GOLD_TOP, GOLD_BOTTOM)
		slot.stroke.Color = GOLD_TOP
		slot.glow.BackgroundColor3 = Style.GOLD
	else
		slot.gradient.Color = ColorSequence.new(LANE_TOP[kind], LANE_COLOUR[kind])
		slot.stroke.Color = LANE_TOP[kind]
		slot.glow.BackgroundColor3 = LANE_COLOUR[kind]
	end
end

-- `holding`: whether the build-up's held pad is down.
function SetUI.update(now: number, holding: boolean)
	local current = chart
	if not current then
		return
	end
	local clock = os.clock()
	layout()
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

	-- The notes: each reaches the hit line at its time. The fall time comes from the stage's height as it always
	-- did; only where on the screen the note is drawn is perspective.
	-- The fall time is still worked out from the stage as it was (0.58 of the screen, 520 px at most), not from
	-- the bigger stage drawn now.
	local fallStage = math.min(gui.AbsoluteSize.Y * FALL_SCREEN_SHARE, FALL_MAX_STAGE)
	local fallLength = math.max(1, fallStage - FALL_RESERVE)
	local lookahead = math.clamp(fallLength / FALL_PIXELS_PER_SECOND, MIN_LOOKAHEAD, MAX_LOOKAHEAD)
	local speed = fallLength / lookahead
	local centre = laneSize.X / 2
	drawHold(current, now, holding, lookahead)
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
			local drop = note.kind == "drop"
			local kind = if drop then DROP_KIND else note.lane
			if slot.kind ~= kind then
				paintSlot(slot, kind)
			end
			-- 0 at the vanishing point, 1 on the hit line, a little over once past it.
			local fall = 1 - ahead / lookahead
			local scale = math.max(fall, MIN_SCALE)
			local frame = slot.frame
			-- Along the lane's centre line (which starts at the vanishing point); only the size has a minimum.
			frame.Position = UDim2.fromOffset(centre + laneOffset(note.lane, fall), hitY * fall)
			frame.Size = UDim2.fromOffset(
				(if drop then DROP_WIDTH else NOTE_WIDTH) * scale,
				math.max(4, (if drop then DROP_HEIGHT else NOTE_HEIGHT) * scale)
			)
			slot.stroke.Thickness = Style.OUTLINE * math.clamp(scale, 0.4, 1)
			frame.Visible = true
		end
	end
	for index = used + 1, shown do
		slots[index].frame.Visible = false
	end
	shown = used

	-- The drop's countdown: seconds, and the bar runs down through the build-up.
	local untilDrop = current.dropTime - now
	local counting = not dropDone and untilDrop > 0
	show(dropPanel, counting)
	if counting then
		local seconds = math.ceil(untilDrop)
		if seconds ~= dropShown then
			dropShown = seconds
			dropNumber.Text = tostring(seconds)
		end
		local left = math.clamp(untilDrop / math.max(0.001, current.dropTime - current.buildTime), 0, 1)
		local count = math.floor(left * DROP_SEGMENTS + 0.5)
		if count ~= dropCount then
			dropCount = count
			dropSet(left)
		end
	end

	-- The grade rises and fades, pads flash, the multiplier pops.
	local gradeT = fade(gradeAt, clock, GRADE_SECONDS)
	local rise = UDim2.fromOffset(0, -GRADE_RISE * gradeT)
	gradeLabel.Position = gradeBase + rise
	gradeLabel.TextTransparency = gradeT * gradeT
	tipLabel.Position = tipBase + rise
	tipLabel.TextTransparency = gradeT * gradeT
	gradeScale.Scale = 1 + GRADE_POP_SCALE * (1 - fade(gradeAt, clock, GRADE_POP))
	for lane = 1, LANES do
		local flash = fade(flashAt[lane], clock, FLASH_SECONDS)
		local idle = if holding and not dropDone and lane == current.holdLane then HELD_PAD else 1
		setFlash(lane, 0.35 + (idle - 0.35) * flash)
		-- The pad's neon glow flares on a hit and settles back.
		local glow = 0.8 - 0.55 * (1 - flash)
		if glow ~= padGlowShown[lane] then
			padGlowShown[lane] = glow
			for _, part in padGlows[lane] do
				part.BackgroundTransparency = glow
			end
		end
	end
	-- The hit line's glow pulses on a hit too.
	local hitT = fade(hitAt, clock, 0.25)
	hitGlows[1].BackgroundTransparency = 0.9 - 0.35 * (1 - hitT)
	hitGlows[2].BackgroundTransparency = 0.6 - 0.45 * (1 - hitT)
	local pop = fade(popAt, clock, POP_SECONDS)
	multiplierScale.Scale = 1 + POP_SCALE * (1 - pop) * (1 - pop)
end

-- A press that hit note `index` on `lane`: the note leaves the lane and the pad flashes, before the note's
-- grade is known (it is applied in order, SetUI.judged).
function SetUI.hit(lane: number, index: number)
	gone[index] = true
	hitAt = os.clock()
	flashAt[lane] = os.clock()
	colourFlash(lane, Style.TEXT)
end

-- A press on nothing: a small, dim pad flash, and no penalty.
function SetUI.stray(lane: number)
	if flashes[lane] then
		flashAt[lane] = os.clock()
		colourFlash(lane, Style.MUTED)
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
		gradeLabel.Text = if note.kind == "drop" and grade ~= "miss" then "DROP!" else GRADE_TEXT[grade]
		-- PERFECT shines gold to orange (white letters under the gradient); the others keep their flat colour.
		local shine = gradeLabel:FindFirstChild("Shine") :: UIGradient?
		if shine then
			shine.Enabled = grade == "perfect"
		end
		gradeLabel.TextColor3 = if grade == "perfect" then Color3.new(1, 1, 1) else GRADE_COLOUR[grade]
		tipLabel.Text = "" -- SetUI.setTips fills it if this note earned a tip
		gradeAt = os.clock()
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
	holdRing.Visible = false
	hintShown = false
	dropPanel.Visible = false
	top.Visible = false
	Style.hold(top, true) -- only while a set runs: the UI checker leaves it out otherwise
	stage.Visible = false
	Style.hold(stage, true)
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
