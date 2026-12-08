--!strict
-- The guest list and the make-room panel (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md, "The loop"
-- steps 3 and 7), and the rare-guest announcements.
--   - Guest list: every guest inside, the rarest first, each with its rarity, role, home floor and $/s and a SEND HOME
--     button (a rare-or-better guest asks twice: the button turns into SURE?), and the odds at the door. Opened from
--     the front desk panel's Guests row or the G key (UI/FrontDeskHud).
--   - Make-room panel: opens when the server says the club is full and the owner pressed E (the remote "MakeRoomAsk"):
--     the newcomer on top, the owner's guests weakest first with what a swap changes, the weakest highlighted; SEND HOME
--     lets the newcomer in, TURN AWAY sends the newcomer off.
--   - Notices: a line in the rarity's colour and a sound when a rare-or-better guest joins a line ("GuestNotice").
-- Every number the player sees comes from Util/GuestView; every action only asks the server (the server decides:
-- Services/Door checks the owner, that the guest exists, and the rate).
-- Built through Style (the roblox-ui skill): checked by UI/UiChecker at four screen sizes. Mouse, touch, keyboard and
-- gamepad all work (see the make-room section for keys). A menu owns its keys while it is open (vault: Input -
-- UserInputService and ContextActionService): they are bound only then, at a priority above the game's, and unbound on
-- every way out. The rows are rebuilt only while a panel is open; nothing runs per frame.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local GuestIncome = require(ReplicatedStorage.Shared.Economy.GuestIncome)
local GuestLine = require(ReplicatedStorage.Shared.Economy.GuestLine)
local GuestRarity = require(ReplicatedStorage.Shared.Config.GuestRarity)
local GuestRoll = require(ReplicatedStorage.Shared.Economy.GuestRoll)
local GuestTag = require(script.Parent.GuestTag)
local GuestView = require(ReplicatedStorage.Shared.Util.GuestView)
local Hud = require(script.Parent.Hud)
local OwnPlot = require(script.Parent.Parent.Controllers.OwnPlot)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sfx = require(script.Parent.Parent.Controllers.Sfx)
local Style = require(script.Parent.Style)
local Types = require(ReplicatedStorage.Shared.Types)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)
local View = require(ReplicatedStorage.Shared.Config.GuestView)

local GuestList = {}

-- Design px (Style.canvas), laid out like UI/DjBoard's panel.
local PANEL_WIDTH = 1160
local PAD = UiKit.PANEL_PAD
local SUBTITLE_TOP = 40
local LIST_TOP = 104
local BOTTOM = 28
local SEND_WIDTH = 230 -- SEND HOME, SURE?
local FEW_BOTTOM = 28

type Shell = {
	gui: ScreenGui,
	panel: Frame,
	list: ScrollingFrame,
	listTop: number,
	tightTop: number, -- where the list starts instead when the screen is too short for `listTop` (a phone held sideways)
	caption: TextLabel?, -- a line over the list that is left out then
	bottom: number,
	count: number, -- the rows the list holds now
}

local listShell: Shell
local listLine: TextLabel
local listEmpty: TextLabel
local previewing = false -- UI/UiChecker fills both panels with sample guests (GuestList.preview)

local function plotText(plot: Model, name: string): string
	local value = plot:GetAttribute(name)
	return if typeof(value) == "string" then value else ""
end

local function plotNumber(plot: Model, name: string): number
	local value = plot:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

-- The guests inside the owner's club now (or the sample guests while UI/UiChecker previews).
local function insideNow(): { Types.Guest }
	if previewing then
		return GuestList.sampleInside()
	end
	local plot = OwnPlot.get()
	return if plot then GuestLine.decode(plotText(plot, "InsideGuests")) else {}
end

