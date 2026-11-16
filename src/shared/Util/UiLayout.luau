--!strict
-- Works out where a UI lands on a screen of any size, and checks it against the rules in
-- docs/roblox-ai-workflow.md. Pure: it takes plain tables, so it's tested without Roblox, and
-- UI/UiChecker turns the live UI into these tables. List layouts are worked out here; automatic
-- sizes are not, so anything using them needs a look on the screen too.

local UiLayout = {}

UiLayout.OUTLINE = 3 -- px, the one outline thickness
UiLayout.MIN_BUTTON = 44 -- px, for a thumb
UiLayout.MIN_TEXT = 12 -- px
UiLayout.CENTRE_TOLERANCE = 1.5 -- px
UiLayout.OUTSIDE_TOLERANCE = 1.5 -- px

-- How wide a character of the UI's sans font is, against its height. An estimate, for scaled text.
local CHARACTER_WIDTH = 0.5
-- Real px per design px while a check runs (UI drawn on a scaled canvas, Style.canvas): the thumb and text minimums
-- are real px, so they are compared in design px divided by this.
local realPerDesign = 1
local LINE_HEIGHT = 1.2

export type Kind = "frame" | "button" | "text"
export type Dim = { xs: number, xo: number, ys: number, yo: number }
export type Rect = { x: number, y: number, w: number, h: number }

export type Node = {
	name: string,
	kind: Kind,
	size: Dim,
	position: Dim,
	anchor: { x: number, y: number },
	children: { Node },
	maxSize: { x: number, y: number }?,
	layout: ("vertical" | "horizontal")?, -- a UIListLayout places the children
	gap: number?,
	padding: { top: number, bottom: number, left: number, right: number }?,
	scrolls: boolean?, -- children may run past its edge
	hidden: boolean?,
	modal: boolean?, -- a panel that covers the screen on purpose: other roots may be under it
	tapZone: boolean?, -- an invisible button over its siblings
	graphic: boolean?, -- its children are one drawing (a slider, an icon): they may overlap
	overhang: boolean?, -- it sits over its parent's edge on purpose (a title plaque, a corner close button)
	opaque: boolean?, -- it draws its own background
	rounded: boolean?, -- it has a UICorner
	hasDepth: boolean?, -- it has Style's shadow and surface
	outline: number?, -- its outline's thickness, if it has one
	text: string?,
	textScaled: boolean?,
	textWrapped: boolean?,
	textSize: number?,
}

export type Placed = { node: Node, rect: Rect, path: string, children: { Placed } }
export type Issue = { rule: string, path: string, detail: string }

local function placeInside(node: Node, parent: Rect, path: string, stacked: { x: number, y: number }?): Placed
	local width = parent.w * node.size.xs + node.size.xo
	local height = parent.h * node.size.ys + node.size.yo
	if node.maxSize then
		width = math.min(width, node.maxSize.x)
		height = math.min(height, node.maxSize.y)
	end
	local x, y
	if stacked then
		x, y = stacked.x, stacked.y
	else
		x = parent.x + parent.w * node.position.xs + node.position.xo - width * node.anchor.x
		y = parent.y + parent.h * node.position.ys + node.position.yo - height * node.anchor.y
	end
	local rect: Rect = { x = x, y = y, w = width, h = height }

	local inner: Rect = rect
	if node.padding then
		inner = {
			x = x + node.padding.left,
			y = y + node.padding.top,
			w = width - node.padding.left - node.padding.right,
			h = height - node.padding.top - node.padding.bottom,
		}
	end

	local children: { Placed } = {}
	local cursor = { x = inner.x, y = inner.y }
	for _, child in node.children do
		local childPath = path .. "." .. child.name
		if child.hidden then
			continue
		end
		if node.layout then
			local placed = placeInside(child, inner, childPath, { x = cursor.x, y = cursor.y })
			table.insert(children, placed)
			if node.layout == "vertical" then
				cursor.y += placed.rect.h + (node.gap or 0)
			else
				cursor.x += placed.rect.w + (node.gap or 0)
			end
		else
			table.insert(children, placeInside(child, inner, childPath))
		end
	end
	return { node = node, rect = rect, path = path, children = children }
end

-- Where `node` and everything in it land on a screen of this size.
function UiLayout.place(node: Node, width: number, height: number): Placed
	return placeInside(node, { x = 0, y = 0, w = width, h = height }, node.name)
end

