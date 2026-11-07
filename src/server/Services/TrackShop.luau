--!strict
-- The track shop at the decks: tracks for cash, never Robux, and no listening before buying (no
-- music library). Each bought track joins the plot's mix from the next transition (the Music
-- service reads the owned list) and adds Balance.Tracks.bonusPerTrack to its income for good.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Guard = require(script.Parent.Guard)
local PlayerState = require(script.Parent.PlayerState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local TrackInfo = require(ReplicatedStorage.Shared.Music.TrackInfo)
local Tracks = require(ReplicatedStorage.Shared.Config.Tracks)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)

local TrackShop = {}

-- Fires (state, trackId) after a track is bought.
TrackShop.bought = Signal.new()

local TRACKS = TrackInfo.byId(Tracks)

-- How many tracks the player owns.
function TrackShop.owned(state: PlayerState.State): number
	local count = 0
	for _ in state.ownedTracks do
		count += 1
	end
	return count
end

local function buy(player: Player, trackId: unknown, result: RemoteEvent)
	if typeof(trackId) ~= "string" then
		return
	end
	local state = PlayerState.get(player)
	if not state then
		return
	end
	local track = TRACKS[trackId]
	local reason: string? = nil
	if not track then
		reason = "unknown"
	elseif state.ownedTracks[trackId] then
		reason = "owned"
	elseif state.cash < track.price then
		reason = "cash"
	end
	if reason or not track then
		result:FireClient(player, trackId, false, reason)
		return
	end

	PlayerState.setCash(state, state.cash - track.price)
	state.ownedTracks[trackId] = true
	PlayerState.updateIncome(state)
	PlayerState.mirror(state)
	result:FireClient(player, trackId, true, nil)
	TrackShop.bought:fire(state, trackId)
end

function TrackShop.start()
	local result = Remotes.event("TrackResult")
	Guard.handle("BuyTrack", {
		rate = { burst = 2, perSecond = 4 },
		args = { Validate.string(64) },
	}, function(player, trackId: string)
		buy(player, trackId, result)
	end)
end

return TrackShop
