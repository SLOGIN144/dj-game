--!strict
-- The "Welcome back" card: what the club earned while the owner was away (Economy/Away, Services/PlayerData).
-- One card, once per join, and only when there is something to say. It waits until nothing else is open or talking
-- (vault: "Retention and Return Hooks": never more than one automatic pop-up at a time). The report comes by the
-- remote "AwayReport" and by the Player attribute of the same name ("seconds,cash,vip"): the server may finish
-- loading before this UI has started, and a remote fired before then is lost. Whichever comes first is used; the
-- other is ignored. The numbers are the server's own, from its os.time() (never this client's clock).

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Away = require(ReplicatedStorage.Shared.Economy.Away)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Decks = require(script.Parent.Parent.Controllers.Decks)
local DjBoard = require(script.Parent.DjBoard)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local GuestList = require(script.Parent.GuestList)
local OwnPlot = require(script.Parent.Parent.Controllers.OwnPlot)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SettingsPanel = require(script.Parent.SettingsPanel)
local Sfx = require(script.Parent.Parent.Controllers.Sfx)
local Shop = require(script.Parent.Shop)
local Style = require(script.Parent.Style)
local TrackShop = require(script.Parent.TrackShop)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)

local WelcomeBack = {}

-- Design px (Style.canvas).
local PANEL_WIDTH = 760
local PAD = 40
local PLAQUE_WIDTH = 380
local CAPTION_TOP = 60
local LINE_HEIGHT = 30
local AMOUNT_HEIGHT = 78
local AMOUNT_SIZE = 64
local ROW_HEIGHT = 76
local GAP = 10
local LABEL_GAP = 4 -- UI/UiChecker: two labels may not touch, not even edge to edge
local TAG_WIDTH = 100
local TEXT_LEFT = 130
local BUTTON_WIDTH = 320
local BOTTOM_PAD = 20
local POLL = 0.5 -- seconds between looks at whether the card may open
local CALM_SECONDS = 1.5 -- nothing open or talking for this long before the card opens
local KEYS = "WelcomeBackKeys" -- Backspace and the gamepad's B close the card while it is open

local gui: ScreenGui
local panel: Frame
local caption: TextLabel
local amount: TextLabel
local hint: TextLabel
local timeLine: TextLabel
local vipRow: Frame
local vipText: TextLabel
local button: TextButton
local pending: Away.Report? = nil
local got = false -- a report was taken, from the remote or the attribute

-- Whether a screen with a canvas and a panel on it is showing, by the ScreenGui's name. Dialogue has no "is showing",
-- so look at its panel: the ScreenGui is named "Dialogue" and holds a canvas with a frame "Panel" (UI/Dialogue).
local function dialogueShowing(): boolean
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local dialogue = if playerGui then playerGui:FindFirstChild("Dialogue") else nil
	local canvas = if dialogue then dialogue:FindFirstChild("Canvas") else nil
	local host = if canvas then canvas:FindFirstChild("Panel") else nil
	return host ~= nil and host:IsA("GuiObject") and host.Visible
end

-- The make-room panel (UI/GuestList) has no public "is open"; its ScreenGui "MakeRoom" is enabled while it shows.
local function makeRoomShowing(): boolean
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local room = if playerGui then playerGui:FindFirstChild("MakeRoom") else nil
	return room ~= nil and room:IsA("ScreenGui") and room.Enabled
end

