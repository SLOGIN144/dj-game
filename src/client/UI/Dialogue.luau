--!strict
-- Lines from the location's host character (GDD: dialogue): a small panel with their portrait (a
-- coloured circle with their initial until there's art), name and one line. Lines queue up; each
-- stays a few seconds, or until tapped.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GoalsConfig = require(ReplicatedStorage.Shared.Config.Goals)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)
local Style = require(script.Parent.Style)

local Dialogue = {}

local BASE_SECONDS = 3 -- every line stays at least this long
local PER_CHARACTER = 0.045 -- plus this much per character, so longer lines can be read
local SLIDE = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

type Line = { locationId: string, text: string }

local queue: { Line } = {}
local showing = false
local skip = false
local panel: Frame
local portrait: Frame
local initial: TextLabel
local nameLabel: TextLabel
local roleLabel: TextLabel
local lineLabel: TextLabel

-- Design px (Style.canvas; 08-dialogue.png, reference px x2): a wide panel at the bottom, the host's big round
-- portrait sticking out over its top left corner, a name plate, the role beside it, the line under them.
local PANEL_WIDTH = 1240
local PANEL_HEIGHT = 214
local BOTTOM = 36 -- the panel's gap to the canvas's bottom edge
local PORTRAIT = 156
local PORTRAIT_LEFT = 26
local PORTRAIT_OVER = 58 -- how far it sticks out above the panel
local TEXT_LEFT = 200
local PLATE_TOP = 26
local PLATE_HEIGHT = 52
local PLATE_PAD = 20 -- the name plate hugs the name with this much on each side
local LINE_TOP = 86
local LINE_SIZE = 28
local CHIP_WIDTH = 252
local CHIP_HEIGHT = 72

local PHONE_SCALE = 0.72 -- the panel on a phone: 154 design px tall, its line still 13 real px
local PHONE_BOTTOM = 0

local SHOWN = UDim2.new(0.5, 0, 1, -BOTTOM)
local HIDDEN = UDim2.new(0.5, 0, 1, -BOTTOM + 30) -- a short slide up from just above the bottom edge

-- Quiet (a DJ set is playing): lines are held and only a small chip shows. When the set ends the chip waits
-- for a tap (`waiting`) before the lines open as usual.
local quiet = false
local waiting = false
local token = 0 -- changes when the line on screen is taken back, so its timer stops
local current: Line? = nil
local chip: Frame
local chipText: TextLabel
local chipSurface: Frame
local chipGradient: UIGradient
local chipPulse: Tween? = nil

local function refreshChip()
	if not chip then
		return
	end
	local visible = #queue > 0 and (quiet or waiting)
	chip.Visible = visible
	Style.hold(chip, not visible)
	if chipPulse then
		chipPulse:Cancel()
		chipPulse = nil
	end
	if not visible then
		return
	end
	local ready = waiting and not quiet
	chipText.Text = if ready then "Tap to read" else "New message"
	local top, bottom = UiKit.PAINT.glass.top, UiKit.PAINT.glass.bottom
	if ready then
		top, bottom = UiKit.PAINT.main.top, UiKit.PAINT.main.bottom
	end
	chipGradient.Color = ColorSequence.new(top, bottom)
	chipGradient.Rotation = if ready then 0 else 90
	chipSurface.BackgroundTransparency = if ready then 0 else UiKit.GLASS_BUTTON_TRANSPARENCY
	if ready then
		chipSurface.BackgroundTransparency = 0
		local pulse = TweenService:Create(
			chipSurface,
			TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ BackgroundTransparency = 0.45 }
		)
		chipPulse = pulse
		pulse:Play()
	end
end

local function showNext()
	if quiet or waiting then
		return
	end
	local line = table.remove(queue, 1)
	current = line
	if not line then
		showing = false
		TweenService:Create(panel, SLIDE, { Position = HIDDEN }):Play()
		task.delay(SLIDE.Time, function()
			if not showing then
				panel.Visible = false
			end
		end)
		return
	end
	showing = true
	local host = GoalsConfig[line.locationId]
	local colour = if host then host.colour else Style.accent()
	local gradient = portrait:FindFirstChildOfClass("UIGradient")
	if gradient then
		gradient.Color = ColorSequence.new(colour, colour:Lerp(Color3.new(0, 0, 0), 0.25))
	end
	roleLabel.Text = if host then string.upper(host.role) else ""
	initial.Text = if host then string.sub(host.name, 1, 1) else "?"
	nameLabel.Text = if host then string.upper(host.name) else ""
	lineLabel.Text = line.text
	panel.Visible = true
	panel.Position = HIDDEN
	TweenService:Create(panel, SLIDE, { Position = SHOWN }):Play()

	skip = false
	local untilTime = os.clock() + BASE_SECONDS + #line.text * PER_CHARACTER
	local mine = token
	task.spawn(function()
		while os.clock() < untilTime and not skip and token == mine do
			task.wait(0.1)
		end
		if token == mine then
			showNext()
		end
	end)
