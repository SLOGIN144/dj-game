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

local REFRESH = 0.5

-- Thumbnail tile colours, taken in turn from the kit's own paints (red, blue, orange, green, purple).
local TILE_PAINTS = { "cancel", "confirm", "main", "buy", "special" }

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
			local text = row.owned:FindFirstChild("Text") :: TextLabel
			text.Text = if isPlaying then "PLAYING" else "OWNED"
			text.TextColor3 = if isPlaying then Style.GOLD else Style.GOOD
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
		"music"
	)
	-- Widen the text up to the price pill (the kit row leaves less than half the width).
	local textWidth = UDim2.new(1, -(UiKit.THUMB + 28) - 264, 0, 32)
	parts.title.Size = textWidth
	parts.detail.Size = textWidth
	parts.title.TextTruncate = Enum.TextTruncate.AtEnd
	local paintName = TILE_PAINTS[(order - 1) % #TILE_PAINTS + 1]
	local tile = parts.thumb:FindFirstChildOfClass("UIGradient")
	if tile then
		local colours = UiKit.PAINT[paintName]
		tile.Color = ColorSequence.new(colours.top, colours.bottom)
		tile.Rotation = 90
	end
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

	local panel =
		Style.panel(gui, "Panel", UDim2.fromScale(0.92, 0.82), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), true)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(720, 520)
	limit.Parent = panel

	Style.title(panel, "TRACK SHOP", 240)
	Style.subtitle(
		panel,
		string.format(
			"Each track you buy joins your mix and adds +%d%% income for good.",
			math.round(Balance.Tracks.bonusPerTrack * 100)
		)
	)
	Style.closeButton(panel).Activated:Connect(TrackShop.close)

	local list = Style.list(panel, "List", UDim2.fromOffset(12, 84), UDim2.new(1, -24, 1, -96))
	for order, track in Tracks do
		buildRow(list, order, track)
	end

	Remotes.event("TrackResult").OnClientEvent:Connect(function(_: unknown, ok: unknown, reason: unknown)
		if ok == true then
			Sfx.play("buy")
			Hud.float("New track in your mix!", Style.GOLD)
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
