--!strict
-- The UI look and the builders every panel uses (docs/superpowers/specs/2026-11-05-ui-direction-c-design.md):
-- dark panels, bright chunky buttons for what to press, one outline thickness everywhere. Panels
-- never set their own colours or depth.
--
-- Roblox draws a child above its parent, so a shadow can't be a child of a frame that shows its own
-- background. The frame a builder returns is therefore invisible, and its look sits in two children
-- with negative ZIndex: "Shadow", then "Surface" (gradient, outline, lift). Everything a panel adds
-- has a higher ZIndex, and visibility, scale and size follow the returned frame by themselves.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Locations = require(ReplicatedStorage.Shared.Config.Locations)

local Style = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

Style.OUTLINE = 3 -- px, on everything: mixed thicknesses are the first sign of an amateur UI
Style.OUTLINE_COLOUR = rgb(5, 5, 26)
Style.PANEL = rgb(23, 22, 40)
Style.WELL = rgb(14, 13, 28)
Style.TEXT = rgb(255, 255, 255)
Style.MUTED = rgb(190, 190, 206)
Style.GOOD = rgb(143, 245, 180)
Style.WARN = rgb(255, 170, 60)
Style.BAD = rgb(255, 156, 165)
Style.GOLD = rgb(255, 214, 90)
Style.FONT = Font.fromEnum(Enum.Font.BuilderSansExtraBold) -- FontFace, not the legacy Font property (vault: AI Pitfalls - Stale APIs)
Style.BODY = Font.fromEnum(Enum.Font.BuilderSansMedium)

local TEXT_OUTLINE = 2 -- px, around the letters of text with no panel behind it
local BUTTON_SHADOW = 5
local BUTTON_RADIUS = 14
local PRESS = 3 -- px a button sinks while it's held
local MAX_BUTTON_TEXT = 28
local ACCENT_SHADE = 0.72 -- how dark the bottom of an accent surface gets

-- What a surface can be: its gradient, top to bottom, and how strong the lift along its top is.
-- "accent" has no gradient of its own: it shades the location's colour.
export type Kind = "panel" | "row" | "neutral" | "primary" | "danger" | "well" | "accent"

local PAINT: { [Kind]: { top: Color3, bottom: Color3, lift: number } } = {
	panel = { top = rgb(44, 42, 72), bottom = rgb(23, 22, 40), lift = 0.84 },
	row = { top = rgb(51, 48, 90), bottom = rgb(33, 31, 56), lift = 0.88 },
	neutral = { top = rgb(58, 55, 96), bottom = rgb(36, 34, 60), lift = 0.8 },
	primary = { top = rgb(75, 217, 123), bottom = rgb(30, 158, 80), lift = 0.6 },
	danger = { top = rgb(255, 123, 134), bottom = rgb(217, 45, 69), lift = 0.65 },
	well = { top = rgb(14, 13, 28), bottom = rgb(14, 13, 28), lift = 1 },
	accent = { top = rgb(255, 255, 255), bottom = rgb(255, 255, 255), lift = 0.65 },
}

local accent = Locations[1].colour
-- UI colours that follow the accent: instance -> the colour property to set.
local followers: { [Instance]: string } = {}

-- The accent of the player's location.
function Style.accent(): Color3
	return accent
end

-- Keeps `instance`'s colour `property` (e.g. "Color", "TextColor3") on the location's accent,
-- also after moving on. Returns the instance.
function Style.follow<T>(instance: T & Instance, property: string): T
	if not followers[instance] then
		instance.Destroying:Once(function()
			followers[instance] = nil
		end)
	end
	followers[instance] = property;
	(instance :: any)[property] = accent
	return instance
end

-- Sets the accent from the player's location (the client calls this when it changes).
function Style.setLocation(locationId: string?)
	for _, location in Locations do
		if location.id == locationId then
			accent = location.colour
		end
	end
	for instance, property in followers do
		(instance :: any)[property] = accent
	end
end

-- A ScreenGui the look can live in. A script-made ScreenGui starts on Global ZIndexBehavior, where
-- ZIndex is one flat order across the whole screen and a button's shadow would land under its
-- panel. Sibling keeps every frame's children together with it.
function Style.screen(name: string): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	return gui
end

