--!strict
-- The shop (docs/superpowers/specs/2026-11-07-grow-a-club-design.md): a button at the edge of the
-- screen (B on a keyboard, a tap on touch) that opens a panel with two tabs. Upgrades lists what the
-- player can buy next on their floor; each row has a Buy button, and the item appears in the room at
-- once. Staff lists who can be hired for this floor (Config/Staff), one level at a time
-- (docs/superpowers/specs/2026-11-07-guests-and-staff-design.md). The server decides everything: the
-- upgrade list is its "Shelf" attribute, the floor's staff the plot's "Staff" attribute, and
-- "BuyResult" / "StaffResult" say whether a purchase went through.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Format = require(ReplicatedStorage.Shared.Util.Format)
local Hud = require(script.Parent.Hud)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local OwnPlot = require(script.Parent.Parent.Controllers.OwnPlot)
local Crowd = require(ReplicatedStorage.Shared.Economy.Crowd)
local Pricing = require(ReplicatedStorage.Shared.Economy.Pricing)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sfx = require(script.Parent.Parent.Controllers.Sfx)
local StaffConfig = require(ReplicatedStorage.Shared.Config.Staff)
local StaffRules = require(ReplicatedStorage.Shared.Economy.Staff)
local Style = require(script.Parent.Style)
local Types = require(ReplicatedStorage.Shared.Types)

local Shop = {}

local KEY = Enum.KeyCode.B
local ROW_HEIGHT = 62
local REFRESH = 0.2
local ICON = 68
local DETAIL_SIZE = 16 -- second lines in a list use a fixed text size (roblox-ui skill)

local REFUSALS: { [string]: string } = {
	cash = "Not enough cash yet",
	locked = "That isn't available right now",
	max = "Already at the top level",
	unknown = "That isn't available right now",
	notHere = "Not needed on this floor",
}

type Tab = "items" | "staff"
type Row = { buy: TextButton, price: TextLabel, cost: number? }

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local list: ScrollingFrame
local iconButton: TextButton
local tabButtons: { [Tab]: TextButton } = {}
local tab: Tab = "items"
local rows: { [string]: Row } = {}
local shown = "" -- what the list was built from, to rebuild only when it changes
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

-- The floor's staff from the plot's "Staff" attribute ("bouncer=2,cashier=1").
local function hiredStaff(): StaffRules.Hired
	local plot = plotRef
	local value = if plot then plot:GetAttribute("Staff") else nil
	local hired: StaffRules.Hired = {}
	if typeof(value) == "string" then
		for roleId, level in string.gmatch(value, "([%w_]+)=(%d+)") do
			hired[roleId] = tonumber(level) or 0
		end
	end
	return hired
end

-- What the list shows right now, as one string: rebuilt only when it changes.
local function source(): string
	if tab == "items" then
		return "items:" .. text("Shelf")
	end
	local plot = plotRef
	local staff = if plot then plot:GetAttribute("Staff") else nil
	return "staff:" .. tostring(locationId()) .. ":" .. (if typeof(staff) == "string" then staff else "")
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
		local cost = row.cost
		if cost == nil then
			Style.setKind(row.buy, "neutral")
			row.buy.TextColor3 = Style.MUTED
			continue
		end
		local affordable = cash >= cost
		row.price.TextColor3 = if cost == 0 then Style.GOOD elseif affordable then Style.GOLD else Style.BAD
		Style.setKind(row.buy, if affordable then "primary" else "neutral")
		row.buy.TextColor3 = if affordable then Style.TEXT else Style.MUTED
	end
	for name, button in tabButtons do
		Style.setKind(button, if name == tab then "accent" else "neutral")
	end
end

local function clearList()
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	rows = {}
end

-- A row: a name, a second line, a price and a button. Returns the button and the price label.
local function addRow(
	key: string,
	order: number,
	name: string,
	detail: string,
	price: string,
	action: string
): (TextButton, TextLabel)
	local frame = Style.row(list, key, ROW_HEIGHT, order)
	local nameLabel = Style.label(frame, "Name", name, UDim2.new(0.55, -16, 0, 24), UDim2.fromOffset(14, 8))
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	local detailLabel = Style.label(
		frame,
		"Detail",
		detail,
		UDim2.new(0.55, -16, 0, 18),
		UDim2.fromOffset(14, 34),
		Style.MUTED,
		Style.BODY
	)
	detailLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailLabel.TextScaled = false
	detailLabel.TextSize = DETAIL_SIZE
	detailLabel.TextTruncate = Enum.TextTruncate.AtEnd
	local priceLabel =
		Style.label(frame, "Price", price, UDim2.new(0.22, 0, 0, 26), UDim2.new(0.55, 0, 0, 18), Style.GOOD)
	priceLabel.TextXAlignment = Enum.TextXAlignment.Right
	local button = Style.button(frame, "Buy", action, UDim2.new(0.2, 0, 0, 44), UDim2.new(0.79, -6, 0, 9), "primary")
	return button, priceLabel
end

