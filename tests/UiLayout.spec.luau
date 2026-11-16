--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local T = require(script.Parent.TestUtil)
local UiLayout = require(ReplicatedStorage.Shared.Util.UiLayout)

type Node = UiLayout.Node

local function offset(x: number, y: number): UiLayout.Dim
	return { xs = 0, xo = x, ys = 0, yo = y }
end

local function node(name: string, kind: UiLayout.Kind, size: UiLayout.Dim, position: UiLayout.Dim?): Node
	return {
		name = name,
		kind = kind,
		size = size,
		position = position or offset(0, 0),
		anchor = { x = 0, y = 0 },
		children = {},
	}
end

local function rules(roots: { Node }, width: number?, height: number?): { [string]: number }
	local found = {}
	for _, issue in UiLayout.check(roots, width or 1000, height or 1000) do
		found[issue.rule] = (found[issue.rule] or 0) + 1
	end
	return found
end

local function depthButton(name: string, size: UiLayout.Dim, position: UiLayout.Dim?): Node
	local button = node(name, "button", size, position)
	button.hasDepth = true
	button.outline = UiLayout.OUTLINE
	return button
end

return {
	["a clean button passes"] = function()
		T.equal(next(rules({ depthButton("Ok", offset(100, 44)) })), nil)
	end,

	["a button under the thumb size fails"] = function()
		T.equal(rules({ depthButton("Tiny", offset(100, 43)) })["small-button"], 1)
	end,

	["a button sized by scale is measured on each screen"] = function()
		local button = depthButton("Wide", { xs = 0.1, xo = 0, ys = 0, yo = 44 })
		T.equal(rules({ button }, 1000)["small-button"], nil)
		T.equal(rules({ button }, 400)["small-button"], 1)
	end,

	["siblings that touch fail, with a gap they pass"] = function()
		local function pair(gap: number): Node
			local panel = node("Panel", "frame", offset(300, 100))
			panel.children = {
				node("A", "frame", offset(100, 50)),
				node("B", "frame", offset(100, 50), offset(100 + gap, 0)),
			}
			return panel
		end
		T.equal(rules({ pair(0) })["touching"], 1)
		T.equal(rules({ pair(2) })["touching"], nil)
	end,

	["an invisible tap zone may cover its siblings"] = function()
		local panel = node("Panel", "frame", offset(300, 100))
		local label = node("A", "text", offset(100, 50))
		label.text = "Hello"
		local tap = node("Skip", "button", { xs = 1, xo = 0, ys = 1, yo = 0 })
		tap.tapZone = true
		panel.children = { label, tap }
		T.equal(rules({ panel })["touching"], nil)
		T.equal(rules({ panel })["flat-button"], nil)
	end,

	["roots on one screen must not touch, unless one is a modal panel"] = function()
		local left = node("Money", "frame", offset(300, 70))
		local right = node("Tracker", "frame", offset(200, 70), offset(250, 0))
		T.equal(rules({ left, right })["touching"], 1)
		right.modal = true
		T.equal(rules({ left, right })["touching"], nil)
	end,

	["a child sticking out of its parent fails"] = function()
		local panel = node("Panel", "frame", offset(100, 100))
		panel.children = { node("Out", "frame", offset(50, 50), offset(60, 0)) }
		T.equal(rules({ panel })["outside"], 1)
	end,

	["a child that overhangs on purpose may stick out of its parent"] = function()
		local panel = node("Panel", "frame", offset(100, 100))
		local plaque = node("Title", "frame", offset(50, 50), offset(60, 0))
		plaque.overhang = true
		panel.children = { plaque }
		T.equal(rules({ panel })["outside"], nil)
	end,

	["a root past the screen's edge fails"] = function()
		T.equal(rules({ node("Wide", "frame", offset(500, 50)) }, 400)["outside"], 1)
	end,

	["list rows are stacked with padding and gap, and may scroll past the edge"] = function()
		local list = node("List", "frame", offset(200, 100))
		list.layout = "vertical"
		list.gap = 8
		list.scrolls = true
		list.padding = { top = 4, bottom = 4, left = 4, right = 10 }
		for index = 1, 3 do
			list.children[index] = node("Row" .. index, "frame", { xs = 1, xo = 0, ys = 0, yo = 60 })
		end
		T.equal(next(rules({ list })), nil)
		local placed = UiLayout.place(list, 200, 100)
		T.equal(placed.children[1].rect.y, 4)
		T.equal(placed.children[2].rect.y, 72)
		T.equal(placed.children[3].rect.w, 186)
	end,

	["a size limit holds on a big screen"] = function()
		local panel = node("Panel", "frame", { xs = 0.9, xo = 0, ys = 0.9, yo = 0 })
		panel.maxSize = { x = 470, y = 450 }
		local placed = UiLayout.place(panel, 1920, 1080)
		T.equal(placed.rect.w, 470)
		T.equal(placed.rect.h, 450)
	end,

	["an anchor places from its own point"] = function()
		local panel = node("Panel", "frame", offset(100, 100), { xs = 0.5, xo = 0, ys = 0.5, yo = 0 })
		panel.anchor = { x = 0.5, y = 0.5 }
		local placed = UiLayout.place(panel, 1000, 1000)
		T.equal(placed.rect.x, 450)
		T.equal(placed.rect.y, 450)
	end,

	["centred with a stray offset fails, within 1.5 px passes"] = function()
		local function centred(x: number): Node
			local frame = node("Mid", "frame", offset(100, 50), { xs = 0.5, xo = x, ys = 0, yo = 0 })
			frame.anchor = { x = 0.5, y = 0 }
			return frame
		end
		T.equal(rules({ centred(1.5) })["off-centre"], nil)
		T.equal(rules({ centred(2) })["off-centre"], 1)
	end,

	["scaled text that ends up tiny fails, fixed text is read as set"] = function()
		local label = node("Long", "text", offset(100, 20))
		label.text = string.rep("x", 40)
		label.textScaled = true
		T.equal(rules({ label })["small-text"], 1)
		label.text = "Short"
		T.equal(rules({ label })["small-text"], nil)
		label.textScaled = false
		label.textSize = 11
		T.equal(rules({ label })["small-text"], 1)
	end,

	["empty text can't be too small and doesn't touch anything"] = function()
		local panel = node("Panel", "frame", offset(300, 100))
		local empty = node("Grade", "text", offset(100, 5))
		empty.text = ""
		empty.textScaled = true
		panel.children = { node("A", "frame", offset(100, 50)), empty }
		T.equal(next(rules({ panel })), nil)
	end,

	["an outline of another thickness fails"] = function()
		local frame = node("Panel", "frame", offset(100, 100))
		frame.outline = 1.5
		T.equal(rules({ frame })["mixed-outline"], 1)
	end,

	["a button without the depth stack fails"] = function()
		T.equal(rules({ node("Flat", "button", offset(100, 44)) })["flat-button"], 1)
	end,

	["a square opaque box around a button fails, a panel with depth passes"] = function()
		local box = node("Box", "frame", offset(200, 100))
		box.opaque = true
		box.children = { depthButton("Ok", offset(100, 44)) }
		T.equal(rules({ box })["stray-box"], 1)
		box.rounded = true
		T.equal(rules({ box })["stray-box"], nil)
	end,

	["the parts of a drawing may overlap and stick out"] = function()
		local slider = node("Bar", "frame", offset(100, 10))
		slider.graphic = true
		slider.children = {
			node("Fill", "frame", offset(50, 10)),
			node("Knob", "frame", offset(20, 20), offset(40, -5)),
		}
		T.equal(next(rules({ slider })), nil)
	end,

	["wrapped text gets its size from the whole box"] = function()
		local label = node("Line", "text", offset(390, 40))
		label.text = string.rep("x", 100)
		label.textScaled = true
		T.equal(rules({ label })["small-text"], 1)
		label.textWrapped = true
		T.equal(rules({ label })["small-text"], nil)
	end,

	["an invisible container's children count at screen level, not its empty box"] = function()
		local bottom = node("Bottom", "frame", offset(400, 300))
		bottom.children = { node("Button", "frame", offset(50, 50), offset(0, 250)) }
		local other = node("Other", "frame", offset(100, 100))
		T.equal(rules({ bottom, other })["touching"], nil)
		other.position = offset(0, 220)
		T.equal(rules({ bottom, other })["touching"], 1)
	end,

	["on a scaled canvas sizes are design px and the minimums real px"] = function()
		-- 60 design px at half scale is 30 real px: under a thumb's 44.
		local button = depthButton("Buy", offset(60, 60))
		T.equal(next(UiLayout.check({ button }, 1000, 1000, 1)), nil)
		local found = UiLayout.check({ button }, 1000, 1000, 0.5)
		T.equal(#found, 1)
		T.equal(found[1].rule, "small-button")
		-- The canvas is the screen divided by the scale: 1500 design px fit on a 1000 px screen at 0.5 ...
		local wide = node("Wide", "frame", offset(1500, 100))
		T.equal(#UiLayout.check({ wide }, 1000, 1000, 0.5), 0)
		-- ... but not at full scale.
		T.equal(UiLayout.check({ wide }, 1000, 1000, 1)[1].rule, "outside")
	end,

	["hidden things are not checked"] = function()
		local tiny = depthButton("Tiny", offset(10, 10))
		tiny.hidden = true
		T.equal(next(rules({ tiny })), nil)
	end,
}
