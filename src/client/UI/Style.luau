--!strict
-- The UI look (UI Kit v2, numbers in Config/UiKit) and the builders every panel uses: glass panels with a
-- title plaque, chunky gradient buttons with a lip and a gloss line, one outline thickness everywhere. Panels
-- never set their own colours or depth.
--
-- Roblox draws a child above its parent, so a shadow can't be a child of a frame that shows its own
-- background. The frame a builder returns is therefore invisible, and its look sits in children with
-- negative ZIndex: "Shadow", then "Surface" (gradient, outline, rim, gloss, "Shade"). Everything a panel adds
-- has a higher ZIndex, and visibility, scale and size follow the returned frame by themselves.
--
-- The shadow is the surface's rounded shape pushed down, a hard drop with no blur. Behind an opaque surface it
-- is kept whole (only its bottom crescent peeks out, with the exact curve of a pill or circle). Behind glass
-- it would show through, so there only its bottom strip shows and fades out upwards (see `addDepth`).
-- The darker lip at the bottom of a button is "Shade": a full-size black overlay with the surface's own
-- corners, clear except for its bottom few px, so it follows the curve instead of being a bar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Locations = require(ReplicatedStorage.Shared.Config.Locations)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)

local Style = {}

Style.OUTLINE = UiKit.OUTLINE -- px, on everything: mixed thicknesses are the first sign of an amateur UI
Style.OUTLINE_COLOUR = UiKit.INK
Style.PANEL = UiKit.PAINT.panel.bottom
Style.WELL = UiKit.WELL
Style.TEXT = UiKit.TEXT
Style.MUTED = UiKit.MUTED
Style.GOOD = UiKit.GOOD
Style.WARN = UiKit.WARN
Style.BAD = UiKit.BAD
Style.GOLD = UiKit.GOLD
Style.FONT = Font.fromEnum(UiKit.TITLE_FONT) -- FontFace, not the legacy Font property (vault: AI Pitfalls - Stale APIs)
-- Montserrat SemiBold from the content folder; it is checked in Studio, not here (docs/traps.md).
Style.BODY = Font.fromName(UiKit.BODY_FONT_NAME, Enum.FontWeight.SemiBold)
-- Montserrat Bold: a row's name and the goal line (02-shop-upgrades.png "UV Lights", 01-hud.png goal).
Style.BODY_BOLD = Font.fromName(UiKit.BODY_FONT_NAME, Enum.FontWeight.Bold)

local MAX_BUTTON_TEXT = 28
-- A surface at most this transparent counts as solid: a shadow behind it is not seen through it.
local OPAQUE_LIMIT = 0.2
local SHADOWS = false -- drop shadows and the button's bottom lip, off (see addDepth)

-- What a surface can be. "neutral" is the Glass button, "primary" Buy green, "accent" Main pink->orange,
-- "danger" Cancel red; "confirm", "special" and "disabled" are the other kit colours.
export type Kind =
	"panel"
	| "row"
	| "neutral"
	| "primary"
	| "danger"
	| "well"
	| "accent"
	| "confirm"
	| "special"
	| "disabled"

local LOOK: { [Kind]: { paint: string, transparency: number, horizontal: boolean? } } = {
	panel = { paint = "panel", transparency = UiKit.PANEL_TRANSPARENCY },
	row = { paint = "row", transparency = UiKit.ROW_TRANSPARENCY },
	neutral = { paint = "glass", transparency = 0 }, -- solid: the shadow behind it must not show through
	primary = { paint = "buy", transparency = 0 },
	danger = { paint = "cancel", transparency = 0 },
	well = { paint = "well", transparency = 0 },
	accent = { paint = "main", transparency = 0, horizontal = true },
	confirm = { paint = "confirm", transparency = 0 },
	special = { paint = "special", transparency = 0 },
	disabled = { paint = "disabled", transparency = 0 },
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

-- How big a design px is on a screen of this size (UiKit.DESIGN_HEIGHT): by the screen's height, so a 1920x1080
-- screen shows the reference pictures px for px (x2), and never smaller than a phone's UiKit.PHONE_SCALE.
function Style.designScale(viewport: Vector2): number
	if viewport.Y <= 0 then
		return 1
	end
	return math.max(viewport.Y / UiKit.DESIGN_HEIGHT, UiKit.PHONE_SCALE)
end

-- In Studio only: a workspace attribute "UiTestScreen" (a Vector2, e.g. 667, 375) draws every canvas as if the screen
-- were that size, in a box of that size in the middle of the window. Studio can't resize its window from a script, so
-- this is how the phone layouts get captured (docs/traps.md). Never set in a published place.
local TEST_SCREEN = "UiTestScreen"
local studio = game:GetService("RunService"):IsStudio()

local function testScreen(): Vector2?
	local value = if studio then workspace:GetAttribute(TEST_SCREEN) else nil
	return if typeof(value) == "Vector2" then value else nil
end

local function viewport(): Vector2
	local test = testScreen()
	if test then
		return test
	end
	local camera = workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(1920, 1080)
end

-- A canvas's size at this scale: the whole ScreenGui, or the test screen's box.
local function canvasSize(scale: number): UDim2
	local test = testScreen()
	if test then
		local inset = game:GetService("GuiService"):GetGuiInset()
		return UDim2.fromOffset(test.X / scale, (test.Y - inset.Y) / scale)
	end
	return UDim2.fromScale(1 / scale, 1 / scale)
end

local canvases: { Frame } = {}
local resized = Instance.new("BindableEvent")

-- The scale of design px on this screen right now.
function Style.scale(): number
	return Style.designScale(viewport())
end

-- The canvas's size in design px (the ScreenGui's area under the top bar, divided by the scale).
function Style.designSize(): Vector2
	local scale = Style.scale()
	local inset = game:GetService("GuiService"):GetGuiInset()
	local size = viewport() - Vector2.new(0, inset.Y)
	return size / scale
end

