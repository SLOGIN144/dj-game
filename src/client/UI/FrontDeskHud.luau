--!strict
-- The FRONT DESK panel (docs/superpowers/specs/2026-11-16-front-desk-design.md, look v2 in
-- docs/superpowers/specs/2026-11-17-front-desk-hud-v2.md): a small panel floating beside the owner's front desk
-- (World/FrontDesk) while they stand near it, in UI Kit v2's look. It draws the desk's two prompts, which are Style
-- Custom so Roblox draws nothing, as two DJ-board-like rows: "Let in" with the queue under it [E], and "Collect"
-- with the jar's amount in gold [F]. A row whose prompt can't be used right now (nobody queuing, an empty jar)
-- turns into a dark well but stays, so the panel keeps its shape; a full register turns the collect row
-- pink-orange with a FULL tag. A third row, Guests, is a plain button (tap, click, G, or Select on a gamepad): it shows
-- how many guests are inside and opens the guest list (UI/GuestList). Only the owner sees it; visitors see the desk and
-- the jar.
--
-- This client also switches the prompts on and off from the plot's "Queue" and "Register" attributes (the owner's
-- local copy; the server checks every trigger anyway). Keys and gamepad buttons are the prompts' own; on a touch
-- screen, or with the mouse, the rows are buttons that hold the prompt (`InputHoldBegin` / `InputHoldEnd`).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local GuestList = require(script.Parent.GuestList)
local OwnPlot = require(script.Parent.Parent.Controllers.OwnPlot)
local Style = require(script.Parent.Style)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)

local FrontDeskHud = {}

-- The canvas at scale 1, in px. The plaque overhangs the panel's top edge by half its height.
local WIDTH = 248
local HEIGHT = 222 -- the plaque's half, three rows of 50 and their gaps (the third row, "Guests", opens the guest list)
local PLAQUE_HEIGHT = 36
local PLAQUE_WIDTH = 176
local PANEL_TOP = PLAQUE_HEIGHT / 2
local PAD = 10
local ROW_HEIGHT = 50
local ROW_GAP = 8
local FIRST_ROW = 26 -- below the plaque's lower half
local TILE = 34
local TEXT_LEFT = 8 + TILE + 8
local CHIP = 30
local CHIP_SPACE = CHIP + 14 -- the chip and its gaps, at the row's right end
local TAG_WIDTH = 42
local TAG_HEIGHT = 20
local ACTION_SIZE = 20
local GUESTS_PAD = Enum.KeyCode.ButtonSelect -- the gamepad button that opens the guest list (X and Y are Let in and Collect)
local DETAIL_SIZE = UiKit.MIN_TEXT -- 16 px, 12 px at the smallest scale
local CHECK_EVERY = 0.1 -- seconds between looks at the desk and the distance
local SHOW = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local HIDE = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local PULSE = TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local HIDDEN_SCALE = 0.6 -- of the fitted scale, where the pop-in starts
local PULSE_SCALE = 1.15
-- The chip's paint: white while its key works, dimmed while the prompt is out of range, dark when it can't be used.
local CHIP_WAITING = UiKit.TAB_MUTED
local CHIP_OFF = UiKit.PAINT.row.top

type Row = {
	button: TextButton,
	tile: Frame,
	tileGradient: UIGradient,
	tilePaint: ColorSequence,
	icon: ImageLabel,
	action: TextLabel,
	detail: TextLabel,
	tag: Frame?,
	chip: Frame,
	chipStroke: UIStroke,
	chipScale: UIScale,
	pulse: Tween?,
	key: TextLabel,
	glyph: ImageLabel,
	promptName: string,
	prompt: ProximityPrompt?,
	shown: boolean, -- Roblox shows the prompt (in range, enabled): its key works now
}

local player = Players.LocalPlayer

