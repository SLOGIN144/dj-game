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

local DjBoard = {}

local REFRESH = 0.5
local ROW_HEIGHT = 76

local player = Players.LocalPlayer
local gui: ScreenGui
type RowParts = { button: TextButton, pill: Frame, amount: TextLabel, status: TextLabel, fire: boolean }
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
		row.status.Visible = not bookable
		row.button.TextColor3 = Style.TEXT
		Style.setKind(row.button, if refusal == nil then "special" else "disabled")
		row.amount.Text = Format.money(dj.price)
		Style.setAffordable(row.amount, refusal == nil)
		if bookable then
			row.button.Text = "BOOK"
		elseif playingNow then
			row.button.Text = "ON AIR"
			row.status.Text = "On the decks now!"
			row.status.TextColor3 = Style.GOOD
		elseif refusal == "resting" then
			local left = math.max(0, (resting[dj.id] or 0) - now)
			row.button.Text = "RESTING"
			row.status.Text = string.format("Back in %d:%02d", math.floor(left / 60), math.floor(left) % 60)
			row.status.TextColor3 = Style.MUTED
		elseif refusal then
			row.button.Text = "LOCKED"
			row.status.Text = if refusal == "notOwned" then "Find in crates" else Booking.explain(refusal, dj)
			row.status.TextColor3 = Style.MUTED
		end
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
	local row = Style.row(list, dj.id, ROW_HEIGHT, order)
	-- The DJ's tile: a rounded square in their colour, outlined in their rarity colour.
	local tile = Style.portrait(row, 52, UDim2.fromOffset(12, 12), dj.colour, string.sub(dj.name, 1, 1))
	local tileCorner = tile:FindFirstChildOfClass("UICorner")
	if tileCorner then
		tileCorner.CornerRadius = UDim.new(0, 14)
	end
	local tileStroke = tile:FindFirstChildOfClass("UIStroke")
	if tileStroke then
		tileStroke.Color = RARITY_COLOUR[dj.rarity]
	end

	local name = Style.label(row, "Name", dj.name, UDim2.new(1, -352, 0, 24), UDim2.fromOffset(76, 8), Style.TEXT)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local details = Style.label(
		row,
		"Details",
		string.format("%s · x%s income", dj.style, tostring(dj.multiplier)),
		UDim2.new(1, -352, 0, 36),
		UDim2.fromOffset(76, 34),
		Style.MUTED,
		Style.BODY
	)
	details.TextXAlignment = Enum.TextXAlignment.Left
	details.TextScaled = false
	details.TextSize = 16
	details.TextWrapped = true
	details.TextYAlignment = Enum.TextYAlignment.Top

	local pill, amount =
		Style.pricePill(row, "Price", Format.money(dj.price), UDim2.fromOffset(128, 40), UDim2.new(1, -272, 0.5, -22))
	local status =
		Style.label(row, "Status", "", UDim2.fromOffset(128, 40), UDim2.new(1, -272, 0.5, -22), Style.MUTED, Style.BODY)
	status.TextXAlignment = Enum.TextXAlignment.Right
	status.Visible = false
	local button = Style.button(row, "Book", "BOOK", UDim2.fromOffset(124, 52), UDim2.new(1, -136, 0.5, -28), "special")
	local parts: RowParts = { button = button, pill = pill, amount = amount, status = status, fire = true }
	button.Activated:Connect(function()
		if not parts.fire then
			return
		end
		Sfx.play("click")
		Remotes.event("BookDj"):FireServer(dj.id)
	end)
	rows[dj.id] = parts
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

	local panel =
		Style.panel(gui, "Panel", UDim2.fromScale(0.9, 0.8), UDim2.fromScale(0.5, 0.54), Vector2.new(0.5, 0.5), true)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(640, 580)
	limit.Parent = panel

	Style.title(panel, "DJ BOARD", 220)
	Style.subtitle(
		panel,
		string.format(
			"A guest set at your decks: a bigger crowd and more income. Then they rest for %d min.",
			math.round(Balance.StarDjs.restSeconds / 60)
		)
	)
	Style.closeButton(panel).Activated:Connect(DjBoard.close)

	local list = Style.list(panel, "List", UDim2.fromOffset(12, 176), UDim2.new(1, -24, 1, -188))
	for order, dj in StarDjs do
		buildRow(list, order, dj)
	end

	-- The crates: two buttons above the list, with the odds under each (they are shown, not hidden).
	local crateBar = Instance.new("Frame")
	crateBar.Name = "Crates"
	crateBar.Position = UDim2.fromOffset(12, 86)
	crateBar.Size = UDim2.new(1, -24, 0, 84)
	crateBar.BackgroundTransparency = 1
	crateBar.Parent = panel
	local barLayout = Instance.new("UIListLayout")
	barLayout.FillDirection = Enum.FillDirection.Horizontal
	barLayout.SortOrder = Enum.SortOrder.LayoutOrder
	barLayout.Padding = UDim.new(0, 8)
	barLayout.Parent = crateBar
	for crateOrder, crate in CrateConfig do
		local cell = Instance.new("Frame")
		cell.Name = crate.id
		cell.LayoutOrder = crateOrder
		cell.Size = UDim2.new(0.5, -4, 1, 0)
		cell.BackgroundTransparency = 1
		cell.Parent = crateBar
		local button = Style.button(cell, "Open", crate.name, UDim2.new(1, 0, 0, 44), UDim2.fromOffset(0, 0))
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
			UDim2.new(1, 0, 0, 34),
			UDim2.fromOffset(0, 50),
			Style.MUTED,
			Style.BODY
		)
		odds.TextWrapped = true
		odds.TextScaled = false
		odds.TextSize = 14
		odds.TextYAlignment = Enum.TextYAlignment.Top
	end

	-- The reveal when a crate opens: who came out, how rare, what they do.
	reveal =
		Style.panel(gui, "Reveal", UDim2.fromOffset(340, 150), UDim2.fromScale(0.5, 0.45), Vector2.new(0.5, 0.5), true)
	reveal.Visible = false
	reveal.ZIndex = 20
	local revealStroke = Style.outline(reveal, Style.GOLD)
	for _, name in { "Rarity", "Dj", "Info" } do
		local label = Style.label(
			reveal,
			name,
			"",
			UDim2.new(1, -24, 0, if name == "Dj" then 44 else 28),
			UDim2.fromOffset(12, 0)
		)
		label.ZIndex = 21
	end
	reveal.Rarity.Position = UDim2.fromOffset(12, 12)
	reveal.Dj.Position = UDim2.fromOffset(12, 44)
	reveal.Info.Position = UDim2.fromOffset(12, 98)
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