-- Yields until the camera reports the real screen size. At startup ViewportSize can still be 1x1, which would make
-- every screen look like a phone to a module that picks its arrangement once (UI/SetUI, the dialogue's chip).
function Style.waitForScreen()
	local started = os.clock()
	while viewport().Y < 100 and os.clock() - started < 10 do
		task.wait()
	end
end

-- Whether the screen gets the phone arrangement (a canvas narrower than UiKit.PHONE_WIDTH design px).
function Style.isPhone(): boolean
	return Style.designSize().X < UiKit.PHONE_WIDTH
end

-- Where a list panel (shop, track shop, DJ board) starts: under the HUD, or near the top on a phone.
function Style.panelTop(): number
	return if Style.isPhone() then UiKit.PANEL_TOP_PHONE else UiKit.PANEL_TOP
end

-- Calls `callback` now and whenever the screen's size changes (a canvas has been rescaled by then).
function Style.onResize(callback: () -> ())
	resized.Event:Connect(callback)
	task.defer(callback)
end

local function rescale()
	local scale = Style.scale()
	for _, canvas in canvases do
		(canvas:FindFirstChildOfClass("UIScale") :: UIScale).Scale = scale
		canvas.Size = canvasSize(scale)
	end
	resized:Fire()
end

local watching = false
local function watch()
	if watching then
		return
	end
	watching = true
	local function hook(camera: Camera?)
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
		end
	end
	hook(workspace.CurrentCamera)
	workspace:GetAttributeChangedSignal(TEST_SCREEN):Connect(rescale)
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		hook(workspace.CurrentCamera)
		rescale()
	end)
end

-- The frame a ScreenGui's UI goes in: it covers the screen in design px (UiKit sizes, the reference pictures x2) and
-- is scaled to the real screen. Everything a module builds goes in here instead of straight into the ScreenGui.
function Style.canvas(gui: ScreenGui): Frame
	local canvas = Instance.new("Frame")
	canvas.Name = "Canvas"
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.Position = UDim2.fromScale(0.5, 0.5)
	canvas.BackgroundTransparency = 1
	canvas.BorderSizePixel = 0
	canvas:SetAttribute("UiCanvas", true)
	local scale = Instance.new("UIScale")
	scale.Parent = canvas
	canvas.Parent = gui
	table.insert(canvases, canvas)
	canvas.Destroying:Connect(function()
		local index = table.find(canvases, canvas)
		if index then
			table.remove(canvases, index)
		end
	end)
	watch()
	local now = Style.scale()
	scale.Scale = now
	canvas.Size = canvasSize(now)
	return canvas
end

