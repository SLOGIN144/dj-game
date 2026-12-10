--!strict
-- Loads and saves every player's club on a DataStore (Data/SaveSchema), session-locked
-- (Data/SessionLock) so two servers never write the same player: the server that loaded a club
-- holds it until the player leaves. Saves every minute, when a player leaves and when the server
-- shuts down. Without DataStore access (the place isn't published, or Studio's "Enable Studio
-- Access to API Services" is off) the game runs with fresh, unsaved clubs and says so once.
-- On load it also settles the time away (Economy/Away), see claimAway.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Away = require(ReplicatedStorage.Shared.Economy.Away)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SaveSchema = require(ReplicatedStorage.Shared.Data.SaveSchema)
local SessionLock = require(ReplicatedStorage.Shared.Data.SessionLock)

local PlayerData = {}

-- "loaded": their club (or a new one) is claimed; "unsaved": no DataStore access, play without
-- saving; "locked": another server still holds their club; "failed": the DataStore didn't answer;
-- "newer": their club was saved by a newer version of the game than this server runs.
export type LoadResult = "loaded" | "unsaved" | "locked" | "failed" | "newer"

local STORE_NAME = "PlayerData"
local SESSION = HttpService:GenerateGUID(false)
local ATTEMPTS = 3
local SHUTDOWN_WAIT = 25 -- seconds the server waits for saves when it shuts down

local store: DataStore? = nil
local available = true
local claimed: { [number]: boolean } = {} -- user ids this server holds the claim for
local inFlight = 0 -- saves running right now
local saving: { [number]: number } = {} -- per player, the saves this server has running for them right now
local reports: { [number]: Away.Report } = {} -- what each joining owner is told once their club stands (announceAway)

local function key(userId: number): string
	return "player_" .. tostring(userId)
end

local function disable(reason: string)
	if available then
		available = false
		warn("[PlayerData] Saving is off on this server: " .. reason)
	end
end

-- Errors that mean there's no DataStore access at all, rather than a hiccup worth retrying.
local function noAccess(message: string): boolean
	return string.find(message, "StudioAccessToApisNotAllowed", 1, true) ~= nil
		or string.find(message, "publish", 1, true) ~= nil
		or string.find(message, "API Services", 1, true) ~= nil
end

local function getStore(): DataStore?
	if not available then
		return nil
	end
	if store then
		return store
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if not ok then
		disable(tostring(result))
		return nil
	end
	store = result
	return result
end

-- UpdateAsync with retries; `transform` is a pure SessionLock callback. Returns its outcome, or
-- nil when the DataStore can't be reached.
local function update(
	userId: number,
	transform: (any) -> ({ [string]: any }?, SessionLock.Outcome)
): SessionLock.Outcome?
	local dataStore = getStore()
	if not dataStore then
		return nil
	end
	for attempt = 1, ATTEMPTS do
		local outcome: SessionLock.Outcome? = nil
		local ok, err = pcall(function()
			dataStore:UpdateAsync(key(userId), function(stored)
				local value: { [string]: any }?, result: SessionLock.Outcome = transform(stored)
				outcome = result
				if value == nil then
					return nil -- cancels the write
				end
				return value, { userId }
			end)
		end)
		if ok then
			return outcome
		end
		local message = tostring(err)
		if noAccess(message) then
			disable(message)
			return nil
		end
		warn(string.format("[PlayerData] Attempt %d for %d failed: %s", attempt, userId, message))
		task.wait(2 ^ attempt)
	end
	return nil
end

-- Settles the time a joining player was away (Economy/Away) on the save they just loaded. The new awayAt, the VIP
-- line and the cash for the register are ONE write, made before anything is paid: Services/PlayerState builds the
-- club from the settled save, so "paying" is only reading what was written, and a crash can never pay it twice
-- (vault: "Retention and Return Hooks", mark then pay; fwjelaa-datastore-safety, one write per grant). When there is
-- nothing to pay or tell nothing is written; the next save carries the new awayAt. If the write fails the settled
-- save is still used: PlayerState.snapshot always writes awayAt and the cash together, so the next autosave stores
-- both or neither. The time is the server's os.time(), never the client's. Yields (it saves).
local function claimAway(player: Player, data: SaveSchema.SaveData): SaveSchema.SaveData
	local seed = Random.new():NextInteger(1, 2 ^ 30)
	local settled, report, news = Away.claim(data, os.time(), seed)
	if not news then
		return settled
	end
	if not PlayerData.save(player.UserId, settled, false) then
		warn(string.format("[PlayerData] Could not save %d's time away yet; the next autosave will", player.UserId))
	end
	reports[player.UserId] = report
	return settled
end

-- Claims and loads a joining player's club. Yields.
function PlayerData.load(player: Player): (SaveSchema.SaveData, LoadResult)
	if not getStore() then
		return SaveSchema.default(), "unsaved"
	end
	-- Rejoined while this same server is still writing for them (a leave-save or an autosave that retries after a
	-- DataStore hiccup): the claim would succeed at once (the lock is ours) and read the record from before that
	-- save, whose late write would then land over the new session (and a leave-save clears the lock under it). Wait
	-- for it, for as long as a lock retry would, and stop when they have left again.
	local waited = 0
	while
		saving[player.UserId]
		and player.Parent
		and waited < Balance.Save.lockRetries * Balance.Save.lockRetrySeconds
	do
		task.wait(0.5)
		waited += 0.5
	end
	for _ = 1, Balance.Save.lockRetries do
		local loaded: any = nil
		local outcome = update(player.UserId, function(stored)
			local value: { [string]: any }?, result: SessionLock.Outcome = SessionLock.claim(
				stored,
				SESSION,
				os.time(),
				Balance.Save.staleSeconds,
				RunService:IsStudio(),
				SaveSchema.VERSION
			)
			if value then
				loaded = value.data
			end
			return value, result
		end)
		if outcome == "claimed" then
			claimed[player.UserId] = true
			return claimAway(player, SaveSchema.migrate(loaded)), "loaded"
		elseif outcome == "newer" then
			-- Never play (or save) it here: this server would drop the fields it doesn't know.
			return SaveSchema.default(), "newer"
		elseif outcome == nil then
			-- In a live server a failed load asks the player to rejoin, so their real club is never
			-- replaced by a fresh one; in Studio it just plays unsaved.
			return SaveSchema.default(), if available and not RunService:IsStudio() then "failed" else "unsaved"
		end
		-- Locked: the server they just left may still be saving.
		task.wait(Balance.Save.lockRetrySeconds)
		if not player.Parent then
			break
		end
	end
	return SaveSchema.default(), "locked"
end

-- Writes a player's club if this server holds it; `release` lets go of it (they left). Yields.
function PlayerData.save(userId: number, data: SaveSchema.SaveData, release: boolean): boolean
	if not claimed[userId] then
		return false
	end
	if release then
		claimed[userId] = nil -- later saves for this player (autosave, shutdown) are skipped
		reports[userId] = nil
	end
	inFlight += 1
	saving[userId] = (saving[userId] or 0) + 1 -- PlayerData.load waits for this write before it claims them again
	local outcome = update(userId, function(stored)
		return SessionLock.save(stored, SESSION, os.time(), data, release)
	end)
	inFlight -= 1
	local running = (saving[userId] or 1) - 1
	saving[userId] = if running > 0 then running else nil
	if outcome == "lost" then
		claimed[userId] = nil
		warn(string.format("[PlayerData] Another server took over %d's club; this one stops saving it", userId))
	end
	return outcome == "saved"
end

-- Whether this server is saving the player's club.
function PlayerData.isSaving(player: Player): boolean
	return claimed[player.UserId] == true
end

-- Tells the owner what their time away earned, once, when their club stands (Services/PlayerState.create). It goes
-- out twice on purpose: the remote for a client that is already listening, and the Player attribute "AwayReport"
-- ("seconds,cash,vip") for one whose UI has not started yet: a DataStore load can finish before the client's
-- start-up, and a remote fired before the client connects is lost.
function PlayerData.announceAway(player: Player)
	local report = reports[player.UserId]
	if not report then
		return
	end
	reports[player.UserId] = nil
	player:SetAttribute("AwayReport", string.format("%d,%d,%d", report.seconds, report.cash, report.vip))
	Remotes.event("AwayReport"):FireClient(player, report)
end

-- Autosaves everyone `snapshots` returns (user id -> save) and saves them all at shutdown.
function PlayerData.start(snapshots: () -> { [number]: SaveSchema.SaveData })
	task.spawn(function()
		while true do
			task.wait(Balance.Save.autosaveSeconds)
			for userId, data in snapshots() do
				task.spawn(PlayerData.save, userId, data, false)
			end
		end
	end)

	game:BindToClose(function()
		for userId, data in snapshots() do
			task.spawn(PlayerData.save, userId, data, true)
		end
		local started = os.clock()
		task.wait() -- let the saves start
		while inFlight > 0 and os.clock() - started < SHUTDOWN_WAIT do
			task.wait(0.1)
		end
	end)
end

return PlayerData
