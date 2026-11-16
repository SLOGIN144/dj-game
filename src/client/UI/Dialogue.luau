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

local PANEL_HEIGHT = 124
local PORTRAIT = 88 -- px
local TEXT_LEFT = PORTRAIT + 24
local PLATE_WIDTH = 110
local CHIP_WIDTH = 168
local CHIP_HEIGHT = 48

local SHOWN = UDim2.new(0.5, 0, 0, 220) -- under the HUD's money, boost and notice
local HIDDEN = UDim2.new(0.5, 0, 0, 190)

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
	roleLabel.Text = if host then host.role else ""
	initial.Text = if host then string.sub(host.name, 1, 1) else "?"
	nameLabel.Text = if host then host.name else ""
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

	panel = Style.panel(gui, "Panel", UDim2.new(0.92, 0, 0, PANEL_HEIGHT), HIDDEN, Vector2.new(0.5, 0))
	panel.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, PANEL_HEIGHT)
	limit.Parent = panel

	portrait, initial = Style.portrait(panel, PORTRAIT, UDim2.fromOffset(12, 12), Style.accent(), "")
	portrait.ZIndex = 2
	initial.ZIndex = 3

	-- The name plate: a small pink-orange pill (the kit's plaque colours) with the name, the role beside it.
	local plate = Instance.new("Frame")
	plate.Name = "NamePlate"
	plate.Position = UDim2.fromOffset(TEXT_LEFT, 10)
	plate.Size = UDim2.fromOffset(PLATE_WIDTH, 30)
	plate.BackgroundColor3 = Color3.new(1, 1, 1)
	plate.BorderSizePixel = 0
	plate.Parent = panel
	Style.corner(plate, UDim.new(0.5, 0))
	Style.stroke(plate, Style.OUTLINE_COLOUR)
	local plateGradient = Instance.new("UIGradient")
	plateGradient.Color = ColorSequence.new(UiKit.PLAQUE.top, UiKit.PLAQUE.bottom)
	plateGradient.Parent = plate
	nameLabel = Style.label(plate, "Name", "", UDim2.new(1, -16, 1, -8), UDim2.fromOffset(8, 4), Style.TEXT)
	local nameLimit = Instance.new("UITextSizeConstraint")
	nameLimit.MaxTextSize = 20
	nameLimit.Parent = nameLabel

	roleLabel = Style.label(
		panel,
		"Role",
		"",
		UDim2.new(1, -(TEXT_LEFT + PLATE_WIDTH + 24), 0, 30),
		UDim2.fromOffset(TEXT_LEFT + PLATE_WIDTH + 10, 10),
		Style.MUTED,
		Style.BODY
	)
	roleLabel.TextXAlignment = Enum.TextXAlignment.Left
	local roleLimit = Instance.new("UITextSizeConstraint")
	roleLimit.MaxTextSize = UiKit.MIN_TEXT
	roleLimit.Parent = roleLabel

	lineLabel = Style.label(
		panel,
		"Line",
		"",
		UDim2.new(1, -(TEXT_LEFT + 16), 0, 52),
		UDim2.fromOffset(TEXT_LEFT, 44),
		Style.TEXT,
		Style.BODY
	)
	lineLabel.TextXAlignment = Enum.TextXAlignment.Left
	lineLabel.TextWrapped = true
	local lineLimit = Instance.new("UITextSizeConstraint")
	lineLimit.MaxTextSize = 20
	lineLimit.MinTextSize = 12
	lineLimit.Parent = lineLabel

	local hint = Style.label(
		panel,
		"Hint",
		"Tap to continue",
		UDim2.fromOffset(160, 18),
		UDim2.new(1, -176, 0, PANEL_HEIGHT - 24),
		Style.GOLD,
		Style.BODY
	)
	hint.TextXAlignment = Enum.TextXAlignment.Right
	local hintLimit = Instance.new("UITextSizeConstraint")
	hintLimit.MaxTextSize = UiKit.MIN_TEXT
	hintLimit.Parent = hint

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
	local camera = workspace.CurrentCamera
	local phone = camera ~= nil and camera.ViewportSize.X < 800
	local columnTop = if phone then 62 else 80
	local nowPlaying = if phone then 52 else 60
	local dialSize = if phone then 52 else 84
	local chipTop = columnTop + nowPlaying + 8 + dialSize + 8 + dialSize + (if phone then 8 else 12)
	local chipWidth = if phone then 140 else CHIP_WIDTH
	local chipHeight = if phone then 44 else CHIP_HEIGHT
	chip = Style.panel(
		gui,
		"Chip",
		UDim2.fromOffset(chipWidth, chipHeight),
		UDim2.new(1, -8, 0, chipTop),
		Vector2.new(1, 0)
	)
	chip.Visible = false
	Style.hold(chip, true)
	chipSurface = chip:FindFirstChild("Surface") :: Frame
	chipGradient = chipSurface:FindFirstChildOfClass("UIGradient") :: UIGradient
	local chipPortrait, chipInitial =
		Style.portrait(chip, 36, UDim2.fromOffset(8, (chipHeight - 36) / 2), Style.accent(), "M")
	chipPortrait.ZIndex = 2
	chipInitial.ZIndex = 3
	chipText = Style.label(
		chip,
		"Text",
		"New message",
		UDim2.new(1, -60, 1, -16),
		UDim2.fromOffset(52, 8),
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
