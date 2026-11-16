--!strict
-- The Move On button. Once the owner's floor is finished the server sets the player attribute "MoveOn" to the
-- next floor's name (Services/Shop); this shows a big pink->orange button at the bottom of the screen
-- (docs/concept/ui-v2/06-move-on.png). It has to feel like a reward: it pops in, breathes, glows and sweeps a
-- shine across itself with a few twinkling sparkles, and a press bursts into stars and flashes the screen.
-- The server decides everything; pressing only sends "MoveOn".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sfx = require(script.Parent.Parent.Controllers.Sfx)
local Style = require(script.Parent.Style)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)

local MoveOn = {}

local WIDTH = 320
local HEIGHT = 92
local BOTTOM_GAP = 120 -- px from the screen's bottom edge, clear of the decks' buttons
local POP_TIME = 0.5 -- seconds the button takes to pop in
local BREATH = 0.035 -- how much the button grows and shrinks
local SWEEP_EVERY = 2.6 -- seconds between shine sweeps
local SWEEP_TIME = 0.9 -- seconds one sweep takes to cross the button
local SPARKLES = 6
local BURST_COUNT = 16
local RETRY_AFTER = 5 -- seconds after a press before the button shows again if nothing moved on

local gui: ScreenGui
local button: TextButton
local scale: UIScale
local sweep: Frame
local glowStroke: UIStroke
local subtitle: TextLabel
local flash: Frame
local sparkles: { { holder: ImageLabel, phase: number, x: number, y: number } } = {}
local shownAt = 0
local held = false -- a DJ set is running
local pressed = false

local function target(): string?
	local name = Players.LocalPlayer:GetAttribute("MoveOn")
	return if typeof(name) == "string" then name else nil
end

local function backOut(t: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
end

local function refresh()
	local name = target()
	local show = name ~= nil and not held and not pressed
	if show and not gui.Enabled then
		shownAt = os.clock()
	end
	if name then
		subtitle.Text = "to " .. name
	end
	gui.Enabled = show
	Style.hold(gui, not show)
end

-- A star that flies out of the button and fades.
local function burst()
	local centre = button.AbsolutePosition + button.AbsoluteSize / 2
	local inset = gui.AbsolutePosition
	local spots = Instance.new("Folder")
	spots.Name = "Burst"
	spots.Parent = gui
	for index = 1, BURST_COUNT do
		local star = Style.icon(
			spots,
			"Star",
			if index % 3 == 0 then "coin" else "sparkle",
			UDim2.fromOffset(10, 10),
			UDim2.fromOffset(centre.X - inset.X, centre.Y - inset.Y),
			if index % 2 == 0 then Style.GOLD else Color3.new(1, 1, 1)
		)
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
	task.delay(1.1, function()
		spots:Destroy()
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
	-- The button pops and the stars fly while it is still on screen, then it goes.
	burst()
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.25 })
		:Play()
	Remotes.event("MoveOn"):FireServer()
	task.delay(0.2, function()
		button.Visible = false
	end)
	task.delay(RETRY_AFTER, function()
		pressed = false
		button.Visible = true
		refresh()
	end)
end

-- Idle animation, every frame while the button is on screen.
local function animate()
	local now = os.clock()
	if not pressed then
		local pop = math.clamp((now - shownAt) / POP_TIME, 0, 1)
		scale.Scale = backOut(pop) * (1 + BREATH * math.sin(now * 3.2))
	end
	-- The glow ring breathes.
	glowStroke.Transparency = 0.25 + 0.35 * (0.5 + 0.5 * math.sin(now * 3.2 + 1))
	-- The shine: a slanted band crossing the face left to right, then a pause.
	local cycle = (now - shownAt) % SWEEP_EVERY
	local run = cycle / SWEEP_TIME
	sweep.Visible = run <= 1
	if run <= 1 then
		sweep.Position = UDim2.fromScale(-0.3 + run * 1.6, 0.5)
	end
	-- Sparkles twinkle: each grows and fades on its own beat.
	for _, sparkle in sparkles do
		local life = (now * 0.9 + sparkle.phase) % 1
		local size = 8 + math.sin(life * math.pi) * 22
		sparkle.holder.Size = UDim2.fromOffset(size, size)
		sparkle.holder.Rotation = life * 90
		sparkle.holder.ImageTransparency = 1 - math.sin(life * math.pi)
		if life < 0.02 then
			sparkle.x, sparkle.y = math.random(), math.random()
			sparkle.holder.Position = UDim2.fromScale(sparkle.x * 1.04 - 0.02, if sparkle.y < 0.5 then -0.08 else 1.08)
		end
	end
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

	-- The glow ring sits behind the button, a gold outline that breathes.
	button = Style.button(gui, "Button", "", UDim2.new(0.6, 0, 0, HEIGHT), UDim2.new(0.5, 0, 1, -BOTTOM_GAP), "accent")
	button.AnchorPoint = Vector2.new(0.5, 1)
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(240, HEIGHT)
	limit.MaxSize = Vector2.new(WIDTH, HEIGHT)
	limit.Parent = button
	scale = Instance.new("UIScale")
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
	glowStroke = Instance.new("UIStroke")
	glowStroke.Color = Style.GOLD
	glowStroke.Thickness = 6
	glowStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	glowStroke.Parent = glow
	Style.graphic(glow)

	-- Everything on the face goes inside the surface, so it sinks with the press and the surface's rounded
	-- corners clip the shine.
	local face = button:FindFirstChild("Surface") :: Frame
	face.ClipsDescendants = true
	local title = Style.label(face, "Title", "MOVE ON", UDim2.new(1, -110, 0, 46), UDim2.fromOffset(86, 8))
	title.ZIndex = 2
	local titleLimit = Instance.new("UITextSizeConstraint")
	titleLimit.MaxTextSize = 40
	titleLimit.Parent = title
	subtitle =
		Style.label(face, "Next", "", UDim2.new(1, -110, 0, 24), UDim2.fromOffset(86, 56), Style.TEXT, Style.BODY)
	subtitle.ZIndex = 2
	subtitle.TextScaled = false
	subtitle.TextSize = UiKit.DETAIL_SIZE
	Style.icon(face, "Arrow", "arrow", UDim2.fromOffset(44, 44), UDim2.fromOffset(48, HEIGHT / 2 - 2), Style.TEXT).ZIndex =
		2

	-- The shine: a slanted soft white band.
	sweep = Instance.new("Frame")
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

	-- Sparkles around the edge. Each is an ImageLabel whose size and place the animation sets.
	for index = 1, SPARKLES do
		local image = Style.icon(
			button,
			"Sparkle" .. index,
			"sparkle",
			UDim2.fromOffset(10, 10),
			UDim2.fromScale(index / (SPARKLES + 1), if index % 2 == 0 then -0.08 else 1.08),
			Style.GOLD
		)
		image.ZIndex = 4
		image:SetAttribute("UiOverhang", true)
		table.insert(sparkles, { holder = image, phase = index / SPARKLES, x = index / (SPARKLES + 1), y = index % 2 })
	end

	-- A flash over the whole screen for the press.
	flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Active = false
	flash.ZIndex = 10
	flash.Parent = gui
	Style.graphic(flash)

	button.Activated:Connect(press)
	player:GetAttributeChangedSignal("MoveOn"):Connect(function()
		pressed = false
		button.Visible = true
		refresh()
	end)
	RunService.RenderStepped:Connect(function()
		if gui.Enabled then
			animate()
		end
	end)
	refresh()
	gui.Parent = player:WaitForChild("PlayerGui")
end

return MoveOn
