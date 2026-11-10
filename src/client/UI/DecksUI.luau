--!strict
-- The decks screen (GDD: at the decks): a big round main button bottom centre (about 96 px) that starts a DJ set, a
-- ring that closes in on it in time with the beat before each drop with a 4-3-2-1 count, the
-- playing track's title and a small bar with its drops marked, "Perfect" / "Good" on a press, and
-- buttons for the track shop and leaving. Controllers/Decks feeds it every frame. While a set runs, only the
-- two side buttons stay, spread to the sides, and UI/SetUI's lanes take the bottom of the screen.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local SetUI = require(script.Parent.SetUI)
local Style = require(script.Parent.Style)

local DecksUI = {}

local BUTTON = 96
local BUTTON_SHADOW = 5 -- room under the main button for its shadow
local RING_GROWTH = 0.5 -- the ring is this many button sizes bigger per beat before the drop
local BAR_WIDTH = 260
local BOTTOM_WIDTH = 360
local SIDE_BUTTON = 96 -- the Tracks and Leave buttons' width
local SIDE_GAP = 8 -- between a side button and the DJ set's lanes
local SIDE_HIGH = 72 -- px from the bottom of the screen's bottom frame to the top of the side buttons
local SIDE_LOW = 48 -- the same during a DJ set: just above their shadow
local POP = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

export type View = {
	title: string, -- "Title - Artist"
	progress: number, -- 0..1 through the track's tagged sections
	drops: { number }, -- 0..1 positions of the track's drops on the bar
	beatsToDrop: number?, -- beats until the next drop, while it's close
	secondsToDrop: number?, -- seconds until the next drop
	kick: number, -- 1 on the beat, falling to 0 before the next
}

export type Handlers = { press: () -> (), leave: () -> (), tracks: () -> () }

local gui: ScreenGui
local bottom: Frame
local bar: Frame
local tracksButton: TextButton
local leaveButton: TextButton
local inSet = false
local ring: Frame
local ringStroke: UIStroke
local mainButton: TextButton
local buttonScale: UIScale
local count: TextLabel
local gradeLabel: TextLabel
local title: TextLabel
local fill: Frame
local marks: Frame
local nextDrop: TextLabel
local shownDrops = ""

local GRADE_TEXT = { perfect = "PERFECT!", good = "GOOD", miss = "MISS" }
local GRADE_COLOUR = { perfect = Style.GOLD, good = Style.GOOD, miss = Style.MUTED }

function DecksUI.build(handlers: Handlers)
	local accent = Style.accent()
	gui = Style.screen("Decks")
	gui.Enabled = false
	gui.DisplayOrder = 5

	bottom = Instance.new("Frame")
	bottom.Name = "Bottom"
	bottom.AnchorPoint = Vector2.new(0.5, 1)
	bottom.Position = UDim2.new(0.5, 0, 1, -6)
	bottom.Size = UDim2.fromOffset(BOTTOM_WIDTH, BUTTON + 60)
	bottom.BackgroundTransparency = 1
	bottom.Parent = gui

	-- The track: title, bar and drop marks
	local side = (BOTTOM_WIDTH - BAR_WIDTH) / 2
	nextDrop = Style.label(
		bottom,
		"NextDrop",
		"",
		UDim2.fromOffset(BAR_WIDTH, 16),
		UDim2.fromOffset(side, 0),
		Style.MUTED,
		Style.BODY
	)
	title = Style.label(bottom, "Title", "", UDim2.fromOffset(BAR_WIDTH, 20), UDim2.fromOffset(side, 18))
	Style.overGame(nextDrop)
	Style.overGame(title)
	bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 46)
	bar.Size = UDim2.fromOffset(BAR_WIDTH, 6)
	bar.BackgroundColor3 = Style.PANEL
	bar.BackgroundTransparency = 0.2
	bar.BorderSizePixel = 0
	bar.Parent = bottom
	Style.graphic(bar)
	Style.corner(bar, UDim.new(1, 0))
	fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	Style.follow(fill, "BackgroundColor3")
	fill.BorderSizePixel = 0
	fill.Parent = bar
	Style.corner(fill, UDim.new(1, 0))
	marks = Instance.new("Frame")
	marks.Name = "Drops"
	marks.Size = UDim2.fromScale(1, 1)
	marks.BackgroundTransparency = 1
	marks.Parent = bar

	-- The main button with its ring and count
	mainButton = Style.button(
		bottom,
		"Main",
		"",
		UDim2.fromOffset(BUTTON, BUTTON),
		UDim2.new(0.5, 0, 1, -BUTTON_SHADOW),
		"accent"
	)
	mainButton.AnchorPoint = Vector2.new(0.5, 1)
	Style.round(mainButton)
	buttonScale = Instance.new("UIScale")
	buttonScale.Parent = mainButton
	count = Style.label(mainButton, "Count", "PLAY", UDim2.fromScale(0.7, 0.4), UDim2.fromScale(0.15, 0.3))
	mainButton.Activated:Connect(handlers.press)

	ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.new(0.5, 0, 1, -BUTTON / 2 - BUTTON_SHADOW)
	ring.Size = UDim2.fromOffset(BUTTON, BUTTON)
	ring.BackgroundTransparency = 1
	ring.Visible = false
	ring.Parent = bottom
	Style.corner(ring, UDim.new(0.5, 0))
	ringStroke = Style.follow(Style.stroke(ring, accent), "Color")

	gradeLabel = Style.label(bottom, "Grade", "", UDim2.fromOffset(240, 40), UDim2.new(0.5, -120, 0, 64), Style.GOLD)
	gradeLabel.TextTransparency = 1
	gradeLabel.TextStrokeTransparency = 1

	-- Side buttons
	tracksButton =
		Style.button(bottom, "Tracks", "Tracks", UDim2.fromOffset(SIDE_BUTTON, 44), UDim2.new(0, 0, 1, -SIDE_HIGH))
	tracksButton.Activated:Connect(handlers.tracks)
	leaveButton = Style.button(
		bottom,
		"Leave",
		"Leave",
		UDim2.fromOffset(SIDE_BUTTON, 44),
		UDim2.new(1, -SIDE_BUTTON, 1, -SIDE_HIGH)
	)
	leaveButton.Activated:Connect(handlers.leave)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function DecksUI.show(visible: boolean)
	gui.Enabled = visible
