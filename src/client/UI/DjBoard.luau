--!strict
-- The star DJ booking board (GDD: track shop and DJ board: simple lists with price and a Buy
-- button). It opens when the owner uses their location's booking board (the server sends
-- OpenBoard) and lists every star DJ: who they are and their sound, what a set does and costs,
-- and whether they can be booked now (the same check as the server's, Economy/Booking; the server
-- decides). Booking sends BookDj; the answer comes back as DjNotice.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Booking = require(ReplicatedStorage.Shared.Economy.Booking)
local CrateConfig = require(ReplicatedStorage.Shared.Config.Crates)
local CrateRules = require(ReplicatedStorage.Shared.Economy.Crates)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Hud = require(script.Parent.Hud)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local OwnPlot = require(script.Parent.Parent.Controllers.OwnPlot)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sfx = require(script.Parent.Parent.Controllers.Sfx)
local StarDjs = require(ReplicatedStorage.Shared.Config.StarDjs)
local Style = require(script.Parent.Style)
local Types = require(ReplicatedStorage.Shared.Types)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)

local DjBoard = {}

local REFRESH = 0.5

-- Design px (Style.canvas; 05-dj-board.png, reference px x2).
local PANEL_WIDTH = 1160
local PANEL_TOP = 136
local SUBTITLE_TOP = 64
local CRATES_TOP = 104 -- the crate buttons (the game's own, not in the reference) under the line
local CRATES_HEIGHT = 100 -- the buttons and their odds
local LIST_TOP = CRATES_TOP + CRATES_HEIGHT + 8
local BOTTOM = 28
local BOOK_WIDTH = 188
local WIDE_WIDTH = 228 -- RESTING, LOCKED, ON AIR
-- Thumbnail tile colours, taken in turn (05-dj-board.png: pink, yellow, blue, purple).
local TILE_PAINTS = { "main", "gold", "confirm", "special" }

local player = Players.LocalPlayer
local gui: ScreenGui
type RowParts = { button: TextButton, pill: Frame, amount: TextLabel, detail: TextLabel, base: string, fire: boolean }
local rows: { [string]: RowParts } = {}
local crateButtons: { [string]: TextButton } = {}
local reveal: Frame
local revealToken = 0

-- How rare a DJ is, in the colour the board shows it in.
local RARITY_COLOUR: { [string]: Color3 } = {
	common = Color3.fromRGB(190, 190, 206),
	rare = Color3.fromRGB(80, 160, 255),
	epic = Color3.fromRGB(190, 100, 255),
	legendary = Color3.fromRGB(255, 190, 60),
}
local CRATE_REFUSALS: { [string]: string } = {
	cash = "Not enough cash for that crate",
	noBoard = "Buy this location's booking board first",
	complete = "You already have every DJ available here",
}

local function number(value: unknown): number
	return if typeof(value) == "number" then value else 0
end

local function rests(): { [string]: number }
	local result = {}
	local text = player:GetAttribute("DjRest")
	if typeof(text) == "string" then
		for id, at in string.gmatch(text, "([^,=]+)=(%d+)") do
			result[id] = tonumber(at) or 0
		end
	end
	return result
end

-- The DJs the server says the player has found in crates.
local function ownedDjs(): { [string]: boolean }
	local result = {}
	local text = player:GetAttribute("OwnedDjs")
	if typeof(text) == "string" then
		for id in string.gmatch(text, "[^,]+") do
			result[id] = true
		end
	end
	return result
end

local function hasBoard(plot: Model, locationId: string): boolean
	local items: { Types.Item } = Items[locationId] or {}
	local folder = plot:FindFirstChild("Items")
	for _, item in items do
		if item.feature == "booking" and folder and folder:FindFirstChild(item.id) then
			return true
		end
	end
	return false
end

local function refresh()
	if not gui or not gui.Enabled then
		return
	end
	local plot = OwnPlot.get()
	local locationId = if plot then PlotSpace.locationId(plot) else nil
	if not plot or not locationId then
		return
	end
	local resting = rests()
	local owned = ownedDjs()
	local now = workspace:GetServerTimeNow()
	local situation: Booking.Situation = {
		locationId = locationId,
		hasBoard = hasBoard(plot, locationId),
		owned = false,
		cash = number(player:GetAttribute("Cash")),
		playing = plot:GetAttribute("StarDj") ~= nil,
		restUntil = nil,
		now = math.floor(now),
	}
	for _, dj in StarDjs do
		local row = rows[dj.id]
		situation.restUntil = resting[dj.id]
		situation.owned = CrateRules.isOwned(dj, owned)
		local refusal: Booking.Refusal? = Booking.refusal(dj, situation)
		local playingNow = plot:GetAttribute("StarDj") == dj.id
		-- Bookable: price pill and a BOOK button (grey and locked when the cash isn't there; a press
		-- still goes to the server, which answers). Anything else: a locked button and a line why.
		local bookable = refusal == nil or refusal == "cash"
		row.fire = bookable
		row.pill.Visible = bookable
		row.button.TextColor3 = Style.TEXT
		Style.setKind(row.button, if refusal == nil then "special" else "disabled")
		row.amount.Text = Format.money(dj.price)
		Style.setAffordable(row.amount, refusal == nil)
		-- Why a DJ can't be booked goes on their detail line (05-dj-board.png "resting 4:12").
		local why = ""
		local word = "BOOK"
		if bookable then
			word = "BOOK"
		elseif playingNow then
			word = "ON AIR"
			why = "on the decks now"
		elseif refusal == "resting" then
			local left = math.max(0, (resting[dj.id] or 0) - now)
			word = "RESTING"
			why = string.format("resting %d:%02d", math.floor(left / 60), math.floor(left) % 60)
		elseif refusal then
			word = "LOCKED"
			why = if refusal == "notOwned" then "find in crates" else string.lower(Booking.explain(refusal, dj))
		end
		row.button.Text = word
		Style.buttonIcon(row.button, if refusal == nil then "star" else nil, 26)
		row.button.Size = UDim2.fromOffset(if bookable then BOOK_WIDTH else WIDE_WIDTH, UiKit.BUTTON_HEIGHT)
		row.detail.Text = if why ~= "" then row.base .. "  ·  " .. why else row.base
	end
	-- What each crate costs here, and whether the player can pay it.
	local cash = number(player:GetAttribute("Cash"))
	for _, crate in CrateConfig do
		local button = crateButtons[crate.id]
		if button then
			local price = CrateRules.price(crate, locationId)
			button.Text = string.format("%s  %s", crate.name, Format.money(price))
			button.TextColor3 = if cash >= price then crate.colour else Style.MUTED
		end
	end
end

local function buildRow(list: ScrollingFrame, order: number, dj: Types.StarDj)
	local base = string.format("%s  ·  x%s income", dj.style, tostring(dj.multiplier))
	local parts =
		Style.listRow(list, dj.id, order, dj.name, base, "headphones", TILE_PAINTS[(order - 1) % #TILE_PAINTS + 1])
	local button = parts.buy
	button.Text = "BOOK"
	Style.setKind(button, "special")
	Style.rowButtonWidth(parts, WIDE_WIDTH) -- the texts leave room for the widest word (RESTING)
	button.Size = UDim2.fromOffset(BOOK_WIDTH, UiKit.BUTTON_HEIGHT)
	parts.price.Position = UDim2.new(1, -(UiKit.ROW_RIGHT + BOOK_WIDTH + UiKit.PRICE_GAP), 0.5, 0)
	parts.amount.Text = Format.money(dj.price)
	local row: RowParts = {
		button = button,
		pill = parts.price,
		amount = parts.amount,
		detail = parts.detail,
		base = base,
		fire = true,
	}
	button.Activated:Connect(function()
		if not row.fire then
			return
		end
		Sfx.play("click")
		Remotes.event("BookDj"):FireServer(dj.id)
	end)
	rows[dj.id] = row
end

function DjBoard.open()
	gui.Enabled = true
	refresh()
end

function DjBoard.close()
	gui.Enabled = false
end

function DjBoard.isOpen(): boolean
	return gui ~= nil and gui.Enabled
end

function DjBoard.start()
	gui = Style.screen("DjBoard")
	gui.Enabled = false
	gui.DisplayOrder = 10

	local canvas = Style.canvas(gui)
	local panel =
		Style.panel(canvas, "Panel", UDim2.fromOffset(PANEL_WIDTH, 400), UDim2.new(), Vector2.new(0.5, 0.5), true)
	Style.title(panel, "DJ BOARD", 276)
	local line = Style.subtitle(
		panel,
		string.format(
			"Book a star DJ for a guest set at your decks: a bigger crowd and more income. Then they rest for %d min.",
			math.round(Balance.StarDjs.restSeconds / 60)
		)
	)
	line.Position = UDim2.fromOffset(UiKit.PANEL_PAD, SUBTITLE_TOP - 24)
	line.Size = UDim2.new(1, -2 * UiKit.PANEL_PAD - UiKit.CLOSE_SIZE, 0, 48)
	line.TextSize = UiKit.DETAIL_SIZE
	Style.closeButton(panel).Activated:Connect(DjBoard.close)

	local list = Style.list(
		panel,
		"List",
		UDim2.fromOffset(UiKit.PANEL_PAD - 4, LIST_TOP),
		UDim2.new(0, PANEL_WIDTH - 2 * UiKit.PANEL_PAD + 14, 1, -(LIST_TOP + BOTTOM))
	)
	for order, dj in StarDjs do
		buildRow(list, order, dj)
	end
	local content = #StarDjs * UiKit.ROW_HEIGHT
		+ (#StarDjs - 1) * UiKit.ROW_GAP
		+ Style.OUTLINE * 2
		+ UiKit.ROW_SHADOW
		+ 2
	local fit = Style.fit(panel, PANEL_WIDTH + 40, math.huge)
	Style.onResize(function()
		local room = Style.designSize().Y
		local height = math.min(LIST_TOP + content + BOTTOM, (room - PANEL_TOP - 24) / fit.Scale)
		height = math.max(height, LIST_TOP + UiKit.ROW_HEIGHT + BOTTOM)
		panel.Size = UDim2.fromOffset(PANEL_WIDTH, height)
		panel.Position = UDim2.new(0.5, 0, 0, PANEL_TOP + height * fit.Scale / 2)
	end)

	-- The crates (the game's own, not in the reference): two glass buttons above the list, with the odds under each
	-- (they are always shown, not hidden).
	local crateBar = Instance.new("Frame")
	crateBar.Name = "Crates"
	crateBar.Position = UDim2.fromOffset(UiKit.PANEL_PAD, CRATES_TOP)
	crateBar.Size = UDim2.new(1, -2 * UiKit.PANEL_PAD, 0, CRATES_HEIGHT)
	crateBar.BackgroundTransparency = 1
	crateBar.Parent = panel
	local barLayout = Instance.new("UIListLayout")
	barLayout.FillDirection = Enum.FillDirection.Horizontal
	barLayout.SortOrder = Enum.SortOrder.LayoutOrder
	barLayout.Padding = UDim.new(0, 16)
	barLayout.Parent = crateBar
	for crateOrder, crate in CrateConfig do
		local cell = Instance.new("Frame")
		cell.Name = crate.id
		cell.LayoutOrder = crateOrder
		cell.Size = UDim2.new(0.5, -8, 1, 0)
		cell.BackgroundTransparency = 1
		cell.Parent = crateBar
		local button = Style.button(cell, "Open", crate.name, UDim2.new(1, 0, 0, 66), UDim2.fromOffset(0, 0))
		Style.buttonText(button, 22)
		button.TextColor3 = crate.colour
		button.Activated:Connect(function()
			Sfx.play("click")
			Remotes.event("OpenCrate"):FireServer(crate.id)
		end)
		crateButtons[crate.id] = button
		local odds = Style.label(
			cell,
			"Odds",
			string.format(
				"%s%% common · %s%% rare · %s%% epic · %s%% legendary",
				tostring(crate.odds.common),
				tostring(crate.odds.rare),
				tostring(crate.odds.epic),
				tostring(crate.odds.legendary)
			),
			UDim2.new(1, 0, 0, 24),
			UDim2.fromOffset(0, 72),
			Style.MUTED,
			Style.BODY
		)
		odds.TextScaled = false
		odds.TextSize = UiKit.CAPTION
		odds.TextTruncate = Enum.TextTruncate.AtEnd
	end

	-- The reveal when a crate opens: who came out, how rare, what they do.
	reveal = Style.panel(
		canvas,
		"Reveal",
		UDim2.fromOffset(560, 230),
		UDim2.fromScale(0.5, 0.45),
		Vector2.new(0.5, 0.5),
		true
	)
	reveal.Visible = false
	reveal.ZIndex = 20
	local revealStroke = Style.outline(reveal, Style.GOLD)
	for _, name in { "Rarity", "Dj", "Info" } do
		local label = Style.label(
			reveal,
			name,
			"",
			UDim2.new(1, -48, 0, if name == "Dj" then 64 else 40),
			UDim2.fromOffset(24, 0)
		)
		label.ZIndex = 21
	end
	reveal.Rarity.Position = UDim2.fromOffset(24, 20)
	reveal.Dj.Position = UDim2.fromOffset(24, 68)
	reveal.Info.Position = UDim2.fromOffset(24, 150)
	reveal.Info.FontFace = Style.BODY
	reveal.Info.TextColor3 = Style.MUTED
	Remotes.event("CrateResult").OnClientEvent:Connect(function(ok: unknown, _crateId: unknown, a: unknown, b: unknown)
		if ok ~= true then
			local text = if typeof(a) == "string" then CRATE_REFUSALS[a] else nil
			Hud.float(text or "That crate couldn't be opened", Style.BAD)
			return
		end
		local dj = if typeof(a) == "string" then Booking.find(a) else nil
		if not dj then
			return
		end
		local refund = number(b)
		local colour = RARITY_COLOUR[dj.rarity]
		Sfx.play(if dj.rarity == "legendary" or dj.rarity == "epic" then "starDj" else "buy")
		reveal.Rarity.Text = if refund > 0 then "ALREADY YOURS" else string.upper(dj.rarity) .. "!"
		reveal.Rarity.TextColor3 = colour
		reveal.Dj.Text = dj.name
		reveal.Dj.TextColor3 = dj.colour
		reveal.Info.Text = if refund > 0
			then string.format("%s pays back %s", "The crate", Format.money(refund))
			else string.format(
				"%s · x%s income for %d min",
				dj.style,
				tostring(dj.multiplier),
				math.round(Balance.StarDjs.setSeconds / 60)
			)
		revealStroke.Color = colour
		reveal.Visible = true
		revealToken += 1
		local mine = revealToken
		task.delay(3.5, function()
			if revealToken == mine then
				reveal.Visible = false
			end
		end)
		refresh()
	end)
	Remotes.event("OpenBoard").OnClientEvent:Connect(DjBoard.open)
	Remotes.event("DjNotice").OnClientEvent:Connect(function(kind: unknown, djId: unknown, reason: unknown)
		local dj = if typeof(djId) == "string" then Booking.find(djId) else nil
		if not dj then
			return
		end
		if kind == "started" then
			DjBoard.close()
			Sfx.play("starDj")
			Hud.float(dj.name .. " is on the decks!", dj.colour)
		elseif kind == "ended" then
			Hud.float(dj.name .. "'s set is over. What a night!", Style.MUTED)
		elseif kind == "refused" and typeof(reason) == "string" then
			Hud.float(Booking.explain(reason :: Booking.Refusal, dj), Style.BAD)
		end
		refresh()
	end)
	player:GetAttributeChangedSignal("Cash"):Connect(refresh)
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= REFRESH then
			since = 0
			refresh()
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
end

return DjBoard
