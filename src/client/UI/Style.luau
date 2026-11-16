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
	layout.Padding = UDim.new(0, UiKit.ROW_SHADOW + 6)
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

	local label = Style.label(button, "Label", text, UDim2.new(1, -16, 1, -14), UDim2.fromOffset(8, 5))
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = MAX_BUTTON_TEXT
	limit.Parent = label
	button:GetPropertyChangedSignal("Text"):Connect(function()
		label.Text = button.Text
	end)
	button:GetPropertyChangedSignal("TextColor3"):Connect(function()
		label.TextColor3 = button.TextColor3
	end)

	-- It sinks onto its shadow while it's held: the surface and the text go down, the shadow stays.
	local surface = button:FindFirstChild("Surface") :: Frame
	local function press(down: boolean)
		local offset = if down then UiKit.PRESS else 0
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

	-- The lock of a disabled button, shown by `setKind`.
	if hasIcon("lock") then
		local lock = Style.icon(label, "Lock", "lock", UDim2.fromOffset(22, 22), UDim2.new(0, 12, 0.5, 0))
		lock.Visible = chosen == "disabled"
		lock.ZIndex = 2
	end
	return button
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
	plaque.Size = UDim2.fromOffset(width or 220, UiKit.PLAQUE_HEIGHT)
	plaque.ZIndex = 5
	plaque:SetAttribute("UiOverhang", true)
	plaque.Parent = panel
	addDepth(plaque, "accent", UiKit.PLAQUE_HEIGHT / 2, 4, false, true)
	local label = Style.label(plaque, "Text", text, UDim2.new(1, -32, 1, -16), UDim2.fromOffset(16, 6))
	label.ZIndex = 6
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = UiKit.TITLE_SIZE + 4
	limit.Parent = label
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
		UDim2.new(1, -UiKit.CLOSE_SIZE + 16, 0, -16),
		"danger"
	)
	Style.round(button)
	button.ZIndex = 5
	button:SetAttribute("UiOverhang", true)
	if hasIcon("x") then
		Style.icon(
			button:FindFirstChild("Surface") :: Frame,
			"Icon",
			"x",
			UDim2.fromScale(0.5, 0.5),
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
			lock.Visible = kind == "disabled"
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

-- A tab: a 56 px pill, pink->orange when selected, dark glass with muted text when not.
function Style.tab(parent: Instance, name: string, text: string, size: UDim2, position: UDim2): TextButton
	local tab = Style.button(parent, name, text, size, position, "neutral")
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
	local coin = Style.coin(pill, 24, UDim2.new(0, 18, 0.5, 0))
	coin.Name = "Coin"
	local amount = Style.label(pill, "Amount", text, UDim2.new(1, -46, 1, -10), UDim2.fromOffset(38, 5), Style.GOLD)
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
}

-- A shop-like row: an 80 px gradient thumbnail tile, name and detail, the price pill and a BUY button, or
-- the green check and OWNED. `height` is at least the tile plus margins.
function Style.listRow(
	list: Instance,
	name: string,
	order: number,
	title: string,
	detail: string,
	icon: string?
): ListRow
	local height = UiKit.THUMB + 24
	local row = Style.row(list, name, height, order)

	local thumb = Instance.new("Frame")
	thumb.Name = "Thumb"
	thumb.Position = UDim2.fromOffset(12, 12)
	thumb.Size = UDim2.fromOffset(UiKit.THUMB, UiKit.THUMB)
	thumb.BackgroundColor3 = Color3.new(1, 1, 1)
	thumb.BorderSizePixel = 0
	thumb.Parent = row
	Style.corner(thumb, UDim.new(0, 16))
	Style.stroke(thumb, Style.OUTLINE_COLOUR)
	local tile = Instance.new("UIGradient")
	tile.Color = ColorSequence.new(UiKit.PLAQUE.top, UiKit.PLAQUE.bottom)
	tile.Rotation = 0
	tile.Parent = thumb
	if icon and hasIcon(icon) then
		Style.icon(thumb, "Icon", icon, UDim2.fromScale(0.6, 0.6), UDim2.fromScale(0.5, 0.5))
	end

	local textLeft = UiKit.THUMB + 28
	local nameLabel =
		Style.label(row, "Title", title, UDim2.new(0.45, -textLeft, 0, 30), UDim2.fromOffset(textLeft, 12), Style.TEXT)
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = UiKit.TITLE_SIZE
	limit.Parent = nameLabel
	local info = Style.label(
		row,
		"Detail",
		detail,
		UDim2.new(0.45, -textLeft, 0, 32),
		UDim2.fromOffset(textLeft, 46),
		Style.MUTED,
		Style.BODY
	)
	info.TextScaled = false
	info.TextSize = UiKit.DETAIL_SIZE
	info.TextWrapped = true
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextYAlignment = Enum.TextYAlignment.Top

	local buy = Style.button(row, "Buy", "BUY", UDim2.fromOffset(112, 56), UDim2.new(1, -124, 0.5, -28), "primary")
	local price, amount = Style.pricePill(row, "Price", "", UDim2.fromOffset(120, 40), UDim2.new(1, -256, 0.5, -20))
	local owned = Instance.new("Frame")
	owned.Name = "Owned"
	owned.Position = UDim2.new(1, -150, 0.5, -20)
	owned.Size = UDim2.fromOffset(138, 40)
	owned.BackgroundTransparency = 1
	owned.Visible = false
	owned.Parent = row
	local checkDisc = Style.coin(owned, 36, UDim2.fromOffset(18, 20)) -- repainted green below
	if checkDisc:IsA("Frame") then
		checkDisc.BackgroundColor3 = UiKit.PAINT.buy.bottom
		local stroke = checkDisc:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = Style.OUTLINE_COLOUR
		end
	end
	if hasIcon("check") then
		Style.icon(owned, "Check", "check", UDim2.fromOffset(22, 22), UDim2.fromOffset(18, 20))
	end
	local ownedText = Style.label(owned, "Text", "OWNED", UDim2.new(1, -44, 1, 0), UDim2.fromOffset(44, 0), Style.GOOD)
	ownedText.TextXAlignment = Enum.TextXAlignment.Left

	return {
		row = row,
		thumb = thumb,
		title = nameLabel,
		detail = info,
		price = price,
		amount = amount,
		buy = buy,
		owned = owned,
	}