-- A list panel's size follows its rows (as in UI/DjBoard), and it sits under the HUD. On a screen too narrow for
-- PANEL_WIDTH the panel is narrower; it is not scaled down (Style.fit), because a scaled panel takes its buttons under
-- the smallest touch size (UiKit.MIN_BUTTON) and its text under the smallest readable size (UiKit.MIN_TEXT_PHONE) in
-- real pixels, which is what the UI checker counts. Where even one row under `listTop` would not fit under the HUD
-- (the smallest phone), the list starts at `tightTop` and the caption is left out.
local function layout(shell: Shell)
	local count = shell.count
	local content = count * UiKit.ROW_HEIGHT
		+ math.max(count - 1, 0) * UiKit.ROW_GAP
		+ Style.OUTLINE * 2
		+ UiKit.ROW_SHADOW
		+ 2
	local size = Style.designSize()
	local room = size.Y - Style.panelTop() - 24
	local width = math.min(PANEL_WIDTH, size.X - 2 * UiKit.PANEL_FIT_MARGIN)
	local tight = room < shell.listTop + UiKit.ROW_HEIGHT + shell.bottom
	local listTop = if tight then shell.tightTop else shell.listTop
	local height = math.max(math.min(listTop + content + shell.bottom, room), listTop + UiKit.ROW_HEIGHT + shell.bottom)
	shell.panel.Size = UDim2.fromOffset(width, height)
	shell.panel.Position = UDim2.new(0.5, 0, 0, Style.panelTop() + height / 2)
	shell.list.Position = UDim2.fromOffset(PAD - 4, listTop)
	shell.list.Size = UDim2.new(0, width - 2 * PAD + 14, 1, -(listTop + shell.bottom))
	if shell.caption then
		shell.caption.Visible = not tight
	end
end

