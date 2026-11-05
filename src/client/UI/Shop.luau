--!strict
-- The shop (docs/superpowers/specs/2026-11-05-truck-delivery-design.md): a button at the edge of
-- the screen (B on a keyboard, a tap on touch) that opens the list of what the player can order
-- next. They tick up to three items they can afford and press Order; the server takes the cash and
-- sends the truck. While a delivery is going the panel says where it stands instead. The server
-- decides everything: the list is its "Shelf" attribute, the order's state comes from "OrderState"
-- and friends.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Hud = require(script.Parent.Hud)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local OwnPlot = require(script.Parent.Parent.Controllers.OwnPlot)
local Pricing = require(ReplicatedStorage.Shared.Economy.Pricing)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sfx = require(script.Parent.Parent.Controllers.Sfx)
local Style = require(script.Parent.Style)
local Types = require(ReplicatedStorage.Shared.Types)

local Shop = {}

local KEY = Enum.KeyCode.B
local ROW_HEIGHT = 62
local REFRESH = 0.2
local ICON = 68

local REFUSALS: { [string]: string } = {
	busy = "Your last delivery isn't done yet",
	cash = "Not enough cash yet",
	size = "Too many items in one order",
	locked = "That isn't available right now",
	away = "Go back to the street to order",
	empty = "Pick something to order first",
	["repeat"] = "Each item only once",
}

type Row = { outline: UIStroke, box: TextButton, check: TextLabel, price: TextLabel, cost: number }

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local list: ScrollingFrame
local status: Frame
local statusTitle: TextLabel
local statusText: TextLabel
local footer: Frame
local totalLabel: TextLabel
local orderButton: TextButton
local iconButton: TextButton
local rows: { [string]: Row } = {}
local selected: { [string]: boolean } = {}
local shownShelf = ""
local plotRef: Model? = nil

local function number(value: unknown): number
	return if typeof(value) == "number" then value else 0
end

local function text(name: string): string
	local value = player:GetAttribute(name)
	return if typeof(value) == "string" then value else ""
end

local function ids(csv: string): { string }
	local result = {}
	for id in string.gmatch(csv, "[^,]+") do
		table.insert(result, id)
	end
	return result
end

local function itemFor(locationId: string, itemId: string): Types.Item?
	for _, item in Items[locationId] or {} do
		if item.id == itemId then
			return item
		end
	end
	return nil
end

local function locationId(): string?
	local plot = plotRef
	local id = if plot then plot:GetAttribute("LocationId") else nil
	return if typeof(id) == "string" then id else nil
end

local function selectedIds(): { string }
	local result = {}
	for _, id in ids(text("Shelf")) do
		if selected[id] then
			table.insert(result, id)
		end
	end
	return result
end

local function selectedTotal(): number
	local sum = 0
	for id in selected do
		local row = rows[id]
		if row then
			sum += row.cost
		end
	end
	return sum
end

-- Whether nothing has been placed yet: the shop button pulses to say "start here".
local function nothingBuilt(): boolean
	local plot = plotRef
	local built = if plot then plot:FindFirstChild("Items") else nil
	return built ~= nil and #built:GetChildren() == 0
end

local function refresh()
	if not gui then
		return
	end
	local state = text("OrderState")
	local busy = state ~= ""
	status.Visible = panel.Visible and busy
	list.Visible = panel.Visible and not busy
	footer.Visible = panel.Visible and not busy

	if busy then
		if state == "transit" then
			local left = math.max(0, math.ceil(number(player:GetAttribute("OrderEta")) - workspace:GetServerTimeNow()))
			statusTitle.Text = "Truck on its way"
			statusText.Text = if left > 0
				then string.format("It stops at your door in %ds. Boxes come off on the pavement.", left)
				else "It's pulling up..."
		elseif state == "ready" then
			statusTitle.Text = "Your boxes are here"
			statusText.Text = "Walk up to a box on the pavement and press E to pick it up. One at a time."
		else
			local carrying = player:GetAttribute("Carrying")
			local item = if typeof(carrying) == "string" and locationId()
				then itemFor(locationId() :: string, carrying)
				else nil
			statusTitle.Text = "Carry it inside"
			statusText.Text = string.format(
				"Take the %s to its glowing outline in the room and press E to place it.",
				if item then item.name else "box"
			)
		end
		return
	end

	local cash = number(player:GetAttribute("Cash"))
	local total = selectedTotal()
	for id, row in rows do
		local picked = selected[id] == true
		row.check.Text = if picked then "✓" else ""
		row.outline.Color = if picked then Style.accent() else Style.OUTLINE_COLOUR
		Style.setKind(row.box, if picked then "primary" else "well")
		row.price.TextColor3 = if row.cost == 0 then Style.GOOD elseif cash >= row.cost then Style.GOLD else Style.BAD
	end
	local count = #selectedIds()
	totalLabel.Text = "Total " .. (if count == 0 then "-" elseif total == 0 then "FREE" else Format.money(total))
	local ok = count > 0 and total <= cash
	Style.setKind(orderButton, if ok then "primary" else "neutral")
	orderButton.TextColor3 = if ok then Style.TEXT else Style.MUTED
	orderButton.Text = if count == 0 then "Order" else string.format("Order (%d)", count)