local gui: BillboardGui
local root: CanvasGroup
local scale: UIScale
local rows: { Row } = {}
type GuestsRow = {
	button: TextButton,
	detail: TextLabel,
	chip: Frame,
	chipStroke: UIStroke,
	key: TextLabel,
	glyph: ImageLabel,
}
local guestsRow: GuestsRow? = nil
local visible = false
local full = false -- the register is full (the plot's "RegisterFull", from the server)
local fit = 1 -- the panel's scale for this screen

-- The panel's scale on a screen `height` px tall (Balance.FrontDesk); UI/UiChecker reports it per screen size.
function FrontDeskHud.scaleFor(height: number): number
	local config = Balance.FrontDesk
	return math.clamp(height / config.hudScaleHeight, config.hudScaleMin, config.hudScaleMax)
end

-- What a prompt's chip shows: the gamepad button's picture, nothing on a touch screen (the row is the button,
-- as the Shop button hides its "B"), else the key's letter.
local function updateChip(row: Row)
	local prompt = row.prompt
	local input = UserInputService.PreferredInput
	row.chip.Visible = input ~= Enum.PreferredInput.Touch
	local pad = input == Enum.PreferredInput.Gamepad and prompt ~= nil
	row.glyph.Visible = pad
	row.key.Visible = not pad
	row.chipStroke.Enabled = not pad
	if pad and prompt then
		row.glyph.Image = UserInputService:GetImageForKeyCode(prompt.GamepadKeyCode)
	elseif prompt then
		-- GetStringForKeyCode follows the keyboard layout; Space and the like have no visible letter (docs/traps.md).
		local text = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
		row.key.Text = if string.match(text, "%S") then string.upper(text) else prompt.KeyboardKeyCode.Name
	end
end

-- Glass while its prompt can be used, a dark well while it can't, pink-orange for a full register.
local function paintRow(row: Row)
	local prompt = row.prompt
	local enabled = prompt ~= nil and prompt.Enabled
	local urgent = enabled and full and row.tag ~= nil
	Style.setKind(row.button, if urgent then "accent" elseif enabled then "neutral" else "well")
	row.tileGradient.Color = if enabled then row.tilePaint else ColorSequence.new(CHIP_OFF)
	row.icon.ImageTransparency = if enabled then 0 else 0.5
	row.action.TextColor3 = if enabled then Style.TEXT else UiKit.TAB_MUTED
	if row.tag then
		-- The jar's amount is always gold, dimmed while it can't be collected; white on the pink-orange row.
		row.detail.TextColor3 = if urgent then Style.TEXT else Style.GOLD
		row.detail.TextTransparency = if enabled then 0 else 0.4
		row.tag.Visible = urgent
	end
	local working = enabled and row.shown
	local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	row.chip.BackgroundTransparency = if gamepad then 1 else 0
	row.chip.BackgroundColor3 = if working then Style.TEXT elseif enabled then CHIP_WAITING else CHIP_OFF
	row.key.TextColor3 = if enabled then UiKit.INK else UiKit.TAB_MUTED
	row.glyph.ImageTransparency = if working then 0 else 0.5
	-- The full register's chip breathes, so the eye goes to the key.
	if urgent and working and not row.pulse then
		local pulse = TweenService:Create(row.chipScale, PULSE, { Scale = PULSE_SCALE })
		row.pulse = pulse
		pulse:Play()
	elseif not (urgent and working) and row.pulse then
		(row.pulse :: Tween):Cancel()
		row.pulse = nil
		row.chipScale.Scale = 1
	end
end

-- A label with a fixed text size, left aligned.
local function line(parent: Instance, name: string, size: number, at: UDim2, width: UDim, colour: Color3, font: Font)
	local label = Style.label(parent, name, "", UDim2.new(width, UDim.new(0, size + 2)), at, colour, font)
	label.TextScaled = false
	label.TextSize = size
	label.TextXAlignment = Enum.TextXAlignment.Left
	return label
end

-- The icon tile on the left of a row, like the DJ board's (05-dj-board.png). Returns the tile, its gradient, its paint
-- and its icon.
local function makeTile(
	surface: Frame,
	icon: string,
	paint: { top: Color3, bottom: Color3 }
): (Frame, UIGradient, ColorSequence, ImageLabel)
	local tile = Instance.new("Frame")
	tile.Name = "Tile"
	tile.AnchorPoint = Vector2.new(0, 0.5)
	tile.Position = UDim2.new(0, 8, 0.5, 0)
	tile.Size = UDim2.fromOffset(TILE, TILE)
	tile.BackgroundColor3 = Color3.new(1, 1, 1)
	tile.BorderSizePixel = 0
	tile.Parent = surface
	Style.corner(tile, UDim.new(0, 10))
	Style.stroke(tile, Style.OUTLINE_COLOUR)
	local tilePaint = ColorSequence.new(paint.top, paint.bottom)
	local tileGradient = Instance.new("UIGradient")
	tileGradient.Rotation = 90
	tileGradient.Color = tilePaint
	tileGradient.Parent = tile
	local image = Style.icon(tile, "Icon", icon, UDim2.fromScale(0.68, 0.68), UDim2.fromScale(0.5, 0.5))
	Style.graphic(tile)
	return tile, tileGradient, tilePaint, image
end

-- The key chip on the right of a row: a white tile with a dark letter, like the "B" on the Shop button (01-hud.png),
-- or the gamepad button's picture. Returns the chip, its outline, its pulse scale, the letter and the picture.
local function makeChip(surface: Frame): (Frame, UIStroke, UIScale, TextLabel, ImageLabel)
	local chip = Instance.new("Frame")
	chip.Name = "Chip"
	chip.AnchorPoint = Vector2.new(1, 0.5)
	chip.Position = UDim2.new(1, -8, 0.5, 0)
	chip.Size = UDim2.fromOffset(CHIP, CHIP)
	chip.BackgroundColor3 = Style.TEXT
	chip.BorderSizePixel = 0
	chip.Parent = surface
	Style.corner(chip, UDim.new(0, 8))
	local chipStroke = Style.stroke(chip, Style.OUTLINE_COLOUR)
	local chipScale = Instance.new("UIScale")
	chipScale.Parent = chip
	local key = Style.label(chip, "Key", "", UDim2.fromScale(1, 1), UDim2.new(), UiKit.INK, Style.FONT)
	key.TextScaled = false
	key.TextSize = UiKit.DETAIL_SIZE
	local keyOutline = key:FindFirstChild("TextOutline")
	if keyOutline then
		keyOutline:Destroy() -- a dark letter on a light tile needs none
	end
	local glyph = Instance.new("ImageLabel")
	glyph.Name = "Glyph"
	glyph.BackgroundTransparency = 1
	glyph.Size = UDim2.fromScale(1, 1)
	glyph.ScaleType = Enum.ScaleType.Fit
	glyph.Visible = false
	glyph.Parent = chip
	Style.graphic(chip)
	return chip, chipStroke, chipScale, key, glyph
end

local function makeRow(
	panel: Frame,
	name: string,
	text: string,
	promptName: string,
	y: number,
	icon: string,
	paint: { top: Color3, bottom: Color3 },
	withTag: boolean
): Row
	local button = Style.button(panel, name, "", UDim2.new(1, -PAD * 2, 0, ROW_HEIGHT), UDim2.fromOffset(PAD, y))
	-- The rows draw their own text: Style's centred label stays empty, and its lock would sit on the action.
	local lock = button:FindFirstChild("Lock", true)
	if lock then
		lock:Destroy()
	end
	-- Everything sits inside the surface, so it sinks with the press (roblox-ui skill).
	local surface = button:FindFirstChild("Surface") :: Frame

	local tile, tileGradient, tilePaint, image = makeTile(surface, icon, paint)

	-- The action and the line under it (the queue, or the jar's amount).
	local actionWidth = if withTag then UDim.new(0, 70) else UDim.new(1, -(TEXT_LEFT + CHIP_SPACE))
	local action =
		line(surface, "Action", ACTION_SIZE, UDim2.fromOffset(TEXT_LEFT, 4), actionWidth, Style.TEXT, Style.FONT)
	action.Text = text
	local detail = line(
		surface,
		"Detail",
		if withTag then DETAIL_SIZE + 2 else DETAIL_SIZE,
		UDim2.fromOffset(TEXT_LEFT, 27),
		UDim.new(1, -(TEXT_LEFT + CHIP_SPACE)),
		if withTag then Style.GOLD else Style.MUTED,
		if withTag then Style.FONT else Style.BODY
	)

	-- The FULL tag beside the action, on a full register only.
	local tag: Frame? = nil
	if withTag then
		local made = Instance.new("Frame")
		made.Name = "Full"
		made.Position = UDim2.fromOffset(TEXT_LEFT + 74, 5)
		made.Size = UDim2.fromOffset(TAG_WIDTH, TAG_HEIGHT)
		made.BackgroundColor3 = UiKit.INK
		made.BorderSizePixel = 0
		made.Visible = false
		made.Parent = surface
		Style.corner(made, UDim.new(0.5, 0))
		Style.stroke(made, UiKit.INK)
		local word = Style.label(made, "Text", "FULL", UDim2.fromScale(1, 1), UDim2.new(), Style.GOLD, Style.FONT)
		word.TextScaled = false
		word.TextSize = DETAIL_SIZE
		Style.graphic(made)
		tag = made
	end

	local chip, chipStroke, chipScale, key, glyph = makeChip(surface)

	local row: Row = {
		button = button,
		tile = tile,
		tileGradient = tileGradient,
		tilePaint = tilePaint,
		icon = image,
		action = action,
		detail = detail,
		tag = tag,
		chip = chip,
		chipStroke = chipStroke,
		chipScale = chipScale,
		pulse = nil,
		key = key,
		glyph = glyph,
		promptName = promptName,
		prompt = nil,
		shown = false,
	}
	-- A tap (or a click) holds the prompt like its key would. Only while Roblox shows the prompt, so a tap from the
	-- edge of the panel's range does nothing the key wouldn't.
	local holding: InputObject? = nil
	button.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local prompt = row.prompt
		if prompt and prompt.Enabled and row.shown and not holding then
			holding = input
			prompt:InputHoldBegin()
		end
	end)
	button.InputEnded:Connect(function(input)
		-- A touch is matched to its own InputObject (docs/traps.md); the mouse is one.
		local held = holding
		if not held then
			return
		end
		local same = input == held
			or (
				input.UserInputType == Enum.UserInputType.MouseButton1
				and held.UserInputType == Enum.UserInputType.MouseButton1
			)
		if same then
			holding = nil
			local prompt = row.prompt
			if prompt then
				prompt:InputHoldEnd()
			end
		end
	end)
	updateChip(row)
	paintRow(row)
	return row
end

-- The chip of the Guests row: "G" on a keyboard, the gamepad button's picture on a pad, nothing on a touch screen.
local function updateGuestsChip()
	local row = guestsRow
	if not row then
		return
	end
	local input = UserInputService.PreferredInput
	local pad = input == Enum.PreferredInput.Gamepad
	row.chip.Visible = input ~= Enum.PreferredInput.Touch
	row.chip.BackgroundTransparency = if pad then 1 else 0
	row.glyph.Visible = pad
	row.key.Visible = not pad
	row.chipStroke.Enabled = not pad
	if pad then
		row.glyph.Image = UserInputService:GetImageForKeyCode(GUESTS_PAD)
	end
end

-- The third row: how many guests are inside, and a tap, a click or the G key opens the guest list. It is not a
-- prompt, so it is always lit.
local function makeGuestsRow(panel: Frame, y: number): GuestsRow
	local button = Style.button(panel, "Guests", "", UDim2.new(1, -PAD * 2, 0, ROW_HEIGHT), UDim2.fromOffset(PAD, y))
	local lock = button:FindFirstChild("Lock", true)
	if lock then
		lock:Destroy()
	end
	local surface = button:FindFirstChild("Surface") :: Frame
	makeTile(surface, "star", UiKit.PAINT.gold)
	local action = line(
		surface,
		"Action",
		ACTION_SIZE,
		UDim2.fromOffset(TEXT_LEFT, 4),
		UDim.new(1, -(TEXT_LEFT + CHIP_SPACE)),
		Style.TEXT,
		Style.FONT
	)
	action.Text = "Guests"
	local detail = line(
		surface,
		"Detail",
		DETAIL_SIZE,
		UDim2.fromOffset(TEXT_LEFT, 27),
		UDim.new(1, -(TEXT_LEFT + CHIP_SPACE)),
		Style.MUTED,
		Style.BODY
	)
	local chip, chipStroke, _, key, glyph = makeChip(surface)
	key.Text = "G"
	button.Activated:Connect(function()
		GuestList.open()
	end)
	return { button = button, detail = detail, chip = chip, chipStroke = chipStroke, key = key, glyph = glyph }
end

-- The G key (and the gamepad's Select) opens and closes the guest list while the panel shows, that is, within reach of
-- the desk.
local function onGuestsKey(_name: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if GuestList.isOpen() then
		GuestList.close()
	else
		GuestList.open()
	end
	return Enum.ContextActionResult.Sink
end

-- Sizes the canvas for this screen. The panel is drawn at scale 1 and shrunk or grown by `scale`.
local function fitScreen()
	local camera = workspace.CurrentCamera
	fit = FrontDeskHud.scaleFor(if camera then camera.ViewportSize.Y else 800)
	gui.Size = UDim2.fromOffset(math.ceil(WIDTH * fit), math.ceil(HEIGHT * fit))
	if visible then
		scale.Scale = fit
	end
end

local function build()
	gui = Instance.new("BillboardGui")
	gui.Name = "FrontDesk"
	gui.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	-- Its bottom-left corner on the anchor point, so it grows up and to the right, away from the owner.
	gui.SizeOffset = Vector2.new(0.5, 0.5)
	gui.StudsOffset = Vector3.new(Balance.FrontDesk.hudSide, 0, 0)
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = Balance.FrontDesk.hudRange * 4
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- the depth stack needs it (roblox-ui skill)
	gui.Active = true -- its rows are buttons
	gui.Enabled = false
	-- The canvas at scale 1, for UI/UiChecker (the UIScale below shrinks it on a phone).
	gui:SetAttribute("UiCanvas", Vector2.new(WIDTH, HEIGHT))

	-- A canvas group, so the whole panel fades as one. Pinned by its bottom-left corner, where it pops in from.
	root = Instance.new("CanvasGroup")
	root.Name = "Root"
	root.AnchorPoint = Vector2.new(0, 1)
	root.Position = UDim2.fromScale(0, 1)
	root.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	root.BackgroundTransparency = 1
	root.GroupTransparency = 1
	root.Parent = gui
	scale = Instance.new("UIScale")
	scale.Scale = HIDDEN_SCALE
	scale.Parent = root

	local panel = Style.panel(
		root,
		"Back", -- not "Panel": the UI checker treats that name as a modal
		UDim2.fromOffset(WIDTH - 8, HEIGHT - PANEL_TOP - 4),
		UDim2.fromOffset(4, PANEL_TOP)
	)
	-- The title plaque on the panel's top edge (05-dj-board.png), with the ticket icon.
	local plaque = Style.title(panel, "FRONT DESK", PLAQUE_WIDTH)
	plaque.Size = UDim2.fromOffset(PLAQUE_WIDTH, PLAQUE_HEIGHT)
	local title = plaque:FindFirstChild("Text") :: TextLabel
	title.Position = UDim2.fromOffset(42, 6)
	title.Size = UDim2.new(1, -56, 1, -12)
	-- Style.title's text has a fixed size for a screen plaque (64 design px tall); this plaque is 36 px, so its word
	-- fits itself to the plaque, as it did before UI Kit v2's design px.
	title.TextScaled = true
	local titleLimit = Instance.new("UITextSizeConstraint")
	titleLimit.MaxTextSize = UiKit.TITLE_SIZE + 4
	titleLimit.Parent = title
	local ticket = Style.icon(plaque, "Icon", "ticket", UDim2.fromOffset(22, 22), UDim2.new(0, 26, 0.5, 0), Style.TEXT)
	ticket.ZIndex = 6

	table.insert(
		rows,
		makeRow(panel, "LetIn", "Let in", "CheckInPrompt", FIRST_ROW, "person", UiKit.PAINT.confirm, false)
	)
	table.insert(
		rows,
		makeRow(
			panel,
			"Collect",
			"Collect",
			"CollectPrompt",
			FIRST_ROW + ROW_HEIGHT + ROW_GAP,
			"coin",
			UiKit.PAINT.special,
			true
		)
	)
	guestsRow = makeGuestsRow(panel, FIRST_ROW + (ROW_HEIGHT + ROW_GAP) * 2)
	updateGuestsChip()
	fitScreen()
	gui.Parent = player:WaitForChild("PlayerGui")
end

local function show(on: boolean)
	if on == visible then
		return
	end
	visible = on
	if on then
		-- Binding the same name twice replaces the first; `show` only acts when `on ~= visible`.
		ContextActionService:BindAction("OpenGuestList", onGuestsKey, false, Enum.KeyCode.G, GUESTS_PAD)
		gui.Enabled = true
		TweenService:Create(scale, SHOW, { Scale = fit }):Play()
		TweenService:Create(root, SHOW, { GroupTransparency = 0 }):Play()
	else
		ContextActionService:UnbindAction("OpenGuestList")
		TweenService:Create(scale, HIDE, { Scale = fit * HIDDEN_SCALE }):Play()
		local fade = TweenService:Create(root, HIDE, { GroupTransparency = 1 })
		fade.Completed:Once(function()
			if not visible then
				gui.Enabled = false
			end
		end)
		fade:Play()
	end
end

local function number(plot: Model, attribute: string): number
	local value = plot:GetAttribute(attribute)
	return if typeof(value) == "number" then value else 0
end

-- The current floor's desk prompts follow what's waiting; the panel follows the owner's distance.
local function update(plot: Model)
	local shell = plot:FindFirstChild("Shell")
	local desk = if shell then shell:FindFirstChild("FrontDesk") else nil
	local point = if desk then desk:FindFirstChild("PromptPoint", true) else nil
	local queue = number(plot, "Queue")
	local cash = number(plot, "Register")
	full = plot:GetAttribute("RegisterFull") == true and cash >= 1
	for _, row in rows do
		local found = if point then point:FindFirstChild(row.promptName) else nil
		local prompt = if found and found:IsA("ProximityPrompt") then found else nil
		if prompt ~= row.prompt then
			row.prompt = prompt
			row.shown = false
			updateChip(row)
		end
		if prompt then
			local wanted = if row.promptName == "CheckInPrompt" then queue > 0 else cash >= 1
			if prompt.Enabled ~= wanted then
				prompt.Enabled = wanted
			end
		end
		paintRow(row)
	end
	rows[1].detail.Text = if queue == 0
		then "Queue empty"
		elseif queue == 1 then "1 waiting"
		else string.format("%d waiting", queue)
	rows[2].detail.Text = Format.money(cash)
	-- At a full club E does not let anyone in: it asks who goes home (the make-room panel), so the row says so.
	local capacity = number(plot, "Capacity")
	rows[1].action.Text = if queue > 0
			and capacity > 0
			and number(plot, "Guests") >= capacity
		then "Make room"
		else "Let in"
	local row = guestsRow
	if row then
		row.detail.Text = string.format("%d of %d inside", number(plot, "Guests"), number(plot, "Capacity"))
	end

	local character = player.Character
	local body = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local near = false
	if point and point:IsA("Attachment") and body and body:IsA("BasePart") then
		-- Pinned to the part holding the prompts (the desk's top), above the prompt point; the offset is in the
		-- part's own space, which is only turned about Y, so up stays up.
		gui.Adornee = point.Parent :: BasePart
		gui.StudsOffsetWorldSpace = point.Position + Vector3.new(0, Balance.FrontDesk.hudLift, 0)
		near = (body.Position - point.WorldPosition).Magnitude <= Balance.FrontDesk.hudRange
	end
	show(near)
end

local function watchViewport()
	local connection: RBXScriptConnection? = nil
	local function hook()
		if connection then
			connection:Disconnect()
		end
		local camera = workspace.CurrentCamera
		if camera then
			connection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitScreen)
		end
		fitScreen()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hook)
	hook()
end

function FrontDeskHud.start()
	GuestList.start()
	build()
	watchViewport()
	ProximityPromptService.PromptShown:Connect(function(prompt)
		for _, row in rows do
			if prompt == row.prompt then
				row.shown = true
				paintRow(row)
			end
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		for _, row in rows do
			if prompt == row.prompt then
				row.shown = false
				paintRow(row)
			end
		end
	end)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		for _, row in rows do
			updateChip(row)
			paintRow(row)
		end
		updateGuestsChip()
	end)

	local plot = OwnPlot.wait()
	local since = CHECK_EVERY
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since < CHECK_EVERY then
			return
		end
		since = 0
		update(plot)
	end)
end

return FrontDeskHud