-- A screen with a big panel, a title plaque, a close button and a list under `listTop`.
local function makeShell(name: string, title: string, titleWidth: number, listTop: number, bottom: number): Shell
	local gui = Style.screen(name)
	gui.Enabled = false
	gui.DisplayOrder = 10 -- like the DJ board: over the HUD, under nothing the player opens on top
	local canvas = Style.canvas(gui)
	local panel =
		Style.panel(canvas, "Panel", UDim2.fromOffset(PANEL_WIDTH, 400), UDim2.new(), Vector2.new(0.5, 0.5), true)
	Style.title(panel, title, titleWidth)
	local list = Style.list(
		panel,
		"List",
		UDim2.fromOffset(PAD - 4, listTop),
		UDim2.new(0, PANEL_WIDTH - 2 * PAD + 14, 1, -(listTop + bottom))
	)
	local shell: Shell =
		{ gui = gui, panel = panel, list = list, listTop = listTop, tightTop = listTop, bottom = bottom, count = 0 }
	Style.onResize(function()
		layout(shell)
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return shell
end

local function clearRows(list: ScrollingFrame)
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

-- One guest as a list row (Style.listRow, like the shop's): tile, the title in the rarity's colour, the home floor,
-- what it earns in the price pill, and a SEND HOME button. A special guest's row has the rarity's outline. `extra`
-- (what a swap changes, "weakest", "at the door") goes before the home floor: on a narrow screen the end of the line
-- is cut off, and the choice needs `extra` more than the floor.
local function addRow(list: Instance, guest: Types.Guest, order: number, extra: string?): Style.ListRow
	local tier = GuestRarity.byId[guest.rarity]
	local tag = GuestView.tag(guest)
	local parts = Style.listRow(
		list,
		"Guest" .. guest.id,
		order,
		tag.title,
		if extra then extra .. "  ·  " .. tag.detail else tag.detail,
		"person",
		View.tilePaints[guest.rarity]
	)
	parts.title.TextColor3 = tier.colour
	-- The pill is 156 px wide: "$52.7K/s" at 20 px fits beside the coin.
	parts.amount.TextSize = 20
	parts.amount.Text = tag.rate
	Style.setAffordable(parts.amount, true)
	Style.rowButtonWidth(parts, SEND_WIDTH)
	parts.buy.Text = "SEND HOME"
	Style.setKind(parts.buy, "neutral")
	if guest.rarity ~= "common" then
		Style.outline(parts.row, tier.colour)
	end
	return parts
end

-- A "SEND HOME" button back to rest after a press that was not followed through.
local function rest(button: TextButton)
	if button.Parent then
		button.Text = "SEND HOME"
		Style.setKind(button, "neutral")
	end
end

-- Sends a guest home from the list: a rare-or-better guest asks twice (the button turns into SURE? for a few seconds).
local armedUntil: { [number]: number } = {}

local function pressSendHome(guest: Types.Guest, button: TextButton)
	if GuestView.needsConfirm(guest) and (armedUntil[guest.id] or 0) < os.clock() then
		armedUntil[guest.id] = os.clock() + View.confirmSeconds
		button.Text = "SURE?"
		Style.setKind(button, "danger")
		task.delay(View.confirmSeconds, function()
			if (armedUntil[guest.id] or 0) <= os.clock() then
				rest(button)
			end
		end)
		return
	end
	armedUntil[guest.id] = nil
	Sfx.play("click")
	button.Text = "..."
	Style.setKind(button, "disabled")
	Remotes.event("SendHome"):FireServer(guest.id)
	-- If the server says no (it rate-limits), the row stays; give the button back after a moment.
	task.delay(2, function()
		rest(button)
	end)
end

-- The odds line and the count under the title: "7 of 10 inside  ·  At the door: Common 80%  ·  Rare 15%  ·  ...".
local function summaryText(count: number): string
	local plot = OwnPlot.get()
	local capacity = if plot then plotNumber(plot, "Capacity") else count
	local floor = if plot then PlotSpace.floorNumber(PlotSpace.locationId(plot)) else nil
	local inside = string.format("%d of %d inside", count, math.max(capacity, count))
	-- The control group of the stranger test (every guest common) sees no odds line (contract: "RarityOn", plan 6).
	if plot and plot:GetAttribute("RarityOn") == false then
		return inside
	end
	local luck = if plot and plotNumber(plot, "BoostLuck") > 1 then plotNumber(plot, "BoostLuck") else 1
	local odds = GuestRoll.odds(floor or 1, luck)
	return string.format("%s  ·  At the door: %s", inside, GuestView.oddsLine(odds))
end

-- Whether the player's last input was a gamepad's: only then a button is selected for them (a selected button shows a
-- selection box that a mouse or a finger does not need).
local function usingGamepad(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end

local listButtons: { TextButton } = {} -- SEND HOME of each row, in the order of the rows

-- Builds the rows again. That destroys the buttons, and a gamepad's selection goes with them: it is put back on the
-- same place in the list (`place` when given, else where the selection was). The SURE? of a button that is gone is
-- forgotten with it, so the next press on the new button asks again.
local function fillList(place: number?)
	local inside = insideNow()
	local keep = place
	local selected = GuiService.SelectedObject
	if not keep and selected and selected:IsDescendantOf(listShell.list) then
		local row = selected.Parent
		keep = if row and row:IsA("GuiObject") then row.LayoutOrder else 1
	end
	table.clear(armedUntil)
	clearRows(listShell.list)
	table.clear(listButtons)
	for order, guest in GuestView.drawOrder(inside) do
		local parts = addRow(listShell.list, guest, order)
		table.insert(listButtons, parts.buy)
		parts.buy.Activated:Connect(function()
			pressSendHome(guest, parts.buy)
		end)
	end
	listShell.count = #inside
	listEmpty.Visible = #inside == 0
	listLine.Text = summaryText(#inside)
	layout(listShell)
	if keep and #listButtons > 0 then
		GuiService.SelectedObject = listButtons[math.clamp(keep, 1, #listButtons)]
	end
end

function GuestList.isOpen(): boolean
	return listShell ~= nil and listShell.gui.Enabled
end

-- Backspace or the gamepad's B closes the list, bound only while it is open and above the game's own keys.
local function onListKey(_name: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	GuestList.close()
	return Enum.ContextActionResult.Sink
end

function GuestList.open()
	if GuestList.isOpen() then
		return
	end
	GuestList.closeMakeRoom()
	GuestTag.hold(true)
	listShell.gui.Enabled = true
	ContextActionService:BindActionAtPriority(
		"GuestListKeys",
		onListKey,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.Backspace,
		Enum.KeyCode.ButtonB
	)
	-- A gamepad starts on the first row (the rarest guest); without one the list has no selection.
	fillList(if usingGamepad() then 1 else nil)
end

function GuestList.close()
	if listShell.gui.Enabled then
		listShell.gui.Enabled = false
		ContextActionService:UnbindAction("GuestListKeys")
		GuestTag.hold(false)
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(listShell.gui) then
			GuiService.SelectedObject = nil
		end
		table.clear(armedUntil)
	end
end

-- Stand-ins for UI/UiChecker, so the panels are checked full of rows: one guest of every rarity and a dozen commons,
-- so the list also scrolls.
function GuestList.sampleInside(): { Types.Guest }
	local list: { Types.Guest } = {}
	local id = 0
	for _, tier in GuestRarity.tiers do
		id += 1
		table.insert(
			list,
			{ id = id, floor = 1, rarity = tier.id, role = if tier.id == "common" then 0 else 1, look = id }
		)
	end
	for _ = 1, 12 do
		id += 1
		table.insert(list, { id = id, floor = 1, rarity = "common", role = 0, look = (id - 1) % 20 + 1 })
	end
	return list
end

-- The notices: a rare-or-better guest joined a line (the server sends legendary and secret to everyone).
local function onNotice(payload: unknown)
	if type(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	if data.kind ~= "joined" then
		return
	end
	local guest = GuestView.validGuest(data.guest)
	if not guest then
		return
	end
	local owner = data.owner
	local isPlayer = typeof(owner) == "Instance" and owner:IsA("Player")
	local mine = isPlayer and owner == Players.LocalPlayer
	local name = if isPlayer then (owner :: Player).DisplayName else "someone"
	local text = GuestView.noticeLine(guest, name, mine)
	if text == "" then
		return
	end
	Hud.float(text, GuestRarity.byId[guest.rarity].colour)
	local sound = GuestView.noticeSound(guest.rarity)
	if sound then
		Sfx.play(sound)
	end
end

-- The make-room panel -------------------------------------------------------------------------------------------

local NEWCOMER_TOP = 96
local CAPTION_TOP = NEWCOMER_TOP + UiKit.ROW_HEIGHT + 8
local ROOM_LIST_TOP = CAPTION_TOP + 34
local ROOM_BOTTOM = UiKit.BUTTON_HEIGHT + 40 -- the TURN AWAY button and its gaps

local roomShell: Shell
local roomRow: Frame? = nil -- the newcomer's row
local newcomer: Types.Guest? = nil -- who is at the door
local rowButtons: { TextButton } = {} -- SEND HOME of each row, weakest first
local rowGuests: { Types.Guest } = {}
local highlight = 1
local roomKey = "" -- the club's InsideGuests as the rows were built from it (followDoor builds again only when it changes)
local openedAt = 0
local roomPending = false -- a choice was sent; ignore presses until the panel is closed

local function isRoomOpen(): boolean
	return roomShell ~= nil and roomShell.gui.Enabled
end

-- Scrolls the list so the highlighted row shows.
local function reveal(button: GuiObject)
	local row = button.Parent
	if not row or not row:IsA("GuiObject") then
		return
	end
	local list = roomShell.list
	local top = row.AbsolutePosition.Y - list.AbsolutePosition.Y + list.CanvasPosition.Y
	local bottom = top + row.AbsoluteSize.Y
	local window = list.AbsoluteWindowSize.Y
	if top < list.CanvasPosition.Y then
		list.CanvasPosition = Vector2.new(0, top)
	elseif bottom > list.CanvasPosition.Y + window then
		list.CanvasPosition = Vector2.new(0, bottom - window)
	end
end

local function setHighlight(index: number)
	if #rowButtons == 0 then
		return
	end
	highlight = math.clamp(index, 1, #rowButtons)
	for place, button in rowButtons do
		Style.select(button, place == highlight)
		Style.setKind(button, if place == 1 then "primary" else "neutral")
	end
	reveal(rowButtons[highlight])
end

local function closeRoom()
	if isRoomOpen() then
		roomShell.gui.Enabled = false
		GuestTag.hold(false)
		ContextActionService:UnbindAction("MakeRoomKeys")
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(roomShell.gui) then
			GuiService.SelectedObject = nil
		end
	end
	newcomer = nil
end

-- Lets the newcomer in and sends `guest` home (nil: turn the newcomer away, sendHomeId 0): the server decides.
local function choose(guest: Types.Guest?)
	local who = newcomer
	if roomPending or not who then
		return
	end
	roomPending = true
	Sfx.play("click")
	-- (newcomerId, sendHomeId): the server drops the answer if the first in line is no longer this newcomer.
	Remotes.event("MakeRoom"):FireServer(who.id, if guest then guest.id else 0)
	closeRoom()
end

local function confirm()
	if os.clock() - openedAt < View.armSeconds or #rowGuests == 0 then
		return -- too soon after opening, or nobody to send home (Enter never turns the newcomer away)
	end
	choose(rowGuests[highlight])
end

-- The newcomer on top (a row without a button), your guests below, weakest first, each with what a swap changes.
local function fillRoom()
	local inside = insideNow() -- the sample guests while UI/UiChecker previews
	local who = newcomer
	if not who then
		return
	end
	if roomRow then
		roomRow:Destroy()
		roomRow = nil
	end
	local top = addRow(roomShell.panel, who, 1, "at the door")
	top.row.Position = UDim2.fromOffset(PAD, NEWCOMER_TOP)
	top.row.Size = UDim2.new(1, -2 * PAD, 0, UiKit.ROW_HEIGHT)
	top.buy.Visible = false
	top.price.Position = UDim2.new(1, -UiKit.ROW_RIGHT, 0.5, 0)
	roomRow = top.row

	clearRows(roomShell.list)
	table.clear(rowButtons)
	table.clear(rowGuests)
	for order, guest in GuestIncome.weakestFirst(inside) do
		local gain = GuestView.gainText(GuestView.swapGain(who, guest))
		local parts =
			addRow(roomShell.list, guest, order, "swap " .. gain .. if order == 1 then "  ·  weakest" else "")
		table.insert(rowButtons, parts.buy)
		table.insert(rowGuests, guest)
		parts.buy.SelectionGained:Connect(function()
			highlight = order
		end)
		parts.buy.Activated:Connect(function()
			choose(guest)
		end)
	end
	roomShell.count = #inside
	layout(roomShell)
	setHighlight(math.min(highlight, math.max(#rowButtons, 1)))
	local plot = OwnPlot.get()
	roomKey = if plot and not previewing then plotText(plot, "InsideGuests") else ""
	-- The rows are new buttons, so a gamepad's selection goes back on the highlighted one.
	if not previewing and usingGamepad() and rowButtons[highlight] then
		GuiService.SelectedObject = rowButtons[highlight]
	end
end

local function onRoomKey(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.Up then
		setHighlight(highlight - 1)
	elseif key == Enum.KeyCode.Down then
		setHighlight(highlight + 1)
	elseif key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter then
		confirm()
	elseif key == Enum.KeyCode.Backspace or key == Enum.KeyCode.ButtonB then
		closeRoom()
	else
		return Enum.ContextActionResult.Pass
	end
	return Enum.ContextActionResult.Sink
end

local function openRoom(who: Types.Guest)
	GuestList.close()
	newcomer = who
	roomPending = false
	if not isRoomOpen() then
		openedAt = os.clock()
		highlight = 1
		GuestTag.hold(true)
		roomShell.gui.Enabled = true
		ContextActionService:BindActionAtPriority(
			"MakeRoomKeys",
			onRoomKey,
			false,
			Enum.ContextActionPriority.High.Value,
			Enum.KeyCode.Up,
			Enum.KeyCode.Down,
			Enum.KeyCode.Return,
			Enum.KeyCode.KeypadEnter,
			Enum.KeyCode.Backspace,
			Enum.KeyCode.ButtonB
		)
	end
	fillRoom()
end

-- The panel follows the door: it closes when the newcomer is no longer first in line or the club has room again,
-- and its rows follow who is inside. The rows are built again only when somebody inside changed: a guest joining the
-- back of the line must not take the button from under a finger, a click or a gamepad's selection.
local function followDoor(plot: Model)
	if not isRoomOpen() or not newcomer or previewing then
		return
	end
	local line = GuestLine.decode(plotText(plot, "LineGuests"))
	local full = plotNumber(plot, "Guests") >= plotNumber(plot, "Capacity")
	if not line[1] or line[1].id ~= newcomer.id or not full then
		closeRoom()
		return
	end
	if plotText(plot, "InsideGuests") ~= roomKey then
		fillRoom()
	end
end

function GuestList.closeMakeRoom()
	closeRoom()
end

local function buildRoom()
	roomShell = makeShell("MakeRoom", "MAKE ROOM", 300, ROOM_LIST_TOP, ROOM_BOTTOM)
	Style.closeButton(roomShell.panel).Activated:Connect(closeRoom)
	local line = Style.subtitle(roomShell.panel, "The club is full. Send one guest home to let the newcomer in.")
	line.Position = UDim2.fromOffset(PAD, SUBTITLE_TOP)
	line.Size = UDim2.new(1, -2 * PAD - UiKit.CLOSE_SIZE, 0, 48)
	line.TextSize = UiKit.DETAIL_SIZE
	local caption = Style.label(
		roomShell.panel,
		"Caption",
		"YOUR GUESTS, WEAKEST FIRST",
		UDim2.new(1, -2 * PAD, 0, 26),
		UDim2.fromOffset(PAD, CAPTION_TOP),
		Style.MUTED,
		Style.BODY_BOLD
	)
	caption.TextScaled = false
	caption.TextSize = UiKit.CAPTION
	caption.TextXAlignment = Enum.TextXAlignment.Left
	-- The first row says "weakest" itself, so on the smallest phone the caption makes room for the list.
	roomShell.caption = caption
	roomShell.tightTop = CAPTION_TOP
	local away = Style.button(
		roomShell.panel,
		"TurnAway",
		"TURN AWAY",
		UDim2.fromOffset(300, UiKit.BUTTON_HEIGHT),
		UDim2.new(0.5, 0, 1, -FEW_BOTTOM),
		"danger"
	)
	away.AnchorPoint = Vector2.new(0.5, 1)
	away.Activated:Connect(function()
		choose(nil)
	end)
end

-- Fills both panels with sample guests, for UI/UiChecker (and a screenshot): opens nothing.
function GuestList.preview(on: boolean)
	previewing = on
	if on then
		newcomer = { id = 99, floor = 3, rarity = "legendary", role = 1, look = 3 }
		fillList()
		fillRoom()
	else
		newcomer = nil
		clearRows(listShell.list)
		clearRows(roomShell.list)
		listShell.count = 0
		roomShell.count = 0
		if roomRow then
			roomRow:Destroy()
			roomRow = nil
		end
	end
end

function GuestList.start()
	GuestTag.start()
	listShell = makeShell("GuestList", "GUESTS", 276, LIST_TOP, BOTTOM)
	Style.closeButton(listShell.panel).Activated:Connect(GuestList.close)
	listLine = Style.subtitle(listShell.panel, "")
	listLine.Position = UDim2.fromOffset(PAD, SUBTITLE_TOP)
	listLine.Size = UDim2.new(1, -2 * PAD - UiKit.CLOSE_SIZE, 0, 48)
	listLine.TextSize = UiKit.DETAIL_SIZE
	listEmpty = Style.label(
		listShell.panel,
		"Empty",
		"Nobody inside yet. Let guests in at the front desk.",
		UDim2.new(1, -2 * PAD, 0, 40),
		UDim2.fromOffset(PAD, LIST_TOP + 24),
		Style.MUTED,
		Style.BODY
	)
	listEmpty.TextScaled = false
	listEmpty.TextSize = UiKit.CAPTION
	listEmpty.Visible = false

	Remotes.event("GuestNotice").OnClientEvent:Connect(onNotice)
	buildRoom()
	Remotes.event("MakeRoomAsk").OnClientEvent:Connect(function(payload: unknown)
		local who = GuestView.validGuest(payload)
		if not who then
			return
		end
		-- An ask for somebody who is no longer first in line (they gave up, or a rarer guest took the front) is stale:
		-- the server would drop the answer anyway (Door.makeRoom), so the panel is not shown for it.
		local plot = OwnPlot.get()
		if plot and not previewing then
			local line = GuestLine.decode(plotText(plot, "LineGuests"))
			if not line[1] or line[1].id ~= who.id then
				return
			end
		end
		openRoom(who)
	end)
	task.spawn(function()
		local plot = OwnPlot.wait()
		for _, name in { "InsideGuests", "Capacity", "BoostLuck", "RarityOn" } do
			plot:GetAttributeChangedSignal(name):Connect(function()
				if GuestList.isOpen() then
					fillList()
				end
			end)
		end
		for _, name in { "LineGuests", "InsideGuests", "Guests", "Capacity" } do
			plot:GetAttributeChangedSignal(name):Connect(function()
				followDoor(plot)
			end)
		end
	end)
end

return GuestList
