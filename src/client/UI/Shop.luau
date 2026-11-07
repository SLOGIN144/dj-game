--!strict
-- The shop (docs/superpowers/specs/2026-11-07-grow-a-club-design.md): a button at the edge of the
-- screen (B on a keyboard, a tap on touch) that opens the list of what the player can buy next on
-- their floor. Each row has a Buy button; the server takes the cash and the item appears in the room
-- at once. The server decides everything: the list is its "Shelf" attribute, and "BuyResult" says
-- whether a purchase went through.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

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
	cash = "Not enough cash yet",
	locked = "That isn't available right now",
}

type Row = { buy: TextButton, price: TextLabel, cost: number }

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local list: ScrollingFrame
local iconButton: TextButton
local rows: { [string]: Row } = {}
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

-- Whether nothing has been built yet: the shop button pulses to say "start here".
local function nothingBuilt(): boolean
	local plot = plotRef
	local built = if plot then plot:FindFirstChild("Items") else nil
	return built ~= nil and #built:GetChildren() == 0
end

local function refresh()
	if not gui then
		return
	end
	local cash = number(player:GetAttribute("Cash"))
	for _, row in rows do
		local affordable = cash >= row.cost
		row.price.TextColor3 = if row.cost == 0 then Style.GOOD elseif affordable then Style.GOLD else Style.BAD
		Style.setKind(row.buy, if affordable then "primary" else "neutral")
		row.buy.TextColor3 = if affordable then Style.TEXT else Style.MUTED
	end
end

local function buy(itemId: string)
	local row = rows[itemId]
	if row and row.cost > number(player:GetAttribute("Cash")) then
		Hud.float(REFUSALS.cash, Style.BAD)
		return
	end
	Remotes.event("BuyItem"):FireServer(itemId)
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
		local name = Style.label(frame, "Name", item.name, UDim2.new(0.55, -16, 0, 24), UDim2.fromOffset(14, 8))
		name.TextXAlignment = Enum.TextXAlignment.Left
		local detail = Style.label(
			frame,
			"Detail",
			if item.kind == "gear" then string.format("x%.2f income", effect.multiplier) else Format.rate(effect.flat),
			UDim2.new(0.55, -16, 0, 18),
			UDim2.fromOffset(14, 34),
			Style.MUTED,
			Style.BODY
		)
		detail.TextXAlignment = Enum.TextXAlignment.Left
		local price = Style.label(
			frame,
			"Price",
			if effect.cost == 0 then "FREE" else Format.money(effect.cost),
			UDim2.new(0.22, 0, 0, 26),
			UDim2.new(0.55, 0, 0, 18),
			Style.GOOD
		)
		price.TextXAlignment = Enum.TextXAlignment.Right
		local button = Style.button(frame, "Buy", "Buy", UDim2.new(0.2, 0, 0, 44), UDim2.new(0.79, -6, 0, 9), "primary")
		button.Activated:Connect(function()
			buy(itemId)
		end)
		rows[itemId] = { buy = button, price = price, cost = effect.cost }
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
end

function Shop.toggle()
	if panel.Visible then
		Shop.close()
	else
		Shop.open()
	end
end

local function drawCart(parent: Instance)
	local cart = Instance.new("Frame")
	cart.Name = "Cart"
	cart.AnchorPoint = Vector2.new(0.5, 0.5)
	cart.Position = UDim2.fromScale(0.5, 0.42)
	cart.Size = UDim2.fromOffset(36, 36)
	cart.BackgroundTransparency = 1
	cart.Parent = parent
	Style.graphic(cart)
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
	iconButton = Style.button(gui, "Open", "", UDim2.fromOffset(ICON, ICON), UDim2.new(1, -16, 0.72, 0), "accent")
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
	Style.subtitle(panel, "Upgrade your floor. What you buy appears right away.")
	Style.closeButton(panel).Activated:Connect(Shop.close)

	list = Style.list(panel, "List", UDim2.fromOffset(12, 84), UDim2.new(1, -24, 1, -96))

	Remotes.event("BuyResult").OnClientEvent:Connect(function(ok: unknown, why: unknown)
		if ok == true then
			Sfx.play("buy")
		else
			Hud.float(REFUSALS[tostring(why)] or "That didn't go through", Style.BAD)
		end
		refresh()
	end)

	for _, name in { "Shelf", "Cash" } do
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

	-- A pulse on the button until the first thing is built.
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		local pulse = nothingBuilt() and not panel.Visible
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
