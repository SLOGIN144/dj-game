--!strict
-- Two decks and a master bus on the Audio API, following the GDD signal chain:
--   AudioPlayer -> AudioEqualizer -> AudioFilter -> AudioFader (channel) -> AudioFader (mix gain) --+
--   AudioFader (master) <----------------------------------------------------------------------------+
--   -> AudioFilter (DJ set sweep) -> AudioFilter (muffle) -> AudioCompressor (limiter) -> AudioDeviceOutput
-- Music code only talks to this module, never to audio instances directly. The engine is this client's own:
-- what it plays (and the set's sweep) is heard by this player only.
--
-- Audio API names used, as create.roblox.com/docs/reference/engine/classes/AudioFilter shows them (checked
-- 2026-11-10): AudioFilter.Bypass (boolean), .FilterType (Enum.AudioFilterType: Highpass12dB, Lowpass12dB),
-- .Frequency (number); Wire.SourceInstance, .TargetInstance (with the default pins, as that page's sample
-- wires an AudioPlayer into an AudioFilter), and the read-only Wire.Connected, checked once the graph is in
-- the DataModel (vault: The Audio API - Players Emitters Wires and Effects, "Wire does nothing").

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Crossfade = require(ReplicatedStorage.Shared.Music.Crossfade)

local AudioEngine = {}
AudioEngine.__index = AudioEngine

local KILL_DB = -40 -- an EQ band at this gain is effectively off
local FILTER_LOWEST = 20 -- Hz; the high-pass filter's frequency with no sweep
local FILTER_HIGHEST = 1500 -- Hz; at a full sweep
local MUFFLE_OPEN = 20000 -- Hz; the master low-pass with no muffle
local OPEN = 0.001 -- a sweep at or below this is off: the filter is bypassed

type Deck = {
	player: AudioPlayer,
	equalizer: AudioEqualizer,
	filter: AudioFilter,
	channel: AudioFader,
	crossfade: AudioFader,
}

export type AudioEngine = typeof(setmetatable(
	{} :: { _folder: Folder, _decks: { Deck }, _master: AudioFader, _sweep: AudioFilter, _muffle: AudioFilter },
	AudioEngine
))

local function wire(parent: Instance, from: Instance, to: Instance): Wire
	local link = Instance.new("Wire")
	link.SourceInstance = from
	link.TargetInstance = to
	link.Parent = parent
	return link
end

local function create<T>(className: string, name: string, parent: Instance): T
	local instance = Instance.new(className)
	instance.Name = name
	instance.Parent = parent
	return (instance :: any) :: T
end

function AudioEngine.new(parent: Instance): AudioEngine
	local folder = Instance.new("Folder")
	folder.Name = "AudioEngine"

	local master = create("AudioFader", "Master", folder) :: AudioFader
	-- The DJ set's high-pass sweep on the whole mix, open (bypassed) outside a set's build-up.
	local sweep = create("AudioFilter", "Sweep", folder) :: AudioFilter
	sweep.FilterType = Enum.AudioFilterType.Highpass12dB
	sweep.Frequency = FILTER_LOWEST
	sweep.Bypass = true
	local muffle = create("AudioFilter", "Muffle", folder) :: AudioFilter
	muffle.FilterType = Enum.AudioFilterType.Lowpass12dB
	muffle.Frequency = MUFFLE_OPEN
	muffle.Bypass = true
	local limiter = create("AudioCompressor", "Limiter", folder) :: AudioCompressor
	limiter.Threshold = -3
	limiter.Ratio = 20
	limiter.Attack = 0.003
	limiter.Release = 0.1
	local output = create("AudioDeviceOutput", "Output", folder) :: AudioDeviceOutput
	wire(folder, master, sweep)
	wire(folder, sweep, muffle)
	wire(folder, muffle, limiter)
	wire(folder, limiter, output)

	local decks: { Deck } = {}
	for index = 1, 2 do
		local prefix = if index == 1 then "DeckA" else "DeckB"
		local deck: Deck = {
			player = create("AudioPlayer", prefix .. "Player", folder) :: AudioPlayer,
			equalizer = create("AudioEqualizer", prefix .. "EQ", folder) :: AudioEqualizer,
			filter = create("AudioFilter", prefix .. "Filter", folder) :: AudioFilter,
			channel = create("AudioFader", prefix .. "Channel", folder) :: AudioFader,
			crossfade = create("AudioFader", prefix .. "Crossfade", folder) :: AudioFader,
		}
		deck.filter.FilterType = Enum.AudioFilterType.Highpass12dB
		deck.filter.Frequency = FILTER_LOWEST
		deck.filter.Bypass = true
		wire(folder, deck.player, deck.equalizer)
		wire(folder, deck.equalizer, deck.filter)
		wire(folder, deck.filter, deck.channel)
		wire(folder, deck.channel, deck.crossfade)
		wire(folder, deck.crossfade, master)
		decks[index] = deck
	end

	folder.Parent = parent
	-- A wire with a wrong pin, a missing end or a cycle stays unconnected and silently passes nothing.
	task.defer(function()
		for _, link in folder:GetChildren() do
			if link:IsA("Wire") and not link.Connected then
				warn(
					string.format(
						"[AudioEngine] %s -> %s isn't connected",
						tostring(link.SourceInstance),
						tostring(link.TargetInstance)
					)
				)
			end
		end
	end)
	local engine = setmetatable(
		{ _folder = folder, _decks = decks, _master = master, _sweep = sweep, _muffle = muffle },
		AudioEngine
	)
	engine:setDeckGain(1, 0)
	engine:setDeckGain(2, 0)
	return engine
end

-- Loads an asset onto a deck and waits until it can play. Returns false if it didn't load in time.
function AudioEngine.load(self: AudioEngine, deck: number, assetId: number, timeoutSeconds: number): boolean
	local player = self._decks[deck].player
	player:Stop()
	player.Asset = string.format("rbxassetid://%d", assetId)
	player.TimePosition = 0
	player.PlaybackSpeed = 1
	task.wait()
	local started = os.clock()
	while not (player.IsReady and player.TimeLength > 0) do
		if os.clock() - started > timeoutSeconds then
			return false
		end
		task.wait(0.05)
	end
	return true
end

function AudioEngine.isReady(self: AudioEngine, deck: number): boolean
	local player = self._decks[deck].player
	return player.IsReady and player.TimeLength > 0
end

function AudioEngine.play(self: AudioEngine, deck: number)
	self._decks[deck].player:Play()
end

-- Starts a deck `delay` seconds from now on the audio mixer's clock, so it lands sample-accurately
-- on a beat instead of on the next frame. Falls back to a timer if the mixer clock isn't available.
function AudioEngine.playAt(self: AudioEngine, deck: number, delay: number)
	local player = self._decks[deck].player
	local scheduled = pcall(function()
		player:Play(SoundService:GetMixerTime() + delay)
	end)
	if not scheduled then
		task.delay(delay, function()
			player:Play()
		end)
	end
end

function AudioEngine.stop(self: AudioEngine, deck: number)
	self._decks[deck].player:Stop()
end

function AudioEngine.isPlaying(self: AudioEngine, deck: number): boolean
	return self._decks[deck].player.IsPlaying
end

function AudioEngine.position(self: AudioEngine, deck: number): number
	return self._decks[deck].player.TimePosition
end

function AudioEngine.seek(self: AudioEngine, deck: number, seconds: number)
	local player = self._decks[deck].player
	player.TimePosition = math.clamp(seconds, 0, math.max(0, player.TimeLength - 0.05))
end

function AudioEngine.length(self: AudioEngine, deck: number): number
	return self._decks[deck].player.TimeLength
end

function AudioEngine.speed(self: AudioEngine, deck: number): number
	return self._decks[deck].player.PlaybackSpeed
end

function AudioEngine.setSpeed(self: AudioEngine, deck: number, speed: number)
	self._decks[deck].player.PlaybackSpeed = speed
end

-- 0 = deck A only, 1 = deck B only, equal-power in between.
function AudioEngine.setCrossfader(self: AudioEngine, position: number)
	local gainA, gainB = Crossfade.gains(position)
	self._decks[1].crossfade.Volume = gainA
	self._decks[2].crossfade.Volume = gainB
end

-- A deck's share of the mix, 0..1 (the mix planner already makes it equal-power).
function AudioEngine.setDeckGain(self: AudioEngine, deck: number, gain: number)
	self._decks[deck].crossfade.Volume = math.clamp(gain, 0, 1)
end

-- Low EQ band: 1 = full bass, 0 = bass killed.
function AudioEngine.setBass(self: AudioEngine, deck: number, amount: number)
	self._decks[deck].equalizer.LowGain = (1 - math.clamp(amount, 0, 1)) * KILL_DB
end

-- One deck's high-pass filter sweep: 0 = off, 1 = most of the low end filtered out.
function AudioEngine.setDeckSweep(self: AudioEngine, deck: number, amount: number)
	local filter = self._decks[deck].filter
	local sweep = math.clamp(amount, 0, 1)
	filter.Bypass = sweep <= OPEN
	filter.Frequency = FILTER_LOWEST * (FILTER_HIGHEST / FILTER_LOWEST) ^ sweep
end

-- The DJ set's filter on everything this engine plays: 0 = off, 1 = fully swept up to Balance.Set.sweepHz, on
-- a log scale. Only this listener hears it.
function AudioEngine.setSweep(self: AudioEngine, amount: number)
	local sweep = math.clamp(amount, 0, 1)
	self._sweep.Bypass = sweep <= OPEN
	self._sweep.Frequency = FILTER_LOWEST * (Balance.Set.sweepHz / FILTER_LOWEST) ^ sweep
end

function AudioEngine.setMasterVolume(self: AudioEngine, volume: number)
	self._master.Volume = math.clamp(volume, 0, 1)
end

-- Low-passes the whole mix, as if heard through a wall: 0 = clear, 1 = cut down to `lowest` Hz.
function AudioEngine.setMuffle(self: AudioEngine, amount: number, lowest: number)
	local muffle = math.clamp(amount, 0, 1)
	self._muffle.Bypass = muffle <= 0.001
	self._muffle.Frequency = MUFFLE_OPEN * (lowest / MUFFLE_OPEN) ^ muffle
end

function AudioEngine.destroy(self: AudioEngine)
	self._folder:Destroy()
end

return AudioEngine
