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
	{ key = "sfx", label = "Sound effects" },
}

type Slider = { draw: (number) -> () }

local SLIDER_ROW = 68 -- px per slider row
local SWITCH_ROW = 84 -- px per switch row
local FIRST_ROW = 68 -- px from the panel's top to the first row (the title plaque hangs over the edge)
local CONTROL_X = 0.38 -- where the sliders and switches start, as a fraction of the panel's width

local shownPanel: Frame? = nil
local gearButton: TextButton? = nil

local function slider(parent: Instance, key: string, text: string, y: number): Slider
	local name =
		Style.label(parent, key .. "Label", text, UDim2.new(CONTROL_X, -24, 0, 32), UDim2.fromOffset(28, y + 8))
	name.TextXAlignment = Enum.TextXAlignment.Left
	local value = Style.label(
		parent,
		key .. "Value",
		"",
		UDim2.fromOffset(64, 32),
		UDim2.new(1, -152, 0, y + 8),
		Style.GOLD,
		Style.BODY
	)
	value.TextXAlignment = Enum.TextXAlignment.Right

	local bar, _, set =
		Style.slider(parent, key .. "Bar", UDim2.new(1 - CONTROL_X, -192, 0, 36), UDim2.new(CONTROL_X, 0, 0, y + 6))
	bar.Active = true
	-- The kit's sliders are pink to orange (Style's default fill is green).
	local fill = bar:FindFirstChild("Fill") :: Frame
	local fillGradient = fill:FindFirstChildOfClass("UIGradient")
	if fillGradient then
		fillGradient.Color = ColorSequence.new(UiKit.PAINT.main.top, UiKit.PAINT.main.bottom)
		fillGradient.Rotation = 0
	end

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
	local name =
		Style.label(parent, key .. "Label", text, UDim2.new(CONTROL_X, -24, 0, 32), UDim2.fromOffset(28, y + 14))
	name.TextXAlignment = Enum.TextXAlignment.Left
	local _, buttons, show =
		Style.segmented(parent, key, options, UDim2.new(1 - CONTROL_X, -64, 0, 60), UDim2.new(CONTROL_X, 0, 0, y))
	for index, button in buttons do
		local optionLabel = button:FindFirstChild("Label")
		if optionLabel then
			local cap = optionLabel:FindFirstChildOfClass("UITextSizeConstraint")
				or Instance.new("UITextSizeConstraint")
			cap.MaxTextSize = 24 -- keeps room round the text, also for "Cinematic"
			cap.Parent = optionLabel
		end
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

	-- Top left, above the goal tracker: the top right is where Roblox shows its player list.
	local open = Style.roundButton(gui, "Open", "gear", 56, UDim2.fromOffset(12, 8))
	gearButton = open
	if UiKit.ICONS.gear == "" then
		open.Text = "S" -- until the gear icon is uploaded
	end

	local panelHeight = FIRST_ROW + SLIDER_ROW * #SLIDERS + SWITCH_ROW * 2 + 16
	local panel = Style.panel(
		gui,
		"Panel",
		UDim2.new(0.92, 0, 0, panelHeight),
		-- In the middle of the screen, clear of the money counter at the top.
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5),
		true
	)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(640, panelHeight)
	limit.Parent = panel
	-- A short screen (a phone on its side) shrinks the panel to fit; a big one leaves it at full size. Worked
	-- out from the ScreenGui's real size, which is only known once it is in PlayerGui and changes with the window.
	local fit = Instance.new("UIScale")
	fit.Parent = panel
	local function resize()
		local height = gui.AbsoluteSize.Y
		if height > 0 then
			fit.Scale = math.clamp((height - 140) / panelHeight, 0.5, 1)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	panel.Visible = false
	shownPanel = panel
	Style.title(panel, "Settings", 200)
	local close = Style.closeButton(panel)

	local sliders: { [string]: Slider } = {}
	for index, entry in SLIDERS do
		sliders[entry.key] = slider(panel, entry.key, entry.label, FIRST_ROW + (index - 1) * SLIDER_ROW)
	end
	-- The graphics switch: Full, or Light (fewer guests, thinner bloom, no beams, fewer particles).
	local graphicsY = FIRST_ROW + #SLIDERS * SLIDER_ROW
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
	resize()
end

return SettingsPanel
