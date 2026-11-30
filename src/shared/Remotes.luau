--!strict
-- The game's RemoteEvents, by name. The server creates them all when it starts (`createAll`), and
-- the client waits for them. A remote the server only fired later would leave the client waiting
-- at start-up.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	"Collected", -- server -> owner: cash collected from the register
	"SetStart", -- client -> server: the owner starts a DJ set at the decks
	"SetHits", -- client -> server: judged notes of the running set, in order (the set's seed, first note's number, their errors)
	"SetLeave", -- client -> server: the owner ends the set early
	"SetResult", -- server -> owner: the set's stars, score share, top multiplier, tip and hype
	"SetRefused", -- server -> owner: a set couldn't start right now
	"DropHit", -- server -> everyone: a plot caught a drop (confetti, cheer, light blast)
	"BuyTrack", -- client -> server: buy a track in the shop
	"TrackResult", -- server -> buyer: whether it worked
	"Say", -- server -> player: a line from the location's host character
	"GoalDone", -- server -> player: a goal was finished, and its reward
	"EventNotice", -- server -> owner: an event started or ended on their plot
	"Travel", -- server -> player: fade the screen out ("out") or back in ("in"), with a line of text and a sound
	"OpenBoard", -- server -> owner: open the star DJ booking board
	"BookDj", -- client -> server: book a star DJ
	"OpenCrate", -- client -> server: open a DJ crate at the booking board
	"CrateResult", -- server -> owner: the DJ a crate gave (or why it could not be opened)
	"DjNotice", -- server -> owner: a booking was refused, or a guest set started or ended
	"SetSettings", -- client -> server: the player's settings changed (volumes, low graphics, cinematic camera)
	"BuyItem", -- client -> server: buy one item of the shop's list
	"BuyResult", -- server -> owner: whether a purchase went through, and if not why
	"HireStaff", -- client -> server: hire the next level of a staff role on the current floor
	"StaffResult", -- server -> owner: whether a hire went through, and if not why
	"MoveOn", -- client -> server: the owner pressed the Move On button of a finished floor
	-- Guests who stay (docs/superpowers/specs/2026-11-17-guests-who-stay-design.md). The three the client sends go
	-- through Services/Guard; none carries a plot or a player, only a guest's number.
	"MakeRoomAsk", -- server -> owner: E was pressed at a full club; the payload is the newcomer (a Types.Guest)
	"MakeRoom", -- client -> server: (newcomerId, sendHomeId): send that guest home for the first in line (who must be newcomerId), or 0 to turn them away
	"SendHome", -- client -> server: the number of a guest inside to send home (the guest list)
	"GuestNotice", -- server -> owner, or everyone for legendary and secret: { kind = "joined", guest = Types.Guest, owner = Player }
	"AwayReport", -- server -> owner: { seconds, cash, vip } of the time away (plan 5 fires it)
	"DevCheat", -- client -> server, Studio only: a testing shortcut (Services/DevTools)
}

-- Remotes that only exist in Studio (testing shortcuts).
local STUDIO_ONLY = { DevCheat = true }

local Remotes = {}

function Remotes.event(name: string): RemoteEvent
	assert(table.find(NAMES, name), "unknown remote " .. name)
	if RunService:IsServer() then
		local folder = ReplicatedStorage:FindFirstChild("Remotes")
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "Remotes"
			folder.Parent = ReplicatedStorage
		end
		local existing = (folder :: Instance):FindFirstChild(name)
		if existing then
			return existing :: RemoteEvent
		end
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		return remote
	end
	return ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name) :: RemoteEvent
end

-- Creates every remote (on the server, before anything else starts).
function Remotes.createAll()
	assert(RunService:IsServer(), "only the server creates remotes")
	for _, name in NAMES do
		if not STUDIO_ONLY[name] or RunService:IsStudio() then
			Remotes.event(name)
		end
	end
end

return Remotes