end

-- Rebuilds the list from the server's shelf.
local function rebuild()
	local id = locationId()
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	rows = {}
	if not id then
		shownShelf = "" -- not ready yet: the next open tries again
		return
	end
	shownShelf = text("Shelf")
	local effects = Pricing.effects(id)
	for order, itemId in ids(shownShelf) do
		local item = itemFor(id, itemId)
		local effect = effects[itemId]
		if not item or not effect then
			continue
		end
		local frame = Style.row(list, itemId, ROW_HEIGHT, order)

		local box = Style.button(frame, "Tick", "", UDim2.fromOffset(44, 44), UDim2.fromOffset(9, 9), "well")
		local check = Style.label(box, "Check", "", UDim2.new(1, -10, 1, -10), UDim2.fromOffset(5, 5))
		local name = Style.label(frame, "Name", item.name, UDim2.new(0.5, -60, 0, 24), UDim2.fromOffset(64, 8))
		name.TextXAlignment = Enum.TextXAlignment.Left
		local detail = Style.label(
			frame,
			"Detail",
			if item.kind == "gear" then string.format("x%.2f income", effect.multiplier) else Format.rate(effect.flat),
			UDim2.new(0.5, -60, 0, 18),
			UDim2.fromOffset(64, 34),
			Style.MUTED,
			Style.BODY
		)
		detail.TextXAlignment = Enum.TextXAlignment.Left
		local price = Style.label(
			frame,
			"Price",
			if effect.cost == 0 then "FREE" else Format.money(effect.cost),
			UDim2.new(0.34, 0, 0, 30),
			UDim2.new(0.66, -12, 0, 16),
			Style.GOOD
		)
		price.TextXAlignment = Enum.TextXAlignment.Right
		rows[itemId] = {
			outline = Style.outline(frame, Style.OUTLINE_COLOUR),
			box = box,
			check = check,
			price = price,
			cost = effect.cost,
		}

		local function toggle()
			if selected[itemId] then
				selected[itemId] = nil
			elseif #selectedIds() >= Balance.Delivery.maxItems then
				Hud.float(string.format("Up to %d items per order", Balance.Delivery.maxItems), Style.WARN)
			else
				selected[itemId] = true
			end
			refresh()
		end
		box.Activated:Connect(toggle)
		local hit = Instance.new("TextButton")
		hit.Name = "Hit"
		hit.Size = UDim2.new(1, -60, 1, 0)
		hit.Position = UDim2.fromOffset(56, 0)
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.Parent = frame
		hit.Activated:Connect(toggle)
	end
	for stale in selected do
		if not rows[stale] then
			selected[stale] = nil
		end
	end
	refresh()
end

function Shop.open()
	panel.Visible = true
	if text("Shelf") ~= shownShelf then
		rebuild()
	end
	refresh()
end

function Shop.close()
	panel.Visible = false
	refresh()
end

function Shop.toggle()
	if panel.Visible then
		Shop.close()
	else
		Shop.open()
	end
end

local function sendOrder()
	local cart = selectedIds()
	if #cart == 0 then
		Hud.float(REFUSALS.empty, Style.WARN)
		return
	end
	if selectedTotal() > number(player:GetAttribute("Cash")) then
		Hud.float(REFUSALS.cash, Style.BAD)
		return
	end
	Remotes.event("PlaceOrder"):FireServer(cart)
end

local function drawCart(parent: Instance)
	local cart = Instance.new("Frame")
	cart.Name = "Cart"
	cart.AnchorPoint = Vector2.new(0.5, 0.5)
	cart.Position = UDim2.fromScale(0.5, 0.42)
	cart.Size = UDim2.fromOffset(36, 36)
	cart.BackgroundTransparency = 1
	cart.Parent = parent
	local function piece(name: string, x: number, y: number, width: number, height: number, radius: UDim)
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.Position = UDim2.fromOffset(x, y)
		frame.Size = UDim2.fromOffset(width, height)
		frame.BackgroundColor3 = Style.TEXT
		frame.BorderSizePixel = 0
		frame.Parent = cart
		Style.corner(frame, radius)
	end
	piece("Handle", 2, 5, 9, 3, UDim.new(0.5, 0))
	piece("Basket", 8, 8, 24, 14, UDim.new(0, 3))
	piece("Rail", 10, 24, 20, 3, UDim.new(0.5, 0))
	piece("WheelLeft", 11, 29, 6, 6, UDim.new(0.5, 0))
	piece("WheelRight", 23, 29, 6, 6, UDim.new(0.5, 0))
