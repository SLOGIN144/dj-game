--!strict
-- The small tag over a guest on hover (mouse) or tap (touch): rarity and role, home floor, and what it earns per second
-- (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md, "Seeing who is special"). It works for everyone, so a
-- visitor sees the same tags on the owner's guests. Gamepad has no pointer: the guest list (UI/GuestList) shows the
-- same lines there.
--
-- Under every panel (DisplayOrder -1, like the guests' bubbles: roblox-ui skill), through Style. The per-frame follow
-- runs only while the tag shows (vault: Script Performance, idle gate). Started by UI/GuestList.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local GuestRarity = require(ReplicatedStorage.Shared.Config.GuestRarity)
local GuestView = require(ReplicatedStorage.Shared.Util.GuestView)
local Guests = require(script.Parent.Parent.Controllers.Guests)
local Style = require(script.Parent.Style)
local View = require(ReplicatedStorage.Shared.Config.GuestView)

local GuestTag = {}

-- Design px (Style.canvas).
local WIDTH = 360
local HEIGHT = 124
local EDGE = 8
local ABOVE = 1.2 -- studs over the head where the tag's bottom edge sits (times the guest's size)

local panel: Frame
local titleLabel: TextLabel
local detailLabel: TextLabel
local rateLabel: TextLabel
local shown: Guests.Picked? = nil
local hideAt = math.huge -- os.clock() when a tapped tag goes; math.huge while a hovered one stays
local follow: RBXScriptConnection? = nil
local held = false -- a panel is open: no tags
local lastLook = 0

local function hide()
	panel.Visible = false
	shown = nil
	if follow then
		follow:Disconnect()
		follow = nil
	end
end

-- Puts the tag over the guest, kept on the screen.
local function place()
	local picked = shown
	local camera = workspace.CurrentCamera
	if not picked or not camera or not picked.head.Parent or os.clock() > hideAt then
		hide()
		return
	end
	local point, onScreen = camera:WorldToViewportPoint(picked.head.Position + Vector3.new(0, ABOVE * picked.scale, 0))
	if not onScreen then
		hide()
		return
	end
	local scale = Style.scale()
	local width = camera.ViewportSize.X / scale
	local x = math.clamp(point.X / scale, WIDTH / 2 + EDGE, math.max(width - WIDTH / 2 - EDGE, WIDTH / 2 + EDGE))
	local y = math.max(point.Y / scale, HEIGHT + EDGE)
	panel.Position = UDim2.fromOffset(x, y)
end

-- `until_` is when a tapped tag goes (`until` is a Luau keyword).
local function show(picked: Guests.Picked, until_: number)
	local tag = GuestView.tag(picked.data)
	local colour = GuestRarity.byId[picked.data.rarity].colour
	titleLabel.Text = tag.title
	titleLabel.TextColor3 = colour
	detailLabel.Text = tag.detail
	rateLabel.Text = "Earns " .. tag.rate
	Style.outline(panel, colour)
	hideAt = until_
	shown = picked
	panel.Visible = true
	place()
	if not follow then
		follow = RunService.RenderStepped:Connect(place)
	end
end

local function look(at: Vector2, radius: number, until_: number)
	local picked = Guests.pick(at.X, at.Y, radius)
	if picked and not held then
		show(picked, until_)
	elseif shown then
		hide()
	end
end

-- While a panel is open (UI/GuestList) there are no tags.
function GuestTag.hold(on: boolean)
	held = on
	if on and shown then
		hide()
	end
end

function GuestTag.start()
	local gui = Style.screen("GuestTag")
	gui.IgnoreGuiInset = true -- positions are the camera's viewport px, which count the top bar
	gui.DisplayOrder = -1
	local canvas = Style.canvas(gui)
	panel = Style.panel(canvas, "Back", UDim2.fromOffset(WIDTH, HEIGHT), UDim2.new(), Vector2.new(0.5, 1))
	panel.Visible = false
	local function line(name: string, y: number, size: number, colour: Color3, font: Font): TextLabel
		local label =
			Style.label(panel, name, "", UDim2.new(1, -32, 0, size + 6), UDim2.fromOffset(16, y), colour, font)
		label.TextScaled = false
		label.TextSize = size
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextTruncate = Enum.TextTruncate.AtEnd
		return label
	end
	titleLabel = line("Title", 12, 26, Style.TEXT, Style.BODY_BOLD)
	detailLabel = line("Detail", 50, 20, Style.MUTED, Style.BODY)
	rateLabel = line("Rate", 80, 26, Style.GOLD, Style.FONT)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Mouse: a tag while the pointer is on a guest and not on a panel.
	UserInputService.InputChanged:Connect(function(input, processed)
		if input.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		local now = os.clock()
		if now - lastLook < View.hoverEvery then
			return
		end
		lastLook = now
		if processed then
			if shown then
				hide()
			end
			return
		end
		look(UserInputService:GetMouseLocation(), View.hoverRadius, math.huge)
	end)
	-- Touch: a tap on a guest shows the tag for a few seconds; a tap elsewhere hides it. A touch position counts from
	-- under the top bar; the camera's viewport points count the bar, so it is added back.
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.UserInputType ~= Enum.UserInputType.Touch or processed then
			return
		end
		local at = Vector2.new(input.Position.X, input.Position.Y) + GuiService:GetGuiInset()
		look(at, View.hoverRadius * 1.5, os.clock() + View.tagSeconds)
	end)
end

return GuestTag