end

-- Sets a list row to "afford" (gold price, green BUY), "cant" (red price, grey locked BUY) or "owned".
function Style.setRowState(parts: ListRow, state: RowState)
	parts.owned.Visible = state == "owned"
	parts.price.Visible = state ~= "owned"
	parts.buy.Visible = state ~= "owned"
	Style.setAffordable(parts.amount, state == "afford")
	Style.setKind(parts.buy, if state == "afford" then "primary" else "disabled")
end

-- The money counter: a big coin overlapping a slim dark pill with the amount and the income. Returns the
-- frame and its two labels.
function Style.moneyCounter(parent: Instance, name: string): (Frame, TextLabel, TextLabel)
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.Size = UDim2.fromOffset(300, UiKit.COIN_SIZE)
	holder.BackgroundTransparency = 1
	Style.graphic(holder)
	holder.Parent = parent
	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.Position = UDim2.fromOffset(UiKit.COIN_SIZE / 2, 14)
	pill.Size = UDim2.new(1, -UiKit.COIN_SIZE / 2, 0, 60)
	pill.BackgroundColor3 = UiKit.WELL
	pill.BackgroundTransparency = UiKit.WELL_TRANSPARENCY
	pill.BorderSizePixel = 0
	pill.Parent = holder
	Style.corner(pill, UDim.new(0.5, 0))
	Style.coin(holder, UiKit.COIN_SIZE, UDim2.fromOffset(UiKit.COIN_SIZE / 2, UiKit.COIN_SIZE / 2)).ZIndex = 2
	local cash = Style.label(
		holder,
		"Cash",
		"$0",
		UDim2.new(1, -UiKit.COIN_SIZE - 12, 0, 36),
		UDim2.fromOffset(UiKit.COIN_SIZE + 4, 16),
		Style.GOLD
	)
	cash.TextXAlignment = Enum.TextXAlignment.Left
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = UiKit.MONEY_SIZE
	limit.Parent = cash
	local income = Style.label(
		holder,
		"Income",
		"",
		UDim2.new(1, -UiKit.COIN_SIZE - 12, 0, 20),
		UDim2.fromOffset(UiKit.COIN_SIZE + 4, 50),
		Style.GOOD,
		Style.BODY
	)
	income.TextScaled = false
	income.TextSize = UiKit.DETAIL_SIZE
	income.TextXAlignment = Enum.TextXAlignment.Left
	return holder, cash, income
end

-- A floor badge: a rounded hexagon (three rotated rounded rectangles, outlined by a bigger dark set under
-- them) with the floor number. Returns the badge and its number.
function Style.floorBadge(parent: Instance, name: string, text: string, size: number): (Frame, TextLabel)
	local badge = Instance.new("Frame")
	badge.Name = name
	badge.Size = UDim2.fromOffset(size, size)
	badge.BackgroundTransparency = 1
	badge.Parent = parent
	Style.graphic(badge)
	local across = size * 0.5 -- the hexagon's side
	local function layer(grow: number, colour: Color3, z: number)
		for index, rotation in { 0, 60, 120 } do
			local part = Instance.new("Frame")
			part.Name = "Hex" .. index
			part.AnchorPoint = Vector2.new(0.5, 0.5)
			part.Position = UDim2.fromScale(0.5, 0.5)
			part.Size = UDim2.fromOffset(across * 0.9 + grow, across * 1.55 + grow)
			part.Rotation = rotation
			part.BackgroundColor3 = colour
			part.BorderSizePixel = 0
			part.ZIndex = z
			part.Parent = badge
			Style.corner(part, UDim.new(0, size * 0.12))
		end
	end
	layer(Style.OUTLINE * 2, Style.OUTLINE_COLOUR, 1)
	layer(0, UiKit.PAINT.cancel.bottom, 2)
	local number = Style.label(badge, "Number", text, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.25, 0.25))
	number.ZIndex = 3
	return badge, number