end

-- While a set runs: the main button, its ring and the track bar make room for the lanes, and the side
-- buttons move out beside them.
function DecksUI.setPlaying(playing: boolean)
	if playing == inSet then
		return
	end
	inSet = playing
	mainButton.Visible = not playing
	title.Visible = not playing
	nextDrop.Visible = not playing
	bar.Visible = not playing
	gradeLabel.Visible = not playing
	if playing then
		ring.Visible = false
	end
	-- Just outside the lanes and down at the bottom edge: higher up, Leave met the shop's cart button on a
	-- small phone (UI/UiChecker).
	local width = SetUI.LANES_WIDTH + 2 * (SIDE_BUTTON + SIDE_GAP)
	bottom.Size = UDim2.fromOffset(if playing then width else BOTTOM_WIDTH, BUTTON + 60)
	local high = if playing then SIDE_LOW else SIDE_HIGH
	tracksButton.Position = UDim2.new(0, 0, 1, -high)
	leaveButton.Position = UDim2.new(1, -SIDE_BUTTON, 1, -high)
end

local function placeDrops(drops: { number })
	local key = table.concat(drops, ",")
	if key == shownDrops then
		return
	end
	shownDrops = key
	marks:ClearAllChildren()
	for _, position in drops do
		local mark = Instance.new("Frame")
		mark.Name = "Drop"
		mark.AnchorPoint = Vector2.new(0.5, 0.5)
		mark.Position = UDim2.fromScale(math.clamp(position, 0, 1), 0.5)
		mark.Size = UDim2.fromOffset(3, 14)
		mark.BackgroundColor3 = Style.GOLD
		mark.BorderSizePixel = 0
		mark.Parent = marks
	end
end

function DecksUI.update(view: View)
	title.Text = view.title
	fill.Size = UDim2.fromScale(math.clamp(view.progress, 0, 1), 1)
	placeDrops(view.drops)
	buttonScale.Scale = 1 + 0.05 * view.kick

	local beats = view.beatsToDrop
	if inSet then
		ring.Visible = false
	elseif beats and beats > 0 then
		ring.Visible = true
		local size = BUTTON * (1 + beats * RING_GROWTH)
		ring.Size = UDim2.fromOffset(size, size)
		ringStroke.Transparency = math.clamp(beats / 6, 0, 0.6)
		count.Text = tostring(math.ceil(beats))
	elseif beats then
		ring.Visible = false
		count.Text = "NOW!"
	else
		ring.Visible = false
		count.Text = "PLAY"
	end

	local seconds = view.secondsToDrop
	nextDrop.Text = if seconds and seconds > 3 then string.format("Next drop in %d s", math.floor(seconds)) else ""
end

-- "PERFECT!", "GOOD" or "MISS" rising above the button.
function DecksUI.grade(grade: string)
	local text = GRADE_TEXT[grade]
	if not text then
		return
	end
	gradeLabel.Text = text
	gradeLabel.TextColor3 = GRADE_COLOUR[grade]
	gradeLabel.Position = UDim2.new(0.5, -120, 0, 64)
	gradeLabel.TextTransparency = 0
	gradeLabel.TextStrokeTransparency = 0.4
	TweenService:Create(gradeLabel, POP, {
		Position = UDim2.new(0.5, -120, 0, 24),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
end

return DecksUI
