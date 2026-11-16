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

local PANEL_WIDTH = 520
local PANEL_HEIGHT = 300
local BIG_WIDTH = 300
local BIG_HEIGHT = 76
local SMALL_WIDTH = 320
local SMALL_HEIGHT = 92
local BOTTOM_GAP = 120 -- px from the screen's bottom edge to the small button, clear of the decks' buttons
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
	local centre = from.AbsolutePosition + from.AbsoluteSize / 2 - gui.AbsolutePosition
	local spots = Instance.new("Folder")
	spots.Name = "Burst"
	spots.Parent = gui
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
local function makeShiny(button: TextButton, sparkleCount: number): Shiny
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
local function face(button: TextButton, height: number, subtitleLabel: boolean): TextLabel?
	local surface = button:FindFirstChild("Surface") :: Frame
	local title = Style.label(
		surface,
		"Title",
		"MOVE ON",
		UDim2.new(1, -110, 0, if subtitleLabel then 46 else height - 20),
		UDim2.fromOffset(86, if subtitleLabel then 8 else 10)
	)
	title.ZIndex = 2
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 40
	limit.Parent = title
	Style.icon(surface, "Arrow", "arrow", UDim2.fromOffset(44, 44), UDim2.fromOffset(48, height / 2 - 2), Style.TEXT).ZIndex =
		2
	if not subtitleLabel then
		return nil
	end
	local destination =
		Style.label(surface, "Next", "", UDim2.new(1, -110, 0, 24), UDim2.fromOffset(86, 56), Style.TEXT, Style.BODY)
	destination.ZIndex = 2
	destination.TextScaled = false
	destination.TextSize = UiKit.DETAIL_SIZE
	return destination
end

-- A small caption line, centred in `parent`.
local function caption(parent: Instance, name: string, line: string, position: UDim2, size: UDim2): TextLabel
	local label = Style.label(parent, name, line, size, position, Style.MUTED, Style.BODY)
	label.TextScaled = false
	label.TextSize = UiKit.MIN_TEXT
	label.TextWrapped = true
	return label
end

local function buildPanel()
	dialog = Instance.new("Frame")
	dialog.Name = "Dialog"
	dialog.Size = UDim2.fromScale(1, 1)
	dialog.BackgroundTransparency = 1
	dialog.Parent = gui
	-- A dim over the game, so the panel reads like in the reference. It lets clicks through.
	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = UiKit.INK
	backdrop.BackgroundTransparency = 0.35
	backdrop.BorderSizePixel = 0
	backdrop.Parent = dialog
	Style.graphic(backdrop)

	panel = Style.panel(
		dialog,
		"Panel",
		UDim2.new(0.9, 0, 0, PANEL_HEIGHT),
		UDim2.new(0.5, 0, 0.5, 12),
		Vector2.new(0.5, 0.5),
		true
	)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(300, PANEL_HEIGHT)
	limit.MaxSize = Vector2.new(PANEL_WIDTH, PANEL_HEIGHT)
	limit.Parent = panel
	panelScale = Instance.new("UIScale")
	panelScale.Parent = panel
	Style.title(panel, "MOVE ON", 200)
	Style.closeButton(panel).Activated:Connect(function()
		panelOpen = false
		refresh()
	end)

	heading = Style.label(panel, "Heading", "", UDim2.new(1, -112, 0, 34), UDim2.fromOffset(56, 36))
	local headingLimit = Instance.new("UITextSizeConstraint")
	headingLimit.MaxTextSize = 30
	headingLimit.Parent = heading
	caption(
		panel,
		"Hint",
		"Build the next floor on top of your tower.",
		UDim2.fromOffset(16, 74),
		UDim2.new(1, -32, 0, 22)
	)

	-- Two cards: what this floor earns, and the floor that comes next.
	local left = Style.row(panel, "EarnsCard", 84, 1)
	left.Position = UDim2.fromOffset(16, 106)
	left.Size = UDim2.new(0.5, -22, 0, 84)
	caption(left, "Label", "THIS FLOOR EARNS", UDim2.fromOffset(8, 8), UDim2.new(1, -16, 0, 18)).TextSize = 14
	earns = Style.label(left, "Value", "", UDim2.new(1, -24, 0, 40), UDim2.fromOffset(12, 32), Style.GOOD)
	local earnsLimit = Instance.new("UITextSizeConstraint")
	earnsLimit.MaxTextSize = 36
	earnsLimit.Parent = earns

	local right = Style.row(panel, "NextCard", 84, 2)
	right.Position = UDim2.new(0.5, 6, 0, 106)
	right.Size = UDim2.new(0.5, -22, 0, 84)
	caption(right, "Label", "NEXT FLOOR", UDim2.fromOffset(8, 8), UDim2.new(1, -16, 0, 18)).TextSize = 14
	local badge, badgeNumber = Style.floorBadge(right, "Floor", "", 44)
	badge.Position = UDim2.fromOffset(12, 32)
	nextBadge = badgeNumber
	nextName = Style.label(right, "Name", "", UDim2.new(1, -72, 0, 40), UDim2.fromOffset(62, 32))
	nextName.TextXAlignment = Enum.TextXAlignment.Left
	local nameLimit = Instance.new("UITextSizeConstraint")
	nameLimit.MaxTextSize = 26
	nameLimit.Parent = nextName

	-- The big MOVE ON button at the bottom, pink->orange, shining.
	big = Style.button(panel, "MoveOn", "", UDim2.new(0.7, 0, 0, BIG_HEIGHT), UDim2.new(0.5, 0, 1, -16), "accent")
	big.AnchorPoint = Vector2.new(0.5, 1)
	local bigLimit = Instance.new("UISizeConstraint")
	bigLimit.MinSize = Vector2.new(220, BIG_HEIGHT)
	bigLimit.MaxSize = Vector2.new(BIG_WIDTH, BIG_HEIGHT)
	bigLimit.Parent = big
	face(big, BIG_HEIGHT, false)
	bigShiny = makeShiny(big, SPARKLES)
	big.Activated:Connect(press)
end

local function buildSmall()
	small = Style.button(
		gui,
		"Reminder",
		"",
		UDim2.new(0.6, 0, 0, SMALL_HEIGHT),
		UDim2.new(0.5, 0, 1, -BOTTOM_GAP),
		"accent"
	)
	small.AnchorPoint = Vector2.new(0.5, 1)
	small.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(240, SMALL_HEIGHT)
	limit.MaxSize = Vector2.new(SMALL_WIDTH, SMALL_HEIGHT)
	limit.Parent = small
	smallNext = face(small, SMALL_HEIGHT, true) :: TextLabel
	smallShiny = makeShiny(small, SPARKLES)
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
