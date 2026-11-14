--!strict
-- Thickens the haze in the club the player is in through a DJ set's build-up and lets it clear after the drop
-- (Shared/Lights/LightCue.haze, Config/LightCues.hazeDensity). The haze is Lighting's "NightHaze" Atmosphere, which
-- World/NightLook makes and Controllers/Ambience tweens when the camera changes rooms, so this only adds to its
-- Density: whenever the value isn't the one written here last, someone else set it, and that becomes the base.
-- Lighting changes made on a client only affect that client.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LightCues = require(ReplicatedStorage.Shared.Config.LightCues)

local HazeBoost = {}

local EASE = 1.5 -- per second, of the 0..1 range: the haze drifts in and out rather than jumping

local shown = 0 -- the boost shown now, 0..1, eased towards the wanted one
local added = 0 -- density added to the base
local written: number? = nil -- the density written last

-- Eases the haze towards `amount` (0..1) over `dt` seconds.
function HazeBoost.step(amount: number, dt: number)
	local haze = Lighting:FindFirstChild("NightHaze")
	if not haze or not haze:IsA("Atmosphere") then
		return
	end
	local wanted = math.clamp(amount, 0, 1)
	local step = EASE * dt
	shown = if wanted > shown then math.min(wanted, shown + step) else math.max(wanted, shown - step)
	local current = haze.Density
	local base = if written and math.abs(current - written) < 1e-4 then current - added else current
	added = shown * LightCues.hazeDensity
	local target = math.clamp(base + added, 0, 1)
	added = target - base
	if math.abs(target - current) > 1e-4 then
		haze.Density = target
	end
	written = haze.Density
end

return HazeBoost
