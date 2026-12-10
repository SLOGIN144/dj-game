--!strict
-- A Studio-only check of the live UI on four screen sizes (Util/UiLayout has the rules). Studio can't
-- resize its window from a script, so positions are worked out rather than measured. To run it, in
-- the Client during Play: game.Players.LocalPlayer:SetAttribute("UiCheck", os.clock())
-- The report goes to the Output, one line per issue.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FrontDeskHud = require(script.Parent.FrontDeskHud)
local GuestList = require(script.Parent.GuestList)
local Shop = require(script.Parent.Shop)
local Style = require(script.Parent.Style)
local UiLayout = require(ReplicatedStorage.Shared.Util.UiLayout)

local UiChecker = {}

local SCREENS = {
	{ name = "small phone", width = 667, height = 375 },
	{ name = "tablet", width = 1024, height = 768 },
	{ name = "laptop", width = 1366, height = 768 },
	{ name = "full HD", width = 1920, height = 1080 },
}

-- The screens to check, whether they're open now or not.
local GUIS = {
	"Hud",
	"Shop",
	"Goals",
	"Settings",
	"Dialogue",
	"TrackShop",
	"DjBoard",
	"Decks",
	"Set",
	"GuestList",
	"MakeRoom",
	"WelcomeBack",
}
-- Panels that float in the world (BillboardGuis in pixels), checked alone: they follow their part, so where they
-- land on the screen says nothing about what they touch there.
local BILLBOARDS = { "FrontDesk" }
-- Panels that cover the screen on purpose, so what's under them doesn't count as touching.
local MODAL = { Panel = true, Reveal = true }
local function dim(value: UDim2): UiLayout.Dim
	return { xs = value.X.Scale, xo = value.X.Offset, ys = value.Y.Scale, yo = value.Y.Offset }
end

local function snapshot(object: GuiObject, isRoot: boolean): UiLayout.Node
	local kind: UiLayout.Kind = if object:IsA("GuiButton")
		then "button"
		elseif object:IsA("TextLabel") then "text"
		else "frame"
	local surface = object:FindFirstChild("Surface")
	local node: UiLayout.Node = {
		name = object.Name,
		kind = kind,
		size = dim(object.Size),
		position = dim(object.Position),
		anchor = { x = object.AnchorPoint.X, y = object.AnchorPoint.Y },
		children = {},
		-- Everything at screen level may be shown at some point, whatever it's doing right now.
		hidden = not isRoot and not object.Visible,
		modal = isRoot and (MODAL[object.Name] == true or object:GetAttribute("UiModal") == true),
		opaque = object.BackgroundTransparency < 1,
		rounded = object:FindFirstChildOfClass("UICorner") ~= nil,
		hasDepth = surface ~= nil,
		graphic = object:GetAttribute("UiGraphic") == true,
		overhang = object:GetAttribute("UiOverhang") == true,
	}
	if object:IsA("TextLabel") then
		node.text = object.Text
		node.textScaled = object.TextScaled
		node.textWrapped = object.TextWrapped
		node.textSize = object.TextSize
	elseif object:IsA("TextButton") and not surface and object.BackgroundTransparency == 1 and object.Text == "" then
		node.tapZone = true
	end
	if object:IsA("ScrollingFrame") then
		node.scrolls = true
	end
	local stroke = (surface or object):FindFirstChildOfClass("UIStroke")
	-- Outlines around letters have their own thickness (Style.overGame).
	if stroke and not object:IsA("TextLabel") then
		node.outline = stroke.Thickness
	end
	for _, child in object:GetChildren() do
		if child:IsA("UISizeConstraint") then
			node.maxSize = { x = child.MaxSize.X, y = child.MaxSize.Y }
		elseif child:IsA("UIListLayout") then
			node.layout = if child.FillDirection == Enum.FillDirection.Vertical then "vertical" else "horizontal"
			node.gap = child.Padding.Offset
		elseif child:IsA("UIPadding") then
			node.padding = {
				top = child.PaddingTop.Offset,
				bottom = child.PaddingBottom.Offset,
				left = child.PaddingLeft.Offset,
				right = child.PaddingRight.Offset,
			}
		elseif
			child:IsA("GuiObject")
			and child.Name ~= "Shadow"
			and child.Name ~= "Surface"
			and child:GetAttribute("UiDecor") ~= true -- a drawing round other things (a frame line)
		then
			table.insert(node.children, snapshot(child, false))
		end
	end
	return node