end

function Dialogue.say(locationId: string, text: string)
	table.insert(queue, { locationId = locationId, text = text })
	if quiet or waiting then
		refreshChip()
	elseif not showing then
		showNext()
	end
end

-- A DJ set is playing (true): no popup over the lanes, only the chip. Back to false: the chip turns
-- coloured and the lines open when the player taps it. Nothing is lost, order stays.
function Dialogue.setQuiet(value: boolean)
	if quiet == value then
		return
	end
	quiet = value
	if value then
		if showing then
			token += 1 -- stop the line's timer and put the line back in front of the queue
			if current then
				table.insert(queue, 1, current)
				current = nil
			end
			showing = false
			if panel then
				panel.Visible = false
			end
		end
	else
		waiting = #queue > 0
	end
	refreshChip()
end

function Dialogue.start()
	local gui = Style.screen("Dialogue")
	gui.DisplayOrder = 5 -- under the panels the player opens: its tap zone would take their clicks

	local canvas = Style.canvas(gui)
	panel = Style.panel(canvas, "Panel", UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT), HIDDEN, Vector2.new(0.5, 1))
	panel.Visible = false
	-- On a narrow screen the panel takes the canvas's width.
	-- On a phone the whole panel is drawn smaller and lower, clear of the shop button in the right column.
	local phoneScale = Instance.new("UIScale")
	phoneScale.Parent = panel
	Style.onResize(function()
		local phone = Style.isPhone()
		phoneScale.Scale = if phone then PHONE_SCALE else 1
		panel.Size =
			UDim2.fromOffset(math.min(PANEL_WIDTH, (Style.designSize().X - 48) / phoneScale.Scale), PANEL_HEIGHT)
		SHOWN = UDim2.new(0.5, 0, 1, if phone then -PHONE_BOTTOM else -BOTTOM)
		HIDDEN = SHOWN + UDim2.fromOffset(0, 30)
		if panel.Visible then
			panel.Position = SHOWN
		end
	end)

	portrait, initial =
		Style.portrait(panel, PORTRAIT, UDim2.fromOffset(PORTRAIT_LEFT, -PORTRAIT_OVER), Style.accent(), "")
	portrait.ZIndex = 2
	portrait:SetAttribute("UiOverhang", true)
	initial.ZIndex = 3

	-- The name plate: a pink-orange pill (the kit's plaque colours) that hugs the name, the role beside it.
	local plate = Instance.new("Frame")
	plate.Name = "NamePlate"
	plate.Position = UDim2.fromOffset(TEXT_LEFT, PLATE_TOP)
	plate.Size = UDim2.fromOffset(0, PLATE_HEIGHT)
	plate.AutomaticSize = Enum.AutomaticSize.X
	plate.BackgroundColor3 = Color3.new(1, 1, 1)
	plate.BorderSizePixel = 0
	plate.Parent = panel
	Style.corner(plate, UDim.new(0.5, 0))
	Style.stroke(plate, Style.OUTLINE_COLOUR)
	Style.graphic(plate) -- it hugs its name (automatic size), which the UI checker can't work out
	local platePad = Instance.new("UIPadding")
	platePad.PaddingLeft = UDim.new(0, PLATE_PAD)
	platePad.PaddingRight = UDim.new(0, PLATE_PAD)
	platePad.Parent = plate
	local plateGradient = Instance.new("UIGradient")
	plateGradient.Color = ColorSequence.new(UiKit.PLAQUE.top, UiKit.PLAQUE.bottom)
	plateGradient.Parent = plate
	nameLabel = Style.label(plate, "Name", "", UDim2.fromScale(0, 1), UDim2.new(), Style.TEXT)
	nameLabel.AutomaticSize = Enum.AutomaticSize.X
	nameLabel.TextScaled = false
	nameLabel.TextSize = 26

	roleLabel = Style.label(
		panel,
		"Role",
		"",
		UDim2.new(1, -(TEXT_LEFT + 300), 0, PLATE_HEIGHT),
		UDim2.fromOffset(TEXT_LEFT + 160, PLATE_TOP),
		Style.MUTED,
		Style.BODY_BOLD
	)
	roleLabel.TextScaled = false
	roleLabel.TextSize = UiKit.TAB_TEXT
	roleLabel.TextXAlignment = Enum.TextXAlignment.Left
	local roleOutline = roleLabel:FindFirstChild("TextOutline")
	if roleOutline then
		roleOutline:Destroy()
	end
	-- The role starts right after the plate, whatever the name's length.
	plate:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local width = plate.AbsoluteSize.X / math.max(Style.scale(), 0.01)
		roleLabel.Position = UDim2.fromOffset(TEXT_LEFT + width + 16, PLATE_TOP)
	end)

	lineLabel = Style.label(
		panel,
		"Line",
		"",
		UDim2.new(1, -(TEXT_LEFT + 40), 0, 76),
		UDim2.fromOffset(TEXT_LEFT, LINE_TOP),
		Style.TEXT,
		Style.BODY_BOLD
	)
	lineLabel.TextScaled = false
	lineLabel.TextSize = LINE_SIZE
	lineLabel.TextXAlignment = Enum.TextXAlignment.Left
	lineLabel.TextYAlignment = Enum.TextYAlignment.Top
	lineLabel.TextWrapped = true

	local hint = Style.label(
		panel,
		"Hint",
		"Tap to continue",
		UDim2.fromOffset(260, 24),
		UDim2.new(1, -44, 1, -22),
		Style.GOLD,
		Style.BODY_BOLD
	)
	hint.AnchorPoint = Vector2.new(1, 1)
	hint.TextScaled = false
	hint.TextSize = UiKit.DETAIL_SIZE
	hint.TextXAlignment = Enum.TextXAlignment.Right

	-- Tapping the panel skips to the next line.
	local tap = Instance.new("TextButton")
	tap.Name = "Skip"
	tap.Size = UDim2.fromScale(1, 1)
	tap.BackgroundTransparency = 1
	tap.Text = ""
	tap.Parent = panel
	tap.Activated:Connect(function()
		skip = true
	end)

	-- The chip: a small glass pill in the right column, just under the COMBO dial (it follows SetUI's right
	-- column: NowPlaying, then the BPM and COMBO dials; mirror its numbers if they change). Clear of the lanes
	-- (centre), the hype meter (left) and the bottom corners.
	Style.waitForScreen()
	local chipTop = (if Style.isPhone() then UiKit.SET_COLUMN_BOTTOM_PHONE else UiKit.SET_COLUMN_BOTTOM) + 16
	local chipWidth = if Style.isPhone() then 200 else CHIP_WIDTH -- narrower on a phone, clear of the K pad
	local chipHeight = CHIP_HEIGHT
	chip = Style.panel(
		canvas,
		"Chip",
		UDim2.fromOffset(chipWidth, chipHeight),
		UDim2.new(1, -UiKit.EDGE, 0, chipTop),
		Vector2.new(1, 0)
	)
	chip.Visible = false
	Style.hold(chip, true)
	chipSurface = chip:FindFirstChild("Surface") :: Frame
	chipGradient = chipSurface:FindFirstChildOfClass("UIGradient") :: UIGradient
	local chipPortrait, chipInitial =
		Style.portrait(chip, 52, UDim2.fromOffset(10, (chipHeight - 52) / 2), Style.accent(), "M")
	chipPortrait.ZIndex = 2
	chipInitial.ZIndex = 3
	chipText = Style.label(
		chip,
		"Text",
		"New message",
		UDim2.new(1, -84, 1, -20),
		UDim2.fromOffset(74, 10),
		Style.TEXT,
		Style.BODY
	)
	chipText.TextXAlignment = Enum.TextXAlignment.Left
	local chipLimit = Instance.new("UITextSizeConstraint")
	chipLimit.MaxTextSize = UiKit.MIN_TEXT
	chipLimit.Parent = chipText
	local chipTap = Instance.new("TextButton")
	chipTap.Name = "Open"
	chipTap.Size = UDim2.fromScale(1, 1)
	chipTap.BackgroundTransparency = 1
	chipTap.Text = ""
	chipTap.Parent = chip
	chipTap.Activated:Connect(function()
		if waiting and not quiet then
			waiting = false
			refreshChip()
			if not showing then
				showNext()
			end
		end
	end)

	Remotes.event("Say").OnClientEvent:Connect(function(locationId: unknown, text: unknown)
		if typeof(locationId) == "string" and typeof(text) == "string" then
			Dialogue.say(locationId, text)
		end
	end)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return Dialogue