-- Whether the two rects overlap or leave no gap at all.
local function touching(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
		or ((a.x + a.w == b.x or b.x + b.w == a.x) and a.y < b.y + b.h and b.y < a.y + a.h)
		or ((a.y + a.h == b.y or b.y + b.h == a.y) and a.x < b.x + b.w and b.x < a.x + a.w)
end

-- Whether a node takes up room others shouldn't touch: no invisible tap zones, no empty text.
local function solid(placed: Placed): boolean
	local node = placed.node
	if node.tapZone then
		return false
	end
	return not (node.kind == "text" and (node.text == nil or node.text == ""))
end

local function textSize(placed: Placed): number?
	local node = placed.node
	if not node.text or node.text == "" then
		return nil
	end
	if node.textScaled then
		local characters = #node.text * CHARACTER_WIDTH
		if node.textWrapped then
			-- The size at which the wrapped lines just fill the box.
			return math.min(placed.rect.h, math.sqrt(placed.rect.h * placed.rect.w / (characters * LINE_HEIGHT)))
		end
		return math.min(placed.rect.h, placed.rect.w / characters)
	end
	return node.textSize
end

local function checkSiblings(list: { Placed }, issues: { Issue })
	for first = 1, #list do
		for second = first + 1, #list do
			local a, b = list[first], list[second]
			if solid(a) and solid(b) and not a.node.modal and not b.node.modal and touching(a.rect, b.rect) then
				table.insert(issues, {
					rule = "touching",
					path = a.path,
					detail = "touches " .. b.path,
				})
			end
		end
	end
end

local function checkOutside(child: Rect, parent: Rect, path: string, issues: { Issue })
	local over = math.max(
		parent.x - child.x,
		parent.y - child.y,
		child.x + child.w - (parent.x + parent.w),
		child.y + child.h - (parent.y + parent.h)
	)
	if over > UiLayout.OUTSIDE_TOLERANCE then
		table.insert(issues, {
			rule = "outside",
			path = path,
			detail = string.format("%.0f px past its parent", over),
		})
	end
end

local function walk(placed: Placed, issues: { Issue })
	local node = placed.node

	if node.kind == "button" and not node.tapZone then
		if not node.hasDepth then
			table.insert(issues, { rule = "flat-button", path = placed.path, detail = "not built by Style.button" })
		end
	end
	local minButton = UiLayout.MIN_BUTTON / realPerDesign
	if node.kind == "button" and (placed.rect.w < minButton or placed.rect.h < minButton) then
		table.insert(issues, {
			rule = "small-button",
			path = placed.path,
			detail = string.format("%.0f x %.0f px", placed.rect.w * realPerDesign, placed.rect.h * realPerDesign),
		})
	end
	if node.anchor.x == 0.5 and node.position.xs == 0.5 and math.abs(node.position.xo) > UiLayout.CENTRE_TOLERANCE then
		table.insert(issues, {
			rule = "off-centre",
			path = placed.path,
			detail = string.format("%.1f px off", node.position.xo),
		})
	end
	local size = textSize(placed)
	if size and size * realPerDesign < UiLayout.MIN_TEXT then
		table.insert(issues, {
			rule = "small-text",
			path = placed.path,
			detail = string.format("about %.0f px", size * realPerDesign),
		})
	end
	if node.outline and math.abs(node.outline - UiLayout.OUTLINE) > 0.01 then
		table.insert(issues, {
			rule = "mixed-outline",
			path = placed.path,
			detail = string.format("%s px", tostring(node.outline)),
		})
	end
	if node.opaque and not node.rounded then
		for _, child in placed.children do
			if child.node.kind == "button" then
				table.insert(issues, {
					rule = "stray-box",
					path = placed.path,
					detail = "a square box around " .. child.node.name,
				})
				break
			end
		end
	end

	if node.graphic then
		return
	end
	if not node.layout then
		checkSiblings(placed.children, issues)
	end
	for _, child in placed.children do
		if not node.scrolls and not child.node.overhang then
			checkOutside(child.rect, placed.rect, child.path, issues)
		end
		walk(child, issues)
	end
end

-- What takes up room on the screen: an invisible container only holds things, so its children
-- count instead.
local function collectSolid(placed: Placed, into: { Placed })
	local node = placed.node
	if node.kind == "frame" and not node.opaque and not node.hasDepth and not node.graphic and #placed.children > 0 then
		for _, child in placed.children do
			collectSolid(child, into)
		end
	else
		table.insert(into, placed)
	end
end

-- Everything wrong with these screen-level elements on a screen of this size. With `scale` (real px per design px),
-- the roots are laid out on a canvas of width/scale x height/scale design px, as Style.canvas draws them.
function UiLayout.check(roots: { Node }, width: number, height: number, scale: number?): { Issue }
	realPerDesign = scale or 1
	width /= realPerDesign
	height /= realPerDesign
	local issues: { Issue } = {}
	local screen: Rect = { x = 0, y = 0, w = width, h = height }
	local placed: { Placed } = {}
	for _, root in roots do
		if not root.hidden then
			local rootPlaced = UiLayout.place(root, width, height)
			table.insert(placed, rootPlaced)
			checkOutside(rootPlaced.rect, screen, rootPlaced.path, issues)
			walk(rootPlaced, issues)
		end
	end
	-- Across roots only: what's inside one root was checked by `walk`, and a modal panel may cover
	-- anything.
	local solidRoots: { { Placed } } = {}
	for _, rootPlaced in placed do
		if not rootPlaced.node.modal then
			local parts: { Placed } = {}
			collectSolid(rootPlaced, parts)
			table.insert(solidRoots, parts)
		end
	end
	for first = 1, #solidRoots do
		for second = first + 1, #solidRoots do
			for _, a in solidRoots[first] do
				for _, b in solidRoots[second] do
					if solid(a) and solid(b) and touching(a.rect, b.rect) then
						table.insert(issues, { rule = "touching", path = a.path, detail = "touches " .. b.path })
					end
				end
			end
		end
	end
	return issues
end

return UiLayout
