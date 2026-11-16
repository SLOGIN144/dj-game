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
local Locations = require(ReplicatedStorage.Shared.Config.Locations)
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
-- Design px (Style.canvas; 01-hud.png, 02-shop-upgrades.png, 03-shop-staff.png, reference px x2).
local BUTTON_WIDTH = 188 -- the open button: a pink->orange pill with a cart and SHOP
local BUTTON_HEIGHT = 72
local BUTTON_Y = 474 -- its centre, from the canvas top (01-hud.png: the right edge, a little above the middle)
local PHONE_BUTTON_TOP = 210 -- on a phone it sits under the toast (11-hud-phone.png)
local KEY_BADGE = 36
local PANEL_WIDTH = 1160
local PANEL_TOP = 136 -- the panel's top edge
local TAB_TOP = 62
local UPGRADES_TAB_WIDTH = 216
local STAFF_TAB_WIDTH = 170
local TAB_GAP = 12
local LIST_TOP = 130 -- under the plaque and the tabs
local PROGRESS = 96 -- the floor's progress under the list: its label line and the bar
local BOTTOM = 32
local ROW_HEIGHT = UiKit.ROW_HEIGHT -- Style.listRow
local ROW_GAP = UiKit.ROW_GAP -- Style.list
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
local canvas: Frame
local panel: Frame
local progressLabel: TextLabel
local progressCount: TextLabel
local progressFrame: Frame
local setProgress: (fraction: number) -> ()
local lastBought: { title: string, detail: string }? = nil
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

-- How far the floor is: items built out of all its items (02-shop-upgrades.png "LAUNDROMAT 6 / 10").
local function floorProgress(): (string, number, number)
	local id = locationId()
	local name = ""
	for _, location in Locations do
		if location.id == id then
			name = location.name
		end
	end
	local plot = plotRef
	local built = if plot then plot:FindFirstChild("Items") else nil
	local total = if id then #(Items[id] or {}) else 0
	return string.upper(name), if built then #built:GetChildren() else 0, total
end