-- Shrinks a panel (design size `width` x `height`, the plaque included) to fit the canvas when the screen is too
-- small for it, and leaves it alone otherwise. Returns its UIScale.
function Style.fit(panel: GuiObject, width: number, height: number): UIScale
	local fit = panel:FindFirstChild("Fit") :: UIScale? or Instance.new("UIScale")
	fit.Name = "Fit"
	fit.Parent = panel
	local function update()
		local room = Style.designSize() - Vector2.new(UiKit.PANEL_FIT_MARGIN * 2, UiKit.PANEL_FIT_MARGIN * 2)
		-- A height of math.huge means "fit the width only" (the panel's list scrolls instead).
		local byHeight = if height < math.huge then room.Y / height else 1
		fit.Scale = math.min(1, room.X / width, byHeight)
	end
	Style.onResize(update)
	update()
	return fit
end

function Style.corner(parent: GuiObject, radius: UDim?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or UDim.new(0, UiKit.BUTTON_RADIUS)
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

local function gradientOf(look: { paint: string, transparency: number, horizontal: boolean? }): ColorSequence
	local colours = UiKit.PAINT[look.paint]
	return ColorSequence.new(colours.top, colours.bottom)
end

-- A NumberSequence from {time, value} points. Roblox wants strictly rising times from 0 to 1; points that
-- collide (a tiny button, a ramp longer than the height) are dropped instead of throwing.
local function steps(points: { { number } }): NumberSequence
	local keys: { NumberSequenceKeypoint } = {}
	local last = -1
	for index, point in points do
		local time = if index == 1 then 0 elseif index == #points then 1 else math.clamp(point[1], 0, 1)
		if time <= last + 0.0005 then
			if index == #points and #keys > 1 then
				table.remove(keys) -- the final point wins over one that sits almost at 1
				time = 1
			else
				continue
			end
		end
		table.insert(keys, NumberSequenceKeypoint.new(time, point[2]))
		last = time
	end
	return NumberSequence.new(keys)
end

local function paint(surface: Frame, kind: Kind)
	local look = LOOK[kind]
	local gradient = surface:FindFirstChildOfClass("UIGradient") :: UIGradient
	followers[surface] = nil
	surface.BackgroundColor3 = Color3.new(1, 1, 1)
	surface.BackgroundTransparency = look.transparency
	gradient.Color = gradientOf(look)
	gradient.Rotation = if look.horizontal then 0 else 90
	local lift = surface:FindFirstChild("Lift") :: Frame?
	if lift then
		lift.BackgroundTransparency = if kind == "well" then 1 else UiKit.GLOSS_TRANSPARENCY
	end
	local shade = surface:FindFirstChild("Shade") :: Frame?
	if shade then
		shade.Visible = kind ~= "well"
	end
end

-- Turns `owner` into the invisible holder of a shadow and a surface. `glass` adds the panel's inner rim,
-- `buttonLike` the gloss line on top and the darker lip at the bottom.
local function addDepth(
	owner: GuiObject,
	kind: Kind,
	radius: number,
	shadowSize: number,
	rim: boolean?,
	buttonLike: boolean?
)
	owner.BackgroundTransparency = 1
	owner.BorderSizePixel = 0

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

	-- Filip (2026-11-16): no drop shadow and no darker bottom lip behind buttons, panels or rows; they read as a
	-- stray line under a button and clip into what sits beside it. Set SHADOWS to true to bring them back.
	if SHADOWS and shadowSize > 0 then
		-- The surface's shape (outline included) pushed down by `shadowSize`. Its corners are set together
		-- with the surface's (`makePill`), so it always has the same curve.
		local shadow = Instance.new("Frame")
		shadow.Name = "Shadow"
		shadow.ZIndex = -2
		shadow.Position = UDim2.fromOffset(-Style.OUTLINE, shadowSize - Style.OUTLINE)
		shadow.Size = UDim2.new(1, Style.OUTLINE * 2, 1, Style.OUTLINE * 2)
		shadow.BackgroundColor3 = Style.OUTLINE_COLOUR
		shadow.BorderSizePixel = 0
		shadow.Parent = owner
		Style.corner(shadow, UDim.new(0, radius + Style.OUTLINE))
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Parent = shadow
		local function fit()
			if surface.BackgroundTransparency <= OPAQUE_LIMIT then
				-- Solid surface: the whole shape stays, hidden behind it, and only the crescent shows.
				fade.Transparency = NumberSequence.new(UiKit.SHADOW_TRANSPARENCY)
				return
			end
			-- Glass: only the bottom `shadowSize` px at full strength, fading out over the `ramp` px above, so the
			-- crescent thins out at the sides and the glass shows only a soft dark foot.
			local height = math.max(owner.AbsoluteSize.Y + Style.OUTLINE * 2, 1)
			local ramp = math.max(radius, 8)
			fade.Transparency = steps({
				{ 0, 1 },
				{ (height - shadowSize - ramp) / height, 1 },
				{ (height - shadowSize) / height, UiKit.SHADOW_TRANSPARENCY },
				{ 1, UiKit.SHADOW_TRANSPARENCY },
			})
		end
		owner:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		surface:GetPropertyChangedSignal("BackgroundTransparency"):Connect(fit)
		fit()
	end

	if rim then
		local inset = Style.OUTLINE
		local rimFrame = Instance.new("Frame")
		rimFrame.Name = "Rim"
		rimFrame.Position = UDim2.fromOffset(inset, inset)
		rimFrame.Size = UDim2.new(1, -inset * 2, 1, -inset * 2)
		rimFrame.BackgroundTransparency = 1
		rimFrame.BorderSizePixel = 0
		rimFrame.Parent = surface
		Style.corner(rimFrame, UDim.new(0, math.max(radius - inset, 2)))
		local rimStroke = Instance.new("UIStroke")
		rimStroke.Color = UiKit.RIM
		rimStroke.Transparency = UiKit.RIM_TRANSPARENCY
		rimStroke.Thickness = UiKit.RIM_THICKNESS
		rimStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		rimStroke.Parent = rimFrame
	end

	if buttonLike then
		-- The darker lip along the bottom edge: a black overlay with the surface's corners, clear except for
		-- its last few px.
		local shade = Instance.new("Frame")
		shade.Name = "Shade"
		shade.Size = UDim2.fromScale(1, 1)
		shade.BackgroundColor3 = Color3.new(0, 0, 0)
		shade.BorderSizePixel = 0
		shade.Parent = surface
		Style.corner(shade, UDim.new(0, radius))
		local shadeGradient = Instance.new("UIGradient")
		shadeGradient.Rotation = 90
		shadeGradient.Parent = shade
		local function fitShade()
			local height = surface.AbsoluteSize.Y
			if height <= 0 then
				return
			end
			if not SHADOWS then
				shadeGradient.Transparency = NumberSequence.new(1)
				return
			end
			local start = 1 - math.min(UiKit.BUTTON_LIP, height * 0.2) / height
			shadeGradient.Transparency = steps({
				{ 0, 1 },
				{ start, 1 },
				{ start + 2 / height, UiKit.LIP_TRANSPARENCY },
				{ 1, UiKit.LIP_TRANSPARENCY },
			})
		end
		surface:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitShade)
		fitShade()
		-- The glossy line along the top edge (created after the shade, so it draws above it).
		local lift = Instance.new("Frame")
		lift.Name = "Lift"
		lift.Visible = SHADOWS -- Filip (2026-11-16): the white gloss line on top of buttons reads as a stray underline
		lift.Position = UDim2.fromOffset(radius, 2)
		lift.Size = UDim2.new(1, -radius * 2, 0, 3)
		lift.BackgroundColor3 = Color3.new(1, 1, 1)
		lift.BorderSizePixel = 0
		lift.Parent = surface
		Style.corner(lift, UDim.new(0.5, 0))
	end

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
	addDepth(frame, "panel", UiKit.PANEL_RADIUS, if big then UiKit.PANEL_SHADOW else UiKit.PANEL_SHADOW - 2, true)
	return frame
end

-- One row in a list. It has no shadow of its own on a full-width list: pass `shadow` for a floating one.
function Style.row(list: Instance, name: string, height: number, order: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, 0, 0, height)
	frame.Parent = list
	addDepth(frame, "row", UiKit.ROW_RADIUS, UiKit.ROW_SHADOW)
	return frame
end

-- A scrolling list for rows, with room for their outlines and shadows inside its clipped edge.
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
	padding.PaddingBottom = UDim.new(0, Style.OUTLINE + UiKit.ROW_SHADOW + 1)
	padding.PaddingLeft = UDim.new(0, Style.OUTLINE + 1)
	padding.PaddingRight = UDim.new(0, list.ScrollBarThickness + Style.OUTLINE + 1)
	padding.Parent = list
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, UiKit.ROW_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	return list
end

-- Text over anything gets a dark outline around its letters (2 px; 3 px would fill small letters in).
local function outlineText(label: TextLabel)
	local stroke = Instance.new("UIStroke")
	stroke.Name = "TextOutline"
	stroke.Color = Style.OUTLINE_COLOUR
	stroke.Thickness = UiKit.TEXT_OUTLINE
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = label
	-- The outline fades with the letters: a faded label must not leave its outline behind.
	label:GetPropertyChangedSignal("TextTransparency"):Connect(function()
		stroke.Transparency = label.TextTransparency
	end)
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
	outlineText(label)
	return label
end

-- Makes text with no panel behind it readable over any part of the game. `label` already has the
-- outline from `Style.label`; this keeps older callers working and returns the label.
function Style.overGame(label: TextLabel): TextLabel
	if not label:FindFirstChild("TextOutline") then
		outlineText(label)
	end
	return label
end

-- An icon from the generated set (Config/UiKit ICONS). Empty until the PNGs are uploaded: the image is
-- then blank and `fallback`, if given, is shown as text instead.
function Style.icon(
	parent: Instance,
	name: string,
	icon: string,
	size: UDim2,
	position: UDim2,
	colour: Color3?
): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = name
	image.Size = size
	image.Position = position
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.BackgroundTransparency = 1
	image.Image = (UiKit.ICONS :: { [string]: string })[icon] or ""
	image.ImageColor3 = colour or Color3.new(1, 1, 1)
	image.ScaleType = Enum.ScaleType.Fit
	image.Parent = parent
	Style.graphic(image)
	return image
end

local function hasIcon(icon: string): boolean
	return ((UiKit.ICONS :: { [string]: string })[icon] or "") ~= ""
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
	addDepth(button, chosen, UiKit.BUTTON_RADIUS, if chosen == "well" then 0 else UiKit.BUTTON_SHADOW, false, true)
	button:SetAttribute("Kind", chosen)

	-- The face: an optional lock or icon and the word, centred together as one group (kit-buttons.png: the lock sits
	-- right before BUY). It lives inside the surface, so it sinks with the press.
	local surface = button:FindFirstChild("Surface") :: Frame
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	content.Position = UDim2.new(0.5, 0, 0.5, -1)
	content.Size = UDim2.fromScale(0, 1)
	content.AutomaticSize = Enum.AutomaticSize.X
	content.BackgroundTransparency = 1
	content.ZIndex = 2
	content.Parent = surface
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, 8)
	row.Parent = content
	local label = Style.label(content, "Label", text, UDim2.fromScale(0, 1), UDim2.new())
	label.AutomaticSize = Enum.AutomaticSize.X
	label.TextScaled = false
	label.TextWrapped = false -- a button's word stays on one line (an auto-sized label would wrap to its parent)
	label.TextSize = math.min(UiKit.BUTTON_TEXT, MAX_BUTTON_TEXT)
	label.LayoutOrder = 2
	label.ZIndex = 2
	label.Visible = text ~= ""
	button:GetPropertyChangedSignal("Text"):Connect(function()
		label.Text = button.Text
		label.Visible = button.Text ~= ""
	end)
	button:GetPropertyChangedSignal("TextColor3"):Connect(function()
		label.TextColor3 = button.TextColor3
	end)

	-- It sinks onto its shadow while it's held: the surface and everything on it go down, the shadow stays.
	local function press(down: boolean)
		local offset = if down then UiKit.PRESS else 0
		surface.Position = UDim2.fromOffset(0, offset)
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

	-- The lock of a disabled button, shown by `setKind` (only on a button with a word: a round one keeps its icon).
	if hasIcon("lock") then
		local lock = Style.icon(content, "Lock", "lock", UDim2.fromOffset(24, 24), UDim2.new())
		lock.LayoutOrder = 0
		lock.Visible = chosen == "disabled" and text ~= ""
		lock.ZIndex = 2
	end
	return button