end

local function report()
	-- The shop builds its rows when it opens; the guest list and the make-room panel are filled with sample guests.
	Shop.open()
	GuestList.preview(true)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local roots: { UiLayout.Node } = {}
	for _, name in GUIS do
		local gui = playerGui:FindFirstChild(name)
		-- Held hidden for now (Style.hold): it can't show until it's released.
		if gui and gui:GetAttribute("UiHeld") ~= true then
			-- What a module builds sits on its canvas (Style.canvas), which is the screen in design px.
			local children = gui:GetChildren()
			for _, child in gui:GetChildren() do
				if child:GetAttribute("UiCanvas") == true then
					for _, inner in child:GetChildren() do
						table.insert(children, inner)
					end
				end
			end
			for _, child in children do
				if
					child:IsA("GuiObject")
					and child.Name ~= "Float"
					and child:GetAttribute("UiHeld") ~= true
					and child:GetAttribute("UiCanvas") ~= true
				then
					table.insert(roots, snapshot(child, true))
				end
			end
		end
	end
	Shop.close()
	GuestList.preview(false)

	-- A ScreenGui starts below Roblox's top bar.
	local topInset = GuiService:GetGuiInset()
	local total = 0
	for _, screen in SCREENS do
		local scale = Style.designScale(Vector2.new(screen.width, screen.height))
		local issues = UiLayout.check(roots, screen.width, screen.height - topInset.Y, scale)
		total += #issues
		print(
			string.format(
				"[UiCheck] %s (%dx%d, x%.2f): %d issues",
				screen.name,
				screen.width,
				screen.height,
				scale,
				#issues
			)
		)
		for _, issue in issues do
			print(string.format("[UiCheck]   %s  %s: %s", issue.rule, issue.path, issue.detail))
		end
	end
	for _, name in BILLBOARDS do
		local gui = playerGui:FindFirstChild(name)
		if gui and gui:IsA("BillboardGui") then
			local panels: { UiLayout.Node } = {}
			for _, child in gui:GetChildren() do
				if child:IsA("GuiObject") then
					table.insert(panels, snapshot(child, true))
				end
			end
			-- On its own canvas: its size is in pixels. A billboard drawn at scale 1 and shrunk by a UIScale names
			-- that canvas in its "UiCanvas" attribute; the checker sees it at scale 1.
			local canvas = gui:GetAttribute("UiCanvas")
			local size = if typeof(canvas) == "Vector2"
				then canvas
				else Vector2.new(gui.Size.X.Offset, gui.Size.Y.Offset)
			local issues = UiLayout.check(panels, size.X, size.Y)
			total += #issues
			print(string.format("[UiCheck] %s billboard (%dx%d): %d issues", name, size.X, size.Y, #issues))
			for _, issue in issues do
				print(string.format("[UiCheck]   %s  %s: %s", issue.rule, issue.path, issue.detail))
			end
			-- Per screen: its scale there, the canvas it takes and its smallest text, which must stay readable.
			if name == "FrontDesk" then
				local smallest = math.huge
				for _, object in gui:GetDescendants() do
					if object:IsA("TextLabel") and not object.TextScaled and object.Text ~= "" then
						smallest = math.min(smallest, object.TextSize)
					end
				end
				for _, screen in SCREENS do
					local fit = FrontDeskHud.scaleFor(screen.height)
					local text = smallest * fit
					if text < UiLayout.MIN_TEXT then
						total += 1
					end
					print(
						string.format(
							"[UiCheck]   %s on %s: scale %.2f, %dx%d px (%d%% of the height), smallest text %.1f px%s",
							name,
							screen.name,
							fit,
							math.ceil(size.X * fit),
							math.ceil(size.Y * fit),
							math.floor(size.Y * fit / screen.height * 100 + 0.5),
							text,
							if text < UiLayout.MIN_TEXT then "  small-text" else ""
						)
					)
				end
			end
		end
	end
	print(string.format("[UiCheck] done, %d issues in all", total))
end

function UiChecker.start()
	if not RunService:IsStudio() then
		return
	end
	Players.LocalPlayer:GetAttributeChangedSignal("UiCheck"):Connect(report)
end

return UiChecker
