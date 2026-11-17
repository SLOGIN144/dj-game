--!strict
-- Moving on, on screen. Once the owner's floor is finished the server sets the player attributes "MoveOn" (the next
-- floor's name), "MoveOnFrom" (this floor's name), "MoveOnFloor" (the next floor's number) and "MoveOnEarns" (what
-- this floor earns per second; Services/Shop). A shiny MOVE ON button shows at the bottom of the screen; pressing it
-- opens the panel of docs/concept/ui-v2/06-move-on.png: "The Garage is finished!", what the floor earns, the next
-- floor, and a big MOVE ON button. Closing the panel goes back to the small button.
-- Both buttons have to feel like a reward: they pop in, breathe, glow, sweep a shine across themselves and twinkle,
-- and pressing MOVE ON bursts into stars and flashes the screen. The server decides everything; pressing only
-- sends "MoveOn".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Format = require(ReplicatedStorage.Shared.Util.Format)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sfx = require(script.Parent.Parent.Controllers.Sfx)
local Style = require(script.Parent.Style)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)

local MoveOn = {}

-- Design px (Style.canvas; 06-move-on.png, reference px x2).
local PANEL_WIDTH = 1000
local PANEL_HEIGHT = 520
local PANEL_DROP = 20 -- the panel's centre sits this far below the canvas's centre
local CARD_TOP = 186
local CARD_WIDTH = 424
local CARD_HEIGHT = 174
local CARD_GAP = 20
local BIG_WIDTH = 340
local BIG_HEIGHT = 96
local BIG_BOTTOM = 30 -- the big button's gap to the panel's bottom edge
local SMALL_WIDTH = 300
local SMALL_HEIGHT = 112
-- The small reminder sits in the right column under the shop button (UI/Shop), clear of the dialogue at the bottom.
local SMALL_TOP = 560
local PHONE_SMALL_TOP = 310
local POP_TIME = 0.5 -- seconds a panel or button takes to pop in
local BREATH = 0.035 -- how much a button grows and shrinks
local SWEEP_EVERY = 2.6 -- seconds between shine sweeps
local SWEEP_TIME = 0.9 -- seconds one sweep takes to cross a button
local SPARKLES = 6
local BURST_COUNT = 18
local BURST_TIME = 1.1 -- seconds the stars of a press stay on screen
local RETRY_AFTER = 5 -- seconds after a press before the small button comes back if nothing moved on

-- What a button needs to shine: its pulse, its shine band and its sparkles.
type Shiny = {
	scale: UIScale,
	glow: UIStroke,
	sweep: Frame,
	sparkles: { { image: ImageLabel, phase: number } },
}

local gui: ScreenGui
local canvas: Frame
local dialog: Frame -- the dimmed backdrop and the panel
local panel: Frame
local panelScale: UIScale
local small: TextButton
local big: TextButton
local smallShiny: Shiny
local bigShiny: Shiny
local smallNext: TextLabel
local heading: TextLabel
local earns: TextLabel
local nextName: TextLabel
local nextBadge: TextLabel
local flash: Frame
local panelShownAt = 0
local smallShownAt = 0
local panelOpen = false -- the panel opens when the small button is pressed
local held = false -- a DJ set is running
local pressed = false
local bursting = false

