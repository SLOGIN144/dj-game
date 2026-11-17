--!strict
-- The decks screen (GDD: at the decks): a big round main button bottom centre (about 96 px) that starts a DJ set, a
-- ring that closes in on it in time with the beat before each drop with a 4-3-2-1 count, the
-- playing track's title and a small bar with its drops marked, "Perfect" / "Good" on a press, and
-- buttons for the track shop and leaving. Controllers/Decks feeds it every frame. While a set runs, only two
-- round buttons stay, Tracks and Leave in the bottom corners of the screen (docs/concept/ui-v2/09-dj-set.png),
-- and UI/SetUI's lanes take the bottom middle.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)
local Style = require(script.Parent.Style)

local DecksUI = {}

-- Design px (Style.canvas). The DJ set's corners follow 09-dj-set.png and 10-dj-set-phone.png (reference px x2).
local BUTTON = 144
local BUTTON_SHADOW = 5 -- room under the main button for its shadow
local RING_GROWTH = 0.5 -- the ring is this many button sizes bigger per beat before the drop
local BAR_WIDTH = 390
local BOTTOM_WIDTH = 560
local SIDE_BUTTON = 144 -- the Tracks and Leave buttons' width
local SIDE_HEIGHT = 66
local SIDE_HIGH = 108 -- from the bottom of the screen's bottom frame to the top of the side buttons
local BOTTOM_GAP = 10
local ROUND = 66 -- the DJ set's round Tracks and Leave buttons (64 in the reference; 44 real px on a phone)
local ROUND_CAPTION = UiKit.CAPTION -- the word above each
local CORNER_SIDE = 52 -- the round buttons' gap to the canvas's sides (09-dj-set.png)
local CORNER_BOTTOM = 50 -- and to its bottom
local PHONE_CORNERS_TOP = 84 -- on a phone they sit side by side under the tips (10-dj-set-phone.png)
local PHONE_LEAVE_LEFT = 100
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
local corners: Frame -- the DJ set's round buttons, in the bottom corners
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
	local canvas = Style.canvas(gui)

	bottom = Instance.new("Frame")
	bottom.Name = "Bottom"
	bottom.AnchorPoint = Vector2.new(0.5, 1)
	bottom.Position = UDim2.new(0.5, 0, 1, -BOTTOM_GAP)
	bottom.Size = UDim2.fromOffset(BOTTOM_WIDTH, BUTTON + 90)
	bottom.BackgroundTransparency = 1
	bottom.Parent = canvas

	-- The track: title, bar and drop marks
	local side = (BOTTOM_WIDTH - BAR_WIDTH) / 2
	nextDrop = Style.label(
		bottom,
		"NextDrop",
		"",
		UDim2.fromOffset(BAR_WIDTH, 24),
		UDim2.fromOffset(side, 0),
		Style.MUTED,
		Style.BODY
	)
	title = Style.label(bottom, "Title", "", UDim2.fromOffset(BAR_WIDTH, 30), UDim2.fromOffset(side, 28))
	Style.overGame(nextDrop)
	Style.overGame(title)
	bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 68)
	bar.Size = UDim2.fromOffset(BAR_WIDTH, 10)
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

	gradeLabel = Style.label(bottom, "Grade", "", UDim2.fromOffset(360, 60), UDim2.new(0.5, -180, 0, 96), Style.GOLD)
	gradeLabel.TextTransparency = 1
	gradeLabel.TextStrokeTransparency = 1

	-- Side buttons
	tracksButton = Style.button(
		bottom,
		"Tracks",
		"TRACKS",
		UDim2.fromOffset(SIDE_BUTTON, SIDE_HEIGHT),
		UDim2.new(0, 0, 1, -SIDE_HIGH)
	)
	tracksButton.Activated:Connect(handlers.tracks)
	leaveButton = Style.button(
		bottom,
		"Leave",
		"LEAVE",
		UDim2.fromOffset(SIDE_BUTTON, SIDE_HEIGHT),
		UDim2.new(1, -SIDE_BUTTON, 1, -SIDE_HIGH),
		"danger"
	)
	leaveButton.Activated:Connect(handlers.leave)

	-- During a set: the same two actions as round buttons in the corners, with a small word above each. Until the
	-- generated icons are uploaded (Config/UiKit ICONS) a character stands in.
	corners = Instance.new("Frame")
	corners.Name = "Corners"
	corners.AnchorPoint = Vector2.new(0.5, 1)
	corners.Position = UDim2.new(0.5, 0, 1, -CORNER_BOTTOM)
	corners.Size = UDim2.new(1, -2 * CORNER_SIDE, 0, ROUND + ROUND_CAPTION + 14)
	corners.BackgroundTransparency = 1
	corners.Visible = false
	Style.hold(corners, true)
	corners.Parent = canvas
	local captions: { TextLabel } = {}
	local rounds: { TextButton } = {}
	local function corner(name: string, word: string, icon: string, fallback: string, kind: Style.Kind, left: boolean)
		local x = if left then UDim2.new(0, 0, 1, -ROUND) else UDim2.new(1, -ROUND, 1, -ROUND)
		local button = Style.roundButton(corners, name, icon, ROUND, x, kind)
		if ((UiKit.ICONS :: { [string]: string })[icon] or "") == "" then
			button.Text = fallback
		end
		local small = Style.label(
			corners,
			name .. "Caption",
			word,
			UDim2.fromOffset(ROUND + 16, ROUND_CAPTION + 4),
			UDim2.new(if left then 0 else 1, if left then ROUND / 2 else -ROUND / 2, 0, 0),
			Style.MUTED,
			Style.BODY
		)
		-- Centred on the round button's own centre line; the 16 px of extra width spills 8 px past the button, which
		-- stays on screen because the corners frame is inset 8 px from each screen edge.
		small.AnchorPoint = Vector2.new(0.5, 0)
		small:SetAttribute("UiOverhang", true) -- the word is a little wider than its button
		small.TextScaled = false
		small.TextSize = ROUND_CAPTION
		small.TextXAlignment = Enum.TextXAlignment.Center
		table.insert(captions, small)
		table.insert(rounds, button)
		return button
	end
	corner("TracksRound", "TRACKS", "music", "♪", "neutral", true).Activated:Connect(handlers.tracks)
	corner("LeaveRound", "LEAVE", "x", "X", "danger", false).Activated:Connect(handlers.leave)
	-- On a phone the two sit side by side at the top left, under the tips, without their words (10-dj-set-phone.png).
	Style.onResize(function()
		local phone = Style.isPhone()
		for _, small in captions do
			small.Visible = not phone
		end
		if phone then
			corners.AnchorPoint = Vector2.new(0, 0)
			corners.Position = UDim2.fromOffset(UiKit.EDGE, PHONE_CORNERS_TOP)
			corners.Size = UDim2.fromOffset(PHONE_LEAVE_LEFT + ROUND, ROUND)
			rounds[1].Position = UDim2.fromOffset(0, 0)
			rounds[2].Position = UDim2.fromOffset(PHONE_LEAVE_LEFT - UiKit.EDGE, 0)
		else
			corners.AnchorPoint = Vector2.new(0.5, 1)
			corners.Position = UDim2.new(0.5, 0, 1, -CORNER_BOTTOM)
			corners.Size = UDim2.new(1, -2 * CORNER_SIDE, 0, ROUND + ROUND_CAPTION + 14)
			rounds[1].Position = UDim2.new(0, 0, 1, -ROUND)
			rounds[2].Position = UDim2.new(1, -ROUND, 1, -ROUND)
		end
	end)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function DecksUI.show(visible: boolean)
	gui.Enabled = visible
end

-- While a set runs: the main button, its ring, the track bar and the two wide side buttons make room for the
-- lanes, and the two round buttons show in the screen's bottom corners.
function DecksUI.setPlaying(playing: boolean)
	if playing == inSet then
		return
	end
	inSet = playing
	mainButton.Visible = not playing
	Style.hold(bottom, playing) -- only its ring and words stay, and those hide too
	title.Visible = not playing
	nextDrop.Visible = not playing
	bar.Visible = not playing
	gradeLabel.Visible = not playing
	tracksButton.Visible = not playing
	leaveButton.Visible = not playing
	corners.Visible = playing
	Style.hold(corners, not playing) -- the UI checker leaves it out outside a set
	if playing then
		ring.Visible = false
	end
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
	gradeLabel.Position = UDim2.new(0.5, -180, 0, 96)
	gradeLabel.TextTransparency = 0
	gradeLabel.TextStrokeTransparency = 0.4
	TweenService:Create(gradeLabel, POP, {
		Position = UDim2.new(0.5, -180, 0, 36),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
end

return DecksUI