end

-- Puts a kit icon before a button's word (UPGRADE's arrow, HIRE's person, BOOK's star). `icon` nil removes it.
function Style.buttonIcon(button: TextButton, icon: string?, size: number?)
	local content = (button:FindFirstChild("Surface") :: Frame):FindFirstChild("Content") :: Frame
	local old = content:FindFirstChild("Icon")
	if old then
		old:Destroy()
	end
	if icon and hasIcon(icon) then
		local side = size or 26
		local image = Style.icon(content, "Icon", icon, UDim2.fromOffset(side, side), UDim2.new())
		image.LayoutOrder = 1
		image.ZIndex = 2
	end
end

-- The size of a button's word, in design px.
function Style.buttonText(button: TextButton, size: number)
	local label = ((button:FindFirstChild("Surface") :: Frame):FindFirstChild("Content") :: Frame):FindFirstChild(
		"Label"
	) :: TextLabel
	label.TextSize = size
end

-- A round button (settings, tracks, leave): a circle with an icon or a short text.
function Style.roundButton(
	parent: Instance,
	name: string,
	icon: string,
	size: number,
	position: UDim2,
	kind: Kind?
): TextButton
	local button = Style.button(parent, name, "", UDim2.fromOffset(size, size), position, kind or "neutral")
	Style.round(button)
	if hasIcon(icon) then
		-- The generated music note's artwork sits right of its image centre, so it is pulled back to look centred.
		local nudge = if icon == "music" then -3 else 0
		Style.icon(
			button:FindFirstChild("Surface") :: Frame,
			"Icon",
			icon,
			UDim2.fromScale(0.5, 0.5),
			UDim2.new(0.5, nudge, 0.5, 0)
		).ZIndex =
			2
	end
	return button
end

-- The line under a panel's title, up to two lines long, clear of the close button.
function Style.subtitle(panel: Instance, text: string): TextLabel
	local label = Style.label(
		panel,
		"Subtitle",
		text,
		UDim2.new(1, -96, 0, 34),
		UDim2.fromOffset(16, 40),
		Style.MUTED,
		Style.BODY
	)
	label.TextScaled = false
	label.TextSize = UiKit.MIN_TEXT
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	return label
end

-- The title plaque: a pink-orange pill sitting centred on the panel's top edge. Returns the pill.
function Style.title(panel: Instance, text: string, width: number?): Frame
	local plaque = Instance.new("Frame")
	plaque.Name = "Title"
	plaque.AnchorPoint = Vector2.new(0.5, 0.5)
	plaque.Position = UDim2.fromScale(0.5, 0)
	plaque.Size = UDim2.fromOffset(width or 196, UiKit.PLAQUE_HEIGHT)
	plaque.ZIndex = 5
	plaque:SetAttribute("UiOverhang", true)
	plaque.Parent = panel
	addDepth(plaque, "accent", UiKit.PLAQUE_HEIGHT / 2, 4, false, true)
	local label = Style.label(plaque, "Text", text, UDim2.new(1, -24, 1, -8), UDim2.fromOffset(12, 3))
	label.ZIndex = 6
	label.TextScaled = false
	label.TextSize = UiKit.PLAQUE_TEXT
	return plaque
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

-- The panel's red round close button, 64 px, on its top right corner.
function Style.closeButton(panel: Instance): TextButton
	local button = Style.button(
		panel,
		"Close",
		if hasIcon("x") then "" else "X",
		UDim2.fromOffset(UiKit.CLOSE_SIZE, UiKit.CLOSE_SIZE),
		UDim2.new(1, -UiKit.CLOSE_INSET, 0, UiKit.CLOSE_INSET),
		"danger"
	)
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	Style.round(button)
	button.ZIndex = 5
	button:SetAttribute("UiOverhang", true)
	if hasIcon("x") then
		Style.icon(
			button:FindFirstChild("Surface") :: Frame,
			"Icon",
			"x",
			UDim2.fromScale(0.42, 0.42),
			UDim2.fromScale(0.5, 0.5)
		).ZIndex =
			6
	end
	return button
end

-- Repaints a button, e.g. "primary" once the player can afford what it does.
function Style.setKind(button: TextButton, kind: Kind)
	if button:GetAttribute("Kind") ~= kind then
		button:SetAttribute("Kind", kind)
		paint(button:FindFirstChild("Surface") :: Frame, kind)
		local lock = button:FindFirstChild("Lock", true) :: ImageLabel?
		if lock then
			lock.Visible = kind == "disabled" and button.Text ~= ""
		end
	end
end

-- The gamepad selection: a white 5 px ring around the button's outline.
function Style.select(button: GuiObject, on: boolean)
	local ring = button:FindFirstChild("Ring") :: Frame?
	if on and not ring then
		local surface = button:FindFirstChild("Surface") :: Frame
		local corner = surface:FindFirstChildOfClass("UICorner") :: UICorner
		local frame = Instance.new("Frame")
		frame.Name = "Ring"
		frame.Position = UDim2.fromOffset(-Style.OUTLINE, -Style.OUTLINE)
		frame.Size = UDim2.new(1, Style.OUTLINE * 2, 1, Style.OUTLINE * 2)
		frame.BackgroundTransparency = 1
		frame.ZIndex = 0
		frame.Parent = button
		Style.corner(frame, UDim.new(corner.CornerRadius.Scale, corner.CornerRadius.Offset + Style.OUTLINE))
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Thickness = UiKit.SELECT_RING
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = frame
		Style.graphic(frame)
		frame:SetAttribute("UiDecor", true) -- a drawing round the button, 5 px thick on purpose: the UI checker leaves it out
	elseif not on and ring then
		ring:Destroy()
	end
