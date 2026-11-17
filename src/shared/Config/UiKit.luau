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

-- Design pixels. Every size below is in px of a 1920x1080 screen: the reference pictures in docs/concept/ui-v2/ are
-- 960x540, so a reference px is 2 design px. Style.canvas scales the design to the real screen (by its height), and
-- never below PHONE_SCALE, where a phone gets its own arrangement (11-hud-phone.png, 10-dj-set-phone.png).
UiKit.DESIGN_HEIGHT = 1080
UiKit.PHONE_SCALE = 0.68 -- 11-hud-phone.png: the gear, the toast and the shop button are drawn at about 0.68
UiKit.PHONE_WIDTH = 1300 -- a canvas narrower than this (design px) is a phone: the HUD moves to its phone layout
UiKit.EDGE = 22 -- design px from the screen's edges to the HUD (01-hud.png: 11 reference px)
UiKit.PANEL_TOP = 136 -- a list panel's top edge, under the HUD (02-shop-upgrades.png: 98 ref px less the top bar)
UiKit.PANEL_TOP_PHONE = 44 -- on a phone it covers the HUD while it is open, or only one row would fit
UiKit.PANEL_FIT_MARGIN = 24 -- design px a panel keeps from the canvas edges when it has to shrink to fit
-- Where the DJ set's right column (now playing, BPM, COMBO; UI/SetUI) ends, so the dialogue's chip goes under it.
UiKit.SET_COLUMN_BOTTOM = 684
UiKit.SET_COLUMN_BOTTOM_PHONE = 365

UiKit.PANEL_RADIUS = 24
UiKit.PANEL_SHADOW = 8
UiKit.PANEL_PAD = 40 -- rows and controls start this far in from a panel's sides (02-shop-upgrades.png: 20 ref px)
UiKit.BUTTON_RADIUS = 20
UiKit.BUTTON_HEIGHT = 68
UiKit.BUTTON_TEXT = 26 -- the word on a row button (BUY, HIRE, BOOK)
UiKit.BUTTON_SHADOW = 5
UiKit.BUTTON_LIP = 7 -- darker bottom lip, px
UiKit.PRESS = 4 -- px a pressed button's content sinks (3-4)
UiKit.PRESSED_SHADOW = 1
UiKit.SELECT_RING = 5 -- white ring around a gamepad-selected button
UiKit.ROW_RADIUS = 20
UiKit.ROW_SHADOW = 5
UiKit.ROW_HEIGHT = 100 -- a list row (02-shop-upgrades.png: 50 ref px)
UiKit.ROW_GAP = 8
UiKit.THUMB = 76 -- list row thumbnail tile
UiKit.THUMB_RADIUS = 16
UiKit.ROW_TEXT_LEFT = 112 -- where a row's name starts
UiKit.ROW_BUTTON_WIDTH = 120 -- BUY, HIRE
UiKit.ROW_RIGHT = 18 -- the button's gap to the row's right edge
UiKit.PRICE_WIDTH = 156
UiKit.PRICE_HEIGHT = 48
UiKit.PRICE_GAP = 20 -- between the price pill and the button
UiKit.ROW_TITLE_SIZE = 24 -- a row's name, Montserrat Bold
UiKit.CLOSE_SIZE = 68
UiKit.CLOSE_INSET = 8 -- the close button's centre sits this far in from the panel's top right corner
UiKit.PLAQUE_HEIGHT = 64
UiKit.PLAQUE_TEXT = 32
UiKit.TAB_HEIGHT = 66 -- 60 in the reference; 66 keeps 44 real px at the phone's 0.68
UiKit.TAB_TEXT = 20
UiKit.COIN_SIZE = 88
UiKit.BADGE_SIZE = 72 -- the floor badge beside the money (01-hud.png: 36 ref px)
UiKit.GEAR_SIZE = 68
UiKit.MIN_BUTTON = 44 -- thumb size on a phone (real px)
UiKit.MIN_TEXT_PHONE = 12
UiKit.MIN_TEXT = 16
UiKit.CAPTION = 18 -- the smallest caption: 12 real px at the phone's 0.68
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
	gold = pair(rgb(255, 214, 90), rgb(255, 159, 67)), -- the yellow thumbnail tile and the host's badge
}
-- Thumbnail tiles in a list take these paints in turn (02-shop-upgrades.png: violet, pink, blue, purple, yellow).
UiKit.TILE_PAINTS = { "special", "main", "confirm", "special", "gold" }
-- The icon and tile paint of a shop row, by the item's room-kit slot (Config/Items) and by staff role
-- (02-shop-upgrades.png: lights sparkle on violet, dance floor star on pink, mixer headphones, neon bolt on yellow;
-- 03-shop-staff.png: bouncer, cashier, technician, bartender, host).
UiKit.SLOT_LOOK = {
	booth = { icon = "headphones", paint = "main" },
	speakers = { icon = "music", paint = "confirm" },
	lounge = { icon = "person", paint = "confirm" },
	lights = { icon = "sparkle", paint = "special" },
	gear = { icon = "headphones", paint = "special" },
	dancefloor = { icon = "star", paint = "main" },
	counter = { icon = "ticket", paint = "buy" },
	neon = { icon = "bolt", paint = "gold" },
	board = { icon = "star", paint = "confirm" },
	disco = { icon = "sparkle", paint = "confirm" },
	sparks = { icon = "sparkle", paint = "gold" },
	register = { icon = "ticket", paint = "buy" },
	popper = { icon = "sparkle", paint = "main" },
	fireworks = { icon = "sparkle", paint = "cancel" },
	co2 = { icon = "sparkle", paint = "confirm" },
}
UiKit.STAFF_LOOK = {
	bouncer = { icon = "person", paint = "special" },
	cashier = { icon = "ticket", paint = "buy" },
	technician = { icon = "gear", paint = "confirm" },
	bartender = { icon = "person", paint = "cancel" },
	host = { icon = "person", paint = "gold" },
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
UiKit.MONEY_SIZE = 32 -- the cash on the money counter (01-hud.png: 16 ref px)
UiKit.INCOME_SIZE = 16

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
