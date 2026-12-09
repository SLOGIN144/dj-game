--!strict
-- The HUD: cash and income per second in a panel at the top, the active hype or star DJ
-- set with its timer under it, a banner while an event needs the player, and a floating "+$"
-- when cash comes in. Values come from the server through Player attributes and the player's
-- plot attributes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Booking = require(ReplicatedStorage.Shared.Economy.Booking)
local BoostRules = require(ReplicatedStorage.Shared.Economy.Boost)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local OwnPlot = require(script.Parent.Parent.Controllers.OwnPlot)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sfx = require(script.Parent.Parent.Controllers.Sfx)
local Style = require(script.Parent.Style)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)
local WishConfig = require(ReplicatedStorage.Shared.Config.Wishes)

local Hud = {}

local FLOAT = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local REFRESH = 0.1 -- seconds between boost timer updates

-- Design px (Style.canvas; 01-hud.png and 11-hud-phone.png, reference px x2, measured from under the top bar).
local MONEY_TOP = 12 -- the coin's top
local PHONE_MONEY_LEFT = 110 -- on a phone the money sits right of the gear, not centred (11-hud-phone.png)
local SET_MONEY_RIGHT = 52 -- during a DJ set the money sits top right (09-dj-set.png)
local SET_MONEY_TOP = 24
local BADGE_GAP = 16
local TOAST_TOP = 14 -- the toast, top right
local PHONE_TOAST_TOP = 108 -- on a phone, under the money
local TOAST_SECONDS = 3
-- The hype panel, centred under the money; wider while the luck is shown ("x3 HYPE  x2.5 LUCK  120s"). The goal
-- tracker on the left ends at x 542, so half the wide panel must stay under 720 (half a 4:3 tablet's canvas) minus that
-- (docs/traps.md, "Luck beside the hype").
local BOOST_WIDTH = 260
local BOOST_WIDE = 340
local BOOST_HEIGHT = 52

local NOTICE_TITLES: { [string]: string } = {
	speaker = "Speaker blown!",
	photographer = "Photographer at the decks!",
}
-- The line under the heading, one line of up to about 40 letters.
local NOTICES: { [string]: string } = {
	speaker = "Hold Fix on it to repair it.",
	photographer = "Catch the next drop.",
}
local MISSED: { [string]: string } = {
	photographer = "The photographer left. Next time!",
}

local gui: ScreenGui
local canvas: Frame
local floating = 0 -- floats on screen right now, so new ones stack under them
-- While the owner plays a DJ set the star DJ line and the event banner stay hidden: on a phone they would sit
-- over the lanes (Hud.setHidden).
local held = false
local starSetPanel: Frame? = nil
local noticePanel: Frame? = nil
local noticeActive = false
local moneyFrame: Frame? = nil
local guestsLabel: TextLabel? = nil
local badgeFrame: Frame? = nil
local toastPanel: Frame? = nil
local toastTitle: TextLabel? = nil
local toastDetail: TextLabel? = nil
local toastToken = 0
local boostPanel: Frame? = nil

local function number(value: unknown): number
	return if typeof(value) == "number" then value else 0
end

-- Floating text that rises from `position` and fades out. Several at once stack.
function Hud.float(text: string, colour: Color3, position: UDim2?)
	local start = (position or UDim2.new(0.5, -200, 0, 150)) + UDim2.fromOffset(0, floating * 44)
	floating += 1
	local popup = Style.label(canvas, "Float", text, UDim2.fromOffset(400, 40), start, colour)
	popup.TextStrokeTransparency = 0.5
	local tween = TweenService:Create(popup, FLOAT, {
		Position = popup.Position - UDim2.fromOffset(0, 40),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	tween.Completed:Connect(function()
		floating -= 1
		popup:Destroy()
	end)
	tween:Play()
end

-- Hides the star DJ line and the event banner while the owner plays a DJ set (Controllers/SetPlay), and
-- brings them back after; the cash and the hype stay.
function Hud.setHidden(hide: boolean)
	held = hide
	local starSet, notice = starSetPanel, noticePanel
	if starSet then
		Style.hold(starSet, hide)
		if hide then
			starSet.Visible = false -- the refresh shows it again when it's released
		end
	end
	if notice then
		Style.hold(notice, hide)
		notice.Visible = noticeActive and not hide
	end
	-- The money counter moves to the top right (the DJ set's strip uses the middle and the left), without the
	-- guests line and the floor badge.
	Hud.place()
	if toastPanel then
		Style.hold(toastPanel, hide)
		if hide then
			toastPanel.Visible = false
		end
	end
	if boostPanel then
		Style.hold(boostPanel, hide) -- the set's own combo dial says it; the refresh keeps it hidden
	end
	if guestsLabel then
		-- Not on a phone: the money sits by the goal there and the line would run into it.
		guestsLabel.Visible = not hide and not Style.isPhone()
	end
	if badgeFrame and hide then
		badgeFrame.Visible = false -- the refresh shows it again when it's released
	end
end

-- The HUD's ScreenGui, for other panels that sit in it.
function Hud.gui(): ScreenGui
	return gui
end

-- Puts the money and the toast where the screen and the moment want them: centred at the top, right of the gear
-- on a phone, top right during a DJ set.
function Hud.place()
	local money = moneyFrame
	if not money then
		return
	end
	local phone = Style.isPhone()
	if held then
		money.AnchorPoint = Vector2.new(1, 0)
		money.Position = UDim2.new(1, -SET_MONEY_RIGHT, 0, SET_MONEY_TOP)
	elseif phone then
		money.AnchorPoint = Vector2.new(0, 0)
		money.Position = UDim2.fromOffset(PHONE_MONEY_LEFT, MONEY_TOP)
	else
		money.AnchorPoint = Vector2.new(0.5, 0)
		money.Position = UDim2.new(0.5, 0, 0, MONEY_TOP)
	end
	local top = if phone then PHONE_TOAST_TOP else TOAST_TOP
	for _, panel in { toastPanel, noticePanel } do
		if panel then
			panel.Position = UDim2.new(1, -UiKit.EDGE, 0, top)
		end
	end
end

-- The kit toast at the top right for a few seconds (01-hud.png "Upgrade bought!"): a green check, a bold line and
-- a detail line.
function Hud.toast(title: string, detail: string)
	local toast, line, info = toastPanel, toastTitle, toastDetail
	if not toast or not line or not info then
		return
	end
	line.Text = title
	info.Text = detail
	toast.Visible = not held and not noticeActive
	toastToken += 1
	local mine = toastToken
	task.delay(TOAST_SECONDS, function()
		if toastToken == mine then
			toast.Visible = false
		end
	end)
end

function Hud.start()
	local player = Players.LocalPlayer

	gui = Style.screen("Hud")
	canvas = Style.canvas(gui)

	-- The money stays on screen all the time, so it has no panel of its own: the kit's money counter (a coin
	-- on a slim pill) and the floor badge beside it, one row that hugs them.
	local money = Instance.new("Frame")
	money.Name = "Money"
	money.AnchorPoint = Vector2.new(0.5, 0)
	money.Position = UDim2.new(0.5, 0, 0, MONEY_TOP)
	money.Size = UDim2.fromOffset(0, UiKit.COIN_SIZE)
	money.BackgroundTransparency = 1
	money.Parent = canvas
	moneyFrame = money
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, BADGE_GAP)
	row.Parent = money
	local counter, cash, income = Style.moneyCounter(money, "Counter")
	counter.LayoutOrder = 1
	-- The row's own size, worked out rather than automatic, so the UI checker can place it.
	local function fitRow()
		money.Size = UDim2.fromOffset(counter.Size.X.Offset + BADGE_GAP + UiKit.BADGE_SIZE, UiKit.COIN_SIZE)
	end
	counter:GetPropertyChangedSignal("Size"):Connect(fitRow)
	-- The floor the player's tower is on (the plot's "Floor" attribute, World/PlotView); hidden until known.
	local badge, badgeNumber = Style.floorBadge(money, "Floor", "1", UiKit.BADGE_SIZE)
	badge.LayoutOrder = 2
	badge.Visible = false
	badgeFrame = badge
	fitRow()
	-- Under the coin: the guests in the room and how many it holds (Services/Door), so buying equipment shows it
	-- makes room. Not in the reference; it is the game's own line.
	local guests = Style.label(
		counter,
		"Guests",
		"",
		UDim2.fromOffset(240, 22),
		UDim2.fromOffset(UiKit.COIN_SIZE / 2 + 20, UiKit.COIN_SIZE + 2),
		Style.TEXT,
		Style.BODY
	)
	guestsLabel = guests
	guests.Visible = not held and not Style.isPhone()
	Style.onResize(function()
		guests.Visible = not held and not Style.isPhone()
	end)
	guests.TextScaled = false
	guests.TextSize = UiKit.MIN_TEXT
	guests.TextXAlignment = Enum.TextXAlignment.Left

	local function update()
		cash.Text = Format.money(number(player:GetAttribute("Cash")))
		income.Text = (string.gsub(Format.rate(number(player:GetAttribute("Income"))), "/s$", " / s"))
	end
	player:GetAttributeChangedSignal("Cash"):Connect(update)
	player:GetAttributeChangedSignal("Income"):Connect(update)
	update()

	-- A star DJ's set (it takes the boost's place: the two never stack).
	local starSet =
		Style.panel(canvas, "StarSet", UDim2.fromOffset(440, 52), UDim2.new(0.5, 0, 0, 140), Vector2.new(0.5, 0))
	local starStroke = Style.outline(starSet, Style.GOLD)
	starSet.Visible = false
	starSetPanel = starSet
	local starText = Style.label(starSet, "Text", "", UDim2.new(1, -24, 1, -12), UDim2.fromOffset(12, 6), Style.GOLD)
	local noticeText: TextLabel
	local noticeBase = ""
	local noticeEndsAt: number? = nil

	-- The hype and how long it has left.
	local boost = Style.panel(
		canvas,
		"Boost",
		UDim2.fromOffset(BOOST_WIDTH, BOOST_HEIGHT),
		UDim2.new(0.5, 0, 0, 140),
		Vector2.new(0.5, 0)
	)
	Style.outline(boost, Style.GOLD)
	boost.Visible = false
	boostPanel = boost
	local boostText = Style.label(boost, "Text", "", UDim2.new(1, -24, 1, -12), UDim2.fromOffset(12, 6), Style.GOLD)
	local sinceRefresh = 0
	RunService.Heartbeat:Connect(function(dt)
		sinceRefresh += dt
		if sinceRefresh < REFRESH then
			return
		end
		sinceRefresh = 0
		local plot = OwnPlot.get()
		local room = if plot then number(plot:GetAttribute("Capacity")) else 0
		guests.Text = if room > 0
			then string.format("Guests %d/%d", number(plot and plot:GetAttribute("Guests")), room)
			else ""
		local floorNumber = if plot then plot:GetAttribute("Floor") else nil
		badge.Visible = typeof(floorNumber) == "number" and not held
		if typeof(floorNumber) == "number" then
			badgeNumber.Text = tostring(floorNumber)
		end
		local multiplier = if plot then number(plot:GetAttribute("Boost")) else 0
		local left = if plot then number(plot:GetAttribute("BoostEndsAt")) - workspace:GetServerTimeNow() else 0
		boost.Visible = multiplier > 1 and left > 0 and not held
		if boost.Visible then
			-- The luck the hype gives the door (plot attribute "BoostLuck", Services/Decks); 0 when there is none.
			local luck = if plot then number(plot:GetAttribute("BoostLuck")) else 0
			boostText.Text = BoostRules.hudText(multiplier, luck, math.ceil(left))
			boost.Size = UDim2.fromOffset(if luck > 1 then BOOST_WIDE else BOOST_WIDTH, BOOST_HEIGHT)
		end
		-- A star DJ's guest set and how long it has left.
		local djId = if plot then plot:GetAttribute("StarDj") else nil
		local dj = if typeof(djId) == "string" then Booking.find(djId) else nil
		local setLeft = if plot then number(plot:GetAttribute("StarDjEndsAt")) - workspace:GetServerTimeNow() else 0
		starSet.Visible = not held and dj ~= nil and setLeft > 0
		if dj and starSet.Visible then
			starText.Text = string.format(
				"%s  x%s  %d:%02d",
				string.upper(dj.name),
				tostring(dj.multiplier),
				math.floor(setLeft / 60),
				math.ceil(setLeft) % 60
			)
			starStroke.Color = dj.colour
			starText.TextColor3 = dj.colour
		end
		if noticeEndsAt then
			local seconds = math.max(0, math.ceil(noticeEndsAt - os.clock()))
			noticeText.Text = noticeBase .. "  " .. seconds .. "s"
		end
	end)

	-- A banner while an event needs the player, with how long is left for the photographer.
	-- A kit toast: the heading on top, the instruction and the seconds left under it.
	local notice, noticeTitle, detail = Style.toast(canvas, "Notice", "", "")
	notice.AnchorPoint = Vector2.new(1, 0)
	Style.outline(notice, Style.WARN)
	noticeTitle.TextColor3 = Style.WARN
	local disc = notice:FindFirstChild("Check") :: Frame?
	if disc then
		-- A warning, not a tick: an orange disc with an exclamation mark.
		Style.tile(disc, "main")
		local tick = disc:FindFirstChild("Icon")
		if tick then
			tick:Destroy()
		end
		local mark = Style.label(disc, "Mark", "!", UDim2.fromScale(0.6, 0.7), UDim2.fromScale(0.2, 0.15), Style.TEXT)
		mark.ZIndex = 2
	end
	notice.Visible = false
	noticePanel = notice

	-- The toast for a purchase (Hud.toast), in the same spot.
	local toast, toastLine, toastInfo = Style.toast(canvas, "Toast", "", "")
	toast.AnchorPoint = Vector2.new(1, 0)
	toast.Visible = false
	toastPanel, toastTitle, toastDetail = toast, toastLine, toastInfo
	Hud.setHidden(held)
	Style.onResize(Hud.place)
	noticeText = detail
	noticeText.TextWrapped = false
	Remotes.event("EventNotice").OnClientEvent
		:Connect(function(kind: unknown, active: unknown, tip: unknown, seconds: unknown)
			if typeof(kind) ~= "string" or not NOTICES[kind] then
				return
			end
			if active == true then
				noticeBase = NOTICES[kind]
				noticeTitle.Text = NOTICE_TITLES[kind] or ""
				noticeText.Text = noticeBase
				noticeEndsAt = if typeof(seconds) == "number" and seconds > 0 then os.clock() + seconds else nil
				noticeActive = true
				notice.Visible = not held
				toast.Visible = false
				Sfx.play(if kind == "speaker" then "speakerBlow" else "notice")
				return
			end
			noticeActive = false
			notice.Visible = false
			noticeEndsAt = nil
			local paid = typeof(tip) == "number" and tip > 0
			if kind == "speaker" and paid then
				Sfx.play("fix")
			elseif kind == "photographer" and paid then
				Sfx.play("camera")
			elseif not paid and MISSED[kind] then
				Hud.float(MISSED[kind], Style.MUTED)
			end
		end)

	-- "+$X" rises from under the panel when collecting.
	Remotes.event("Collected").OnClientEvent:Connect(function(amount: unknown)
		if typeof(amount) == "number" then
			Hud.float("+" .. Format.money(amount), Style.GOOD)
			Sfx.play("cash")
		end
	end)

	-- A guest's wish comes up, and is granted (Services/Wishes, the bubble over the guest is in
	-- Controllers/Guests).
	task.spawn(function()
		local plot = OwnPlot.wait()
		local granted = plot:GetAttribute("WishCount")
		plot:GetAttributeChangedSignal("Wish"):Connect(function()
			local kind = plot:GetAttribute("Wish")
			local wish = if typeof(kind) == "string" then WishConfig[kind] else nil
			if wish then
				Hud.float("A guest wants: " .. wish.text, Style.GOLD)
			end
		end)
		plot:GetAttributeChangedSignal("WishCount"):Connect(function()
			local count = plot:GetAttribute("WishCount")
			if typeof(count) == "number" and typeof(granted) == "number" and count > granted then
				Hud.float("Wish granted!", Style.GOOD)
			end
			granted = count
		end)
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
end

return Hud