function Style.corner(parent: GuiObject, radius: UDim?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or UDim.new(0, BUTTON_RADIUS)
	corner.Parent = parent
end

-- An outline on a plain frame. Frames from `panel`, `row` and `button` already have one: use
-- `outline` to recolour it.
function Style.stroke(parent: GuiObject, colour: Color3): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = colour
	stroke.Thickness = Style.OUTLINE
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

local function paint(surface: Frame, kind: Kind)
	local colours = PAINT[kind]
	local gradient = surface:FindFirstChildOfClass("UIGradient") :: UIGradient
	local lift = surface:FindFirstChild("Lift") :: Frame?
	if kind == "accent" then
		Style.follow(surface, "BackgroundColor3")
		gradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(ACCENT_SHADE, ACCENT_SHADE, ACCENT_SHADE))
	else
		followers[surface] = nil
		surface.BackgroundColor3 = Color3.new(1, 1, 1)
		gradient.Color = ColorSequence.new(colours.top, colours.bottom)
	end
	if lift then
		lift.BackgroundTransparency = colours.lift
	end
end

-- Turns `owner` into the invisible holder of a shadow and a surface.
local function addDepth(owner: GuiObject, kind: Kind, radius: number, shadowSize: number)
	owner.BackgroundTransparency = 1
	owner.BorderSizePixel = 0

	if shadowSize > 0 then
		-- As wide as the outline, so the shadow only shows below it.
		local shadow = Instance.new("Frame")
		shadow.Name = "Shadow"
		shadow.ZIndex = -2
		shadow.Position = UDim2.fromOffset(-Style.OUTLINE, shadowSize - Style.OUTLINE)
		shadow.Size = UDim2.new(1, Style.OUTLINE * 2, 1, Style.OUTLINE * 2)
		shadow.BackgroundColor3 = Style.OUTLINE_COLOUR
		shadow.BorderSizePixel = 0
		shadow.Parent = owner
		Style.corner(shadow, UDim.new(0, radius + Style.OUTLINE))
	end

	local surface = Instance.new("Frame")
	surface.Name = "Surface"
	surface.ZIndex = -1
	surface.Size = UDim2.fromScale(1, 1)
	surface.BorderSizePixel = 0
	surface.Parent = owner
	Style.corner(surface, UDim.new(0, radius))
	Style.stroke(surface, Style.OUTLINE_COLOUR)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Parent = surface

	local lift = Instance.new("Frame")
	lift.Name = "Lift"
	lift.Position = UDim2.fromOffset(radius, 1)
	lift.Size = UDim2.new(1, -radius * 2, 0, 2)
	lift.BackgroundColor3 = Color3.new(1, 1, 1)
	lift.BorderSizePixel = 0
	lift.Parent = surface

	paint(surface, kind)
end

-- A panel. `big` is for a whole screen's panel (the shop, the settings), with a deeper shadow.
function Style.panel(
	parent: Instance,
	name: string,
	size: UDim2,
	position: UDim2,
	anchor: Vector2?,
	big: boolean?
): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = size
	frame.Position = position
	frame.AnchorPoint = anchor or Vector2.zero
	frame.Parent = parent
	addDepth(frame, "panel", if big then 22 else 18, if big then 8 else 6)
	return frame
end

-- One row in a list. It has no shadow: rows sit in their panel, they don't float over it.
function Style.row(list: Instance, name: string, height: number, order: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, 0, 0, height)
	frame.Parent = list
	addDepth(frame, "row", BUTTON_RADIUS, 0)
	return frame
end

-- A scrolling list for rows, with room for their outlines inside its clipped edge.
function Style.list(parent: Instance, name: string, position: UDim2, size: UDim2): ScrollingFrame
	local list = Instance.new("ScrollingFrame")
	list.Name = name
	list.Position = position
	list.Size = size
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = parent
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, Style.OUTLINE + 1)
	padding.PaddingBottom = UDim.new(0, Style.OUTLINE + 1)
	padding.PaddingLeft = UDim.new(0, Style.OUTLINE + 1)
	padding.PaddingRight = UDim.new(0, list.ScrollBarThickness + Style.OUTLINE + 1)
	padding.Parent = list
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	return list
end