-- Fits the panel to its rows (it hugs its content), under the HUD; a short screen scrolls the list.
local function layout()
	if not gui or not panel then
		return
	end
	local room = Style.designSize().Y
	local showProgress = tab == "items"
	local below = if showProgress then PROGRESS else 0
	local content = if rowCount > 0 then rowCount * ROW_HEIGHT + (rowCount - 1) * ROW_GAP + LIST_PADDING else 60
	local wanted = LIST_TOP + content + below + BOTTOM
	-- On a short screen the panel takes the room under its plaque and the list scrolls; on a phone it may also shrink
	-- (Style.fit), so it is measured against the room it will be shrunk into.
	local fit = panel:FindFirstChild("Fit") :: UIScale?
	local shrink = if fit then fit.Scale else 1
	local height = math.min(wanted, (room - PANEL_TOP - 24) / shrink)
	height = math.max(height, LIST_TOP + ROW_HEIGHT + below + BOTTOM)
	panel.Size = UDim2.fromOffset(PANEL_WIDTH, height)
	panel.Position = UDim2.new(0.5, 0, 0, PANEL_TOP + height * shrink / 2)
	list.Size = UDim2.fromOffset(PANEL_WIDTH - 2 * UiKit.PANEL_PAD + 14, height - LIST_TOP - below - BOTTOM)
	progressFrame.Visible = showProgress
	if showProgress then
		local name, built, total = floorProgress()
		progressLabel.Text = name
		progressCount.Text = string.format("%d / %d", built, total)
		setProgress(if total > 0 then built / total else 0)
	end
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
	icon: string,
	paint: string
): Style.ListRow
	local parts = Style.listRow(list, key, order, name, detail, icon, paint)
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
		local look = UiKit.SLOT_LOOK[item.slot] or { icon = "star", paint = "main" }
		local parts = addRow(
			itemId,
			order,
			item.name,
			detail,
			if effect.cost == 0 then "FREE" else Format.money(effect.cost),
			"Buy",
			look.icon,
			look.paint
		)
		parts.buy.Activated:Connect(function()
			if effect.cost > number(player:GetAttribute("Cash")) then
				Hud.float(REFUSALS.cash, Style.BAD)
				return
			end
			lastBought = { title = "Upgrade bought!", detail = item.name .. ": " .. detail }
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
		local look = UiKit.STAFF_LOOK[role.id] or { icon = "person", paint = "special" }
		-- The name carries the level, as in 03-shop-staff.png ("Bouncer  Lv 1 > 2", "Host  Lv 3").
		local title = if level == 0
			then role.name
			elseif nextLevel then string.format("%s  Lv %d > %d", role.name, level, nextLevel)
			else string.format("%s  Lv %d", role.name, level)
		local parts = addRow(
			role.id,
			order,
			title,
			if level == 0 then role.job else detail,
			if cost then Format.money(cost) else "TOP",
			if level == 0 then "Hire" else "Upgrade",
			look.icon,
			look.paint
		)
		-- HIRE carries a person, UPGRADE an arrow; a wider button for the longer word.
		Style.buttonIcon(parts.buy, if level == 0 then "person" else "arrow", 26)
		parts.buy.Size = if level > 0
			then UDim2.fromOffset(244, UiKit.BUTTON_HEIGHT)
			else UDim2.fromOffset(172, UiKit.BUTTON_HEIGHT)
		parts.price.Position = UDim2.new(1, -(UiKit.ROW_RIGHT + parts.buy.Size.X.Offset + UiKit.PRICE_GAP), 0.5, 0)
		if not nextLevel then
			-- At the top level: a gold star and MAX instead of a price and a button.
			Style.setOwnedLook(parts, "MAX", Style.GOLD, "gold", "star")
		end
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

function Shop.start()
	plotRef = OwnPlot.wait()
	gui = Style.screen("Shop")
	gui.DisplayOrder = 7 -- above the DJ set's lanes (UI/SetUI, 6)
	canvas = Style.canvas(gui)

	-- The button at the right edge: a pink->orange pill with a cart and SHOP, and the key letter on a small tile.
	iconButton = Style.button(
		canvas,
		"Open",
		"SHOP",
		UDim2.fromOffset(BUTTON_WIDTH, BUTTON_HEIGHT),
		UDim2.new(1, -UiKit.EDGE, 0, BUTTON_Y),
		"accent"
	)
	iconButton.AnchorPoint = Vector2.new(1, 0.5)
	Style.buttonIcon(iconButton, "cart", 32)
	if not UserInputService.TouchEnabled then
		local badge = Instance.new("Frame")
		badge.Name = "KeyBadge"
		badge.Position = UDim2.fromOffset(-12, -14)
		badge:SetAttribute("UiOverhang", true)
		badge.Size = UDim2.fromOffset(KEY_BADGE, KEY_BADGE)
		badge.BackgroundColor3 = Style.TEXT
		badge.BorderSizePixel = 0
		badge.ZIndex = 3
		badge.Parent = iconButton
		Style.corner(badge, UDim.new(0, 9))
		Style.stroke(badge, Style.OUTLINE_COLOUR)
		local key = Style.label(badge, "Key", "B", UDim2.fromScale(1, 1), UDim2.new(), UiKit.INK)
		key.ZIndex = 4
		key.TextScaled = false
		key.TextSize = 20
		local keyOutline = key:FindFirstChild("TextOutline")
		if keyOutline then
			keyOutline:Destroy() -- a dark letter on a light tile needs none
		end
	end
	iconButton.Activated:Connect(Shop.toggle)
	Style.onResize(function()
		if Style.isPhone() then
			iconButton.AnchorPoint = Vector2.new(1, 0)
			iconButton.Position = UDim2.new(1, -UiKit.EDGE, 0, PHONE_BUTTON_TOP)
		else
			iconButton.AnchorPoint = Vector2.new(1, 0.5)
			iconButton.Position = UDim2.new(1, -UiKit.EDGE, 0, BUTTON_Y)
		end
	end)

	-- The panel: `layout` sizes it to hug its rows.
	panel = Style.panel(
		canvas,
		"Panel",
		UDim2.fromOffset(PANEL_WIDTH, 600),
		UDim2.new(0.5, 0, 0, PANEL_TOP + 300),
		Vector2.new(0.5, 0.5),
		true
	)
	panel.Visible = false
	Style.title(panel, "SHOP", 196)
	Style.closeButton(panel).Activated:Connect(Shop.close)
	-- A narrow screen shrinks the panel to its width; its height is `layout`'s (the list scrolls).
	Style.fit(panel, PANEL_WIDTH + 40, math.huge)
	Style.onResize(layout)

	-- The tabs, with their icons.
	tabButtons.items = Style.tab(
		panel,
		"UpgradesTab",
		"Upgrades",
		UDim2.fromOffset(UPGRADES_TAB_WIDTH, UiKit.TAB_HEIGHT),
		UDim2.fromOffset(UiKit.PANEL_PAD, TAB_TOP),
		"bolt"
	)
	tabButtons.staff = Style.tab(
		panel,
		"StaffTab",
		"Staff",
		UDim2.fromOffset(STAFF_TAB_WIDTH, UiKit.TAB_HEIGHT),
		UDim2.fromOffset(UiKit.PANEL_PAD + UPGRADES_TAB_WIDTH + TAB_GAP, TAB_TOP),
		"person"
	)
	tabButtons.items.Activated:Connect(function()
		showTab("items")
	end)
	tabButtons.staff.Activated:Connect(function()
		showTab("staff")
	end)

	list = Style.list(
		panel,
		"List",
		UDim2.fromOffset(UiKit.PANEL_PAD - 4, LIST_TOP),
		UDim2.fromOffset(PANEL_WIDTH - 2 * UiKit.PANEL_PAD + 14, 400)
	)

	-- The floor's progress under the list: its name, how many items are built, and a green bar of segments.
	progressFrame = Instance.new("Frame")
	progressFrame.Name = "Progress"
	progressFrame.AnchorPoint = Vector2.new(0, 1)
	progressFrame.Position = UDim2.new(0, UiKit.PANEL_PAD, 1, -BOTTOM)
	progressFrame.Size = UDim2.new(1, -2 * UiKit.PANEL_PAD, 0, PROGRESS - 16)
	progressFrame.BackgroundTransparency = 1
	progressFrame.Parent = panel
	progressLabel = Style.label(progressFrame, "Name", "", UDim2.new(0.6, 0, 0, 24), UDim2.new(), Style.TEXT)
	progressLabel.TextScaled = false
	progressLabel.TextSize = UiKit.TAB_TEXT
	progressLabel.TextXAlignment = Enum.TextXAlignment.Left
	progressCount =
		Style.label(progressFrame, "Count", "", UDim2.new(0.4, 0, 0, 24), UDim2.fromScale(0.6, 0), Style.GOOD)
	progressCount.TextScaled = false
	progressCount.TextSize = UiKit.TAB_TEXT
	progressCount.TextXAlignment = Enum.TextXAlignment.Right
	local _, set =
		Style.progressBar(progressFrame, "Bar", 10, UDim2.new(1, 0, 0, 44), UDim2.fromOffset(0, 36), nil, "buy")
	setProgress = set

	Remotes.event("BuyResult").OnClientEvent:Connect(function(ok: unknown, why: unknown)
		if ok == true then
			Sfx.play("buy")
			local bought = lastBought
			if bought then
				Hud.toast(bought.title, bought.detail)
			end
		else
			Hud.float(REFUSALS[tostring(why)] or "That didn't go through", Style.BAD)
		end
		lastBought = nil
		refresh()
		layout()
	end)
	Remotes.event("StaffResult").OnClientEvent:Connect(function(ok: unknown, roleId: unknown, why: unknown)
		if ok == true then
			Sfx.play("buy")
			local role = if typeof(roleId) == "string" then StaffRules.find(roleId) else nil
			Hud.toast((if role then role.name else "Staff") .. " hired!", if role then role.job else "")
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
	rebuild()
end

return Shop
