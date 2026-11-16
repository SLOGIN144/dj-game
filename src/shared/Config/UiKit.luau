--!strict
-- UI Kit v2 (Figma "DJ Club Tycoon - UI Kit v2", pictures in docs/concept/ui-v2/): every colour, size and
-- number the screen look is made of. Style.luau builds from these and panels never set their own.

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function pair(top: Color3, bottom: Color3)
	return { top = top, bottom = bottom }
end

local UiKit = {}

UiKit.INK = rgb(18, 15, 43) -- #120F2B: outlines, shadows, text outlines
UiKit.OUTLINE = 3 -- px, on everything
UiKit.RIM = rgb(163, 166, 245) -- #A3A6F5: the thin inner rim of a panel
UiKit.RIM_TRANSPARENCY = 0.65 -- 35% opaque
UiKit.RIM_THICKNESS = 2
UiKit.SHADOW_TRANSPARENCY = 0.25 -- #120F2B at 75%
UiKit.TEXT_OUTLINE = 2
UiKit.TEXT_DROP = 2 -- hard drop under the letters

UiKit.PANEL_RADIUS = 24
UiKit.PANEL_SHADOW = 8
UiKit.BUTTON_RADIUS = 20
UiKit.BUTTON_HEIGHT = 68
UiKit.BUTTON_SHADOW = 5
UiKit.BUTTON_LIP = 7 -- darker bottom lip, px
UiKit.PRESS = 4 -- px a pressed button's content sinks (3-4)
UiKit.PRESSED_SHADOW = 1
UiKit.SELECT_RING = 5 -- white ring around a gamepad-selected button
UiKit.ROW_RADIUS = 20
UiKit.ROW_SHADOW = 5
UiKit.THUMB = 80 -- list row thumbnail tile
UiKit.CLOSE_SIZE = 64
UiKit.PLAQUE_HEIGHT = 52
UiKit.TAB_HEIGHT = 56
UiKit.COIN_SIZE = 88
UiKit.BADGE_SIZE = 96
UiKit.MIN_BUTTON = 44 -- thumb size on a phone
UiKit.MIN_TEXT_PHONE = 12
UiKit.MIN_TEXT = 16
UiKit.TOP_BAR = 60 -- px the top of the screen stays free (Roblox top bar)

-- Transparency of the glass surfaces (the game shows through): 1 - opacity.
UiKit.PANEL_TRANSPARENCY = 0.25
UiKit.ROW_TRANSPARENCY = 0.15
UiKit.GLASS_BUTTON_TRANSPARENCY = 0.2
UiKit.LIP_TRANSPARENCY = 0.7 -- black 30%
UiKit.GLOSS_TRANSPARENCY = 0.55 -- white 45%

-- Gradients, light/start -> base/end. `horizontal` ones run left to right, the rest top to bottom.
UiKit.PAINT = {
	panel = pair(rgb(62, 58, 126), rgb(34, 30, 76)),
	row = pair(rgb(46, 42, 102), rgb(26, 23, 64)),
	glass = pair(rgb(76, 71, 150), rgb(42, 37, 96)),
	buy = pair(rgb(108, 242, 143), rgb(34, 197, 94)),
	main = pair(rgb(255, 45, 122), rgb(255, 159, 67)), -- pink -> orange, horizontal
	confirm = pair(rgb(99, 189, 255), rgb(47, 128, 237)),
	special = pair(rgb(190, 145, 255), rgb(139, 77, 255)),
	cancel = pair(rgb(255, 128, 128), rgb(239, 59, 59)),
	disabled = pair(rgb(179, 181, 196), rgb(124, 127, 147)),
	well = pair(rgb(18, 15, 43), rgb(18, 15, 43)),
}
UiKit.HORIZONTAL = { main = true, plaque = true, tabOn = true }
UiKit.PLAQUE = pair(rgb(255, 45, 122), rgb(255, 159, 67))
UiKit.TAB_OFF = rgb(46, 42, 102)

UiKit.WELL = rgb(18, 15, 43) -- price pill, money pill (60% opaque)
UiKit.WELL_TRANSPARENCY = 0.4
UiKit.TEXT = rgb(255, 255, 255)
UiKit.MUTED = rgb(201, 199, 242) -- #C9C7F2: detail lines
UiKit.TAB_MUTED = rgb(150, 148, 200)
UiKit.GOLD = rgb(255, 210, 63) -- #FFD23F
UiKit.GOOD = rgb(92, 242, 126) -- #5CF27E: income, OWNED
UiKit.BAD = rgb(255, 122, 134) -- #FF7A86: can't afford
UiKit.WARN = rgb(255, 159, 67)

-- Fonts. Fredoka One is a built-in enum font; Montserrat comes from the content folder by name
-- (Font.fromName("Montserrat", SemiBold)) and Style falls back to a built-in if it can't load.
UiKit.TITLE_FONT = Enum.Font.FredokaOne
UiKit.BODY_FONT_NAME = "Montserrat"
UiKit.BODY_FONT_FALLBACK = Enum.Font.BuilderSansMedium
UiKit.TITLE_SIZE = 24
UiKit.DETAIL_SIZE = 18
UiKit.MONEY_SIZE = 36

-- Generated icons (PNG, white on transparent, the coin in gold). Empty until uploaded: Style then draws a
-- text fallback where there is one. Set by tools/icons (asset ids come from the upload, never guessed).
UiKit.ICONS = {
	cart = "rbxassetid://78859468323183",
	music = "rbxassetid://116229558050811",
	headphones = "rbxassetid://78169562730712",
	gear = "rbxassetid://109605879389251",
	person = "rbxassetid://104105017353333",
	star = "rbxassetid://139604056111272",
	lock = "rbxassetid://130095552292122",
	bolt = "rbxassetid://84383489433921",
	arrow = "rbxassetid://134264026893825",
	power = "rbxassetid://109369505746355",
	ticket = "rbxassetid://84935321705664",
	check = "rbxassetid://97257627682730",
	x = "rbxassetid://75006151629715",
	sparkle = "rbxassetid://83958817227366",
	coin = "rbxassetid://98741924464318",
}

return UiKit
