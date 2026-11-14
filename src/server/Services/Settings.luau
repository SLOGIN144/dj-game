--!strict
-- The player's settings (GDD: master, music and SFX volume, and a graphics-quality setting). The
-- client's settings panel sends them; the server cleans them up, keeps them in the save and
-- mirrors them back as the "Settings" Player attribute, so they follow the player to any server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Guard = require(script.Parent.Guard)
local PlayerState = require(script.Parent.PlayerState)
local SaveSchema = require(ReplicatedStorage.Shared.Data.SaveSchema)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)

local Settings = {}

function Settings.start()
	local volume = Validate.number(0, 1)
	Guard.handle("SetSettings", {
		rate = { burst = 5, perSecond = 5 }, -- a slider being dragged
		args = { volume, volume, volume, Validate.boolean(), Validate.boolean() },
	}, function(player, master: number, music: number, sfx: number, low: boolean, cinematic: boolean)
		local state = PlayerState.get(player)
		if not state then
			return
		end
		state.settings = SaveSchema.cleanSettings({
			masterVolume = master,
			musicVolume = music,
			sfxVolume = sfx,
			lowGraphics = low,
			cinematic = cinematic,
		})
		PlayerState.mirror(state)
	end)
end

return Settings
