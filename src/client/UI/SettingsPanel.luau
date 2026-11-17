--!strict
-- The settings panel (GDD: master volume, plus separate music and SFX sliders, and a
-- graphics-quality setting; and the DJ set's cinematic camera). A small round button at the top left
-- opens it; the sliders and the switches apply at once (Controllers/Preferences), and the server
-- saves them with the player's club.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)
local Style = require(script.Parent.Style)
local Preferences = require(script.Parent.Parent.Controllers.Preferences)

local SettingsPanel = {}

local SLIDERS: { { key: string, label: string } } = {
	{ key = "master", label = "Master" },
	{ key = "music", label = "Music" },
	{ key = "sfx", label = "SFX" },
}

type Slider = { draw: (number) -> () }

-- Design px (Style.canvas; 07-settings.png, reference px x2). Each row is a label line with the value on the right,
-- and the control under it.
local PANEL_WIDTH = 900
local FIRST_ROW = 80 -- the first label's top, from the panel's top (the plaque hangs over the edge)
local ROW = 124 -- one slider row
local SWITCH_ROW = 140 -- one switch row
local LABEL_HEIGHT = 24
local SLIDER_GAP = 46 -- from a label's top to its slider's top: the knob (60) stays clear of the label above
local SLIDER_HEIGHT = 28
local SLIDER_RIGHT = 38 -- the slider's gap to the panel's right edge (its value sits right above its end)
local SWITCH_GAP = 36 -- from a switch's label to the switch
local SWITCH_HEIGHT = 80 -- 72 in the reference; the options inside keep 44 real px on a phone
local OPTION_WIDTH = 176 -- one option of a switch (CINEMATIC fits on one line)
local BOTTOM = 40

local shownPanel: Frame? = nil
local gearButton: TextButton? = nil

local function rowLabel(parent: Instance, name: string, text: string, y: number, colour: Color3?): TextLabel
	local label = Style.label(
		parent,
		name,
		string.upper(text),
		UDim2.new(0.5, -UiKit.PANEL_PAD, 0, LABEL_HEIGHT),
		UDim2.fromOffset(UiKit.PANEL_PAD, y),
		colour or Style.TEXT
	)
	label.TextScaled = false
	label.TextSize = UiKit.TAB_TEXT
	label.TextXAlignment = Enum.TextXAlignment.Left
	return label
end

local function slider(parent: Instance, key: string, text: string, y: number): Slider
	rowLabel(parent, key .. "Label", text, y)
	local value = rowLabel(parent, key .. "Value", "", y, Style.GOLD)
	value.Position = UDim2.new(0.5, 8, 0, y)
	value.Size = UDim2.new(0.5, -(SLIDER_RIGHT + 8), 0, LABEL_HEIGHT)
	value.TextXAlignment = Enum.TextXAlignment.Right

	local bar, _, set = Style.slider(
		parent,
		key .. "Bar",
		UDim2.new(1, -(UiKit.PANEL_PAD + SLIDER_RIGHT), 0, SLIDER_HEIGHT),
		UDim2.fromOffset(UiKit.PANEL_PAD, y + SLIDER_GAP)
	)
	bar.Active = true
	local function draw(level: number)
		set(level)
		value.Text = string.format("%d%%", math.round(level * 100))
	end

	local dragging = false
	local function setFrom(x: number)
		local level = math.clamp((x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
		local levels = Preferences.get();
		(levels :: any)[key] = level
		Preferences.set(levels)
		draw(level)
	end
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	bar.InputBegan:Connect(function(input)
		if isPress(input) then
			dragging = true
			setFrom(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if
			dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			setFrom(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if isPress(input) then
			dragging = false
		end
	end)
	return { draw = draw }
end

-- A row with a label and a two-way switch (the kit's segmented control). `choose(index)` is called when an
-- option is pressed. Returns the function that shows which option is chosen.
local function switch(
	parent: Instance,
	key: string,
	text: string,
	options: { string },
	y: number,
	choose: (index: number) -> ()
): (index: number) -> ()
	rowLabel(parent, key .. "Label", text, y)
	local _, buttons, show = Style.segmented(
		parent,
		key,
		options,
		UDim2.fromOffset(OPTION_WIDTH * #options + 16, SWITCH_HEIGHT),
		UDim2.fromOffset(UiKit.PANEL_PAD, y + SWITCH_GAP)
	)
	for index, button in buttons do
		button.Activated:Connect(function()
			choose(index)
			show(index)
		end)
	end
	return show
end

function SettingsPanel.isOpen(): boolean
	local panel = shownPanel
	return panel ~= nil and panel.Visible
end

-- Hides the gear button (and closes the panel) while the owner plays a DJ set, which has its own strip in that
-- corner (Controllers/SetPlay); `hide` false brings the button back.
function SettingsPanel.setHidden(hide: boolean)
	local button = gearButton
	if button then
		Style.hold(button, hide)
		button.Visible = not hide
	end
	if hide and shownPanel then
		shownPanel.Visible = false
	end
end

function SettingsPanel.start()
	local gui = Style.screen("Settings")
	gui.DisplayOrder = 12
	local canvas = Style.canvas(gui)

	-- Top left, above the goal tracker: the top right is where Roblox shows its player list (01-hud.png).
	local open = Style.roundButton(canvas, "Open", "gear", UiKit.GEAR_SIZE, UDim2.fromOffset(UiKit.EDGE, 12))
	gearButton = open
	if UiKit.ICONS.gear == "" then
		open.Text = "S" -- until the gear icon is uploaded
	end

	local panelHeight = FIRST_ROW + ROW * #SLIDERS + SWITCH_ROW * 2 - (SWITCH_ROW - SWITCH_GAP - SWITCH_HEIGHT) + BOTTOM
	local panel = Style.panel(
		canvas,
		"Panel",
		UDim2.fromOffset(PANEL_WIDTH, panelHeight),
		-- In the middle of the screen, a little low: clear of the money counter at the top.
		UDim2.new(0.5, 0, 0.5, 30),
		Vector2.new(0.5, 0.5),
		true
	)
	-- A short screen (a phone on its side) shrinks the panel to fit; a big one leaves it at full size.
	Style.fit(panel, PANEL_WIDTH + 40, panelHeight + 60)
	panel.Visible = false
	shownPanel = panel
	Style.title(panel, "SETTINGS", 276)
	local close = Style.closeButton(panel)

	local sliders: { [string]: Slider } = {}
	for index, entry in SLIDERS do
		sliders[entry.key] = slider(panel, entry.key, entry.label, FIRST_ROW + (index - 1) * ROW)
	end
	-- The graphics switch: Full, or Light (fewer guests, thinner bloom, no beams, fewer particles).
	local graphicsY = FIRST_ROW + #SLIDERS * ROW
	local showGraphics = switch(panel, "Graphics", "Graphics", { "Full", "Light" }, graphicsY, function(index)
		local levels = Preferences.get()
		levels.low = index == 2
		Preferences.set(levels)
	end)

	-- The camera switch: cinematic (the camera cuts round the club during a DJ set) or fixed (one shot behind
	-- the DJ, for players who get sick from cuts).
	local showCamera = switch(
		panel,
		"Camera",
		"Camera",
		{ "Cinematic", "Fixed" },
		graphicsY + SWITCH_ROW,
		function(index)
			local levels = Preferences.get()
			levels.cinematic = index == 1
			Preferences.set(levels)
		end
	)

	local function drawAll()
		local levels = Preferences.get() :: any
		for key, entry in sliders do
			entry.draw(levels[key])
		end
		showGraphics(if levels.low then 2 else 1)
		showCamera(if levels.cinematic then 1 else 2)
	end

	open.Activated:Connect(function()
		panel.Visible = not panel.Visible
		drawAll()
	end)
	close.Activated:Connect(function()
		panel.Visible = false
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("Settings"):Connect(function()
		task.defer(drawAll)
	end)
	drawAll()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return SettingsPanel