local function backOut(t: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
end

local function text(name: string): string
	local value = Players.LocalPlayer:GetAttribute(name)
	return if typeof(value) == "string" then value else ""
end

local function number(name: string): number
	local value = Players.LocalPlayer:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

-- Fills the panel and the small button with what the server published.
local function fillTexts()
	local from = text("MoveOnFrom")
	local to = text("MoveOn")
	heading.Text = if from ~= "" then string.format("The %s is finished!", from) else "Floor finished!"
	earns.Text = string.sub(Format.rate(number("MoveOnEarns")), 2) -- "$3.2K/s", without the plus
	nextName.Text = to
	nextBadge.Text = tostring(number("MoveOnFloor"))
	smallNext.Text = "to " .. to
end

local function refresh()
	local offered = text("MoveOn") ~= "" and not held and not pressed
	local showPanel = offered and panelOpen
	local showSmall = offered and not panelOpen
	if showPanel and not dialog.Visible then
		panelShownAt = os.clock()
	end
	if showSmall and not small.Visible then
		smallShownAt = os.clock()
	end
	dialog.Visible = showPanel
	small.Visible = showSmall
	gui.Enabled = offered or bursting
	Style.hold(gui, not gui.Enabled)
	fillTexts()
end

-- Stars and coins fly out of `from` and fade; the screen flashes white for a moment.
local function burst(from: GuiObject)
	-- Real px on the screen, turned into the canvas's design px.
	local centre = (from.AbsolutePosition + from.AbsoluteSize / 2 - canvas.AbsolutePosition) / Style.scale()
	local spots = Instance.new("Folder")
	spots.Name = "Burst"
	spots.Parent = canvas
	for index = 1, BURST_COUNT do
		local star = Style.icon(
			spots,
			"Star",
			if index % 3 == 0 then "coin" else "sparkle",
			UDim2.fromOffset(10, 10),
			UDim2.fromOffset(centre.X, centre.Y),
			if index % 2 == 0 then Style.GOLD else Color3.new(1, 1, 1)
		)
		star.ZIndex = 20
		local angle = (index / BURST_COUNT) * math.pi * 2 + math.random() * 0.4
		local distance = 110 + math.random() * 110
		local size = 26 + math.random() * 22
		local info = TweenInfo.new(0.7 + math.random() * 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(star, info, {
			Position = star.Position + UDim2.fromOffset(math.cos(angle) * distance * 1.6, math.sin(angle) * distance),
			Size = UDim2.fromOffset(size, size),
			ImageTransparency = 1,
			Rotation = math.random(-180, 180),
		}):Play()
	end
	bursting = true
	task.delay(BURST_TIME, function()
		spots:Destroy()
		bursting = false
		refresh()
	end)
	flash.BackgroundTransparency = 0.55
	TweenService:Create(flash, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
end

local function press()
	if pressed then
		return
	end
	pressed = true
	Sfx.play("moveOn")
	burst(big)
	-- The panel swells and goes while the stars fly.
	TweenService
		:Create(panelScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.12 })
		:Play()
	Remotes.event("MoveOn"):FireServer()
	task.delay(0.25, function()
		dialog.Visible = false
	end)
	task.delay(RETRY_AFTER, function()
		pressed = false
		panelOpen = false -- nothing moved on: the small button comes back, not the panel
		refresh()
	end)
end

-- Gives a button its glow ring, shine band and sparkles. Everything on the face goes inside its surface, so it sinks
-- with the press and the surface's rounded corners clip the shine.
local function makeShiny(button: TextButton, sparkleCount: number, ring: boolean): Shiny
	local scale = Instance.new("UIScale")
	scale.Parent = button

	local glow = Instance.new("Frame")
	glow.Name = "Glow"
	glow.Position = UDim2.fromOffset(-8, -8)
	glow.Size = UDim2.new(1, 16, 1, 16)
	glow.BackgroundTransparency = 1
	glow.ZIndex = -3
	glow:SetAttribute("UiOverhang", true)
	glow.Parent = button
	Style.corner(glow, UDim.new(0, UiKit.BUTTON_RADIUS + 8))
	local glowStroke = Instance.new("UIStroke")
	glowStroke.Color = Style.GOLD
	glowStroke.Thickness = 6
	glowStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	glowStroke.Parent = glow
	glow.Visible = ring -- the panel's button has none (06-move-on.png); the small reminder keeps its glow
	Style.graphic(glow)

	local face = button:FindFirstChild("Surface") :: Frame
	face.ClipsDescendants = true
	local sweep = Instance.new("Frame")
	sweep.Name = "Shine"
	sweep.AnchorPoint = Vector2.new(0.5, 0.5)
	sweep.Size = UDim2.new(0, 70, 2, 0)
	sweep.Rotation = 20
	sweep.BackgroundColor3 = Color3.new(1, 1, 1)
	sweep.BorderSizePixel = 0
	sweep.ZIndex = 3
	sweep.Parent = face
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = sweep
	Style.graphic(sweep)

	local sparkles: { { image: ImageLabel, phase: number } } = {}
	for index = 1, sparkleCount do
		local image = Style.icon(
			button,
			"Sparkle" .. index,
			"sparkle",
			UDim2.fromOffset(10, 10),
			UDim2.fromScale(index / (sparkleCount + 1), if index % 2 == 0 then -0.08 else 1.08),
			Style.GOLD
		)
		image.ZIndex = 4
		image:SetAttribute("UiOverhang", true)
		table.insert(sparkles, { image = image, phase = index / sparkleCount })
	end
	return { scale = scale, glow = glowStroke, sweep = sweep, sparkles = sparkles }
end

-- One frame of a button's idle animation, `since` its shine started. With `pop`, it also pops in from then.
local function animateShiny(shiny: Shiny, now: number, since: number, pop: boolean)
	local grow = if pop then backOut(math.clamp((now - since) / POP_TIME, 0, 1)) else 1
	shiny.scale.Scale = grow * (1 + BREATH * math.sin(now * 3.2))
	-- The glow ring breathes.
	shiny.glow.Transparency = 0.25 + 0.35 * (0.5 + 0.5 * math.sin(now * 3.2 + 1))
	-- The shine: a slanted band crossing the face left to right, then a pause.
	local run = ((now - since) % SWEEP_EVERY) / SWEEP_TIME
	shiny.sweep.Visible = run <= 1
	if run <= 1 then
		shiny.sweep.Position = UDim2.fromScale(-0.3 + run * 1.6, 0.5)
	end
	-- Sparkles twinkle: each grows and fades on its own beat, then jumps to a new place on the edge.
	for _, sparkle in shiny.sparkles do
		local life = (now * 0.9 + sparkle.phase) % 1
		local size = 8 + math.sin(life * math.pi) * 22
		sparkle.image.Size = UDim2.fromOffset(size, size)
		sparkle.image.Rotation = life * 90
		sparkle.image.ImageTransparency = 1 - math.sin(life * math.pi)
		if life < 0.02 then
			sparkle.image.Position =
				UDim2.fromScale(math.random() * 1.04 - 0.02, if math.random() < 0.5 then -0.08 else 1.08)
		end
	end
end

local function animate()
	local now = os.clock()
	if small.Visible then
		animateShiny(smallShiny, now, smallShownAt, true)
	end
	if dialog.Visible and not pressed then
		panelScale.Scale = backOut(math.clamp((now - panelShownAt) / POP_TIME, 0, 1))
		animateShiny(bigShiny, now, panelShownAt, false)
	end
end

-- The face of a MOVE ON button: the arrow, the title, and under it (the small button only) where it goes.
local function face(button: TextButton, subtitleLabel: boolean): TextLabel?
	local surface = button:FindFirstChild("Surface") :: Frame
	-- The arrow and MOVE ON, centred together (06-move-on.png); the small button adds where it goes under them.
	button.Text = "MOVE ON"
	Style.buttonText(button, if subtitleLabel then 34 else 40)
	Style.buttonIcon(button, "arrow", if subtitleLabel then 34 else 40)
	if not subtitleLabel then
		return nil
	end
	local content = surface:FindFirstChild("Content") :: Frame
	content.Position = UDim2.new(0.5, 0, 0, 38)
	local destination = Style.label(
		surface,
		"Next",
		"",
		UDim2.new(1, -40, 0, 26),
		UDim2.new(0, 20, 1, -42),
		Style.TEXT,
		Style.BODY_BOLD
	)
	destination.ZIndex = 2
	destination.TextScaled = false
	destination.TextSize = UiKit.TITLE_SIZE
	return destination
end

-- A small caption line, centred in `parent`.
local function caption(parent: Instance, name: string, line: string, position: UDim2, size: UDim2): TextLabel
	local label = Style.label(parent, name, line, size, position, Style.MUTED, Style.BODY_BOLD)
	label.TextScaled = false
	label.TextSize = UiKit.TAB_TEXT
	label.TextWrapped = true
	return label
end

local function buildPanel()
	-- The panel over the game, without a dim (06-move-on.png).
	dialog = Instance.new("Frame")
	dialog.Name = "Dialog"
	dialog.AnchorPoint = Vector2.new(0.5, 0.5)
	dialog.Position = UDim2.fromScale(0.5, 0.5)
	dialog.Size = UDim2.fromScale(1, 1)
	dialog.BackgroundTransparency = 1
	dialog.Parent = canvas

	panel = Style.panel(
		dialog,
		"Panel",
		UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT),
		UDim2.new(0.5, 0, 0.5, PANEL_DROP),
		Vector2.new(0.5, 0.5),
		true
	)
	panelScale = Instance.new("UIScale")
	panelScale.Parent = panel
	Style.title(panel, "MOVE ON", 272)
	Style.closeButton(panel).Activated:Connect(function()
		panelOpen = false
		refresh()
	end)

	heading = Style.label(panel, "Heading", "", UDim2.new(1, -160, 0, 44), UDim2.fromOffset(80, 72))
	heading.TextScaled = false
	heading.TextSize = 34
	caption(
		panel,
		"Hint",
		"Build the next floor on top of your tower.",
		UDim2.fromOffset(40, 128),
		UDim2.new(1, -80, 0, 28)
	)

	-- Two cards: what this floor earns, and the floor that comes next.
	local cardsLeft = (PANEL_WIDTH - 2 * CARD_WIDTH - CARD_GAP) / 2
	local left = Style.row(panel, "EarnsCard", CARD_HEIGHT, 1)
	left.Position = UDim2.fromOffset(cardsLeft, CARD_TOP)
	left.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
	caption(left, "Label", "THIS FLOOR EARNS", UDim2.fromOffset(16, 34), UDim2.new(1, -32, 0, 28))
	earns = Style.label(left, "Value", "", UDim2.new(1, -32, 0, 60), UDim2.fromOffset(16, 76), Style.GOOD)
	earns.TextScaled = false
	earns.TextSize = 48

	local right = Style.row(panel, "NextCard", CARD_HEIGHT, 2)
	right.Position = UDim2.fromOffset(cardsLeft + CARD_WIDTH + CARD_GAP, CARD_TOP)
	right.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
	caption(right, "Label", "NEXT FLOOR", UDim2.fromOffset(16, 34), UDim2.new(1, -32, 0, 28))
	-- The badge and the name, centred together under the caption.
	local nextGroup = Instance.new("Frame")
	nextGroup.Name = "Next"
	nextGroup.AnchorPoint = Vector2.new(0.5, 0)
	nextGroup.Position = UDim2.new(0.5, 0, 0, 72)
	nextGroup.Size = UDim2.fromOffset(0, 64)
	nextGroup.AutomaticSize = Enum.AutomaticSize.X
	nextGroup.BackgroundTransparency = 1
	nextGroup.Parent = right
	local nextRow = Instance.new("UIListLayout")
	nextRow.FillDirection = Enum.FillDirection.Horizontal
	nextRow.VerticalAlignment = Enum.VerticalAlignment.Center
	nextRow.SortOrder = Enum.SortOrder.LayoutOrder
	nextRow.Padding = UDim.new(0, 16)
	nextRow.Parent = nextGroup
	local badge, badgeNumber = Style.floorBadge(nextGroup, "Floor", "", 64, "special")
	badge.LayoutOrder = 1
	nextBadge = badgeNumber
	nextName = Style.label(nextGroup, "Name", "", UDim2.fromOffset(0, 44), UDim2.new())
	nextName.LayoutOrder = 2
	nextName.AutomaticSize = Enum.AutomaticSize.X
	nextName.TextScaled = false
	nextName.TextSize = 34

	-- The big MOVE ON button at the bottom, pink->orange, shining.
	big = Style.button(
		panel,
		"MoveOn",
		"",
		UDim2.fromOffset(BIG_WIDTH, BIG_HEIGHT),
		UDim2.new(0.5, 0, 1, -BIG_BOTTOM),
		"accent"
	)
	big.AnchorPoint = Vector2.new(0.5, 1)
	face(big, false)
	bigShiny = makeShiny(big, SPARKLES, false)
	big.Activated:Connect(press)
	-- A small screen shrinks the whole dialog (the panel has its own UIScale for the pop, and one is all a frame takes).
	Style.fit(dialog, PANEL_WIDTH + 2 * UiKit.CLOSE_SIZE, PANEL_HEIGHT + 2 * UiKit.PLAQUE_HEIGHT + 2 * PANEL_DROP)
end

local function buildSmall()
	small = Style.button(
		canvas,
		"Reminder",
		"",
		UDim2.fromOffset(SMALL_WIDTH, SMALL_HEIGHT),
		UDim2.new(1, -UiKit.EDGE, 0, SMALL_TOP),
		"accent"
	)
	small.AnchorPoint = Vector2.new(1, 0)
	Style.onResize(function()
		small.Position = UDim2.new(1, -UiKit.EDGE, 0, if Style.isPhone() then PHONE_SMALL_TOP else SMALL_TOP)
	end)
	small.Visible = false
	smallNext = face(small, true) :: TextLabel
	smallShiny = makeShiny(small, SPARKLES, true)
	small.Activated:Connect(function()
		panelOpen = true
		refresh()
	end)
end

function MoveOn.setHidden(hide: boolean)
	held = hide
	if gui then
		refresh()
	end
end

function MoveOn.start()
	local player = Players.LocalPlayer
	gui = Style.screen("MoveOn")
	gui.DisplayOrder = 5 -- under the shop and the other panels (7), over the HUD
	gui.Enabled = false
	canvas = Style.canvas(gui)

	buildPanel()
	buildSmall()

	-- A flash over the whole screen for the press.
	flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.ZIndex = 10
	flash.Parent = gui
	Style.graphic(flash)

	player:GetAttributeChangedSignal("MoveOn"):Connect(function()
		pressed = false
		panelOpen = false -- a freshly finished floor shows the button; the panel opens when it is pressed
		refresh()
	end)
	for _, name in { "MoveOnFrom", "MoveOnFloor", "MoveOnEarns" } do
		player:GetAttributeChangedSignal(name):Connect(fillTexts)
	end
	RunService.RenderStepped:Connect(function()
		if gui.Enabled then
			animate()
		end
	end)
	refresh()
	gui.Parent = player:WaitForChild("PlayerGui")
end

return MoveOn
