--!strict
-- The track shop panel, opened from the decks: every track with its price and a Buy button, and
-- which ones the player owns or is playing. Tracks cost cash only and can't be played from here
-- (no music library); the server checks each purchase.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Hud = require(script.Parent.Hud)
local OwnPlot = require(script.Parent.Parent.Controllers.OwnPlot)
local PlotMixes = require(script.Parent.Parent.Controllers.PlotMixes)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sfx = require(script.Parent.Parent.Controllers.Sfx)
local Style = require(script.Parent.Style)
local Tracks = require(ReplicatedStorage.Shared.Config.Tracks)
local Types = require(ReplicatedStorage.Shared.Types)
local UiKit = require(ReplicatedStorage.Shared.Config.UiKit)

local TrackShop = {}
TrackShop.bonus = 0 -- % income a bought track adds

local REFRESH = 0.5

-- Design px (Style.canvas; 04-track-shop.png, reference px x2).
local PANEL_WIDTH = 1160
local PANEL_TOP = 136
local LIST_TOP = 60
local BOTTOM = 28
-- Thumbnail tile colours, taken in turn (04-track-shop.png: pink, blue, yellow, green, purple).
local TILE_PAINTS = { "main", "confirm", "gold", "buy", "special" }

type Row = Style.ListRow

local player = Players.LocalPlayer
local gui: ScreenGui
local rows: { [string]: Row } = {}

local function owned(): { [string]: boolean }
	local set = {}
	local text = player:GetAttribute("OwnedTracks")
	if typeof(text) == "string" then
		for id in string.gmatch(text, "[^,]+") do
			set[id] = true
		end
	end
	return set
end

local function playingId(): string?
	local plot = OwnPlot.get()
	if not plot then
		return nil
	end
	local _, main = PlotMixes.at(plot, PlotMixes.now())
	return if main then main.track.id else nil
end

local function refresh()
	if not gui or not gui.Enabled then
		return
	end
	local mine = owned()
	local playing = playingId()
	local cash = player:GetAttribute("Cash")
	local money = if typeof(cash) == "number" then cash else 0
	for _, track in Tracks do
		local row = rows[track.id]
		if not row then
			continue
		end
		if mine[track.id] then
			local isPlaying = track.id == playing
			Style.setRowState(row, "owned")
			if isPlaying then
				Style.setOwnedLook(row, "PLAYING", UiKit.PAINT.main.top, "main", "headphones")
			else
				Style.setOwnedLook(row, "OWNED", Style.GOOD, "buy", "check")
			end
		else
			Style.setRowState(row, if money >= track.price then "afford" else "cant")
		end
	end
end

local function buildRow(list: ScrollingFrame, order: number, track: Types.Track)
	local parts = Style.listRow(
		list,
		track.id,
		order,
		track.title,
		string.format("%s  ·  %d BPM", track.artist, track.bpm),
		"music",
		TILE_PAINTS[(order - 1) % #TILE_PAINTS + 1]
	)
	parts.amount.Text = Format.money(track.price)
	parts.buy.Activated:Connect(function()
		Remotes.event("BuyTrack"):FireServer(track.id)
	end)
	rows[track.id] = parts
end

function TrackShop.open()
	gui.Enabled = true
	refresh()
end

function TrackShop.close()
	gui.Enabled = false
end

function TrackShop.isOpen(): boolean
	return gui ~= nil and gui.Enabled
end

function TrackShop.start()
	gui = Style.screen("TrackShop")
	gui.Enabled = false
	gui.DisplayOrder = 10

	local canvas = Style.canvas(gui)
	-- The panel hugs its rows, under the HUD (04-track-shop.png); a short screen scrolls the list.
	local content = #Tracks * UiKit.ROW_HEIGHT
		+ (#Tracks - 1) * UiKit.ROW_GAP
		+ Style.OUTLINE * 2
		+ UiKit.ROW_SHADOW
		+ 2
	local panel =
		Style.panel(canvas, "Panel", UDim2.fromOffset(PANEL_WIDTH, 400), UDim2.new(), Vector2.new(0.5, 0.5), true)
	Style.title(panel, "TRACK SHOP", 328)
	Style.closeButton(panel).Activated:Connect(TrackShop.close)
	local list = Style.list(
		panel,
		"List",
		UDim2.fromOffset(UiKit.PANEL_PAD - 4, LIST_TOP),
		UDim2.new(0, PANEL_WIDTH - 2 * UiKit.PANEL_PAD + 14, 1, -(LIST_TOP + BOTTOM))
	)
	local fit = Style.fit(panel, PANEL_WIDTH + 40, math.huge)
	Style.onResize(function()
		local room = Style.designSize().Y
		local height = math.min(LIST_TOP + content + BOTTOM, (room - PANEL_TOP - 24) / fit.Scale)
		height = math.max(height, LIST_TOP + UiKit.ROW_HEIGHT + BOTTOM)
		panel.Size = UDim2.fromOffset(PANEL_WIDTH, height)
		panel.Position = UDim2.new(0.5, 0, 0, PANEL_TOP + height * fit.Scale / 2)
	end)
	-- What a bought track adds; the toast says it (the reference panel has no line for it).
	TrackShop.bonus = math.round(Balance.Tracks.bonusPerTrack * 100)
	for order, track in Tracks do
		buildRow(list, order, track)
	end

	Remotes.event("TrackResult").OnClientEvent:Connect(function(_: unknown, ok: unknown, reason: unknown)
		if ok == true then
			Sfx.play("buy")
			Hud.toast("Track bought!", string.format("It joins your mix: +%d%% income for good", TrackShop.bonus))
		elseif reason == "cash" then
			Hud.float("Not enough cash yet", Style.BAD)
		end
		refresh()
	end)
	player:GetAttributeChangedSignal("Cash"):Connect(refresh)
	player:GetAttributeChangedSignal("OwnedTracks"):Connect(refresh)
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= REFRESH then
			since = 0
			refresh()
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
end

return TrackShop
