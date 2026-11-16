--!strict
-- The settings panel (GDD: master volume, plus separate music and SFX sliders, and a
-- graphics-quality setting; and the DJ set's cinematic camera). A small button at the top left
-- opens it; the sliders and the switches apply at once (Controllers/Preferences), and the server
-- saves them with the player's club.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Style = require(script.Parent.Style)
local Preferences = require(script.Parent.Parent.Controllers.Preferences)

local SettingsPanel = {}

local SLIDERS: { { key: string, label: string } } = {
	{ key = "master", label = "Master" },
	{ key = "music", label = "Music" },
	{ key = "sfx", label = "Sound effects" },
}

type Slider = { draw: (number) -> () }

local SWITCH_ROW = 52 -- px per switch row (a 44 px button and the gap under it)

local shownPanel: Frame? = nil

local function slider(parent: Instance, key: string, text: string, y: number): Slider
	local name =
		Style.label(parent, key .. "Label", text, UDim2.new(0.36, -24, 0, 22), UDim2.fromOffset(16, y), Style.TEXT)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local value =
		Style.label(parent, key .. "Value", "", UDim2.fromOffset(48, 22), UDim2.new(1, -60, 0, y), Style.MUTED)

	local bar = Instance.new("Frame")
	bar.Name = key .. "Bar"
	bar.Size = UDim2.new(0.64, -84, 0, 10)
	bar.Position = UDim2.new(0.36, 0, 0, y + 6)
	bar.BackgroundColor3 = Style.WELL
	bar.BorderSizePixel = 0
	bar.Active = true
	bar.Parent = parent
	Style.graphic(bar)
	Style.corner(bar, UDim.new(0.5, 0))
	Style.stroke(bar, Style.OUTLINE_COLOUR)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.Parent = bar
	Style.corner(fill, UDim.new(0.5, 0))
	Style.follow(fill, "BackgroundColor3")
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.Size = UDim2.fromOffset(20, 20)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundColor3 = Style.TEXT
	knob.BorderSizePixel = 0
	knob.Parent = bar
	Style.corner(knob, UDim.new(0.5, 0))
	Style.stroke(knob, Style.OUTLINE_COLOUR)

	local function draw(level: number)
		fill.Size = UDim2.fromScale(level, 1)
		knob.Position = UDim2.fromScale(level, 0.5)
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

function SettingsPanel.isOpen(): boolean
	local panel = shownPanel
	return panel ~= nil and panel.Visible
end

function SettingsPanel.start()
	local gui = Style.screen("Settings")
	gui.DisplayOrder = 12

	-- Top left, above the goal tracker: the top right is where Roblox shows its player list.
	local open = Style.button(gui, "Open", "Settings", UDim2.fromOffset(112, 44), UDim2.fromOffset(12, 8))

	local panel = Style.panel(
		gui,
		"Panel",
		UDim2.fromOffset(360, 130 + 40 * #SLIDERS + SWITCH_ROW),
		UDim2.fromOffset(12, 68),
		Vector2.zero,
		true
	)
	panel.Visible = false
	shownPanel = panel
	Style.label(panel, "Title", "Settings", UDim2.new(1, -84, 0, 26), UDim2.fromOffset(16, 18)).TextXAlignment =
		Enum.TextXAlignment.Left
	local close = Style.closeButton(panel)

	local sliders: { [string]: Slider } = {}
	for index, entry in SLIDERS do
		sliders[entry.key] = slider(panel, entry.key, entry.label, 66 + (index - 1) * 40)
	end
	-- The graphics switch: Full, or Light (fewer guests, thinner bloom, no beams, fewer particles).
	local graphicsY = 62 + #SLIDERS * 40
	local graphicsLabel = Style.label(
		panel,
		"GraphicsLabel",
		"Graphics",
		UDim2.new(0.36, -24, 0, 22),
		UDim2.fromOffset(16, graphicsY + 11)
	)
	graphicsLabel.TextXAlignment = Enum.TextXAlignment.Left
	local graphics =
		Style.button(panel, "Graphics", "Full", UDim2.fromOffset(120, 44), UDim2.new(0.36, 0, 0, graphicsY))
	graphics.Activated:Connect(function()
		local levels = Preferences.get()
		levels.low = not levels.low
		Preferences.set(levels)
		graphics.Text = if levels.low then "Light" else "Full"
	end)

	-- The camera switch: cinematic (the camera cuts round the club during a DJ set) or fixed (one shot behind
	-- the DJ, for players who get sick from cuts).
	local cameraY = graphicsY + SWITCH_ROW
	local cameraLabel =
		Style.label(panel, "CameraLabel", "Camera", UDim2.new(0.36, -24, 0, 22), UDim2.fromOffset(16, cameraY + 11))
	cameraLabel.TextXAlignment = Enum.TextXAlignment.Left
	local cameraSwitch =
		Style.button(panel, "Camera", "Cinematic", UDim2.fromOffset(120, 44), UDim2.new(0.36, 0, 0, cameraY))
	cameraSwitch.Activated:Connect(function()
		local levels = Preferences.get()
		levels.cinematic = not levels.cinematic
		Preferences.set(levels)
		cameraSwitch.Text = if levels.cinematic then "Cinematic" else "Fixed"
	end)

	local function drawAll()
		local levels = Preferences.get() :: any
		for key, entry in sliders do
			entry.draw(levels[key])
		end
		graphics.Text = if levels.low then "Light" else "Full"
		cameraSwitch.Text = if levels.cinematic then "Cinematic" else "Fixed"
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
