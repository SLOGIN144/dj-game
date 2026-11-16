--!strict
-- The shop (docs/superpowers/specs/2026-11-07-grow-a-club-design.md): a button at the edge of the
-- screen (B on a keyboard, a tap on touch) that opens a panel with two tabs. Upgrades lists what the
-- player can buy next on their floor; each row has a Buy button, and the item appears in the room at
-- once. Staff lists who can be hired for this floor (Config/Staff), one level at a time
-- (docs/superpowers/specs/2026-11-07-guests-and-staff-design.md). The server decides everything: the
-- upgrade list is its "Shelf" attribute, the floor's staff the plot's "Staff" attribute, and
-- "BuyResult" / "StaffResult" say whether a purchase went through.
-- Look: UI Kit v2 (docs/concept/ui-v2/02-shop-upgrades.png, 03-shop-staff.png). The panel hugs its rows.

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
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)

local Shop = {}

local KEY = Enum.KeyCode.B
local REFRESH = 0.2
local BUTTON_WIDTH = 160 -- the open button: a pill with a cart and SHOP, like the kit's HUD
local BUTTON_HEIGHT = 60
local TAB_WIDTH = 190
local LIST_TOP = 104 -- under the plaque and the tabs
local LIST_BOTTOM = 12
local PLAQUE_CLEAR = 90 -- the panel's top edge stays this far down: the plaque sticks out above it
local ROW_HEIGHT = UiKit.THUMB + 24 -- Style.listRow
local ROW_GAP = UiKit.ROW_SHADOW + 6 -- Style.list
local LIST_PADDING = Style.OUTLINE * 2 + UiKit.ROW_SHADOW + 2 -- Style.list's own padding, top and bottom

local REFUSALS: { [string]: string } = {
	cash = "Not enough cash yet",
	locked = "That isn't available right now",
	max = "Already at the top level",
	unknown = "That isn't available right now",
	notHere = "Not needed on this floor",
}

type Tab = "items" | "staff"
type Row = { parts: Style.ListRow, cost: number? }

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local list: ScrollingFrame
local iconButton: TextButton
local tabButtons: { [Tab]: TextButton } = {}
local tab: Tab = "items"
local rows: { [string]: Row } = {}
local rowCount = 0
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

-- Fits the panel to its rows (it hugs its content) and keeps it clear of the top bar and the plaque.
local function layout()
	if not gui or not panel then
		return
	end
	local viewport = gui.AbsoluteSize.Y
	local content = if rowCount > 0 then rowCount * ROW_HEIGHT + (rowCount - 1) * ROW_GAP + LIST_PADDING else 60
	local height = math.min(LIST_TOP + content + LIST_BOTTOM, viewport - PLAQUE_CLEAR - 12)
	panel.Size = UDim2.new(0.9, 0, 0, height)
	panel.Position = UDim2.new(0.5, 0, 0, math.max(PLAQUE_CLEAR, math.floor((viewport - height) / 2)))
	list.Size = UDim2.new(1, -24, 0, height - LIST_TOP - LIST_BOTTOM)
end

local function refresh()
	if not gui then
		return
	end
	local cash = number(player:GetAttribute("Cash"))
	for _, row in rows do
		local cost = row.cost
		Style.setRowState(row.parts, if cost == nil then "owned" elseif cash >= cost then "afford" else "cant")
	end
	for name, button in tabButtons do
		Style.setTab(button, name == tab)
	end
end

local function clearList()
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	rows = {}
	rowCount = 0
end