end

-- A toast: a short glass panel with a green check disc, a bold line and a detail line. Returns the panel and
-- its two labels; the caller shows and hides it.
function Style.toast(parent: Instance, name: string, title: string, detail: string): (Frame, TextLabel, TextLabel)
	local toast = Style.panel(parent, name, UDim2.fromOffset(320, 72), UDim2.new(), nil, false)
	local disc = Style.coin(toast, 40, UDim2.fromOffset(34, 36))
	if disc:IsA("Frame") then
		disc.BackgroundColor3 = UiKit.PAINT.buy.bottom
	end
	if hasIcon("check") then
		Style.icon(toast, "Check", "check", UDim2.fromOffset(24, 24), UDim2.fromOffset(34, 36))
	end
	local line = Style.label(toast, "Title", title, UDim2.new(1, -84, 0, 26), UDim2.fromOffset(64, 10), Style.GOOD)
	line.TextXAlignment = Enum.TextXAlignment.Left
	local info = Style.label(
		toast,
		"Detail",
		detail,
		UDim2.new(1, -84, 0, 22),
		UDim2.fromOffset(64, 38),
		Style.MUTED,
		Style.BODY
	)
	info.TextScaled = false
	info.TextSize = UiKit.MIN_TEXT
	info.TextXAlignment = Enum.TextXAlignment.Left
	return toast, line, info
end

-- A progress bar of segments (the hype meter, the drop countdown). `set(fraction)` lights the first part
-- of them.
function Style.progressBar(
	parent: Instance,
	name: string,
	segments: number,
	size: UDim2,
	position: UDim2,
	colour: Color3?
): (Frame, (fraction: number) -> ())
	local bar = Instance.new("Frame")
	bar.Name = name
	bar.Size = size
	bar.Position = position
	bar.BackgroundTransparency = 1
	bar.Parent = parent
	Style.graphic(bar)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 4)
	layout.Parent = bar
	local cells: { Frame } = {}
	for index = 1, segments do
		local cell = Instance.new("Frame")
		cell.Name = "Segment" .. index
		cell.Size = UDim2.new(1 / segments, -4 * (segments - 1) / segments, 1, 0)
		cell.BackgroundColor3 = UiKit.WELL
		cell.BackgroundTransparency = UiKit.WELL_TRANSPARENCY
		cell.BorderSizePixel = 0
		cell.Parent = bar
		Style.corner(cell, UDim.new(0.5, 0))
		cells[index] = cell
	end
	local lit = colour or UiKit.PAINT.main.top
	local function set(fraction: number)
		local count = math.floor(math.clamp(fraction, 0, 1) * segments + 0.5)
		for index, cell in cells do
			cell.BackgroundColor3 = if index <= count then lit else UiKit.WELL
			cell.BackgroundTransparency = if index <= count then 0 else UiKit.WELL_TRANSPARENCY
		end
	end
	set(0)
	return bar, set
end

-- A slider: a dark track, a green fill and a round knob. `set(fraction)` moves it; dragging is the caller's.
-- Returns the track, the knob and `set`.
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
	fillGradient.Color = ColorSequence.new(UiKit.PAINT.buy.top, UiKit.PAINT.buy.bottom)
	fillGradient.Rotation = 90
	fillGradient.Parent = fill
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.fromScale(0, 0.5)
	knob.Size = UDim2.fromOffset(32, 32)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.BorderSizePixel = 0
	knob.ZIndex = 2
	knob.Parent = track
	Style.corner(knob, UDim.new(0.5, 0))
	Style.stroke(knob, Style.OUTLINE_COLOUR)
	local function set(fraction: number)
		local clamped = math.clamp(fraction, 0, 1)
		fill.Size = UDim2.fromScale(clamped, 1)
		knob.Position = UDim2.fromScale(clamped, 0.5)
	end
	set(0)
	return track, knob, set
end

-- A segmented switch: dark glass pill with `labels` as options, the selected one pink->orange. Returns the
-- holder, the option buttons and `select(index)`.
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
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.Parent = holder
	local options: { TextButton } = {}
	for index, text in labels do
		local option = Style.tab(
			holder,
			"Option" .. index,
			text,
			UDim2.new(1 / #labels, -8 * (#labels - 1) / #labels, 1, -UiKit.BUTTON_SHADOW),
			UDim2.new()
		)
		option.LayoutOrder = index
		options[index] = option
	end
	local function choose(index: number)
		for slot, option in options do
			Style.setTab(option, slot == index)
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