local function buildItems(id: string)
	local effects = Pricing.effects(id)
	for order, itemId in ids(text("Shelf")) do
		local item = itemFor(id, itemId)
		local effect = effects[itemId]
		if not item or not effect then
			continue
		end
		-- What it earns, and the room it makes for guests (Economy/Crowd), when it makes any.
		local earns = if item.kind == "gear"
			then string.format("x%.2f income", effect.multiplier)
			else Format.rate(effect.flat)
		local room = Crowd.gain(id, itemId)
		local detail = if room > 0
			then string.format("%s  +%d guest%s", earns, room, if room == 1 then "" else "s")
			else earns
		local button, price = addRow(
			itemId,
			order,
			item.name,
			detail,
			if effect.cost == 0 then "FREE" else Format.money(effect.cost),
			"Buy"
		)
		button.Activated:Connect(function()
			if effect.cost > number(player:GetAttribute("Cash")) then
				Hud.float(REFUSALS.cash, Style.BAD)
				return
			end
			Remotes.event("BuyItem"):FireServer(itemId)
		end)
		rows[itemId] = { buy = button, price = price, cost = effect.cost }
	end
end

local function buildStaff(id: string)
	local hired = hiredStaff()
	for order, role in StaffConfig do
		if not StaffRules.worksOn(role, id) then
			continue -- a host only where VIPs come
		end
		local level = hired[role.id] or 0
		local nextLevel = StaffRules.nextLevel(role, hired)
		local cost = if nextLevel then StaffRules.price(role, nextLevel, id) else nil
		-- What hiring gets you: the job at first, then the next level's bonus, then the bonus you have.
		local nextBonus = if nextLevel then StaffRules.bonusText(role, nextLevel) else nil
		local current = StaffRules.bonusText(role, level)
		local detail = if level == 0
			then role.job
			elseif nextBonus then string.format(
				"Level %d/%d. Next: %s",
				level,
				StaffRules.maxLevel(role),
				nextBonus
			)
			else string.format("Level %d/%d. %s", level, StaffRules.maxLevel(role), current or role.job)
		local button, price = addRow(
			role.id,
			order,
			role.name,
			detail,
			if cost then Format.money(cost) else "TOP",
			if not nextLevel then "Max" elseif level == 0 then "Hire" else "Level up"
		)
		button.Activated:Connect(function()
			if not cost then
				Hud.float(REFUSALS.max, Style.WARN)
				return
			end
			if cost > number(player:GetAttribute("Cash")) then
				Hud.float(REFUSALS.cash, Style.BAD)
				return
			end
			Remotes.event("HireStaff"):FireServer(role.id)
		end)
		rows[role.id] = { buy = button, price = price, cost = cost }
	end
end

-- Rebuilds the list for the open tab from the server's state.
local function rebuild()
	clearList()
	local id = locationId()
	if not id then
		shown = "" -- not ready yet: the next open tries again
		return
	end
	shown = source()
	if tab == "items" then
		buildItems(id)
	else
		buildStaff(id)
	end
	refresh()
end

local function showTab(name: Tab)
	tab = name
	rebuild()
end

function Shop.open()
	panel.Visible = true
	if source() ~= shown then
		rebuild()
	end
	refresh()
end

function Shop.close()
	panel.Visible = false
end

function Shop.isOpen(): boolean
	return panel ~= nil and panel.Visible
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
	gui.DisplayOrder = 7 -- above the DJ set's lanes (UI/SetUI, 6)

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
	limit.MaxSize = Vector2.new(470, 500)
	limit.Parent = panel
	Style.label(panel, "Title", "Shop", UDim2.new(1, -80, 0, 30), UDim2.fromOffset(16, 10)).TextXAlignment =
		Enum.TextXAlignment.Left
	Style.subtitle(panel, "Upgrade your floor and hire staff. It's yours right away.")
	Style.closeButton(panel).Activated:Connect(Shop.close)

	-- The tabs.
	tabButtons.items =
		Style.button(panel, "UpgradesTab", "Upgrades", UDim2.new(0.5, -18, 0, 44), UDim2.fromOffset(12, 84), "accent")
	tabButtons.staff =
		Style.button(panel, "StaffTab", "Staff", UDim2.new(0.5, -18, 0, 44), UDim2.new(0.5, 6, 0, 84), "neutral")
	tabButtons.items.Activated:Connect(function()
		showTab("items")
	end)
	tabButtons.staff.Activated:Connect(function()
		showTab("staff")
	end)

	list = Style.list(panel, "List", UDim2.fromOffset(12, 138), UDim2.new(1, -24, 1, -150))

	Remotes.event("BuyResult").OnClientEvent:Connect(function(ok: unknown, why: unknown)
		if ok == true then
			Sfx.play("buy")
		else
			Hud.float(REFUSALS[tostring(why)] or "That didn't go through", Style.BAD)
		end
		refresh()
	end)
	Remotes.event("StaffResult").OnClientEvent:Connect(function(ok: unknown, roleId: unknown, why: unknown)
		if ok == true then
			Sfx.play("buy")
			local role = if typeof(roleId) == "string" then StaffRules.find(roleId) else nil
			Hud.float((if role then role.name else "Staff") .. " hired!", Style.GOLD)
		else
			Hud.float(REFUSALS[tostring(why)] or "That didn't go through", Style.BAD)
		end
	end)

	local function changed()
		if panel.Visible and source() ~= shown then
			rebuild()
		end
		refresh()
	end
	for _, name in { "Shelf", "Cash" } do
		player:GetAttributeChangedSignal(name):Connect(changed)
	end
	local plot = plotRef :: Model
	plot:GetAttributeChangedSignal("Staff"):Connect(changed)
	plot:GetAttributeChangedSignal("LocationId"):Connect(changed)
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