end

-- The outline of a panel, row or button, in another colour. Returns it.
function Style.outline(frame: GuiObject, colour: Color3): UIStroke
	local surface = frame:FindFirstChild("Surface") :: Frame
	local stroke = surface:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = colour
	return stroke
end

-- Gives a button pill or circle corners (half its short side) on the surface, the shadow, the lip and the
-- rim together, so the shadow keeps the exact shape of the surface. The gloss line becomes a short one
-- that stays inside the curve.
local function makePill(frame: GuiObject)
	local surface = frame:FindFirstChild("Surface") :: Frame
	local function half(target: Instance?)
		local corner = if target then target:FindFirstChildOfClass("UICorner") else nil
		if corner then
			corner.CornerRadius = UDim.new(0.5, 0)
		end
	end
	half(surface)
	half(frame:FindFirstChild("Shadow"))
	half(surface:FindFirstChild("Shade"))
	half(surface:FindFirstChild("Rim"))
	half(frame:FindFirstChild("Ring"))
	local lift = surface:FindFirstChild("Lift") :: Frame?
	if lift then
		lift.Position = UDim2.new(0.25, 0, 0, 4)
		lift.Size = UDim2.new(0.5, 0, 0, 3)
	end
end

-- Makes a panel or button a circle (the main button at the decks).
function Style.round(frame: GuiObject)
	makePill(frame)
end

-- A tab: a 60 px pill with an optional icon, pink->orange when selected, dark glass with muted text when not
-- (02-shop-upgrades.png).
function Style.tab(
	parent: Instance,
	name: string,
	text: string,
	size: UDim2,
	position: UDim2,
	icon: string?
): TextButton
	local tab = Style.button(parent, name, string.upper(text), size, position, "neutral")
	Style.buttonText(tab, UiKit.TAB_TEXT)
	if icon then
		Style.buttonIcon(tab, icon, 24)
	end
	Style.setTab(tab, false)
	return tab
end

function Style.setTab(tab: TextButton, selected: boolean)
	local surface = tab:FindFirstChild("Surface") :: Frame
	Style.setKind(tab, if selected then "accent" else "neutral")
	if not selected then
		-- Solid, so the shadow stays behind the pill; the lip comes from "Shade" as on any button.
		local gradient = surface:FindFirstChildOfClass("UIGradient") :: UIGradient
		gradient.Color = ColorSequence.new(UiKit.TAB_OFF, UiKit.PAINT.row.bottom)
		surface.BackgroundTransparency = 0
	end
	tab.TextColor3 = if selected then Style.TEXT else UiKit.TAB_MUTED
	local icon = surface:FindFirstChild("Icon", true) :: ImageLabel?
	if icon then
		icon.ImageColor3 = if selected then Style.TEXT else UiKit.TAB_MUTED
	end
	makePill(tab)
end

-- The price pill: a dark pill with a gold coin and the amount, gold if the player can afford it, soft red
-- if not. Returns the pill and its amount label.
function Style.pricePill(parent: Instance, name: string, text: string, size: UDim2, position: UDim2): (Frame, TextLabel)
	local pill = Instance.new("Frame")
	pill.Name = name
	pill.Size = size
	pill.Position = position
	pill.BackgroundColor3 = UiKit.WELL
	pill.BackgroundTransparency = UiKit.WELL_TRANSPARENCY
	pill.BorderSizePixel = 0
	pill.Parent = parent
	Style.corner(pill, UDim.new(0.5, 0))
	local coin = Style.coin(pill, 36, UDim2.new(0, 28, 0.5, 0))
	coin.Name = "Coin"
	local amount = Style.label(pill, "Amount", text, UDim2.new(1, -62, 1, 0), UDim2.fromOffset(52, 0), Style.GOLD)
	amount.TextScaled = false
	amount.TextSize = 22
	amount.TextXAlignment = Enum.TextXAlignment.Left
	return pill, amount
end

-- Paints a price pill's amount: gold if affordable, soft red if not.
function Style.setAffordable(amount: TextLabel, affordable: boolean)
	amount.TextColor3 = if affordable then Style.GOLD else Style.BAD
end

-- The gold coin: the generated icon, or a drawn disc until it is uploaded. Centred on `position`.
function Style.coin(parent: Instance, size: number, position: UDim2): GuiObject
	if hasIcon("coin") then
		return Style.icon(parent, "Coin", "coin", UDim2.fromOffset(size, size), position)
	end
	local disc = Instance.new("Frame")
	disc.Name = "Coin"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = position
	disc.Size = UDim2.fromOffset(size, size)
	disc.BackgroundColor3 = Style.GOLD
	disc.BorderSizePixel = 0
	disc.Parent = parent
	Style.corner(disc, UDim.new(0.5, 0))
	Style.stroke(disc, UiKit.WARN)
	Style.graphic(disc)
	return disc
end

-- A round badge with an icon on it: the green check of OWNED, the pink headphones of PLAYING, the gold star of MAX.
function Style.disc(
	parent: Instance,
	name: string,
	paintName: string,
	icon: string,
	size: number,
	position: UDim2
): Frame
	local disc = Instance.new("Frame")
	disc.Name = name
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = position
	disc.Size = UDim2.fromOffset(size, size)
	disc.BackgroundColor3 = Color3.new(1, 1, 1)
	disc.BorderSizePixel = 0
	disc.Parent = parent
	Style.corner(disc, UDim.new(0.5, 0))
	Style.stroke(disc, Style.OUTLINE_COLOUR)
	local gradient = Instance.new("UIGradient")
	local colours = UiKit.PAINT[paintName]
	gradient.Color = ColorSequence.new(colours.top, colours.bottom)
	gradient.Rotation = 90
	gradient.Parent = disc
	Style.graphic(disc)
	if hasIcon(icon) then
		Style.icon(disc, "Icon", icon, UDim2.fromScale(0.58, 0.58), UDim2.fromScale(0.5, 0.5)).ZIndex = 2
	end
	return disc
end

-- What a list row is, and the price pill and button that go with it.
export type RowState = "afford" | "cant" | "owned"