-- A DJ set counts from the moment the owner sits at the decks: while the card is open the decks' pads pass their
-- keys on (Main.client's menu check), so it must never open over a set.
local function busy(): boolean
	return Decks.isPlaying()
		or Shop.isOpen()
		or TrackShop.isOpen()
		or SettingsPanel.isOpen()
		or DjBoard.isOpen()
		or GuestList.isOpen()
		or makeRoomShowing()
		or dialogueShowing()
end

-- Puts the lines one under another, the money and the VIP row only when there are some, and sizes the panel to fit.
-- Returns the panel's height.
local function arrange(hasCash: boolean, hasVip: boolean): number
	local y = CAPTION_TOP
	caption.Position = UDim2.fromOffset(PAD, y)
	y += LINE_HEIGHT + GAP
	amount.Visible = hasCash
	hint.Visible = hasCash
	if hasCash then
		amount.Position = UDim2.fromOffset(PAD, y)
		y += AMOUNT_HEIGHT + LABEL_GAP
		hint.Position = UDim2.fromOffset(PAD, y)
		y += LINE_HEIGHT + GAP
	end
	timeLine.Position = UDim2.fromOffset(PAD, y)
	y += LINE_HEIGHT + GAP * 2
	vipRow.Visible = hasVip
	if hasVip then
		vipRow.Position = UDim2.fromOffset(PAD, y)
		y += ROW_HEIGHT + GAP * 2
	end
	button.Position = UDim2.new(0.5, 0, 0, y)
	local height = y + UiKit.BUTTON_HEIGHT + BOTTOM_PAD
	panel.Size = UDim2.fromOffset(PANEL_WIDTH, height)
	return height
end

local function dismiss()
	if not gui.Enabled then
		return
	end
	gui.Enabled = false
	ContextActionService:UnbindAction(KEYS)
	Style.select(button, false)
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
end

local function onKey(_name: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	dismiss()
	return Enum.ContextActionResult.Sink
end

local function show(report: Away.Report)
	amount.Text = "+" .. Format.money(report.cash)
	timeLine.Text = "You were away " .. Away.duration(report.seconds)
	vipText.Text = Away.vipText(report.vip)
	arrange(report.cash >= 1, report.vip > 0)
	gui.Enabled = true
	Sfx.play("cash")
	-- A gamepad player may not know the UI-navigation button: the card selects its button and B closes it, so it can
	-- never keep them from the decks (they refuse to start under it).
	ContextActionService:BindActionAtPriority(
		KEYS,
		onKey,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.Backspace,
		Enum.KeyCode.ButtonB
	)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		Style.select(button, true)
		GuiService.SelectedObject = button
	end
end

-- Whether the card is on screen (Main.client keeps the DJ set from starting under it).
function WelcomeBack.isOpen(): boolean
	return gui ~= nil and gui.Enabled
end

-- Opens the card once the club stands and nothing else has been open or talking for CALM_SECONDS. Started by
-- `accept`, so a join with nothing to say runs no loop at all.
local function openWhenCalm()
	OwnPlot.wait()
	local calm = 0
	while true do
		task.wait(POLL)
		calm = if busy() then 0 else calm + POLL
		if calm >= CALM_SECONDS then
			local report = pending
			pending = nil
			if report then
				show(report)
			end
			return
		end
	end
end

-- Takes a report once; anything that is not a finite number is ignored (the server is trusted, but this is cheap).
local function accept(seconds: unknown, cash: unknown, vip: unknown)
	if got or typeof(seconds) ~= "number" or typeof(cash) ~= "number" or typeof(vip) ~= "number" then
		return
	end
	if seconds ~= seconds or cash ~= cash or vip ~= vip then
		return -- NaN
	end
	if math.abs(seconds) == math.huge or math.abs(cash) == math.huge or math.abs(vip) == math.huge then
		return
	end
	got = true
	local report: Away.Report = {
		seconds = math.max(0, seconds),
		cash = math.max(0, cash),
		vip = math.floor(math.clamp(vip, 0, Balance.Away.vipLineMax)),
	}
	-- A card with nothing in it (no cash, no VIP guest) is not worth a pop-up.
	if report.cash < 1 and report.vip < 1 then
		return
	end
	pending = report
	task.spawn(openWhenCalm)
end

local function small(parent: Instance, name: string, text: string, colour: Color3, font: Font): TextLabel
	local label = Style.label(parent, name, text, UDim2.new(1, -2 * PAD, 0, LINE_HEIGHT), UDim2.new(), colour, font)
	label.TextScaled = false
	label.TextSize = UiKit.TAB_TEXT
	label.TextXAlignment = Enum.TextXAlignment.Left
	return label
end

local function build(canvas: Frame)
	panel = Style.panel(
		canvas,
		"Panel",
		UDim2.fromOffset(PANEL_WIDTH, 400),
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5),
		true
	)
	Style.title(panel, "WELCOME BACK", PLAQUE_WIDTH)
	Style.closeButton(panel).Activated:Connect(dismiss)

	caption = small(panel, "Caption", "WHILE YOU WERE AWAY", Style.MUTED, Style.BODY_BOLD)
	amount = Style.label(panel, "Amount", "", UDim2.new(1, -2 * PAD, 0, AMOUNT_HEIGHT), UDim2.new(), Style.GOOD)
	amount.TextScaled = false
	amount.TextSize = AMOUNT_SIZE
	amount.TextXAlignment = Enum.TextXAlignment.Left
	hint = small(panel, "Hint", "Waiting in your register.", Style.MUTED, Style.BODY)
	timeLine = small(panel, "Time", "", Style.MUTED, Style.BODY)

	-- The VIP line: a gold tag and how many wait at the front desk.
	vipRow = Style.row(panel, "VipRow", ROW_HEIGHT, 1)
	vipRow.Size = UDim2.new(1, -2 * PAD, 0, ROW_HEIGHT)
	local tag = Style.label(
		vipRow,
		"Tag",
		"VIP",
		UDim2.fromOffset(TAG_WIDTH, 40),
		UDim2.fromOffset(20, ROW_HEIGHT / 2 - 20),
		Style.GOLD,
		Style.BODY_BOLD
	)
	tag.TextScaled = false
	tag.TextSize = UiKit.ROW_TITLE_SIZE
	tag.TextXAlignment = Enum.TextXAlignment.Left
	vipText = Style.label(
		vipRow,
		"Text",
		"",
		UDim2.new(1, -(TEXT_LEFT + 20), 0, 40),
		UDim2.fromOffset(TEXT_LEFT, ROW_HEIGHT / 2 - 20),
		Style.TEXT,
		Style.BODY
	)
	vipText.TextScaled = false
	vipText.TextSize = UiKit.ROW_TITLE_SIZE
	vipText.TextXAlignment = Enum.TextXAlignment.Left

	button = Style.button(
		panel,
		"Great",
		"GREAT",
		UDim2.fromOffset(BUTTON_WIDTH, UiKit.BUTTON_HEIGHT),
		UDim2.new(),
		"primary"
	)
	button.AnchorPoint = Vector2.new(0.5, 0)
	button.Activated:Connect(dismiss)

	-- The tallest the card gets (money and VIP row both shown) decides when a small screen shrinks it. The longest
	-- texts stand in until a report arrives, so UI/UiChecker measures real widths (it counts empty text as no room);
	-- `show` writes the real ones.
	amount.Text = "+$888M"
	timeLine.Text = "You were away 8h+"
	vipText.Text = Away.vipText(Balance.Away.vipLineMax)
	local tallest = arrange(true, true)
	Style.fit(panel, PANEL_WIDTH + UiKit.CLOSE_SIZE, tallest + 2 * UiKit.PLAQUE_HEIGHT)
end

function WelcomeBack.start()
	local player = Players.LocalPlayer
	gui = Style.screen("WelcomeBack")
	-- A number no other screen uses (a tie draws in any order): over the HUD (3), under everything the player can
	-- open while it is up (Move On and the dialogue 5, the shop 7, the panels at 10+), so the shop never opens hidden
	-- behind it. `busy` keeps it from opening over any of them.
	gui.DisplayOrder = 4
	gui.Enabled = false
	local canvas = Style.canvas(gui)
	build(canvas)
	gui.Parent = player:WaitForChild("PlayerGui")

	Remotes.event("AwayReport").OnClientEvent:Connect(function(report: unknown)
		if typeof(report) == "table" then
			local fields = report :: any
			accept(fields.seconds, fields.cash, fields.vip)
		end
	end)
	local function fromAttribute()
		local value = player:GetAttribute("AwayReport")
		if typeof(value) == "string" then
			local parts = string.split(value, ",")
			accept(tonumber(parts[1]), tonumber(parts[2]), tonumber(parts[3]))
		end
	end
	player:GetAttributeChangedSignal("AwayReport"):Connect(fromAttribute)
	fromAttribute()
end

return WelcomeBack