-- A row: a thumbnail, a name, a second line, the price pill and a button. Returns the row's parts.
local function addRow(
	key: string,
	order: number,
	name: string,
	detail: string,
	price: string,
	action: string,
	icon: string
): Style.ListRow
	local parts = Style.listRow(list, key, order, name, detail, icon)
	-- The texts take what the price pill and the button leave, so they follow the panel's width.
	local textLeft = UiKit.THUMB + 28
	parts.title.Size = UDim2.new(1, -(textLeft + 264), 0, 32)
	parts.detail.Size = UDim2.new(1, -(textLeft + 264), 0, 40)
	parts.amount.Text = price
	parts.buy.Text = string.upper(action)
	rowCount += 1
	return parts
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
		local parts = addRow(
			itemId,
			order,
			item.name,
			detail,
			if effect.cost == 0 then "FREE" else Format.money(effect.cost),
			"Buy",
			if item.kind == "gear" then "headphones" else "star"
		)
		parts.buy.Activated:Connect(function()
			if effect.cost > number(player:GetAttribute("Cash")) then
				Hud.float(REFUSALS.cash, Style.BAD)
				return
			end
			Remotes.event("BuyItem"):FireServer(itemId)
		end)
		rows[itemId] = { parts = parts, cost = effect.cost }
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
		local parts = addRow(
			role.id,
			order,
			role.name,
			detail,
			if cost then Format.money(cost) else "TOP",
			if not nextLevel then "Max" elseif level == 0 then "Hire" else "Level up",
			"person"
		)
		parts.buy.Activated:Connect(function()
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
		rows[role.id] = { parts = parts, cost = cost }
	end
end

-- Rebuilds the list for the open tab from the server's state.
local function rebuild()
	clearList()
	local id = locationId()
	if not id then
		shown = "" -- not ready yet: the next open tries again
		layout()
		return
	end
	shown = source()
	if tab == "items" then
		buildItems(id)
	else
		buildStaff(id)
	end
	layout()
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

-- Hides the shop button (and the panel) while the owner plays a DJ set; it would sit over the lanes on a phone.
function Shop.setHidden(hide: boolean)
	if iconButton then
		iconButton.Visible = not hide
		Style.hold(iconButton, hide)
	end
	if hide and panel then
		panel.Visible = false
	end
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

-- A little cart, drawn until there are generated icons (UiKit ICONS.cart).
local function drawCart(parent: Instance, position: UDim2)
	if UiKit.ICONS.cart ~= "" then
		Style.icon(parent, "Cart", "cart", UDim2.fromOffset(30, 30), position).ZIndex = 2
		return
	end
	local cart = Instance.new("Frame")
	cart.Name = "Cart"
	cart.AnchorPoint = Vector2.new(0.5, 0.5)
	cart.Position = position
	cart.Size = UDim2.fromOffset(36, 36)
	cart.BackgroundTransparency = 1
	cart.ZIndex = 2
	cart.Parent = parent
	Style.graphic(cart)
	local function piece(name: string, x: number, y: number, width: number, height: number, radius: UDim)
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.Position = UDim2.fromOffset(x, y)
		frame.Size = UDim2.fromOffset(width, height)
		frame.BackgroundColor3 = Style.TEXT
		frame.BorderSizePixel = 0
		frame.ZIndex = 2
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

	-- The button at the right edge: pink->orange pill, a cart, SHOP, and the key letter on a small tile.
	iconButton = Style.button(
		gui,
		"Open",
		"",
		UDim2.fromOffset(BUTTON_WIDTH, BUTTON_HEIGHT),
		UDim2.new(1, -16, 0.72, 0),
		"accent"
	)
	iconButton.AnchorPoint = Vector2.new(1, 0.5)
	local face = iconButton:FindFirstChild("Surface") :: Frame -- inside the surface, so they sink with the press
	drawCart(face, UDim2.fromOffset(38, BUTTON_HEIGHT / 2 - 3))
	local shopText = Style.label(face, "Text", "SHOP", UDim2.new(1, -84, 1, -22), UDim2.fromOffset(68, 8))
	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = UiKit.TITLE_SIZE
	textLimit.Parent = shopText
	if not UserInputService.TouchEnabled then
		local badge = Instance.new("Frame")
		badge.Name = "KeyBadge"
		badge.Position = UDim2.fromOffset(-8, -10)
		badge:SetAttribute("UiOverhang", true)
		badge.Size = UDim2.fromOffset(26, 26)
		badge.BackgroundColor3 = Style.TEXT
		badge.BorderSizePixel = 0
		badge.ZIndex = 3
		badge.Parent = iconButton
		Style.corner(badge, UDim.new(0, 7))
		Style.stroke(badge, Style.OUTLINE_COLOUR)
		local key = Style.label(badge, "Key", "B", UDim2.fromScale(1, 1), UDim2.new(), UiKit.INK)
		key.ZIndex = 4
		key.TextScaled = false
		key.TextSize = UiKit.MIN_TEXT
		local keyOutline = key:FindFirstChild("TextOutline")
		if keyOutline then
			keyOutline:Destroy() -- a dark letter on a light tile needs none
		end
	end
	iconButton.Activated:Connect(Shop.toggle)

	-- The panel: `layout` sizes it to hug its rows.
	panel = Style.panel(gui, "Panel", UDim2.fromScale(0.9, 0.5), UDim2.fromScale(0.5, 0.3), Vector2.new(0.5, 0), true)
	panel.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(700, 2000)
	limit.Parent = panel
	Style.title(panel, "SHOP", 220)
	Style.closeButton(panel).Activated:Connect(Shop.close)

	-- The tabs.
	tabButtons.items = Style.tab(
		panel,
		"UpgradesTab",
		"Upgrades",
		UDim2.fromOffset(TAB_WIDTH, UiKit.TAB_HEIGHT),
		UDim2.fromOffset(16, 38)
	)
	tabButtons.staff = Style.tab(
		panel,
		"StaffTab",
		"Staff",
		UDim2.fromOffset(TAB_WIDTH, UiKit.TAB_HEIGHT),
		UDim2.fromOffset(16 + TAB_WIDTH + 10, 38)
	)
	tabButtons.items.Activated:Connect(function()
		showTab("items")
	end)
	tabButtons.staff.Activated:Connect(function()
		showTab("staff")
	end)

	list = Style.list(panel, "List", UDim2.fromOffset(12, LIST_TOP), UDim2.new(1, -24, 1, -(LIST_TOP + LIST_BOTTOM)))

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
		iconButton.Size = UDim2.fromOffset(BUTTON_WIDTH * grow, BUTTON_HEIGHT * grow)
		if since >= REFRESH then
			since = 0
			if panel.Visible then
				refresh()
			end
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	rebuild()
end

return Shop
