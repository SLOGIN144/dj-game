--!strict
-- A short bloom pulse on every kick in a drop (Shared/Lights/LightCue.bloomPulse, Config/LightCues.bloomPulse). It is
-- a second BloomEffect of its own in Lighting ("KickBloom"), so it never fights Controllers/Ambience, which tweens the
-- room's own "NeonBloom". Several BloomEffects stack (create.roblox.com: post-processing effects). Lighting changes
-- made on a client only affect that client. With Light graphics the pulse is 0 and the effect is switched off.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LightCues = require(ReplicatedStorage.Shared.Config.LightCues)

local BloomPulse = {}

local bloom: BloomEffect? = nil

local function effect(): BloomEffect
	if bloom and bloom.Parent then
		return bloom
	end
	local made = Instance.new("BloomEffect")
	made.Name = "KickBloom"
	made.Intensity = 0
	made.Size = LightCues.bloomPulse.size
	made.Threshold = LightCues.bloomPulse.threshold
	made.Enabled = false
	made.Parent = Lighting
	bloom = made
	return made
end

-- Sets the pulse for this frame: `amount` 0..1 of the full pulse (0 switches the effect off).
function BloomPulse.set(amount: number)
	if amount <= 0 and (bloom == nil or not bloom.Enabled) then
		return
	end
	local pulse = effect()
	local on = amount > 0
	if pulse.Enabled ~= on then
		pulse.Enabled = on
	end
	pulse.Intensity = LightCues.bloomPulse.intensity * math.clamp(amount, 0, 1)
end

return BloomPulse
