--!strict
-- The club goes wild with a DJ set (docs/superpowers/specs/2026-11-10-dj-set-design.md, "Combo and multiplier"). The
-- server publishes the running set's multiplier on the plot as "SetMultiplier"; every client watches it on every plot,
-- so the owner and the visitors on the floor get the same show. Each step up plays its own sound (louder near the
-- plot, faded with distance like the plot's music), bursts the lights, makes the dancers jump and shakes the owner's
-- camera at the decks; x4 adds confetti. A step down (a miss) plays nothing: no punishment sounds. Every number is in
-- Balance.Set.cheer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Camera = require(script.Parent.Camera)
local Effects = require(script.Parent.Effects)
local Guests = require(script.Parent.Guests)
local LightShow = require(script.Parent.LightShow)
local OwnPlot = require(script.Parent.OwnPlot)
local PlotMixes = require(script.Parent.PlotMixes)
local PlotSpace = require(ReplicatedStorage.Shared.Util.PlotSpace)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Sfx = require(script.Parent.Sfx)

local SetCheers = {}

local SOUNDS = { "setStep2", "setStep3", "setStep4" } -- loaded at start, so the first step isn't silent

local function multiplierOf(plot: Model): number
	local value = plot:GetAttribute("SetMultiplier")
	return if typeof(value) == "number" then value else 1
end

-- Where this client hears from: the character, or the camera without one (as Controllers/PlotMusic).
local function ear(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		return root.Position
	end
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil
end

local function soundFor(step: number): string
	if step > Balance.Set.cheer.maxStep and Sounds.setStepUp ~= 0 then
		return "setStepUp"
	end
	return SOUNDS[math.clamp(step, 2, #SOUNDS + 1) - 1]
end

local function onStep(plot: Model, step: number)
	local cheer = Balance.Set.cheer
	local capped = math.min(step, cheer.maxStep)
	local position = ear()
	if position then
		-- Full on the plot's floor, quieter from the plaza below, gone further away: the plot's music's rule.
		local distance = PlotSpace.hearingDistance(plot, position)
		local fade = if distance <= 0
			then 1
			else Balance.Music.streetVolume * math.clamp(1 - distance / Balance.Music.hearDistance, 0, 1)
		if fade > 0 then
			Sfx.replay(soundFor(step), math.min(1, cheer.volume + cheer.volumePerStep * capped) * fade)
		end
		if capped >= cheer.confettiFrom and distance <= cheer.viewDistance then
			Effects.confetti(plot)
		end
	end
	LightShow.burst(plot, step)
	Guests.cheer(plot, step)
	if plot == OwnPlot.get() then
		Camera.shake(cheer.shake + cheer.shakePerStep * capped) -- only shows at the decks, where the camera is held
	end
end

local function watch(plot: Model)
	local last = multiplierOf(plot)
	plot:GetAttributeChangedSignal("SetMultiplier"):Connect(function()
		local now = multiplierOf(plot)
		if now > last then
			onStep(plot, now)
		end
		last = now
	end)
end

function SetCheers.start()
	for _, name in SOUNDS do
		Sfx.prepare(name)
	end
	if Sounds.setStepUp ~= 0 then
		Sfx.prepare("setStepUp")
	end
	PlotMixes.onPlot(watch)
end

return SetCheers