function Style.label(
	parent: Instance,
	name: string,
	text: string,
	size: UDim2,
	position: UDim2,
	colour: Color3?,
	font: Font?
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Text = text
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.TextColor3 = colour or Style.TEXT
	label.FontFace = font or Style.FONT
	label.TextScaled = true
	label.Parent = parent
	return label
end

-- Makes text with no panel behind it readable over any part of the game, with a dark outline
-- around its letters. Thinner than a panel's outline, which would fill small letters in.
function Style.overGame(label: TextLabel): TextLabel
	local stroke = Instance.new("UIStroke")
	stroke.Color = Style.OUTLINE_COLOUR
	stroke.Thickness = TEXT_OUTLINE
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = label
	return label
end

-- A button. Its text shows through a child label above the surface, so `button.Text` and
-- `button.TextColor3` work as on any TextButton: the label copies them.
function Style.button(
	parent: Instance,
	name: string,
	text: string,
	size: UDim2,
	position: UDim2,
	kind: Kind?
): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = text
	button.Size = size
	button.Position = position
	button.TextColor3 = Style.TEXT
	button.TextTransparency = 1
	button.AutoButtonColor = false
	button.Parent = parent
	local chosen: Kind = kind or "neutral"
	addDepth(button, chosen, BUTTON_RADIUS, if chosen == "well" then 0 else BUTTON_SHADOW)
	button:SetAttribute("Kind", chosen)

	local label = Style.label(button, "Label", text, UDim2.new(1, -16, 1, -10), UDim2.fromOffset(8, 5))
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = MAX_BUTTON_TEXT
	limit.Parent = label
	button:GetPropertyChangedSignal("Text"):Connect(function()
		label.Text = button.Text
	end)
	button:GetPropertyChangedSignal("TextColor3"):Connect(function()
		label.TextColor3 = button.TextColor3
	end)

	-- It sinks onto its shadow while it's held.
	local surface = button:FindFirstChild("Surface") :: Frame
	local function press(down: boolean)
		local offset = if down then PRESS else 0
		surface.Position = UDim2.fromOffset(0, offset)
		label.Position = UDim2.fromOffset(8, 5 + offset)
	end
	button.MouseButton1Down:Connect(function()
		press(true)
	end)
	button.MouseButton1Up:Connect(function()
		press(false)
	end)
	button.MouseLeave:Connect(function()
		press(false)
	end)
	return button
end

-- The line under a panel's title, up to two lines long, clear of the close button.
function Style.subtitle(panel: Instance, text: string): TextLabel
	local label = Style.label(
		panel,
		"Subtitle",
		text,
		UDim2.new(1, -84, 0, 34),
		UDim2.fromOffset(16, 44),
		Style.MUTED,
		Style.BODY
	)
	label.TextScaled = false
	label.TextSize = 15
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	return label
end

-- Marks a ScreenGui or a screen-level frame as held hidden for now (e.g. during a DJ set), so UI/UiChecker
-- leaves it out: it can't show until it's released. The owner hides it itself.
function Style.hold(instance: Instance, held: boolean)
	instance:SetAttribute("UiHeld", if held then true else nil)
end

-- Marks a frame whose children are one drawing (a slider, an icon), for UI/UiChecker.
function Style.graphic(frame: GuiObject)
	frame:SetAttribute("UiGraphic", true)
end

-- The panel's red close button, in its top right corner.
function Style.closeButton(panel: Instance): TextButton
	return Style.button(panel, "Close", "X", UDim2.fromOffset(44, 44), UDim2.new(1, -56, 0, 12), "danger")
end

-- Repaints a button, e.g. "primary" once the player can afford what it does.
function Style.setKind(button: TextButton, kind: Kind)
	if button:GetAttribute("Kind") ~= kind then
		button:SetAttribute("Kind", kind)
		paint(button:FindFirstChild("Surface") :: Frame, kind)
	end
end

-- The outline of a panel, row or button, in another colour. Returns it.
function Style.outline(frame: GuiObject, colour: Color3): UIStroke
	local surface = frame:FindFirstChild("Surface") :: Frame
	local stroke = surface:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = colour
	return stroke
end

-- Makes a panel or button a circle (the main button at the decks).
function Style.round(frame: GuiObject)
	for _, child in frame:GetChildren() do
		local corner = child:FindFirstChildOfClass("UICorner")
		if corner then
			corner.CornerRadius = UDim.new(0.5, 0)
		end
	end
	local surface = frame:FindFirstChild("Surface") :: Frame
	local lift = surface:FindFirstChild("Lift")
	if lift then
		lift:Destroy() -- a straight line would stick out of the circle
	end
end

-- A character's portrait: a coloured circle with their initial, until there's art. Returns the
-- circle and the initial.
function Style.portrait(
	parent: Instance,
	size: number,
	position: UDim2,
	colour: Color3,
	initial: string
): (Frame, TextLabel)
	local portrait = Instance.new("Frame")
	portrait.Name = "Portrait"
	portrait.Size = UDim2.fromOffset(size, size)
	portrait.Position = position
	portrait.BackgroundColor3 = colour
	portrait.BorderSizePixel = 0
	portrait.Parent = parent
	Style.corner(portrait, UDim.new(0.5, 0))
	Style.stroke(portrait, Style.OUTLINE_COLOUR)
	local label = Style.label(
		portrait,
		"Initial",
		initial,
		UDim2.fromScale(0.6, 0.6),
		UDim2.fromScale(0.2, 0.2),
		Style.OUTLINE_COLOUR
	)
	return portrait, label
end

return Style