export type ListRow = {
	row: Frame,
	thumb: Frame,
	title: TextLabel,
	detail: TextLabel,
	price: Frame,
	amount: TextLabel,
	buy: TextButton,
	owned: Frame,
	ownedDisc: Frame,
	ownedText: TextLabel,
}

-- Paints a row's thumbnail tile (or a disc) with one of the kit's paints (UiKit.PAINT).
function Style.tile(thumb: Frame, paintName: string)
	local gradient = thumb:FindFirstChildOfClass("UIGradient") :: UIGradient
	local colours = UiKit.PAINT[paintName] or UiKit.PAINT.main
	gradient.Color = ColorSequence.new(colours.top, colours.bottom)
	gradient.Rotation = if UiKit.HORIZONTAL[paintName] then 0 else 90
end

-- A shop-like row (kit-list-rows.png, 02-shop-upgrades.png): a 76 px gradient tile with an icon, the name and a
-- detail line, then on the right the price pill and a BUY button, or the green check and OWNED. The tile's paint
-- comes from UiKit.TILE_PAINTS in turn, by `order`, unless `paint` names one.
function Style.listRow(
	list: Instance,
	name: string,
	order: number,
	title: string,
	detail: string,
	icon: string?,
	tilePaint: string?
): ListRow
	local row = Style.row(list, name, UiKit.ROW_HEIGHT, order)

	local thumb = Instance.new("Frame")
	thumb.Name = "Thumb"
	thumb.AnchorPoint = Vector2.new(0, 0.5)
	thumb.Position = UDim2.new(0, 16, 0.5, 0)
	thumb.Size = UDim2.fromOffset(UiKit.THUMB, UiKit.THUMB)
	thumb.BackgroundColor3 = Color3.new(1, 1, 1)
	thumb.BorderSizePixel = 0
	thumb.Parent = row
	Style.corner(thumb, UDim.new(0, UiKit.THUMB_RADIUS))
	Style.stroke(thumb, Style.OUTLINE_COLOUR)
	local tile = Instance.new("UIGradient")
	tile.Parent = thumb
	Style.tile(thumb, tilePaint or UiKit.TILE_PAINTS[(order - 1) % #UiKit.TILE_PAINTS + 1])
	if icon and hasIcon(icon) then
		Style.icon(thumb, "Icon", icon, UDim2.fromScale(0.55, 0.55), UDim2.fromScale(0.5, 0.5))
	end

	-- The texts take what the price pill and the button leave.
	local right = UiKit.ROW_RIGHT + UiKit.ROW_BUTTON_WIDTH + UiKit.PRICE_GAP + UiKit.PRICE_WIDTH + 12
	local textLeft = UiKit.ROW_TEXT_LEFT
	local nameLabel = Style.label(
		row,
		"Title",
		title,
		UDim2.new(1, -(textLeft + right), 0, 30),
		UDim2.new(0, textLeft, 0.5, -30),
		Style.TEXT,
		Style.BODY_BOLD
	)
	nameLabel.TextScaled = false
	nameLabel.TextSize = UiKit.ROW_TITLE_SIZE
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	local info = Style.label(
		row,
		"Detail",
		detail,
		UDim2.new(1, -(textLeft + right), 0, 24),
		UDim2.new(0, textLeft, 0.5, 4),
		Style.MUTED,
		Style.BODY
	)
	info.TextScaled = false
	info.TextSize = UiKit.DETAIL_SIZE
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextTruncate = Enum.TextTruncate.AtEnd
	local infoOutline = info:FindFirstChild("TextOutline")
	if infoOutline then
		infoOutline:Destroy() -- small muted letters on a dark row read cleaner without (02-shop-upgrades.png)
	end

	local buy = Style.button(
		row,
		"Buy",
		"BUY",
		UDim2.fromOffset(UiKit.ROW_BUTTON_WIDTH, UiKit.BUTTON_HEIGHT),
		UDim2.new(1, -UiKit.ROW_RIGHT, 0.5, 0),
		"primary"
	)
	buy.AnchorPoint = Vector2.new(1, 0.5)
	local price, amount = Style.pricePill(
		row,
		"Price",
		"",
		UDim2.fromOffset(UiKit.PRICE_WIDTH, UiKit.PRICE_HEIGHT),
		UDim2.new(1, -(UiKit.ROW_RIGHT + UiKit.ROW_BUTTON_WIDTH + UiKit.PRICE_GAP), 0.5, 0)
	)
	price.AnchorPoint = Vector2.new(1, 0.5)
	-- OWNED: a green check disc and the word, right-aligned where the button was.
	local owned = Instance.new("Frame")
	owned.Name = "Owned"
	owned.AnchorPoint = Vector2.new(1, 0.5)
	owned.Position = UDim2.new(1, -UiKit.ROW_RIGHT - 16, 0.5, 0)
	owned.Size = UDim2.fromOffset(220, 52)
	owned.BackgroundTransparency = 1
	owned.Visible = false
	owned.Parent = row
	local ownedText = Style.label(owned, "Text", "OWNED", UDim2.new(1, -60, 1, 0), UDim2.fromOffset(60, 0), Style.GOOD)
	ownedText.TextScaled = false
	ownedText.TextSize = 26
	ownedText.TextXAlignment = Enum.TextXAlignment.Right
	local ownedDisc = Style.disc(owned, "Check", "buy", "check", 48, UDim2.new(1, -150, 0.5, 0))
	-- The disc sits right before the word, whatever its length.
	local function hug()
		ownedDisc.Position = UDim2.new(1, -(ownedText.TextBounds.X / Style.scale() + 34), 0.5, 0)
	end
	ownedText:GetPropertyChangedSignal("TextBounds"):Connect(hug)
	hug()

	return {
		row = row,
		thumb = thumb,
		title = nameLabel,
		detail = info,
		price = price,
		amount = amount,
		buy = buy,
		owned = owned,
		ownedDisc = ownedDisc,
		ownedText = ownedText,
	}
end

-- Gives a row's button another width (HIRE, UPGRADE, BOOK, RESTING) and moves the price pill and the texts' right
-- edge with it, so they never meet.
function Style.rowButtonWidth(parts: ListRow, width: number)
	parts.buy.Size = UDim2.fromOffset(width, UiKit.BUTTON_HEIGHT)
	parts.price.Position = UDim2.new(1, -(UiKit.ROW_RIGHT + width + UiKit.PRICE_GAP), 0.5, 0)
	local right = UiKit.ROW_RIGHT + width + UiKit.PRICE_GAP + UiKit.PRICE_WIDTH + 12
	parts.title.Size = UDim2.new(1, -(UiKit.ROW_TEXT_LEFT + right), 0, 30)
	parts.detail.Size = UDim2.new(1, -(UiKit.ROW_TEXT_LEFT + right), 0, 24)
end

-- Sets a list row to "afford" (gold price, green BUY), "cant" (red price, grey locked BUY) or "owned".
function Style.setRowState(parts: ListRow, state: RowState)
	parts.owned.Visible = state == "owned"
	parts.price.Visible = state ~= "owned"
	parts.buy.Visible = state ~= "owned"
	Style.setAffordable(parts.amount, state == "afford")
	Style.setKind(parts.buy, if state == "afford" then "primary" else "disabled")
end

-- Changes what a row's OWNED corner says: the word, its colour, and the disc's paint and icon (PLAYING, MAX).
function Style.setOwnedLook(parts: ListRow, text: string, colour: Color3, paintName: string, icon: string)
	parts.ownedText.Text = text
	parts.ownedText.TextColor3 = colour
	Style.tile(parts.ownedDisc, paintName)
	local image = parts.ownedDisc:FindFirstChild("Icon") :: ImageLabel?
	if image then
		image.Image = (UiKit.ICONS :: { [string]: string })[icon] or ""
	end
end

-- The money counter (01-hud.png): a big coin overlapping a slim dark pill with the cash and the income under it.
-- Returns the frame and its two labels. The pill hugs the cash.
function Style.moneyCounter(parent: Instance, name: string): (Frame, TextLabel, TextLabel)
	local coinSize = UiKit.COIN_SIZE
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.Size = UDim2.fromOffset(272, coinSize)
	holder.BackgroundTransparency = 1
	Style.graphic(holder)
	holder.Parent = parent
	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.AnchorPoint = Vector2.new(0, 0.5)
	pill.Position = UDim2.new(0, coinSize / 2, 0.5, 0)
	pill.Size = UDim2.new(1, -coinSize / 2, 0, 72)
	pill.BackgroundColor3 = UiKit.WELL
	pill.BackgroundTransparency = UiKit.WELL_TRANSPARENCY
	pill.BorderSizePixel = 0
	pill.Parent = holder
	Style.corner(pill, UDim.new(0.5, 0))
	Style.coin(holder, coinSize, UDim2.fromOffset(coinSize / 2, coinSize / 2)).ZIndex = 2
	local textLeft = coinSize + 12
	local cash = Style.label(
		holder,
		"Cash",
		"$0",
		UDim2.fromOffset(400, 36), -- wide: the pill hugs the text, the label must not cut it
		UDim2.new(0, textLeft, 0.5, -26),
		Style.GOLD
	)
	cash.TextScaled = false
	cash.TextSize = UiKit.MONEY_SIZE
	cash.TextXAlignment = Enum.TextXAlignment.Left
	local income = Style.label(
		holder,
		"Income",
		"",
		UDim2.fromOffset(400, 20),
		UDim2.new(0, textLeft + 2, 0.5, 8),
		Style.GOOD,
		Style.BODY_BOLD
	)
	income.TextScaled = false
	income.TextSize = UiKit.INCOME_SIZE
	income.TextXAlignment = Enum.TextXAlignment.Left
	-- The pill ends a little after the longer of the two lines.
	local function hug()
		-- TextBounds is in real screen px; the canvas works in design px.
		local width = math.max(cash.TextBounds.X, income.TextBounds.X) / Style.scale()
		holder.Size = UDim2.fromOffset(textLeft + math.max(width, 60) + 26, coinSize)
	end
	cash:GetPropertyChangedSignal("TextBounds"):Connect(hug)
	income:GetPropertyChangedSignal("TextBounds"):Connect(hug)
	hug()
	return holder, cash, income
end

-- A floor badge: a rounded hexagon (three rotated rounded rectangles, outlined by a bigger dark set under
-- them) with the floor number, in `paint` (red on the HUD, purple for the next floor). Returns the badge and its
-- number.
function Style.floorBadge(
	parent: Instance,
	name: string,
	text: string,
	size: number,
	badgePaint: string?
): (Frame, TextLabel)
	local badge = Instance.new("Frame")
	badge.Name = name
	badge.Size = UDim2.fromOffset(size, size)
	badge.BackgroundTransparency = 1
	badge.Parent = parent
	Style.graphic(badge)
	local colours = UiKit.PAINT[badgePaint or "cancel"]
	local across = size * 0.5 -- the hexagon's side
	local function layer(grow: number, colour: Color3?, z: number)
		for index, rotation in { 0, 60, 120 } do
			local part = Instance.new("Frame")
			part.Name = "Hex" .. index
			part.AnchorPoint = Vector2.new(0.5, 0.5)
			part.Position = UDim2.fromScale(0.5, 0.5)
			part.Size = UDim2.fromOffset(across * 0.9 + grow, across * 1.55 + grow)
			part.Rotation = rotation
			part.BackgroundColor3 = colour or Color3.new(1, 1, 1)
			part.BorderSizePixel = 0
			part.ZIndex = z
			part.Parent = badge
			Style.corner(part, UDim.new(0, size * 0.12))
			if not colour then
				-- One vertical gradient over the whole hexagon: each rotated piece turns its gradient back.
				local gradient = Instance.new("UIGradient")
				gradient.Color = ColorSequence.new(colours.top, colours.bottom)
				gradient.Rotation = 90 - rotation
				gradient.Parent = part
			end
		end
	end
	layer(Style.OUTLINE * 2, Style.OUTLINE_COLOUR, 1)
	layer(0, nil, 2)
	local number = Style.label(badge, "Number", text, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.25, 0.25))
	number.ZIndex = 3
	return badge, number
end

-- A toast (01-hud.png, top right): a glass panel with a green check disc, a bold line and a detail line. Returns the
-- panel and its two labels; the caller shows and hides it.
function Style.toast(parent: Instance, name: string, title: string, detail: string): (Frame, TextLabel, TextLabel)
	local toast = Style.panel(parent, name, UDim2.fromOffset(564, 96), UDim2.new(), nil, false)
	Style.disc(toast, "Check", "buy", "check", 60, UDim2.fromOffset(50, 48))
	local line = Style.label(toast, "Title", title, UDim2.new(1, -112, 0, 30), UDim2.fromOffset(96, 17), Style.GOOD)
	line.TextScaled = false
	line.TextSize = UiKit.TITLE_SIZE
	line.TextXAlignment = Enum.TextXAlignment.Left
	local info = Style.label(
		toast,
		"Detail",
		detail,
		UDim2.new(1, -112, 0, 24),
		UDim2.fromOffset(96, 50),
		Style.TEXT,
		Style.BODY
	)
	info.TextScaled = false
	info.TextSize = UiKit.DETAIL_SIZE
	info.TextXAlignment = Enum.TextXAlignment.Left
	return toast, line, info
end

-- A progress bar of segments (the hype meter, the drop countdown, the floor's progress). `set(fraction)` lights the
-- first part of them: in the flat `colour`, or in the kit gradient `paint`.
function Style.progressBar(
	parent: Instance,
	name: string,
	segments: number,
	size: UDim2,
	position: UDim2,
	colour: Color3?,
	litPaint: string?
): (Frame, (fraction: number) -> ())
	local bar = Instance.new("Frame")
	bar.Name = name
	bar.Size = size
	bar.Position = position
	bar.BackgroundTransparency = 1
	bar.Parent = parent
	Style.graphic(bar)
	local gap = 6
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder -- by name "Segment10" would come before "Segment2"
	layout.Padding = UDim.new(0, gap)
	layout.Parent = bar
	local cells: { Frame } = {}
	local gradients: { UIGradient } = {}
	for index = 1, segments do
		local cell = Instance.new("Frame")
		cell.Name = "Segment" .. index
		cell.LayoutOrder = index
		cell.Size = UDim2.new(1 / segments, -gap * (segments - 1) / segments, 1, 0)
		cell.BackgroundColor3 = UiKit.WELL
		cell.BackgroundTransparency = UiKit.WELL_TRANSPARENCY
		cell.BorderSizePixel = 0
		cell.Parent = bar
		Style.corner(cell, UDim.new(0, 8))
		if litPaint then
			local gradient = Instance.new("UIGradient")
			gradient.Color = ColorSequence.new(UiKit.PAINT[litPaint].top, UiKit.PAINT[litPaint].bottom)
			gradient.Rotation = 90
			gradient.Enabled = false
			gradient.Parent = cell
			gradients[index] = gradient
		end
		cells[index] = cell
	end
	local lit = colour or UiKit.PAINT.main.top
	local function set(fraction: number)
		local count = math.floor(math.clamp(fraction, 0, 1) * segments + 0.5)
		for index, cell in cells do
			local on = index <= count
			local gradient = gradients[index]
			if gradient then
				gradient.Enabled = on
				cell.BackgroundColor3 = if on then Color3.new(1, 1, 1) else UiKit.WELL
			else
				cell.BackgroundColor3 = if on then lit else UiKit.WELL
			end
			cell.BackgroundTransparency = if on then 0 else UiKit.WELL_TRANSPARENCY
		end
	end
	set(0)
	return bar, set
end

-- A slider (07-settings.png): a thin dark track, a pink->orange fill and a big white knob. `set(fraction)` moves
-- it; dragging is the caller's. Returns the track, the knob and `set`.
function Style.slider(
	parent: Instance,
	name: string,
	size: UDim2,
	position: UDim2
): (Frame, Frame, (fraction: number) -> ())
	local track = Instance.new("Frame")
	track.Name = name
	track.Size = size
	track.Position = position
	track.BackgroundColor3 = UiKit.WELL
	track.BackgroundTransparency = UiKit.WELL_TRANSPARENCY
	track.BorderSizePixel = 0
	track.Parent = parent
	Style.corner(track, UDim.new(0.5, 0))
	Style.stroke(track, Style.OUTLINE_COLOUR)
	Style.graphic(track)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = track
	Style.corner(fill, UDim.new(0.5, 0))
	local fillGradient = Instance.new("UIGradient")
	fillGradient.Color = ColorSequence.new(UiKit.PAINT.main.top, UiKit.PAINT.main.bottom)
	fillGradient.Parent = fill
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.fromScale(0, 0.5)
	knob.Size = UDim2.fromOffset(60, 60)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.BorderSizePixel = 0
	knob.ZIndex = 2
	knob.Parent = track
	Style.corner(knob, UDim.new(0.5, 0))
	Style.stroke(knob, Style.OUTLINE_COLOUR)
	local knobShade = Instance.new("UIGradient")
	knobShade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(214, 212, 240))
	knobShade.Rotation = 90
	knobShade.Parent = knob
	local function set(fraction: number)
		local clamped = math.clamp(fraction, 0, 1)
		fill.Size = UDim2.fromScale(clamped, 1)
		knob.Position = UDim2.fromScale(clamped, 0.5)
	end
	set(0)
	return track, knob, set
end

-- A segmented switch (07-settings.png): a dark pill holding `labels` as options, the selected one a pink->orange
-- pill inside it, the others plain muted words. Returns the holder, the option buttons and `select(index)`.
function Style.segmented(
	parent: Instance,
	name: string,
	labels: { string },
	size: UDim2,
	position: UDim2
): (Frame, { TextButton }, (index: number) -> ())
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.Size = size
	holder.Position = position
	holder.BackgroundColor3 = UiKit.WELL
	holder.BackgroundTransparency = UiKit.WELL_TRANSPARENCY
	holder.BorderSizePixel = 0
	holder.Parent = parent
	Style.corner(holder, UDim.new(0.5, 0))
	Style.stroke(holder, Style.OUTLINE_COLOUR)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.Parent = holder
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = holder
	local options: { TextButton } = {}
	for index, text in labels do
		local option = Style.button(
			holder,
			"Option" .. index,
			string.upper(text),
			UDim2.new(1 / #labels, -4 * (#labels - 1) / #labels, 1, 0),
			UDim2.new(),
			"accent"
		)
		Style.buttonText(option, UiKit.TAB_TEXT)
		makePill(option)
		option.LayoutOrder = index
		options[index] = option
	end
	local function choose(index: number)
		for slot, option in options do
			local on = slot == index
			local surface = option:FindFirstChild("Surface") :: Frame
			surface.BackgroundTransparency = if on then 0 else 1
			local stroke = surface:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Enabled = on
			end
			option.TextColor3 = if on then Style.TEXT else UiKit.TAB_MUTED
		end
	end
	choose(1)
	return holder, options, choose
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
	portrait.BackgroundColor3 = Color3.new(1, 1, 1)
	portrait.BorderSizePixel = 0
	portrait.Parent = parent
	Style.corner(portrait, UDim.new(0.5, 0))
	Style.stroke(portrait, Style.OUTLINE_COLOUR)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(colour, colour:Lerp(Color3.new(0, 0, 0), 0.25))
	gradient.Rotation = 90
	gradient.Parent = portrait
	local label =
		Style.label(portrait, "Initial", initial, UDim2.fromScale(0.6, 0.6), UDim2.fromScale(0.2, 0.2), Style.TEXT)
	return portrait, label
end

return Style