end

function Shop.start()
	plotRef = OwnPlot.wait()
	gui = Style.screen("Shop")
	gui.DisplayOrder = 6

	-- The button at the right edge: a little cart, drawn until there are generated icons.
	iconButton = Style.button(gui, "Open", "", UDim2.fromOffset(ICON, ICON), UDim2.new(1, -16, 0.5, 0), "accent")
	iconButton.AnchorPoint = Vector2.new(1, 0.5)
	drawCart(iconButton)
	if not UserInputService.TouchEnabled then
		Style.label(iconButton, "Key", "B", UDim2.fromOffset(20, 14), UDim2.new(0.5, -10, 1, -18))
	end
	iconButton.Activated:Connect(Shop.toggle)

	-- The panel.
	panel =
		Style.panel(gui, "Panel", UDim2.fromScale(0.9, 0.85), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), true)
	panel.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(470, 450)
	limit.Parent = panel
	Style.label(panel, "Title", "Shop", UDim2.new(1, -80, 0, 30), UDim2.fromOffset(16, 10)).TextXAlignment =
		Enum.TextXAlignment.Left
	local subtitle = Style.label(
		panel,
		"Subtitle",
		string.format("Order up to %d things. A truck brings them to your door.", Balance.Delivery.maxItems),
		UDim2.new(1, -32, 0, 16),
		UDim2.fromOffset(16, 42),
		Style.MUTED,
		Style.BODY
	)
	subtitle.TextXAlignment = Enum.TextXAlignment.Left
	Style.closeButton(panel).Activated:Connect(Shop.close)

	list = Style.list(panel, "List", UDim2.fromOffset(12, 68), UDim2.new(1, -24, 1, -158))

	status = Instance.new("Frame")
	status.Name = "Status"
	status.Position = UDim2.fromOffset(12, 68)
	status.Size = UDim2.new(1, -24, 1, -80)
	status.BackgroundTransparency = 1
	status.Visible = false
	status.Parent = panel
	statusTitle = Style.label(status, "Title", "", UDim2.new(1, 0, 0, 40), UDim2.fromScale(0, 0.18), Style.GOLD)
	statusText =
		Style.label(status, "Text", "", UDim2.new(1, -24, 0, 70), UDim2.new(0, 12, 0.18, 52), Style.TEXT, Style.BODY)
	statusText.TextWrapped = true
	statusText.TextScaled = false
	statusText.TextSize = 22

	footer = Instance.new("Frame")
	footer.Name = "Footer"
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, 12, 1, -10)
	footer.Size = UDim2.new(1, -24, 0, 70)
	footer.BackgroundTransparency = 1
	footer.Parent = panel
	totalLabel = Style.label(footer, "Total", "Total -", UDim2.new(0.5, 0, 0, 34), UDim2.fromOffset(4, 18), Style.TEXT)
	totalLabel.TextXAlignment = Enum.TextXAlignment.Left
	orderButton = Style.button(footer, "Order", "Order", UDim2.new(0.46, 0, 0, 54), UDim2.new(0.54, 0, 0, 8), "primary")
	orderButton.Activated:Connect(sendOrder)

	Remotes.event("OrderResult").OnClientEvent:Connect(function(ok: unknown, why: unknown)
		if ok == true then
			table.clear(selected)
			Sfx.play("buy")
			Hud.float("Truck's on its way!", Style.GOLD)
			Shop.close()
		else
			Hud.float(REFUSALS[tostring(why)] or "That order didn't go through", Style.BAD)
		end
		refresh()
	end)

	for _, name in { "Shelf", "Cash", "OrderState", "OrderItems", "OrderEta", "Carrying" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if name == "Shelf" and panel.Visible and text("Shelf") ~= shownShelf then
				rebuild()
			end
			refresh()
		end)
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == KEY then
			Shop.toggle()
		end
	end)

	-- A pulse on the button until the first thing is built, and the countdown while the truck drives.
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		local pulse = nothingBuilt() and text("OrderState") == "" and not panel.Visible
		local grow = if pulse then 1 + math.abs(math.sin(os.clock() * 3)) * 0.14 else 1
		iconButton.Size = UDim2.fromOffset(ICON * grow, ICON * grow)
		if since >= REFRESH then
			since = 0
			if panel.Visible then
				refresh()
			end
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
	rebuild()
end

return Shop
